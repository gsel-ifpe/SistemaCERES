// src/mqtt/mqttHandler.js
import { getMqttClient, publishCommand } from '../config/mqtt.js';
import { Device } from '../models/Device.js';
import { ValveConfig } from '../models/ValveConfig.js';
import { dynamo } from '../config/db.js';
import { BatchWriteCommand } from '@aws-sdk/lib-dynamodb';
import { randomUUID } from 'crypto';
import { emitTelemetry } from '../config/socket.js';
import { getCfg, setCfg } from '../utils/valveCache.js';
import logger from '../utils/logger.js';

// Largura da faixa quando só existe o limite antigo, para reproduzir o
// comportamento anterior à migração para mínimo e máximo explícitos.
const AUTO_HYSTERESIS = 3;

const TABLE = process.env.DYNAMO_TABLE || 'sensor_data';

// ── Heartbeat com throttle ────────────────────────────
// Não precisa gravar last_seen a cada mensagem: o status "online" usa janela
// de 60s, então atualizar no máximo a cada 10s por device reduz a carga no
// Postgres sob alta frequência de telemetria, sem perder precisão.
const _lastSeenWrite = new Map();
const LAST_SEEN_THROTTLE_MS = 10_000;
function touchDevice(device_code, extra = {}) {
  if (!device_code) return;
  const now = Date.now();
  if (now - (_lastSeenWrite.get(device_code) || 0) < LAST_SEEN_THROTTLE_MS) return;
  _lastSeenWrite.set(device_code, now);
  Device.update(
    { status: 'online', last_seen: new Date(), ...extra },
    { where: { device_code, soft_delete: false } }
  ).catch(() => {});
}
const markOnline = (device_code) => touchDevice(device_code);

// Sort key única (preserva ordenação cronológica pelo prefixo ISO).
let _seq = 0;
function uniqueSortKey(iso) {
  _seq = (_seq + 1) % 1_000_000;
  return `${iso}#${String(_seq).padStart(6, '0')}`;
}

// Retenção das leituras: o DynamoDB remove sozinho os itens após esse prazo
// (requer TTL habilitado — ver scripts/enable-ttl.mjs).
const TTL_DAYS = Number(process.env.SENSOR_TTL_DAYS) || 90;

function makeItem({ device_id, line_id, sensor_id, sensor_type, value, unit, readTime }) {
  return {
    device_id,
    timestamp: uniqueSortKey(readTime),
    read_time: readTime,
    id: randomUUID(),
    line_id,
    sensor_id,
    sensor_type,
    value,
    unit,
    // TTL em segundos desde a época (formato exigido pelo DynamoDB)
    expires_at: Math.floor(Date.now() / 1000) + TTL_DAYS * 86400,
  };
}

// ── Gravação em lote no DynamoDB (25 itens/lote, em paralelo) ──
// Reduz ~26 PutCommands sequenciais por telemetria para ~2 BatchWrite
// paralelos, com retry de itens não processados (importante na AWS).
async function saveChunk(items) {
  let req = { [TABLE]: items.map((Item) => ({ PutRequest: { Item } })) };
  for (let attempt = 0; attempt < 4 && req[TABLE] && req[TABLE].length; attempt++) {
    const out = await dynamo.send(new BatchWriteCommand({ RequestItems: req }));
    const un = out.UnprocessedItems && out.UnprocessedItems[TABLE];
    if (un && un.length) {
      req = { [TABLE]: un };
      await new Promise((r) => setTimeout(r, 50 * (attempt + 1)));
    } else {
      req = {};
    }
  }
}

async function batchSave(items) {
  const chunks = [];
  for (let i = 0; i < items.length; i += 25) chunks.push(items.slice(i, i + 25));
  await Promise.all(chunks.map(saveChunk));
}

// Firmwares compilados em MODO_TEMPERATURA mandam a temperatura do solo em
// graus dentro de avg_humidity — o campo carrega outra grandeza, não outro
// número. Comparar isso com humidity_limit (em %) decide irrigação por
// coincidência: solo a 28 °C passa por "28% de umidade" e abre a válvula
// contra um limite de 40%. Quando o device declara esse modo, a automação
// server-side se cala e deixa a decisão com a automação local do firmware,
// que sabe o que o número significa.
const MODO_SEM_AUTOMACAO_SERVIDOR = 'temperatura';

