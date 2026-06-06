import jwt from 'jsonwebtoken';
import dotenv from 'dotenv';
dotenv.config();

export default function authMiddleware(req, res, next) {
  const auth = req.headers.authorization;
  if (!auth || !auth.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Token não fornecido.' });
  }

  const token = auth.split(' ')[1];
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    req.user = decoded;
    next();
  } catch (err) {
    return res.status(401).json({ error: 'Token inválido ou expirado.' });
  }
}

export function requireAdmin(req, res, next) {
  if (req.user?.role !== 'administrador') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador.' });
  }
  next();
}

// Admin OU técnico — pode gerenciar/cadastrar dispositivos no campo.
export function requireAdminOrTech(req, res, next) {
  const role = req.user?.role;
  if (role !== 'administrador' && role !== 'tecnico') {
    return res.status(403).json({ error: 'Acesso restrito a administrador ou técnico.' });
  }
  next();
}