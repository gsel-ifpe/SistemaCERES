# Testes

```bash
docker compose up -d      # sobe a stack local (isolada da produção)
npm test
```

O `npm test` do `package.json` carrega duas opções que não são detalhe de
gosto — sem elas a suíte falha por motivo que não é o código:

- **`--env-file=.env`** — `seguranca.test.mjs` e `api.test.mjs` entram como
  administrador usando `ADMIN_EMAIL` / `ADMIN_PASSWORD`. Sem o arquivo de
  ambiente, caem no padrão `admin@admin.com` / `admin123`, que não é o admin
  criado pelo `seedAdmin`, e todo o arquivo cai em cascata a partir de um
  **401**.
- **`--test-concurrency=1`** — o `node --test` roda os arquivos em paralelo, e
  os dois que fazem login somam mais de 10 tentativas dentro da janela do
  `rateLimit` (10 por minuto por IP). O sintoma é **429** em
  `criarAgricultorComDispositivo`, que parece falha de autorização e não é.

Um 429 mesmo assim significa que a janela ainda está aberta de uma execução
anterior: espere um minuto e rode de novo.

## O que cada arquivo cobre

| Arquivo | Precisa de | Cobre |
|---|---|---|
| `validacao.test.mjs` | nada | regras do middleware de validação |
| `comando-mqtt.test.mjs` | mosquitto | endereçamento do comando e o `device_id` no corpo |
| `modo-irrigacao.test.mjs` | mosquitto | automação do servidor x `irrigation_mode` |
| `api.test.mjs` | stack completa | rotas da API |
| `seguranca.test.mjs` | stack completa | autorização por dispositivo, isolamento entre donos |

## Verificação ponta a ponta

Prova o ciclo inteiro do comando de válvula contra a stack local — inclusive
que o servidor **não** decide quando o equipamento reporta
`irrigation_mode: "temperatura"`:

```bash
npm run test:comandos
```

O script recusa rodar contra qualquer coisa que não seja `localhost`: ele
publica telemetria falsa e dispara comandos de válvula de verdade.