// Um aviso por device a cada 30 min: o motivo do silêncio precisa aparecer no
// log, mas a telemetria chega a cada 5 minutos e repetir a cada ciclo afogaria
// o resto.
const _avisoModo = new Map();
const AVISO_MODO_INTERVALO_MS = 30 * 60_000;
function avisarModoIncompativel(device_code) {
  const agora = Date.now();
  if (agora - (_avisoModo.get(device_code) || 0) < AVISO_MODO_INTERVALO_MS) return;
  _avisoModo.set(device_code, agora);
  logger.warn(
    `${device_code} reporta irrigation_mode="${MODO_SEM_AUTOMACAO_SERVIDOR}": ` +
      'avg_humidity vem em °C, não em %. A automação do servidor fica desligada ' +
      'para este equipamento — quem decide é a automação local do firmware. ' +
      'Para usar a automação do servidor, compile o firmware em MODO_UMIDADE.',
  );
}

// ── Sincroniza estado + AUTOMAÇÃO server-side ─────────
// Para cada linha: (1) registra o estado reportado pelo device; (2) se a
// automação está ligada, compara a umidade com o limite e ENVIA o comando de
// abrir/fechar — assim funciona com o simulador e com qualquer firmware que
// apenas obedeça comandos de válvula. Histerese evita oscilação no limite.
//
// irrigationMode vem da raiz da telemetria. Ausente (firmware antigo, ou o
// simulador) significa umidade %, que era a única interpretação possível antes
// do campo existir — o comportamento não muda para quem já estava no ar.
async function processLines(device_code, lines, irrigationMode) {
  const client = getMqttClient();
  const automacaoServidorPermitida = irrigationMode !== MODO_SEM_AUTOMACAO_SERVIDOR;
  for (const line of lines) {
    let cfg = getCfg(device_code, line.line_id);
    if (!cfg) {
      try {
        const [c] = await ValveConfig.findOrCreate({
          where: { device_code, line_id: line.line_id },
          defaults: {
            valve_state: line.valve_state,
            automation_enabled: false,
            humidity_min: 40.0,
            humidity_max: 43.0,
            humidity_limit: 40.0,
          },
        });
        cfg = {
          valve_state: c.valve_state,
          automation_enabled: c.automation_enabled,
          humidity_min: c.humidity_min,
          humidity_max: c.humidity_max,
          humidity_limit: c.humidity_limit,
        };
        setCfg(device_code, line.line_id, cfg);
      } catch (err) {
        logger.error(`Erro ao carregar válvula linha ${line.line_id}:`, err);
        continue;
      }
    }

    // (1) estado reportado pelo device é a verdade do estado atual
    if (cfg.valve_state !== line.valve_state) {
      cfg.valve_state = line.valve_state;
      setCfg(device_code, line.line_id, { valve_state: line.valve_state });
      ValveConfig.update(
        { valve_state: line.valve_state },
        { where: { device_code, line_id: line.line_id } }
      ).catch(() => {});
    }

    // (2) automação: decide o estado desejado e comanda se for diferente
    if (cfg.automation_enabled && !automacaoServidorPermitida) {
      avisarModoIncompativel(device_code);
      continue;
    }

    if (cfg.automation_enabled && client && client.connected &&
        typeof line.avg_humidity === 'number') {
      // Faixa de operação. O fallback para humidity_limit cobre a configuração
      // que ainda não passou pela migração — por exemplo, uma linha criada por
      // um servidor antigo enquanto este subia.
      const min = cfg.humidity_min ?? cfg.humidity_limit ?? 40;
      const max = cfg.humidity_max ?? (min + AUTO_HYSTERESIS);

      const h = line.avg_humidity;
      let desired = line.valve_state;
      if (h < min) desired = true;        // seco → abre
      else if (h > max) desired = false;  // úmido o bastante → fecha
      // Entre min e max o estado anterior é preservado: é a zona morta que
      // impede a válvula de oscilar quando a umidade estaciona no limite.
      if (desired !== line.valve_state) {
        publishCommand(device_code, {
          command: 'valve',
          line_id: line.line_id,
          state: desired ? 'open' : 'closed',
          timestamp: new Date().toISOString(),
        });
        logger.info(
          `Automação ${device_code} L${line.line_id}: umidade ${h}% / faixa ${min}–${max}% → ${desired ? 'ABRIR' : 'FECHAR'}`
        );
      }
    }
  }
}

