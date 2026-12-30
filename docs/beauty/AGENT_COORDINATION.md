# Beauty: координация агентов

Срез: 2026-12-29 (UTC), `main` `7ebecaf`. Зоны «других агентов» выведены из открытых PR, веток и `NEXT_TASK.md`; активен ли конкретный агент сейчас, по репозиторию не определить.

## Открытая и недавняя работа

| Поток | Состояние | Зона | Пересечение с Beauty |
|---|---|---|---|
| PR #1021 `claude/zealous-davinci-dkx1ic` (draft) | открыт, конфликтов с `main` нет | ADR-024, `platform/db-routing`, партиционирование HS V86 и **Beauty V13**, DR drill, grants, `application*.yml` | **высокое**: номера миграций, `ops/*.sql`, fix F1, `monitoring/alerts.yml` |
| PR #1012 `mobile/verify-recovery` | открыт | DEV-проверки Client на Android | низкое (`scripts/dev-login-capture.py`) |
| `claude/sharp-clarke-k89wl2` | PR #1016-#1018, #1020 слиты | Client Design V2, Beauty backend и кабинет Business | поток Beauty: перед работой проверить, не продолжается ли он |
| `feat/feature-flags-platform` | слит (#1019) | feature-flags | развёртывание не сделано |
| `feat/observability` | слит (#1011) | метрики, `packages/zangar_observability` | конфиг Beauty и точки входа приложений |
| `claude/magical-ritchie-yxrgb6` | слит | realtime и чат HS | образец для Beauty |
| `claude/eager-davinci-oic9rp` | слит | Client Home, Home CMS | общая оболочка Client |

## Зоны владения для реализации

| Агент | Пишет | Не трогает без согласования |
|---|---|---|
| Backend-Beauty | `services/beauty/**` | `ops/*.sql`, `application*.yml`, миграции до слияния #1021 |
| Database (владелец #1021) | `platform/db-routing`, ADR-024, партиции, `table-ownership.yaml` | бизнес-логику доменов |
| Platform/Identity | `platform/identity/**`, `services/feature-flags/**`, удаление аккаунта и блокировки в HS | - |
| Infra | `infrastructure/**`, `.github/workflows/**` | apply без разрешения владельца |
| Apps-shared | `packages/**` | - |
| Client / Business / Pro / Control | своё приложение | чужие приложения и `packages/**` без Apps-shared |
| Backend-Home | `services/home-services/**` | только по задачам M10, M8 (если нужен BFF-контракт) |
| QA | DEV-сценарии, захваты, `scripts/dev-login-capture.py` | открытый PR #1012 |

## Точки конфликтов

1. Flyway: V13 Beauty и V86 HS заняты #1021.
2. `ContractDriftTest` (`hasSize(103)`) и `openapi.yaml`: менять только одним PR за раз.
3. `services/beauty/api/openapi.yaml` запускает CI Business и iOS.
4. Файлы выше лимита не могут расти: `control_shell.dart`, `catalog_tab.dart`, `http_backend.dart`, `order_sheets.dart`, `checkout_controller.dart`, `addresses_screen.dart`, `profile_screen.dart` - сначала выделять модуль.
5. `NEXT_TASK.md`: #1021 добавляет раздел в начало файла; раздел этого анализа вставлен ниже, чтобы не конфликтовать.
6. ADR: следующий номер 025.

## Постоянные идентификаторы

Интеграция Beauty: **ZANGAR-BEAUTY**, состояние в [AGENT_STATE_ZANGAR-BEAUTY.md](AGENT_STATE_ZANGAR-BEAUTY.md). Идентификаторы других агентов назначает владелец; этот файл их не меняет.

## Протокол

1. Перед этапом: `git fetch`, список открытых PR, свежий `main`, `NEXT_TASK.md`.
2. Отдельная ветка и `git worktree` на этап; один этап - один PR.
3. Изменение общего файла отмечается в описании PR.
4. Чужие изменения не откатываются; конфликт разрешается против того, что слито первым.
5. `main` сейчас не защищён (API: `protected: false`), поэтому агент сам проверяет все checks перед merge.

## Как выполнен этот анализ

Ветка `claude/intelligent-tesla-eo9orz` в отдельном worktree. Четыре субагента с разными зонами только читали репозиторий: backend и БД; приложения и дизайн; платформа; инфраструктура. Изменены только `docs/beauty/**` и раздел в `NEXT_TASK.md`.
