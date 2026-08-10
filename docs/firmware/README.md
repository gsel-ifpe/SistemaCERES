# Integração do firmware ESP32 — comandos de válvula

Referência para a equipe de hardware fechar o ciclo de controle do CERES.
A telemetria já funciona; falta o ESP32 **receber e executar** os comandos.

📄 Código comentado: [`ceres_esp32_comandos.ino`](ceres_esp32_comandos.ino)

---

## Contrato de comunicação

| | Tópico | Quem publica | Quem assina |
|---|---|---|---|
| **Telemetria** | `ceres/irrigacao/dados` | ESP32 | backend ✅ |
| **Comandos** | `ceres/irrigacao/comandos` | backend ✅ | **ESP32 ← falta** |

> ⚠️ Estes são os únicos tópicos autorizados pela **policy do certificado** do
> device no IoT Core. Não use `sensors/.../telemetry` nem `devices/.../command`
> — esse padrão não está liberado e a AWS vai recusar a conexão (rc=-2 ou
> desconexão logo após o subscribe).

Broker: **AWS IoT Core** — `a2n2vfvla07u63-ats.iot.us-east-1.amazonaws.com:8883`
(MQTT sobre TLS com certificado). QoS **1** nos dois sentidos.

### Comando enviado pelo servidor
```json
{ "device_id": "Ceres_Atlas", "command": "valve", "line_id": 1, "state": "open", "timestamp": "2026-08-04T23:40:29Z" }
```
- `device_id` — **para quem é o comando**. Ver o aviso abaixo.
- `line_id` — número da linha de irrigação (começa em 1)
- `state` — `"open"` (abrir) ou `"closed"` (fechar)

> 🚨 **O tópico de comandos é compartilhado — confira o `device_id`.**
>
> `ceres/irrigacao/comandos` é o mesmo para todos os equipamentos, e o MQTT
> entrega toda mensagem a todo assinante. Sem conferir o `device_id`, **abrir a
> válvula de um produtor abre a válvula de todos os equipamentos do sistema**,
> inclusive os de outros donos.
>
> ```c
> const char* alvo = doc["device_id"] | "";
> if (strcmp(alvo, DEVICE_ID) != 0) return;   // não é para mim
> ```
>
> Descarte também quando `device_id` não vier: um comando sem destinatário
> declarado, num tópico compartilhado, não tem como ser atribuído a este
> equipamento.
>
> Isso é um remendo. A correção estrutural é dar um tópico a cada equipamento
> (`ceres/irrigacao/comandos/<device_code>`), para que a política do certificado
> impeça um equipamento de sequer escutar os comandos dos outros. Exige mudar a
> *policy* no IoT Core, o `MQTT_COMMAND_TOPIC` do servidor e o `subscribe` do
> firmware — os três ao mesmo tempo.

Também pode chegar `"command": "automation"` — **pode ignorar**. É apenas
informativo: a comparação umidade × limite é feita no servidor, que envia o
comando `valve` já resolvido.

### Confirmação de execução
O firmware deve refletir o novo estado no campo `valve_state` da linha na
**próxima telemetria**. É assim que o aplicativo confirma que o comando foi
executado — não existe outro canal de confirmação obrigatório.

---

## Checklist de integração

- [ ] `client.setCallback(...)` registrado
- [ ] `client.subscribe("ceres/irrigacao/comandos", 1)` **após cada conexão**
- [ ] **`device_id` conferido no início do callback** — sem isso o comando de
      um produtor aciona a válvula de todos
- [ ] `client.setBufferSize(2048)` — o padrão (256 B) descarta a telemetria
- [ ] `client.loop()` chamado com frequência no `loop()`
- [ ] Relés inicializados **fechados** no `setup()`
- [ ] `valve_state` da telemetria alimentado pelo estado real das válvulas
- [ ] Política do certificado no IoT Core com `iot:Subscribe` **e** `iot:Receive`

---

## Erros comuns

| Sintoma | Causa provável |
|---|---|
| Conecta e cai em poucos segundos | Política sem `iot:Subscribe`/`iot:Receive`, ou `clientId` repetido (a AWS derruba o cliente duplicado) |
| `client.connect()` retorna `rc=-2` | Certificado/chave/CA incorretos ou não ativados no IoT Core |
| Mensagem chega truncada ou não chega | Buffer padrão do PubSubClient (256 B) — usar `setBufferSize(2048)` |
| Comando não é processado | Falta `client.loop()` no laço principal, ou `delay()` longo bloqueando |
| App não reflete a abertura | `valve_state` da telemetria não está usando o estado real do relé |

---

## Teste rápido (sem acionar relé)

1. Implemente apenas o `subscribe` + `Serial.println` no callback.
2. No aplicativo, abra a válvula da Linha 1.
3. Esperado no monitor serial:
   ```
   [MQTT] mensagem em ceres/irrigacao/comandos (78 bytes)
   [CMD] Linha 1 -> ABERTA (GPIO 13)
   ```

Funcionou? Então é só ligar o `digitalWrite` no relé correspondente.

> **Tópico diferente?** Se o firmware já assina outro tópico, não precisa mudar
> o código: o servidor tem a variável `MQTT_COMMAND_TOPIC` e passa a publicar
> no tópico informado. Basta avisar qual é.
