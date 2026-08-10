// Testes do validador de entrada. Não precisam de servidor nem de banco.
// Rode: npm test
import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import {
  validar, texto, email, senha, inteiro, numero, booleano, umDe,
} from '../src/middleware/validate.js';

// ── arreio mínimo do Express ───────────────────────────────────────────────
function executar(middleware, corpo, onde = 'body') {
  const req = { [onde]: corpo };
  let resposta = null;
  let seguiu = false;
  const res = {
    status(c) { this._c = c; return this; },
    json(o) { resposta = { status: this._c, corpo: o }; return this; },
  };
  middleware(req, res, () => { seguiu = true; });
  return { seguiu, resposta, req };
}

describe('regras isoladas', () => {
  test('texto apara espaços e respeita limites', () => {
    assert.deepEqual(texto()('  oi  '), { ok: true, valor: 'oi' });
    assert.equal(texto({ min: 3 })('ab').ok, false);
    assert.equal(texto({ max: 2 })('abc').ok, false);
    assert.equal(texto()(42).ok, false, 'número não é texto');
    assert.equal(texto()(null).ok, false);
    assert.equal(texto({ aparar: false })(' a ').valor, ' a ');
  });

  test('email exige formato mas preserva maiúsculas', () => {
    assert.equal(email()('a@b.com').ok, true);
    assert.equal(email()('Otton@Exemplo.COM').valor, 'Otton@Exemplo.COM',
      'não pode passar para minúsculas: quebraria o login de contas já gravadas');
    for (const ruim of ['sem-arroba', 'a@b', 'a@@b.com', 'a b@c.com', '@b.com', 'a@.com']) {
      assert.equal(email()(ruim).ok, false, `deveria recusar: ${ruim}`);
    }
  });

  test('senha impõe piso e teto', () => {
    assert.equal(senha()('12345').ok, false, 'curta demais');
    assert.equal(senha()('123456').ok, true);
    assert.equal(senha()('x'.repeat(201)).ok, false,
      'teto evita exaustão de CPU no bcrypt');
  });

  test('inteiro recusa fração, texto não numérico e notação exponencial', () => {
    assert.equal(inteiro()(7).valor, 7);
    assert.equal(inteiro()('7').valor, 7, 'parâmetro de rota chega como texto');
    assert.equal(inteiro()(7.5).ok, false);
    assert.equal(inteiro()('7.5').ok, false);
    assert.equal(inteiro()('1e3').ok, false);
    assert.equal(inteiro()('sete').ok, false);
    assert.equal(inteiro()(NaN).ok, false);
    assert.equal(inteiro()(Infinity).ok, false);
    assert.equal(inteiro({ min: 1, max: 64 })(0).ok, false);
    assert.equal(inteiro({ min: 1, max: 64 })(65).ok, false);
  });

  test('numero recusa não finito e respeita faixa', () => {
    assert.equal(numero({ min: 0, max: 100 })(40.5).valor, 40.5);
    assert.equal(numero({ min: 0, max: 100 })(-1).ok, false);
    assert.equal(numero({ min: 0, max: 100 })(101).ok, false);
    assert.equal(numero()(Infinity).ok, false);
    assert.equal(numero()('').ok, false);
    assert.equal(numero()('abc').ok, false);
  });

  test('booleano aceita apenas verdadeiro/falso e seus textos', () => {
    assert.equal(booleano()(true).valor, true);
    assert.equal(booleano()('false').valor, false);
    assert.equal(booleano()(1).ok, false, '1 não é booleano');
    assert.equal(booleano()('sim').ok, false);
  });

  test('umDe recusa valor fora da lista', () => {
    const r = umDe(['campo', 'estufa']);
    assert.equal(r('estufa').ok, true);
    assert.equal(r('quintal').ok, false);
    assert.equal(r('CAMPO').ok, false, 'comparação exata, sem normalizar');
  });
});

describe('middleware validar', () => {
  const esquema = {
    line_id: { regra: inteiro({ min: 1, max: 64 }), obrigatorio: true },
    valve_state: { regra: booleano(), obrigatorio: true },
  };

  test('deixa passar entrada válida e entrega valores convertidos', () => {
    const { seguiu, req } = executar(validar(esquema), { line_id: '3', valve_state: 'true' });
    assert.equal(seguiu, true);
    assert.deepEqual(req.body, { line_id: 3, valve_state: true },
      'o controlador deve receber número e booleano, não texto');
  });

  test('acusa campo obrigatório ausente', () => {
    const { seguiu, resposta } = executar(validar(esquema), { line_id: 1 });
    assert.equal(seguiu, false);
    assert.equal(resposta.status, 400);
    assert.match(resposta.corpo.detalhes.join(' '), /valve_state.*obrigatório/);
  });

  test('reúne TODOS os problemas de uma vez', () => {
    const { resposta } = executar(validar(esquema), { line_id: 999, valve_state: 'talvez' });
    assert.equal(resposta.corpo.detalhes.length, 2,
      'relatar um erro por vez obrigaria o cliente a tentar em série');
  });

  test('recusa campo não declarado (atribuição em massa)', () => {
    const { seguiu, resposta } = executar(
      validar({ name: { regra: texto(), obrigatorio: true } }),
      { name: 'Fulano', role: 'administrador' },
    );
    assert.equal(seguiu, false, 'role não pode passar por uma rota que não o declara');
    assert.match(resposta.corpo.detalhes.join(' '), /role.*não permitido/);
  });

  test('campo opcional ausente não gera erro nem entra no corpo', () => {
    const { seguiu, req } = executar(
      validar({ a: { regra: texto() }, b: { regra: texto(), obrigatorio: true } }),
      { b: 'valor' },
    );
    assert.equal(seguiu, true);
    assert.deepEqual(req.body, { b: 'valor' });
  });

  test('corpo ausente não derruba o servidor', () => {
    const req = {};
    let status = null;
    const res = { status(c) { status = c; return this; }, json() { return this; } };
    validar({ x: { regra: texto(), obrigatorio: true } })(req, res, () => {});
    assert.equal(status, 400, 'deve responder 400, não lançar exceção');
  });

  test('modo estrito não se aplica a params', () => {
    const { seguiu } = executar(
      validar({ id: { regra: inteiro({ min: 1 }), obrigatorio: true } }, { onde: 'params' }),
      { id: '5', extra: 'x' },
      'params',
    );
    assert.equal(seguiu, true, 'params trazem o que a rota define, não o que o cliente manda');
  });
});
