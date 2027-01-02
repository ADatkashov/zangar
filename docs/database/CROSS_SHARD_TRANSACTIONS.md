# Операции между базами и шардами

Распределённых транзакций (2PC, XA) нет, межбазовых SQL и внешних ключей нет. Одна транзакция — один шард.
Согласованность между базами — в конечном счёте (eventual), через события.

Библиотека не подключена к `home-services` и `beauty`: там пока нет `city_id` во всех нужных таблицах
(в частности у `booking_request` нет ключа города); см. `SHARD_ROUTING.md`.

## Ссылки без внешнего ключа (этап 4)

Home Services V90 и Beauty V23 удаляют 9 FK, пересекающих будущие границы. Данные, колонки и индексы не меняются.

| Ссылка | Проверка приложения | Тест |
|---|---|---|
| `business_application.partner_id` | `markActive` связывает только существующего партнёра | `businessApplicationPartner` |
| `home_banner.campaign_id` | `BannerService.checkCampaign` | `homeBannerCampaign` |
| `mkt_promo_redemption.order_id` | `PromoService.reserve` читает и блокирует заказ | `promoRedemptionOrder` |
| `partner_member.specialist_id` | `specialistBelongsTo` | `partnerMemberSpecialist` |
| `support_request.booking_id` | только свой существующий заказ | `supportRequestBooking` |
| `thread_photo.dispute_id` | диспут читается до резервирования фото | `threadPhotoDisputeAndMessage` |
| `thread_photo.dispute_message_id` | `attachDisputePhotos` требует сообщение того же диспута | `threadPhotoDisputeAndMessage` |
| `notification_outbox.device_id` (Home) | строки строятся из `notification_device`; потерявшая устройство удаляется при доставке | `outboxDevice` |
| `notification_outbox.device_id` (Beauty) | то же | `aDeliveryWithoutItsDeviceIsDeletedNotSent` |

Тесты Home: `CrossBoundaryReferencesApiTest`, Beauty: `PushApiTest`.

- Родители этих ссылок, кроме `notification_device`, приложение не удаляет (у runtime-роли нет `DELETE`).
  Прежний `ON DELETE CASCADE` очереди пушей выполняет триггер `notification_device_purge`: обе таблицы пока в одной
  базе, и предыдущая версия приложения полагается на каскад.
- Outbox/inbox не добавлялись: сегодня ни одно изменение не выходит за пределы базы, транспорта и relay нет.
  При переносе устройств в `platform_db` (этап 5) триггер заменяется событием «устройство удалено» через outbox.
- Контроль целостности, только владелец схемы: `SELECT * FROM cross_boundary_orphans() WHERE orphans > 0;`
  Расписания и алерта у проверки нет. Миграция не удаляет ограничения, если находит сироты.
- Восстановление, пока родитель и потомок в одной базе: `src/main/resources/ops/restore-cross-boundary-foreign-keys.sql`
  соответствующего сервиса (`psql -v ON_ERROR_STOP=1`). Скрипт отказывает при сиротах и ничего не удаляет из данных.
- Не тронуты FK на `city` (5): в доменной базе они остаются ссылками на локальную реплику справочника, которую нужно
  создать до разделения. 6 FK с риском разнесения по городам (специалист и заказ) тоже сохранены.

## Outbox и inbox
Таблицы из `shared-infrastructure` миграций есть в каждом шарде.

- `Outbox.append` пишет событие только внутри бизнес-транзакции.
- `OutboxRelay.drain` берёт пачку через `FOR UPDATE SKIP LOCKED`, публикует, помечает. Несколько relay не берут
  одну строку одновременно.
- Доставка **минимум один раз**: сбой после публикации и до commit приводит к повтору.
- `IdempotentConsumer` фиксирует `(consumer, event_id)` в inbox в одной транзакции с изменениями обработчика.
- Ошибка публикации: экспоненциальная задержка, после `maxAttempts` — dead letter (`dead_at`); `requeue` возвращает
  в очередь. В `last_error` только класс исключения, без персональных данных.
- Порядок между повторами не гарантируется.
- Событие или отметку inbox с `city_id` шард принимает только по действующему маршруту: потребитель вызывается
  внутри `RoutedExecutor.write`.

## Чего нет
Планировщика relay, транспорта (брокер или HTTP — реализация `Publisher`), очистки опубликованных событий и старых
inbox-записей, метрик и алертов по dead letter. Компенсации бизнес-процессов (саги) описываются в доменах.
