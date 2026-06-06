// src/routes/index.js
import { Router } from 'express';
import authRoutes   from './auth.routes.js';
import deviceRoutes from './device.routes.js';
import sensorRoutes from './sensor.routes.js';
import userRoutes   from './user.routes.js';
import valveRoutes  from './valve.routes.js';

const router = Router();

router.use('/auth',    authRoutes);
router.use('/devices', deviceRoutes);
router.use('/sensors', sensorRoutes);
router.use('/users',   userRoutes);
router.use('/valves',  valveRoutes);

router.get('/health', (_req, res) =>
  res.json({ status: 'ok', message: 'Smart Irrigation Backend Running' })
);

export default router;