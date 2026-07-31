// Habilita expiração automática (TTL) das leituras no DynamoDB.
// As leituras gravadas passam a ter o atributo `expires_at`; a AWS remove
// os itens automaticamente após o prazo, sem custo de escrita.
//
// Uso:  node scripts/enable-ttl.mjs
// Prazo: definido por SENSOR_TTL_DAYS no .env (padrão 90 dias).
import {
  DynamoDBClient,
  UpdateTimeToLiveCommand,
  DescribeTimeToLiveCommand,
} from '@aws-sdk/client-dynamodb';
import dotenv from 'dotenv';
dotenv.config();

const TABLE = process.env.DYNAMO_TABLE || 'sensor_data';
const REGION = process.env.AWS_REGION || 'us-east-1';
const isLocal = Boolean(process.env.DYNAMO_ENDPOINT);

const cfg = { region: REGION };
if (isLocal) {
  cfg.endpoint = process.env.DYNAMO_ENDPOINT;
  cfg.credentials = { accessKeyId: 'local', secretAccessKey: 'local' };
} else if (process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
  cfg.credentials = {
    accessKeyId: process.env.AWS_ACCESS_KEY_ID,
    secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY,
  };
}

const client = new DynamoDBClient(cfg);
const days = Number(process.env.SENSOR_TTL_DAYS) || 90;

async function main() {
  console.log(`\nModo: ${isLocal ? 'LOCAL' : 'AWS'} | Tabela: ${TABLE} | Retenção: ${days} dias`);

  const cur = await client.send(new DescribeTimeToLiveCommand({ TableName: TABLE }));
  const status = cur.TimeToLiveDescription?.TimeToLiveStatus;
  if (status === 'ENABLED') {
    console.log(`✅ TTL já habilitado no atributo "${cur.TimeToLiveDescription.AttributeName}".`);
    return;
  }

  await client.send(new UpdateTimeToLiveCommand({
    TableName: TABLE,
    TimeToLiveSpecification: { Enabled: true, AttributeName: 'expires_at' },
  }));

  console.log('✅ TTL habilitado no atributo "expires_at".');
  console.log(`   Leituras novas expiram após ${days} dias.`);
  console.log('   Obs.: itens gravados ANTES desta mudança não têm expires_at e permanecem.');
}

main().catch((e) => {
  console.error(`\n❌ Falha: ${e.name} — ${e.message}`);
  if (e.name === 'AccessDeniedException') {
    console.error('   → Falta a permissão dynamodb:UpdateTimeToLive na policy do usuário IAM.');
  }
  process.exit(1);
});
