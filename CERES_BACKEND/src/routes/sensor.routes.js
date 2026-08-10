import express from 'express';
import { getRecent, getHistory } from '../controllers/sensor.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';
import authorizeDevice from '../middleware/authorizeDevice.js';

const router = express.Router();

router.get('/recent/:device', authMiddleware, authorizeDevice('device'), getRecent);
router.get('/history/:device', authMiddleware, authorizeDevice('device'), getHistory);

export default router;
