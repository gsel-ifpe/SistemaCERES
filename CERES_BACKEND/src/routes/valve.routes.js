// src/routes/valve.routes.js
import express from 'express';
import { getValves, sendValveCommand, setAutomation } from '../controllers/valve.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';

const router = express.Router();

router.get('/:device_code',             authMiddleware, getValves);
router.post('/:device_code/command',    authMiddleware, sendValveCommand);
router.put('/:device_code/automation',  authMiddleware, setAutomation);

export default router;