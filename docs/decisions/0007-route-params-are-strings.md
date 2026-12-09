# 0007: Route params are always raw strings

Status: accepted (2026-12-09)

## Context
Roda can match typed segments (`Integer`, regexes), and the route DSL could accept `:id` constraints.
Each type option adds matching rules, ordering questions and code to `ControllerRoutes`.

## Decision
- A `:param` segment matches any non-empty path segment. Its value in `route_params` is always the raw
  `String` from the path: no type matching, no constraints, no URL-decoding.
- Converting or validating a param (`Integer(route_params.fetch("id"))`, lookups that 404) is the job of the
  controller or action.

## Consequences
- `ControllerRoutes` stays small: one `r.on(String)` per segment, no per-param configuration.
- `/users/abc` reaches `UsersController`; the controller decides it is not found.
- Two routes that differ only by param type (`/users/:id` as an integer vs `/users/:slug`) cannot both
  exist; give them different static segments.
