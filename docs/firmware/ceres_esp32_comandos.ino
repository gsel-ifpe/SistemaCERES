/* ===========================================================================
 * CERES — Recebimento de comandos de válvula no ESP32 (AWS IoT Core)
 * ---------------------------------------------------------------------------
 * Este arquivo é um GUIA DE INTEGRAÇÃO, não um firmware completo. A telemetria
 * do módulo já funciona; aqui está apenas o que falta para o ESP32 RECEBER e
 * EXECUTAR os comandos de abrir/fechar válvula enviados pelo sistema.
 *
 * O que o servidor faz (já pronto e testado):
 *   • publica em  ceres/irrigacao/comandos   com QoS 1
 *   • payload:    {"command":"valve","line_id":1,"state":"open","timestamp":"..."}
 *   • a decisão de abrir/fechar (comparação umidade x limite) é feita NO
 *     SERVIDOR — o firmware só precisa obedecer e reportar.
 *
 * O que falta no firmware (este arquivo):
 *   1) assinar (subscribe) o tópico de comandos
 *   2) interpretar o JSON recebido
 *   3) acionar o relé da linha indicada
 *   4) refletir o novo estado no campo "valve_state" da próxima telemetria
 *
 * Bibliotecas: PubSubClient (Nick O'Leary) e ArduinoJson (Benoît Blanchon)
 * =========================================================================== */

#include <WiFiClientSecure.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>

// ─── AJUSTE 1: identificação e tópicos ──────────────────────────────────────
#define DEVICE_ID "Ceres_Atlas"   // precisa ser IGUAL ao device_id da telemetria

// Se o seu firmware já define o endpoint, use o dele e apague esta linha.
#define AWS_IOT_ENDPOINT "a2n2vfvla07u63-ats.iot.us-east-1.amazonaws.com"

// ATENÇÃO: estes são os tópicos REAIS autorizados pela policy do certificado
// do device no IoT Core. Não use "sensors/.../telemetry" nem "devices/.../command"
// — esse padrão genérico NÃO está liberado na policy e a AWS vai recusar a conexão.
#define TOPIC_TELEMETRY "ceres/irrigacao/dados"
#define TOPIC_COMMAND   "ceres/irrigacao/comandos"   // <<< o que falta assinar

// ─── AJUSTE 2: mapeamento das válvulas ──────────────────────────────────────
// Informe o GPIO que aciona o relé de CADA linha, na ordem (linha 1, 2, 3...).
const int RELAY_PINS[] = { 13, 12, 14, 27, 26, 25, 33 };
const int NUM_LINES = sizeof(RELAY_PINS) / sizeof(RELAY_PINS[0]);

// A maioria dos módulos de relé é ACIONADA EM NÍVEL BAIXO (active-low).
// Se a sua placa liga em nível alto, inverta os dois valores abaixo.
#define RELAY_ON  LOW
#define RELAY_OFF HIGH

// Estado atual de cada válvula — é ESTE vetor que deve alimentar o campo
// "valve_state" de cada linha na montagem da telemetria.
bool valveState[NUM_LINES] = { false };

// ─── Cliente MQTT (reaproveite o que já existe no seu firmware) ─────────────
WiFiClientSecure net;
PubSubClient client(net);

/* ---------------------------------------------------------------------------
 * Aciona fisicamente a válvula de uma linha e guarda o estado.
 * ------------------------------------------------------------------------- */
void setValve(int lineId, bool open) {
  int idx = lineId - 1;                       // line_id começa em 1
  if (idx < 0 || idx >= NUM_LINES) {
    Serial.printf("[CMD] linha %d inexistente — ignorado\n", lineId);
    return;
  }
  valveState[idx] = open;
  digitalWrite(RELAY_PINS[idx], open ? RELAY_ON : RELAY_OFF);
  Serial.printf("[CMD] Linha %d -> %s (GPIO %d)\n",
                lineId, open ? "ABERTA" : "FECHADA", RELAY_PINS[idx]);
}

/* ---------------------------------------------------------------------------
 * PASSO 2: chamado automaticamente sempre que chega mensagem no tópico.
 * ------------------------------------------------------------------------- */
