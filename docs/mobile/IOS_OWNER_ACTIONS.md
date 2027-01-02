# iOS: что должен сделать владелец

Всё остальное делает CI. Пока пункты 1–6 не выполнены, ни одна сборка в TestFlight **не публикуется** (workflow пишет `not published: secrets missing` или называет отсутствующую запись приложения). Названия пунктов меню у Apple и Firebase иногда меняются.

Не присылайте ключи в чат и не добавляйте их в репозиторий: репозиторий публичный.

## DEV (TestFlight)

### 1. Apple Developer Program
1. Откройте <https://developer.apple.com/programs/enroll/> и войдите под Apple ID с включённой двухфакторной аутентификацией.
2. Выберите тип: физлицо (в магазине будет ваше имя) или организация (нужен D-U-N-S номер, проверка дольше).
3. Оплатите участие (99 USD в год, цена в вашей валюте может отличаться). Это платное обязательство, его принимаете только вы.
4. После активации примите соглашения в App Store Connect (<https://appstoreconnect.apple.com>), если они там показаны.
5. Запишите **Team ID** (10 символов): developer.apple.com → Account → Membership details.

### 2. Ключ App Store Connect API
1. App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys. При первом входе Account Holder нажимает **Request Access**.
2. **Generate API Key**: имя `zangar-ci`, роль **Admin** (CI создаёт сертификат и provisioning profiles; с меньшей ролью Apple может отвечать 403).
3. Скачайте `AuthKey_<KEY_ID>.p8` — скачать можно только один раз.
4. Запишите **Key ID** и **Issuer ID** (вверху той же страницы).

### 3. Приватный ключ сертификата подписи
Создайте один раз на любом компьютере (в Windows — в Git Bash):

```sh
openssl genrsa -out ios_dist_key.pem 2048
```

Сохраните файл в менеджере паролей. CI сам выпустит под него сертификат Apple Distribution и будет использовать его повторно. Если ключ потерян, создайте новый и отзовите старый сертификат в developer.apple.com → Certificates (число таких сертификатов ограничено).

### 4. GitHub: окружение и секреты
1. Репозиторий → Settings → Environments → **New environment** → `testflight-dev`.
2. Deployment branches and tags → **Selected branches** → добавьте только `main`. Required reviewers не добавляйте, иначе автопубликация будет ждать подтверждения.
3. Получите base64 двух файлов (одной строкой):
   - macOS: `base64 -i AuthKey_XXXX.p8 | pbcopy`
   - Linux / Git Bash: `base64 -w0 AuthKey_XXXX.p8`
   - PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("AuthKey_XXXX.p8"))`
4. Add environment secret (имена точно такие):

| Секрет | Значение |
|---|---|
| `APPLE_TEAM_ID` | Team ID из п. 1 |
| `ASC_KEY_ID` | Key ID из п. 2 |
| `ASC_ISSUER_ID` | Issuer ID из п. 2 |
| `ASC_KEY_P8_BASE64` | base64 файла `AuthKey_….p8` |
| `IOS_DIST_PRIVATE_KEY_BASE64` | base64 файла `ios_dist_key.pem` |

### 5. Регистрация Bundle ID (делает CI)
После того как iOS-изменения попали в `main` и он зелёный: Actions → **iOS TestFlight DEV** → Run workflow → ветка `main`, app = `all`.

Первый запуск зарегистрирует Bundle ID, включит Push Notifications, создаст сертификат и профили, а затем **ожидаемо завершится ошибкой** `no App Store Connect app record`: записи приложений через API создать нельзя.

### 6. Четыре записи приложений
App Store Connect → Apps → **+** → New App. Platform: iOS; Primary Language: Russian; User Access: Full Access.

| Name | Bundle ID (выбрать из списка) | SKU |
|---|---|---|
| ZANGAR Client Dev | `kz.zangar.client.dev` | `zangar-client-dev` |
| ZANGAR Business Dev | `kz.zangar.business.dev` | `zangar-business-dev` |
| ZANGAR Pro Dev | `kz.zangar.pro.dev` | `zangar-pro-dev` |
| ZANGAR Control Dev | `kz.zangar.control.dev` | `zangar-control-dev` |

Название должно быть уникальным во всём App Store. Если занято, добавьте суффикс (например, `ZANGAR Client Dev KZ`): на сборку это не влияет. Затем повторите запуск из п. 5.

### 7. TestFlight и установка на iPhone
1. В каждом из четырёх приложений: TestFlight → Internal Testing → **+** → группа `ZANGAR Team`, включите **Enable automatic distribution**.
2. Добавьте тестировщиков. Внутренний тестировщик должен быть пользователем App Store Connect (Users and Access → **+**, например роль Developer).
3. На iPhone (iOS 15.5 или новее) установите приложение **TestFlight** из App Store, откройте приглашение из письма, нажмите Install.
4. Дальше новые DEV-сборки появляются сами после зелёного `main` и обработки Apple. Сборка действует 90 дней.

DEV-сборки помечены «только внутреннее тестирование»: их нельзя отдать внешним тестировщикам или в App Store.

### 8. Firebase (push) — проект `zangar-dev`
Без этих файлов приложения собираются и устанавливаются, но push на iOS отключён.
1. Firebase Console → проект `zangar-dev` → Project settings → General → Your apps → **Add app** → iOS. Создайте четыре приложения с Bundle ID из таблицы п. 6.
2. Скачайте для каждого `GoogleService-Info.plist` и положите под этим именем:
   - `apps/zangar_client/ios/Runner/GoogleService-Info.plist`
   - `apps/zangar_business/ios/Runner/GoogleService-Info.plist`
   - `apps/zangar_pro/ios/Runner/GoogleService-Info.plist`
   - `apps/zangar_control/ios/Runner/GoogleService-Info.plist`

   Это клиентская конфигурация, а не ключ service account. Перед коммитом в `.gitleaks.toml` должно быть разрешение на эти пути (как для `google-services.json`), иначе Secret Scan станет красным. Можно передать файлы разработчику, чтобы он добавил всё сам.
3. APNs: developer.apple.com → Certificates, Identifiers & Profiles → **Keys** → **+** → Apple Push Notifications service (APNs), окружение Sandbox & Production, если Apple предлагает выбор. Скачайте `.p8` (один раз), запишите Key ID.
4. Firebase → Project settings → **Cloud Messaging** → для каждого из четырёх iOS-приложений → APNs Authentication Key → Upload: файл `.p8`, Key ID, Team ID. Один ключ подходит для всех. Этот ключ не нужен ни в GitHub, ни в репозитории.

## PROD (позже, отдельно)

Ничего из этого не требуется для DEV. Публикацию в App Store выполняете только вы вручную: CI загружает сборку лишь в TestFlight.

1. Развернуть PROD backend, Identity (Keycloak realm с redirect URI `zangar://callback`, `zangar-business://callback`, `zangar-pro://callback`, `zangar-control://callback`) и карты KUNDE Maps.
2. GitHub → Environments → `testflight-prod`: **Required reviewers** = вы, только ветка `main`. Добавьте те же пять секретов, что в п. 4.
3. Там же Environment variables (все `https`, без `dev` в адресе, иначе сборка останавливается):
   `PROD_IDENTITY_ISSUER`, `PROD_HOME_SERVICES_URL`, `PROD_BEAUTY_URL`, `PROD_KUNDE_WEB_URL`, `PROD_KUNDE_SEARCH_URL`, `PROD_KUNDE_ROUTING_URL`, `PROD_KUNDE_TILE_URL`.
