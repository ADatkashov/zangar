# Источники панелей
- Spring Actuator обоих сервисов: http_server_requests_seconds_{count,bucket}, jvm_memory_used_bytes, jvm_threads_live_threads, jvm_gc_pause_seconds_sum, process_cpu_usage, hikaricp_connections_{active,max,pending}. Группировать по job и статусу, избегать сырых путей.
- Home: zangar_booking_events_total по action после commit, notifications_push_total по app/result, notifications_outbox_pending, notifications_outbox_oldest_seconds, notifications_outbox_stuck при включённом worker.
- Realtime ADR-021: zangar_realtime_sessions по app, zangar_realtime_listener_up, zangar_realtime_listener_reconnects (БД), zangar_realtime_delivery_lag_seconds, zangar_realtime_rejected_total и zangar_realtime_errors_total.
- Keycloak management /metrics: zangar_sms_events_total по provider/outcome, zangar_otp_requests_total по result. Проверить фактические имена JVM в Quarkus.
- pg_up требует postgres_exporter. Метрики zangar_mobile_* и zangar_provider_* резервируют контракт для агрегаторов, источники пока отсутствуют. Не подставлять нули. Запрещены ID, телефоны, SQL, URL и свободный текст в labels.

Дополнение ADR-021. zangar_realtime_authenticated_total{app}, zangar_realtime_replay_total{result=ok|reset}, zangar_realtime_replayed_events_sum, zangar_realtime_batch_size_max и zangar_realtime_location_lag_seconds_{sum,count}. Размер выборки не равен полной глубине очереди. В общей библиотеке клиента callback выдаёт только тип события и время. В Firebase использовать elapsed_ms для ready, timeout и replay, длительность самого trace события измеряет только запись.
