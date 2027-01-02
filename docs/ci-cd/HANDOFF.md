> Исторический документ: всё перечисленное влито в main через #1039. Актуальное состояние: `IMPLEMENTATION_STATUS.md`.

# Передача работ по CI/CD новому главному агенту

Состояние на 2026-12-29, около 19:25 UTC. Прежняя сессия `session_01Kye4p8NKkwvrHNJgHryqZD`
остановила разработку по указанию владельца. Ничего не удалено.

## 1. Что в ветке `claude/ecstatic-gates-n9l4ga` (PR #1038, draft, не слит)

| Коммит | Содержимое |
|---|---|
| `c209c6bd` | `docs/ci-cd/MASTER_PLAN.md`: карта владения файлами |
| `51231186` | Required CI Gate V2: `.github/workflows/ci-gate.yml`, `scripts/required_ci_workflows.py`, тесты; polling-job `ci-gate` удалён из `architecture.yml` |
| `b59f7b4d` | iOS: два приложения на один macOS runner |
| `e6a7cf79` | iOS: восстановление runner для своих PR, Xcode 26.6, ограниченный retry симулятора, `docs/ci-cd/IOS_RELIABILITY.md` |
| следующий | этот отчёт и patch-файлы |

Тесты на `e6a7cf79`: `python -m unittest discover -s tests` = 230, OK. `validate_registry`,
`hardcode_quality`, `architecture_quality`, `layering_quality`, `complexity_quality` прошли.

