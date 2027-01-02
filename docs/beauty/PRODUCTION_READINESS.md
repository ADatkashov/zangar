# Beauty: готовность к эксплуатации

Этапы, приоритеты и ответственные: [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md).

Срез: 2026-12-29, main `7ebecaf`. Только чтение: репозиторий, GitHub REST (запуски, логи) и публичные GET на DEV. Render, Neon и Keycloak напрямую не проверялись, поэтому ручные изменения в их консолях здесь не видны.

Статусы: READY (есть и подтверждено), REUSABLE (есть общий механизм, Beauty ещё не подключён или не проверен), NEEDS_EXTENSION (есть частично), NOT_IMPLEMENTED, BLOCKED (нельзя продвинуться без внешнего шага).

Кто может сделать: **А** агент самостоятельно (код, CI, `terraform plan`, merge после зелёного CI); **В** нужно разрешение владельца (`terraform apply`, платные ресурсы, необратимые PROD-операции, юридические решения).

## 1. Фактическое состояние DEV

| Что | Факт | Подтверждение |
|---|---|---|
| Сервис | `zangar-dev-beauty`, Render free, https://zangar-dev-beauty.onrender.com | apply 52285563842 (1 added) |
| БД | отдельный Neon-проект, `zangar_beauty`, runtime-роль `beauty_app` | apply 52284504609; Beauty DB 52285710892 |
| Миграции | V1..V12, повторный прогон no-op, права проверены | 52285710892. На `7ebecaf` новых миграций относительно `31b943b9` нет |
| Образ | `sha256:75dc4b5fad87bd0db522d83662c6db74c2e8f4d01ec0f0d9c6e40103d1976de1`, коммит `31b943b9` | deploy 52286085377; образ 52284059189 |
| Повторный deploy | тот же образ, с настройками identity | 52355043597 (2026-12-28 18:13 UTC) |
| `KC_BASE_URL`, `KC_REALM`, `KC_ROLE_CLIENT_ID/SECRET`, `KC_PRO_ROLE_ID`, `KC_EDGE_SECRET` | **установлены**, client_credentials проверен | 52355043597 |
| `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` | **workflow не устанавливал** (`bootstrap=skip`); значение на сервисе напрямую не читалось | 52355043597, warning в логе |
| Push | выключен, Firebase credentials на сервисе нет | 52286085377 |
| `FEATURE_FLAGS_URL` | не задаётся ни одним workflow или Terraform | поиск по репозиторию |
| Feature-flags | не развёрнут: нет БД, сервиса, DB/deploy workflow; scope guard Terraform его не допускает | `terraform_dev_scope.py`, `environments/dev` |
| Smoke | внутри deploy и identity-env прошли; отдельный `beauty-dev-smoke.yml` не запускался (0 запусков) | GitHub API |
| Live GET 2026-12-29 | readiness и liveness UP; categories 200 (8 категорий); salons 200, `total: 0` | curl |
| Холодный старт | первый `/actuator/health` без ответа за 90 с, следующий readiness 200 за 31,7 с, дальше около 1 с | curl, один замер |

**Закрыт ли `/api/v1/partner/**`: нет, флагом не закрыт.** Gate ADR-023 появился в `3be3c0c`, а развёрнут образ `31b943b9`, где пакета `featureflags` нет. Действуют только JWT и привязка к салону.

**Ловушка следующего deploy:** образ с main (например, `sha256:cbddce6c8af5b4ee8439545e87c6ca15e5d047e19cef7f040003f9adbb9adc5f` из `7ebecaf`, run 52482294949) без `FEATURE_FLAGS_URL` ответит `403 feature_disabled` на весь кабинет салона, включая Business. Порядок: feature-flags, затем переменная, затем Beauty. Переменную тоже нечем установить: нужен workflow. Дополнительно: таймаут вызова флага 1 с на соединение и 3 с на запрос, поэтому спящий free-инстанс feature-flags даст 403, пока не проснётся.

