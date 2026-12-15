# Inventory Application

A Ruby web application for tracking inventory. It is currently a skeleton: it boots, connects to
PostgreSQL and serves `GET /health` plus a stubbed `users` resource (REST routes whose actions
don't persist anything yet). It is multi-tenant: each organization is served from its own subdomain and
shares the database tables with the others. The only domain model so far is `Organization`.

> **Keep this README current.** When you add a command, `bin/` script, environment variable,
> directory, or change how the app is built or run, update this file in the same change. New or
> changed commands also go in `bin/help`; `test/bin/help_test.rb` fails if a `bin/` script is missing from it.

## Requirements

- Ruby 4.0.5 (see `.ruby-version`)
- PostgreSQL, by default on `localhost:5432` with user `postgres` and an empty password
- Everything else comes from the bundle, including RuboCop (formatting and style)

## Getting started

```sh
bin/setup    # install gems, create and migrate the development and test databases (safe to re-run)
bin/dev      # start Puma on http://localhost:9292, restarting when app/, lib/ or config/ change
curl localhost:9292/health
```

### Organizations

Each organization is served from `<subdomain>.<APP_DOMAIN>`; `APP_DOMAIN` defaults to `localhost` outside
production, where it must be set. `bin/db seed inventory` creates a development organization, so
`http://acme.localhost:9292` is served as `acme` (browsers resolve `*.localhost` to your machine). The bare
`http://localhost:9292` has no organization, and neither has a host outside `APP_DOMAIN` (an IP or
internal hostname, so health probes work). An unknown or nested subdomain (`a.b.localhost`) gets a 404
"Unknown organization".

## Common commands

| Command | What it does |
|---|---|
| `bin/help` | Print common commands with examples |
| `bin/setup` | Install gems and prepare the development and test databases |
| `bin/dev` | Run the server on port 9292 with auto-restart |
| `bin/console` | IRB with the app booted (`APP_ENV=test bin/console` for another environment) |
| `bin/routes [FILTER]` | Print every route in match order; `bin/routes users` keeps routes whose path or `controller#action` contains `users` |
| `bin/test` | Run all tests |
| `bin/test test/lib` | Run tests under one directory |
| `bin/test test/lib -n /slugify/` | Run tests whose names match a pattern |
| `bin/check` | Style check (RuboCop) + full test suite. **Run before every commit** |
| `bundle exec rubocop -a [PATH...]` | Format and fix style, `bin/` scripts included |

### Database

`bin/db COMMAND IDENTIFIER...` needs at least one database identifier: a key of `config/database.yml`,
which is the database name without its environment (`inventory` is `inventory_development`,
`inventory_test`, `inventory_production`). Each database has one file per folder:
`db/migrate/<identifier>.rb` (the one current migration, no timestamped history),
`db/schemas/<identifier>.rb` and `db/seeds/<identifier>.rb`. `db/example_migration.rb` shows every basic
migration operation and is never run by `bin/db`.

| Command | What it does |
|---|---|
| `bin/db create ID...` / `drop ID...` | Create or drop the databases |
| `bin/db migrate ID...` | Run the migration file if it changed since it was last applied, then dump the schema |
| `bin/db rollback ID...` | Revert the migration once (not available in test) |
| `bin/db schema ID...` | Dump the schema without migrating |
| `bin/db status ID...` | Show whether the migration is applied, pending or missing |
| `bin/db seed ID...` | Load `db/seeds/<identifier>.rb`, if present |
| `bin/db reset ID...` | Drop, recreate, load the schema and seed (no seed in test) |
| `bin/db prepare ID...` | Create if missing, then migrate (in test: load the schema where it changed) |
| `bin/db new_migration ID` | Replace `db/migrate/<identifier>.rb` with an empty migration (refused while it is pending) |

Editing the migration file makes it pending again. A database that missed a migration cannot replay it
later, so deploy each migration before replacing the file.

## Tests

- Minitest 6 with Rack::Test. Each test runs in a transaction that is rolled back afterwards.
- Test files mirror source paths: `lib/ruby/string.rb` → `test/lib/ruby/string_test.rb`.
- Base classes live in `test/support/`: `TestCase` for unit tests, `RequestTestCase` for HTTP.
  `TestCase#with_organization("acme") { |organization| }` creates an organization and runs the block
  with it as the current one; `Current` is reset after every test.
- Minitest 6 has no `stub`; use the `TestCase` helpers `with_singleton_method`, `with_env` and
  `with_config`.
- Coverage (SimpleCov) is written to `test/coverage/index.html`.

## Configuration

- `APP_ENV` selects the environment: `development` (default), `test` or `production`. `RACK_ENV`
  is not used.
- Environment variables are loaded with dotenv from files in `config/`, highest precedence first:
  `.env.<env>.local`, `.env.<env>`, `.env.local` (not in test), `.env`. Real environment variables
  win over all of them, and production reads no `.env` files.
- `config/.env.example` lists every variable the app reads, with its default. Copy what you need
  into `config/.env.local`, which git ignores.
- `APP_DOMAIN` is the domain organizations are served under (`<subdomain>.<APP_DOMAIN>`). The test
  environment sets `example.org` in the committed `config/.env.test`, rack-test's default host.
- App-wide settings (`Application.config`) are set in `config/application.rb`.

## How the application is built

**Stack:** Roda 3 on Rack 3, served by Puma; ActiveRecord 8.1 on PostgreSQL (without Rails);
Zeitwerk autoloading; dotenv; Minitest.

### Request flow

```
config.ru → config/boot.rb → Application.boot! → Application::Router
  → app/routes/<name>.rb          matches the path
  → Controllers::<Name>Controller shared behavior for that group of routes
  → Actions::<Name>::<Verb>Action one class per route; #render returns the response body
```

To add an endpoint:

1. Add or edit `app/routes/<name>.rb`, which reopens `Application::Router` and lists routes in
   `define_controller_routes(:<name>) { get("/<name>/:id", action: :show) }`.
2. Create `app/controllers/<name>_controller.rb` if it doesn't exist.
3. Add `app/actions/<name>/<action>_action.rb` for each `action:`.
4. Add a request test under `test/requests/`.

See `app/routes/health.rb` for a complete example.

### Layout

| Path | Contents |
|---|---|
| `app/routes/` | One route file per controller (reopening the router in `lib/roda/router.rb`) |
| `app/controllers/`, `app/actions/` | Controllers and their per-route action classes |
| `app/models/`, `app/queries/`, `app/services/` | Domain models, query objects, service objects |
| `lib/application.rb`, `lib/application/` | Boot sequence, environment, paths, database, version |
| `lib/gems/` | Setup for each gem that needs a custom require or configuration |
| `lib/roda/router.rb`, `lib/roda/plugins/` | The Roda router (`Application::Router`) and the Roda plugins written for this app (including `organization`, which maps the subdomain to an organization) |
| `lib/ruby/` | Core extensions (for example `String#slugify`) |
| `config/` | Puma, databases, version, dotenv files, `application.rb` settings |
| `db/` | One migration, schema dump and seed file per database identifier, plus `example_migration.rb` |
| `test/` | Tests mirroring the source tree, plus `test/support/` |
| `docs/` | Architecture, conventions and decision records |

Files under `app/<layer>/` are autoloaded: `app/models/item.rb` defines
`Application::Models::Item`. Don't `require` them.

### Code style

Code is formatted and style-checked with RuboCop (`.rubocop.yml`), and every method call that takes
arguments uses parentheses (`require("x")`, `attr_reader(:name)`). There are no type annotations;
method comments say what a parameter or result means when the name doesn't (especially when it may
be nil), and complex methods show example calls:

