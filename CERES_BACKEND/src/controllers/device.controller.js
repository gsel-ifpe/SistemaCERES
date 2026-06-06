// src/controllers/device.controller.js
import { Device } from '../models/Device.js';
import { User } from '../models/User.js';
import { serializeDevice } from '../utils/deviceStatus.js';
import { scanDeviceActivity } from '../models/SensorData.js';

const ownerInclude = {
  model: User,
  attributes: ['id', 'name', 'email'],
};

export async function createDevice(req, res) {
  try {
    const { name, device_code, location } = req.body;
    let { user_id, type } = req.body;

    if (!device_code)
      return res.status(400).json({ error: 'device_code é obrigatório.' });

    // Tipo de instalação (campo/estufa); padrão campo.
    type = type === 'estufa' ? 'estufa' : 'campo';

    // device_code tem índice UNIQUE — um device soft-deletado continua ocupando
    // o código. Buscamos incluindo os soft-deletados para poder reativá-lo.
    const existing = await Device.findOne({ where: { device_code } });
    if (existing && !existing.soft_delete)
      return res.status(409).json({ error: 'Dispositivo já cadastrado.' });

    // Se o admin informou um usuário, valida e atribui a ele.
    // Caso contrário, o dispositivo fica com o próprio admin.
    if (user_id) {
      const owner = await User.findOne({ where: { id: user_id, active: true } });
      if (!owner)
        return res.status(404).json({ error: 'Usuário destino não encontrado.' });
    } else {
      user_id = req.user.id;
    }

    let device;
    if (existing) {
      // Revive o registro soft-deletado (permite re-vincular o mesmo hardware)
      existing.name = name;
      existing.location = location;
      existing.type = type;
      existing.user_id = user_id;
      existing.status = 'inativo';
      existing.last_seen = null;
      existing.soft_delete = false;
      await existing.save();
      device = existing;
    } else {
      // Status começa SEMPRE como inativo — só fica online via MQTT (last_seen)
      device = await Device.create({
        name,
        device_code,
        location,
        type,
        user_id,
        status: 'inativo',
      });
    }

    const withOwner = await Device.findByPk(device.id, { include: ownerInclude });
    res.status(201).json(serializeDevice(withOwner));
  } catch (err) {
    console.error('createDevice error:', err);
    res.status(500).json({ error: 'Erro ao criar dispositivo.' });
  }
}

export async function listDevices(req, res) {
  try {
    // Admin e técnico veem todos; agricultor vê apenas os seus.
    const seeAll =
      req.user.role === 'administrador' || req.user.role === 'tecnico';
    const where = seeAll
      ? { soft_delete: false }
      : { user_id: req.user.id, soft_delete: false };

    const devices = await Device.findAll({
      where,
      include: ownerInclude,
      order: [['created_at', 'DESC']],
    });
    res.json(devices.map(serializeDevice));
  } catch (err) {
    res.status(500).json({ error: 'Erro ao listar dispositivos.' });
  }
}

// PATCH /api/devices/:id/assign  → reatribui o dispositivo a outro usuário
export async function assignDevice(req, res) {
  try {
    const { user_id } = req.body;
    if (!user_id)
      return res.status(400).json({ error: 'user_id é obrigatório.' });

    const device = await Device.findByPk(req.params.id);
    if (!device || device.soft_delete)
      return res.status(404).json({ error: 'Dispositivo não encontrado.' });

    const owner = await User.findOne({ where: { id: user_id, active: true } });
    if (!owner)
      return res.status(404).json({ error: 'Usuário destino não encontrado.' });

    device.user_id = user_id;
    await device.save();

    const withOwner = await Device.findByPk(device.id, { include: ownerInclude });
    res.json(serializeDevice(withOwner));
  } catch (err) {
    res.status(500).json({ error: 'Erro ao atribuir dispositivo.' });
  }
}

// GET /api/devices/discovered → device_ids que enviaram dados mas não estão cadastrados
export async function discoverDevices(req, res) {
  try {
    const activity = await scanDeviceActivity();

    const registered = await Device.findAll({
      where: { soft_delete: false },
      attributes: ['device_code'],
    });
    const regSet = new Set(registered.map((d) => d.device_code));

    const result = Object.entries(activity)
      .filter(([id]) => id && !regSet.has(id))
      .map(([device_code, last_seen]) => ({ device_code, last_seen }))
      .sort((a, b) => (b.last_seen || '').localeCompare(a.last_seen || ''));

    res.json(result);
  } catch (err) {
    console.error('discoverDevices error:', err);
    res.status(500).json({ error: 'Erro ao detectar dispositivos.' });
  }
}

export async function deleteDevice(req, res) {
  try {
    const device = await Device.findByPk(req.params.id);
    if (!device) return res.status(404).json({ error: 'Dispositivo não encontrado.' });

    device.soft_delete = true;
    device.status = 'inativo';
    await device.save();

    res.json({ message: 'Dispositivo desvinculado.' });
  } catch (err) {
    res.status(500).json({ error: 'Erro ao desvincular dispositivo.' });
  }
}

export async function getDeviceStatus(req, res) {
  try {
    const device = await Device.findOne({
      where: { device_code: req.params.code, soft_delete: false },
      include: ownerInclude,
    });
    if (!device) return res.status(404).json({ error: 'Dispositivo não encontrado.' });

    const d = serializeDevice(device);
    res.json({
      device_code: d.device_code,
      status: d.status,
      online: d.online,
      last_seen: d.last_seen,
      updated_at: d.updated_at,
    });
  } catch (err) {
    res.status(500).json({ error: 'Erro ao buscar status.' });
  }
}
