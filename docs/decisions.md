# Decisions

The current design decisions and why they were made. Edit an entry in place when a decision changes:
move the old approach to "Rejected" with the reason, and do not keep superseded entries (git has the
history). Other docs refer to an entry by its heading ("decisions.md: Route params are strings").

Each entry: **Rule** (what to do), **Why**, **Rejected** (what was tried or considered and why not;
do not propose these again without new information), **Revisit if** (when reopening it is legitimate).

## Layered dotenv files
- Rule: outside production, `lib/gems/dotenv.rb` loads `Application.dotenv_files`, highest precedence
  first: `config/.env.<env>.local`, `config/.env.<env>`, `config/.env.local` (skipped in test),
  `config/.env`. Missing files are skipped; real ENV beats every file (dotenv never overwrites).
  `.env` and `.env.<env>` are committed, `*.local` gitignored. Production reads only real ENV.
  Every variable the code reads is in `config/.env.example` (`test/env_example_test.rb`); custom ones
  start with `APP_`, library/platform ones keep their names (`DATABASE_URL`, `PORT`, `PUMA_*`).
- Why: committed, non-secret per-environment defaults plus private per-machine overrides; test
  results cannot depend on a developer's `.env.local`.
- Rejected: one gitignored `.env` (no shared defaults).
- Never put secrets in `.env` or `.env.<env>`. `<IDENTIFIER>_DATABASE_URL` is built from a database identifier,
  so the env test cannot see it; it is documented as a comment in `.env.example`.

## Route file → controller → one action class per route
- Rule: `app/routes/<name>.rb` reopens `Application::Router` and calls `define_controller_routes`.
  Each route resolves `Controllers::<Name>Controller` (shared behavior for the resource) and
  `Actions::<Name>::<Verb>Action` (one class per route, constructed with `request:`), whose `render`
  return value is the response body.
- Why: Roda route blocks in one class grow hard to test and to share code across; actions are small,
  individually testable objects.
- Rejected: plain Roda routing-tree blocks with logic inline.
- `lib/roda/router.rb` and `app/routes/` are required, not autoloaded; the router is frozen, so route
  changes need a restart (`bin/dev` does it).

## Route table DSL compiled into Roda hash routing
- Rule: `define_controller_routes(:<name>) { get("/full/:path", action: :x) }`: one line per route,
  full paths, `:name` captures. Controller and action classes resolve at boot. Each route compiles into
  Roda `hash_branches`/`hash_paths`, namespaced by path shape (every `:param` written `:`): a static
  segment is a `hash_branch`, a `:param` segment registers nothing (`r.dispatch_routes` tries
  `r.on(String)` after the static branches), and the end of the path is `hash_path("<VERB> <shape>", "")`.
  `Router.controller_routes` exists only for listing (`bin/routes`).
- Why: one lookup per path segment however many routes exist; every route readable on one line; a
  controller can own routes under any prefix; missing classes and duplicates fail at boot.
- Rejected: Roda routing tree per controller (`r.is` → `r.get` → `set_action_class` → `render`, 4–6
  lines per endpoint, nesting hid the full path, one shared prefix per controller); a linear scan of
  compiled regexes per verb (O(routes) per request, order-dependent).
- Consequences: static beats `:param` at each position regardless of definition order. No
  backtracking: with `/a/:x/b` and `/a/s/c`, `/a/s/b` is a 404. Param names are per route; two routes
  with the same verb and shape (`/users/:id`, `/users/:user_id`) raise at boot. No per-branch shared
  logic: auth checks and the like belong in controllers/actions.

## Route params are strings
- Rule: a `:param` segment matches any non-empty segment; its `route_params` value is always the raw
  `String` (no type matching, constraints or URL-decoding). Controllers/actions convert and validate
  (`Integer(route_params.fetch("id"))`, lookups that 404).
- Why: each type option adds matching rules, ordering questions and plugin code.
- Rejected: typed segments (`Integer`, regexes) and per-param constraints in the DSL.
- Two routes that differ only by param type cannot coexist; give them different static segments.

## Multiple databases per environment
- Rule: `config/database.yml` is environment → database identifier → settings (the identifier is the
  database name without its environment; a flat block is a single `primary`). The first database is
  primary (`ActiveRecord::Base`). Others are reached through an abstract model in `app/models/` calling
  `connects_to(database: {writing: Application.database.db_config(:name)})`: pass the config object,
  never a symbol. `DATABASE_URL`/`<IDENTIFIER>_DATABASE_URL` (required in production). `bin/db` always
  takes explicit identifiers (see One migration file per database identifier). Configurations are
  assigned in `lib/gems/active_record.rb`, before Zeitwerk eager loads `app/`.
- Why: ActiveRecord supports several databases, but its defaults key off `RAILS_ENV`/`RACK_ENV` and
  Rails rake tasks, which this app does not use; symbols resolve against `RAILS_ENV`, not `APP_ENV`.
- Rejected: Rails rake tasks; symbol-based `connects_to`; a database named `primary`.
- Tests wrap each test in one rolled-back transaction per connected pool; `/health` is unavailable if
  any connected database fails `SELECT 1`.

## One migration file per database identifier
- Rule: each database has exactly one file per folder: `db/migrate/<identifier>.rb` (the one current
  migration), `db/schemas/<identifier>.rb` (dump, first line `# migration_sha1: <sha1>`) and
  `db/seeds/<identifier>.rb`. `Application::MigrationFile` stores the migration's SHA1 in
  `ar_internal_metadata`; `up!` runs only when it differs (editing the file makes it pending again),
  `down!` reverts once. Loading a schema records its header SHA1. Every `bin/db` command takes
  identifiers (no default, no `--database`) and uses the same `db/<folder>/<identifier>.rb` lookup;
  another database is added with a `database.yml` block.
