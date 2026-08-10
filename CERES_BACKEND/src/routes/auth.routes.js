import express from 'express';
import { login, changePassword } from '../controllers/auth.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';
import { rateLimit } from '../middleware/rateLimit.js';
import { validar, texto, senha } from '../middleware/validate.js';

const router = express.Router();

// Anti-força-bruta: no máx. 10 tentativas de login por IP a cada 60s.
const loginLimiter = rateLimit({ windowMs: 60_000, max: 10 });

router.post(
  '/login',
  loginLimiter,
  // Aqui só se checa forma e tamanho, sem exigir formato de e-mail: uma conta
  // antiga cujo endereço não passe na expressão regular ficaria trancada para
  // fora. Validar formato no login não acrescenta segurança — quem decide é a
  // comparação do resumo criptográfico.
  validar({
    email: { regra: texto({ min: 3, max: 254 }), obrigatorio: true },
    // Sem mínimo: senha curta é rejeitada pela comparação, não pelo formato.
    // O teto existe porque o custo do bcrypt cresce com o tamanho da entrada.
    password: { regra: texto({ min: 1, max: 200, aparar: false }), obrigatorio: true },
  }),
  login,
);

router.put(
  '/change-password',
  authMiddleware,
  validar({
    currentPassword: { regra: texto({ min: 1, max: 200, aparar: false }), obrigatorio: true },
    newPassword: { regra: senha(), obrigatorio: true },
  }),
  changePassword,
);

export default router;
