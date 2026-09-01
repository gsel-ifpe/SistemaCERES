// src/controllers/valve.controller.js
import { ValveConfig } from '../models/ValveConfig.js';
import { getMqttClient, publishCommand, commandTopic } from '../config/mqtt.js';
import { setCfg } from '../utils/valveCache.js';
import logger from '../utils/logger.js';

// GET /api/valves/:device_code
export async function getValves(req, res) {
  try {
    const { device_code } = req.params;

    // Existência e propriedade já garantidas por authorizeDevice (req.device).
    const configs = await ValveConfig.findAll({ where: { device_code }, order: [['line_id', 'ASC']] });

    // Se ainda não existem configs, retorna 3 linhas com padrão
    if (configs.length === 0) {
      const defaults = [1, 2, 3].map((line_id) => ({
        line_id,
        valve_state: false,
        automation_enabled: false,
        humidity_min: 40.0,
        humidity_max: 43.0,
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
    const enviado = publishCommand(device_code, {
      command: 'valve',
      line_id,
      state: valve_state ? 'open' : 'closed',
      timestamp: new Date().toISOString(),
    });
    if (enviado) {
      logger.info(`Comando válvula enviado em ${commandTopic(device_code)}: linha ${line_id} → ${valve_state}`);
    } else {
      logger.warn(`Broker indisponível: comando de válvula não enviado (${device_code} linha ${line_id})`);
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
    const { line_id, automation_enabled, humidity_min, humidity_max, humidity_limit } = req.body;

    if (line_id === undefined)
      return res.status(400).json({ error: 'line_id é obrigatório.' });

    const [config] = await ValveConfig.findOrCreate({
      where: { device_code, line_id },
      defaults: {
        valve_state: false,
        automation_enabled: false,
        humidity_min: 40.0,
        humidity_max: 43.0,
        humidity_limit: 40.0,
      },
    });

    if (automation_enabled !== undefined) config.automation_enabled = automation_enabled;
    if (humidity_min !== undefined) config.humidity_min = humidity_min;
    if (humidity_max !== undefined) config.humidity_max = humidity_max;

    // Aplicativo desatualizado ainda manda o limite único: converte para a
    // faixa equivalente em vez de recusar, para não travar quem não atualizou.
    if (humidity_limit !== undefined && humidity_min === undefined && humidity_max === undefined) {
      config.humidity_limit = humidity_limit;
      config.humidity_min = humidity_limit;
      config.humidity_max = humidity_limit + 3;
    }

    // Máximo abaixo do mínimo não tem zona morta: a válvula abriria e fecharia
    // na mesma leitura, batendo o atuador. Recusar é melhor que oscilar.
    if (config.humidity_max <= config.humidity_min) {
      return res.status(400).json({
        error: 'humidity_max precisa ser maior que humidity_min.',
        humidity_min: config.humidity_min,
        humidity_max: config.humidity_max,
      });
    }

    await config.save();
    setCfg(device_code, line_id, {
      automation_enabled: config.automation_enabled,
      humidity_min: config.humidity_min,
      humidity_max: config.humidity_max,
    });

    // A decisão de abrir e fechar é do servidor, sempre. O 'enabled: false'
    // desliga a automação local do equipamento de propósito: com as duas
    // ligadas, cada uma decide por um critério e a válvula oscila entre elas.
    // Quem liga e desliga a automação é o aplicativo, e ela roda aqui.
    publishCommand(device_code, {
      command: 'automation',
      line_id,
      enabled: false,
    });

    res.json({
      ok: true,
      line_id,
      automation_enabled: config.automation_enabled,
      humidity_min: config.humidity_min,
      humidity_max: config.humidity_max,
    });
  } catch (err) {
    logger.error('setAutomation error:', err);
    res.status(500).json({ error: 'Erro ao salvar automação.' });
  }
}