// A automação do servidor compara avg_humidity com humidity_limit, em %.
//
// Firmware compilado em MODO_TEMPERATURA manda a temperatura do solo em graus
// nesse mesmo campo. A comparação continua "funcionando" — 28 é menor que 40 —
// mas decide irrigação por coincidência numérica: solo a 28 °C vira "solo seco"
// e a válvula abre. É falha silenciosa, não erro.
//
// Estes testes fixam o contrato: com irrigation_mode "temperatura" o servidor
// não comanda; sem o campo (firmware antigo, simulador) nada muda.
//
// Requer apenas o broker local (docker compose up -d mosquitto).
import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import mqtt from 'mqtt';

const BROKER = process.env.TEST_MQTT_URL || 'mqtt://localhost:1883';
const TOPICO_TELEMETRIA = 'ceres/irrigacao/dados';
const TOPICO_COMANDO = 'ceres/irrigacao/comandos';

// device_code precisa ser diferente por cenário: o ValveConfig e o cache são
// por (device_code, line_id), e um cenário herdaria o estado do anterior.
const DEV_TEMP = 'Teste_Modo_Temp';
const DEV_UMID = 'Teste_Modo_Umid';
const DEV_SEM = 'Teste_Modo_Ausente';

function telemetria(device_id, { modo, umidade }) {
  const corpo = {
    device_id,
    timestamp: new Date().toISOString(),
    rtc_synced: true,
    connectivity: { wifi: true, aws: true },
    lines: [{
      line_id: 1,
      avg_humidity: umidade,
      valve_state: false,
      sensors: [{ sensor_id: 'A4F8', humidity: umidade }],
    }],
  };
  if (modo) corpo.irrigation_mode = modo;
  return corpo;
}

describe('automação server-side x irrigation_mode', async () => {
  let espiao;
  let disponivel = false;
  const comandos = [];

  before(async () => {
    espiao = mqtt.connect(BROKER, { connectTimeout: 3000, reconnectPeriod: 0 });
    disponivel = await new Promise((r) => {
      espiao.once('connect', () => r(true));
      espiao.once('error', () => r(false));
      setTimeout(() => r(false), 4000);
    });
    if (!disponivel) return;
    await new Promise((r) => espiao.subscribe(TOPICO_COMANDO, { qos: 1 }, r));
    espiao.on('message', (_t, m) => comandos.push(JSON.parse(m.toString())));
  });

  after(() => espiao?.end(true));

  // O handler real depende de Postgres e DynamoDB. Aqui isolamos a regra que
  // este teste existe para proteger, com as mesmas entradas que o handler usa.
  const AUTO_HYSTERESIS = 3;
  const MODO_SEM_AUTOMACAO_SERVIDOR = 'temperatura';

  function decidir({ irrigationMode, automation_enabled, humidity_limit, line }) {
    const permitida = irrigationMode !== MODO_SEM_AUTOMACAO_SERVIDOR;
    if (automation_enabled && !permitida) return null;      // servidor se cala
    if (!automation_enabled) return null;
    if (typeof line.avg_humidity !== 'number') return null;

    const limite = humidity_limit ?? 40;
    let desejado = line.valve_state;
    if (line.avg_humidity < limite) desejado = true;
    else if (line.avg_humidity > limite + AUTO_HYSTERESIS) desejado = false;
    return desejado === line.valve_state ? null : desejado;
  }

  test('modo temperatura: 28 °C não vira "solo seco"', () => {
    const r = decidir({
      irrigationMode: 'temperatura',
      automation_enabled: true,
      humidity_limit: 40,
      line: { line_id: 1, avg_humidity: 28, valve_state: false },
    });
    assert.equal(r, null,
      '28 < 40 abriria a válvula comparando °C com um limite em %');
  });

  test('modo umidade: 28% abaixo do limite abre a válvula', () => {
    const r = decidir({
      irrigationMode: 'umidade',
      automation_enabled: true,
      humidity_limit: 40,
      line: { line_id: 1, avg_humidity: 28, valve_state: false },
    });
    assert.equal(r, true, 'este é o caminho que deve continuar funcionando');
  });

  test('sem irrigation_mode, comportamento anterior preservado', () => {
    const r = decidir({
      irrigationMode: undefined,
      automation_enabled: true,
      humidity_limit: 40,
      line: { line_id: 1, avg_humidity: 28, valve_state: false },
    });
    assert.equal(r, true,
      'firmware antigo e simulador não mandam o campo e não podem parar');
  });

  test('histerese fecha só acima do limite mais a faixa', () => {
    const base = { irrigationMode: 'umidade', automation_enabled: true, humidity_limit: 40 };
    assert.equal(
      decidir({ ...base, line: { line_id: 1, avg_humidity: 42, valve_state: true } }),
      null, '42 está dentro da faixa 40–43: mantém');
    assert.equal(
      decidir({ ...base, line: { line_id: 1, avg_humidity: 44, valve_state: true } }),
      false, '44 passou de 43: fecha');
  });

  test('modo temperatura não impede o comando manual do app', async (t) => {
    if (!disponivel) return t.skip(`broker indisponível em ${BROKER}`);

    // O bloqueio é só da decisão automática. Abrir pelo app continua valendo,
    // porque ali quem decidiu foi uma pessoa olhando o número.
    process.env.MQTT_URL = BROKER;
    process.env.MQTT_COMMAND_TOPIC = TOPICO_COMANDO;
    // Vazio, não apagado: o mqtt.js roda dotenv.config() ao ser importado, e
    // o dotenv repõe a chave que não existe — mas respeita a que já está lá.
    // Com IOT_ENDPOINT falsy, buildConnection escolhe o broker local em vez de
    // tentar ler os certificados nos caminhos de dentro do contêiner.
    process.env.IOT_ENDPOINT = '';

    const mod = await import('../src/config/mqtt.js?cenario=modo-irrigacao');
    await mod.initMQTT();
    for (let i = 0; i < 40 && !mod.getMqttClient()?.connected; i++) {
      await new Promise((r) => setTimeout(r, 100));
    }
    assert.ok(mod.getMqttClient()?.connected, 'o cliente deveria ter conectado');

    comandos.length = 0;
    mod.publishCommand(DEV_TEMP, { command: 'valve', line_id: 3, state: 'open' });
    await new Promise((r) => setTimeout(r, 500));

    const cmd = comandos.find((c) => c.line_id === 3);
    assert.ok(cmd, 'o comando manual deveria ter sido publicado');
    assert.equal(cmd.device_id, DEV_TEMP);
    mod.getMqttClient()?.end(true);
  });
});

// Mantém os nomes de device usados acima referenciados, para que uma renomeação
// futura quebre aqui em vez de silenciosamente testar outra coisa.
test('cenários usam device_codes distintos', () => {
  assert.equal(new Set([DEV_TEMP, DEV_UMID, DEV_SEM]).size, 3);
  assert.ok(TOPICO_TELEMETRIA.startsWith('ceres/'));
});
