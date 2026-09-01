import { Sequelize } from 'sequelize';
import { DynamoDBClient, DescribeTableCommand } from '@aws-sdk/client-dynamodb';
import { DynamoDBDocumentClient } from '@aws-sdk/lib-dynamodb';
import dotenv from 'dotenv';
dotenv.config();

export const sequelize = new Sequelize(
  process.env.PG_DATABASE,
  process.env.PG_USER,
  process.env.PG_PASSWORD,
  {
    host: process.env.PG_HOST || 'localhost',
    port: process.env.PG_PORT || 5432,
    dialect: 'postgres',
    logging: false,
    // Pool maior evita fila de requisições sob concorrência (padrão era 5).
    pool: {
      max: Number(process.env.PG_POOL_MAX) || 10,
      min: 2,
      acquire: 30000,
      idle: 10000,
    },
  }
);

/// Converte a automação de limite único para faixa de mínimo e máximo.
///
/// O modelo antigo guardava um humidity_limit e aplicava histerese fixa de 3
/// pontos no servidor. Reproduzir exatamente esse comportamento é o que evita
/// que quem já tinha automação configurada veja o ponto de acionamento mudar
/// sozinho no dia da atualização.
///
/// Só toca em linhas com humidity_min nulo, então rodar de novo não faz nada.
async function migrarFaixaDeUmidade() {
  const [, meta] = await sequelize.query(`
    UPDATE valve_configs
       SET humidity_min = COALESCE(humidity_limit, 40),
           humidity_max = COALESCE(humidity_limit, 40) + 3
     WHERE humidity_min IS NULL OR humidity_max IS NULL
  `);
  const convertidas = meta?.rowCount ?? 0;
  if (convertidas > 0) {
    console.log(`✅ Automação convertida para faixa mín/máx em ${convertidas} linha(s).`);
  }
}

export async function connectPostgres() {
  await sequelize.authenticate();
  await sequelize.sync({ alter: true });
  await migrarFaixaDeUmidade();
  console.log('✅ Postgres conectado e sincronizado.');
}

// Modo local: usa DynamoDB Local (endpoint http). Modo AWS: usa a nuvem real.
const isLocalDynamo = Boolean(process.env.DYNAMO_ENDPOINT);
export const DYNAMO_TABLE = process.env.DYNAMO_TABLE || 'sensor_data';

const dynamoConfig = {
  region: process.env.AWS_REGION || 'us-east-1',
};

if (isLocalDynamo) {
  // DynamoDB Local ignora credenciais — usamos valores fictícios fixos.
  // (NÃO reaproveitar AWS_ACCESS_KEY_ID, que pode estar com placeholder.)
  dynamoConfig.endpoint = process.env.DYNAMO_ENDPOINT;
  dynamoConfig.credentials = {
    accessKeyId: 'local',
    secretAccessKey: 'local',
  };
} else if (process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
  // AWS com chaves IAM explícitas (do .env).
  dynamoConfig.credentials = {
    accessKeyId: process.env.AWS_ACCESS_KEY_ID,
    secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY,
    ...(process.env.AWS_SESSION_TOKEN && {
      sessionToken: process.env.AWS_SESSION_TOKEN,
    }),
  };
}
// Caso contrário (AWS sem chaves no .env), o SDK usa a cadeia padrão de
// credenciais: variáveis de ambiente, ~/.aws/credentials, IAM role, etc.

const baseClient = new DynamoDBClient(dynamoConfig);
export const dynamo = DynamoDBDocumentClient.from(baseClient);

export async function connectDynamo() {
  if (isLocalDynamo) {
    console.log(`✅ DynamoDB Local conectado em ${process.env.DYNAMO_ENDPOINT}.`);
    return;
  }

  // Em AWS, valida de verdade descrevendo a tabela (confirma região, chaves e
  // existência da tabela). Falha não derruba o servidor — apenas alerta.
  try {
    const out = await baseClient.send(
      new DescribeTableCommand({ TableName: DYNAMO_TABLE })
    );
    const keys = (out.Table?.KeySchema || [])
      .map((k) => `${k.AttributeName}(${k.KeyType})`)
      .join(', ');
    console.log(
      `✅ DynamoDB AWS conectado — região ${dynamoConfig.region}, ` +
        `tabela "${DYNAMO_TABLE}" [chaves: ${keys}].`
    );
  } catch (err) {
    console.error(
      `⚠️  Não foi possível acessar a tabela "${DYNAMO_TABLE}" na AWS ` +
        `(região ${dynamoConfig.region}): ${err.name} — ${err.message}`
    );
    console.error(
      '    Verifique AWS_ACCESS_KEY_ID/SECRET, AWS_REGION e DYNAMO_TABLE no .env.'
    );
  }
}