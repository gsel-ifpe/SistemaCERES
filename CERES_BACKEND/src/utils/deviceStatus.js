// src/utils/deviceStatus.js
//
// Fonte única de verdade para "o device está online?".
// Online = recebemos telemetria/heartbeat há menos de OFFLINE_TIMEOUT_MS.
// Derivar do last_seen (em vez de gravar "online" fixo no banco) garante que
// reinícios do servidor não deixem dispositivos presos como online.

export const OFFLINE_TIMEOUT_MS = 60_000;

export function isOnline(lastSeen) {
  if (!lastSeen) return false;
  const ts = lastSeen instanceof Date ? lastSeen.getTime() : new Date(lastSeen).getTime();
  if (Number.isNaN(ts)) return false;
  return Date.now() - ts < OFFLINE_TIMEOUT_MS;
}

// Recebe uma instância Sequelize do Device e devolve um objeto plano
// com o status já calculado e o dono (se carregado via include).
export function serializeDevice(device) {
  const d = device.toJSON ? device.toJSON() : device;
  const online = isOnline(d.last_seen);
  return {
    ...d,
    status: online ? 'online' : 'inativo',
    online,
    owner: d.User
      ? { id: d.User.id, name: d.User.name, email: d.User.email }
      : null,
  };
}
