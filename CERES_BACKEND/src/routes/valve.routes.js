// src/routes/valve.routes.js
import express from 'express';
import { getValves, sendValveCommand, setAutomation } from '../controllers/valve.controller.js';
import authMiddleware from '../middleware/authMiddleware.js';
import authorizeDevice from '../middleware/authorizeDevice.js';
import { validar, inteiro, numero, booleano } from '../middleware/validate.js';

const router = express.Router();

// Uma instalação real tem poucas linhas; o teto evita que um line_id
// arbitrário crie configurações infinitas e vire comando MQTT sem sentido.
const LINHA = inteiro({ min: 1, max: 64 });

router.get('/:device_code', authMiddleware, authorizeDevice(), getValves);

router.post(
  '/:device_code/command',
  authMiddleware,
  authorizeDevice(),
  validar({
    line_id: { regra: LINHA, obrigatorio: true },
    valve_state: { regra: booleano(), obrigatorio: true },
  }),
  sendValveCommand,
);

router.put(
  '/:device_code/automation',
  authMiddleware,
  authorizeDevice(),
  validar({
    line_id: { regra: LINHA, obrigatorio: true },
    automation_enabled: { regra: booleano() },
    // Umidade é percentual: fora de 0–100 o limite nunca seria cruzado, e a
    // automação ficaria presa ligando ou desligando para sempre.
    // A ordem entre mínimo e máximo é conferida no controller, que enxerga
    // também o valor já gravado quando só um dos dois vem na requisição.
    humidity_min: { regra: numero({ min: 0, max: 100 }) },
    humidity_max: { regra: numero({ min: 0, max: 100 }) },
    // Campo antigo, de limite único. Aceito para não quebrar aplicativo
    // desatualizado; o controller o converte na faixa equivalente.
    humidity_limit: { regra: numero({ min: 0, max: 100 }) },
  }),
  setAutomation,
);

export default router;
