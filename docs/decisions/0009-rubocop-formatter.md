# 0009: RuboCop replaces rubyfmt as formatter and style checker

Status: accepted (2026-12-09). Supersedes [0001](0001-rubyfmt-formatter.md).

## Context
Inline type annotations (0008) put `#: Type` at the end of `attr_*` and constant lines. rubyfmt always
moves a trailing comment onto its own line above the statement, where Steep no longer reads it, and it
has no per-line opt-out. Separately, rubyfmt never adds call parentheses, so a custom Prism script
(`bin/parens`, ~170 lines with its test) enforced that rule.

## Decision
RuboCop with `DisabledByDefault: true` (`.rubocop.yml`): the Layout department plus only the cops
that enforce a CLAUDE.md rule:
- `Style/MethodCallWithArgsParentheses` (macros included) and `Style/MethodCallWithoutArgsParentheses`
- `Style/ClassMethodsDefinitions` (`def self.x`)
- `Style/FrozenStringLiteralComment`, `Style/EndlessMethod`, `Style/SingleLineMethods`
- `Style/StringLiterals` (double quotes)
- `Layout/LeadingCommentSpace` allows `#:` and `#[...]` (RBS/Steep annotations)
- `Layout/ClassStructure`, added by [0010](0010-no-private-sections.md)

`bundle exec rubocop -a` formats; `bin/check` runs `bundle exec rubocop`; the Claude Code edit hook runs
`rubocop -a` on each Ruby file it writes.

## Consequences
- `bin/parens`, its test and `.rubyfmtignore` are gone; exclusions live in `.rubocop.yml`.
- One-line `raise` now keeps its parentheses: `raise(ArgumentError, "msg")`, no exception to the rule.
- RuboCop finds extensionless Ruby scripts in `bin/` by their shebang, so nothing is passed by hand.
- RuboCop is slower than rubyfmt (seconds, not milliseconds) and has more configuration; adding a cop is
  a deliberate choice, recorded in `.rubocop.yml` with the rule it enforces.
