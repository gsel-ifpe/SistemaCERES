import { PutCommand, QueryCommand, ScanCommand } from '@aws-sdk/lib-dynamodb';
import { dynamo } from '../config/db.js';
import { randomUUID } from 'crypto';

const TABLE = process.env.DYNAMO_TABLE || 'sensor_data';

// Varre a tabela e devolve { device_id: ultimaLeituraISO } com base nas
// leituras já armazenadas. Usado para descobrir dispositivos que enviaram
// dados mas ainda não foram cadastrados (onboarding plug-and-play).
// Obs.: Scan tem custo na AWS; é uma ação pontual de admin/técnico.
export async function scanDeviceActivity() {
  const seen = {};
  let ExclusiveStartKey;
  do {
    const out = await dynamo.send(new ScanCommand({
      TableName: TABLE,
      ProjectionExpression: 'device_id, read_time, #ts',
      ExpressionAttributeNames: { '#ts': 'timestamp' },
      ExclusiveStartKey,
    }));
    for (const it of out.Items || []) {
      const t = it.read_time || it.timestamp || '';
      if (!seen[it.device_id] || t > seen[it.device_id]) {
        seen[it.device_id] = t;
      }
    }
    ExclusiveStartKey = out.LastEvaluatedKey;
  } while (ExclusiveStartKey);
  return seen;
}

export async function putSensorData({ device_id, sensor_type, value, unit = '' }) {
  const item = {
    device_id,
    timestamp: new Date().toISOString(),
    id: randomUUID(),
    sensor_type,
    value,
    unit,
  };

  await dynamo.send(new PutCommand({ TableName: TABLE, Item: item }));
  return item;
}

export async function querySensorData({ device_id, start, end, limit = 50 }) {
  const useRange = Boolean(start && end);

  const params = {
    TableName: TABLE,
    KeyConditionExpression: useRange
      ? 'device_id = :d AND #ts BETWEEN :start AND :end'
      : 'device_id = :d',
    ExpressionAttributeValues: {
      ':d': device_id,
      ...(useRange && { ':start': start, ':end': end }),
    },
    ScanIndexForward: false,
    Limit: limit,
  };

  // '#ts' só pode aparecer quando é realmente usado na expressão,
  // senão o DynamoDB rejeita com ValidationException (atributo não usado).
  if (useRange) {
    params.ExpressionAttributeNames = { '#ts': 'timestamp' };
  }

  const result = await dynamo.send(new QueryCommand(params));
  return result.Items || [];
}