**Цепочка, блокирующая signed-in проверку:** салонов нет; регистрирует салон оператор Control с `CATALOG_WRITE`; без bootstrap все Control-вызовы кроме `/me` дают 403; UI Beauty в Control нет.

### CI на `7ebecaf`
Успешно: Beauty (52482295066), Beauty Image (52482294949), Beauty Ops (52482294962), Architecture Gate (52482294940), Secret Scan, Home Services Image, пакеты Chat/Push/Realtime.
Повторная проверка check-runs `7ebecaf` в конце того же дня анализа: 22 success, 1 skipped, незавершённых нет.

### Защита main
`.github/rulesets/main.json` требует 5 проверок, но API вернул: rulesets `[]`, rules для main `[]`, `protected: false`. По видимости этой интеграции ruleset **не применён**. Владельцу проверить в Settings; до этого required checks соблюдаются только дисциплиной агентов.

## 2. Чек-лист по областям

| Область | Статус | Подтверждение | Что сделать | Кто |
|---|---|---|---|---|
| CI Beauty (тесты, контейнер, Trivy) | READY | `beauty.yml`, 52482295066 | — | — |
| Подписанный образ по digest, SBOM, provenance | READY | `beauty-image.yml`, 52482294949 | базовые образы в Dockerfile не закреплены по digest, хотя комментарий workflow это заявляет; закрепить | А |
| Deploy DEV | NEEDS_EXTENSION | 52286085377 | управление `FEATURE_FLAGS_URL`; не выкатывать main до feature-flags | А (код); запуск DEV по подтверждению владельца, как прежде |
| Smoke | NEEDS_EXTENSION | `beauty-smoke.sh` | добавить проверку gate, `/v3/api-docs`, signed-in сценарий; запустить отдельный workflow | А |
| БД: миграции и роли | READY (DEV) | 52285710892, Beauty Ops | — | — |
| БД: TEST/STAGE/PROD | NOT_IMPLEMENTED | только `environments/dev` | отдельные директории и state | А код, В apply |
| Пересечение с PR #1021 | NEEDS_EXTENSION | PR добавляет Beauty `V13` (партиционирование), DR drill, `services/beauty/monitoring/alerts.yml` | номер V13 занят; не создавать параллельные миграции, DR и алерты | А, согласовать с владельцем ветки |
| Бэкапы | NOT_IMPLEMENTED | Neon PITR в Terraform 6 ч (`history_retention_seconds=21600`); расписания дампов нет | ночной зашифрованный `pg_dump` вне Neon | А код, В хранилище и ключи |
| DR и восстановление | NEEDS_EXTENSION | `scripts/reliability/restore.sh`, синтетика (run 52140820798); RPO 24 ч / RTO 4 ч только предложены; production-снимок не восстанавливался | утвердить RPO/RTO, drill на копии Beauty | А drill, В цели |
| Identity: JWT, audience, azp | READY | `SecurityConfig`, smoke 401 | — | — |
| Роль `pro` по приглашению | NEEDS_EXTENSION | KC_* установлены 52355043597; живого приглашения не было | signed-in проверка | А после салона |
| Bootstrap оператора Control | BLOCKED | `bootstrap=skip` | задать subject на Home Services и запустить `copy-from-home-services`, либо иначе | В называет оператора, А запускает |
| PROD identity | BLOCKED | `ProductionConfigGuard` запрещает DEV realm; PROD realm и SMS-провайдера нет | решение и ресурсы | В |
| Секреты | NEEDS_EXTENSION | пароль БД только в Render, маскирование, gitleaks | нет ротации `KC_ROLE_CLIENT_SECRET` и edge-секрета; общий admin edge secret скопирован в Beauty; пароли ролей Neon в Terraform state | А процедуры, В ротация PROD |
| Feature flags | BLOCKED | код и тесты есть, не развёрнут | расширить scope guard и Terraform, добавить DB/deploy workflow, plan | А до plan; apply В |
| Метрики и дашборды | REUSABLE | `infrastructure/observability` (job `beauty`, 16 дашбордов), локально/CI | targets и токен `metrics-reader` для DEV не заведены; текущий образ старше #1011; хостинга стека нет | А конфиг, В хостинг |
| Алерты и on-call | NOT_IMPLEMENTED для DEV | `alerts.yml`, получатель по умолчанию ничего не отправляет | канал уведомлений, synthetic probe | В канал, А probe |
| Логи | NEEDS_EXTENSION | ECS JSON, correlation id | нет централизованного хранения и retention; redaction из #1011 не развёрнут | А, В если платно |
| SLO | NOT_IMPLEMENTED (только предложение) | `docs/engineering/observability/SLO.md`: 99,9%, p95<1 с | не измеряется; на free со сном не выполняется после простоя | В утверждает |
| Безопасность: лимиты запросов | NOT_IMPLEMENTED | в Beauty есть только лимит кодов приглашения | rate limit публичных GET и записи бронирования | А |
| Безопасность: API docs | NEEDS_EXTENSION | `ZANGAR_API_DOCS_PUBLIC` по умолчанию true; guard только для профиля `prod` | проверить DEV, отключить вне DEV | А |
| Безопасность: admin-клиент | NEEDS_EXTENSION | PROGRESS: в локальном тесте `zangar-api-admin` смог назначить роль `control` | исправить и проверить на DEV | А код, realm apply по разрешению |
| Безопасность: независимый review / pentest | NOT_IMPLEMENTED | доказательств для Beauty не найдено | threat model, tenant isolation review | А; внешний pentest В |
| Приватность: видимость клиента салону | BLOCKED | открытое решение в IMPLEMENTATION_PLAN | решить имя и маскированный телефон | В |
| Приватность: удаление аккаунта и блокировки | NOT_IMPLEMENTED | не доходят из Home Services до Beauty | контракт удаления/анонимизации | А дизайн, В сроки хранения |
| Нагрузка | NOT_IMPLEMENTED для Beauty | LOAD_TEST_RESULTS только Home Services (там пул из 5 соединений был узким местом) | сценарии slots/booking на изолированном стенде; у Beauty тоже `DB_POOL_SIZE=5` | А |
| Масштабирование | NOT_IMPLEMENTED | 1 инстанс, 0,25 CU, per-salon advisory lock | измерить, затем тариф/инстансы | В |
| Free-лимиты и стоимость | NEEDS_EXTENSION | plan=free принудительно, paid-check в plan | нет учёта часов Render (все free-сервисы делят квоту) и compute/storage Neon; квоты провайдеров здесь не проверялись | А мониторинг, В платный тариф |
| Фото (R2/S3) | NOT_IMPLEMENTED на DEV | `ZANGAR_PHOTOS_PROVIDER` по умолчанию `none`; workflows его не задают | bucket и ключи | В |
| Push | BLOCKED на DEV | нет Firebase env | credentials; затем проверка на устройстве | В |
| Mobile: Business | NEEDS_EXTENSION | APK получает `ZANGAR_BEAUTY_URL` из `.github/dev.env`; Beauty-кабинет не проверен на устройстве и DEV | signed-in capture; в `dev-login-capture.py` нет сценариев Beauty | А |
| Mobile: Client, Pro, Control | NOT_IMPLEMENTED | UI Beauty отсутствует или только каркас | этапы 5, 7, 8 плана | А |
| Mobile release | BLOCKED | `android-release.yml` только вручную и требует ключ владельца; iOS TestFlight берёт `vars.BEAUTY_URL` (значение переменной не читалось), а не `dev.env` | ключи, аккаунты сторов, проверить переменную | В, переменную А/В |
| Runbooks | NOT_IMPLEMENTED для Beauty | общие в `docs/engineering/observability/RUNBOOKS.md` | deploy/rollback, «кабинет 403», зависший pro-role, восстановление БД, двойная бронь | А |
| Rollback | NEEDS_EXTENSION | `beauty-deploy.yml mode=rollback` | не испытан; развёрнут пока один digest; после выката main цель отката `75dc4b5` (схема та же V12, но кабинет снова без gate) | А drill на DEV |
| Kill switch | NEEDS_EXTENSION | флаг закрывает только partner API | public, consumer booking, pro и control не выключаются; решить, нужно ли | А |

