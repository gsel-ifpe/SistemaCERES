<h1 align="center">🌱 CERES — Sistema de Irrigação Inteligente</h1>

<p align="center">
  <b>Plataforma IoT completa para monitorar e controlar irrigação por linhas em campo e estufa</b><br>
  Módulos <b>ESP32</b> leem a umidade do solo e acionam válvulas; a telemetria sobe por
  <b>MQTT → AWS IoT Core → DynamoDB</b>; um <b>backend Node.js</b> processa os dados e um
  <b>app Flutter</b> (mobile · web · desktop) exibe tudo em tempo real e permite abrir/fechar
  válvulas remotamente — manual ou por automação.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Node.js-Express_5-339933?logo=nodedotjs&logoColor=white">
  <img src="https://img.shields.io/badge/Flutter-mobile·web·desktop-02569B?logo=flutter&logoColor=white">
  <img src="https://img.shields.io/badge/AWS-IoT_Core_+_DynamoDB-FF9900?logo=amazonaws&logoColor=white">
  <img src="https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white">
  <img src="https://img.shields.io/badge/MQTT-Mosquitto-660066?logo=mqtt&logoColor=white">
  <img src="https://img.shields.io/badge/Realtime-Socket.IO-010101?logo=socketdotio&logoColor=white">
  <img src="https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white">
  <img src="https://img.shields.io/badge/Auth-JWT_+_bcrypt-000000?logo=jsonwebtokens&logoColor=white">
  <img src="https://img.shields.io/badge/license-MIT-green">
</p>

> Projeto **DPESQ · GSEL · IFPE Garanhuns**

---

## 📸 Demonstração

> _Substitua os placeholders abaixo por capturas reais do app (arraste as imagens
> para `docs/screenshots/` e ajuste os caminhos). Um GIF do painel em tempo real e do
> controle de válvula tem muito mais impacto que texto._

|            Painel / Dashboard            |             Monitoramento em tempo real             |
| :--------------------------------------: | :-------------------------------------------------: |
| ![Dashboard](docs/screenshots/dashboard.png) | ![Monitoramento](docs/screenshots/monitoramento.png) |
|          **Controle de válvulas**        |                **Onboarding de módulo**              |
| ![Controle](docs/screenshots/controle.png) |   ![Onboarding](docs/screenshots/onboarding.png)    |

---

## ✨ Destaques técnicos

- **IoT ponta a ponta** — do firmware ESP32 (sensores + válvulas) até o app, passando por
  MQTT, AWS IoT Core, DynamoDB e uma API REST.
- **Persistência poliglota com propósito** — **PostgreSQL** para dados relacionais (usuários,
  dispositivos, configuração de válvulas) e **DynamoDB** para a série temporal de leituras.
- **Tempo real** — telemetria e estado das válvulas propagados ao app via **Socket.IO**.
- **Controle de acesso por papéis (RBAC)** — Administrador, Técnico de campo e Agricultor,
  cada um com permissões distintas.
- **Onboarding plug-and-play** — um módulo recém-ligado é **detectado automaticamente** pelo
  `device_id` que publica; o técnico o cadastra em um clique, sem digitar código.
- **Status "online" derivado do `last_seen`** — nunca fica preso após um restart do servidor.
- **Infra reproduzível** — `docker compose up` sobe API + PostgreSQL + DynamoDB Local +
  Mosquitto; segurança com Helmet, CORS, JWT e bcrypt; CI no GitHub Actions.
- **Um código, várias plataformas** — o mesmo app Flutter roda em Android, Web e Windows.

---

