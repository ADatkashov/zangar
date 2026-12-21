# Control — критерии завершения экрана

Экран получает DEV_VERIFIED только при выполнении всех пунктов с доказательствами; PRODUCTION_READY не выставляется без проверки Production-требований (owner-gated). Основа: AGENTS.md (design conformance, OTP, DEV capture), CONSTITUTION.md.

1. Референс открыт и разобран (список элементов); расхождения записаны с severity до правки кода.
2. Снимок «до» и «после» через `apps/zangar_control/test/support/shot.dart` или `dev-app-login-capture.yml`; минимум два раунда сравнения reference ↔ снимок, дельта-таблица.
3. Только реальные данные backend; если поля нет в API — честное отсутствие и запись в BLOCKERS/матрицу, никаких выдуманных цифр и мёртвых кнопок.
4. Backend: серверная проверка полномочий (`@PreAuthorize`, не только скрытие кнопок), пагинация/поиск/фильтры на сервере, валидация, транзакции, идемпотентность финансовых операций, Flyway (проверить свободный номер), OpenAPI.
5. Аудит критических действий: инициатор, время, причина, результат; без секретов и лишних ПДн.
6. Loading / Empty / Error+Retry / offline; RU/KK/EN; Light/Dark; адаптивность; доступность.
7. Тесты: backend unit+integration, RBAC (403 без роли), негативные кейсы, Flutter unit/widget/golden; `flutter analyze` чисто.
8. PR на экран, CI зелёный на актуальном head, замечания CodeRabbit разобраны; merge только по AGENTS.md (squash, без обхода защиты).
9. Проверка на DEV через существующий workflow (`dev-app-login-capture.yml`, роль `control`), без печати/хранения DEV_TEST_LOGIN_CODE.
10. Матрица, CURRENT_SCREEN, COMPLETED_SCREENS и NEXT_TASK обновлены; регрессии Client/Business/Pro не затронуты.

Правила референсов (AGENTS.md): первый вариант побеждает; правила безопасности и ADR выше картинки; каждое сохранённое отклонение записывается с причиной (напр. e-mail/пароль на экране входа — mock, продакшн-вход Keycloak по ADR-009).
