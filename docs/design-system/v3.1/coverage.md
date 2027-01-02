# V3.1: матрица покрытия сценариев

> **Примечание 2026-12-31.** Решением владельца кликами проверяется только RU Light; тёмная, KK и EN — «проверено скриптом, не прокликано» и PASS от скрипта не получают. Новый поэлементный прогон RU Light (`full-click.md`, 17:55 UTC, не закончен: PASS 16102 из 18258, FAIL 14, SKIPPED 723, NOT TESTED 1419) проверяет отдельные нажатия, а не сценарии, поэтому **ячейки и итоги ниже не менялись**. PASS в колонках «Тёмная», KK, EN — исторические клики 2026-12-30 на прежней версии. Часть примечаний и расхождений X-1…X-15 позже исправлялась по отчётам приложений, но сценарно не перепроверена (см. `limitations.md`). V3.1 не принята.

Составлено 2026-12-30 по `proto-qa-v31.md`, `client.md`, `business.md`, `pro.md`, `control.md` и сверке текстов в Figma (только чтение). Figma `7kPoFF8gwuCOJSOe2rkZzU`, страницы «V3.1 — *».

## Как читать

- **PASS** — в `proto-qa-v31.md` записано реальное прокликивание этого сценария в этом варианте. Проверки скриптом по связям, симуляции переменных и скриншоты не считаются.
- **FAIL** — записанный дефект клик-прогона или подтверждённое статической сверкой расхождение / отсутствие экрана.
- **NOT TESTED** — клик-прогона нет, он неконкретен («выборочно») или поведение сценария изменено после прогона.
- **N/A** — сценария в макете или контракте нет по записанной причине, либо колонка неприменима.
- **Важно:** после записанного клик-прогона все четыре страницы менялись (Client круг 8, Business круг 8, Pro четвёртый проход, последняя правка Control). PASS относится к версии на момент прогона; на текущей версии Figma ни один PASS повторно не подтверждён.
- Четыре последние колонки (состояние, счётчики, роли, «Назад») относятся к RU.

## Итог (ячейки по 4 вариантам)

| Раздел | Сценариев | PASS | FAIL | NOT TESTED | N/A |
|---|---|---|---|---|---|
| Client — Home Services | 31 | 15 | 0 | 105 | 4 |
| Client — Beauty (только DEV) | 14 | 4 | 4 | 44 | 4 |
| Business — Home Services | 25 | 28 | 0 | 72 | 0 |
| Business — Салон (Beauty, только DEV) | 11 | 0 | 0 | 44 | 0 |
| Pro — Home Services | 18 | 6 | 1 | 65 | 0 |
| Pro — Beauty (только DEV) | 9 | 0 | 0 | 32 | 4 |
| Control — Home Services | 20 | 18 | 0 | 62 | 0 |
| Control — Beauty (только DEV) | 5 | 0 | 0 | 16 | 4 |
| Сквозные сценарии между приложениями | 2 | 0 | 2 | 6 | 0 |
| **Всего** | **135** | **71** | **7** | **446** | **16** |

