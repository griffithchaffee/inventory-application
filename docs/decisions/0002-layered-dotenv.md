# 0002: Layered dotenv files

Status: accepted (2026-12-04)

## Context
A single gitignored `.env` gives no shared defaults. We want committed, non-secret defaults
per environment plus private per-machine overrides.

## Decision
Outside production, `lib/gems/dotenv.rb` (loaded by `Application.boot!` via `lib/gems/setup.rb`)
calls `Dotenv.load` with `Application.dotenv_files` (highest precedence first):
`config/.env.<env>.local`, `config/.env.<env>`, `config/.env.local`, `config/.env`. Missing files are skipped. dotenv never
overwrites a variable that is already set, so real ENV beats every file. `.env.local` is skipped in
test so developer overrides cannot change test results. `.env` and `.env.<env>` are committed;
`*.local` files are gitignored. Production reads only real ENV.

## Consequences
- Never put secrets in `.env` or `.env.<env>`.
- `.env.example` (committed, never loaded) lists every variable the app reads, with defaults;
  `test/env_example_test.rb` keeps it in sync with the code.
- Variables custom to this app are prefixed `APP_`; library/platform variables keep the name
  their tool defines (`DATABASE_URL`, `PORT`, `PUMA_*`, `WEB_CONCURRENCY`).
