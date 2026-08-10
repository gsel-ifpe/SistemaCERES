import express from 'express';
import { createDevice, listDevices, deleteDevice, assignDevice, getDeviceStatus, discoverDevices } from '../controllers/device.controller.js';
import authMiddleware, { requireAdmin, requireAdminOrTech } from '../middleware/authMiddleware.js';
import authorizeDevice from '../middleware/authorizeDevice.js';

const router = express.Router();

router.get('/', authMiddleware, listDevices);
router.get('/discovered', authMiddleware, requireAdminOrTech, discoverDevices);
router.get('/:code/status', authMiddleware, authorizeDevice('code'), getDeviceStatus);
router.post('/', authMiddleware, requireAdminOrTech, createDevice);
router.patch('/:id/assign', authMiddleware, requireAdminOrTech, assignDevice);
router.delete('/:id', authMiddleware, requireAdmin, deleteDevice);

export default router;