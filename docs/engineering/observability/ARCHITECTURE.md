# Трассировка и границы доверия

Control Web → BFF → Home Services, мобильные клиенты → API. Отдельный агент JVM для каждого сервиса. W3C traceparent связывает HTTP, servlet и JDBC при поддержке библиотек агентом. Baggage отключён. Уровень выборки по trace ID 5% ограничивает доверие к внешнему sampled-флагу, но не заменяет rate limiting. На каждой границе требуется сверить идентификаторы в Tempo. Сам по себе X-Correlation-Id не создаёт trace.

## Локальный профиль JVM

На изолированной сети Compose смонтировать проверенный по опубликованному SHA-256 OpenTelemetry Java agent 2.x и infrastructure/observability/java-agent.properties только для чтения в /otel. Не менять JAVA_TOOL_OPTIONS с лимитами контейнера. Пример окружения контейнера Home Services:

```sh
JDK_JAVA_OPTIONS=-javaagent:/otel/opentelemetry-javaagent.jar
OTEL_JAVAAGENT_CONFIGURATION_FILE=/otel/java-agent.properties
OTEL_SERVICE_NAME=home-services
OTEL_RESOURCE_ATTRIBUTES=deployment.environment.name=dev,service.version=local
LOGGING_LEVEL_ZANGAR_HTTP=DEBUG
```

Для beauty и control-bff задать соответствующий OTEL_SERVICE_NAME. Заменить local идентификатором сборки. Отключение через удаление JDK_JAVA_OPTIONS и перезапуск. Для STAGE и PROD нужны раздельные сети, доверенные Collector с TLS, измерение памяти и проверка совместимости конкретной версии агента. Не включать агент в Render Free без измерений.

## Обработка данных

ECS остаётся форматом консоли двух Spring API. Только UUID v4 попадает в MDC correlationId. Старые допустимые значения возвращаются лишь в HTTP-контракте. Уровень DEBUG для zangar.http включает одну запись на dispatch с длительностью и HTTP-кодом либо признаком исключения. Это время синхронной диспетчеризации, без ожидания асинхронного ответа. Агент добавляет trace/span IDs к активным событиям. Collector очищает атрибуты перед Tempo и Loki, метрики остаются в Prometheus. Идентификаторы не использовать в labels.

Агент и Collector образуют общую приватную границу. До очистки OTLP может содержать URL и сообщения библиотек. Использовать только синтетические данные до проверки исходящего OTLP, консоли, span links и исключений на контрольных маркерах. Для проверки выполнить запрос через BFF, сопоставить след в Tempo с логом Loki, проверить отсутствие маркеров во всех хранилищах. Тест на работающем агенте и сквозная корреляция мобильных клиентов пока не подтверждены.

[Настройка агента](https://opentelemetry.io/docs/zero-code/java/agent/configuration/) · [Параметры SDK](https://opentelemetry.io/docs/languages/java/configuration/)
