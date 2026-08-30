# 🚀 CERES — Guia de Implantação (Produção)

Passo a passo para colocar o sistema no ar: **API + site** num servidor AWS EC2
com HTTPS, e o **aplicativo Android** distribuível.

Arquitetura de produção:

```
ESP32 ──MQTT/TLS──► AWS IoT Core ──► Backend (EC2) ──► DynamoDB (AWS)
                                          │  └────────► PostgreSQL (no EC2)
                                          ▼
                                    Caddy (HTTPS)
                                    ├── api.seudominio.com  → API
                                    └── app.seudominio.com  → site (Flutter Web)
```

---

## 1. Servidor (EC2 t3.micro — free tier 12 meses)

### 1.1 Criar a instância
Console AWS → **EC2 → Launch instance**:

| Campo | Valor |
|---|---|
| Nome | `ceres-backend` |
| AMI | **Ubuntu Server 24.04 LTS** |
| Tipo | **t3.micro** (elegível ao free tier) |
| Key pair | criar um novo e **guardar o arquivo `.pem`** |
| Armazenamento | 20 GB gp3 |

Em **Network settings → Edit**, libere no *security group*:

| Porta | Origem | Para quê |
|---|---|---|
| 22 (SSH) | **Meu IP** | administração |
| 80 (HTTP) | 0.0.0.0/0 | validação do certificado |
| 443 (HTTPS) | 0.0.0.0/0 | API e site |

> ⚠️ **Não** libere 5432 (Postgres) nem 8080. O `docker-compose.prod.yml` já
> mantém os dois acessíveis apenas internamente.

Depois de criada, aloque um **Elastic IP** (EC2 → Elastic IPs → Allocate →
Associate à instância). Sem isso o IP muda a cada reinício.

### 1.2 Conectar e preparar
```bash
ssh -i sua-chave.pem ubuntu@SEU_IP_ELASTICO

sudo apt update && sudo apt install -y docker.io docker-compose-v2 git
sudo usermod -aG docker ubuntu && newgrp docker
```

### 1.3 Clonar e configurar
```bash
git clone https://github.com/gsel-ifpe/SistemaCERES.git
cd SistemaCERES/CERES_BACKEND

cp .env.example .env
nano .env        # preencha conforme abaixo
```

No `.env` de produção:
```dotenv
NODE_ENV=production
JWT_SECRET=<gere um novo: openssl rand -hex 48>
ADMIN_EMAIL=admin@seudominio.com
ADMIN_PASSWORD=<senha forte>
ALLOWED_ORIGIN=https://app.seudominio.com

# DynamoDB na AWS
AWS_ACCESS_KEY_ID=<chave do usuário IAM ceres-backend>
AWS_SECRET_ACCESS_KEY=<secret>
AWS_REGION=us-east-1
DYNAMO_TABLE=sensor_data
SENSOR_TTL_DAYS=90
# DYNAMO_ENDPOINT=            ← deixe COMENTADO

# AWS IoT Core
IOT_ENDPOINT=a2n2vfvla07u63-ats.iot.us-east-1.amazonaws.com
IOT_CERT_PATH=/usr/src/app/certs/device.pem.crt
IOT_KEY_PATH=/usr/src/app/certs/private.pem.key
IOT_CA_PATH=/usr/src/app/certs/AmazonRootCA1.pem
IOT_CLIENT_ID=ceres-backend
MQTT_TELEMETRY_TOPIC=ceres/irrigacao/dados
MQTT_COMMAND_TOPIC=ceres/irrigacao/comandos
```

> ⚠️ **`MQTT_COMMAND_TOPIC` não é opcional.** Sem ela o backend usa o padrão
> `devices/{device}/command`, que o firmware não assina. E como a política do
> IoT Core hoje é `*`, a AWS **aceita** o publish: o log diz "comando enviado",
> o app mostra a válvula aberta e nada acontece no campo. Confira no log de
> subida a linha `Comandos (publica): ceres/irrigacao/comandos`.

Envie os **certificados do IoT Core** (da sua máquina):
```bash
scp -i sua-chave.pem certs/* ubuntu@SEU_IP:~/SistemaCERES/CERES_BACKEND/certs/
```

### 1.4 Apontar o domínio
No painel do seu registrador (Registro.br, Cloudflare…), crie dois registros **A**
apontando para o **Elastic IP**:

| Nome | Tipo | Valor |
|---|---|---|
| `api` | A | SEU_IP_ELASTICO |
| `app` | A | SEU_IP_ELASTICO |

Aguarde a propagação (`ping api.seudominio.com` deve responder o seu IP).

### 1.5 Subir
```bash
export DOMAIN=api.seudominio.com
docker compose -f docker-compose.yml -f docker-compose.prod.yml \
  --profile proxy --profile backup up -d --build

docker compose logs -f server     # esperar "Conectado ao broker MQTT (AWS IoT Core...)"
```

