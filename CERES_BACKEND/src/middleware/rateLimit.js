// Rate limiter simples em memória (sem dependência externa).
// Protege rotas sensíveis (ex.: login) contra força bruta.
export function rateLimit({ windowMs = 60_000, max = 10, message } = {}) {
  const hits = new Map(); // ip -> { count, reset }

  return (req, res, next) => {
    const ip =
      req.headers['x-forwarded-for']?.split(',')[0]?.trim() ||
      req.socket?.remoteAddress ||
      'unknown';
    const now = Date.now();
    const entry = hits.get(ip);

    if (!entry || now > entry.reset) {
      hits.set(ip, { count: 1, reset: now + windowMs });
      return next();
    }

    entry.count += 1;
    if (entry.count > max) {
      const retry = Math.ceil((entry.reset - now) / 1000);
      res.set('Retry-After', String(retry));
      return res.status(429).json({
        error: message || 'Muitas tentativas. Tente novamente em instantes.',
      });
    }
    next();
  };
}
