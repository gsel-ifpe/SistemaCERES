import mqtt from 'mqtt';
import fs from 'fs';
import dotenv from 'dotenv';
import logger from '../utils/logger.js';
dotenv.config();

let client = null;

// Tópicos que o backend escuta. O de telemetria é configurável caso o ESP32
// publique num tópico diferente do padrão.
const TELEMETRY_TOPIC = process.env.MQTT_TELEMETRY_TOPIC || 'sensors/+/telemetry';
const ACK_TOPIC = process.env.MQTT_ACK_TOPIC || 'devices/+/ack';
const HEARTBEAT_TOPIC = process.env.MQTT_HEARTBEAT_TOPIC || 'devices/+/heartbeat';

// Decide o destino: IoT Core (se IOT_ENDPOINT + certificados) ou broker local.
function buildConnection() {
  const endpoint = process.env.IOT_ENDPOINT;
  const certPath = process.env.IOT_CERT_PATH;
  const keyPath = process.env.IOT_KEY_PATH;
  const caPath = process.env.IOT_CA_PATH;

  if (endpoint && certPath && keyPath && caPath) {
    // AWS IoT Core via MQTT sobre TLS mútuo (porta 8883).
    return {
      url: `mqtts://${endpoint}:8883`,
      options: {
        // clientId SEMPRE único: o AWS IoT desconecta clientes com id repetido,
        // o que causa loop de reconexão se o id for fixo.
        clientId: `${process.env.IOT_CLIENT_ID || 'ceres-backend'}-${Math.random().toString(16).slice(2, 10)}`,
        key: fs.readFileSync(keyPath),
        cert: fs.readFileSync(certPath),
        ca: fs.readFileSync(caPath),
        protocol: 'mqtts',
        reconnectPeriod: 3000,
        connectTimeout: 15000,
        clean: true,
      },
      label: `AWS IoT Core (${endpoint})`,
    };
  }

  // Broker local (Mosquitto) — desenvolvimento / Opção A em rede local.
  return {
    url: process.env.MQTT_URL || 'mqtt://localhost:1883',
    options: { reconnectPeriod: 3000, connectTimeout: 10000 },
    label: process.env.MQTT_URL || 'mqtt://localhost:1883',
  };
}

export function initMQTT() {
  return new Promise((resolve) => {
    const { url, options, label } = buildConnection();
    logger.info(`Conectando ao broker MQTT: ${label}`);
    // Os dois tópicos no log de subida. Um MQTT_COMMAND_TOPIC errado não gera
    // erro em lugar nenhum — o publish é aceito e o comando some num tópico
    // sem ouvinte —, então a única forma de perceber é ver o valor em uso.
    logger.info(`Telemetria (assina): ${TELEMETRY_TOPIC}`);
    logger.info(`Comandos (publica): ${COMMAND_TOPIC}`);
    avisarTopicoCompartilhado();

    client = mqtt.connect(url, options);

    client.on('connect', () => {
      logger.info(`✅ Conectado ao broker MQTT (${label}).`);
      // Se o filtro de telemetria é "#", ele já cobre ack/heartbeat — evita
      // assinaturas redundantes (cada subscribe é um ponto de negação de política).
      const topics = TELEMETRY_TOPIC === '#'
        ? ['#']
        : [TELEMETRY_TOPIC, ACK_TOPIC, HEARTBEAT_TOPIC];
      topics.forEach((t) =>
        client.subscribe(t, { qos: 1 }, (err, granted) => {
          if (err) logger.error(`❌ Falha ao assinar ${t}: ${err.message}`);
          else logger.info(`Assinado: ${(granted || []).map((g) => `${g.topic}(qos${g.qos})`).join(', ') || t}`);
        }));
    });

    client.on('error', (err) => {
      logger.error(`❌ Erro MQTT: ${err.message}`);
    });

    client.on('close', () => logger.warn('MQTT conexão fechada (close).'));
    client.on('reconnect', () => logger.warn('MQTT reconectando...'));

    // Resolve já com o cliente criado (não bloqueia o boot esperando o connect),
    // assim o servidor sobe mesmo se o broker demorar/estiver instável.
    resolve(client);
  });
}

export function getMqttClient() {
  return client;
}

// Tópico onde o backend publica comandos para o dispositivo.
// Configurável para acompanhar o tópico que o firmware já assina:
//   MQTT_COMMAND_TOPIC=devices/{device}/command   (padrão)
//   MQTT_COMMAND_TOPIC=ceres/{device}/cmd         (exemplo alternativo)
// O marcador {device} é substituído pelo device_code.
//
// SEM o marcador, o tópico é COMPARTILHADO: todo equipamento ligado ao broker
// recebe todo comando, e cabe ao firmware descartar o que não é seu pelo
// campo device_id do corpo. Isolar por tópico é mais seguro — a política do
// certificado passa a impedir que um equipamento sequer escute os comandos
// dos outros.
const COMMAND_TOPIC = process.env.MQTT_COMMAND_TOPIC || 'devices/{device}/command';
const TOPICO_COMPARTILHADO = !COMMAND_TOPIC.includes('{device}');

export function commandTopic(device_code) {
  return COMMAND_TOPIC.replace('{device}', device_code);
}

/// Publica um comando para o dispositivo. Retorna false se o broker estiver
/// indisponível (o chamador decide como reportar).
///
/// O device_id é carimbado aqui, e não em cada chamador, para que nenhum
/// comando saia sem destinatário declarado. Num tópico compartilhado é a
/// única coisa que permite ao firmware saber que a mensagem é para ele.
export function publishCommand(device_code, payload) {
  if (!client || !client.connected) return false;
  // device_id por último de propósito: o destinatário vem do argumento, que é
  // o mesmo usado para montar o tópico. Se viesse antes, um payload com
  // device_id próprio sobreporia o alvo real e o firmware descartaria (ou
  // pior, outro equipamento aceitaria) o comando.
  const corpo = { ...payload, device_id: device_code };
  client.publish(commandTopic(device_code), JSON.stringify(corpo), { qos: 1 });
  return true;
}

/// Avisa, uma vez na subida, que o tópico configurado não separa
/// destinatários. Fica no log de produção porque a consequência é física:
/// abrir a válvula de um produtor abre a de todos.
export function avisarTopicoCompartilhado() {
  if (!TOPICO_COMPARTILHADO) return;
  logger.warn(
    `MQTT_COMMAND_TOPIC="${COMMAND_TOPIC}" não contém {device}: o tópico de ` +
      'comandos é compartilhado. Todo equipamento ligado ao broker recebe todo ' +
      'comando e só não o executa se o firmware conferir o device_id do corpo. ' +
      'Para isolar de fato, use algo como "ceres/irrigacao/comandos/{device}" e ' +
      'atualize a política do certificado e o firmware.',
  );
}

export default {
  initMQTT, getMqttClient, commandTopic, publishCommand, avisarTopicoCompartilhado,
};
