import bcrypt from 'bcrypt';
import { User } from '../models/User.js';
import logger from './logger.js';
import dotenv from 'dotenv';
dotenv.config();

export async function seedAdmin() {
  const email = process.env.ADMIN_EMAIL;
  const pwd = process.env.ADMIN_PASSWORD;

  if (!email || !pwd) {
    logger.warn('ADMIN_EMAIL ou ADMIN_PASSWORD não definidos. Seed ignorado.');
    return;
  }

  const existing = await User.findOne({ where: { email } });
  if (existing) {
    logger.info('Admin já existe, seed ignorado.');
    return;
  }

  const hash = await bcrypt.hash(pwd, 10);
  await User.create({
    name: 'Administrator',
    email,
    password_hash: hash,
    role: 'administrador',
    must_change_password: false,
  });

  logger.info('✅ Admin criado com sucesso.');
}