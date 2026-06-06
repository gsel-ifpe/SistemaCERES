import { DynamoDBClient, CreateTableCommand, ListTablesCommand } from '@aws-sdk/client-dynamodb';

const client = new DynamoDBClient({
  region: 'us-east-1',
  endpoint: 'http://dynamodb-local:8000',
  credentials: {
    accessKeyId: 'local',
    secretAccessKey: 'local',
  },
});

async function init() {
  const { TableNames } = await client.send(new ListTablesCommand({}));

  if (TableNames.includes('sensor_data')) {
    console.log('Tabela sensor_data já existe, ignorando.');
    return;
  }

  await client.send(new CreateTableCommand({
    TableName: 'sensor_data',
    AttributeDefinitions: [
      { AttributeName: 'device_id', AttributeType: 'S' },
      { AttributeName: 'timestamp', AttributeType: 'S' },
    ],
    KeySchema: [
      { AttributeName: 'device_id', KeyType: 'HASH' },
      { AttributeName: 'timestamp', KeyType: 'RANGE' },
    ],
    BillingMode: 'PAY_PER_REQUEST',
  }));

  console.log('✅ Tabela sensor_data criada no DynamoDB Local.');
}

init().catch((err) => {
  console.error('❌ Erro ao inicializar DynamoDB:', err);
  process.exit(1);
});