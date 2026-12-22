# Control — внешние блокеры

Актуально на 2026-12-21 (main b9164dc). Источники: NEXT_TASK.md, docs/control/CONTROL_IMPLEMENTATION_MATRIX.md §3, §6.

| № | Блокер | Влияет на | Статус / что нужно |
|---|---|---|---|
| B1 | `main` не защищён рулсетом, `ci-gate` не принудителен (нет прав на ruleset в этой среде) | Merge экранов | Владелец импортирует `.github/rulesets/main.json` |
| B2 | Maven Central отдаёт 429 раннерам GitHub | Backend CI Home Services | Решение владельца по зеркалу зависимостей |
| B3 | Нет тонкой матрицы ролей (суперадмин/поддержка/финансы) в Keycloak realm и backend: один доступ `control` | Слоты 102–108, RBAC всех экранов | Нужна модель ролей (решение владельца/ADR) |
| B4 | Конфигурация confidential client `zangar-control-web` для web-входа | Слот 001 на DEV | Owner-gated инфраструктура |
| B5 | Внешние интеграции (SMS/почта-рассылки, платёжный провайдер, карты зон) | Слоты 087, 099–101, 115 | Sandbox/DEV mock допустим, не выдавать за Production |
| B6 | Gradle dependency verification не сгенерирован (тот же 429) | Supply chain gate | CI-job или сеть без throttling |
| B7 | Android-эмулятор/APK и DEV-capture только через GitHub Actions | DEV-проверка | Локально недоступно; использовать `dev-app-login-capture.yml` |
| B8 | Локально Gradle-дистрибутив не скачивается — JVM-проверки только в CI | Backend тесты | Верифицировать в CI Home Services |
| B9 | Пакет референсов: 102 PNG на 117 слотов; для части слотов PNG нет | Слоты «нет PNG» | Запросить у владельца или собирать по канону |
| B10 | Ошибки соответствия референсов в CONTROL_AUDIT.csv (008→ref-068 на деле Центр событий; ref-060 — food-delivery) | Слоты 006–008 | Решено выше как запись; запросить у владельца подтверждение каноничного варианта 007 |