// ── Listener ──────────────────────────────────────────
const client = getMqttClient();

if (!client) {
  logger.error('mqttHandler: MQTT client não disponível.');
} else {
  client.on('message', async (topic, message) => {
    try {
      const payload = JSON.parse(message.toString());
      const parts = topic.split('/');

      // Telemetria: por tópico (sensors/<id>/telemetry) OU pelo formato do
      // payload (tem device_id + lines), tolerando tópicos diferentes do ESP32.
      const isTelemetry =
        (parts[0] === 'sensors' && parts[2] === 'telemetry') ||
        (Array.isArray(payload.lines) && (payload.device_id || parts[1]));

      if (isTelemetry) {
        const device_id = payload.device_id || parts[1];
        if (!device_id) return;

        // Atualiza last_seen + conectividade reportada pelo ESP32
        const conn = {};
        if (typeof payload.rtc_synced === 'boolean') conn.rtc_synced = payload.rtc_synced;
        // Guardado no device para o app saber se pode oferecer a automação do
        // servidor: em modo temperatura o limite em % não se aplica.
        if (typeof payload.irrigation_mode === 'string') {
          conn.irrigation_mode = payload.irrigation_mode;
        }
        if (payload.connectivity) {
          if (typeof payload.connectivity.wifi === 'boolean') conn.wifi = payload.connectivity.wifi;
          if (typeof payload.connectivity.aws === 'boolean') conn.aws = payload.connectivity.aws;
        }
        touchDevice(device_id, conn);
        // Se o relógio do device não está sincronizado (ou sem timestamp),
        // usa a hora do servidor para não gravar leituras com data errada.
        const readTime =
          payload.rtc_synced === false || !payload.timestamp
            ? new Date().toISOString()
            : payload.timestamp;

        if (Array.isArray(payload.lines)) {
          // Linhas SEM sensor instalado (sensors: []) não geram leitura —
          // evita poluir o DynamoDB/gráficos com "umidade_media: 0" inútil.
          const linesWithSensors = payload.lines.filter(
            (l) => Array.isArray(l.sensors) && l.sensors.length > 0
          );

          const items = [];
          for (const line of linesWithSensors) {
            items.push(makeItem({
              device_id,
              line_id: line.line_id,
              sensor_id: null,
              sensor_type: 'umidade_media',
              value: line.avg_humidity,
              unit: '%',
              readTime,
            }));
            for (const s of line.sensors) {
              items.push(makeItem({
                device_id,
                line_id: line.line_id,
                sensor_id: s.sensor_id,
                sensor_type: 'umidade',
                value: s.humidity,
                unit: '%',
                readTime,
              }));
            }
          }

          // Grava leituras (lote) e processa válvulas/automação em paralelo
          await Promise.all([
            batchSave(items),
            processLines(device_id, payload.lines, payload.irrigation_mode),
          ]);

          // Empurra a telemetria em tempo real para o app (sem polling)
          emitTelemetry(device_id, {
            device_id,
            read_time: readTime,
            status: 'online',
            rtc_synced: payload.rtc_synced,
            irrigation_mode: payload.irrigation_mode,
            connectivity: payload.connectivity,
            lines: linesWithSensors.map((l) => ({
              line_id: l.line_id,
              avg_humidity: l.avg_humidity,
              valve_state: l.valve_state,
              sensors: l.sensors,
            })),
          });
        }
      }

      // devices/<device_id>/ack
      else if (parts[0] === 'devices' && parts[2] === 'ack') {
        const device_id = parts[1];
        markOnline(device_id);
        if (payload.valve !== undefined && payload.state !== undefined) {
          const lineNum = parseInt(String(payload.valve).replace(/\D/g, '')) || null;
          if (lineNum) {
            const open = payload.state === 'open';
            await ValveConfig.update(
              { valve_state: open },
              { where: { device_code: device_id, line_id: lineNum } }
            );
            setCfg(device_id, lineNum, { valve_state: open });
          }
        }
      }

      // devices/<device_id>/heartbeat
      else if (parts[0] === 'devices' && parts[2] === 'heartbeat') {
        markOnline(parts[1]);
      }
    } catch (err) {
      logger.error('Erro no mqttHandler:', err.message);
    }
  });

  logger.info('mqttHandler: ouvindo mensagens.');
}
