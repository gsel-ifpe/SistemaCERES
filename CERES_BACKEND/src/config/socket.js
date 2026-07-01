// src/config/socket.js
// Ponte para emitir eventos em tempo real via Socket.IO sem acoplar o
// mqttHandler ao server.js (evita import circular).
let _io = null;

export function setIO(io) {
  _io = io;
}

// Emite a telemetria para quem estiver inscrito na sala do device.
export function emitTelemetry(device_id, data) {
  if (!_io || !device_id) return;
  _io.to(`device:${device_id}`).emit('telemetry', data);
}

// Emite mudança de status (online/offline) para a sala do device.
export function emitStatus(device_id, status) {
  if (!_io || !device_id) return;
  _io.to(`device:${device_id}`).emit('status', { device_id, status });
}
