# CLAUDE.md

Primary context for LLM agents. Read this first; open `docs/` only when the task needs it.

## Project

Inventory application. Status: skeleton — boots, serves `GET /health` and a stubbed `users` resource
(7 REST routes, no model yet).
Update the "Domain" section below as features land.

## Stack

| Layer | Choice |
|---|---|
| Language | Ruby 4.0.5 (`.ruby-version`) |
| Web | Roda 3.x on Rack 3, served by Puma 8 (`config/puma.rb`) |
| HTTP layer | Rails-style: route file per controller → one Action class per route |
| Database | PostgreSQL via ActiveRecord 8.1 (no Rails); multiple named databases per env in `config/database.yml` + `DATABASE_URL`/`<NAME>_DATABASE_URL` |
| Config | dotenv, layered files in `config/`: `.env.<env>.local` > `.env.<env>` > `.env.local` (not in test) > `.env` (real ENV wins over all) |
| Autoload | Zeitwerk for `app/<layer>/` only → `Application::<Layer>::` (see Layout) |
| Tests | Minitest 6 + Rack::Test, transactional per test, SimpleCov |
| Format | rubyfmt (not standardrb/rubocop) |

## Commands

```sh
bin/help                          # common commands with examples (keep in step with README)
bin/setup                         # bundle + create/migrate dev and test databases (idempotent)
bin/dev                           # puma on :9292 under rerun (restarts on app/lib/config changes)
bin/console                       # IRB with the app booted (APP_ENV selects env)
bin/routes [FILTER]               # every route in match order: verb, path, controller#action, action class
bin/test                          # all tests; bin/test test/lib -n /slugify/ for a subset
bin/check                         # rubyfmt --check + bin/parens + tests: run before every commit
bin/parens [--fix] [FILE...]      # report (or add) missing parentheses on calls with arguments
bin/db create|drop|migrate|rollback [N]|seed|reset|status|prepare|new_migration NAME [--database NAME]
                                  # every database by default; rollback needs --database when there are several
rubyfmt -i <file/directory>       # format; `.` skips extensionless bin/ scripts, pass them explicitly
```

`APP_ENV` (`development` default, `test`, `production`) selects the environment — not `RACK_ENV`.

## Request flow

```
config.ru → config/boot.rb → Application.boot! → Application::Router (frozen)
  ResponseTime middleware (x-request-id, one log line per request)
  → route block: r.dispatch_routes   # Roda hash_branches/hash_paths, one lookup per segment; static beats :param
  → app/routes/<name>.rb: define_controller_routes(:<name>) { get("/<name>/:id", action: :show) }
  → Controllers::<Name>Controller + Actions::<Name>::ShowAction (resolved at boot)
  → action_instance.render   # return value is the response body
```

## Layout (path ⇄ constant is 1:1)

```
app/routes/<name>.rb               reopen Router, define_controller_routes(:<name>); one file per controller
app/controllers/<name>_controller.rb   Application::Controllers::<Name>Controller < AbstractController
app/actions/<name>/<verb>_action.rb    Application::Actions::<Name>::<Verb>Action < AbstractAction
app/models/<model>.rb              Application::Models::<Model>
app/queries/<model>_query.rb       Application::Queries::<Model>Query
app/services/<thing>.rb            Application::Services::<Thing>
lib/application.rb                 boot, config, logger, accessors (Application.env/.paths/.database/...)
lib/application/*.rb               Version, Environment, Path, Database (required, not autoloaded)
lib/roda/router.rb                 Application::Router < Roda (required, not autoloaded)
lib/roda/plugins/*.rb              local Roda plugins (action_dispatch, controller_routes, method_override, mime_type_to_format_type, response_time)
lib/ruby/*.rb                      core extensions (Hash#dig!/#fetch!, String#slugify)
lib/gems/setup.rb                  loads lib/gems/<gem>.rb files in dependency order (required by boot!)
lib/gems/<gem>.rb                  per-gem requires/config (dotenv, active_support, active_record, zeitwerk)
config/application.rb              fills Application.config (required by boot! after gem setup)
config/version.yml                 app version (Application.version)
db/migrate/, db/schema.rb          primary database migrations; schema is dumped by bin/db migrate, loaded in test
db/<name>_migrate/, db/<name>_schema.rb  same, for each other database in config/database.yml
test/<mirror of source path>_test.rb, test/support/  TestCase, RequestTestCase, TestDatabase
test/coverage/                     SimpleCov output (gitignored)
config/.env.example                every environment variable the app reads, with defaults
docs/                              architecture.md, conventions.md, decisions/, new_project_prompt.md
bin/pry, bin/firefly_server       personal dev tools (pry with the app booted; alternative auto-restart server), deliberately not in bin/help
.claude/settings.json              shared Claude Code permissions + hooks (per-user overrides: settings.local.json, gitignored)
.claude/hooks/format_ruby.rb       PostToolUse hook: rubyfmt -i + bin/parens --fix on every Ruby file Claude edits
.claude/agents/                    subagents: reviewer (read-only rule review of the diff), docs-keeper (updates docs to match the diff)
```

## Rules (follow strictly)