void onMqttMessage(char* topic, byte* payload, unsigned int length) {
  Serial.printf("[MQTT] mensagem em %s (%u bytes)\n", topic, length);

  // ArduinoJson 6: StaticJsonDocument<256>. Na versão 7, troque por JsonDocument.
  StaticJsonDocument<256> doc;
  DeserializationError err = deserializeJson(doc, payload, length);
  if (err) {
    Serial.printf("[MQTT] JSON invalido: %s\n", err.c_str());
    return;
  }

  /* -------------------------------------------------------------------------
   * PASSO 2a: DESCARTAR COMANDO QUE NÃO É DESTE EQUIPAMENTO.
   *
   * O tópico ceres/irrigacao/comandos é COMPARTILHADO: todo ESP32 ligado ao
   * broker recebe todo comando publicado pelo servidor. Sem esta conferência,
   * abrir a válvula de um produtor abre a válvula de TODOS os equipamentos do
   * sistema — inclusive os de outros donos.
   *
   * O servidor carimba o destinatário no campo device_id.
   *
   * Se device_id não vier (servidor antigo), o comando é descartado. Recusar
   * é mais seguro que obedecer: um comando sem destinatário declarado, num
   * tópico compartilhado, não tem como ser atribuído a este equipamento.
   * ---------------------------------------------------------------------- */
  const char* alvo = doc["device_id"] | "";
  if (strcmp(alvo, DEVICE_ID) != 0) {
    Serial.printf("[MQTT] ignorado: comando para '%s', aqui e '%s'\n", alvo, DEVICE_ID);
    return;
  }

  const char* command = doc["command"] | "";

  // Comando de válvula — é o que interessa.
  if (strcmp(command, "valve") == 0) {
    int lineId = doc["line_id"] | 0;
    const char* state = doc["state"] | "closed";
    setValve(lineId, strcmp(state, "open") == 0);

    // (Opcional) publicar a telemetria imediatamente após executar faz o app
    // refletir a mudança na hora, em vez de esperar o próximo ciclo.
    // publicarTelemetria();
    return;
  }

  // Comando de automação — apenas informativo. PODE IGNORAR:
  // o servidor já compara umidade x limite e envia o comando "valve" pronto.
  if (strcmp(command, "automation") == 0) {
    Serial.printf("[CMD] automacao linha %d: %s (limite %.1f%%)\n",
                  doc["line_id"] | 0,
                  (doc["enabled"] | false) ? "ligada" : "desligada",
                  (float)(doc["humidity_limit"] | 0.0));
    return;
  }
}

/* ---------------------------------------------------------------------------
 * PASSO 1: conectar e ASSINAR o tópico de comandos.
 * IMPORTANTE: o subscribe precisa ser refeito a CADA reconexão.
 * ------------------------------------------------------------------------- */
void conectarMQTT() {
  client.setServer(AWS_IOT_ENDPOINT, 8883);
  client.setCallback(onMqttMessage);          // <<< registra o recebimento

  // A telemetria com 7-9 linhas passa de 1 KB e o buffer padrão do
  // PubSubClient é de apenas 256 bytes — sem isso, mensagens são descartadas.
  client.setBufferSize(2048);

  while (!client.connected()) {
    Serial.print("[MQTT] conectando ao AWS IoT Core... ");
    if (client.connect(DEVICE_ID)) {          // clientId = ID do dispositivo
      Serial.println("conectado.");
      client.subscribe(TOPIC_COMMAND, 1);     // <<< QoS 1, igual ao servidor
      Serial.printf("[MQTT] assinado: %s\n", TOPIC_COMMAND);
    } else {
      Serial.printf("falhou (rc=%d). Nova tentativa em 5s.\n", client.state());
      // rc = -2 costuma indicar problema de certificado/politica no IoT Core:
      // a policy do certificado precisa permitir iot:Subscribe e iot:Receive
      // no tópico ceres/irrigacao/comandos — senão a AWS derruba a conexão.
      delay(5000);
    }
  }
}

void setup() {
  Serial.begin(115200);

  // Todas as válvulas começam FECHADAS (segurança).
  for (int i = 0; i < NUM_LINES; i++) {
    pinMode(RELAY_PINS[i], OUTPUT);
    digitalWrite(RELAY_PINS[i], RELAY_OFF);
    valveState[i] = false;
  }

  // ... aqui entra o seu código já existente de WiFi e dos certificados:
  // net.setCACert(AWS_CERT_CA);
  // net.setCertificate(AWS_CERT_CRT);
  // net.setPrivateKey(AWS_CERT_PRIVATE);

  conectarMQTT();
}

void loop() {
  // client.loop() precisa rodar com frequência, senão as mensagens recebidas
  // não são processadas. Evite delay() longo dentro do loop principal.
  if (!client.connected()) conectarMQTT();
  client.loop();

  // ... seu ciclo de leitura de sensores e publicação da telemetria ...
}

/* ---------------------------------------------------------------------------
 * PASSO 4: reportar o estado na telemetria.
 *
 * Ao montar o JSON de cada linha, use o vetor valveState[] — é assim que o
 * aplicativo confirma que o comando foi executado de fato:
 *
 *   for (int i = 0; i < NUM_LINES; i++) {
 *     JsonObject linha   = lines.createNestedObject();
 *     linha["line_id"]      = i + 1;
 *     linha["avg_humidity"] = mediaUmidade(i);
 *     linha["valve_state"]  = valveState[i];   // <<< estado real da válvula
 *     // ... vetor "sensors" ...
 *   }
 *
 * TESTE RÁPIDO (sem mexer em relé):
 *   1. Suba só o subscribe + o Serial.println do callback.
 *   2. No aplicativo, abra a válvula da Linha 1.
 *   3. Se aparecer no monitor serial:
 *        [MQTT] mensagem em ceres/irrigacao/comandos (78 bytes)
 *        [CMD] Linha 1 -> ABERTA (GPIO 13)
 *      ...está funcionando. A partir daí é só ligar no relé.
 * ------------------------------------------------------------------------- */
