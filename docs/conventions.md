# Conventions

Reference file for style and types: `lib/application/version.rb`.

## Ruby style

- `# frozen_string_literal: true` first line of every Ruby file (bin scripts: after the shebang).
- RuboCop is the formatter and style checker (`.rubocop.yml`; `bundle exec rubocop -a` fixes,
  `bin/check` verifies). It runs the Layout department plus one cop per rule below; its output is final.
- Parentheses around every method call with arguments, including DSL and macro calls and `raise`:
  `require("yaml")`, `attr_reader(:name)`, `delegate(:x, to: :y)`, `gem("pg", require: false)`,
  `group(:test) do`, `plugin(:halt)`, `list.each(&block)`, `raise(ArgumentError, "msg")`.
  Calls with no arguments have none: `load!`, `private`, `make_my_diffs_pretty!`. Leave bare
  `super` bare (it forwards arguments; `super()` does not). Operators and setters (`a + b`,
  `self.x = y`) are not affected. Enforced by `Style/MethodCallWithArgsParentheses`.
- No endless/single-line methods. Always:
  ```ruby
  def to_s
    name
  end
  ```
- Class methods are `def self.x` (Roda plugin hooks too: `def self.configure`). Never
  `class << self`: Steep's inline types cannot see methods inside it.
- No `private`, `protected` or `private_class_method` anywhere (decision 0010). Every class and
  module body uses one order, checked by RuboCop's `Layout/ClassStructure`:
  1. `# @rbs @ivar:` declarations
  2. `include` / `prepend` / `extend`
  3. constants (and nested classes/modules)
  4. `attr_accessor` / `attr_reader` / `attr_writer`
  5. `initialize`
  6. instance methods: public entry points first, the helpers they call after them
  7. `def self.` class methods
- State through accessors: one `attr_accessor` per attribute (`attr_reader` when nothing ever
  writes it), assigned with `self.x = x`. Raw `@ivar` is allowed only for `@x ||=` memoization, in
  Roda request/plugin modules (mixed into Roda's own classes), and for module-level state in
  `def self.` methods (`Application.booted?`), which has no accessor without `class << self`.
- Keyword arguments for constructors and options.
- Errors: `"#{self.class}: what went wrong; expected/known: #{options.inspect}"`, raised with
  the multi-line `raise(\n  ErrorClass,\n  message\n)` form when long.
- Constants for regexes/strings used in logic (`MIGRATION_NAME`, `JSON_CONTENT_TYPE`).

## Types and examples (app/, lib/, bin/, test/support/)

Types are comments in the Ruby file, checked by Steep's inline mode (`bundle exec steep check`,
part of `bin/check`; decision 0008). There are no `.rbs` files.

```ruby
class Example # illustration; lib/application/version.rb is a real annotated file
  # @rbs @cache: Hash[String, Integer]?          # instance variables (memoized ones): first in the class body

  PARTS = %i[major minor patch].freeze #: Array[Symbol]   # constants: trailing #: (literals infer)

  attr_accessor(:major, :minor, :patch) #: Integer        # attrs: trailing #:, one type per line
  attr_accessor(:path) #: Pathname | String

  # Prose first, then examples, then the @rbs lines, directly above the def.
  #
  #   increment!(minor: true)   # 1.2.3 => 1.3.0 (lower parts reset to 0)
  #   increment!(build: true)   # ArgumentError: unknown version parts [:build]
  #
  # @rbs **params: bool | Integer | nil -- keyed by PARTS
  # @rbs return: self
  def increment!(**params)
    files = [] #: Array[String]                  # empty literals need a type
  end
end
```

- **Every method in `app/`, `lib/`, the Ruby scripts in `bin/` and `test/support/` declares its
  parameters and return type** with `# @rbs name: Type`
  lines (`*rest`, `**opts` and `&block` use their sigil: `# @rbs **params: ...`), and
  `# @rbs return: Type` (`void` when the value is not meant to be used, `self` for chaining).
  Add ` -- text` to say what a value means when the type alone does not (units, allowed values,
  what nil means). A block that runs with another `self` needs the one-line method type:
  `# @rbs (Symbol name) { () [self: Builder] -> void } -> void`.
- **Example calls are required for methods with complexity**: options that change behavior,
  several input shapes, non-obvious return values, or error cases. Show a few real calls with
  their results (`# =>`) or the error they raise, indented two spaces after `#`, between the prose
  and the `@rbs` lines. Skip them for plain getters and one-line methods whose type says it all.
  Keep examples true: they are read as specification by humans and AI.
- `untyped` is for values from gems without signatures (ActiveRecord, Roda, Zeitwerk): write
  `untyped -- ActiveSupport::OrderedOptions` so the reader still knows the class. A trailing `#:`
  type cannot take ` -- text` (Steep syntax error): put it on a comment line above instead,
  `# untyped: ActiveSupport::OrderedOptions` then `attr_reader(:tree) #: untyped`.
- Type names resolve from the enclosing modules (`Environment` inside `module Application`).
- Not expressible inline, so leave untyped and say so in the comment: `Data.define` structs,
  `define_method` methods, core-class reopens in `lib/ruby/` (excluded from Steep; their `@rbs`
  lines are documentation only).
- Test files (`test/**/*_test.rb`) are not typed: `test_*` methods take nothing and return nothing.
- A new Ruby script in `bin/` gets listed in the Steepfile by name (no `.rb` extension).
- Checking an attribute for nil does not narrow its type (`return unless filter` still leaves
  `filter` as `String?`). Copy it to a local first: `text = filter; return unless text`.
  A local Steep cannot infer gets `# @type var rows: Array[Array[String]]` on the line above.
- `test/support/request_test_case.rb` is excluded from Steep (it includes `Rack::Test::Methods`,
  which has no signature); its `@rbs` lines are documentation only.
- `steep check <file>` sees only that file's types; run the whole `bundle exec steep check`.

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

## Tests

- Path mirrors source: `lib/application/version.rb` → `test/lib/application/version_test.rb`;
  routes are tested in `test/requests/<name>_test.rb`. Exception: Roda plugin tests drop the
  `plugins/` segment (`lib/roda/plugins/response_time.rb` → `test/lib/roda/response_time_test.rb`).
- `module Application` + `class XTest < TestCase` (`RequestTestCase` for rack-test).
- Helpers on `TestCase`: `with_singleton_method(obj, :name, -> { value }) { }` (Minitest 6
  removed `#stub`), `with_env(KEY: "v") { }` (nil unsets), `with_config(key: v) { }`, `in_tmpdir { |dir| }`.
- Throwaway Roda apps (`Class.new(Roda) { plugin(...) }`) for plugin tests.
- Assertions use parens: `assert_equal(expected, actual)`.
