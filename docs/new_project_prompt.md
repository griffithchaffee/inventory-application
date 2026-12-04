# Lessons for bootstrapping new projects

Things learned while setting up this app that apply to the next Roda/ActiveRecord skeleton.

- When copying a skeleton from another app, grep for the old app's name in code
  *and* config (logger progname, database names, session key) and for references to files that
  were not copied (`require_relative` targets, `Services::LocalCache`, `bin/*`).
- Ruby 4 / Prism: `def m(path: path)` is legal but the default is `nil` (circular reference).
  Write `path: self.path` (rubyfmt renders it `self.path()`).
- `attr_reader` + `self.x = ...` raises NoMethodError; the writer must exist (private is fine).
- Minitest 6 removed `Object#stub` (moved to the `minitest-mock` gem); a 10-line
  `with_singleton_method` helper in the base TestCase avoids the dependency.
- SimpleCov 1.x renamed `add_filter`/`add_group` to `skip`/`group`.
- Ruby 4: `logger` and `irb` are bundled (not default) gems — list them in the Gemfile.
- Zeitwerk `push_dir` raises if the directory is missing; keep `.keep` files in empty layer dirs.
- `rubyfmt <dir>` ignores extensionless scripts; pass `bin/*` Ruby scripts explicitly.
- rubyfmt preserves call parentheses but never adds them (and strips them from one-line `raise`);
  a ~90-line Prism visitor (`bin/parens`) both checks and auto-fixes a "parens on calls with
  arguments" rule. Note Prism stores a lone `&block` argument in `CallNode#block`, not `#arguments`.
- Tools default to root-level output dirs (SimpleCov → `coverage/`). Set `coverage_dir("test/coverage")`
  (plus `root(...)`) up front to keep the top level clean.
- Commit a `.gitignore` before the first commit (a vim `.swp` file was committed here).
