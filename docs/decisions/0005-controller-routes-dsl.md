# 0005: Route table DSL (define_controller_routes)

Status: accepted (2026-12-07); matching superseded by 0006

## Context
Writing routes as a Roda routing tree (0003) meant 4–6 lines per endpoint (`r.is` → `r.get` →
`set_action_class` → `render`), nesting that hid the full path, and a hand-written
`route_params["id"] = id`. A controller's routes also had to share one `build_branch` prefix.

## Decision
- Route files call `define_controller_routes(:<name>) { get("/full/:path", action: :x) }`
  (local `controller_routes` plugin). One line per route, full paths, `:name` captures.
- `:<name>` resolves `Controllers::<Name>Controller`; `action: :x` resolves `Actions::<Name>::XAction`,
  both when the route is defined (boot).
- The Router's route block is `r.dispatch_routes`: a linear scan of compiled regexes for the request's
  verb, first match wins.

## Consequences
- Every route is one readable line; a controller can own routes under any prefix.
- Missing controller/action classes and duplicate verb+path pairs fail at boot.
- `Router.controller_routes` is a full route table (enables a route listing command).
- Roda's routing tree is no longer used for app routes: no per-branch shared logic (auth checks
  etc. belong in controllers/actions instead). Matching is O(routes) per request; group by first
  segment or verb if that ever matters.
- Order matters across files (loaded sorted by name): a static path must come before a `:param`
  path that would also match it.
