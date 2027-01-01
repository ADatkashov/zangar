# DEV: здоровье, покрытие и дежурство

Home Services, Beauty и Feature Flags на DEV (Render Free + Neon Free). Проверено ZANGAR-SRE 2027-01-01.

## Что видно

| | Home Services | Beauty | Feature Flags |
|---|---|---|---|
| Readiness (с БД) | 200 | 200 | 200 |
| `/actuator/prometheus` без токена | 401 | 401 | 401 |
| Логи приложения | Render, ECS JSON с correlation id | то же | то же |
| Ошибки в логах с 31.12 18:00 UTC | нет | нет | нет |
| Request-логи и HTTP-метрики Render | нет (пусто на этом тарифе) | нет | нет |
| Память и CPU | метрики Render | то же | то же |
| Метрики приложения (Prometheus) | не собираются | не собираются | не собираются |
| Алерты | только `dev-reliability.yml` раз в сутки | то же | то же |
| Трассы, центральные логи | нет | нет | нет |

Правила Prometheus (`infrastructure/observability`, `monitoring/alerts.yml` сервисов) на DEV не работают: нет хоста,
который собирал бы метрики. Доля 5xx, латентность, пулы и partition-метрики на DEV сейчас не измеряются.

## Замечания по DEV

- Сервисы засыпают. Первый ответ readiness после простоя занимает 30–120 с, это не отказ.
- Первая проверка БД после пробуждения Feature Flags и Beauty длится 10–13 с (предупреждение `HealthEndpointSupport`).
- Beauty при каждом старте писал `feature flag evaluation unavailable … HttpConnectTimeoutException`: на TLS-соединение
  давалась 1 секунда, фоновое пробуждение Feature Flags сдавалось раньше, чем соединялось. Ограничение теперь равно
  таймауту запроса. Эффект на DEV подтверждается логами после выкладки.
- Home после сотого URI переставал заводить `http.server.requests` (предупреждение `maximum number of 'uri' tags`), то
  есть не измерял остальные маршруты и их 5xx. Лимит поднят до 1000 в Home и Beauty.

## Runbook: `dev-reliability.yml` упал или пришло `ZANGAR DEV check failed`

1. Открыть сводку запуска: какой сервис и что именно (первый запрос, тёплые запросы, сертификат).
2. Запустить workflow ещё раз. Прошёл со второго раза: был холодный старт дольше 240 с, посмотреть логи запуска.
3. Не отвечает readiness: события и логи сервиса в Render (сбой деплоя, OOM при лимите 512 МБ), затем Neon (compute,
   лимиты). Liveness отвечает, а readiness нет: проблема в БД.
4. Недавний деплой: откатить тот же сервис в режиме `rollback` (`home-services-deploy.yml`, `beauty-deploy.yml`,
   `feature-flags-deploy.yml`).
5. `identity` не отвечает: `platform/identity/docs/runbooks.md#identitydown--identityrestarts`.
6. Сертификат: `docs/engineering/observability/RUNBOOKS.md#certificateexpiring`.

Beauty отвечает, но раздел выключен: проверить Feature Flags (спит или недоступен, Beauty закрывается при сомнении).

## Дежурство в Telegram

Решение владельца 2026-12-31: алерты в Telegram, дежурный — владелец.

| Источник | Что приходит | Что нужно, чтобы заработало |
|---|---|---|
| `dev-reliability.yml` | сбой ежедневной внешней проверки DEV | секреты репозитория `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |
| Alertmanager (`alertmanager.telegram.yml`) | `critical` и `warning`; `info` не отправляется | хост мониторинга и токен с chat id в Lockbox |

Каждое правило несёт ссылку на раздел runbook, она приходит в сообщении.

## Подключить Telegram (владелец, бесплатно)

Токен и chat id не присылать в чат, не класть в Git и не вставлять в issue или PR.

1. В Telegram открыть `@BotFather`, отправить `/newbot`, задать имя и username. BotFather выдаст токен.
2. Открыть своего нового бота и нажать Start (написать ему любое сообщение): первым бот писать не может.
3. На своём устройстве открыть `https://api.telegram.org/bot<токен>/getUpdates` и взять число `message.chat.id`. Адрес
   содержит токен: открывать в приватном окне, не пересылать.
4. GitHub, репозиторий `zangar`: Settings → Secrets and variables → Actions → New repository secret. Завести
   `TELEGRAM_BOT_TOKEN` (токен) и `TELEGRAM_CHAT_ID` (число).
5. Actions → DEV Reliability Check → Run workflow, ветка `main`, отметить `test_message`. В Telegram должно прийти
   `ZANGAR DEV: test message, alert delivery works`. Красный запуск: секретов нет, они неверны или не нажат Start.

После этого ежедневная проверка DEV пишет в Telegram о сбое. Она идёт раз в сутки, поэтому отказ может быть замечен с
задержкой до суток. Отозвать токен: `@BotFather`, `/revoke`.

## Что остаётся за владельцем

1. Подключить Telegram по шагам выше.
2. Решения до PROD: вариант и бюджет мониторинга, privacy review мобильной диагностики, readiness или liveness в health
   check Render, RPO/RTO и внешние копии, SLA.

Платный хост мониторинга до PROD не заводится (решение владельца 2027-01-01, передано ZANGAR-ORCHESTRATOR). Поэтому
алертов по метрикам, центральных логов и трасс на DEV не будет; Alertmanager включается вместе с хостом.
