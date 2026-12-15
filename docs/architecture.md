# Architecture

## Boot sequence

`config/boot.rb` is the only file that boots the app. `config.ru`, `bin/console`, `bin/db`
and `test/test_helper.rb` require it; nothing else does.

1. `require "bundler/setup"`, then `lib/application.rb` (which `require_relative`s
   `lib/application/{version,environment,path,database}.rb`).
2. `Bundler.require(:default, APP_ENV)` — loads gems for the current group.
3. `Application.boot!` (idempotent; returns `Application`):
   1. Require `lib/ruby/**/*.rb` (core extensions), then `lib/roda/plugins/**/*.rb`, sorted.
   2. Require `lib/gems/setup.rb`, which `require_relative`s one file per gem that needs a
      custom `require` or configuration, in dependency order; `boot!` itself holds no gem setup:
      - `dotenv.rb` — first, so later files see `.env` values. Skipped in production. Loads
        `Application.dotenv_files`, highest precedence first (dotenv never overwrites an
        already-set variable), all in `config/`: `.env.<env>.local`, `.env.<env>`, `.env.local` (not in test), `.env`.
      - `active_support.rb` — only the ActiveSupport pieces the app uses, not all of AS.
      - `active_record.rb` — `require "active_record"` (Bundler cannot guess the entry point),
        then `Application.database.configure!` (assigns every database's configuration, so
        models eager loaded next can call `connects_to`).
      - `zeitwerk.rb` — last (needs AS inflections; eager loads `app/`). Each `app/<layer>/` in
        `ZEITWERK_LAYERS` (controllers, actions, models, queries, services) is pushed as a root
        for `Application::<Layer>`. Reloading is enabled in development; eager load in test and
        production.
   3. Require `config/application.rb` — fills `Application.config` (an `ActiveSupport::OrderedOptions`).
   4. `database.connect!` — `ActiveRecord::Base` connects to the primary database.
   5. Require `lib/roda/router.rb`, then every `app/routes/**/*.rb` (sorted).
4. `config.ru` freezes `Application::Router` and runs `Router.app`.

Because the router is frozen, code changes need a process restart; `bin/dev` does this with `rerun`.

## Process-wide state

All of it hangs off `Application` accessors (memoized): `root`, `env`, `config`, `paths`,
`logger`, `version`, `database`, `loader`. No globals.

- `Application.env` — `Environment`, a closed list (`test development production`); unknown
  `APP_ENV` raises at boot.
- `Application.paths` — a `Path` tree: `app lib config db` and every dir directly under `app/`
  become methods (`paths.config`, `paths.routes`, `paths.app.models.concerns`). Each returns a
  nested `Path`, not a `Pathname`: use `.join(*parts)` or `.root`. Built once on first access.
- `Application.logger` — stdout (null device in test), `APP_LOG_LEVEL` (default `info`), progname `inventory`.

## HTTP

`lib/roda/router.rb` loads these plugins:

| Plugin | Source | Purpose |
|---|---|---|
| `response_time` | `lib/roda/plugins` | middleware: `x-request-id` + one log line per request |
| `default_headers` | Roda | security headers, default `text/html` content type |
| `all_verbs`, `halt` | Roda | `r.patch`/`r.delete`, `r.halt` |
| `method_override` | `lib/roda/plugins` | form POST with `_method=patch\|put\|delete` is routed as that verb |
| `action_dispatch` | `lib/roda/plugins` | `r.set_controller_class`, `r.set_action_class`, `r.action_instance`, `r.route_params` |
| `controller_routes` | `lib/roda/plugins` | `define_controller_routes` DSL, `r.dispatch_routes`, `Router.controller_routes` |
| `organization` | `lib/roda/plugins` | `organization`: the organization for `<subdomain>.<domain>` (lookup injected as `find:`), 404 otherwise |
| `not_found` | Roda | plain-text 404 |

Available but **not yet wired**: `mime_type_to_format_type` (extension/Accept negotiation, 406).
It needs `format_class:`/`view_class:` factories, to be built when HTML/JSON views are introduced. Sessions,
CSRF (`route_csrf`) and an `error_handler` are also not wired; `config.session_secret` is already
computed (required via `APP_SESSION_SECRET` in production).

### Route → controller → action

```ruby
# app/routes/health.rb
module Application
  class Router
    define_controller_routes(:health) do
      get("/health", action: :show)   # Controllers::HealthController, Actions::Health::ShowAction
    end
  end
end
```

Verbs: `get post put patch delete`. Paths are full and exact (no trailing slash); `:name` segments
capture into `r.route_params["name"]`, always as the raw `String` (not URL-decoded, no type matching;
controllers/actions convert, see docs/decisions.md: Route params are strings). Each route compiles
into Roda's `hash_branches`/`hash_paths` tables, namespaced by path shape with params written `:`
(`""`, `/users`, `/users/:`); the route block wraps `r.dispatch_routes` in `Current.set(organization: organization) { }`; `dispatch_routes` walks them
one segment at a time (one hash lookup per segment, independent of route count). At each position a static segment
wins over a `:param` regardless of definition order (`/users/new` vs `/users/:id`), and there is no
backtracking once a segment matches. Param names are per route; the same verb on the same shape
(`/users/:id`, `/users/:user_id`) raises at boot. No match returns nil → 404. Controller and action classes are
resolved when the route is defined, so a missing class fails at boot. A controller's routes need not
share a prefix (`get("/profile", action: :profile)` in the users routes). `Router.controller_routes`
lists every route (verb, path, controller, action, classes) for listing only; `bin/routes [FILTER]` prints
it in definition order (`Application::RoutePrinter`, defined in the script). See
docs/decisions.md: Route table DSL compiled into Roda hash routing.

