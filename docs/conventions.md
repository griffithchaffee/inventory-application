# Conventions

Reference file for style and method comments: `lib/application/version.rb`.

## Ruby style

- `# frozen_string_literal: true` first line of every Ruby file (bin scripts: after the shebang).
- RuboCop is the formatter and style checker (`.rubocop.yml`; `bundle exec rubocop -a` fixes,
  `bin/check` verifies). It runs the Layout department plus one cop per rule below; its output is final.
- Parentheses around every method call with arguments, including DSL and macro calls and `raise`:
  `require("yaml")`, `attr_reader(:name)`, `delegate(:x, to: :y)`, `gem("pg", require: false)`,
  `group(:test) do`, `plugin(:halt)`, `list.each(&block)`, `raise(ArgumentError, "msg")`.
  Calls with no arguments have none: `load!`, `freeze`, `make_my_diffs_pretty!`. Leave bare
  `super` bare (it forwards arguments; `super()` does not). Operators and setters (`a + b`,
  `self.x = y`) are not affected. Enforced by `Style/MethodCallWithArgsParentheses`.
- No endless/single-line methods. Always:
  ```ruby
  def to_s
    name
  end
  ```
- Class methods are `def self.x` (Roda plugin hooks too: `def self.configure`). Never
  `class << self`: one style for class methods, at the bottom of the body.
- No `private`, `protected` or `private_class_method` anywhere (decisions.md: No private sections). Every class and
  module body uses one order, checked by RuboCop's `Layout/ClassStructure`:
  1. `include` / `prepend` / `extend`
  2. constants (and nested classes/modules)
  3. `attr_accessor` / `attr_reader` / `attr_writer`
  4. `initialize`
  5. instance methods: public entry points first, the helpers they call after them
  6. `def self.` class methods
- State through accessors: one `attr_accessor` per attribute (`attr_reader` when nothing ever
  writes it), assigned with `self.x = x`. Raw `@ivar` is allowed only for `@x ||=` memoization, in
  Roda request/plugin modules (mixed into Roda's own classes), and for module-level state in
  `def self.` methods (`Application.booted?`), which has no accessor without `class << self`.
- Keyword arguments for constructors and options.
- Errors: `"#{self.class}: what went wrong; expected/known: #{options.inspect}"`, raised with
  the multi-line `raise(\n  ErrorClass,\n  message\n)` form when long.
- Constants for regexes/strings used in logic (`MIGRATION_NAME`, `JSON_CONTENT_TYPE`).

## Method comments and examples

No type annotations (no RBS, Steep or Sorbet; decisions.md: No type annotations; method comments and examples). A method's comment says what the
code and the name don't:

```ruby
# Prose first: what it does, when it raises.
#
#   increment!(minor: true)   # 1.2.3 => 1.3.0 (lower parts reset to 0)
#   increment!(build: true)   # ArgumentError: Application::Version: unknown version parts [:build]; expected [...]
#
# params: keyed by PARTS; true adds one, an Integer sets the part
# Returns: self, for chaining
def increment!(**params)
```

- **Parameters**: `# name: meaning` (`*rest`, `**opts` and `&block` without the sigil) for allowed
  values, units, shapes, and what nil means. Skip ones the name already explains.
- **Result**: `# Returns: ...` when it is not obvious: always when it may be nil, is a Hash or
  Array with a particular shape, or is one of several classes. Name gem classes
  (`Returns: ActiveRecord::DatabaseConfigurations::HashConfig`).
- **Attributes and constants**: a comment line above when the name doesn't say what the value is
  (`# ActiveSupport::OrderedOptions of directory name => Path.`).
- **Example calls are required for methods with complexity**: options that change behavior,
  several input shapes, non-obvious return values, or error cases. Show a few real calls with
  their results (`# =>`) or the error they raise, indented two spaces after `#`, between the prose
  and the parameter/`Returns:` lines. Skip them for plain getters and one-line methods.
  Keep examples true: they are read as specification by humans and AI, and nothing checks them,
  so update them in the same change as the code.
- Test files (`test/**/*_test.rb`) need none of this; the test name says what it checks.

## Naming

| Kind | File | Constant |
|---|---|---|
| Route file | `app/routes/items.rb` | reopens `Application::Router` |
| Controller | `app/controllers/items_controller.rb` | `Controllers::ItemsController` |
| Action | `app/actions/items/show_action.rb` | `Actions::Items::ShowAction` |
| Model | `app/models/item.rb` | `Models::Item` |
| Query | `app/queries/item_query.rb` | `Queries::ItemQuery` |
| Service | `app/services/stock_counter.rb` | `Services::StockCounter` |
| Base classes | `abstract_<kind>.rb` | `Controllers::AbstractController`, `Actions::AbstractAction` |

REST action names: `index new show edit create update destroy` (`action: :index`, ... in `define_controller_routes`).

## Organization-owned data

Tables shared by all organizations (decisions.md: Shared tables keyed by organization subdomain):

- Table: `organization_subdomain` as `string`, `null: false`; a foreign key to `organizations.subdomain`
  with `on_update: :cascade` (a rename follows through); every index leads with `organization_subdomain`
  (unique indexes included: `t.index([:organization_subdomain, :sku], unique: true)`).
  `test/db/organization_tables_test.rb` checks every table that has the column.
- Model: inherit `Models::OrganizationRecord`, which scopes queries, fills `organization_subdomain` and
  checks every row. Queries without a current organization raise `OrganizationScopeError`.
- Current organization: always `Current.set(organization: organization) { }`, never assign
  (the block restores the previous value; the router also resets it after each request). Requests get
  it from the route block; tests use `with_organization { |organization| }` from `TestCase`.
- Admin reports and data migrations that span organizations: `OrganizationRecord.allow_cross_organization_queries { }`.
  There is no global switch. Keep `pluck`, `ids`, `count`/`sum`/`minimum`/other calculations, `exists?`, `update_all`, `delete_all`, `insert_all`, `update_columns`, `delete`, `touch` and raw SQL inside the default scope: the guard does
  not see them. A `select` must include `organization_subdomain` (the guard raises otherwise).

## Tests

- Path mirrors source: `lib/application/version.rb` → `test/lib/application/version_test.rb`;
  routes are tested in `test/requests/<name>_test.rb`. Exception: Roda plugin tests drop the
  `plugins/` segment (`lib/roda/plugins/response_time.rb` → `test/lib/roda/response_time_test.rb`).
- `module Application` + `class XTest < TestCase` (`RequestTestCase` for rack-test).
- Helpers on `TestCase`: `with_singleton_method(obj, :name, -> { value }) { }` (Minitest 6
  removed `#stub`), `with_env(KEY: "v") { }` (nil unsets), `with_config(key: v) { }`, `in_tmpdir { |dir| }`.
- Organization-owned models: wrap in `with_organization("acme") { |organization| }` (creates it inside
  the test transaction, sets `Current`).
- Throwaway Roda apps (`Class.new(Roda) { plugin(...) }`) for plugin tests.
- Assertions use parens: `assert_equal(expected, actual)`.
