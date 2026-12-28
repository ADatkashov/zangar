# Terraform (Render + Neon)

Status: IMPLEMENTED and VALIDATED in CI (`terraform validate`, no cloud calls). NOT PLANNED/APPLIED: no credentials, no state backend.

Providers (pinned, lock file committed): `kislerdm/neon 0.18.0`, `render-oss/render 1.9.1`. Resource types used were taken from the providers' schemas (`terraform providers schema`), not assumed: `neon_project`, `neon_role`, `neon_database`, `render_web_service`.

## Layout
- `modules/neon-project` – project with protected lifecycle. A shared `zangar-<env>` project, plus one Free project per backend listed in
  `isolated_backends` (Beauty): own compute, restore window, monitoring and no cross-domain role access.
- `modules/neon-database` – per backend: logical database + migration owner role. `prevent_destroy` on database.
- `modules/render-service` – one independent Render web service per backend (image-based).
- `environments/dev` – DEV only. TEST/PROD get separate directories and state; not created.

## Ownership rules
- Terraform: project, databases, migration roles, Render service shell (plan, region, health path, env var names).
- Deployment pipeline: running image tag/digest (`runtime_source` is `ignore_changes`). Routine releases never touch Terraform.
- Flyway: schemas, tables, grants. Runtime role is created by `infrastructure/scripts/neon-bootstrap.sql` because roles created via the Neon API/Terraform are `neon_superuser` members (Neon docs, "Manage roles").
- Secrets: `neon_role.password` and any `secret_env_vars` land in Terraform state; state must be encrypted and access-restricted. Prefer Render env groups managed out of band for production secrets.

## State backend (decision pending – BLOCKED on owner)
`backend "s3" {}` is a partial placeholder. Candidates: Cloudflare R2 / S3-compatible bucket with locking (`use_lockfile`), or HCP Terraform free tier. Selecting one may create a paid/new account; owner approval required. Until then CI runs `init -backend=false`.

## Procedures
- Drift: scheduled `terraform plan -detailed-exitcode` once credentials/state exist.
- Import: `terraform import module.neon.neon_project.this <project_id>` for any resource created manually.
- Apply: not automated. Future apply workflow requires GitHub Environment approval, exact saved plan, no destroy; PROD never automatic.

## Known risk: Neon API-created roles (verify after first apply)
`neon_role` migrators are `neon_superuser` members. If that membership inherits `pg_read_all_data`/`pg_write_all_data`, a migrator of backend A could read backend B's tables inside the same Neon project. Before any real data: run the cross-database isolation check against the real project (migrator A must be denied on database B), and/or `REVOKE` the membership as the project owner, or move to one Neon project per backend (Free plan allows 100 projects, so this need not cost money). Not yet verified because nothing is applied.
