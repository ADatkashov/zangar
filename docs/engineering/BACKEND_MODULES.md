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

`done` = roles split, use cases in `application`, SQL in `infrastructure`, no gate findings, service tests
and contract comparison green.

| Service | Module | Status |
|---|---|---|
| home-services | booking | done |
| home-services | orders | done |
| home-services | jobs | done |
| home-services | partners | done |
| home-services | specialists | done |
| home-services | catalog | done |
| home-services | reviews | done |
| home-services | disputes | done |
| home-services | media | done |
| home-services | payments | done |
| home-services | marketing | done |
| home-services | marketing/ai | done |
| home-services | support | done |
| home-services | analytics | done |
| home-services | clients | done |
| home-services | operators | done |
| home-services | settings | done |
| home-services | system | done |
| home-services | notifications | done |
| home-services | account | done |
| home-services | profile | done |
| home-services | addresses | done |
| home-services | onboarding | done |
| home-services | geo | done |
| beauty | appointment | done |
| beauty | catalog | done |
| beauty | partner | done |
| beauty | notifications | done |
| beauty | media | done |

`api/shared` holds the controllers whose URL serves several roles or guests: devices (both services),
geo, account sessions, the Home Services catalog browse, offer, home and service-details reads, and the
Beauty catalog and slot reads. `web`, `security`, `config` and `shared` are technical packages.

## Metrics, both services, production Java (main `bd77cdb` -> this refactoring)

| Metric | Before | After |
|---|---:|---:|
| production files | 306 | 656 |
| lines | 30295 | 40166 |
| longest file | 434 | 432 |
| files > 300 lines | 11 | 1 |
| files > 200 lines | 33 | 11 |
| controllers | 81 | 131 |
| controllers mixing roles | 27 | 4 |
| controllers running SQL | 27 | 0 |
| controllers with @Transactional | 30 | 0 |
| files running SQL outside infrastructure | 121 | 2 |
| complexity estimate (methods + decisions) | 5217 | 6355 |
| weighted decisions | 4011 | 3899 |
| longest method, lines | 90 | 59 |
| max distinct types in one class | 44 | 38 |
| repeated 10-line windows | 312 | 288 |

Line, file and complexity-estimate totals grew: splitting classes adds headers, imports and constructors,
and the estimate counts every method. Decisions weighted by nesting went down. Files with SQL outside
`infrastructure` are technical: `web/ControlAudit`, Beauty `security/TenantAccess` (the two the metric counts)
and `shared/ControlEventLog` (which the metric misses).

## Known limits

- Repositories of one module still read, and in places write, tables owned by another module; the gate checks
  Java dependencies, not SQL table ownership.
- The gate exempts the technical packages from the `sql` rule and does not follow dependencies through them.
- The Spring Security `Jwt` type still reaches many `application` classes; some use cases also use
  `jakarta.validation`, and domain rules throw `web.ApiException`.
- `booking/application/Dtos.java` still gathers many unrelated records, and `BookingRecords` is a thin facade.
- Two behaviours that predate this work are unchanged: promo reservations are never redeemed on payment or
  released on cancellation, and posting a Pro support message with invalid photos is not transactional.
- Flutter applications are untouched; no device or DEV run was made for this refactoring.

## Baseline (main `bd77cdb`, before the refactoring)

Home Services 454 tests, Beauty 64 tests, 0 failures, 0 skipped. 465 `/api/v1` operations (Home Services).
After: Home Services 461, Beauty 64, 0 failures, 0 skipped.
