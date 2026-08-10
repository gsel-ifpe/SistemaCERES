// src/routes/user.routes.js
import express from 'express';
import { listUsers, createUser, deleteUser, resetPassword, getMe, updateMe, getMySettings, updateMySettings } from '../controllers/user.controller.js';
import authMiddleware, { requireAdmin } from '../middleware/authMiddleware.js';
import { validar, texto, email, senha, umDe, booleano } from '../middleware/validate.js';

const router = express.Router();

// Papéis atribuíveis na criação. "administrador" fica de fora de propósito:
// o controlador já o rebaixava em silêncio para agricultor, e recusar em alto
// e bom som é melhor que conceder algo diferente do que foi pedido.
const PAPEIS_CRIAVEIS = ['tecnico', 'agricultor'];

router.get('/me', authMiddleware, getMe);

// Só o nome é editável aqui. Sem o modo estrito, um agricultor poderia
// mandar {"role":"administrador"} nesta rota e contar com a sorte de o
// controlador repassar o corpo inteiro ao modelo.
router.put(
  '/me',
  authMiddleware,
  validar({ name: { regra: texto({ min: 2, max: 120 }), obrigatorio: true } }),
  updateMe,
);

router.get('/me/settings', authMiddleware, getMySettings);
router.put(
  '/me/settings',
  authMiddleware,
  // Os três alternam de forma independente: o app manda só o que mudou.
  validar({
    notifications_enabled: { regra: booleano() },
    device_offline: { regra: booleano() },
    valve_open: { regra: booleano() },
  }),
  updateMySettings,
);

router.get('/', authMiddleware, requireAdmin, listUsers);

router.post(
  '/',
  authMiddleware,
  requireAdmin,
  validar({
    name: { regra: texto({ min: 2, max: 120 }), obrigatorio: true },
    email: { regra: email(), obrigatorio: true },
    password: { regra: senha(), obrigatorio: true },
    // Ausente vira agricultor, como já fazia o controlador.
    role: { regra: umDe(PAPEIS_CRIAVEIS) },
  }),
  createUser,
);

router.delete('/:id', authMiddleware, requireAdmin, deleteUser);

router.put(
  '/:id/reset-password',
  authMiddleware,
  requireAdmin,
  validar({ newPassword: { regra: senha(), obrigatorio: true } }),
  resetPassword,
);

export default router;
