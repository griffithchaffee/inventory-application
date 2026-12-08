# Conventions

Reference file for style: `lib/application/version.rb`.

## Ruby style

- `# frozen_string_literal: true` first line of every Ruby file (bin scripts: after the shebang).
- rubyfmt is the formatter of record (`rubyfmt -i <path>`; `bin/check` verifies). Things it does that
  look odd but are intended — do not undo them:
  - Keyword default that shadows a reader gets parens: `def write!(path: self.path())`.
  - One-line `raise(X, "msg")` becomes `raise X, "msg"`; multi-line `raise(` blocks are kept.
  - Heredoc passed as an argument is wrapped as `File.write(\n path,\n <<~RUBY ... )`.
- Parentheses around every method call with arguments, including DSL and macro calls:
  `require("yaml")`, `attr_reader(:name)`, `delegate(:x, to: :y)`, `gem("pg", require: false)`,
  `group(:test) do`, `plugin(:halt)`, `list.each(&block)`. Calls with no arguments have none:
  `load!`, `private`, `make_my_diffs_pretty!`. Leave bare `super` bare (it forwards arguments;
  `super()` does not). Operators and setters (`a + b`, `self.x = y`) are not affected.
  - Exception: single-line `raise` — rubyfmt always rewrites `raise(X, "m")` to `raise X, "m"`.
    Multi-line `raise(\n  X,\n  "m"\n)` keeps its parentheses.
  - `bin/parens` (Prism-based, run by `bin/check`) enforces the rule; `bin/parens --fix` rewrites.
- No endless/single-line methods. Always:
  ```ruby
  def to_s
    name
  end
  ```
- Class methods in a `class << self` block at the **bottom** of the class/module, after
  `private` instance methods. Applies to Roda plugin hooks too (`configure`, `load_dependencies`).
- State through accessors: `attr_reader` (public) + `attr_writer` under `private`, assigned with
  `self.x = x`. Make the writer public (`attr_accessor`) only when mutation is part of the API
  (e.g. `Version#major=`, used by `increment!`). Raw `@ivar` is allowed only for `@x ||=`
  memoization and in Roda request/plugin modules, which are mixed into Roda's own classes.
- Keyword arguments for constructors and options.
- Errors: `"#{self.class}: what went wrong; expected/known: #{options.inspect}"`, raised with
  the multi-line `raise(\n  ErrorClass,\n  message\n)` form when long.
- Constants for regexes/strings used in logic (`MIGRATION_NAME`, `JSON_CONTENT_TYPE`).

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