```ruby
# Bumps one part and resets the lower ones.
#
#   increment!(minor: true)   # 1.2.3 => 1.3.0
#   increment!(build: true)   # ArgumentError: Application::Version: unknown version parts [:build]; expected [...]
#
# params: keyed by PARTS; true adds one, an Integer sets the part
def increment!(**params)
```

`bin/check` enforces style and runs the tests. See `docs/conventions.md` ("Ruby style",
"Method comments and examples") for the full rules.

## Working with Claude Code

The `.claude/` directory holds shared Claude Code configuration (committed; put personal overrides in
`.claude/settings.local.json`, which git ignores):

- `settings.json` allows the read-only and check commands (`bin/test`, `bin/check`, `bin/routes`,
  `git diff`, ...) without a prompt, and registers a hook that runs `rubocop -a` on every Ruby
  file Claude writes or edits (`hooks/format_ruby.rb`).
- `agents/reviewer.md`: a read-only reviewer that checks the current diff against the rules in
  `CLAUDE.md` that `bin/check` can't enforce, runs `bin/check`, and reports findings by severity.
- `agents/docs-keeper.md`: updates `CLAUDE.md`, this README, `bin/help` and `docs/` to match the
  current diff.

Agents don't run on their own. Ask for one in a Claude Code session ("have the reviewer check my
changes", or type `@reviewer`). To change one, edit its file in `.claude/agents/`. A good order before
committing: docs-keeper, then reviewer, then `bin/check`.

## Further reading

- `docs/architecture.md`: boot sequence, process-wide state, databases
- `docs/conventions.md`: style and naming rules
- `docs/decisions.md`: the current design decisions, why, and what was rejected
- `CLAUDE.md`: the short version, written for AI coding agents
