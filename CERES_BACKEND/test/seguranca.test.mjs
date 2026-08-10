// Testes de segurança da API: autorização por dispositivo e validação de
// entrada, contra a stack no ar.
//
//   docker compose up -d  &&  npm test
//
// Cria dois agricultores com um dispositivo cada e verifica que nenhum
// alcança o equipamento do outro. Tudo que é criado aqui é removido no fim.
import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';

const API = process.env.API_URL || 'http://localhost:8080/api';

async function req(metodo, caminho, token, corpo) {
  const res = await fetch(API + caminho, {
    method: metodo,
    headers: {
      'Content-Type': 'application/json',
      ...(token && { Authorization: `Bearer ${token}` }),
    },
    ...(corpo !== undefined && { body: JSON.stringify(corpo) }),
  });
  let data = null;
  try { data = await res.json(); } catch { /* resposta sem corpo */ }
  return { status: res.status, data };
}

const marca = Date.now();
let admin;
const ana = { email: `ana_${marca}@ceres.test`, senha: 'senha123', code: `SEC_A_${marca}` };
const bruno = { email: `bruno_${marca}@ceres.test`, senha: 'senha123', code: `SEC_B_${marca}` };

async function criarAgricultorComDispositivo(p) {
  const u = await req('POST', '/users', admin, {
    name: 'Teste Segurança', email: p.email, password: p.senha, role: 'agricultor',
  });
  assert.equal(u.status, 201, `criar usuário: ${JSON.stringify(u.data)}`);
  p.userId = u.data.id;

  const d = await req('POST', '/devices', admin, {
    name: 'Equipamento de teste', device_code: p.code, user_id: p.userId,
  });
  assert.equal(d.status, 201, `criar dispositivo: ${JSON.stringify(d.data)}`);
  p.deviceId = d.data.id;

  const l = await req('POST', '/auth/login', null, { email: p.email, password: p.senha });
  assert.equal(l.status, 200, `login: ${JSON.stringify(l.data)}`);
  p.token = l.data.token;
}

before(async () => {
  const r = await req('POST', '/auth/login', null, {
    email: process.env.ADMIN_EMAIL || 'admin@admin.com',
    password: process.env.ADMIN_PASSWORD || 'admin123',
  });
  assert.equal(r.status, 200, 'o administrador precisa conseguir entrar');
  admin = r.data.token;

  await criarAgricultorComDispositivo(ana);
  await criarAgricultorComDispositivo(bruno);
});

after(async () => {
  for (const p of [ana, bruno]) {
    if (p.deviceId) await req('DELETE', `/devices/${p.deviceId}`, admin);
    if (p.userId) await req('DELETE', `/users/${p.userId}`, admin);
  }
});

// ── autorização por dispositivo (OWASP API1) ───────────────────────────────
describe('autorização: um produtor não alcança o equipamento de outro', () => {
  test('leituras recentes de dispositivo alheio', async () => {
    const r = await req('GET', `/sensors/recent/${bruno.code}`, ana.token);
    assert.equal(r.status, 404, 'deve devolver 404, e não os dados do Bruno');
  });

  test('histórico de dispositivo alheio', async () => {
    const r = await req('GET', `/sensors/history/${bruno.code}`, ana.token);
    assert.equal(r.status, 404);
  });

  test('estado do dispositivo alheio', async () => {
    const r = await req('GET', `/devices/${bruno.code}/status`, ana.token);
    assert.equal(r.status, 404);
  });

  test('configuração de válvulas alheia', async () => {
    const r = await req('GET', `/valves/${bruno.code}`, ana.token);
    assert.equal(r.status, 404);
  });

  test('ABRIR válvula alheia — acionamento de equipamento físico', async () => {
    const r = await req('POST', `/valves/${bruno.code}/command`, ana.token, {
      line_id: 1, valve_state: true,
    });
    assert.equal(r.status, 404, 'ninguém pode irrigar a lavoura de outro');
  });

  test('alterar automação alheia', async () => {
    const r = await req('PUT', `/valves/${bruno.code}/automation`, ana.token, {
      line_id: 1, automation_enabled: true, humidity_limit: 90,
    });
    assert.equal(r.status, 404);
  });

  test('dispositivo inexistente responde igual ao alheio', async () => {
    const inexistente = await req('GET', `/valves/NAO_EXISTE_${marca}`, ana.token);
    const alheio = await req('GET', `/valves/${bruno.code}`, ana.token);
    assert.equal(inexistente.status, alheio.status,
      'respostas diferentes revelariam quais códigos existem');
  });

  test('o dono continua acessando o próprio equipamento', async () => {
    for (const caminho of [`/valves/${ana.code}`, `/sensors/recent/${ana.code}`,
                           `/devices/${ana.code}/status`]) {
      const r = await req('GET', caminho, ana.token);
      assert.equal(r.status, 200, `${caminho} deveria funcionar para o dono`);
    }
  });

  test('o administrador enxerga o parque inteiro', async () => {
    const r = await req('GET', `/valves/${bruno.code}`, admin);
    assert.equal(r.status, 200);
  });
});

