# V3.1 implementation plan (Flutter and backend)

Starts only after the owner accepts the V3.1 mock-ups; the current brief forbids Flutter and backend changes. Gaps and
rules are in [matrix.md](matrix.md). Every screen follows the design-conformance loop in `AGENTS.md`.

## Decisions needed first

1. Support for connected companies: reuse consumer requests, or company-scoped support (recommended).
2. Store registration consent (recommended before public launch; also legal texts).
3. Guest time slots: public endpoint, or keep sign-in before slot choice.
4. One checkout screen replacing details plus confirm.
5. Logo variant and app icons.
6. Which "in the backend, not in the app" features are part of V3.1 (promo, invitations, complaints, Pro stages/problem photos).

## Stages

Each stage is one small set of PRs per app; stages 2-5 can run in parallel per app once stage 1 is merged.

| # | Stage | Content | Backend | Exit check |
|---|---|---|---|---|
| 0 | Truth fixes | Confirm Production flags and `PROD_BEAUTY_URL`; verify response fields for figures marked unverified | none | written results |
| 1 | Design system | Tokens, then `zangar_design` components missing today (map frame, chat bubble, photo grid, date/time picker, rating input, status hero, compact category card, percent field); registry update; logo after approval | none | component goldens, contrast, 200% |
| 2 | Cross-app copy and small fixes | «Выполнен»/«Орындалды»/"Completed" everywhere; Pro tab names; percent instead of bps; one Control wordmark | none | i18n completeness tests |
| 3 | Client | Home, services, search, details; checkout; order hub, payment, documents; guest return (persist intent in draft); support and FAQ link; profile, favorites; states. Then promo/work report if in scope | consent endpoint (decision 2); optional public slots, favourite-masters list, act document | guest and new-user sign-in tests, payment direct-mode tests |
| 4 | Pro | Today, assignment, job, estimate, finish, money, Orders tab, schedule, income, profile; add problem photos and stages/comment (API exists) | none required | collector and not-collector, location denied, 409 |
| 5 | Business | Today, orders, accept/assign (two calls, keep failure state), schedule, team, members, services, money, settings; role-based hiding per matrix | company support (decision 1); optional atomic accept-assign, Today aggregate | tests for each role OWNER/MANAGER/STAFF/VIEWER |
| 6 | Control | Today, queues, orders, moderation, catalog, finance, admin, security, marketing; permission-based visibility; sizes 768-1920, keyboard and focus | optional inbox counts, company context in support queue | permission gating tests per operator role |
| 7 | Beauty | Client, Business, Pro, Control Beauty screens against DEV; stays disabled in Production | Beauty promo contract and payment-confirmation statuses to add or confirm ([limitations.md](limitations.md)) | Production build shows no Beauty; flag off gives the closed states |
| 8 | Final validation | Captures vs Figma, light/dark, RU/KK/EN, 320-412 and tablet, 200%, TalkBack/VoiceOver on devices, DEV E2E with the existing login workflow | none | matrix updated with evidence |

Backend work follows contract first: OpenAPI change, migration, tests, then app; independent service releases.

## Risks

| Risk | Mitigation |
|---|---|
| Beauty visible in Production (flags seeded on) | stage 0 check; release test with empty Beauty URL and flag off |
| Designs show data or actions the API lacks | build the honest absence; record the deviation |
| UI offers actions the role or permission lacks | drive visibility from `/partner/access` and `/control/me`, keep server 403 states |
| Payment wording implies the platform handles money | copy review against the Direct Payment row in the matrix |
| Guest intent lost or duplicate order after sign-in | persist in order draft, idempotent create, explicit tests |
| Consent without server record | decision 2 before launch |
| Parallel agents on shared components and navigation | design system first, one owner per package and shell |
| Large screen count, goldens churn, CI cost | per-app PRs, batch golden updates |
| Support reuse shows companies as consumers in Control | decision 1 |
| Figma V3.1 differs from V3 ids used here | refresh matrix ids when V3.1 pages are final |

## Production note: Beauty switch (checked 2026-12-30)
No Production environment exists yet (no PROD services on Render, no PROD database on Neon, no Production app builds or
releases), so there is no Production flag to change. `feature-flags` migration `V2__direction_flags.sql` seeds
`beauty.enabled = true`: unless the owner decides to launch Beauty, switch it off in Control right after the first PROD
migration and before any PROD app is distributed.
