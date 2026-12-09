# 0001: rubyfmt as the only formatter

Status: superseded by [0009](0009-rubocop-formatter.md) (2026-12-09)

## Context
Ruby projects commonly use standardrb or rubocop. This project formats with rubyfmt.

## Decision
rubyfmt is the formatter of record; standardrb/rubocop are not installed. `bin/check` runs
`rubyfmt --check` on `.` plus the extensionless Ruby scripts in `bin/` (rubyfmt skips files
without `.rb` when walking a directory). `.rubyfmtignore` excludes `db/schema.rb`, `log/`, `tmp/`, `vendor/`.

## Consequences
- No lint rules, only formatting: the other style rules in CLAUDE.md (no endless methods,
  `class << self` at the bottom, accessors over ivars) are enforced by review, not tooling.
- rubyfmt keeps but does not add parentheses, so the "parentheses on calls with arguments" rule is
  enforced by `bin/parens` (also in `bin/check`). Where they conflict (one-line `raise`), rubyfmt wins.
- rubyfmt's output is final even where it differs from hand-written style (see docs/conventions.md).
