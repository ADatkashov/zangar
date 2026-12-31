# Метрики и алерты платформы БД (этап 8)

Только код и файлы конфигурации. Scraper и Alertmanager ни в одном окружении не развёрнуты, маршрутизация выключена:
на DEV и PROD ничего из этого не собирается и не проверялось.

Правила: `infrastructure/observability/alerts.yml` (тесты `rules-test.yml`, runbooks
`docs/engineering/observability/RUNBOOKS.md`). Теги: код шарда, код домена, статус миграции и фиксированные слова из
кода; городов, идентификаторов, телефонов, текстов ошибок и URL нет.

## Home Services и Beauty (только при `ZANGAR_ROUTING_ENABLED=true`)
| Метрика | Теги | Источник | Алерт |
|---|---|---|---|
| `zangar_routing_failures_total` | `shard`, `reason` | отказы библиотеки и пулов; `fence_rejected` — обработчик ошибок сервиса | RoutingUnavailable, RoutingWritesRefused, ShardPoolExhausted |
| `zangar_routing_shard_up` | `shard` | проба соединения раз в `zangar.routing.metrics-interval` (PT60S) | ShardUnreachable |
| `hikaricp_connections_{active,idle,max,pending}` | `pool`=`shard-<код>-{main,side,lock}` | HikariCP | PoolPressure (общий) |
| `zangar_routing_registry_{degraded,expires_seconds,version}` | | кэш снимка реестра | RegistryStale, RegistryExpiring, RegistryExpired |
| `zangar_db_schema_{version,failed}` | `shard` | `zr_schema_state()` (shared `V5`) | SchemaDrift, SchemaMigrationFailed |
| `zangar_routing_replica_queue` | `peer` | только Home: `home_replica_queue` после каждого раунда копирования | ReadCopyBehind |

## feature-flags (владелец реестра), читает `platform_db` раз в 60 с
| Метрика | Теги | Алерт |
|---|---|---|
| `zangar_city_move_open`, `zangar_city_move_open_seconds` | `domain`, `status` (`COPYING`, `FENCED`, `VERIFIED`, `FAILED`) | CityMovePartial, CityMoveCopyStuck |
| `zangar_city_move_closed_seconds` | `domain`; сколько маршрут в `MIGRATING` | CityClosedTooLong |
| `zangar_city_move_orphaned_routes` | `domain`; `MIGRATING` без открытой миграции | CityMovePartial |
| `zangar_city_move_up` | | CityMoveMetricsBlind |

## Для включения
`V5` ставится заданием миграции с включённой маршрутизацией; без неё версия схемы неизвестна (NaN). Для scrape нужны
targets и токен с ролью `metrics-reader` (для feature-flags: `targets/flags-*.json`, `credentials/flags`); их выпуск и
развёртывание стека требуют обычных разрешений владельца.

## Не измеряется
- Соединение, оборвавшееся во время запроса (видно только как 5xx в `ErrorBudgetFastBurn`/`ErrorBudgetSlowBurn`).
- Отставание копий по времени (в очереди нет меток времени, только число) и копии настроек Beauty.
- Расхождение содержимого схем при равных номерах версий; версии `platform_db` и feature-flags.
- Доставка файла снимка на сервис (виден только срок и отказ перечитывания), число инстансов на старой версии сверх
  `zangar_routing_registry_version`.
- Размер оставшихся после переноса копий, прогресс копирования (строки), длительность завершённых переносов.
- Outbox/inbox событий (`event_outbox`): relay нигде не запущен.
- Сами PostgreSQL (диск, CPU, репликация, бэкапы): нужен exporter или API провайдера, здесь не заводились.
- Отказы самого `platform_db` для доменных сервисов (они к нему не подключаются).
