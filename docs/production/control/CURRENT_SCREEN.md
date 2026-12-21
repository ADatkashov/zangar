# Control — текущий экран

**001 Вход** (P0). Референс `design/home-services/control/candidates/ref-034.png`. Маршрут: корневой экран до входа. API: `GET /control/session`, `GET /oauth2/authorization/control`, `POST /logout` (Keycloak OIDC, роль `control` + audience `zangar-control-api`). Код: `apps/zangar_control/lib/ui/sign_in_screen.dart`.

## Сделано (2026-12-21, локально, ветка claude/bold-goodall-jl4asw)
Разбор референса и дельта-таблица:

| Sev | Расхождение (reference ↔ «до») | Итог |
|---|---|---|
| major | нет подзаголовка «Операционная панель платформы» и разделителя в шапке | исправлено (RU/KK/EN, ключ `controlTagline`) |
| minor | подзаголовок карточки жирный, перенос по ширине; в референсе — лёгкий, по предложениям | исправлено |
| minor | карточка по центру, в референсе ближе к шапке (top ≈138 px) | исправлено (≈141 px) |
| minor | жёсткая полоса тени под карточкой | смягчена; остаток — артефакт рендера теста, на устройстве не проверялся |
| blocker→отклонение | поля e-mail/пароль, «Запомнить меня», «Забыли пароль?» | **сохранено**: пароль и TOTP — только в Keycloak (ADR-009); мёртвых контролов не добавляем |
| minor→отклонение | логотип Z вместо звезды; иллюстрация иконками, а не 3D | сохранено (фирменный знак, ref-001) |

Evidence: `design/verification/control/signin-001-before.png`, `signin-001-round2-after.png` (два раунда сравнения). `flutter analyze`: чисто; `flutter test` в apps/zangar_control: 108 passed, 66 skipped.

## Не сделано до DEV_VERIFIED
- Backend не менялся (вход — Keycloak). Тёмная тема, KK/EN и узкая ширина не пересняты в этом раунде (покрыты существующими widget-тестами).
- Проверка на DEV через `dev-app-login-capture.yml` (role=control) — после merge и зелёного CI.
- PR/CI-ссылки: добавить после создания PR.

## Следующий экран
002 Подтверждение входа (код) / 003 MFA / 004 Восстановление — хостятся в Keycloak, отдельные экраны приложения не реализуются (отклонение §6.1 матрицы); решение по ним зафиксировать в матрице и перейти к 005 «Доступ запрещён» (DESIGN_MISMATCH), затем P1.
