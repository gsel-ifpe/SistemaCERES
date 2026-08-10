// src/middleware/validate.js
//
// Validação de entrada em ponto único.
//
// O objetivo não é orientar o usuário desatento — é impedir que valor não
// verificado chegue ao banco, ao tópico MQTT ou ao cálculo de automação.
// Um humidity_limit em texto, um line_id negativo ou um role inventado
// atravessavam a API inteira até o Sequelize (ou até o dispositivo físico).
//
// Feito à mão, sem dependência nova: a superfície é pequena e conhecida, e
// o servidor de produção é uma instância modesta cuja imagem convém manter
// enxuta. Se um dia a superfície crescer, vale trocar por uma biblioteca
// declarativa (zod, joi).

const ehTexto = (v) => typeof v === 'string';

// ── construtores de regra ──────────────────────────────────────────────────
// Cada regra devolve { ok: true, valor } ou { ok: false, erro }.

export const texto = ({ min = 1, max = 255, aparar = true } = {}) => (v) => {
  if (!ehTexto(v)) return { ok: false, erro: 'deve ser texto' };
  const s = aparar ? v.trim() : v;
  if (s.length < min) return { ok: false, erro: `deve ter ao menos ${min} caractere(s)` };
  if (s.length > max) return { ok: false, erro: `deve ter no máximo ${max} caracteres` };
  return { ok: true, valor: s };
};

// Apara espaços mas NÃO passa para minúsculas: a busca por e-mail no login é
// sensível a maiúsculas, então normalizar só na criação deixaria o usuário
// sem conseguir entrar com o endereço que ele mesmo digitou no cadastro.
export const email = ({ max = 254 } = {}) => (v) => {
  if (!ehTexto(v)) return { ok: false, erro: 'deve ser texto' };
  const s = v.trim();
  if (s.length > max) return { ok: false, erro: `deve ter no máximo ${max} caracteres` };
  // Deliberadamente simples: um rótulo, arroba, domínio com ponto e sem
  // espaços. Validar endereço por expressão regular exaustiva gera falso
  // negativo; quem confirma existência é o envio, não o formato.
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(s)) {
    return { ok: false, erro: 'endereço de e-mail inválido' };
  }
  return { ok: true, valor: s };
};

export const senha = ({ min = 6, max = 200 } = {}) => (v) => {
  if (!ehTexto(v)) return { ok: false, erro: 'deve ser texto' };
  if (v.length < min) return { ok: false, erro: `deve ter ao menos ${min} caracteres` };
  if (v.length > max) {
    // Limite superior importa: o bcrypt custa proporcionalmente ao tamanho,
    // então senha gigante vira vetor de exaustão de CPU.
    return { ok: false, erro: `deve ter no máximo ${max} caracteres` };
  }
  return { ok: true, valor: v };
};

export const inteiro = ({ min = -2147483648, max = 2147483647 } = {}) => (v) => {
  // Aceita o texto de um inteiro (parâmetro de rota e query chegam como
  // texto), mas nunca fração, NaN ou notação exponencial.
  const n = typeof v === 'number' ? v : ehTexto(v) && /^-?\d+$/.test(v.trim()) ? Number(v) : NaN;
  if (!Number.isInteger(n)) return { ok: false, erro: 'deve ser um número inteiro' };
  if (n < min || n > max) return { ok: false, erro: `deve estar entre ${min} e ${max}` };
  return { ok: true, valor: n };
};

export const numero = ({ min = -Infinity, max = Infinity } = {}) => (v) => {
  const n = typeof v === 'number' ? v : ehTexto(v) && v.trim() !== '' ? Number(v) : NaN;
  if (!Number.isFinite(n)) return { ok: false, erro: 'deve ser um número' };
  if (n < min || n > max) return { ok: false, erro: `deve estar entre ${min} e ${max}` };
  return { ok: true, valor: n };
};

export const booleano = () => (v) => {
  if (typeof v === 'boolean') return { ok: true, valor: v };
  if (v === 'true') return { ok: true, valor: true };
  if (v === 'false') return { ok: true, valor: false };
  return { ok: false, erro: 'deve ser verdadeiro ou falso' };
};

export const umDe = (permitidos) => (v) => {
  if (!permitidos.includes(v)) {
    return { ok: false, erro: `deve ser um de: ${permitidos.join(', ')}` };
  }
  return { ok: true, valor: v };
};

// ── o middleware ───────────────────────────────────────────────────────────

/**
 * Valida uma parte da requisição contra um esquema.
 *
 * @param {object} esquema  campo -> { regra, obrigatorio? }
 * @param {object} opcoes
 *   - onde: 'body' | 'params' | 'query'   (padrão 'body')
 *   - estrito: rejeita campo não declarado (padrão true no corpo)
 *
 * Em caso de erro devolve 400 com TODOS os problemas encontrados, não
 * apenas o primeiro — poupa uma ida e volta por campo.
 *
 * Os valores validados substituem os originais (texto aparado, número já
 * convertido), de modo que o controlador receba dado limpo.
 */
export function validar(esquema, { onde = 'body', estrito = true } = {}) {
  return function (req, res, next) {
    const origem = req[onde] ?? {};
    const problemas = [];
    const limpo = {};

    for (const [campo, def] of Object.entries(esquema)) {
      const { regra, obrigatorio = false } = def;
      const valor = origem[campo];

      if (valor === undefined || valor === null || valor === '') {
        if (obrigatorio) problemas.push(`${campo}: é obrigatório`);
        continue;
      }

      const r = regra(valor);
      if (!r.ok) problemas.push(`${campo}: ${r.erro}`);
      else limpo[campo] = r.valor;
    }

    // Campo não declarado é recusado em vez de ignorado: é assim que se
    // evita atribuição em massa (mandar "role" ou "active" numa rota que
    // não deveria aceitá-los).
    if (estrito && onde === 'body') {
      for (const campo of Object.keys(origem)) {
        if (!(campo in esquema)) problemas.push(`${campo}: campo não permitido`);
      }
    }

    if (problemas.length) {
      return res.status(400).json({
        error: 'Dados inválidos.',
        detalhes: problemas,
      });
    }

    // params é somente leitura no Express 5 — só o corpo é substituído.
    if (onde === 'body') req.body = limpo;
    else req.dadosValidados = { ...(req.dadosValidados || {}), ...limpo };

    next();
  };
}

export default validar;
