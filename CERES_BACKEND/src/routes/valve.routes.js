// src/routes/valve.routes.js
import express from 'express';
import { getValves, sendValveCommand, setAutomation } from '../controllers/valve.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';
import authorizeDevice from '../middleware/authorizeDevice.js';

const router = express.Router();

router.get('/:device_code',             authMiddleware, authorizeDevice(), getValves);
router.post('/:device_code/command',    authMiddleware, authorizeDevice(), sendValveCommand);
router.put('/:device_code/automation',  authMiddleware, authorizeDevice(), setAutomation);

export default router;
