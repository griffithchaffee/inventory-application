# 0006: Compile controller routes into Roda hash routing

Status: accepted (2026-12-09); supersedes the matching part of 0005

## Context
`r.dispatch_routes` scanned every route's regex for the request's verb (0005), so each request cost
O(routes) and got slower as routes were added.

## Decision
- `define_controller_routes` compiles each route into Roda's `hash_branches` and `hash_paths` plugins,
  namespaced by path shape, where every `:param` is written `:` (`/users/:id/edit` → `""`, `/users`,
  `/users/:`, `/users/:/edit`).
  - A static segment becomes `hash_branch(parent_namespace, segment)`.
  - A `:param` segment registers nothing. `r.dispatch_routes` always tries `r.on(String)` after the
    static branches and collects the value in `r.route_param_values`.
  - The end of the path becomes `hash_path("<VERB> <namespace>", "")` (`"/"` for the root route). Its
    block zips the route's param names with the collected values into `route_params`, then renders.
- `Router.controller_routes` is kept only for listing (`bin/routes`). Requests never read it.

## Consequences
- A request costs one hash lookup per path segment, however many routes exist.
- Static beats `:param` at each position regardless of definition order; route file order no longer
  matters.
- No backtracking: given `/a/:x/b` and `/a/s/c`, a request for `/a/s/b` is a 404 (Roda halts once a
  branch matches).
- Param names are per route (`/users/:id` and `/users/:user_id/edit` can coexist). Two routes with the
  same verb and shape (`/users/:id` and `/users/:user_id`) raise at boot.
