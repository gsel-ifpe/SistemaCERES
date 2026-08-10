import express from 'express';
import { createDevice, listDevices, deleteDevice, assignDevice, getDeviceStatus, discoverDevices } from '../controllers/device.controller.js';
import authMiddleware, { requireAdmin, requireAdminOrTech } from '../middleware/authMiddleware.js';
import authorizeDevice from '../middleware/authorizeDevice.js';
import { validar, texto, inteiro, umDe } from '../middleware/validate.js';

const router = express.Router();

router.get('/', authMiddleware, listDevices);
router.get('/discovered', authMiddleware, requireAdminOrTech, discoverDevices);
router.get('/:code/status', authMiddleware, authorizeDevice('code'), getDeviceStatus);

router.post(
  '/',
  authMiddleware,
  requireAdminOrTech,
  validar({
    name: { regra: texto({ min: 1, max: 120 }), obrigatorio: true },
    // O código vira parte de tópico MQTT e de chave de partição no DynamoDB.
    // Restringir o alfabeto evita curinga ('+', '#') e separador ('/') dentro
    // do próprio identificador.
    device_code: {
      regra: (v) => {
        const r = texto({ min: 2, max: 64 })(v);
        if (!r.ok) return r;
        return /^[A-Za-z0-9_-]+$/.test(r.valor)
          ? r
          : { ok: false, erro: 'use apenas letras, números, hífen e sublinhado' };
      },
      obrigatorio: true,
    },
    location: { regra: texto({ min: 1, max: 160 }) },
    type: { regra: umDe(['campo', 'estufa']) },
    user_id: { regra: inteiro({ min: 1 }) },
  }),
  createDevice,
);

router.patch(
  '/:id/assign',
  authMiddleware,
  requireAdminOrTech,
  validar({ user_id: { regra: inteiro({ min: 1 }), obrigatorio: true } }),
  assignDevice,
);

router.delete('/:id', authMiddleware, requireAdmin, deleteDevice);

export default router;