// ── validação de entrada ───────────────────────────────────────────────────
describe('validação recusa entrada malformada', () => {
  const casos = [
    ['linha fora da faixa', { line_id: 999, valve_state: true }],
    ['linha negativa', { line_id: -1, valve_state: true }],
    ['linha fracionária', { line_id: 1.5, valve_state: true }],
    ['linha em texto', { line_id: 'primeira', valve_state: true }],
    ['estado não booleano', { line_id: 1, valve_state: 'talvez' }],
    ['estado numérico', { line_id: 1, valve_state: 1 }],
    ['sem line_id', { valve_state: true }],
    ['campo intruso', { line_id: 1, valve_state: true, device_code: 'OUTRO' }],
  ];

  for (const [nome, corpo] of casos) {
    test(`comando de válvula: ${nome}`, async () => {
      const r = await req('POST', `/valves/${ana.code}/command`, ana.token, corpo);
      assert.equal(r.status, 400, `deveria recusar: ${JSON.stringify(corpo)}`);
      assert.ok(Array.isArray(r.data?.detalhes), 'deve dizer o que está errado');
    });
  }

  test('limite de umidade fora de 0–100', async () => {
    for (const limite of [-5, 101, 1e9]) {
      const r = await req('PUT', `/valves/${ana.code}/automation`, ana.token, {
        line_id: 1, humidity_limit: limite,
      });
      assert.equal(r.status, 400, `limite ${limite} deveria ser recusado`);
    }
  });

  test('comando válido continua funcionando', async () => {
    const r = await req('POST', `/valves/${ana.code}/command`, ana.token, {
      line_id: 1, valve_state: false,
    });
    assert.equal(r.status, 200, 'a validação não pode barrar uso legítimo');
  });

  test('automação válida continua funcionando', async () => {
    const r = await req('PUT', `/valves/${ana.code}/automation`, ana.token, {
      line_id: 1, automation_enabled: true, humidity_limit: 35.5,
    });
    assert.equal(r.status, 200);
  });

  test('não se cria administrador pela rota de usuários', async () => {
    const r = await req('POST', '/users', admin, {
      name: 'Intruso', email: `intruso_${marca}@ceres.test`,
      password: 'senha123', role: 'administrador',
    });
    assert.equal(r.status, 400,
      'antes o papel era rebaixado em silêncio; agora é recusado explicitamente');
  });

  test('não se eleva o próprio papel pelo perfil', async () => {
    const r = await req('PUT', '/users/me', ana.token, {
      name: 'Ana', role: 'administrador',
    });
    assert.equal(r.status, 400, 'campo não declarado deve ser recusado');
  });

  test('código de dispositivo com curinga de MQTT é recusado', async () => {
    for (const code of ['SEC/+', 'SEC#', 'SEC/SUB', 'com espaço']) {
      const r = await req('POST', '/devices', admin, { name: 'x', device_code: code });
      assert.equal(r.status, 400, `deveria recusar o código: ${code}`);
    }
  });

  test('senha curta é recusada na criação', async () => {
    const r = await req('POST', '/users', admin, {
      name: 'Curta', email: `curta_${marca}@ceres.test`, password: '12345', role: 'agricultor',
    });
    assert.equal(r.status, 400);
  });

  test('e-mail malformado é recusado na criação', async () => {
    const r = await req('POST', '/users', admin, {
      name: 'Torto', email: 'sem-arroba', password: 'senha123', role: 'agricultor',
    });
    assert.equal(r.status, 400);
  });
});

// ── autenticação ───────────────────────────────────────────────────────────
describe('autenticação', () => {
  test('sem token não se alcança rota de dispositivo', async () => {
    const r = await req('GET', `/valves/${ana.code}`, null);
    assert.equal(r.status, 401);
  });

  test('token adulterado é recusado', async () => {
    const r = await req('GET', `/valves/${ana.code}`, ana.token.slice(0, -3) + 'xyz');
    assert.equal(r.status, 401);
  });

  test('login sem corpo não derruba o servidor', async () => {
    const r = await req('POST', '/auth/login', null, {});
    assert.equal(r.status, 400);
  });
});