## 3. Открытые юридические вопросы (Казахстан)

Это вопросы для юриста, а не выводы о соответствии.

1. Распространяется ли требование о локализации хранения персональных данных по Закону РК «О персональных данных и их защите» на ZANGAR? Сейчас Render `frankfurt`, Neon `aws-eu-central-1`, то есть вне Казахстана.
2. Условия трансграничной передачи (ЕС, Firebase, объектное хранилище) и нужное согласие.
3. Какие согласия и тексты политики нужны клиенту и специалисту; что салон вправе видеть о клиенте.
4. Сроки хранения записей, отзывов, аудита, бэкапов; порядок удаления.
5. Могут ли записи на косметологические услуги раскрывать сведения о здоровье и требует ли это особого режима.
6. Обязанности при инциденте (уведомление, сроки) и назначение ответственного лица.
7. Фото в портфолио с изображениями клиентов: основание и отзыв согласия.
8. Прямые платежи салону: требования к чекам и роль платформы.

## 4. Ворота

### G1. Signed-in проверка на DEV
- [x] сервис, БД V12, образ, public smoke
- [x] `KC_*` на сервисе
- [ ] bootstrap-оператор Control (В называет, А запускает)
- [ ] синтетический салон, услуги, специалист, расписание (А)
- [ ] Business APK с зелёного main и capture кабинета (А)
- [ ] приглашение, роль `pro`, запись, переходы, прямая оплата через API/приложения (А)
- [ ] решено: проверять на текущем образе или сначала развернуть feature-flags; main-образ без него не выкатывать
- [ ] переключение `beauty.partner_cabinet` из Control после развёртывания feature-flags (apply: В)

