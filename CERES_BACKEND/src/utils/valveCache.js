// src/utils/valveCache.js
// Cache em memória das configs de válvula por linha, compartilhado entre o
// mqttHandler (automação server-side) e o valve.controller (alterações do app).
// Evita SELECT no Postgres a cada telemetria e mantém a automação coerente.
const _cache = new Map(); // `${device_code}:${line_id}` -> { valve_state, automation_enabled, humidity_limit }

const k = (dc, l) => `${dc}:${l}`;

export function getCfg(device_code, line_id) {
  return _cache.get(k(device_code, line_id));
}

export function setCfg(device_code, line_id, patch) {
  const cur = _cache.get(k(device_code, line_id)) || {};
  _cache.set(k(device_code, line_id), { ...cur, ...patch });
}
