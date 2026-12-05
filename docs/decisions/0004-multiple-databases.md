# 0004: Multiple databases per environment

Status: accepted (2026-12-04)

## Context
The app may need more than one PostgreSQL database (e.g. a separate analytics or cache store).
ActiveRecord supports this, but its defaults key off `RAILS_ENV`/`RACK_ENV` and Rails' rake
tasks, neither of which this app uses.

## Decision
- `config/database.yml` uses Rails' three-tier format: environment → database name → settings.
  A flat environment block still works and is treated as a single `primary` database.
- The first database of an environment is the primary; `ActiveRecord::Base` connects to it.
- Other databases are reached through an abstract model class in `app/models/` that calls
  `connects_to(database: {writing: Application.database.db_config(:name)})`. Models resolve their
  config through `Application.database` (a `HashConfig`), never through symbols, because
  ActiveRecord resolves symbols against `RAILS_ENV`, not `APP_ENV`.
- Rails naming for everything per database: `DATABASE_URL` / `<NAME>_DATABASE_URL` (each required
  in production), `db/migrate` / `db/<name>_migrate` (overridable with `migrations_paths`),
  `db/schema.rb` / `db/<name>_schema.rb`.
- `bin/db` acts on every database, or one with `--database NAME`; `rollback` requires it when there
  is more than one database.
- ActiveRecord configurations are assigned in `lib/gems/active_record.rb`, before Zeitwerk eager
  loads `app/`, so `connects_to` works in a class body.

## Consequences
- Tests wrap each test in one rolled-back transaction per connected pool; a model's pool exists
  because test eager loads `app/`.
- `/health` reports unavailable if any connected database fails `SELECT 1`.
- `<NAME>_DATABASE_URL` is built from the database name, so `test/env_example_test.rb` cannot see
  it; it is documented as a comment in `.env.example`.
