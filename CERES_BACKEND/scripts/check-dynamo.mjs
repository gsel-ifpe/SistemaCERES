// Verifica a conexão com o DynamoDB configurado no .env e mostra o schema real
// da tabela + uma amostra de itens. Rode: node scripts/check-dynamo.mjs
import {
  DynamoDBClient,
  DescribeTableCommand,
  ScanCommand,
} from '@aws-sdk/client-dynamodb';
import { unmarshall } from '@aws-sdk/util-dynamodb';
import dotenv from 'dotenv';
dotenv.config();

const TABLE = process.env.DYNAMO_TABLE || 'sensor_data';
const REGION = process.env.AWS_REGION || 'us-east-1';
const isLocal = Boolean(process.env.DYNAMO_ENDPOINT);

const cfg = { region: REGION };
if (isLocal) cfg.endpoint = process.env.DYNAMO_ENDPOINT;
if (process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
  cfg.credentials = {
    accessKeyId: process.env.AWS_ACCESS_KEY_ID,
    secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY,
    ...(process.env.AWS_SESSION_TOKEN && { sessionToken: process.env.AWS_SESSION_TOKEN }),
  };
}

const client = new DynamoDBClient(cfg);

async function main() {
  console.log(`\nModo: ${isLocal ? 'LOCAL (' + process.env.DYNAMO_ENDPOINT + ')' : 'AWS'}`);
  console.log(`Região: ${REGION} | Tabela: ${TABLE}\n`);

  console.log('── Schema da tabela ──');
  const desc = await client.send(new DescribeTableCommand({ TableName: TABLE }));
  const t = desc.Table;
  console.log('  Status:', t.TableStatus, '| Itens (aprox.):', t.ItemCount);
  console.log('  Chaves:', t.KeySchema.map((k) => `${k.AttributeName} (${k.KeyType})`).join(', '));
  console.log('  Atributos-chave:', t.AttributeDefinitions.map((a) => `${a.AttributeName}:${a.AttributeType}`).join(', '));
  if (t.GlobalSecondaryIndexes) {
    console.log('  GSIs:', t.GlobalSecondaryIndexes.map((g) => g.IndexName).join(', '));
  }

  console.log('\n── Amostra de itens (até 3) ──');
  const scan = await client.send(new ScanCommand({ TableName: TABLE, Limit: 3 }));
  const items = (scan.Items || []).map((i) => unmarshall(i));
  if (items.length === 0) {
    console.log('  (tabela vazia)');
  } else {
    items.forEach((it, n) => {
      console.log(`  Item ${n + 1}: atributos = ${Object.keys(it).join(', ')}`);
      console.log('   ', JSON.stringify(it));
    });
  }
  console.log('\n✅ Conexão OK.\n');
}

main().catch((e) => {
  console.error(`\n❌ Falha: ${e.name} — ${e.message}`);
  if (e.name === 'ResourceNotFoundException') console.error('   → A tabela não existe nessa região. Confira DYNAMO_TABLE e AWS_REGION.');
  if (e.name === 'UnrecognizedClientException' || e.name === 'InvalidSignatureException') console.error('   → Chaves IAM inválidas. Confira AWS_ACCESS_KEY_ID/SECRET.');
  if (e.name === 'AccessDeniedException') console.error('   → A chave não tem permissão de DynamoDB. Anexe a policy AmazonDynamoDBReadOnlyAccess (ou Full).');
  process.exit(1);
});
