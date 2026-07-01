// Cria a tabela de leituras no DynamoDB (AWS ou Local) conforme o .env.
// Uso: node scripts/create-table.mjs
// - Modo AWS: defina AWS_ACCESS_KEY_ID/SECRET, AWS_REGION e DYNAMO_TABLE (sem DYNAMO_ENDPOINT)
// - Modo Local: defina DYNAMO_ENDPOINT
import {
  DynamoDBClient,
  CreateTableCommand,
  DescribeTableCommand,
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

async function main() {
  console.log(`\nModo: ${isLocal ? 'LOCAL' : 'AWS'} | Região: ${REGION} | Tabela: ${TABLE}`);

  // Já existe?
  try {
    await client.send(new DescribeTableCommand({ TableName: TABLE }));
    console.log('✅ A tabela já existe — nada a fazer.');
    return;
  } catch (err) {
    if (err.name !== 'ResourceNotFoundException') throw err;
  }

  await client.send(new CreateTableCommand({
    TableName: TABLE,
    BillingMode: 'PAY_PER_REQUEST', // on-demand: sem planejar capacidade, barato em baixo volume
    AttributeDefinitions: [
      { AttributeName: 'device_id', AttributeType: 'S' },
      { AttributeName: 'timestamp', AttributeType: 'S' },
    ],
    KeySchema: [
      { AttributeName: 'device_id', KeyType: 'HASH' }, // partição
      { AttributeName: 'timestamp', KeyType: 'RANGE' }, // ordenação (ISO + sufixo único)
    ],
  }));

  console.log('⏳ Tabela em criação...');
  // Aguarda ficar ACTIVE
  for (let i = 0; i < 30; i++) {
    await new Promise((r) => setTimeout(r, 2000));
    const out = await client.send(new DescribeTableCommand({ TableName: TABLE }));
    if (out.Table?.TableStatus === 'ACTIVE') {
      console.log('✅ Tabela criada e ATIVA. Chaves: device_id (HASH) + timestamp (RANGE).');
      return;
    }
  }
  console.log('⚠️ Tabela criada, mas ainda não ficou ATIVE no tempo esperado (verifique no console).');
}

main().catch((e) => {
  console.error(`\n❌ Falha: ${e.name} — ${e.message}`);
  if (e.name === 'UnrecognizedClientException') console.error('   → Chaves IAM inválidas.');
  if (e.name === 'AccessDeniedException') console.error('   → Falta permissão dynamodb:CreateTable/DescribeTable.');
  process.exit(1);
});
