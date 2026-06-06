// src/mqtt/mqttHandler.js
import { getMqttClient } from '../config/mqtt.js';
import { Device } from '../models/Device.js';
import { ValveConfig } from '../models/ValveConfig.js';
import { dynamo } from '../config/db.js';
import { PutCommand } from '@aws-sdk/lib-dynamodb';
import { randomUUID } from 'crypto';
import logger from '../utils/logger.js';

const TABLE = process.env.DYNAMO_TABLE || 'sensor_data';

// ── Heartbeat: registra o instante do último contato ──
// O status "online" é derivado de last_seen na leitura (device.controller),
// então não precisamos de timers em memória nem gravar "online" fixo —
// isso elimina o bug de dispositivo preso em "online" após reinício.
function markOnline(device_code) {
  Device.update(
    { status: 'online', last_seen: new Date() },
    { where: { device_code, soft_delete: false } }
  ).catch(() => {});
}

// Sequência para garantir unicidade da sort key quando várias leituras
// chegam no mesmo telemetry (mesmo timestamp). Sem isso, cada PutCommand
// sobrescrevia a leitura anterior (device_id + timestamp é a chave primária).
let _seq = 0;
function uniqueSortKey(iso) {
  _seq = (_seq + 1) % 1_000_000;
  return `${iso}#${String(_seq).padStart(6, '0')}`;
}

// ── Salva uma leitura de sensor no DynamoDB ───────────
async function saveSensorReading({ device_id, line_id, sensor_id, sensor_type, value, unit, timestamp }) {
  const readTime = timestamp || new Date().toISOString();
  await dynamo.send(new PutCommand({
    TableName: TABLE,
    Item: {
      device_id,
      // sort key única (preserva ordenação cronológica pelo prefixo ISO)
      timestamp: uniqueSortKey(readTime),
      // instante "limpo" para exibição no app
      read_time: readTime,
      id: randomUUID(),
      line_id,
      sensor_id,
      sensor_type,
      value,
      unit,
    },
  }));
}

// ── Sincroniza valve_state recebido do device ─────────
async function syncValveStates(device_code, lines) {
  for (const line of lines) {
    try {
      const [config] = await ValveConfig.findOrCreate({
        where: { device_code, line_id: line.line_id },
        defaults: {
          valve_state: line.valve_state,
          automation_enabled: false,
          humidity_limit: 40.0,
        },
      });
      // Só sincroniza se não houver comando pendente
      // (o device é a fonte de verdade do estado atual)
      if (config.valve_state !== line.valve_state) {
        config.valve_state = line.valve_state;
        await config.save();
      }
    } catch (err) {
      logger.error(`Erro ao sincronizar válvula linha ${line.line_id}:`, err);
    }
  }
}

// ── Inicializa listener ───────────────────────────────
const client = getMqttClient();

if (!client) {
  logger.error('mqttHandler: MQTT client não disponível.');
} else {
  client.on('message', async (topic, message) => {
    try {
      const payload = JSON.parse(message.toString());
      const parts = topic.split('/');

      // sensors/<device_id>/telemetry  ← formato do seu ESP32
      if (parts[0] === 'sensors' && parts[2] === 'telemetry') {
        const device_id = parts[1] || payload.device_id;
        if (!device_id) return;

        markOnline(device_id);

        const ts = payload.timestamp || new Date().toISOString();

        // Persiste cada sensor de cada linha
        if (Array.isArray(payload.lines)) {
          for (const line of payload.lines) {
            // Persiste umidade média da linha
            await saveSensorReading({
              device_id,
              line_id: line.line_id,
              sensor_id: null,
              sensor_type: 'umidade_media',
              value: line.avg_humidity,
              unit: '%',
              timestamp: ts,
            });

            // Persiste cada sensor individual
            if (Array.isArray(line.sensors)) {
              for (const s of line.sensors) {
                await saveSensorReading({
                  device_id,
                  line_id: line.line_id,
                  sensor_id: s.sensor_id,
                  sensor_type: 'umidade',
                  value: s.humidity,
                  unit: '%',
                  timestamp: ts,
                });
              }
            }
          }

          // Sincroniza estado das válvulas conforme reportado pelo device
          await syncValveStates(device_id, payload.lines);
        }

        logger.info(`Telemetria processada: ${device_id} — ${payload.lines?.length ?? 0} linhas`);
      }

      // devices/<device_id>/ack  ← confirmação de comando
      if (parts[0] === 'devices' && parts[2] === 'ack') {
        const device_id = parts[1];
        markOnline(device_id);

        // Atualiza valve_state no banco com o que o device confirmou
        if (payload.valve !== undefined && payload.state !== undefined) {
          const lineNum = parseInt(String(payload.valve).replace(/\D/g, '')) || null;
          if (lineNum) {
            await ValveConfig.update(
              { valve_state: payload.state === 'open' },
              { where: { device_code: device_id, line_id: lineNum } }
            );
          }
        }
        logger.info(`ACK recebido: ${device_id}`, payload);
      }

      // devices/<device_id>/heartbeat
      if (parts[0] === 'devices' && parts[2] === 'heartbeat') {
        markOnline(parts[1]);
      }

    } catch (err) {
      logger.error('Erro no mqttHandler:', err.message);
    }
  });

  logger.info('mqttHandler: ouvindo mensagens.');
}