## Client — Home Services

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Первый запуск: заставка, город, вход по телефону, OTP | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 2 | Ошибка OTP, выход из аккаунта | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 3 | Регистрация: без согласия дальше нельзя | PASS | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED | прежний круг |
| 4 | Гость: цепочка уборки до оформления | PASS | NOT TESTED | PASS | PASS | PASS | N/A | PASS | NOT TESTED |  |
| 5 | Гость: смеситель, OTP и Passkey, «Не сейчас» | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | N/A | PASS | PASS |  |
| 6 | Гость: остальные услуги | PASS | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | PASS | NOT TESTED | прежний круг, 9 услуг |
| 7 | Главная, хаб, категории, поиск, мастера, фильтры | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | выбор в чипах не меняется |
| 8 | Карточка услуги, отзывы услуги | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED |  |
| 9 | Оформление и отмена: уборка | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED |  |
| 10 | Оформление и отмена: остальные услуги | PASS | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | прежний круг, до переменных |
| 11 | Ошибка отправки заказа, «слот занят» (HS) | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 12 | Отменённые и завершённые: строка открывает свою запись | PASS | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED |  |
| 13 | Стадии смесителя: в пути, смета, подтверждение, оплата, ожидание | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | PASS | «Назад» стадию не откатывает |
| 14 | Оплаченный заказ появляется в «Завершённых» | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | добавлено после прогона |
| 15 | Отклонение сметы или доп. работ | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 16 | Приёмка работы, оплата напрямую, отметка об оплате | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED | в цепочке стадий |
| 17 | Бизнес не подтвердил оплату, повтор | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 18 | Возврат: подтверждение клиентом | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 19 | Онлайн-оплата (пример, выключена) | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 20 | Перенос заказа HS, отказ партнёра, срок принятия истёк | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 21 | Спор: форма и переписка | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 22 | Чат по заказу: отправка, ошибка, закрытый чат | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 23 | Документы, смета, история заказа | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED |  |
| 24 | Уведомления: переход в свой заказ, «Прочитать все» | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED |  |
| 25 | Отзыв: фото и отправка; мои отзывы | PASS | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 26 | Поддержка: создать, список, закрытые, переписка, FAQ | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | NOT TESTED | N/A | PASS |  |
| 27 | Избранное услуг: удаление | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED |  |
| 28 | Профиль, адреса, настройки, язык, тема, согласия, удаление аккаунта | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 29 | Passkey и сессии | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 30 | Состояния: загрузка, ошибка, офлайн, направление закрыто, сессия, не найден | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED | NOT TESTED |  |
| 31 | Чат со специалистом: звонок голосом | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | в макете не предусмотрен |

## Client — Beauty (только DEV)

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Каталог, салон, услуга, время, подтверждение, запись | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | NOT TESTED | N/A | NOT TESTED |  |
| 2 | Фильтры, вкладки салона, мастера, отзывы салона | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED |  |
| 3 | Слот занят | PASS | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED |  |
| 4 | Отмена визита, строка убирается из списка | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | сама отмена прокликана раньше, список изменён после |
| 5 | Перенос визита, список показывает новое время | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED | «Назад» исправлен после прогона |
| 6 | Отметка оплаты и подтверждение выполнения | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 7 | Оплата ждёт салона / подтверждена салоном | FAIL | FAIL | FAIL | FAIL | FAIL | FAIL | N/A | N/A | экранов нет (статически), P2 |
| 8 | Салон не получил оплату | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 9 | Отзыв о визите | PASS | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 10 | Уведомления Beauty | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 11 | Избранный салон | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 12 | Код приглашения мастера | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 13 | Чат с салоном | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | нет по замыслу, строка неактивна |
| 14 | Production: направление «Красота» скрыто / закрыто | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED | NOT TESTED |  |

## Business — Home Services

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Вход, регистрация компании, статус заявки | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 2 | Принять заявку с мастером | PASS | PASS | PASS | PASS | PASS | PASS | N/A | NOT TESTED |  |
| 3 | Принять без мастера | PASS | PASS | PASS | PASS | PASS | PASS | N/A | NOT TESTED |  |
| 4 | Отклонить заявку | PASS | PASS | PASS | PASS | PASS | PASS | N/A | NOT TESTED |  |
| 5 | Неделя, месяц, команда после решения | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | изменено после прогона |
| 6 | Назначить позже, неудачное назначение, срок истёк | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 7 | Замена мастера после принятия | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | PASS | шторки изменены после прогона |
| 8 | Список дня «Сегодня» и график, свои заказы | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | PASS |  |
| 9 | Фильтры заказов и уведомлений, «Прочитать все» | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 10 | Этапы, смета, история, отчёт по заказу | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 11 | Отмена заказа компанией; отменён клиентом | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 12 | Перенос визита, конфликт расписания | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 13 | Оплата: подтвердить, отклонить, возврат | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 14 | Настройки оплаты, финансы, аналитика | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 15 | Споры и отзывы компании | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 16 | Услуги и цены | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 17 | Команда: добавить, пригласить, деактивировать | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 18 | Настройки компании и приложения | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 19 | Уведомления владельца: переходы | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 20 | Поддержка компании (нужен backend) | PASS | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | прежний круг |
| 21 | Роль «Менеджер»: запреты | PASS | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | PASS | NOT TESTED | прежний круг |
| 22 | Роль «Сотрудник»: только свой заказ | PASS | PASS | PASS | PASS | N/A | N/A | PASS | NOT TESTED | прежний круг |
| 23 | Роль «Наблюдатель»: только просмотр | PASS | PASS | PASS | PASS | N/A | N/A | PASS | NOT TESTED | прежний круг |
| 24 | Production: Beauty выключен | PASS | PASS | PASS | PASS | NOT TESTED | NOT TESTED | PASS | NOT TESTED |  |
| 25 | Пусто, ошибки, офлайн, нет доступа, не привязан | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED | NOT TESTED |  |

