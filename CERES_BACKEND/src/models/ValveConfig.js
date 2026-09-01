// src/models/ValveConfig.js
import { DataTypes } from 'sequelize';
import { sequelize } from '../config/db.js';

export const ValveConfig = sequelize.define('ValveConfig', {
  id:               { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true },
  device_code:      { type: DataTypes.STRING, allowNull: false },
  line_id:          { type: DataTypes.INTEGER, allowNull: false },
  valve_state:      { type: DataTypes.BOOLEAN, defaultValue: false },
  automation_enabled: { type: DataTypes.BOOLEAN, defaultValue: false },

  // Faixa de operação da automação: abaixo do mínimo abre, acima do máximo
  // fecha, e entre os dois mantém o estado anterior. A zona morta entre eles é
  // o que impede a válvula de oscilar quando a umidade estaciona no limite.
  //
  // Nulos de propósito: identificam a configuração ainda não convertida do
  // campo humidity_limit antigo. A conversão roda na subida (config/db.js).
  humidity_min:     { type: DataTypes.FLOAT, allowNull: true },
  humidity_max:     { type: DataTypes.FLOAT, allowNull: true },

  // Campo antigo, de limite único com histerese fixa de 3 pontos. Mantido
  // porque apagá-lo destruiria a configuração de quem ainda não migrou, e
  // porque a API continua aceitando-o de aplicativos desatualizados.
  humidity_limit:   { type: DataTypes.FLOAT, defaultValue: 40.0 },
}, {
  tableName: 'valve_configs',
  timestamps: true,
  createdAt: 'created_at',
  updatedAt: 'updated_at',
  indexes: [{ unique: true, fields: ['device_code', 'line_id'] }],
});