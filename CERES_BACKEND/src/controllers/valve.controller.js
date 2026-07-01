// src/controllers/valve.controller.js
import { ValveConfig } from '../models/ValveConfig.js';
import { Device } from '../models/Device.js';
import { getMqttClient } from '../config/mqtt.js';
import { setCfg } from '../utils/valveCache.js';
import logger from '../utils/logger.js';

// GET /api/valves/:device_code
export async function getValves(req, res) {
  try {
    const { device_code } = req.params;

    // Garante que o device existe e pertence ao usuário
    const where =
      req.user.role === 'administrador'
        ? { device_code, soft_delete: false }
        : { device_code, user_id: req.user.id, soft_delete: false };

    const device = await Device.findOne({ where });
    if (!device) return res.status(404).json({ error: 'Dispositivo não encontrado.' });

    const configs = await ValveConfig.findAll({ where: { device_code }, order: [['line_id', 'ASC']] });

    // Se ainda não existem configs, retorna 3 linhas com padrão
    if (configs.length === 0) {
      const defaults = [1, 2, 3].map((line_id) => ({
        line_id,
        valve_state: false,
        automation_enabled: false,
        humidity_limit: 40.0,
        device_code,
      }));
      return res.json(defaults);
    }

    res.json(configs);
  } catch (err) {
    logger.error('getValves error:', err);
    res.status(500).json({ error: 'Erro ao buscar configuração das válvulas.' });
  }
}

// POST /api/valves/:device_code/command
export async function sendValveCommand(req, res) {
  try {
    const { device_code } = req.params;
    const { line_id, valve_state } = req.body;

    if (line_id === undefined || valve_state === undefined)
      return res.status(400).json({ error: 'line_id e valve_state são obrigatórios.' });

    // Upsert no banco
    const [config] = await ValveConfig.findOrCreate({
      where: { device_code, line_id },
      defaults: { valve_state, humidity_limit: 40.0, automation_enabled: false },
    });
    config.valve_state = valve_state;
    await config.save();
    setCfg(device_code, line_id, { valve_state });

    // Publica MQTT para o device físico
    const client = getMqttClient();
    if (client && client.connected) {
      const payload = JSON.stringify({
        command: 'valve',
        line_id,
        state: valve_state ? 'open' : 'closed',
        timestamp: new Date().toISOString(),
      });
      client.publish(`devices/${device_code}/command`, payload, { qos: 1 });
      logger.info(`Comando válvula enviado: ${device_code} linha ${line_id} → ${valve_state}`);
    }

    res.json({ ok: true, line_id, valve_state });
  } catch (err) {
    logger.error('sendValveCommand error:', err);
    res.status(500).json({ error: 'Erro ao enviar comando.' });
  }
}

// PUT /api/valves/:device_code/automation
export async function setAutomation(req, res) {
  try {
    const { device_code } = req.params;
    const { line_id, automation_enabled, humidity_limit } = req.body;

    if (line_id === undefined)
      return res.status(400).json({ error: 'line_id é obrigatório.' });

    const [config] = await ValveConfig.findOrCreate({
      where: { device_code, line_id },
      defaults: { valve_state: false, humidity_limit: 40.0, automation_enabled: false },
    });

    if (automation_enabled !== undefined) config.automation_enabled = automation_enabled;
    if (humidity_limit !== undefined) config.humidity_limit = humidity_limit;
    await config.save();
    setCfg(device_code, line_id, {
      automation_enabled: config.automation_enabled,
      humidity_limit: config.humidity_limit,
    });

    // Publica config de automação para o device
    const client = getMqttClient();
    if (client && client.connected) {
      client.publish(
        `devices/${device_code}/command`,
        JSON.stringify({
          command: 'automation',
          line_id,
          enabled: config.automation_enabled,
          humidity_limit: config.humidity_limit,
        }),
        { qos: 1 }
      );
    }

    res.json({ ok: true, line_id, automation_enabled: config.automation_enabled, humidity_limit: config.humidity_limit });
  } catch (err) {
    logger.error('setAutomation error:', err);
    res.status(500).json({ error: 'Erro ao salvar automação.' });
  }
}