## Business — Салон (Beauty, только DEV)

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Сегодня, список, фильтры записей | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 2 | Подтвердить / отклонить запись, назначить мастера | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 3 | Начать, завершить услугу; неявка | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 4 | Отмена и перенос записи | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 5 | Новая запись, внесённая салоном | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 6 | Подтверждение / непоступление оплаты | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | после действия нет состояния «Оплачено» (P3) |
| 7 | График: день, неделя, месяц, занять время | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 8 | Команда, код приглашения, отсутствия, часы | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 9 | Услуги, профиль салона, фото | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 10 | Финансы, аналитика, отзывы, уведомления | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 11 | Поддержка из салона | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |

## Pro — Home Services

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Вход по OTP, состояния аккаунта | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 2 | Принять назначение | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | NOT TESTED | N/A | NOT TESTED | KK/EN прокликаны выборочно, состав не записан |
| 3 | Отклонить назначение | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | FAIL | N/A | NOT TESTED | P3: полоса дня 1 «В работе», 0 «Назначено» при статусе «Принят» |
| 4 | Уведомления о новом заказе и об оплате | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED |  |
| 5 | Стадии №Z-100042: выезд, прибытие, работа | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED |  |
| 6 | Шапка заказа «в работе» | FAIL | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | NOT TESTED | P3: только номер |
| 7 | Стадии №Z-100047 (17:00) | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | N/A | NOT TESTED |  |
| 8 | Подтверждение получения денег, суммы дня и дохода | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | PASS | NOT TESTED | NOT TESTED |  |
| 9 | Оплата: принимает компания (нет права) | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 10 | Карта, звонок, чат, перенос, проблема | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 11 | Изменение цены и доп. работы | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 12 | Фото, этапы, комментарий, завершение | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 13 | Отмена клиентом, конфликт | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 14 | Расписание: день, неделя, месяц, история, часы | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 15 | Вкладка «Заказы», поиск | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 16 | Доход, отчёты | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | N/A | NOT TESTED |  |
| 17 | Профиль, проверка, отзывы, споры, настройки, помощь | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED |  |
| 18 | Геолокация выключена, офлайн, ошибки, пусто | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED | NOT TESTED |  |

## Pro — Beauty (только DEV)

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Новая запись: принять / отказаться | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 2 | Начать и завершить услугу | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 3 | Перенос салоном: подтвердить новое время | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | отдельного экрана нет, только уведомление |
| 4 | Отмена, неявка | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 5 | Расписание, записи, доход, отзывы, уведомления | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED |  |
| 6 | График только на чтение; код салона | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 7 | Оплату подтверждает салон (не мастер) | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED | NOT TESTED |  |
| 8 | Красота отключена / недоступна | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | NOT TESTED | NOT TESTED |  |
| 9 | Чат | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | нет контракта |

## Control — Home Services

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Вход (компьютер, телефон), нет доступа, загрузка и ошибка | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 2 | «Сегодня», очереди, поиск | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 3 | Поддержка: фильтр «Решённые» | PASS | PASS | NOT TESTED | PASS | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 4 | Поддержка: взять, ответить, закрыть | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 5 | Одобрить / отклонить компанию | PASS | PASS | NOT TESTED | PASS | PASS | PASS | NOT TESTED | NOT TESTED |  |
| 6 | Одобрить / отклонить специалиста | PASS | PASS | NOT TESTED | PASS | PASS | PASS | NOT TESTED | NOT TESTED | EN и Dark: запись «одобрение компании и специалиста» |
| 7 | Фильтр города в заказах | PASS | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | N/A | NOT TESTED |  |
| 8 | Остальные фильтры, сортировка, страницы, экспорт | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | изменены после прогона |
| 9 | Отмена заказа | PASS | PASS | NOT TESTED | PASS | PASS | FAIL | NOT TESTED | NOT TESTED | счётчики «Сегодня» и очереди не меняются (записано в control.md, P3) |
| 10 | Отменённый заказ: вкладки, заметка, запрос возврата | PASS | NOT TESTED | NOT TESTED | NOT TESTED | PASS | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 11 | Перенос, переназначение заказа | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 12 | Спор: отклонить претензию | PASS | PASS | NOT TESTED | PASS | PASS | PASS | NOT TESTED | NOT TESTED |  |
| 13 | Спор: решение с возвратом / переделкой | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 14 | Телефонные списки: строка открывает свою запись | PASS | NOT TESTED | NOT TESTED | NOT TESTED | N/A | N/A | N/A | PASS |  |
| 15 | Клиенты, компании, специалисты: карточки и ограничения | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 16 | Отзывы: модерация | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 17 | Каталог, витрина, главный экран | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED |  |
| 18 | Финансы, возвраты, комиссия, аналитика | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 19 | Маркетинг, рост | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 20 | Настройки, операторы, роли, защита, уведомления | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |

