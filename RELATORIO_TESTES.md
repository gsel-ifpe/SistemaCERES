# Relatório de Testes — Sistema CERES (Smart Irrigation)

**Última atualização:** 05/06/2026
**Responsável:** Equipe de desenvolvimento
**Escopo:** Validação das correções de bugs, do redesenho visual 2.0 e do fluxo
de cadastro de dispositivos (onboarding) com papel de técnico, em ambiente
integrado com o simulador MQTT.

---

## 1. Ambiente de Teste

| Componente | Versão / Configuração |
|---|---|
| Docker Engine | 29.4.2 |
| Docker Compose | v5.1.3 |
| Backend (Node.js) | container `server`, porta 8080 |
| PostgreSQL | 16 (porta 5432) |
| DynamoDB Local | porta 8000 (`-inMemory -sharedDb`) |
| Mosquitto (MQTT) | 2 (TCP 1883 / WebSocket 9001) |
| Flutter | build web validado (compila p/ mobile + web) |
| Simulador | `mqtt_simulator.html` (publica em `sensors/<device_id>/telemetry`) |
| Admin (seed) | `admin@admin.com` / `admin123` |

---

## 2. Rodadas de Teste

### Rodada 1 — Correção dos bugs reportados (integração, 13/13 ✅)

Reproduziu o fluxo real via API REST + MQTT (publicação idêntica ao simulador).

| Verificação | Resultado |
|---|---|
| Login admin | ✅ |
| Criar usuário agricultor | ✅ |
| Criar device atribuído a um usuário (owner correto) | ✅ |
| Device nasce inativo/offline | ✅ |
| Telemetria via MQTT processada (3 linhas / 7 sensores) | ✅ |
| Device fica **online** após telemetria | ✅ |
| **+10 leituras gravadas sem sobrescrita** (chave única) | ✅ |
| Tipos `umidade` e `umidade_media` presentes, com `read_time` | ✅ |
| Reatribuir device a outro usuário | ✅ |
| Editar perfil via `PUT /users/me` | ✅ |
| Agricultor bloqueado de criar device (403) | ✅ |

**Teste de borda — status derivado:** forçado `status='online'` no banco com
`last_seen` de 2 min atrás → a API retornou `inativo`/`online:false`.
**Confirma que o device não fica preso em "online" após reinício.**

### Rodada 2 — Redesenho Visual 2.0 (estático)

| Verificação | Resultado |
|---|---|
| `flutter analyze` (projeto inteiro) | ✅ 0 erros / 0 warnings (apenas infos de estilo) |
| `flutter build web --no-tree-shake-icons` | ✅ compilado (`build/web`) |
| Wasm dry run | ✅ sucesso |

Cobriu: tema central com a paleta da marca, header inteligente (fixo no mobile /
oculta-reaparece no desktop), auto-refresh em todas as telas de dados,
componentes animados e gráficos fl_chart aprimorados.

### Rodada 3 — Tipo de dispositivo (Campo/Estufa)

| Verificação | Resultado |
|---|---|
| Criar device com `type=estufa` → persiste e retorna `type` | ✅ |
| Device nasce inativo/offline | ✅ |

### Rodada 4 — Onboarding plug-and-play + papel de técnico (10/10 ✅)

| Verificação | Resultado |
|---|---|
| Criar usuário com papel **técnico** | ✅ |
| Login do técnico | ✅ |
| Técnico **lista todos** os dispositivos | ✅ |
| Técnico **bloqueado** de criar usuário (403) | ✅ |
| ESP32 **não cadastrado** publica telemetria | ✅ |
| Aparece em `GET /devices/discovered` (detecção) | ✅ |
| Técnico **cadastra** o detectado (tipo campo) | ✅ |
| Device **sai** da lista de detectados após cadastro | ✅ |
| Técnico **bloqueado** de desvincular device (403, só admin) | ✅ |

### Rodada 5 — Integração AWS real (IoT Core + DynamoDB) ✅

