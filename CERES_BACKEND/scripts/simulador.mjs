/**
 * Simulador de módulo de campo do CERES.
 *
 * Publica telemetria como um ESP32 real e obedece aos comandos de válvula
 * vindos do servidor, devolvendo o efeito da irrigação na umidade do solo.
 * Fecha o ciclo inteiro sem hardware: a umidade cai por evaporação, cruza o
 * limite configurado, o servidor manda abrir, a umidade sobe, cruza o limite
 * mais a faixa de histerese e o servidor manda fechar.
 *
 * Uso (a partir de CERES_BACKEND):
 *   node scripts/simulador.mjs
 *   node scripts/simulador.mjs --device Ceres_Estufa --lines 7 --interval 5
 *   node scripts/simulador.mjs --mute 4,6        # linhas sem sensor instalado
 *   node scripts/simulador.mjs --zero 3          # sensor presente reportando 0
 *
 * Parâmetros:
 *   --broker <url>      broker MQTT; rodando fora do Docker use
 *                       mqtt://localhost:1883 (o MQTT_URL do .env aponta para
 *                       o nome do serviço no Compose, que só resolve lá dentro)
 *   --device <código>   código do dispositivo             (padrão Ceres_Sim)
 *   --lines <n>         quantidade de linhas              (padrão 7)
 *   --sensors <n>       sensores por linha                (padrão 2)
 *   --interval <s>      segundos entre telemetrias        (padrão 10)
 *   --start <%>         umidade inicial                   (padrão 45)
 *   --irrigation <%>    ganho por ciclo com válvula aberta (padrão 2.2)
 *   --evaporation <%>   perda por ciclo com válvula fechada (padrão 0.35)
 *   --mute <l1,l2>      linhas que reportam sensors: []
 *   --zero <l1,l2>      linhas cujo sensor reporta 0
 *   --rtc-off           reporta rtc_synced: false
 *
 * O dispositivo precisa estar cadastrado no sistema com este código, senão o
 * servidor grava a telemetria mas não encontra o dono para aplicar automação.
 */
import mqtt from 'mqtt';
import fs from 'node:fs';
import dotenv from 'dotenv';

dotenv.config();

// ── parâmetros ─────────────────────────────────────────────────────────────
const texto = (nome, padrao) => {
  const i = process.argv.indexOf(`--${nome}`);
  return i > -1 && process.argv[i + 1] ? process.argv[i + 1] : padrao;
};
const numero = (nome, padrao) => {
  const v = Number(texto(nome, padrao));
  return Number.isFinite(v) ? v : padrao;
};
const marcado = (nome) => process.argv.includes(`--${nome}`);
const listaLinhas = (nome) =>
  new Set(
    texto(nome, '')
      .split(',')
      .map((s) => parseInt(s.trim(), 10))
      .filter(Number.isInteger),
  );

const BROKER = texto('broker', '');
const DEVICE = texto('device', 'Ceres_Sim');
const N_LINHAS = Math.max(1, numero('lines', 7));
const N_SENSORES = Math.max(1, numero('sensors', 2));
const INTERVALO = Math.max(1, numero('interval', 10)) * 1000;
const UMIDADE_INICIAL = numero('start', 45);
const IRRIGACAO = numero('irrigation', 2.2);
const EVAPORACAO = numero('evaporation', 0.35);
const MUDAS = listaLinhas('mute');
const ZERADAS = listaLinhas('zero');
const RTC_SYNCED = !marcado('rtc-off');

const UMIDADE_MIN = 5;
const UMIDADE_MAX = 95;

// ── tópicos ────────────────────────────────────────────────────────────────
// Aceita tanto o padrão com curinga (sensors/+/telemetry) quanto um tópico
// literal como o usado em produção (ceres/irrigacao/dados).
function resolver(padrao, device) {
  return padrao.replace('{device}', device).replace('/+/', `/${device}/`);
}

const TOPICO_TELEMETRIA = resolver(
  process.env.MQTT_TELEMETRY_TOPIC || 'sensors/+/telemetry',
  DEVICE,
);
const PADRAO_COMANDO = process.env.MQTT_COMMAND_TOPIC || 'devices/{device}/command';
const TOPICO_COMANDO = resolver(PADRAO_COMANDO, DEVICE);
const TOPICO_ACK = `devices/${DEVICE}/ack`;

// ── estado do solo ─────────────────────────────────────────────────────────
const ruido = (amplitude) => (Math.random() - 0.5) * 2 * amplitude;
const prender = (v) => Math.min(UMIDADE_MAX, Math.max(UMIDADE_MIN, v));