`Actions::AbstractAction#render` returns the body. Helpers: `render_json(payload, status:)`,
`render_html(body, status:)`, `render_redirect(location, status: 303)`, `escape_html(value)`,
delegated `response`, `route_params`, `controller_instance`.

## Organizations (shared tables)

Every organization shares one database and its tables; rows are told apart by `organization_subdomain`
(docs/decisions.md: Shared tables keyed by organization subdomain).

- Request: the router passes `config.domain` (`APP_DOMAIN`, default `localhost`, required in
  production; compared case-insensitively) and a `find:` lookup to `plugin(:organization, domain:, find:)`.
  The plugin knows nothing about models: `organization` is nil on the bare domain and on hosts outside
  it (IPs, internal hostnames: health probes), what `find` returns for `<subdomain>.<domain>`, and
  halts 404 "Unknown organization" for an unknown or nested subdomain. The route block runs the request in `Current.set(organization:)`, so
  everything below sees it, and calls `Current.reset` in an `ensure`; `/health` works without an organization.
- `Models::Current` (`ActiveSupport::CurrentAttributes`) holds `organization` and
  `cross_organization_queries` per thread (`Thread.new` inside a request starts without them). There is no Rails executor: the
  router resets it after every request and `TestCase` after every test, and it is only ever set with
  `Current.set(...) { }`.
- `Models::OrganizationRecord` (abstract) is the base of organization-owned models. Its default scope
  filters to `Current.organization` and raises `OrganizationScopeError` when none is set (fails
  closed). `before_validation` and `before_save` fill `organization_subdomain` (`save(validate: false)` skips
  the first). `after_find`, `before_save` and `before_destroy` run
  `verify_organization!`, which raises when a row belongs to another organization, or when
  `organization_subdomain` was not selected (it cannot be checked, so it fails closed). `OrganizationRecord.allow_cross_organization_queries { }`
  lifts the scope and the checks for the block, on this thread only.
- The guard only sees records ActiveRecord instantiates or saves with callbacks: `pluck`, `ids`, `count`/`sum`/`minimum`/other calculations, `exists?`, `update_all`, `delete_all`, `insert_all`, `update_columns`, `delete`, `touch` and raw SQL on
  unscoped relations are not covered.
- `Models::Organization` is keyed by its `subdomain` string (lowercase DNS label, also a check
  constraint) and is not organization-scoped.

## Database

`Application::Database` reads `config/database.yml` (ERB, then YAML with aliases; the `default`
key is dropped). Each environment names its databases by identifier: the database name without its
environment (`inventory` => `inventory_development`; a flat block becomes `primary`). The first is
the primary, used by `ActiveRecord::Base`. Other databases are reached via an abstract model calling
`connects_to(database: {writing: Application.database.db_config(:name)})`
(docs/decisions.md: Multiple databases per environment).

Per database of the current env: `DATABASE_URL` (primary) or `<IDENTIFIER>_DATABASE_URL` is merged in
and required in production. Files: `db/migrate/<identifier>.rb`, `db/schemas/<identifier>.rb`,
`db/seeds/<identifier>.rb` (`Database::FOLDERS`, `file_path(kind, name)`); no `migrations_paths`.

`Application::MigrationFile` evaluates the migration file in an anonymous module (exactly one
`ActiveRecord::Migration` subclass) and runs it in a transaction (unless `disable_ddl_transaction!`).
Its SHA1 is stored as `migration_sha1` in `ar_internal_metadata`: `up!` runs only when the stored SHA1
differs, `down!` reverts once. The schema dump's first line is `# migration_sha1: <sha1>`; loading it
records that SHA1, and `dump_schema!` also stores the schema file's SHA1 (`schema_up_to_date?`)
(docs/decisions.md: One migration file per database identifier).

API: `names`, `primary_name`, `configuration(name)`, `db_config(name)`, `file_path(kind, name)`,
`schema_path(name)`, `migration_file(name)`, `migrate!`, `rollback!`, `migration_status`, `seed!`,
`load_schema!(name)`, `dump_schema!(name, path:)`, `schema_up_to_date?(name)`,
`with_pool(name) { |pool| }` (yields `ActiveRecord::Base`'s own pool when it already points at that
database, else temporarily points it there; bin/db and test setup only), `available?` (every
connected pool). `name` defaults to the primary.

`bin/db COMMAND IDENTIFIER...` requires at least one identifier (unknown ones abort listing the valid
ones). In test, `prepare` loads the schemas instead of running migrations, and the test helper loads
each schema automatically when it is behind. Each test runs inside one rolled-back transaction per
connected database. `db/example_migration.rb` is never run by `bin/db`; `test/db/example_migration_test.rb`
runs it up and down.

## Tests

`bin/test` sets `APP_ENV=test`, requires `test/test_helper.rb` (SimpleCov → boot → freeze router →
`TestDatabase.prepare!`) and every `*_test.rb` under the given paths. Each test runs in a
transaction that is rolled back (`TestCase#run`). SimpleCov writes to `test/coverage/`
(`coverage_dir` in the test helper); everything test-related lives under `test/`.

## Static checks

`bin/check` runs `bundle exec rubocop` (`.rubocop.yml`: Layout plus one cop per style rule; see
docs/decisions.md: RuboCop as formatter and style checker) and the tests. There is no type checker
(docs/decisions.md: No type annotations; method comments and examples).
RuboCop is not loaded by the app at runtime.
