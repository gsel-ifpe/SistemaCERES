// src/models/ValveConfig.js
import { DataTypes } from 'sequelize';
import { sequelize } from '../config/db.js';

export const ValveConfig = sequelize.define('ValveConfig', {
  id:               { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
  device_code:      { type: DataTypes.STRING, allowNull: false },
  line_id:          { type: DataTypes.INTEGER, allowNull: false },
  valve_state:      { type: DataTypes.BOOLEAN, defaultValue: false },
  automation_enabled: { type: DataTypes.BOOLEAN, defaultValue: false },
  humidity_limit:   { type: DataTypes.FLOAT, defaultValue: 40.0 },
}, {
  tableName: 'valve_configs',
  timestamps: true,
  createdAt: 'created_at',
  updatedAt: 'updated_at',
  indexes: [{ unique: true, fields: ['device_code', 'line_id'] }],
});