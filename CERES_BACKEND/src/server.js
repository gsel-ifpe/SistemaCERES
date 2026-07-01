import http from 'http';
import { Server as SocketIOServer } from 'socket.io';
import app from './app.js';
import { connectPostgres, connectDynamo } from './config/db.js';
import { initMQTT } from './config/mqtt.js';
import { seedAdmin } from './utils/seedAdmin.js';
import { setIO } from './config/socket.js';
import logger from './utils/logger.js';

const PORT = process.env.PORT || 8080;

const server = http.createServer(app);

export const io = new SocketIOServer(server, {
  cors: { origin: '*', methods: ['GET', 'POST'] },
});

setIO(io);

io.on('connection', (socket) => {
  // Cliente se inscreve/desinscreve na sala de um device para receber
  // a telemetria em tempo real apenas do que está olhando.
  socket.on('subscribe', (deviceId) => {
    if (deviceId) socket.join(`device:${deviceId}`);
  });
  socket.on('unsubscribe', (deviceId) => {
    if (deviceId) socket.leave(`device:${deviceId}`);
  });
});

(async () => {
  try {
    await connectPostgres();
    await connectDynamo();
    await initMQTT();
    await import('./mqtt/mqttHandler.js');
    await seedAdmin();
    logger.info('✅ Todas as conexões estabelecidas com sucesso.');

    server.listen(PORT, () => {
      logger.info(`🚀 Servidor rodando em http://localhost:${PORT}`);
    });
  } catch (error) {
    logger.error('❌ Erro ao iniciar conexões:', error);
    process.exit(1);
  }
})();

export default server;