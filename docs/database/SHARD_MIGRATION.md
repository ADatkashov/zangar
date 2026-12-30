# Миграции схем и перенос города

## Схемы: `MigrationOrchestrator`
| Цель | Локации | История |
|---|---|---|
| platform | `zangar-routing/db/migration/platform` | `flyway_history_platform` |
| шард домена | `zangar-routing/db/migration/shared-infrastructure`, затем локация домена | `flyway_history_shared`, `flyway_history_<domain>` |

- Номера версий не должны повторяться между локациями внутри одного каталога `db/migration` (это проверяет
  `scripts/architecture_quality.py`), даже при раздельных историях: platform — `V1`, `V3`, `V4` и `V6`, shared — `V2` и `V5`. Для `platform_db` оркестратор запускает только миграционная задача
  `services/feature-flags`.
- Локации доменов задаёт конфигурация (`home`, `beauty`). Шард помечается владельцем в `zr_database_identity`;
  локация другого домена к нему не применяется. Одна база не может быть объявлена для двух доменов.
- `dryRun`: проверка владения, validate, список pending. Это не пробное выполнение SQL.
- `migrate`: сначала preflight всех целей, затем применение по одной под advisory lock; первый сбой
  останавливает запуск, остальные получают `SKIPPED`. Уже применённое не откатывается (только forward,
  expand-contract).
- `baselineOnMigrate` включён, чтобы две истории жили в одной схеме: не направляйте оркестратор на базу с чужой
  схемой. Собственные миграции Home Services и Beauty через него не запускались.

## Перенос города: `CityMigrator`
Порядок действий, что переносится, продолжение после сбоя, возврат и ограничения: [CITY_MOVE_RUNBOOK.md](CITY_MOVE_RUNBOOK.md).

**Это не перенос без простоя**: с момента fence до переключения записи города отклоняются. Данные источника не
удаляются. Вход — `TablePlan` домена; в сервисах он читается из `city_move_catalog()` шарда.
