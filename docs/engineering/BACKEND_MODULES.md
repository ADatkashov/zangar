# Backend: role-aware modular monolith

Services stay as they are (Home Services, Beauty, Identity). Inside a service, one business core per
domain is shared by the Client, Business, Pro and Control APIs. No service or database per role.

## Layout

```
com.zangar.<service>/
  <module>/api/{client,business,pro,control}/   controllers and transport DTOs of one role
  <module>/api/shared/                          one URL served to several roles or to guests
  <module>/api/webhook/                         signed provider callbacks
  <module>/application/[<role>/]                use cases, transaction boundaries, result models
  <module>/domain/                              rules, policies, lifecycles, value types, ports
  <module>/infrastructure/                      repositories (all SQL) and external adapters
  web/ security/ config/ shared/                technical cross-cutting code, no business rules
```

Only packages with content exist. An interface is introduced only for a real port or to break a real cycle.

## Rules (`scripts/layering_quality.py`, run by Architecture Gate)

| Rule | Meaning |
|---|---|
| placement | every class of a module is in `api`, `application`, `domain` or `infrastructure` |
| domain | `domain` depends only on `domain`, never on Spring web or JDBC |
| application | `application` never depends on `api` |
| infrastructure | no `api`; from `application` only plain models, never Spring beans |
| api | controllers never use repositories or adapters directly |
| sql | JDBC only in `infrastructure` |
| transaction | `api` never declares `@Transactional`; the boundary is the application use case |
| role | `api/<role>` and `application/<role>` never depend on another role |
| module | another module is used through its `application` or `domain` only |
| cycle | no cycles between modules |

The existing gate keeps file size limits, file import cycles, service boundaries and append-only Flyway.

## What must not change

URLs, methods, JSON, status and error codes, `@PreAuthorize`, tenant predicates, SQL text, transaction
boundaries and lock order, migrations. Evidence per change: the service test suite, and a before/after
comparison of every handler mapping (with authorization and transaction attributes), the generated
OpenAPI document (without `tags`/`operationId`, which follow Java class and method names) and the
multiset of string literals (SQL, error codes, rules).

## Progress matrix

Status: `placed` = classes are in the layer packages; `done` = roles split, SQL in infrastructure,
no findings for the module, tests and contract comparison green.

| Service | Module | Status |
|---|---|---|
| home-services | booking | placed |
| home-services | orders | placed |
| home-services | jobs | placed |
| home-services | partners | placed |
| home-services | specialists | placed |
| home-services | catalog | placed |
| home-services | reviews | placed |
| home-services | disputes | placed |
| home-services | media | placed |
| home-services | payments | placed |
| home-services | marketing, marketing/ai | placed |
| home-services | support | placed |
| home-services | analytics, clients, operators, settings, system | placed |
| home-services | notifications, account, profile, addresses, onboarding, geo | placed |
| beauty | appointment, catalog, partner, notifications, media | pending |

## Baseline (main `bd77cdb`, before the refactoring)

Home Services 454 tests, Beauty 64 tests, 0 failures, 0 skipped. 465 `/api/v1` operations (Home Services).
