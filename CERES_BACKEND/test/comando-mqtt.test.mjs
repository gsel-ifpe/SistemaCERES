// O comando de válvula precisa dizer PARA QUEM é.
//
// O tópico usado em produção (ceres/irrigacao/comandos) não tem o marcador
// {device}, então é o mesmo para todo equipamento — e o MQTT entrega toda
// mensagem a todo assinante. Sem destinatário no corpo, cada ESP32 executa
// comando destinado a outro, o que significa abrir fisicamente a válvula da
// lavoura errada.
//
// Requer apenas o broker local (docker compose up -d mosquitto), não o
// servidor nem o banco. Sem broker, os casos que dependem dele são pulados.
import { test, describe, before, after, skip } from 'node:test';
import assert from 'node:assert/strict';
import mqtt from 'mqtt';

const BROKER = process.env.TEST_MQTT_URL || 'mqtt://localhost:1883';

// O módulo lê o ambiente ao ser carregado; a consulta na URL do import força
// o Node a reavaliá-lo com o tópico de cada cenário.
async function carregarCom(topico) {
  process.env.MQTT_COMMAND_TOPIC = topico;
  return import(`../src/config/mqtt.js?cenario=${encodeURIComponent(topico)}`);
}

// ── montagem do tópico (dispensa broker) ───────────────────────────────────
describe('endereçamento pelo tópico', () => {
  test('sem {device}, dispositivos diferentes caem no mesmo tópico', async () => {
    const { commandTopic } = await carregarCom('ceres/irrigacao/comandos');
    assert.equal(commandTopic('Ceres_Atlas'), commandTopic('Ceres_Estufa'),
      'é exatamente por isso que o corpo precisa declarar o destinatário');
  });

  test('com {device}, cada dispositivo tem o seu', async () => {
    const { commandTopic } = await carregarCom('ceres/irrigacao/comandos/{device}');
    assert.equal(commandTopic('Ceres_Atlas'), 'ceres/irrigacao/comandos/Ceres_Atlas');
    assert.notEqual(commandTopic('Ceres_Atlas'), commandTopic('Ceres_Estufa'));
  });

  test('sem broker conectado, publishCommand devolve false em vez de lançar', async () => {
    const { publishCommand } = await carregarCom('ceres/irrigacao/comandos');
    assert.equal(publishCommand('Ceres_Atlas', { command: 'valve', line_id: 1 }), false);
  });
});

// ── publicação real contra o broker ────────────────────────────────────────
describe('corpo publicado no broker', async () => {
  const TOPICO = 'ceres/irrigacao/comandos';
  let mod, espiao, disponivel = false;
  const recebidas = [];

  before(async () => {
    espiao = mqtt.connect(BROKER, { connectTimeout: 3000, reconnectPeriod: 0 });
    disponivel = await new Promise((r) => {
      espiao.once('connect', () => r(true));
      espiao.once('error', () => r(false));
      setTimeout(() => r(false), 4000);
    });
    if (!disponivel) return;

    await new Promise((r) => espiao.subscribe(TOPICO, { qos: 1 }, r));
    espiao.on('message', (_t, m) => recebidas.push(JSON.parse(m.toString())));

    process.env.MQTT_URL = BROKER;
    delete process.env.IOT_ENDPOINT; // força o broker local em vez do IoT Core
    mod = await carregarCom(TOPICO);
    await mod.initMQTT();
    // initMQTT resolve assim que registra os tratadores, sem esperar a
    // conexão — por design, para não travar a subida do servidor.
    for (let i = 0; i < 40 && !mod.getMqttClient()?.connected; i++) {
      await new Promise((r) => setTimeout(r, 100));
    }
    assert.ok(mod.getMqttClient()?.connected, 'o cliente deveria ter conectado');
  });

  after(async () => {
    espiao?.end(true);
    mod?.getMqttClient?.()?.end(true);
  });

  test('todo comando sai carimbado com device_id', async (t) => {
    if (!disponivel) return t.skip(`broker indisponível em ${BROKER}`);

    assert.equal(
      mod.publishCommand('Ceres_Atlas', { command: 'valve', line_id: 2, state: 'open' }),
      true,
    );
    await new Promise((r) => setTimeout(r, 400));

    const cmd = recebidas.find((x) => x.command === 'valve' && x.line_id === 2);
    assert.ok(cmd, 'o comando deveria ter chegado ao tópico');
    assert.equal(cmd.device_id, 'Ceres_Atlas',
      'sem device_id, todo ESP32 no broker executaria este comando');
    assert.equal(cmd.state, 'open', 'os campos do chamador seguem intactos');
  });

  test('o chamador não consegue forjar outro destinatário', async (t) => {
    if (!disponivel) return t.skip(`broker indisponível em ${BROKER}`);

    // O destinatário vem do argumento, que é o mesmo usado para montar o
    // tópico. Um device_id vindo no corpo não pode sobrepô-lo.
    mod.publishCommand('Ceres_Atlas', {
      command: 'valve', line_id: 7, state: 'closed', device_id: 'Ceres_Estufa',
    });
    await new Promise((r) => setTimeout(r, 400));

    const cmd = recebidas.find((x) => x.line_id === 7);
    assert.ok(cmd);
    assert.equal(cmd.device_id, 'Ceres_Atlas',
      'o alvo é o do argumento; aceitar o do corpo permitiria endereçar o ' +
        'comando a um equipamento que não é o da rota');
  });
});

// ── o filtro que o firmware precisa aplicar ────────────────────────────────
// Espelha o `if (strcmp(alvo, DEVICE_ID) != 0) return;` de
// docs/firmware/ceres_esp32_comandos.ino.
describe('filtro do firmware', () => {
  const aceita = (corpo, meuId) => (corpo.device_id ?? '') === meuId;

  test('executa o que é endereçado a ele', () => {
    assert.equal(aceita({ device_id: 'Ceres_Atlas', command: 'valve' }, 'Ceres_Atlas'), true);
  });

  test('descarta comando de outro equipamento', () => {
    assert.equal(aceita({ device_id: 'Ceres_Estufa' }, 'Ceres_Atlas'), false,
      'este é o caso que abria a válvula da lavoura errada');
  });

  test('descarta comando sem destinatário declarado', () => {
    assert.equal(aceita({ command: 'valve', line_id: 1 }, 'Ceres_Atlas'), false,
      'servidor antigo: recusar é mais seguro que assumir que o comando é meu');
  });

  test('a comparação é exata, sem normalizar', () => {
    assert.equal(aceita({ device_id: 'ceres_atlas' }, 'Ceres_Atlas'), false);
    assert.equal(aceita({ device_id: 'Ceres_Atlas ' }, 'Ceres_Atlas'), false);
  });
});
