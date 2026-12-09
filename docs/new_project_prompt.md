# Lessons for bootstrapping new projects

Things learned while setting up this app that apply to the next Roda/ActiveRecord skeleton.

- When copying a skeleton from another app, grep for the old app's name in code
  *and* config (logger progname, database names, session key) and for references to files that
  were not copied (`require_relative` targets, `Services::LocalCache`, `bin/*`).
- Ruby 4 / Prism: `def m(path: path)` is legal but the default is `nil` (circular reference).
  Write `path: self.path` (keep the `self.`).
- `attr_reader` + `self.x = ...` raises NoMethodError; the writer must exist (private is fine).
- Minitest 6 removed `Object#stub` (moved to the `minitest-mock` gem); a 10-line
  `with_singleton_method` helper in the base TestCase avoids the dependency.
- SimpleCov 1.x renamed `add_filter`/`add_group` to `skip`/`group`.
- Ruby 4: `logger` and `irb` are bundled (not default) gems — list them in the Gemfile.
- Zeitwerk `push_dir` raises if the directory is missing; keep `.keep` files in empty layer dirs.
- Pick the formatter after deciding on type annotations: rubyfmt moves every trailing comment above
  its line, which breaks rbs/Steep `#:` types on `attr_*` and constants (no per-line opt-out).
  RuboCop with `DisabledByDefault: true` + Layout + a few Style cops works as a formatter, keeps
  trailing comments (set `Layout/LeadingCommentSpace: AllowRBSInlineAnnotation`), and its
  `Style/MethodCallWithArgsParentheses` (`IgnoreMacros: false`) replaces a hand-written parens checker.
- Steep 2's inline mode (`check("lib", inline: true)`) reads `# @rbs` comments with no `.rbs` files,
  but: it ignores methods in `class << self` (use `def self.x`), cannot declare singleton ivars,
  core-class reopens or `Data.define`, wants `# @rbs @ivar` declarations first in the class body,
  and a target that calls `library(...)` drops a project-level `collection_config`.
  `steep check <path>` only sees that file's inline types; always check the whole target.
  Extensionless scripts can be checked by listing them by name (`check("bin/db", inline: true)`).
- Without third-party signatures, set `NoMethod`/`UnknownConstant` diagnostics to nil to type only
  your own code; gem stubs are an ongoing maintenance cost.
- Tools default to root-level output dirs (SimpleCov → `coverage/`). Set `coverage_dir("test/coverage")`
  (plus `root(...)`) up front to keep the top level clean.
- Commit a `.gitignore` before the first commit (a vim `.swp` file was committed here).