const linhas = [];
for (let id = 1; id <= N_LINHAS; id++) {
  linhas.push({
    line_id: id,
    umidade: prender(UMIDADE_INICIAL + ruido(6)),
    valvula: false,
    // Identificadores estáveis, no formato de 4 dígitos hexadecimais que o
    // equipamento real usa (ex.: A4F8).
    sensores: Array.from({ length: N_SENSORES }, (_, k) =>
      (((id * 0x1000 + k * 0x137) ^ 0x5a5a) & 0xffff)
        .toString(16)
        .toUpperCase()
        .padStart(4, '0'),
    ),
  });
}

// ── conexão ────────────────────────────────────────────────────────────────
function conexao() {
  const { IOT_ENDPOINT, IOT_CERT_PATH, IOT_KEY_PATH, IOT_CA_PATH } = process.env;

  // Existir no .env não basta: os caminhos ali apontam para dentro do
  // contêiner, então rodar o simulador direto na máquina encontrava a
  // variável definida e quebrava ao abrir o arquivo. Conferir a leitura antes
  // de escolher o IoT Core evita a falha e deixa claro o que aconteceu.
  const certificadosLegiveis =
    Boolean(IOT_ENDPOINT) &&
    [IOT_CERT_PATH, IOT_KEY_PATH, IOT_CA_PATH].every((p) => p && fs.existsSync(p));

  if (IOT_ENDPOINT && !certificadosLegiveis) {
    console.warn(
      'AVISO: IOT_ENDPOINT está definido, mas os certificados não foram\n' +
        '       encontrados nos caminhos do .env — eles valem dentro do\n' +
        '       contêiner, não aqui. Usando o broker local.\n',
    );
  }

  if (certificadosLegiveis) {
    return {
      url: `mqtts://${IOT_ENDPOINT}:8883`,
      options: {
        // Id único: o AWS IoT derruba clientes com id repetido, e o backend
        // já ocupa o prefixo ceres-backend.
        clientId: `ceres-sim-${DEVICE}-${Math.random().toString(16).slice(2, 10)}`,
        key: fs.readFileSync(IOT_KEY_PATH),
        cert: fs.readFileSync(IOT_CERT_PATH),
        ca: fs.readFileSync(IOT_CA_PATH),
        protocol: 'mqtts',
        reconnectPeriod: 3000,
        connectTimeout: 15000,
        clean: true,
      },
      rotulo: `AWS IoT Core (${IOT_ENDPOINT})`,
    };
  }

  // O MQTT_URL do .env usa o nome do serviço no Compose (mqtt://mosquitto),
  // que só resolve dentro da rede do Docker. Rodando aqui fora, --broker
  // aponta para a porta publicada.
  const url = BROKER || process.env.MQTT_URL || 'mqtt://localhost:1883';
  return {
    url,
    options: {
      clientId: `ceres-sim-${DEVICE}-${Math.random().toString(16).slice(2, 10)}`,
      reconnectPeriod: 3000,
      connectTimeout: 10000,
    },
    rotulo: `broker ${url}`,
  };
}

const { url, options, rotulo } = conexao();

console.log(`\nSimulador CERES — dispositivo ${DEVICE}`);
console.log(`  destino ......... ${rotulo}`);
console.log(`  telemetria ...... ${TOPICO_TELEMETRIA}`);
console.log(`  comandos ........ ${TOPICO_COMANDO}`);
console.log(
  `  linhas .......... ${N_LINHAS} (${N_SENSORES} sensor(es) cada)` +
    (MUDAS.size ? ` · sem sensor: ${[...MUDAS].join(', ')}` : '') +
    (ZERADAS.size ? ` · reportando zero: ${[...ZERADAS].join(', ')}` : ''),
);
console.log(
  `  ciclo ........... ${INTERVALO / 1000}s · irrigação +${IRRIGACAO}%/ciclo · evaporação -${EVAPORACAO}%/ciclo\n`,
);

if (!PADRAO_COMANDO.includes('{device}') && !PADRAO_COMANDO.includes('+')) {
  console.warn(
    `AVISO: o tópico de comando (${PADRAO_COMANDO}) não distingue o destinatário e\n` +
      `       o comando publicado pelo servidor não carrega o device_id. Se houver\n` +
      `       outro equipamento ligado ao mesmo broker, ele obedecerá aos comandos\n` +
      `       destinados a este simulador — e vice-versa.\n`,
  );
}

const cliente = mqtt.connect(url, options);
let timer = null;