Arquitetura validada com o **dispositivo físico `Ceres_Atlas`**:
`ESP32 → AWS IoT Core (broker) → Backend (assina via MQTT/TLS) → DynamoDB (AWS) → App`.

| Verificação | Resultado |
|---|---|
| Tabela `sensor_data` criada na AWS (`create-table.mjs`) | ✅ |
| Backend conecta no IoT Core via certificado (mTLS) | ✅ (estável, sem loop) |
| Backend grava telemetria real no DynamoDB da AWS | ✅ (256 itens / 32 msgs) |
| `Ceres_Atlas` aparece em `/devices/discovered` e é cadastrado | ✅ |
| Leituras reais retornam pela API | ✅ |

**Bug de integração corrigido:** loop de reconexão no IoT Core — causado por
**clientId fixo** (a AWS derruba id repetido) e por **política sem `iot:Subscribe`**.
Correção: clientId único por conexão + política com Subscribe/Receive.

**Limpeza de dados:** linhas **sem sensor** (`sensors: []`) não geram mais leitura
(evitava 192 itens `umidade_media: 0` inúteis no Atlas); valores exibidos
arredondados a 1 casa; opções de agrupamento do Histórico adaptam-se à
quantidade de dados.

---

## 3. Bugs encontrados e corrigidos (consolidado)

| # | Bug | Causa | Correção |
|---|---|---|---|
| 1 | Device "online" sem estar / preso após reinício | timer em memória + `status` fixo no banco | coluna `last_seen` + status **derivado** na leitura |
| 2 | Não atribuía device a usuário | `createDevice` forçava admin; UI sem seletor; sem reatribuição | `user_id` no create + `PATCH /:id/assign` + UI com dropdown |
| 3 | Botão de usuário com nome fixo "Otton" | hardcoded no `header.dart` | usa `ApiService.currentUser` + navegação por papel |
| 4 | Dados do simulador não apareciam | `ExpressionAttributeNames {#ts}` não usado → ValidationException 500; e sobrescrita de leituras | `#ts` só com filtro de período; sort key única + `read_time`; Monitoramento atualiza status |
| 5 | Botões sem ação (Editar Perfil etc.) | sem endpoint / handlers | `PUT /users/me`; navegação por papel; itens mortos removidos |
| 6 | Re-vinculação impossível (UNIQUE device_code) | soft-delete deixava o código ocupado | `createDevice` reativa registro soft-deletado |
| 7 | Endpoint `/devices/:code/status` órfão | não estava montado nas rotas | rota registrada |
| 8 | DynamoDB local quebrava leitura/escrita | chaves **placeholder da AWS** vazando para o cliente local | modo local usa credencial fictícia fixa (`local`/`local`) |

---

## 4. Itens não cobertos / pendências

- **AWS conectada e validada** ✅ (Rodada 5). Falta apenas **endurecer para
  produção**: restringir a política do IoT (hoje `*`) ao tópico real, rotacionar
  a access key usada no teste, e enviar **comandos de válvula via IoT Core** (o
  device precisa assinar `devices/<id>/command`).
- **Validação visual clique-a-clique do app** não automatizada (as telas
  dependem de endpoints já validados pela API).
- **Preferências de notificação** ficam em memória na sessão (persistência
  pendente); **push real (FCM)** depende de projeto Firebase.
- **Upload de foto de perfil** segue como placeholder. (Exportar CSV do Histórico
  já implementado.)

---

## 5. Conclusão

Todas as falhas reportadas foram **reproduzidas, corrigidas e validadas**; o
redesenho 2.0 compila para mobile e web; o tipo Campo/Estufa e o fluxo de
onboarding com papel de técnico funcionam de ponta a ponta. Oito bugs (cinco
reportados + três descobertos) foram resolvidos.

**Status final: APROVADO** — Rodada 1: 13/13 · Rodada 4: 10/10 · Build web: ✅.