- Why: most migrations never need replaying; the schema file is the source of truth for new databases
  and tests; a pile of timestamped files only grows.
- Rejected: Rails timestamped migrations + `schema_migrations` versions (unbounded history, rollback N
  across files); re-running the file on every migrate (not idempotent); tracking by file mtime (changes
  on checkout); Rails naming `db/schema.rb`/`db/<name>_schema.rb`/`db/<name>_migrate` (scattered,
  primary named differently).
- Caveat: a database that missed a migration file cannot replay it later, so deploy each migration
  before replacing it.

## Shared tables keyed by organization subdomain
- Rule: all organizations share one database and its tables. `organizations` has the string primary key
  `subdomain` (lowercase DNS label, check constraint); organization-owned tables have
  `organization_subdomain` (NOT NULL, foreign key to `organizations.subdomain` with `on_update: :cascade`,
  every index leading with it; `test/db/organization_tables_test.rb`) and their models inherit
  `Models::OrganizationRecord`. Its default scope filters to `Current.organization` and raises
  `OrganizationScopeError` without one; `after_find`/`before_save`/`before_destroy` raise when a row belongs to another
  organization. `Current` is set only with `Current.set(...) { }`. `OrganizationRecord.allow_cross_organization_queries { }`
  lifts scope and checks for a block on one thread; there is no global switch. Requests take the
  organization from `<subdomain>.APP_DOMAIN`.
- Why: one database, one connection pool and one migration for every organization (Puma threads share
  the pool); subdomain keys make SQL readable (`WHERE organization_subdomain = 'acme'`); renames are
  rare and cascade through the foreign keys; the result guard turns a missed scope into an error
  instead of a leak.
- Rejected: a database per organization (connections and migrations grow with organizations, a pool
  per tenant); a schema per organization (catalog size, `search_path` leaks across pooled
  connections); integer organization ids (less readable SQL); PostgreSQL row-level security (needs a
  non-superuser app role and a per-transaction setting, too complicated; the result guard is
  enough); a global cross-organization switch (would leak across threads).
- Caveat: the guard only sees records ActiveRecord instantiates or saves with callbacks; `pluck`, `ids`, `count`/`sum`/`minimum`/other calculations, `exists?`, `update_all`, `delete_all`, `insert_all`, `update_columns`, `delete`, `touch` and raw SQL
  on unscoped relations bypass it. A row loaded without `organization_subdomain` raises (fails closed).

## RuboCop as formatter and style checker
- Rule: RuboCop with `DisabledByDefault: true` (`.rubocop.yml`): the Layout department plus only cops
  that enforce a CLAUDE.md rule (call parentheses including macros and `raise`, `def self.x`,
  frozen string literal, no endless/single-line methods, double quotes, `Layout/ClassStructure`).
  `bundle exec rubocop -a` formats, `bin/check` runs it, the Claude Code edit hook runs it per file.
  Its output is final. Adding a cop is deliberate and commented in `.rubocop.yml` with its rule.
- Why: one tool formats and enforces the style rules, including parentheses, which no formatter adds.
- Rejected: rubyfmt (no lint rules; never adds parentheses, which needed a custom ~170-line
  `bin/parens` checker; moves every trailing comment above its line with no per-line opt-out);
  standardrb (its style differs from the project's parentheses rule).

## No private sections; one order per file
- Rule: no `private`, `protected` or `private_class_method` anywhere (`lib/`, `app/`, `bin/`,
  `test/`; `test/no_private_test.rb` fails on one). One `attr_accessor` per attribute (`attr_reader` when there is never a writer), declared
  once at the top. Body order (RuboCop `Layout/ClassStructure`): mixins, constants (and nested
  classes), `attr_*`, `initialize`, instance methods (entry points before their helpers), `def self.`
  methods. Class methods are `def self.x`, never `class << self`.
- Why: this is an application, not a library with outside callers; private writers split each
  attribute into two declarations in two places. One fixed order makes every file navigable the same way.
- Rejected: public `attr_reader` + private `attr_writer` at the bottom; `class << self` blocks.
- Consequences: outside code can call writers and helpers (`Environment#name=` can set a name
  `initialize` would reject); call sites are trusted and review catches misuse. Helper names stay
  specific, since they are on every object (and on Roda request objects, for plugin modules).

## No type annotations; method comments and examples
- Rule: no RBS, Steep, Sorbet or YARD type tags. A method comment says what the name doesn't:
  `# name: meaning` for a parameter, `# Returns: ...` for the result, always when a value may be nil,
  has a Hash/Array shape, or is one of several classes. Methods with options, several input shapes,
  non-obvious results or error cases show example calls with their results or errors, kept true in
  the same change as the code.
- Why: Roda and ActiveRecord have no signatures here, so the boundaries, and soon all model and query
  code, would be `untyped` and unchecked. Example calls gave most of the benefit for readers and AI.
- Rejected: RBS + Steep inline mode (tried 2026-12: `# @rbs` comments on every method, then only where
  they added information). It found five real nil bugs, but about 30% of annotations were `untyped`,
  method-name typos were not checked, and the experimental inline mode's limits became rules of their
  own (no `class << self`, `Data.define` or core-class reopens; attributes copied to a local before a
  nil check; annotations required on every `initialize`). Also rejected: YARD tags (nothing checks
  them); the rbs-inline gem (generated `.rbs` files and a build step).
- Revisit if: the codebase grows many plain-Ruby service objects with cross-file callers, where a
  checker would cover more than it does in ActiveRecord code.