Teste: `curl https://api.seudominio.com/api/health` → `{"status":"ok"}`

> O Caddy emite e renova o certificado HTTPS automaticamente (Let's Encrypt).

---

## 2. Site (Flutter Web)

O ponto crítico: **compilar apontando para a API de produção**. Sem o
`--dart-define`, o app procura `localhost` e não conecta.

```bash
cd CERES_FRONTEND
flutter build web --release \
  --dart-define=API_BASE_URL=https://api.seudominio.com/api
```

O resultado fica em `build/web`. Publique de uma destas formas:

**a) No próprio servidor (junto com a API)** — adicione ao `Caddyfile`:
```
app.seudominio.com {
	encode gzip
	root * /srv/ceres-web
	try_files {path} /index.html
	file_server
}
```
E monte a pasta no serviço `caddy` do compose:
```yaml
      - ./web:/srv/ceres-web:ro
```
Envie os arquivos: `scp -r build/web/* ubuntu@SEU_IP:~/SistemaCERES/CERES_BACKEND/web/`

**b) Hospedagem estática gratuita** (Netlify, Vercel, Cloudflare Pages):
arraste a pasta `build/web` no painel. Lembre de manter `ALLOWED_ORIGIN`
no `.env` igual ao domínio gerado.

---

## 3. Aplicativo Android (APK assinado)

### 3.1 Gerar a chave de assinatura (uma única vez)
```bash
keytool -genkey -v -keystore ~/ceres-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias ceres
```
> 🔒 Guarde o arquivo `.jks` e as senhas com segurança. **Perder a chave impede
> publicar atualizações** do app na Play Store.

### 3.2 Configurar o projeto
Crie `CERES_FRONTEND/android/key.properties` (**não versionar**):
```properties
storePassword=<senha>
keyPassword=<senha>
keyAlias=ceres
storeFile=C:/Users/Tokagado/ceres-release.jks
```

Em `android/app/build.gradle.kts`, antes de `android {`:
```kotlin
val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(java.io.FileInputStream(keystorePropertiesFile))
}
```
E dentro de `android { ... }`:
```kotlin
signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String
        keyPassword = keystoreProperties["keyPassword"] as String
        storeFile = file(keystoreProperties["storeFile"] as String)
        storePassword = keystoreProperties["storePassword"] as String
    }
}
buildTypes {
    getByName("release") { signingConfig = signingConfigs.getByName("release") }
}
```

### 3.3 Compilar
```bash
# APK para distribuição direta (WhatsApp, site, pen drive)
flutter build apk --release \
  --dart-define=API_BASE_URL=https://api.seudominio.com/api

# AAB para publicar na Google Play
flutter build appbundle --release \
  --dart-define=API_BASE_URL=https://api.seudominio.com/api
```
Saídas: `build/app/outputs/flutter-apk/app-release.apk` e
`build/app/outputs/bundle/release/app-release.aab`.

---

## 4. Operação

### Backups do Postgres
O serviço `backup` roda diariamente e guarda os dumps em `CERES_BACKEND/backups`
(retenção padrão: 14 dias, ajustável por `BACKUP_KEEP_DAYS`).

```bash
# backup manual imediato
docker compose --profile backup run --rm backup "sh /usr/local/bin/backup.sh"

# restaurar
gunzip -c backups/ceres_2026-07-31_1533.sql.gz | \
  docker compose exec -T postgres psql -U admin -d smart_irrigation
```
> Recomendado: copiar periodicamente a pasta `backups/` para fora do servidor
> (ex.: `aws s3 sync backups/ s3://seu-bucket/ceres-backups/`).

### Retenção das leituras (DynamoDB)
Já habilitada via TTL — as leituras expiram sozinhas após `SENSOR_TTL_DAYS`
(padrão 90). Para reconfigurar: `node scripts/enable-ttl.mjs`.

### Atualizar o sistema
```bash
cd ~/SistemaCERES && git pull
cd CERES_BACKEND
DOMAIN=api.seudominio.com docker compose -f docker-compose.yml \
  -f docker-compose.prod.yml --profile proxy --profile backup up -d --build
```

### Comandos úteis
```bash
docker compose ps                    # situação dos serviços
docker compose logs -f server        # logs da API
docker compose restart server        # reiniciar a API
```

---

## 5. Checklist final de segurança

- [ ] `JWT_SECRET` novo e forte no servidor
- [ ] Senha do admin alterada (não usar `admin123`)
- [ ] `ALLOWED_ORIGIN` com o domínio real do site
- [ ] Chave IAM de teste **rotacionada**; política restrita à tabela `sensor_data`
- [ ] Política do AWS IoT restrita ao tópico real (hoje em `*`)
- [ ] Security group sem 5432/8080 abertos
- [ ] `.env`, `certs/` e `key.properties` **fora do Git** (já no `.gitignore`)
- [ ] Backup testado — restaure uma vez para confirmar
