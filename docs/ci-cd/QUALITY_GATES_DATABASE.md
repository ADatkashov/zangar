# Database CI

Code: `scripts/ci/migrations.py`, `.github/workflows/migrations.yml`. Databases covered: Home Services, Beauty,
Feature Flags (`platform_db`), each with the shared `platform/db-routing` migrations.

| Command | What it does |
|---|---|
| `check --base origin/main` | file names Flyway would ignore, duplicate versions involving Java migrations, changed or removed published migrations, new versions not above the base, modules with migrations that no database declares |
| `collisions --repo OWNER/REPO [--pr N]` | versions claimed by several open pull requests; the lowest PR number keeps one, others must renumber; merge order hazards |
| `plan --base REF` | databases whose migrations must be re-validated |
| `validate --database NAME --base REF` | real PostgreSQL: clean install, second run is a no-op, runtime grants, upgrade from the base schema with seed data giving the same schema, identical shards |

`scripts/architecture_quality.py` already rejects duplicate versions between `.sql` files and edits of published
service `.sql` files; this script covers the rest.

CI never touches a DEV or PROD database: `validate` uses a throwaway container and random passwords. Applying
migrations to DEV stays a manual workflow (`Beauty DB`, `Home Services DB`, `Feature Flags DB`).

Tests: `tests/test_ci_migrations.py` covers `check`, `collisions` and `plan`; `validate` needs Docker and runs only in CI.
Limits: collision checks see only open pull requests, not unpushed
branches.
