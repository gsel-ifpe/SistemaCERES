import { DataTypes } from 'sequelize';
import { sequelize } from '../config/db.js';

// Preferências por usuário (notificações). Persistidas para sobreviver a
// logout/troca de dispositivo.
export const UserSettings = sequelize.define('UserSettings', {
  user_id: { type: DataTypes.INTEGER, primaryKey: true },
  notifications_enabled: { type: DataTypes.BOOLEAN, defaultValue: false },
  device_offline: { type: DataTypes.BOOLEAN, defaultValue: true },
  valve_open: { type: DataTypes.BOOLEAN, defaultValue: false },
  configured: { type: DataTypes.BOOLEAN, defaultValue: false },
}, {
  tableName: 'user_settings',
  timestamps: true,
  createdAt: 'created_at',
  updatedAt: 'updated_at',
});
