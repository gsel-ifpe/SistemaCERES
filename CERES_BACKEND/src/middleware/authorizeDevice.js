// src/middleware/authorizeDevice.js
import { Device } from '../models/Device.js';
import logger from '../utils/logger.js';

// Papéis com visão sobre todo o parque — mesma regra já aplicada em
// listDevices ("Admin e técnico veem todos; agricultor vê apenas os seus").
const VE_TODOS = new Set(['administrador', 'tecnico']);

/**
 * Garante que o usuário autenticado pode operar o dispositivo indicado na
 * rota. Deve vir SEMPRE depois de authMiddleware, que popula req.user.
 *
 * O authMiddleware só responde "quem é você?"; sem esta verificação qualquer
 * usuário autenticado alcança o dispositivo de qualquer outro apenas trocando
 * o código na URL.
 *
 * @param {string} param nome do parâmetro de rota que carrega o device_code
 */
export default function authorizeDevice(param = 'device_code') {
  return async function (req, res, next) {
    try {
      const codigo = req.params[param];
      if (!codigo) {
        return res.status(400).json({ error: 'Dispositivo não informado.' });
      }

      const device = await Device.findOne({
        where: { device_code: codigo, soft_delete: false },
      });

      // Inexistente e alheio devolvem a MESMA resposta de propósito: um 403 no
      // segundo caso confirmaria, a quem não deveria saber, que aquele código
      // de dispositivo existe.
      const proibido =
        !device ||
        (!VE_TODOS.has(req.user?.role) && device.user_id !== req.user?.id);

      if (proibido) {
        logger.warn(
          `Acesso negado ao dispositivo ${codigo} — usuário ${req.user?.id} (${req.user?.role})`,
        );
        return res.status(404).json({ error: 'Dispositivo não encontrado.' });
      }

      req.device = device;
      next();
    } catch (err) {
      logger.error('authorizeDevice error:', err);
      res.status(500).json({ error: 'Erro ao verificar permissão do dispositivo.' });
    }
  };
}
