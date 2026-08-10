/**
 * Ensaio de desempenho da API do CERES.
 *
 * Mede tempo de resposta e vazão dos pontos de acesso de leitura, sob
 * concorrência controlada. Executa contra 127.0.0.1 (dentro do próprio
 * servidor), de modo que a medição reflita o servidor e não a latência da
 * internet.
 *
 * Uso (no servidor, a partir de CERES_BACKEND):
 *   node scripts/benchmark.mjs
 *   node scripts/benchmark.mjs --requests 2000 --concurrency 50
 *
 * Saída: resumo no terminal + arquivo JSON com as amostras brutas em
 *        scripts/resultados/benchmark-<data>.json
 *
 * Observação: apenas rotas de LEITURA são exercitadas. O ensaio não grava
 * telemetria, para não introduzir dados sintéticos na base de produção.
 */
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { performance } from 'node:perf_hooks';
import os from 'node:os';
import path from 'node:path';

// ── parâmetros ─────────────────────────────────────────────────────────────
const arg = (nome, padrao) => {
  const i = process.argv.indexOf(`--${nome}`);
  return i > -1 ? Number(process.argv[i + 1]) : padrao;
};
const REQUISICOES = arg('requests', 2000);
const CONCORRENCIA = arg('concurrency', 50);
const AQUECIMENTO = arg('warmup', 200);
const BASE = process.env.BENCH_URL || 'http://127.0.0.1:8080/api';

// ── credenciais a partir do .env ───────────────────────────────────────────
function lerEnv() {
  const env = {};
  try {
    for (const linha of readFileSync('.env', 'utf8').split('\n')) {
      const m = linha.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
      if (m) env[m[1]] = m[2];
    }
  } catch { /* .env ausente: usa variáveis do processo */ }
  return env;
}
const env = lerEnv();
const EMAIL = process.env.ADMIN_EMAIL || env.ADMIN_EMAIL;
const SENHA = process.env.ADMIN_PASSWORD || env.ADMIN_PASSWORD;

// ── estatística ────────────────────────────────────────────────────────────
const percentil = (v, p) => {
  const s = [...v].sort((a, b) => a - b);
  return s[Math.min(s.length - 1, Math.ceil((p / 100) * s.length) - 1)];
};
const media = (v) => v.reduce((a, b) => a + b, 0) / v.length;

async function medir(nome, caminho, token) {
  const amostras = [];
  let erros = 0;
  let proxima = 0;

  const trabalhador = async () => {
    while (true) {
      const i = proxima++;
      if (i >= REQUISICOES) return;
      const t0 = performance.now();
      try {
        const r = await fetch(BASE + caminho, {
          headers: { Authorization: `Bearer ${token}` },
        });
        const dt = performance.now() - t0;
        await r.arrayBuffer();
        if (r.ok) amostras.push(dt);
        else erros++;
      } catch {
        erros++;
      }
    }
  };

  const inicio = performance.now();
  await Promise.all(Array.from({ length: CONCORRENCIA }, trabalhador));
  const duracao = (performance.now() - inicio) / 1000;

  return {
    nome,
    caminho,
    requisicoes: REQUISICOES,
    concorrencia: CONCORRENCIA,
    sucessos: amostras.length,
    erros,
    duracao_s: Number(duracao.toFixed(3)),
    vazao_req_s: Number((amostras.length / duracao).toFixed(1)),
    p50_ms: Number(percentil(amostras, 50).toFixed(2)),
    p95_ms: Number(percentil(amostras, 95).toFixed(2)),
    p99_ms: Number(percentil(amostras, 99).toFixed(2)),
    media_ms: Number(media(amostras).toFixed(2)),
    min_ms: Number(Math.min(...amostras).toFixed(2)),
    max_ms: Number(Math.max(...amostras).toFixed(2)),
  };
}

async function main() {
  console.log(`\nEnsaio de desempenho — ${BASE}`);
  console.log(`${REQUISICOES} requisições · ${CONCORRENCIA} conexões simultâneas\n`);

  // autenticação (uma única vez: /auth/login tem limitador de taxa)
  const rl = await fetch(`${BASE}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: EMAIL, password: SENHA }),
  });
  if (!rl.ok) {
    console.error(`Falha na autenticação (${rl.status}). Verifique ADMIN_EMAIL/ADMIN_PASSWORD.`);
    process.exit(1);
  }
  const { token } = await rl.json();

  // descobre um dispositivo real para a rota de leituras
  const rd = await fetch(`${BASE}/devices`, { headers: { Authorization: `Bearer ${token}` } });
  const devices = await rd.json();
  const code = (Array.isArray(devices) ? devices : devices.devices || [])[0]?.device_code;
  if (!code) {
    console.error('Nenhum dispositivo cadastrado — a rota de leituras não pode ser medida.');
    process.exit(1);
  }
  console.log(`Dispositivo utilizado na rota de leituras: ${code}\n`);

  // aquecimento (descartado): evita medir compilação JIT e primeiras conexões
  await Promise.all(Array.from({ length: AQUECIMENTO }, () =>
    fetch(`${BASE}/devices`, { headers: { Authorization: `Bearer ${token}` } })
      .then((r) => r.arrayBuffer()).catch(() => {})));

  const alvos = [
    ['Verificação de disponibilidade', '/health'],
    ['Listagem de dispositivos', '/devices'],
    ['Consulta de leituras recentes', `/sensors/recent/${code}`],
  ];

  const resultados = [];
  for (const [nome, caminho] of alvos) {
    process.stdout.write(`  medindo: ${nome} ... `);
    const r = await medir(nome, caminho, token);
    resultados.push(r);
    console.log(`${r.vazao_req_s} req/s | p50 ${r.p50_ms} ms | p95 ${r.p95_ms} ms | p99 ${r.p99_ms} ms | erros ${r.erros}`);
  }

  const ambiente = {
    data_hora_utc: new Date().toISOString(),
    alvo: BASE,
    node: process.version,
    plataforma: `${os.type()} ${os.release()} ${os.arch()}`,
    distribuicao: (() => {
      try {
        return (readFileSync('/etc/os-release', 'utf8')
          .match(/^PRETTY_NAME="(.*)"$/m) || [])[1] || null;
      } catch { return null; }
    })(),
    cpu_modelo: os.cpus()[0]?.model,
    cpu_nucleos: os.cpus().length,
    memoria_total_mb: Math.round(os.totalmem() / 1024 / 1024),
    memoria_livre_mb: Math.round(os.freemem() / 1024 / 1024),
    carga_media: os.loadavg().map((n) => Number(n.toFixed(2))),
  };

  const saida = { ambiente, parametros: { REQUISICOES, CONCORRENCIA, AQUECIMENTO }, resultados };
  const dir = path.join('scripts', 'resultados');
  if (!existsSync(dir)) mkdirSync(dir, { recursive: true });
  const arq = path.join(dir, `benchmark-${new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-')}.json`);
  writeFileSync(arq, JSON.stringify(saida, null, 2));

  console.log('\nAmbiente:');
  console.log(`  ${ambiente.distribuicao || ambiente.plataforma}`);
  console.log(`  ${ambiente.cpu_modelo} — ${ambiente.cpu_nucleos} núcleo(s), ${ambiente.memoria_total_mb} MB`);
  console.log(`  Node.js ${ambiente.node}`);
  console.log(`\nResultados salvos em ${arq}\n`);
}

main().catch((e) => { console.error(e); process.exit(1); });
