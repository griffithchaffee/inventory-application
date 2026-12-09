# 0008: Inline type annotations checked by Steep

Status: accepted (2026-12-09)

## Context
Ruby has no type signatures, so a reader (human or AI) has to infer what a method takes and
returns, and whether it can return nil. We want types written next to the code, checked by a tool so
they cannot silently go stale, with as little machinery as possible.

Options considered:
- YARD tags: documentation only; nothing verifies them.
- The rbs-inline gem: generates `.rbs` files from comments, which Steep then checks. Needs a generate
  step and generated files (and supports `class << self`).
- Steep's inline mode (`check("lib", inline: true)`, Steep 2.x, experimental): Steep reads the same
  comment syntax directly from the `.rb` files. No `.rbs` files and no extra gem.

## Decision
Steep inline mode, checking `lib/`, `app/`, `bin/db`, `bin/routes` and `test/support/` (test files are not typed). Types are `# @rbs` comments above methods, `#:` at the end of
`attr_*`, constant and local-variable lines, and `# @rbs @ivar:` declarations at the top of a class
body (see "Types" in docs/conventions.md). `bin/check` runs `bundle exec steep check`.

- Only our own code is typed. Gems (Roda, ActiveRecord, Zeitwerk, ...) have no signatures here and
  no hand-written stubs: the Steepfile turns off `NoMethod`, `UnknownConstant`,
  `UnknownInstanceVariable` and `FallbackAny`, so calls into gems are not reported.
- `lib/ruby/` is excluded: inline mode cannot reopen core classes such as `Hash`. Its `@rbs` comments
  are documentation only.

## Consequences
- Class methods are written `def self.x` (inline mode ignores `class << self`); RuboCop enforces it.
- Types on `attr_*` and constants must trail the line, which rubyfmt moved; see 0009.
- Not checked: a typo in a method name (NoMethod is off), Roda/ActiveRecord calls, `private`
  visibility (inline mode treats every method as public; `lib/` no longer uses it, see 0010), `Data.define` members, methods made with
  `define_method`.
- `steep check <path>` loads only that file's inline types, so cross-file types look missing; run
  the whole check (about 2 seconds).
- Inline mode is experimental: a Steep upgrade may change behavior. Steep is pinned `~> 2.1`.
- `test/support/request_test_case.rb` is excluded (it includes `Rack::Test::Methods`, which has no
  signature, and an unknown mixin is an error). `minitest` types come from the rbs stdlib.
- A nil check on an attribute does not narrow its type; such code copies it to a local first.
