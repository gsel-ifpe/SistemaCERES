
// MongoDB init script - create database and a sample collection index
db = db.getSiblingDB('sensor_data');
db.leituras.createIndex({ device_id: 1, timestamp: -1 });
