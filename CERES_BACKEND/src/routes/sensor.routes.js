import express from 'express';
import { getRecent, getHistory } from '../controllers/sensor.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';

const router = express.Router();

router.get('/recent/:device', authMiddleware, getRecent);
router.get('/history/:device', authMiddleware, getHistory);

export default router;