
import { DataTypes } from 'sequelize';
import { sequelize } from '../config/db.js';
import { User } from './User.js';

export const Device = sequelize.define('Device', {
  id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
  name: { type: DataTypes.STRING },
  device_code: { type: DataTypes.STRING, unique: true },
  location: { type: DataTypes.STRING },
  // Tipo de instalação: 'campo' (lavoura aberta) ou 'estufa'
  type: { type: DataTypes.STRING, defaultValue: 'campo' },
  status: { type: DataTypes.STRING, defaultValue: 'inativo' },
  // Última vez que o device enviou telemetria/heartbeat.
  // O status "online" é derivado deste campo (ver device.controller),
  // de forma que reinícios do servidor NÃO deixam o device preso em "online".
  last_seen: { type: DataTypes.DATE, allowNull: true },
  // Como o firmware foi compilado: 'umidade' (avg_humidity em %) ou
  // 'temperatura' (avg_humidity em °C do solo). Null = firmware anterior ao
  // campo, tratado como 'umidade'. O app usa isto para não oferecer a
  // automação por limite de umidade a um equipamento em modo temperatura.
  irrigation_mode: { type: DataTypes.STRING, allowNull: true },
  // Conectividade reportada pelo ESP32 na telemetria
  rtc_synced: { type: DataTypes.BOOLEAN, allowNull: true },
  wifi: { type: DataTypes.BOOLEAN, allowNull: true },
  aws: { type: DataTypes.BOOLEAN, allowNull: true },
  soft_delete: { type: DataTypes.BOOLEAN, defaultValue: false }
}, {
  tableName: 'devices',
  timestamps: true,
  createdAt: 'created_at',
  updatedAt: 'updated_at',
  // Índices para acelerar a listagem (filtro por dono e por soft_delete)
  indexes: [
    { fields: ['user_id'] },
    { fields: ['soft_delete'] },
  ],
});

Device.belongsTo(User, { foreignKey: 'user_id' });
User.hasMany(Device, { foreignKey: 'user_id' });
