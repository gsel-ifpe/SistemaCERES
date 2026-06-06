import { querySensorData } from '../models/SensorData.js';

export async function getRecent(req, res) {
  try {
    const { device } = req.params;
    const limit = parseInt(req.query.limit) || 50;

    const items = await querySensorData({ device_id: device, limit });
    res.json(items);
  } catch (err) {
    res.status(500).json({ error: 'Erro ao buscar leituras.' });
  }
}

export async function getHistory(req, res) {
  try {
    const { device } = req.params;
    const { start, end } = req.query;

    const items = await querySensorData({
      device_id: device,
      start,
      end,
      limit: 1000,
    });

    res.json(items);
  } catch (err) {
    res.status(500).json({ error: 'Erro ao buscar histórico.' });
  }
}