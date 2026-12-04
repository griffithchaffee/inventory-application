# CLAUDE.md

Primary context for LLM agents. Read this first; open `docs/` only when the task needs it.

## Project

Status: skeleton only. No domain models yet. Update the "Domain" section below as features land.

## Stack

| Layer | Choice |
|---|---|
| Language | Ruby 4.0.5 (`.ruby-version`) |
| Web | Roda 3.x on Rack 3, served by Puma 8 |
| HTTP layer | Rails-style: route file per controller → one Action class per route |
| Config | dotenv, per-environment files (`.env.<env>`, `.env.local`) |
| Autoload | Zeitwerk, rooted at `app/` → `Application::` |
| Tests | Minitest 6 + Rack::Test, transactional per test |

## Commands

```sh
```

## Request flow

```
```

## Layout (path ⇄ constant is 1:1)

```
```

## Rules (follow strictly)

- **DRY**: shared behavior goes in the nearest Base/controller class or a helper module.
   Search for an existing helper before writing one.
- **Zeitwerk**: one constant per file, named for its path. No `require` for anything in `app/`.
   Every controller needs its `app/controllers/<ctrl>.rb` class file (actions nest inside it).
   Inside `module Application`, reference siblings unqualified (`Services::X`, `Models::User`).
   `test/zeitwerk_test.rb` enforces this.
- **Functional changes ship with tests** create or update a test file to cover new methods
- **Style**: `# frozen_string_literal: true` on every Ruby file;
  Formatting is done with rubyfmt. Run `rubyfmt -i <file/directory>` to format files
  Do not use single line definitions for ruby methods
  class method definitions should go at the bottom of a file and should live in a `class << self` block when possible
- Use setter and getter methods when available instead of defining instance variables



## Keeping context current (mandatory)

When you learn or decide something future sessions need, update docs in the same change:
- New command, directory, or rule → this file.
- Structural/boot/design change → `docs/architecture.md`.
- New pattern or naming convention → `docs/conventions.md`.
- Significant choice with trade-offs → new `docs/decisions/NNNN-title.md`.
- Domain concept (users, matches, messages…) → "Domain" below.
- Lesson useful for bootstrapping *other* projects → `docs/new_project_prompt.md`.

## Domain

_None yet._ Add one line per model/concept: `Models::X` — purpose, key relations.

## Local environment notes

