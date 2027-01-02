# Data privacy

Engineering description from the code (2026-12-29). It is **not** a legal assessment: compliance with Kazakhstan
personal-data law (including localisation and cross-border transfer) has not been assessed. **[I]** implemented,
**[N]** not implemented, **[U]** unverified.

## Data held

| Data | Where |
|---|---|
| Phone number, credentials, sign-in events | Identity (Keycloak) database |
| Name, surname, avatar, saved addresses, favourites | Home Services |
| Orders, order addresses, notes, problem photos, completion records | Home Services; Beauty holds appointments |
| Chats, support requests, disputes, reviews, review photos | Home Services; reviews also in Beauty |
| Specialist location while on the way | Home Services |
| Push tokens, notification and marketing preferences | Home Services, Beauty |
| Payment intents; saved method label and last four digits (no card number) | Home Services |
| Audit and security events (subject ids, IP address in Identity) | each owning service, Identity |
| Photos | private object storage; database keeps keys |

## Minimisation and access **[I]**

- Services identify people by token subject; tokens carry no phone, e-mail or tenant data.
- Home Services booking views give companies and specialists a masked customer name; in-app calls pass no phone number.
- The Control client directory excludes phone, e-mail, saved address book, payment methods, coordinates and device data;
  viewing order addresses needs a separate permission and is audited, as is export.
- Location is shown only to the order's parties and operators with `ORDERS_READ`, only while the specialist is on the way.
- Security events and incidents carry ids and codes; do not type personal data into titles or reasons.
- Marketing AI input masks phone numbers, e-mail addresses and token-like strings.

## Retention and deletion

| Item | State |
|---|---|
| Account deletion request, cancel, 30-day grace (configurable) | **[I]** |
| Execution of due requests | **[I]**, off unless `ZANGAR_ACCOUNT_DELETION_EXECUTE=true` **[U]** |
| Removes profile, addresses, unattached photos and similar own data; disables sign-in | **[I]**, partial coverage (see audit) |
| Orders, reviews, payments kept as business records | by design |
| Accounts that also have a staff or operator role | manual handling **[N]** automation |
| Retention periods for orders, chats, logs, audit | **[N]**, needs an owner and legal decision |
| Realtime transport events | short retention **[I]**; dropping old partitions off by default |
| Identity events | 90 days in the realm file |
| Self-service data export for a person (`POST /api/v1/me/data-export`, Home Services only, JSON, 3 per day, recorded; at most 1000 newest rows per list, 2 exports at once per instance; `notIncluded` and `truncated` say what is missing) | **[I]** API only, **[U]** |
| Terms and privacy acceptance records (`GET /api/v1/me/legal`, `POST .../acceptances`); no app sends one yet, nothing requires one | **[I]** API only |
| Privacy request register | **[N]** |

## Third parties

Geocoding and routing (public demo servers by default on DEV, refused by the Home Services `prod` guard), push (FCM,
opt-in), SMS (not connected), object storage (opt-in), hosting and database providers. Data processing agreements and
data residency **[U]**.

## Protection

TLS to hosted endpoints **[U]**; database encryption at rest is the provider's **[U]**; certificate verification for
database jobs is an open audit item. Never put personal data in Git, logs, tickets or CI artifacts (repository rule).
DEV uses synthetic data.

## Backups

Only the provider's short history window exists; there are no off-provider backups **[N]**. Any future restore must
re-apply completed deletions (`docs/database/BACKUP_DISASTER_RECOVERY.md`).
