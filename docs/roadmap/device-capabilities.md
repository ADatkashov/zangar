# Возможности устройств ZANGAR

Аудит main 89edafa, 26.12.2026. Единый рабочий план. Историческая
[матрица](../mobile/NATIVE_CAPABILITIES_MATRIX.md) относится к aa2c285.
Сейчас есть четыре Runner, декларации карт и локализации InfoPlist.strings.
Приоритеты ниже относятся к мобильным приложениям. ADR-009 и ADR-012 остаются в силе.

Сверены apps/zangar_{client,business,pro,control}/pubspec.yaml, lib/,
android/app/src/main/AndroidManifest.xml, MainActivity, ios/Runner/{Info.plist,
Runner.entitlements,AppDelegate.swift}, общие packages/*/lib и pubspec.yaml.
Это исходники до слияния манифестов и подписи. Внешний kunde_maps_sdk,
настройки консолей, системные диалоги и доставка на устройства не проверены.

Обозначения в порядке Client, Business, Pro, Control.
**К** — есть код основного сценария, **Ч** — частично, **П** — запланировано,
**—** — нет подтверждённой необходимости. Ни одна отметка не означает приёмку на устройстве.

## P0 · до Production

| Возможность | Client | Business | Pro | Control | Реализация на старте и условие закрытия |
|---|---|---|---|---|---|
| Галерея | К | К | К | К | image_picker в checkout/photo_io, onboarding_flow и service_photos, jobs/photo_io, marketing/banner_form. Проверить отмену, limited photos, HEIC, лимит размера, обрыв загрузки и восстановление после уничтожения Android Activity (retrieveLostData не найден). |
| Камера | К | — | К | — | Заказ и отчёт. Системная камера Android, NSCameraUsageDescription iOS. Проверить отказ и отсутствие камеры с переходом к галерее. У B и Control лишние описания. |
| GPS | Ч | — | Ч | — | C geolocator, Pro job_map_screen → Geolocation.currentPoint. Только C и Pro объявляют fine/coarse. На iOS все описывают даже Always. Проверить зависимости SDK, оставить foreground, тест приблизительной позиции, выключенного GPS, таймаута и ручного адреса. Карта заказов не требует позиции оператора. |
| Push | Ч | Ч | Ч | Ч | zangar_push, firebase_messaging, flutter_local_notifications, POST_NOTIFICATIONS, aps-environment и remote-notification. service.dart вызывает requestPermission при регистрации после входа. Перенести запрос на явное включение, сохранить регистрацию при уже выданном доступе. Проверить Android 13+, APNs sandbox/release, foreground/background/cold start, ротацию токена, выход и смену пользователя. |
| Face ID / отпечаток | П | П | П | П | Нет local_auth. Сначала определить операции повторного подтверждения, поддержать системный PIN и повторный вход при блокировке. Локальная проверка не заменяет серверную авторизацию. |
| Passkey | П | П | П | — | Отдельный draft #984 C/B/Pro, вне main, iOS run 52009625286 failed. Согласовать с Identity, проверить RP ID, challenge, Android Credential Manager и iOS AuthenticationServices, привязку домена, отзыв и восстановление. Для Control отдельно согласовать политику оператора. |
| SMS 6 цифр | Ч | Ч | Ч | Ч | C/B ui/sign_in_screen, Pro/Control zangar_phone_signin, oneTimeCode. Сохранить длину challenge Keycloak, вставку с ведущим нулём, expiry и resend. Проверить реальное предложение QuickType и Android Autofill. При необходимости SMS Retriever и hash подписанного APK в шаблоне Identity, без READ_SMS. |
| Deep Links | Ч | Ч | Ч | Ч | flutter_web_auth_2, callback со схемами zangar, zangar-business, zangar-pro, zangar-control. Нет verified HTTPS в основных манифестах и associated-domains. Для публичных услуг C и защищённых заказов по роли определить маршруты, разместить assetlinks.json и AASA, проверять host/path, сессию и права на сервере. Тест чужого заказа и поддельного callback. |
| Защищённое хранение | К | К | К | К | flutter_secure_storage, allowBackup=false, AppDelegate очищает generic passwords при первой установке. Проверить область SecItemDelete, первый запуск при блокировке, Keychain после переустановки, Android restore, logout и отзыв refresh token. |
| Внешние карты | Ч | Ч | Ч | Ч | zangar_maps_launcher/src/nav_app.dart и launcher.dart. 2GIS, Google, Яндекс Карты, Навигатор, Apple Maps на iOS. Android queries и LSApplicationQueriesSchemes включают yandexnavi. Проверить точку и маршрут, порядок координат, удаление выбранной карты и HTTPS fallback. |
| Разрешения | Ч | Ч | Ч | Ч | Запрос только при действии. Различать отмену, временный и постоянный отказ, restricted и отсутствие оборудования. Предложить альтернативу или настройки по кнопке, повторно читать состояние на resume. |
| Нет сети | Ч | Ч | Ч | Ч | Есть локальные retry/onRetry. Проверить DNS, timeout, 5xx, разрыв после отправки, сохранение формы. Повторять чтение, для записи сверять итог и ключ идемпотентности с сервисом. |
| Тактильный отклик | К | П | П | П | zangar_design/ZHaptics и test/haptics_test.dart. Вызовы в избранном и checkout C. Для B/Pro/Control добавить только при подтверждённой смене статуса. Один сигнал, без зависимости от вибромотора и без отмены визуального сообщения. |

## P1 · после P0

| Возможность | Client | Business | Pro | Control | Следующий сценарий и тест |
|---|---|---|---|---|---|
| Календарь | П | — | П | — | Системный редактор события по подтверждённому слоту без чтения календаря. Проверить часовой пояс, перенос и отмену. |
| QR | — | П | П | — | Только после определения сценария подтверждения заказа. Камера по нажатию, короткоживущий серверный токен, тест повтора. |
| Микрофон и голос | П | П | П | — | Только при наличии чата. Запись по действию, отмена, прерывание звонком, срок хранения и ACL вложений. |
| Видео и документы | П | П | П | — | Системные pickers, отдельные серверные лимиты, проверка содержимого, карантин и истечение ссылок. Тест подмены MIME. |
| Поделиться | К | — | — | — | C service_details/share.dart, share_plus. Проверить публичный URL без токенов, отмену и popover iPad. |
| Долгое нажатие | П | П | П | — | Android shortcuts и UIApplicationShortcutItems для заказов и расписания, проверить вход после logout. |
| Офлайн и кеш | Ч | П | П | — | C cached_network_image. Начать с каталога, затем расписание B/Pro только для чтения. TTL, отметка давности, изоляция аккаунтов, очистка при выходе. Не кешировать операторские данные. |

## P2 · исследование после P1

| Возможность | Client | Business | Pro | Control | Проверка ценности и ограничений |
|---|---|---|---|---|---|
| AppWidget / WidgetKit | П | П | П | — | Следующий слот без адреса, обновление и очистка при logout. |
| Live Activities / Dynamic Island и Android progress | П | — | П | — | Активный заказ, серверные события по версии, завершение при отмене, скрытие деталей на экране блокировки. |
| Apple Watch / Wear OS | — | — | П | — | Ближайшая работа, проверить потерю связи и устаревание данных. |
| Siri / системные команды | П | — | П | — | Открытие расписания через App Intents и Android intents, проверка разблокировки. |
| NFC | — | — | — | — | Отложено до обоснования выгоды относительно QR и анализа угроз. Не добавлять entitlement. |

## Очерёдность PR и приёмка

1. Проверка карт и минимизация данных системного выбора фото. Затем проверить итоговые разрешения SDK и восстановление picker.
2. Haptics, ошибки сети и GPS. Далее явный opt-in push вместе с тестами переходов состояния и настроек.
3. SMS, хранение и биометрия совместно с Identity после сверки #984. Затем HTTPS-ссылки и контракты сервисов. Повторный аудит P0 до P1.
4. P1 по сценариям таблицы, P2 отдельными экспериментами. Backend менять вместе с контрактными тестами только при подтверждённом пробеле. Для push переиспользовать devices/preferences/outbox Home Services и Beauty по ADR-012.

Не вводить zangar_device ради обёрток над design, maps_launcher, push,
phone_signin и identity. Выделить при появлении общей логики нескольких
потребителей, не подтягивая ненужные разрешения в остальные приложения.

Для каждого PR записывать SHA, команды, CI, версии ОС, модель и результат каждого
сценария. Нужны unit/widget и негативные тесты, затем подписанные Android и iOS
на физических устройствах, RU/KK/EN, светлая и тёмная тема, TalkBack/VoiceOver.
До выпуска сверить merged manifest, entitlements, privacy manifests SDK,
Play Data Safety и App Privacy с фактическим сбором и удалением данных.
Не сохранять OTP, адреса, токены и фото в логах и артефактах.

## Журнал

- 89edafa — статический аудит. Устройство и Production не подтверждены.
- P0.1 — пять вызовов pickImage больше не запрашивают полные метаданные.
  Это не гарантирует удаления EXIF. Уточнены описания галереи RU/KK/EN
  по ролям. Проверка plistlib подтвердила наличие yandexnavi уже в 89edafa.
  python3 -m unittest discover -s tests с шаблонами test_device_capabilities.py,
  test_ios*.py и test_android*.py — 4 + 43 + 9 успешно, один пропуск.
  Далее проверить системный выбор, отмену, ограниченную библиотеку и загрузку
  на обеих ОС. Flutter SDK и устройства локально отсутствуют.
- P0.2 · Control — banner_form перехватывает ошибку выбора и чтения,
  блокирует повторное нажатие, проверяет 2 МиБ перед чтением и после,
  возвращает кнопку при отмене или ошибке. Четыре теста конфигурации
  прошли повторно. marketing_test.dart моделирует отказ галереи, отмену и
  доступность повтора. Запуск Flutter ожидается в CI PR #985.
- Контракт лимита баннера связан с ImageUploads.java → ImageSpec.sizeBytes. Полный python3 -m unittest discover -s tests — 158 успешно, один пропуск (Gradle/keytool).
- ad10446 — Client, Business, Pro analyze/test прошли. Control 52015012132 не нашёл сообщение об ошибке при отсутствии плагина. В следующей версии тест явно задаёт отказ и отмену, сохраняя проверку исходного экрана.