## Sumário
- [Pré-requisitos](#pré-requisitos)
- [Subindo localmente](#subindo-localmente)
  - [1. Clonar o repositório](#1-clonar-o-repositório)
  - [2. Configurar variáveis de ambiente](#2-configurar-variáveis-de-ambiente)
  - [3. Subir o backend com Docker](#3-subir-o-backend-com-docker)
  - [4. Instalar dependências e rodar o app Flutter](#4-instalar-dependências-e-rodar-o-app-flutter)
  - [5. Simular telemetria (sem hardware)](#5-simular-telemetria-sem-hardware)
- [Credenciais padrão](#credenciais-padrão)
- [Verificar se está funcionando](#verificar-se-está-funcionando)
- [Configuração para AWS (produção)](#configuração-para-aws-produção)
- [Arquitetura](#arquitetura)
- [Papéis de usuário](#papéis-de-usuário)
- [Fluxo de cadastro de um novo módulo (onboarding)](#fluxo-de-cadastro-de-um-novo-módulo-onboarding)
- [Formato da telemetria (ESP32)](#formato-da-telemetria-esp32)
- [Principais endpoints da API](#principais-endpoints-da-api)
- [Status e pendências](#status-e-pendências)

---

## Pré-requisitos

| Ferramenta | Versão mínima | Finalidade |
|---|---|---|
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) | 24+ | Orquestrar backend, bancos de dados e broker MQTT |
| [Docker Compose](https://docs.docker.com/compose/) | v2 (incluso no Docker Desktop) | Gerenciar os containers |
| [Flutter SDK](https://docs.flutter.dev/get-started/install) | 3.10+ | Rodar e compilar o aplicativo |
| Git | qualquer | Clonar o repositório |

> **Windows:** o Docker Desktop deve estar configurado com o backend **WSL 2**.
> Confirme em *Settings → General → Use the WSL 2 based engine*.

---

## Subindo localmente

### 1. Clonar o repositório

```bash
git clone <URL-do-repositório>
cd CERES
```

### 2. Configurar variáveis de ambiente

Copie o arquivo de exemplo para `.env` e revise os valores:

```bash
cp CERES_BACKEND/.env.example CERES_BACKEND/.env
```

O `.env` padrão já está pronto para desenvolvimento local — sem alterações, os
serviços se comunicam pelos nomes dos containers Docker. As variáveis são:

```dotenv
# Servidor
NODE_ENV=development
PORT=8080

# JWT
JWT_SECRET=supersecreto123      # troque em produção
JWT_EXPIRES_IN=1d

# PostgreSQL
PG_USER=admin
PG_PASSWORD=admin
PG_DATABASE=smart_irrigation
PG_HOST=postgres                # nome do container Docker
PG_PORT=5432

# Broker MQTT
MQTT_URL=mqtt://mosquitto:1883  # nome do container Docker

# Admin inicial (criado automaticamente no primeiro boot)
ADMIN_EMAIL=admin@admin.com
ADMIN_PASSWORD=admin123

# CORS
ALLOWED_ORIGIN=http://localhost:8080

# DynamoDB Local (modo dev — aponte para http://dynamodb-local:8000)
DYNAMO_TABLE=sensor_data
AWS_REGION=us-east-1
DYNAMO_ENDPOINT=http://dynamodb-local:8000

# AWS (produção) — deixe em branco no dev
AWS_ACCESS_KEY_ID=
AWS_SECRET_ACCESS_KEY=
```

### 3. Subir o backend com Docker

```bash
cd CERES_BACKEND
docker compose up --build
```

O Docker irá, nessa ordem:
1. Construir a imagem Node.js do servidor
2. Subir o **PostgreSQL 16** e executar `init/postgres-init.sql`
3. Subir o **DynamoDB Local** e criar a tabela `sensor_data` via `init/dynamo-init.js`
4. Subir o broker **Mosquitto** (MQTT)
5. Iniciar a **API REST** (aguarda os demais serviços estarem saudáveis)

Aguarde a mensagem `Server running on port 8080` no terminal. O seed cria o
usuário admin automaticamente.

**Portas expostas:**

| Serviço | Porta | Protocolo |
|---|---|---|
| API REST | 8080 | HTTP |
| PostgreSQL | 5432 | TCP |
| DynamoDB Local | 8000 | HTTP |
| MQTT (TCP) | 1883 | MQTT |
| MQTT (WebSocket) | 9001 | WS |

Para parar:
```bash
docker compose down          # para os containers
docker compose down -v       # para + apaga os volumes (reseta os dados)
```

### 4. Instalar dependências e rodar o app Flutter

```bash
cd CERES_FRONTEND
flutter pub get
```

Ajuste a URL da API em `lib/services/api_service.dart` conforme o dispositivo:

| Destino | URL |
|---|---|
| Emulador Android | `http://10.0.2.2:8080/api` |
| Dispositivo físico (mesma rede Wi-Fi) | `http://<IP-da-máquina>:8080/api` |
| Web ou desktop (localhost) | `http://localhost:8080/api` |

Rodar o app:

```bash
flutter devices                  # lista dispositivos disponíveis
flutter run -d chrome            # Web
flutter run -d windows           # Desktop Windows
flutter run -d emulator-5554     # Emulador Android (id pode variar)
flutter run                      # dispositivo físico conectado via USB
```

Build para distribuição:

```bash
flutter build apk --release      # Android APK
flutter build web --release      # Web
flutter build windows --release  # Windows
```

### 5. Simular telemetria (sem hardware)

Abra o arquivo `mqtt_simulator.html` diretamente no navegador.  
Configure: broker `ws://localhost:9001`, `device_id` `3J9pR7` →
**Conectar** → **Iniciar automático**.

O simulador publica telemetria periódica no tópico
`sensors/3J9pR7/telemetry`, permitindo testar todo o fluxo sem nenhum ESP32.

---

## Credenciais padrão

| Campo | Valor |
|---|---|
| E-mail | `admin@admin.com` |
| Senha | `admin123` |

> Altere `ADMIN_EMAIL` e `ADMIN_PASSWORD` no `.env` antes de qualquer deploy
> fora do ambiente local.

---

## Verificar se está funcionando

```bash
# Health-check da API
curl http://localhost:8080/api/health
# Resposta esperada: {"status":"ok"}

# Fazer login e obter token JWT
curl -s -X POST http://localhost:8080/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@admin.com","password":"admin123"}' | jq .
```

---

## Configuração para AWS (produção)

No `.env`, comente `DYNAMO_ENDPOINT` e preencha as **chaves IAM programáticas**
(não é o login do console AWS — crie em *IAM → Usuários → Security credentials
→ Create access key*):

```dotenv
AWS_ACCESS_KEY_ID=SUA_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY=SUA_SECRET_ACCESS_KEY
# DYNAMO_ENDPOINT=http://dynamodb-local:8000   ← comente esta linha
```

Crie a tabela e verifique a conexão:
```bash
node scripts/create-table.mjs   # cria sensor_data (device_id HASH + timestamp RANGE)
node scripts/check-dynamo.mjs   # confirma conexão e mostra o schema
```

### Conectar ao ESP32 via AWS IoT Core

O backend conecta ao **IoT Core como cliente MQTT** (o IoT Core é o broker; o
backend grava no DynamoDB). Assim o firmware do ESP32 só precisa publicar a
telemetria e assinar o tópico de comandos — nenhuma lógica de nuvem no device.

1. **Certificado do backend:** IoT Core → Segurança → Certificados → criar,
   **ativar** e anexar uma **política** com `iot:Connect/Subscribe/Receive/Publish`.
   Baixe os 3 arquivos para `CERES_BACKEND/certs/` como `device.pem.crt`,
   `private.pem.key`, `AmazonRootCA1.pem`.
2. **`.env`** (seção IoT Core):
```dotenv
IOT_ENDPOINT=xxxxxxxx-ats.iot.us-east-1.amazonaws.com
IOT_CERT_PATH=/usr/src/app/certs/device.pem.crt
IOT_KEY_PATH=/usr/src/app/certs/private.pem.key
IOT_CA_PATH=/usr/src/app/certs/AmazonRootCA1.pem
IOT_CLIENT_ID=ceres-backend
MQTT_TELEMETRY_TOPIC=#          # ajuste ao tópico real do device em produção
```
3. Suba o backend. No log deve aparecer `✅ Conectado ao broker MQTT (AWS IoT Core ...)`.
   O dispositivo aparece em **Dispositivos → Detectados** para cadastro.

> **Comandos de válvula:** o ESP32 deve **assinar `devices/<device_id>/command`**
> para receber abrir/fechar (manual e automação).
>
> 🔒 Os certificados ficam em `CERES_BACKEND/certs/` (no `.gitignore`). Em
> produção, restrinja a política do IoT ao tópico real e rotacione as chaves.

---

---

## Arquitetura

Cada **ESP32** é, ao mesmo tempo, o **módulo controlador** (lê sensores de
umidade e aciona válvulas por linha) e publica a telemetria. Os dados vão para o
**DynamoDB** na AWS; o **backend** lê esses dados e o **app** os exibe.

```mermaid
flowchart TB
    subgraph campo["🌾 Campo / Estufa"]
        esp["ESP32<br/>controlador + sensores de umidade + válvulas"]
    end

    subgraph aws["☁️ AWS"]
        iot["IoT Core<br/>(broker MQTT)"]
        dynamo[("DynamoDB<br/>sensor_data<br/>série temporal")]
    end

    subgraph backend["🖥️ Backend Node.js (Express)"]
        api["API REST + JWT<br/>Socket.IO (tempo real)"]
        pg[("PostgreSQL<br/>usuários · dispositivos · válvulas")]
    end

    app["📱 App Flutter<br/>mobile · web · desktop"]

    esp -- "telemetria (MQTT)" --> iot
    iot --> dynamo
    iot -- "comandos de válvula" --> esp
    dynamo -- "leituras" --> api
    api <--> pg
    api <-- "HTTPS / JSON · WebSocket" --> app
    app -- "abrir/fechar válvula" --> api
```

**Bancos:**
- **PostgreSQL** — usuários, dispositivos (cadastro), configuração de válvulas.
- **DynamoDB** — séries temporais das leituras de umidade (`sensor_data`).

> **Status online de um módulo** é *derivado* do `last_seen` (último contato),
> não gravado fixo — assim um reinício do servidor nunca deixa um módulo preso
> como "online".

---

## Papéis de usuário

| Papel | Acessa | Pode |
|---|---|---|
| **Administrador** | Painel, Dispositivos, Usuários, Perfil | tudo: gerenciar usuários, cadastrar/atribuir/**desvincular** dispositivos |
| **Técnico de campo** | Dispositivos, Monitoramento, Perfil | cadastrar e **atribuir** dispositivos, ver todos os módulos, conferir telemetria. **Não** gerencia usuários nem desvincula |
| **Agricultor** | Dashboard, Monitoramento, Histórico, Controle, Perfil, Configurações | ver e controlar **apenas os próprios** módulos |

O admin cria usuários em **Usuários → Novo**, escolhendo o papel
(Agricultor ou Técnico de campo). Todo usuário novo recebe **senha temporária**
e é obrigado a trocá-la no primeiro login.

---

## Fluxo de cadastro de um novo módulo (onboarding)

O cadastro tem **duas metades**: o hardware/conectividade (feito em campo) e o
registro no sistema (feito no app). O sistema foi desenhado para ser
**plug-and-play**: o técnico não precisa digitar o código do módulo à mão.

### Passo a passo

**No campo (equipe técnica / firmware do ESP32):**
1. Instalar sensores de umidade, válvulas e o módulo ESP32.
2. Provisionar no ESP32 as credenciais de **WiFi** e o **certificado/credencial
   da AWS** (feito no próprio dispositivo — ex.: portal cativo no boot).
3. Ligar o módulo. Ele passa a publicar a telemetria com seu `device_id`.

**No aplicativo (admin ou técnico):**
4. Abrir **Dispositivos**. O módulo recém-ligado aparece automaticamente na
   seção **"Detectados — aguardando cadastro"** (cartão laranja), mostrando o
   código e a hora do último dado recebido.
5. Tocar em **"Cadastrar"**. O diálogo abre **já preenchido com o código**
   (travado, sem risco de digitação errada).
6. Escolher **Campo** ou **Estufa**, dar um **nome**, a **localização** e o
   **agricultor responsável**.
7. Confirmar. O módulo migra para **"Dispositivos vinculados"** e os dados
   passam a aparecer para aquele agricultor.

```
  ESP32 ligado  ──►  aparece em "Detectados"  ──►  1 clique "Cadastrar"
                                                   (código já preenchido)
                          ──►  escolhe tipo/dono  ──►  vinculado ✅
```

> **Como funciona a detecção:** quando um módulo ainda não cadastrado envia
> dados, eles já são gravados no DynamoDB. O backend cruza os `device_id` que
> têm leituras com os dispositivos já cadastrados e expõe os que faltam em
> `GET /api/devices/discovered`. O ponto-chave é que o **código cadastrado tem
> que ser igual ao `device_id` que o ESP32 publica** — e o fluxo de detecção
> garante isso automaticamente.

### Reatribuir ou desvincular
- **Reatribuir** a outro agricultor: menu do card → "Reatribuir a usuário".
- **Desvincular** (somente admin): menu do card → "Desvincular".
  Re-cadastrar o mesmo código depois é permitido (o registro é reativado).

---

## Formato da telemetria (ESP32)

Tópico MQTT: `sensors/<device_id>/telemetry`

```json
{
  "device_id": "3J9pR7",
  "timestamp": "2025-05-22T14:30:00Z",
  "rtc_synced": true,
  "connectivity": { "wifi": true, "aws": true },
  "lines": [
    {
      "line_id": 1,
      "avg_humidity": 45.2,
      "valve_state": true,
      "sensors": [
        { "sensor_id": 1, "humidity": 43.1 },
        { "sensor_id": 2, "humidity": 47.3 }
      ]
    }
  ]
}
```

**Como o backend interpreta** (quando está no caminho de ingestão MQTT):
- `avg_humidity` de cada linha → leitura `umidade_media`;
- cada `sensors[].humidity` → leitura `umidade`;
- `valve_state` → sincroniza o estado da válvula da linha (cria a config por
  linha automaticamente — Nº de linhas é dinâmico, suporta as 9 do ESP32);
- `rtc_synced` e `connectivity` são ignorados hoje (podem virar selo no app).

**Comandos de válvula** (app → módulo): `devices/<device_id>/command`
```json
{ "command": "valve", "line_id": 1, "state": "open", "timestamp": "..." }
```

---


## Principais endpoints da API

| Método | Rota | Acesso |
|---|---|---|
| POST | `/api/auth/login` | público |
| PUT | `/api/auth/change-password` | autenticado |
| GET | `/api/users/me` · PUT `/api/users/me` | autenticado |
| GET/POST/DELETE | `/api/users` · PUT `/api/users/:id/reset-password` | admin |
| GET | `/api/devices` | autenticado (admin/técnico veem todos; agricultor, os seus) |
| GET | `/api/devices/discovered` | admin/técnico |
| POST | `/api/devices` · PATCH `/api/devices/:id/assign` | admin/técnico |
| DELETE | `/api/devices/:id` | admin |
| GET | `/api/devices/:code/status` | autenticado |
| GET | `/api/valves/:device_code` · POST `.../command` · PUT `.../automation` | autenticado |
| GET | `/api/sensors/recent/:device` · `/api/sensors/history/:device` | autenticado |

---

## Status e pendências

- ✅ Backend, app (mobile/web), simulador e fluxo de onboarding validados — ver
  [RELATORIO_TESTES.md](RELATORIO_TESTES.md).
- ⏳ **Conexão real com a AWS:** aguardando a chave IAM. Ao conectar, restam 3
  ajustes para a Opção B (IoT Core grava direto no Dynamo): alinhar o formato do
  item lido, derivar "online" pela última leitura e enviar comandos via IoT
  Core. O modo local atual já cobre todo o resto.
- ⏳ Persistência das preferências de notificação, upload de foto e exportar CSV.