- **Top level stays minimal**: a new top-level directory only for a genuinely new domain. Tooling output
  and support files live under the directory they belong to (test coverage, fixtures, test tmp files →
  `test/`). Configure tools to write there instead of accepting their root-level defaults.

- **Gem setup lives in `lib/gems/<gem>.rb`**: any gem needing a custom `require` or configuration
  gets its own file there, added to `lib/gems/setup.rb` after the files it depends on.
  Keep `lib/application.rb` free of gem setup.
- **Databases**: `config/database.yml` is env → database name → settings; the first is primary
  (`ActiveRecord::Base`). A model on another database inherits an abstract class in `app/models/`
  that calls `connects_to(database: {writing: Application.database.db_config(:name)})` — pass the
  config object, never a symbol (ActiveRecord resolves symbols against `RAILS_ENV`, not `APP_ENV`).
- **Environment variables**: every one the code reads is listed in `config/.env.example` with its default
  (`test/env_example_test.rb` enforces this). Variables custom to this app start with `APP_`
  (`APP_LOG_LEVEL`, `APP_DB_HOST`); library/platform ones keep their own names (`DATABASE_URL`, `PORT`).
- **DRY**: shared behavior goes in the nearest Abstract*/controller class or a helper module.
  Search for an existing helper before writing one.
- **Zeitwerk**: one constant per file, named for its path. No `require` for anything in `app/<layer>/`.
  Each `app/<layer>/` dir is a root for `Application::<Layer>` — the layer name is NOT repeated in the path
  (`app/models/user.rb` → `Application::Models::User`). Every controller needs its
  `app/controllers/<name>_controller.rb` file; its actions live in `app/actions/<name>/`.
  Inside `module Application`, reference siblings unqualified (`Services::X`, `Models::User`).
  `test/zeitwerk_test.rb` enforces this.
- **Functional changes ship with tests**: create or update a test file to cover new methods.
  Test classes live in `module Application` and inherit `TestCase` (or `RequestTestCase` for HTTP).
  Minitest 6 has no `#stub`: use `with_singleton_method`, `with_env`, `with_config` from `TestCase`.
- **Style**: `# frozen_string_literal: true` on every Ruby file (including `bin/` Ruby scripts).
  Format with rubyfmt: `rubyfmt -i <file/directory>`; its output is final (don't hand-undo it).
  `lib/application/version.rb` is the reference file for style.
  - Parentheses around every method call that has arguments: `attr_accessor(:a)`, `require("x")`,
    `gem("pg")`, `group(:test) do`, `list.each(&block)`. No parentheses when there are no arguments
    (`load!`, `private`, `super`). Only exception: one-line `raise X, "msg"` (rubyfmt strips the
    parens; multi-line `raise(` keeps them). Keywords (`return`, `yield`, `defined?`) are not method calls.
    `bin/parens` enforces this (rubyfmt does not); `bin/parens --fix` repairs it.
  - No single-line/endless method definitions (`def x = ...`); always `def`/`end`.
  - Class methods go at the bottom of the class/module in a `class << self` block (not `def self.x`).
  - Use setters/getters instead of instance variables: `attr_*` + `self.x = x` in `initialize`.
    Writers are `private` unless mutation is part of the public API. Raw `@x` only for
    memoization (`@x ||= ...`) or where no accessor can exist (Roda request/plugin internals).
  - Multi-line `raise(\n  ErrorClass,\n  "#{self.class}: message"\n)` for long messages; error
    messages name the class and list valid options.
  - Keyword arguments for constructors (`new(path:)`, `new(request:)`).

## Agents

- Ruby files you edit are formatted by the hook automatically; still run `bin/check` before committing.
- Before committing a feature: run the `docs-keeper` agent, then the `reviewer` agent, and fix what it reports.
- Agents run only when invoked (by name, `@reviewer`, or when their description matches the task); nothing runs them on commit.

## Keeping context current (mandatory)

When you learn or decide something future sessions need, update docs in the same change:
- New command, directory, or rule → this file.
- New command, `bin/` script, env variable, directory, or change to how the app is run/built → `README.md`
  (the human-facing onboarding doc), and new/changed commands → `bin/help` (`test/bin/help_test.rb`
  requires every `bin/` script to appear there).
- Structural/boot/design change → `docs/architecture.md`.
- New pattern or naming convention → `docs/conventions.md`.
- Significant choice with trade-offs → new `docs/decisions/NNNN-title.md`.
- Domain concept (items, locations, stock…) → "Domain" below.
- Lesson useful for bootstrapping *other* projects → `docs/new_project_prompt.md`.

## Domain

No models yet. Add one line per model/concept: `Models::X` — purpose, key relations.

- `users` (routes/controller/actions only) — REST scaffold; actions are stubs (index returns
  `users: []`, create/update/destroy only redirect). Replace when `Models::User` lands.

## Local environment notes

- Postgres runs locally on `localhost:5432`, user `postgres`, empty password (the `database.yml` defaults).
  Databases: `inventory_development`, `inventory_test`.
- Ruby is installed at `~/.rubies/ruby-4.0.5`; `rubyfmt` at `~/.local/bin/rubyfmt` (0.14).