**На GitHub не проверено:** новый gate (`workflow_run` и расписание начинают работать только
после merge, поэтому на самом #1038 статуса `ci-gate` нет), длительность и расход диска iOS с двумя
приложениями, путь Xcode 26.6, повторный запуск с `GITHUB_TOKEN` и его события.

Проверить #1038 перед merge:
`python3 scripts/required_ci_workflows.py --repo ADatkashov/zangar --pr 1038 --dry-run`

## 2. Остальные потоки: patch-файлы в `docs/ci-cd/handoff/`

Не интегрированы и не проверены на GitHub. База: `e6a7cf79`. Применять: `git am --3way <file>`
в порядке c, d, e, f, g (все пять накладываются без конфликтов).

| Файл | Поток | Тесты отдельно | Готовность |
|---|---|---|---|
| `stream-c.patch` | классификация ошибок, auto-recovery, flaky, метрики, baseline, стоимость | 284, один сбой `test_android_signing` при параллельном прогоне; отдельно 13/13 OK | завершён |
| `stream-d.patch` | граф зависимостей, пропущенные path filters, concurrency, кеши | 220, OK | завершён |
| `stream-e.patch` | secret scan по событию, workflow policy, release manifest, `SECURITY_MODEL.md` | 233, OK (6 skipped) | остановлен, считать неоконченным |
| `stream-f.patch` | `scripts/ci/migrations.py`, `migrations.yml` | 206, OK (своих тестов нет) | неокончен (commit `wip`, нет тестов и документации) |
| `stream-g.patch` | отчёт по PR, ephemeral runners, GitLab readiness, runbook | 233, OK | остановлен, считать неоконченным |

**Все вместе: 339 тестов, 2 failures и 2 errors.** Что исправить при интеграции:
1. `tests/test_ci_graph.py` импортирует `pull_request_filter`; в Gate V2 это `event_filter(workflow, "pull_request")`.
2. Тест паритета gitleaks (G) читает версию из `secret-scan.yml`, а поток E её перенёс.
3. Workflow policy (E) отклоняет `ci-gate.yml`: `statuses: write` на уровне workflow (перенести в job)
   и `pull_request_target`. Решено: триггер убран, потому что правило безопасности из #1035 его запрещает; статус
   появляется после первого завершившегося workflow, а до этого слияние закрыто отсутствием статуса.
4. `migrations.yml` называется `Migrations`, а в списке `ci-gate.yml` стоит `Flyway migrations`.

Android: коммитов нет (см. раздел 4).

## 3. Открытые PR

| PR | Head | Gate V2 (dry run) | Что нужно |
|---|---|---|---|
| #1038 (этот) | см. PR | ждёт `ios.yml` | дождаться, проверить, решить о merge |
| #1037 quality platform | `81335730` | не проверялся | новые workflows `api-contract.yml`, `quality-nightly.yml`: добавить PR-имена в `ci-gate.yml`; `scripts/quality/{gate,flaky}.py` пересекаются с потоком C |
| #1036 Client | `3be01576` | ждёт `ios.yml` | своих падений нет |
| #1035 Security | `9311148f` | failure: `control-app` (2 попытки), iOS идёт | падение эмулятора |
| #1034 Marketing | `dae1e815` | ждёт `ios.yml` | своих падений нет |
| #1033 Design system | `b8456fe5` | error: iOS runner не назначен | конфликт с main в `apps/zangar_pro/lib/app.dart` (владельцу PR) |
| #1031 Database | `45ccfae7` | ждёт `architecture`, `ios` | своих падений на момент проверки нет |

Чтобы PR получили новый `ios.yml`, после merge #1038 каждой ветке нужен новый push или обновление из
main: re-run старого запуска использует старый workflow. Старый красный job `ci-gate` внутри
`architecture.yml` на прежних коммитах новый gate не учитывает.
Сообщения ответственным сессиям **не отправлялись**.

## 4. Обнаруженные проблемы

- **`main` не защищён** (`protected: false`, rulesets пусты). `.github/rulesets/main.json` не импортирован; это делает владелец.
- **Android, причина не доказана.** Эмулятор 37.3.10.0, `-gpu swiftshader -feature -Vulkan`: приложение
  стартует, после включения ночной темы примерно через 24 с `error: closed`, затем
  `device not found` (jobs 162687492984, 162711860286). Похоже на смерть процесса эмулятора; это гипотеза.
  Перезапуск того же коммита main прошёл (run 52575920207, attempt 2). Локально KVM нет, опыты на TCG
  выводов не дали. Следующие шаги: сравнить версии эмулятора в зелёных и красных запусках, сохранять лог
  эмулятора и crash dump, проверить фиксацию `emulator-build`.
- **macOS:** все 26 упавших запусков `ios.yml` с 2026-12-08 это не назначенные runners.
- **`main` `iOS build` (run 52575920055):** после двух попыток красный, идёт третья; потеря runners.
- **`ci-gate` (старый):** 68 из 158 красных были на коммитах, где позже всё прошло; 15 таймаутов.
- **Beauty Deploy** (run 52580830327): smoke `GET /api/v1/public/categories` = 403. Сообщено другой сессией, не проверено. Ответственный: Beauty.
- Поток C: flaky в Home Services: `SpecialistInviteApiTest.inviteAcceptAutoLinksByVerifiedPhoneAndIsIdempotent`, `RealtimeApiTest.aNewOrderReachesExactlyItsParties`.
- Поток D: в `control-app.yml` не хватает путей `services/home-services/gradlew`, `services/home-services/gradle/wrapper/**`,
  `services/feature-flags/api/openapi.yaml`, `docs/control/captures/ctrl-access-denied-light.png`; в `ios.yml` не хватает feature-flags contract.
- Recovery-job iOS может спать до 3 часов и занимать слот concurrency.

## 5. Незавершено

Android reliability целиком; интеграция и проверка потоков C–G; тесты и документация Flyway-потока;
документы `CURRENT_STATE`, `ARCHITECTURE`, `WORKFLOW_REGISTRY`, `IMPLEMENTATION_STATUS`, `QUALITY_GATES`;
сравнение «до/после»; обновление `NEXT_TASK.md`; передача функциональных ошибок владельцам PR.

## 6. Рекомендуемый порядок

1. Довести #1038 до merge (пока не слит, gate остаётся старым).
2. Убедиться, что `ci-gate` появляется на открытых PR; до этого не делать его обязательным в ruleset.
3. Android: исправление отдельным PR.
4. Интегрировать C и D, затем E, G, F.

Расходы: платных ресурсов не создавалось. PROD не менялся.
Действия с CI этой сессии: один re-run упавших jobs на main (run 52575920207).
