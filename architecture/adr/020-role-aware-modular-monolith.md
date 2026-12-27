# ADR-020: Role-aware modular monolith inside each backend service

Status: accepted (owner request, 2026-12-25).

## Decision

Home Services and Beauty stay single services with their own databases. Inside each, a functional module owns
`api/<role>`, `application`, `domain` and `infrastructure`. Client, Business, Pro and Control have separate
controllers and use cases over one business core. Layout and rules: `docs/engineering/BACKEND_MODULES.md`,
enforced by `scripts/layering_quality.py` in the Architecture Gate without a baseline.

## Consequences

- No new microservice or database per role; Identity, Home Services and Beauty boundaries are unchanged.
- Contracts, authorization and migrations are unchanged by the restructuring.
- Transactions are declared on application use cases, never on controllers.
- Ports exist only for real external adapters or to break a real module cycle.
