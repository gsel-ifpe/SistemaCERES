// src/controllers/user.controller.js
import { User } from '../models/User.js';
import { UserSettings } from '../models/UserSettings.js';
import bcrypt from 'bcrypt';

export async function getMySettings(req, res) {
  try {
    const [s] = await UserSettings.findOrCreate({ where: { user_id: req.user.id } });
    res.json(s);
  } catch (err) {
    res.status(500).json({ error: 'Erro ao buscar preferências.' });
  }
}

export async function updateMySettings(req, res) {
  try {
    const [s] = await UserSettings.findOrCreate({ where: { user_id: req.user.id } });
    const { notifications_enabled, device_offline, valve_open } = req.body;
    if (notifications_enabled !== undefined) s.notifications_enabled = notifications_enabled;
    if (device_offline !== undefined) s.device_offline = device_offline;
    if (valve_open !== undefined) s.valve_open = valve_open;
    s.configured = true;
    await s.save();
    res.json(s);
  } catch (err) {
    res.status(500).json({ error: 'Erro ao salvar preferências.' });
  }
}

export async function listUsers(req, res) {
  try {
    const users = await User.findAll({
      where: { active: true },
      attributes: ['id', 'name', 'email', 'role', 'must_change_password', 'created_at'],
      order: [['created_at', 'DESC']],
    });
    res.json(users);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Erro ao listar usuários.' });
  }
}

export async function createUser(req, res) {
  try {
    const { name, email, password } = req.body;
    let { role } = req.body;

    if (!name || !email || !password)
      return res.status(400).json({ error: 'Nome, email e senha são obrigatórios.' });

    if (password.length < 6)
      return res.status(400).json({ error: 'Senha deve ter no mínimo 6 caracteres.' });

    // Papel permitido na criação: agricultor (padrão) ou técnico.
    role = role === 'tecnico' ? 'tecnico' : 'agricultor';

    const exists = await User.findOne({ where: { email } });
    if (exists)
      return res.status(409).json({ error: 'Email já cadastrado.' });

    const password_hash = await bcrypt.hash(password, 10);

    const user = await User.create({
      name,
      email,
      password_hash,
      role,
      active: true,
      must_change_password: true,
    });

    res.status(201).json({
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
      must_change_password: user.must_change_password,
      created_at: user.created_at,
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Erro ao criar usuário.' });
  }
}

export async function deleteUser(req, res) {
  try {
    const user = await User.findByPk(req.params.id);
    if (!user)
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    if (user.role === 'administrador')
      return res.status(403).json({ error: 'Não é possível remover o administrador.' });

    user.active = false;
    await user.save();
    res.json({ message: 'Usuário removido.' });
  } catch (err) {
    res.status(500).json({ error: 'Erro ao remover usuário.' });
  }
}

export async function resetPassword(req, res) {
  try {
    const { newPassword } = req.body;
    if (!newPassword)
      return res.status(400).json({ error: 'newPassword é obrigatório.' });
    if (newPassword.length < 6)
      return res.status(400).json({ error: 'Senha deve ter no mínimo 6 caracteres.' });

    const user = await User.findByPk(req.params.id);
    if (!user)
      return res.status(404).json({ error: 'Usuário não encontrado.' });

    user.password_hash = await bcrypt.hash(newPassword, 10);
    user.must_change_password = true;
    await user.save();

    res.json({ message: 'Senha resetada com sucesso.' });
  } catch (err) {
    res.status(500).json({ error: 'Erro ao resetar senha.' });
  }
}

export async function updateMe(req, res) {
  try {
    const { name } = req.body;
    if (!name || !name.trim())
      return res.status(400).json({ error: 'Nome é obrigatório.' });

    const user = await User.findByPk(req.user.id);
    if (!user)
      return res.status(404).json({ error: 'Usuário não encontrado.' });

    user.name = name.trim();
    await user.save();

    res.json({
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
      must_change_password: user.must_change_password,
      created_at: user.created_at,
    });
  } catch (err) {
    res.status(500).json({ error: 'Erro ao atualizar perfil.' });
  }
}

export async function getMe(req, res) {
  try {
    const user = await User.findByPk(req.user.id, {
      attributes: ['id', 'name', 'email', 'role', 'must_change_password', 'created_at'],
    });
    if (!user)
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    res.json(user);
  } catch (err) {
    res.status(500).json({ error: 'Erro ao buscar perfil.' });
  }
}