## Control — Beauty (только DEV)

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Обзор, салоны, профиль салона, подключение | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 2 | Ограничения салона, специалиста, услуги | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 3 | Записи и карточка записи (без данных клиента) | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | N/A | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 4 | Отзывы, категории, операторы и аудит, аналитика | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |  |
| 5 | Отмена записи, спор или поддержка по Beauty | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | экранов и контракта нет |

## Сквозные сценарии между приложениями

| # | Сценарий | RU светлая | Тёмная | KK | EN | Состояние сохраняется | Счётчики и статусы | Роли | Назад | Примечание |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | HS: один заказ в Client, Business, Pro, Control (номер, цена, адрес, статус) | FAIL | NOT TESTED | NOT TESTED | NOT TESTED | FAIL | FAIL | N/A | N/A | статическая сверка текста, см. раздел расхождений |
| 2 | Beauty: одна запись в Client, салоне, Pro, Control | FAIL | NOT TESTED | NOT TESTED | NOT TESTED | FAIL | FAIL | N/A | N/A | то же |

## Согласованность между приложениями

Статическая сверка видимых текстов RU светлых кадров (не клик-прогон). P1 — пользователь двух приложений увидит разные факты об одном заказе; P2 — заметное расхождение или пробел; P3 — формулировки и формат.

### Home Services

| # | P | Расхождение | Узлы |
|---|---|---|---|
| X-1 | P1 | Заказ смесителя (30 дек 14:00, Абая 24 кв. 18, Ерлан): Client №Z-100214, Business и Pro №Z-100042, Control №1071 (и другой формат номера во всём Control) | Client `127:103554`; Business `127:141441`; Pro `127:202813`; Control `127:248460` |
| X-2 | P1 | Итог Z-100042: Business 9 500 ₸ (8 000 + 1 500), Pro 14 500 ₸ (12 000 + 2 500); Client по тому же сюжету 9 500 ₸; смета Control #1071 другая | `127:141557`; `127:203292`, `127:203412`; `127:103703`; `127:248496` |
| X-3 | P1 | №Z-100038: Business — «Ремонт проводки», Данияр Касымов, Сатпаева 90, 15 000 ₸, 13:10; Pro — «Чистка кондиционера», 11:00–12:00, мкр Коктем 5, 12 000 ₸ (мастер Pro — другой) | `171:323036`, `171:323460`; `167:291824`, `127:203425` |
| X-4 | P1 | №Z-100035: Business — «Монтаж люстры», 30 дек 10:05, 7 000 ₸; Pro — «Замена смесителя», 29 дек, мкр Орбита 7, 8 000 ₸ | `171:323806`; `167:292000` |
| X-5 | P2 | Адрес и клиент заказа в Control: ул. Абая **42**, «Алия К.»; в Business и Pro: ул. Абая **24**, «Алия Н.» | `127:248460`; `127:141441`, `127:202813` |
| X-6 | P2 | Способ оплаты одного сюжета: Client «Kaspi QR», Business «переводом», Pro «Наличные» | `127:103724`; `127:141557`; `127:203354` |
| X-7 | P2 | 17:00 у Ерлана: Pro — установка розетки №Z-100047 (мкр Самал-2); в Business этого заказа нет, на 17:00 назначен замок №Z-100044 | `127:203425`; `171:322052` |
| X-8 | P3 | Завершение: статус везде «Выполнен», но есть «Заказ завершён» (Business уведомления, Pro чат) и вкладки «Завершённые» (Client, Business) против «Выполненные» (Pro) | `127:140691`, `127:202960`, `127:141359`, `127:203521` |
| X-9 | P3 | Формат комиссии: «0% комиссии» (Client), «0% · 0 ₸» (Business), «0 ₸ · 0 %», «комиссия 0 %» (Control). Единица везде проценты, bps не найдено | `127:103703`, `127:141557`, `127:252950`, `127:247052` |