### G2. MVP-пилот (реальные салоны, ограниченный круг)
Всё из G1, плюс:
- [ ] UI Client, Business, Pro, Control для основного сценария, проверка на физических устройствах
- [ ] решения по приватности и юридические вопросы 1-4 закрыты до ввода реальных данных; DEV realm и синтетические телефоны не годятся для реальных людей
- [ ] PROD identity и SMS (В)
- [ ] отдельное окружение пилота (В)
- [ ] бэкап вне Neon и один проверенный restore
- [ ] внешний probe и канал алертов
- [ ] rate limit, исправление admin-клиента
- [ ] runbooks и испытанный rollback
- [ ] принято решение о холодном старте: платный always-on или явное ограничение пилота (В)

### G3. Production Ready
Всё из G2, плюс:
- [ ] ruleset применён и проверен на GitHub; environment approvals подтверждены
- [ ] TEST/STAGE и PROD через Terraform, профиль `prod` проходит guard
- [ ] утверждены SLO, RPO/RTO; 30 дней измерений; квартальный restore drill
- [ ] нагрузочный тест Beauty с порогами
- [ ] независимый security review, ротация секретов
- [ ] удаление аккаунта и retention реализованы
- [ ] подписанные сборки в сторах (В)

### G4. Масштабирование
Запускать по измерениям, а не заранее:
- [ ] ёмкость пула и compute, несколько инстансов (проверить фоновые retry/push воркеры на дубли)
- [ ] платные тарифы и бюджет с алертами (В)
- [ ] партиционирование и маршрутизация: согласовать с PR #1021
- [ ] per-city rollout через флаги, мультирегион и локализация данных по итогам юристов

## 5. Ближайший порядок действий
1. Владельцу проверить, применён ли ruleset для main.
2. А: PR на Terraform, scope guard и workflows feature-flags плюс управление `FEATURE_FLAGS_URL`; `terraform plan`.
3. В: одобрить apply; назвать bootstrap-оператора.
4. А: развернуть feature-flags, задать URL, развернуть Beauty по digest, smoke.
5. А: signed-in проверка G1.
