import express from 'express';
import cors from 'cors';
import compression from 'compression';
import morgan from 'morgan';
import helmet from 'helmet';
import dotenv from 'dotenv';
import routes from './routes/index.js';

dotenv.config();

const app = express();

app.use(compression()); // gzip nas respostas (ajuda no /sensors/history)
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// CORS: em produção, restringe às origens de ALLOWED_ORIGIN (lista separada por
// vírgula); em dev, libera geral para facilitar.
const allowedOrigins = (process.env.ALLOWED_ORIGIN || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
app.use(cors({
  origin:
    process.env.NODE_ENV === 'production' && allowedOrigins.length
      ? allowedOrigins
      : true,
}));
app.use(helmet());
// Log HTTP só fora de produção — reduz overhead de I/O sob carga.
if (process.env.NODE_ENV !== 'production') {
  app.use(morgan('dev'));
}

app.use('/api', routes);

app.use((err, req, res, next) => {
  const status = err.status || 500;
  res.status(status).json({
    error: err.message || 'Internal Server Error',
  });
});

export default app;