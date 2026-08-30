/**
 * Verificação ponta a ponta do ciclo de comando de válvula.
 *
 * Roda contra a stack LOCAL (docker compose up -d), nunca produção.
 * Prova quatro coisas:
 *   1. telemetria em modo umidade + automação ligada  → servidor COMANDA
 *   2. telemetria em modo temperatura + automação ligada → servidor NÃO comanda
 *   3. sem irrigation_mode (firmware antigo)          → servidor COMANDA
 *   4. comando manual do app                          → publica com device_id
 */
import mqtt from 'mqtt';
import dotenv from 'dotenv';

dotenv.config({ quiet: true });

const API = process.env.E2E_API || 'http://localhost:8080/api';
const BROKER = process.env.E2E_BROKER || 'mqtt://localhost:1883';
const T_TELEMETRIA = 'ceres/irrigacao/dados';
const T_COMANDO = 'ceres/irrigacao/comandos';

// Este script publica telemetria falsa e dispara comandos de válvula de
// verdade. Apontado para produção, ele abre válvulas no campo. O alvo local é
// exigido explicitamente para que isso não aconteça por engano — por exemplo
// se alguém exportar E2E_API com o domínio da API antes de rodar.
const local = (u) => /^(mqtts?|https?):\/\/(localhost|127\.0\.0\.1)(:|\/|$)/.test(u);
if (!local(API) || !local(BROKER)) {
  console.error(
    '\nRecusado: este script só roda contra a stack local.\n' +
      `  API=${API}\n  BROKER=${BROKER}\n\n` +
      'Ele publica telemetria falsa e comanda válvulas. Contra o ambiente real,\n' +
      'abriria válvulas no campo. Suba a stack com `docker compose up -d` e\n' +
      'rode sem E2E_API/E2E_BROKER.\n',
  );
  process.exit(2);
}

const espera = (ms) => new Promise((r) => setTimeout(r, ms));
const ok = (m) => console.log(`  \x1b[32m✔\x1b[0m ${m}`);
const falha = (m) => { console.log(`  \x1b[31m✖\x1b[0m ${m}`); falhas++; };
let falhas = 0;

// ── autenticação ───────────────────────────────────────────────────────────
async function api(caminho, opcoes = {}, token) {
  const r = await fetch(`${API}${caminho}`, {
    ...opcoes,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...opcoes.headers,
    },
  });
  const texto = await r.text();
  let corpo;
  try { corpo = JSON.parse(texto); } catch { corpo = texto; }
  return { status: r.status, corpo };
}

async function preparar(deviceCode, token) {
  // Cria o dispositivo (ignora 409/400 se já existe de uma execução anterior)
  await api('/devices', {
    method: 'POST',
    body: JSON.stringify({ name: `E2E ${deviceCode}`, device_code: deviceCode, location: 'bancada' }),
  }, token);

  // Liga a automação da linha 1 com limite 40%
  const r = await api(`/valves/${deviceCode}/automation`, {
    method: 'PUT',
    body: JSON.stringify({ line_id: 1, automation_enabled: true, humidity_limit: 40 }),
  }, token);
  if (r.status !== 200) throw new Error(`automação ${deviceCode}: ${r.status} ${JSON.stringify(r.corpo)}`);
}

function telemetria(device_id, { modo, umidade, valvula = false }) {
  const corpo = {
    device_id,
    timestamp: new Date().toISOString(),
    rtc_synced: true,
    connectivity: { wifi: true, aws: true },
    lines: [{
      line_id: 1,
      avg_humidity: umidade,
      valve_state: valvula,
      sensors: [{ sensor_id: 'A4F8', humidity: umidade }],
    }],
  };
  if (modo) corpo.irrigation_mode = modo;
  return corpo;
}

// ── execução ───────────────────────────────────────────────────────────────
const cliente = mqtt.connect(BROKER, { reconnectPeriod: 0, connectTimeout: 5000 });
const comandos = [];

await new Promise((res, rej) => {
  cliente.once('connect', res);
  cliente.once('error', rej);
  setTimeout(() => rej(new Error('broker não respondeu')), 6000);
});
await new Promise((r) => cliente.subscribe(T_COMANDO, { qos: 1 }, r));
cliente.on('message', (_t, m) => comandos.push(JSON.parse(m.toString())));

