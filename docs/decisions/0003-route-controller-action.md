# 0003: Route file → controller → one action class per route

Status: superseded by 0005 for route definition (2026-12-07); controller/action structure still applies

## Context
Roda routes are blocks in one class. Large route blocks become hard to test and to share code across.

## Decision
- Each resource has a route file `app/routes/<name>.rb` that reopens `Application::Router`.
  (Originally it called `build_branch("/<name>")` and set classes by hand in a Roda routing tree;
  0005 replaced that with `define_controller_routes`.)
- Each route resolves a controller class (shared behavior for the resource) and an action class (one
  per route) via the local `action_dispatch` plugin, then returns `r.action_instance.render`.
- Controllers live in `app/controllers/` (`Controllers::<Name>Controller`); actions live in
  `app/actions/<name>/` (`Actions::<Name>::<Verb>Action`). Both are Zeitwerk roots.

## Consequences
- Actions are small, individually testable objects constructed with `request:`.
- `lib/roda/router.rb` and `app/routes/` are required, not autoloaded; the router is frozen, so route
  changes need a restart (`bin/dev` handles it).
