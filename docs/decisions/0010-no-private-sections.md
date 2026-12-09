# 0010: No private sections; one fixed order per file

Status: accepted (2026-12-09)

## Context
The state rule paired a public `attr_reader` with a `private` + `attr_writer` at the bottom of the
class, so each attribute was declared twice, in two places, and every class ended with a `private`
section of writers and helpers. Privacy bought little here: this is an application, not a library
with outside callers, and Steep's inline mode does not check visibility anyway (decision 0008).
`private_class_method` was the `def self.` equivalent of the same thing.

## Decision
No Ruby file in the project (`lib/`, `app/`, `bin/`, `test/`) uses `private`, `protected` or
`private_class_method`. Attributes are one `attr_accessor`
(or `attr_reader` when there is never a writer), declared once at the top. Every class and module
body follows one order, enforced by RuboCop's `Layout/ClassStructure`:

1. `# @rbs @ivar:` declarations (comments; first, as Steep's inline mode requires)
2. `include` / `prepend` / `extend`
3. constants (and nested classes/modules)
4. `attr_accessor` / `attr_reader` / `attr_writer`
5. `initialize`
6. instance methods: public entry points first, the helpers they call after them
7. `def self.` class methods (Roda plugin hooks included)

## Consequences
- Each attribute is declared once with one type (`attr_accessor(:path) #: Pathname`).
- Nothing stops outside code from calling a writer or a helper: `Environment#name=` can now set a
  name that `initialize` would have rejected. Call sites are trusted; review catches misuse.
- Helpers that were private are now part of each object's method list (and of Roda request objects
  for the plugin modules); names stay specific to avoid collisions. Action helpers
  (`render_json`, `render_html`, `render_redirect`, `escape_html`) are public on every action.
  Test helpers are public too; Minitest only runs methods named `test_*`.
- The two tests that asserted writers were not public were removed.
