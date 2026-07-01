import express from 'express';
import { login, changePassword } from '../controllers/auth.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';
import { rateLimit } from '../middleware/rateLimit.js';

const router = express.Router();

// Anti-força-bruta: no máx. 10 tentativas de login por IP a cada 60s.
const loginLimiter = rateLimit({ windowMs: 60_000, max: 10 });

router.post('/login', loginLimiter, login);
router.put('/change-password', authMiddleware, changePassword);

export default router;