cliente.on('connect', () => {
  console.log('conectado. assinando o tópico de comandos...');
  cliente.subscribe(TOPICO_COMANDO, { qos: 1 }, (err) => {
    if (err) {
      console.error('falha ao assinar comandos:', err.message);
      return;
    }
    console.log('pronto. publicando telemetria.\n');
    publicar();
    timer = setInterval(publicar, INTERVALO);
  });
});

cliente.on('error', (e) => console.error('erro MQTT:', e.message));
cliente.on('reconnect', () => console.log('reconectando...'));

// ── comandos vindos do servidor ────────────────────────────────────────────
cliente.on('message', (topico, mensagem) => {
  let cmd;
  try {
    cmd = JSON.parse(mensagem.toString());
  } catch {
    console.warn('comando ilegível:', mensagem.toString().slice(0, 80));
    return;
  }

  const linha = linhas.find((l) => l.line_id === Number(cmd.line_id));
  if (!linha) return;

  if (cmd.command === 'valve') {
    const abrir = cmd.state === 'open' || cmd.state === true;
    if (linha.valvula !== abrir) {
      linha.valvula = abrir;
      console.log(
        `  ← comando: linha ${linha.line_id} ${abrir ? 'ABRIR' : 'FECHAR'} válvula`,
      );
    }
    // Confirma a execução, como o equipamento faz.
    cliente.publish(
      TOPICO_ACK,
      JSON.stringify({
        device_id: DEVICE,
        valve: linha.line_id,
        state: abrir ? 'open' : 'closed',
        timestamp: new Date().toISOString(),
      }),
      { qos: 1 },
    );
  } else if (cmd.command === 'automation') {
    console.log(
      `  ← comando: linha ${linha.line_id} automação ${cmd.enabled ? 'ligada' : 'desligada'}` +
        (cmd.humidity_limit != null ? ` (limite ${cmd.humidity_limit}%)` : ''),
    );
  }
});

// ── telemetria ─────────────────────────────────────────────────────────────
function publicar() {
  const partes = [];

  for (const l of linhas) {
    // Válvula aberta molha o solo; fechada, ele seca. O ruído evita uma série
    // artificialmente perfeita.
    l.umidade = prender(
      l.umidade + (l.valvula ? IRRIGACAO : -EVAPORACAO) + ruido(0.15),
    );

    // Linha sem sensor instalado: o equipamento real manda a linha com a
    // lista vazia, e o servidor a descarta antes de gravar.
    if (MUDAS.has(l.line_id)) {
      partes.push({ line_id: l.line_id, avg_humidity: 0, valve_state: l.valvula, sensors: [] });
      continue;
    }

    // Sensor presente porém mudo: reporta 0, que não é medida de umidade.
    const zerada = ZERADAS.has(l.line_id);
    const sensores = l.sensores.map((id) => ({
      sensor_id: id,
      humidity: zerada ? 0 : Number(prender(l.umidade + ruido(0.8)).toFixed(1)),
    }));
    const media = zerada
      ? 0
      : Number(
          (sensores.reduce((s, x) => s + x.humidity, 0) / sensores.length).toFixed(1),
        );

    partes.push({
      line_id: l.line_id,
      avg_humidity: media,
      valve_state: l.valvula,
      sensors: sensores,
    });
  }

  const payload = {
    device_id: DEVICE,
    timestamp: new Date().toISOString(),
    rtc_synced: RTC_SYNCED,
    connectivity: { wifi: true, aws: true },
    lines: partes,
  };

  cliente.publish(TOPICO_TELEMETRIA, JSON.stringify(payload), { qos: 1 }, (err) => {
    if (err) console.error('falha ao publicar:', err.message);
  });

  const hora = new Date().toLocaleTimeString('pt-BR');
  const resumo = partes
    .map((p) => {
      const marca = MUDAS.has(p.line_id) ? '—' : ZERADAS.has(p.line_id) ? '0' : p.avg_humidity.toFixed(1);
      return `L${p.line_id}:${marca}${p.valve_state ? '↑' : ''}`;
    })
    .join('  ');
  console.log(`[${hora}] ${resumo}`);
}

// ── encerramento ───────────────────────────────────────────────────────────
function encerrar() {
  console.log('\nencerrando: fechando válvulas antes de sair.');
  if (timer) clearInterval(timer);
  for (const l of linhas) l.valvula = false;
  // Última telemetria com tudo fechado, para o sistema não guardar o
  // simulador como se tivesse deixado válvulas abertas.
  try {
    publicar();
  } catch { /* conexão já pode ter caído */ }
  cliente.end(false, {}, () => process.exit(0));
  setTimeout(() => process.exit(0), 2000).unref();
}
process.on('SIGINT', encerrar);
process.on('SIGTERM', encerrar);
