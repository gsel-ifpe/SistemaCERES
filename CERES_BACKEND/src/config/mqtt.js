import mqtt from 'mqtt';
import dotenv from 'dotenv';
import logger from '../utils/logger.js';
dotenv.config();

const url = process.env.MQTT_URL || 'mqtt://localhost:1883';
let client = null;

export function initMQTT() {
  return new Promise((resolve, reject) => {
    client = mqtt.connect(url, {
      reconnectPeriod: 3000,
      connectTimeout: 10000,
    });

    client.on('connect', () => {
      logger.info('✅ Conectado ao broker MQTT.');
      client.subscribe('sensors/+/telemetry', { qos: 1 });
      client.subscribe('devices/+/ack', { qos: 1 });
      client.subscribe('devices/+/heartbeat', { qos: 1 });
      resolve(client);
    });

    client.on('error', (err) => {
      logger.error('❌ Erro na conexão MQTT:', err);
      reject(err);
    });
  });
}

export function getMqttClient() {
  return client;
}

export default { initMQTT, getMqttClient };