Телефон: в Home Services номер клиента текстом не показывается (Business «позвонить», Pro кнопка звонка, в карточке Control #1071 номера нет) — расхождения не найдено.

### Beauty

| # | P | Расхождение | Узлы |
|---|---|---|---|
| X-10 | P1 | Все записи салона имеют один номер №BK-100214 (разные клиенты, услуги, статусы) | `127:143879`, `127:143902`, `127:143928`, `127:143947`, `127:143971` |
| X-11 | P2 | «Маникюр с покрытием» в одном салоне «Алма»: Business 7 000 ₸, Pro 9 000 ₸ | `127:143879`; `127:204180`, `127:204213` |
| X-12 | P2 | Мастер Pro — Асель Нурланова, салон «Алма»; в команде салона её нет (Айгерим, Дана, Мадина, Алина); «Дана» в салоне — мастер, в Pro «Дана С.» — клиент | `127:204283`; `127:144095`; `127:204180` |
| X-13 | P2 | Адрес салона «Алма»: Business пр. Абая, 10; Pro ул. Достык, 12 | `127:144281`; `127:204180` |
| X-14 | P2 | Запись клиента (Студия Lumi, женская стрижка 7 000 ₸, 30 дек 13:30, без номера) не существует в салоне, Pro и Control; в приложениях разные салоны (Lumi / Алма / Лаванда) и форматы номера (нет / BK-100214 / B-0412) | `127:104905`, `127:104938`; `127:143364`; `127:204180`; `127:248158` |
| X-15 | P3 | Статус новой записи: «Ожидает подтверждения» (Client), «Ожидает» (Business), «Ждёт вашего ответа» / «Назначена» (Pro), «Ожидает салон» (Control); идущая: «Идёт услуга», «Идёт», «Идёт визит» | `127:104938`, `127:143879`, `127:204180`, `127:248080`, `127:143928` |

Скрытый телефон согласован: Client предупреждает, Business показывает «+7 7•• ••• •• 67», Control данные клиента не раскрывает. Pro телефон не показывает.

### Отсутствующие экраны и сценарии

| P | Чего нет |
|---|---|
| P2 | Client Beauty: «оплата ждёт подтверждения салона» и «оплата подтверждена»: «Я оплатил(а)» (`127:104955`) ведёт в список заказов |
| P3 | Салон: после «Подтвердить получение» (`127:143947`) открываются финансы, записи в состоянии «Оплачено» нет |
| P3 | Pro Beauty: подтверждение перенесённого времени (салон сообщает, что мастер должен принять заново), есть только уведомление |
| — | Beauty есть в Pro (секция 11 `127:204092`) и Control (кадры CT-V3-34…48, `127:247710`…`127:248355`); чата, спора и поддержки по Beauty нет (нет контракта) |
| P2 | Нет экрана или поля ввода промокода в Client ни для Home Services, ни для Beauty: поиск по тексту находит только согласие на рассылку (`127:104425`). Решение владельца от 30.12.2026 о промокодах записано в памяти проекта |

## Размеры, крупный текст, доступность

| Проверка | Client | Business | Pro | Control |
|---|---|---|---|---|
| Клики по всем хотспотам подряд | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |
| 320 / 360 / 412, планшет (кликами) | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |
| Текст 150 % и 200 % (кликами) | NOT TESTED (статичные образцы) | NOT TESTED (образцы) | NOT TESTED (образцы) | NOT TESTED (17 экранов при 200 %) |
| Контраст текущей версии | NOT TESTED после поздних кругов | NOT TESTED | NOT TESTED на новых кадрах | NOT TESTED для KK, EN и новых секций |
| Скринридер, клавиатура, устройство | N/A в Figma, см. `device-checks.md` | N/A | N/A | N/A |

Beauty в Production не активирован; все сценарии Beauty относятся к DEV.
