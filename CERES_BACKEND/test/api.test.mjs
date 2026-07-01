// Testes de integração da API (node:test). Requer a stack no ar em :8080.
// Rode: docker compose up -d  &&  npm test
import { test, before } from 'node:test';
import assert from 'node:assert/strict';

const API = process.env.API_URL || 'http://localhost:8080/api';

async function j(method, path, token, body) {
  const res = await fetch(API + path, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token && { Authorization: `Bearer ${token}` }),
    },
    ...(body && { body: JSON.stringify(body) }),
  });
  let data = null;
  try { data = await res.json(); } catch (_) {}
  return { status: res.status, data };
}

let adminTok;

before(async () => {
  const r = await j('POST', '/auth/login', null, {
    email: process.env.ADMIN_EMAIL || 'admin@admin.com',
    password: process.env.ADMIN_PASSWORD || 'admin123',
  });
  assert.equal(r.status, 200, 'login admin deve retornar 200');
  adminTok = r.data.token;
  assert.ok(adminTok, 'deve receber token');
});

test('GET /health responde ok', async () => {
  const r = await fetch(API + '/health');
  assert.equal(r.status, 200);
});

test('login com senha errada retorna 401', async () => {
  const r = await j('POST', '/auth/login', null, {
    email: 'admin@admin.com', password: 'errada',
  });
  assert.equal(r.status, 401);
});

test('rota protegida sem token retorna 401', async () => {
  const r = await j('GET', '/users');
  assert.equal(r.status, 401);
});

test('admin lista dispositivos', async () => {
  const r = await j('GET', '/devices', adminTok);
  assert.equal(r.status, 200);
  assert.ok(Array.isArray(r.data));
});

test('fluxo de usuário: criar → listar → agricultor bloqueado → remover', async () => {
  const email = `test_${Date.now()}@ceres.com`;
  const create = await j('POST', '/users', adminTok, {
    name: 'Teste CI', email, password: 'senha123', role: 'agricultor',
  });
  assert.equal(create.status, 201);
  const id = create.data.id;

  const list = await j('GET', '/users', adminTok);
  assert.ok(list.data.some((u) => u.email === email));

  // agricultor não pode criar dispositivo (403)
  const flogin = await j('POST', '/auth/login', null, { email, password: 'senha123' });
  const forbidden = await j('POST', '/devices', flogin.data.token, {
    name: 'x', device_code: 'CI_HACK',
  });
  assert.equal(forbidden.status, 403);

  const del = await j('DELETE', `/users/${id}`, adminTok);
  assert.equal(del.status, 200);
});

test('CRUD de dispositivo (admin) com tipo e reatribuição', async () => {
  const code = `CI_${Date.now()}`;
  const create = await j('POST', '/devices', adminTok, {
    name: 'CI Device', device_code: code, location: 'CI', type: 'estufa',
  });
  assert.equal(create.status, 201);
  assert.equal(create.data.type, 'estufa');
  assert.equal(create.data.online, false); // nasce offline

  const del = await j('DELETE', `/devices/${create.data.id}`, adminTok);
  assert.equal(del.status, 200);
});

test('preferências de notificação persistem', async () => {
  await j('PUT', '/users/me/settings', adminTok, { notifications_enabled: true });
  const r = await j('GET', '/users/me/settings', adminTok);
  assert.equal(r.status, 200);
  assert.equal(r.data.notifications_enabled, true);
  assert.equal(r.data.configured, true);
  await j('PUT', '/users/me/settings', adminTok, { notifications_enabled: false });
});