const login = await api('/auth/login', {
  method: 'POST',
  body: JSON.stringify({
    email: process.env.ADMIN_EMAIL,
    password: process.env.ADMIN_PASSWORD,
  }),
});
if (login.status !== 200) throw new Error(`login falhou: ${login.status} ${JSON.stringify(login.corpo)}`);
const token = login.corpo.token || login.corpo.accessToken;
if (!token) throw new Error(`login sem token: ${JSON.stringify(Object.keys(login.corpo))}`);
console.log('\nautenticado como admin\n');

const DEV_UMID = 'Ceres_E2E_Umid';
const DEV_TEMP = 'Ceres_E2E_Temp';
const DEV_ANTIGO = 'Ceres_E2E_Antigo';

for (const d of [DEV_UMID, DEV_TEMP, DEV_ANTIGO]) await preparar(d, token);
await espera(600);

// Caso 1 — modo umidade, solo a 28% com limite 40% → deve mandar ABRIR
console.log('1. modo umidade, 28% < limite 40%');
comandos.length = 0;
cliente.publish(T_TELEMETRIA, JSON.stringify(
  telemetria(DEV_UMID, { modo: 'umidade', umidade: 28 })), { qos: 1 });
await espera(2500);
{
  const c = comandos.find((x) => x.device_id === DEV_UMID && x.command === 'valve');
  if (c && c.state === 'open') ok(`servidor comandou abrir (state=${c.state})`);
  else falha(`esperava comando de abrir; recebi ${JSON.stringify(comandos)}`);
}

// Caso 2 — modo temperatura, solo a 28 °C com o mesmo limite → NÃO deve mandar
console.log('\n2. modo temperatura, 28 °C com limite 40% (o bug silencioso)');
comandos.length = 0;
cliente.publish(T_TELEMETRIA, JSON.stringify(
  telemetria(DEV_TEMP, { modo: 'temperatura', umidade: 28 })), { qos: 1 });
await espera(2500);
{
  const c = comandos.find((x) => x.device_id === DEV_TEMP && x.command === 'valve');
  if (!c) ok('servidor ficou calado, como deve');
  else falha(`servidor comandou ${c.state} comparando °C com um limite em %`);
}

// Caso 3 — firmware antigo, sem o campo → comportamento anterior preservado
console.log('\n3. sem irrigation_mode (firmware antigo / simulador)');
comandos.length = 0;
cliente.publish(T_TELEMETRIA, JSON.stringify(
  telemetria(DEV_ANTIGO, { umidade: 28 })), { qos: 1 });
await espera(2500);
{
  const c = comandos.find((x) => x.device_id === DEV_ANTIGO && x.command === 'valve');
  if (c && c.state === 'open') ok('servidor comandou abrir, comportamento inalterado');
  else falha(`regressão: firmware antigo parou de ser automatizado; recebi ${JSON.stringify(comandos)}`);
}

// Caso 4 — comando manual pelo app, mesmo em modo temperatura
console.log('\n4. comando manual do app em equipamento modo temperatura');
comandos.length = 0;
{
  const r = await api(`/valves/${DEV_TEMP}/command`, {
    method: 'POST',
    body: JSON.stringify({ line_id: 2, valve_state: true }),
  }, token);
  await espera(1200);
  const c = comandos.find((x) => x.line_id === 2);
  if (r.status === 200 && c && c.device_id === DEV_TEMP && c.state === 'open') {
    ok('comando manual publicado e carimbado com device_id');
  } else {
    falha(`manual falhou: HTTP ${r.status}, comando ${JSON.stringify(c)}`);
  }
}

// Caso 5 — o modo chegou ao registro do device (o app precisa ler isso)
console.log('\n5. irrigation_mode gravado no device, para o app consultar');
{
  const r = await api('/devices', {}, token);
  const lista = Array.isArray(r.corpo) ? r.corpo : r.corpo?.devices || [];
  const temp = lista.find((d) => d.device_code === DEV_TEMP);
  const umid = lista.find((d) => d.device_code === DEV_UMID);
  if (temp?.irrigation_mode === 'temperatura' && umid?.irrigation_mode === 'umidade') {
    ok('modo persistido por equipamento (temperatura / umidade)');
  } else {
    falha(`modo não persistido: temp=${temp?.irrigation_mode} umid=${umid?.irrigation_mode}`);
  }
}

console.log(`\n${falhas === 0 ? '\x1b[32mTUDO PASSOU\x1b[0m' : `\x1b[31m${falhas} FALHA(S)\x1b[0m`}\n`);
cliente.end(true);
process.exit(falhas === 0 ? 0 : 1);