4. Запуск: Actions → **iOS TestFlight PROD** → app, поле confirm = `UPLOAD-PROD`, затем подтвердить окружение (GitHub спросит для подготовки и ещё раз для сборки). Первый запуск зарегистрирует Bundle ID `kz.zangar.client|business|pro|control` и остановится на отсутствующих записях приложений.
5. Создать четыре записи приложений с этими Bundle ID (имена `ZANGAR Client`, `ZANGAR Business`, `ZANGAR Pro`, `ZANGAR Control`; SKU `zangar-client` и т. д.) и повторить запуск.
6. Firebase PROD: отдельный проект, четыре iOS-приложения без `.dev`, свои `GoogleService-Info.plist`, загрузка APNs ключа. Workflow PROD удаляет plist с чужим Bundle ID, поэтому без PROD-файлов push в PROD отключён; способ подстановки PROD-файлов нужно добавить тогда же.
7. Домен и universal links (если нужны https-ссылки вместо схем `zangar://`): купить или выделить домен, разместить `/.well-known/apple-app-site-association`, включить Associated Domains для Bundle ID и добавить entitlement в приложения. Сейчас это не настроено.
8. Перед публичным релизом: политика конфиденциальности, App Privacy, скриншоты, возрастной рейтинг, тестовый вход для App Review.
