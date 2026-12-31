# Runbook (local)

Needs Java 21, PostgreSQL 16+, Claude Code CLI signed in, `gh` for monitoring.

```sh
createdb zangar_ai_tower
export DB_URL=jdbc:postgresql://127.0.0.1:5432/zangar_ai_tower DB_USER=... DB_PASSWORD=...
cd services/ai-tower && ./gradlew bootJar
SPRING_PROFILES_ACTIVE=migrate MIGRATION_USER=$DB_USER MIGRATION_PASSWORD=$DB_PASSWORD java -jar build/libs/service.jar
export AI_TOWER_OWNER_TOKEN=$(openssl rand -hex 32)   # keep it in your password manager
java -jar build/libs/service.jar                        # http://127.0.0.1:8095
```

Connect agents (the token is shown once):

```sh
curl -H "Authorization: Bearer $AI_TOWER_OWNER_TOKEN" -H 'Content-Type: application/json' \
  -d '{"name":"laptop","agentIds":["ZANGAR-CTO","ZANGAR-COO"]}' http://127.0.0.1:8095/api/v1/control/runners
# from the repository root
AI_TOWER_RUNNER_TOKEN=... python3 -m scripts.ai_tower.runner --repo . --ref origin/main
AI_TOWER_OWNER_TOKEN=... python3 -m scripts.ai_tower.github_sync --repo <owner>/<repo>
```

Do not connect an identifier whose cloud chat is working on the same task: that would be a second copy of the agent.

- Stuck run: the lease ends (2 minutes) and the task is requeued or BLOCKED; assign again to resume.
- Leaked runner token: `DELETE /api/v1/control/runners/{name}`.
- Stop everything: Emergency Stop in the dashboard.
- Worktrees live in `~/.zangar-ai-tower/worktrees`; remove with `git worktree remove`.
- Backup: `pg_dump zangar_ai_tower`.

## Database roles

The quick start above uses one database user and is for a throwaway local try. For real use separate the roles.

The same order as every ZANGAR database, validated by the Migrations workflow: bootstrap the runtime role
(`infrastructure/scripts/beauty-bootstrap-role.sql` with `app=ai_tower_app`), migrate as `ai_tower_migrator`, then
apply `services/ai-tower/src/main/resources/ops/runtime-grants.sql` and check it with `check-runtime-grants.sql`.
Run the service as `ai_tower_app`: it cannot change or delete the audit log.
