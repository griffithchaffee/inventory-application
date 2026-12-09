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
controllers/actions convert, see `docs/decisions/0007-route-params-are-strings.md`). Each route compiles
into Roda's `hash_branches`/`hash_paths` tables, namespaced by path shape with params written `:`
(`""`, `/users`, `/users/:`); the route block calls `r.dispatch_routes`, which walks them one segment at
a time (one hash lookup per segment, independent of route count). At each position a static segment
wins over a `:param` regardless of definition order (`/users/new` vs `/users/:id`), and there is no
backtracking once a segment matches. Param names are per route; the same verb on the same shape
(`/users/:id`, `/users/:user_id`) raises at boot. No match returns nil → 404. Controller and action classes are
resolved when the route is defined, so a missing class fails at boot. A controller's routes need not
share a prefix (`get("/profile", action: :profile)` in the users routes). `Router.controller_routes`
lists every route (verb, path, controller, action, classes) for listing only; `bin/routes [FILTER]` prints
it in definition order (`Application::RoutePrinter`, defined in the script). See
`docs/decisions/0005-controller-routes-dsl.md` and `0006-hash-routed-controller-routes.md`.

`Actions::AbstractAction#render` returns the body. Helpers: `render_json(payload, status:)`,
`render_html(body, status:)`, `render_redirect(location, status: 303)`, `escape_html(value)`,
delegated `response`, `route_params`, `controller_instance`.

## Database

`Application::Database` reads `config/database.yml` (ERB, then YAML with aliases; the `default`
key is dropped). Each environment names its databases (three-tier format; a flat block becomes
`primary`); the first is the primary, used by `ActiveRecord::Base`. Other databases are reached via
an abstract model calling `connects_to(database: {writing: Application.database.db_config(:name)})`
(docs/decisions/0004-multiple-databases.md).

Per database of the current env: `DATABASE_URL` (primary) or `<NAME>_DATABASE_URL` is merged in
and required in production; migrations live in `db/migrate` or `db/<name>_migrate`
(`migrations_paths` overrides); the schema is `db/schema.rb` or `db/<name>_schema.rb`.

API: `names`, `primary_name`, `configuration(name)`, `db_config(name)`, `migrations_path(name)`,
`schema_path(name)`, `with_pool(name) { |pool| }` (temporarily points `ActiveRecord::Base` at that
database; bin/db and test setup only), `load_schema!(name)`, `needs_migration?(name)`,
`available?` (every connected pool). `name` defaults to the primary.

`bin/db` wraps `ActiveRecord::Tasks::DatabaseTasks` (configured by `Database#configure_tasks!`)
and acts on every database, or one with `--database NAME`. In test, `bin/db migrate` loads the
schemas instead of running migrations, and the test helper loads each schema automatically when
it is behind. Each test runs inside one rolled-back transaction per connected database.

## Tests

`bin/test` sets `APP_ENV=test`, requires `test/test_helper.rb` (SimpleCov → boot → freeze router →
`TestDatabase.prepare!`) and every `*_test.rb` under the given paths. Each test runs in a
transaction that is rolled back (`TestCase#run`). SimpleCov writes to `test/coverage/`
(`coverage_dir` in the test helper); everything test-related lives under `test/`.

## Static checks

`bin/check` runs `bundle exec rubocop` (`.rubocop.yml`: Layout plus one cop per style rule; see
docs/decisions/0009-rubocop-formatter.md), `bundle exec steep check` and the tests. Steep reads the
inline `# @rbs` comments in `lib/`, `app/`, `bin/db`, `bin/routes` and `test/support/` (`Steepfile`, no `.rbs` files; `lib/ruby`
and `test/support/request_test_case.rb` excluded, gem calls and
unknown constants not reported; see docs/decisions/0008-inline-type-annotations.md). Neither tool is
loaded by the app at runtime.
