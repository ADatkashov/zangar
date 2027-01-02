# ZANGAR Client: V3 screens to Flutter and backend (V3.1 matrix)

Part of [matrix.md](matrix.md), which explains the columns. Figma file `7kPoFF8gwuCOJSOe2rkZzU`. Flutter paths are relative to
`apps/zangar_client/lib/`, tests to `apps/zangar_client/test/`. Endpoints without a prefix are Home Services `/api/v1`; `B:` Beauty; `F:` feature-flags.

## Onboarding and sign-in

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Splash 81:7762; Welcome 81:7781 | First launch, choose guest or sign-in | shell/splash_screen.dart<br>shell/welcome_screen.dart | none (no REST call) | n/a | none | splash_test.dart, welcome_test.dart |
| City picker 81:7805 | Choose city (guest and signed in) | shell/city_picker_screen.dart<br>shell/city_api.dart | GET /me/geo/cities<br>GET /me/geo/city<br>PUT /me/profile/city | guest, consumer<br>Note: Saving to profile needs sign-in | none | city_picker_test.dart, city_selection_test.dart |
| Phone 81:7925; OTP 81:7978/8019/8066 | Phone + 6-digit OTP (Keycloak, ADR-009; not a REST endpoint) | ui/sign_in_screen.dart<br>auth/auth_controller.dart<br>auth/phone.dart | none (no REST call) | n/a<br>Note: Keycloak | none | native_sign_in_test.dart, auth_controller_test.dart |
| Sign-in gate sheet 81:7879 | Guest hits a protected action, signs in, action resumes | auth/auth_guard.dart | none (no REST call) | n/a<br>Note: In-memory callback only; see requirements | none | guest_test.dart |
| Registration 81:8161 | Name, surname, city, accept terms, create | legal/registration_screen.dart<br>legal/legal_screen.dart | PUT /me/profile<br>PUT /me/profile/city | consumer<br>Note: Consent is not stored by the server | none | legal_test.dart |
| Logged out 81:8217 | Sign-out confirmation and result | shell/logout_confirmation.dart<br>shell/logged_out_screen.dart | none (no REST call) | n/a | none | shell_test.dart |

## Home, search, catalog

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Home 81:823 (guest 81:939, scrolled 81:1046, Dark 81:1142, KK 81:1253) | Home with categories, popular, live order | shell/super_home.dart<br>home/home_controller.dart<br>home/home_blocks.dart<br>shell/active_order_card.dart | GET /me/home<br>GET /verticals | guest<br>Note: Home is anonymous-readable | home_services.enabled | home_test.dart, home_blocks_test.dart |
| Home, both directions 81:45491 | Two directions (DEV only) | verticals/verticals_controller.dart<br>verticals/vertical_cards.dart<br>verticals/services_hub.dart | GET /verticals<br>B:GET /public/status | guest<br>Note: vertical table: beauty disabled by seed | ZANGAR_BEAUTY_URL | direction_closed_test.dart |
| Services hub (tab "Сервисы"); category lists (plumbing, cleaning, climate, electric) | Browse all categories and a category | shell/catalog_tab.dart<br>home/section_screen.dart<br>catalog/catalog_controller.dart | GET /me/catalog/categories<br>GET /me/catalog/services<br>GET /me/home/sections/{key} | guest<br>Note: Repair, furniture, appliances, other have no own frame | home_services.enabled | catalog_test.dart |
| Search 81:9518/9613/9714/9811; filters 81:9906; empty 81:10044; section list 81:36827 | Search services, masters, companies | search/search_screen.dart<br>search/search_controller.dart<br>shell/catalog_filters.dart | GET /me/catalog/services<br>GET /me/catalog/masters<br>GET /me/catalog/companies | guest | home_services.enabled | search_test.dart |
| Master profile 81:36766 | Master card, reviews, favourite | home/master_screen.dart<br>home/master_tile.dart | GET /me/catalog/masters/{id}<br>GET /me/catalog/masters/{id}/reviews<br>PUT /me/catalog/masters/{id}/favorite<br>DELETE /me/catalog/masters/{id}/favorite | guest, consumer<br>Note: Favourite needs sign-in | home_services.enabled | home_test.dart |
| Service details 81:10132/10202/10271/10336 | Details, share, reviews, favourite, order | service_details/service_details_screen.dart<br>service_details/details_controller.dart<br>service_details/share.dart | GET /me/catalog/services/{id}<br>GET /me/catalog/services/{id}/reviews<br>POST /me/catalog/services/{serviceId}/view<br>PUT /me/favorites/{serviceId}<br>DELETE /me/favorites/{serviceId} | guest, consumer<br>Note: Reads are guest; favourite and order are gated | home_services.enabled | service_details_test.dart |

## Checkout

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Checkout 81:11895/12005/12114/12223; slot taken 81:12301; no time/address 81:12404 | Pick slot, address, photos, comment, send order (V3 one screen; app has details + confirm) | checkout/details_screen.dart<br>checkout/confirm_screen.dart<br>checkout/checkout_controller.dart | GET /services/{id}/slots<br>GET /me/order-drafts/{serviceId}<br>PUT /me/order-drafts/{serviceId}<br>DELETE /me/order-drafts/{serviceId}<br>POST /me/order-photos<br>POST /me/order-photos/{id}/confirm<br>DELETE /me/order-photos/{id}<br>POST /booking-requests | consumer<br>Note: Slots require consumer token | home_services.enabled | checkout_test.dart, checkout_controller_test.dart, checkout_backend_test.dart, checkout_golden_test.dart, booking_test.dart |
| (promo code: no V3 frame found) | Apply or release promo on an order (no Client UI found) | none found | POST /me/marketing/promo/quote (not called by app)<br>POST /me/marketing/orders/{orderId}/promo<br>DELETE /me/marketing/orders/{orderId}/promo | consumer<br>Note: Server only | none | none |
| Address list 81:12492; map 81:12569; addresses 81:29157; form 81:29208 | Manage addresses, pick on map | checkout/address_screen.dart<br>checkout/address_map.dart<br>shell/addresses_screen.dart<br>addresses/http_address_api.dart | GET /me/addresses<br>PUT /me/addresses/{id}<br>DELETE /me/addresses/{id}<br>GET /me/geo/search<br>GET /me/geo/reverse | consumer, guest<br>Note: No default-address flag | none | address_sync_test.dart, maps_test.dart |
| Order placed 81:12649 | Confirmation | checkout/order_placed_screen.dart | GET /booking-requests/{id} | consumer | none | checkout_test.dart |

## Order hub, actions, documents

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Hub waiting 81:17071; en route 81:17148/17225 | Track order; master location | orders/order_history_screen.dart<br>orders/master_location_card.dart | GET /me/orders/{id}<br>GET /booking-requests/{id}<br>GET /booking-requests/{id}/events<br>GET /booking-requests/{id}/master-location<br>GET /me/geo/route | consumer, guest<br>Note: Location only while en route and shared | none | orders_test.dart, orders_http_test.dart, orders_golden_test.dart |
| Estimate 81:17302; 81:22832; decline price 81:22885 | Approve or reject extra price | orders/estimate_screen.dart | GET /booking-requests/{id}/estimates<br>POST /booking-requests/{id}/estimates/{estimateId}/approve<br>POST /booking-requests/{id}/estimates/{estimateId}/reject | consumer | none | orders_test.dart |
| Confirm work 81:17374; result 81:22930 (checkbox 110:195166) | Review photos and stages, confirm completion | orders/work_result_screen.dart<br>orders/order_photos.dart | GET /booking-requests/{id}/work-report (not called by app)<br>GET /booking-requests/{id}/photos<br>GET /booking-requests/{id}/completion<br>POST /booking-requests/{id}/confirm-completion | consumer | none | orders_test.dart, states_orders_test.dart |
| Manage 81:22607; cancel 81:22684; reschedule 81:22766 | Cancel or reschedule | orders/order_sheets.dart<br>orders/orders_controller.dart | POST /booking-requests/{id}/cancel<br>POST /booking-requests/{id}/reschedule | consumer<br>Note: Reschedule blocked when HS direction off | home_services.enabled | orders_test.dart |
| History and documents 81:23243 | Timeline; estimate document and completion act | orders/order_documents.dart<br>orders/order_history_screen.dart | GET /me/orders/{id}/documents<br>GET /me/orders/{id}/documents/estimate | consumer<br>Note: Act is listed but has no open endpoint; no PDF | none | orders_test.dart |
| Declined/cancelled 81:17716; order not found 81:37267 | Terminal states | orders/history_placeholder.dart | GET /me/orders/{id} | consumer | none | states_orders_test.dart, recovery_test.dart |
| Orders list 81:23479/23584/23679/23767/23850/23916 | Active, completed, cancelled, empty, guest | orders/orders_screen.dart<br>orders/unified_orders.dart | GET /me/orders<br>B:GET /consumer/appointments | consumer<br>Note: Guest sees sign-in prompt | ZANGAR_BEAUTY_URL | orders_test.dart, orders_golden_test.dart, guest_test.dart |

## Payments (Direct Payment Mode)

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Method 81:22985; pay 81:23050; awaiting 81:17554; paid 81:17634 | Pay partner directly and claim "I paid" | payments/payment_screen.dart<br>payments/direct_payment_screen.dart<br>payments/order_payment_entry.dart | GET /me/payment-config<br>GET /me/orders/{id}/payment-options<br>POST /me/orders/{id}/payment-intents<br>POST /me/payments/{intentId}/claim<br>GET /me/payments/{intentId}<br>GET /me/orders/{id}/payment | consumer<br>Note: Mode from ZANGAR_PAYMENTS_MODE (default direct) | none | direct_payment_test.dart, direct_payment_shots_test.dart, payments_test.dart |
| Claim dialog 81:23098; rejected 81:23133; refund 81:23196 | Rejected claim; confirm or reject a return | payments/payment_detail_screen.dart<br>payments/direct_payment_status.dart | POST /me/payments/{intentId}/returns/{returnId}/confirm<br>POST /me/payments/{intentId}/returns/{returnId}/reject<br>POST /me/payments/{intentId}/cancel | consumer | none | direct_payment_test.dart |
| Online checkout 81:45406; success 81:45448; failed 81:45469 | Online mode (mock provider only; not live) | payments/online_payment_screen.dart<br>payments/payment_methods_screen.dart | POST /me/payments/{intentId}/confirm<br>GET /me/payment-methods<br>POST /me/payment-methods<br>DELETE /me/payment-methods/{id} | consumer<br>Note: ONLINE needs provider + owner approval | none | payment_transport_test.dart, payments_test.dart |
| payments 81:29931 | Payment history | payments/payment_history_screen.dart | GET /me/payments | consumer | none | payments_test.dart, states_payments_security_test.dart |

## Disputes, chat, reviews, support

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Dispute form 81:23353; thread 81:23420; dispute state 81:17785 | Open dispute, messages, photos, cancel | disputes/thread_screens.dart<br>disputes/thread_controller.dart | GET /booking-requests/{id}/disputes<br>POST /booking-requests/{id}/disputes<br>GET /booking-requests/{id}/disputes/{disputeId}/messages<br>POST /booking-requests/{id}/disputes/{disputeId}/messages<br>POST /booking-requests/{id}/disputes/{disputeId}/photos<br>POST /booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/confirm<br>POST /booking-requests/{id}/disputes/{disputeId}/cancel | consumer | none | threads_test.dart |
| Chat 81:23975/24025/24075 | Order chat with the assigned master; closed state | orders/order_chat_route.dart<br>orders/order_chat.dart<br>orders/chat_services.dart | GET /booking-requests/{id}/chat<br>POST /booking-requests/{id}/chat/messages<br>PUT /booking-requests/{id}/chat/receipts | consumer<br>Note: Text only; needs assigned specialist | none | order_chat_test.dart, order_chat_shots_test.dart |
| Review form 81:24118; sent 81:24215; my reviews 81:24237 | Rate, photos, list own reviews | orders/review_screen.dart<br>orders/review_controller.dart<br>account/reviews_screen.dart | POST /booking-requests/{id}/review<br>GET /booking-requests/{id}/review<br>POST /me/review-photos<br>POST /me/review-photos/{id}/confirm<br>DELETE /me/review-photos/{id}<br>GET /me/reviews | consumer<br>Note: One review per order; no edit endpoint | none | orders_test.dart, account_test.dart |
| Support hub 81:30003; create 81:30060; tickets 81:30131; thread 81:30181; FAQ 81:30229 | Contact support with photos; FAQ | shell/support_screen.dart<br>shell/support_create_screen.dart<br>shell/support_center.dart<br>shell/support_faq_screen.dart | GET /me/support-requests<br>PUT /me/support-requests/{id}<br>GET /me/support-requests/{id}/messages<br>POST /me/support-requests/{id}/messages<br>POST /me/support-requests/{id}/photos<br>POST /me/support-requests/{id}/photos/{photoId}/confirm | consumer<br>Note: V3 FAQ link to support form is a new entry point | none | support_test.dart, support_header_test.dart |

## Profile and account

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Profile 81:28711/28862/29009; edit 81:29102 | Profile, avatar, guest profile | shell/profile_tab.dart<br>shell/edit_profile_screen.dart<br>shell/guest_profile.dart<br>account/avatar_sheet.dart | GET /me/profile<br>PUT /me/profile<br>POST /me/profile/avatar<br>POST /me/profile/avatar/{id}/confirm<br>DELETE /me/profile/avatar | consumer | none | profile_test.dart, account_test.dart |
| Favorites 81:29286 | Favourite services (salons only with Beauty) | favorites/favorites_screen.dart<br>favorites/favorites_controller.dart<br>beauty/favorites_view.dart | GET /me/favorites<br>B:GET /consumer/favorites/salons | consumer<br>Note: No list endpoint for favourite masters found (shown via Home "my masters") | home_services.enabled, beauty.enabled, ZANGAR_BEAUTY_URL | favorites_test.dart, favorite_semantics_test.dart |
| Notifications 81:29339; settings 81:29617 | Feed, read, preferences, push device | shell/notifications_screen.dart<br>account/notification_settings_screen.dart | GET /me/notifications<br>POST /me/notifications/read<br>GET /notifications/preferences<br>PUT /notifications/preferences<br>PUT /notifications/devices | consumer, consumer/business/pro/control | none | notifications_test.dart, push_fan_out_test.dart |
| Settings 81:29413; language 81:29525; theme 81:29570 | Local preferences | shell/settings_screen.dart<br>shell/language_settings_screen.dart<br>shell/theme_settings_screen.dart | none (no REST call) | n/a<br>Note: Device only | none | i18n_completeness_test.dart |
| Marketing consent 81:29657 | Opt in or out of marketing | marketing/consent_screen.dart | GET /me/marketing/consent<br>PUT /me/marketing/consent | consumer | none | marketing_consent_test.dart |
| (referral: no V3 Client frame found) | Referral code | marketing/referral_screen.dart | GET /me/marketing/referral<br>POST /me/marketing/referral/attach | consumer | none | marketing_growth_test.dart |
| Privacy 81:29716; legal 81:29783; delete 81:29813 | Privacy, draft legal texts, account deletion | account/privacy_screen.dart<br>legal/legal_screen.dart<br>legal/delete_account_screen.dart | GET /me/account-deletion<br>POST /me/account-deletion<br>DELETE /me/account-deletion | consumer | none | legal_test.dart, account_test.dart |
| Security 81:29852; passkeys row | Sessions, passkeys list/remove, app lock | security/security_screen.dart<br>security/security_controller.dart | GET /me/security/sessions<br>DELETE /me/security/sessions<br>DELETE /me/security/sessions/{sessionId}<br>GET /me/security/credentials<br>DELETE /me/security/credentials/{credentialId} | consumer/control<br>Note: Passkey creation is Keycloak in system browser | none | security_test.dart, app_lock_wiring_test.dart |

## System states

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Home loading 81:36869, error 81:36954, offline 81:37016/37122, stale 81:37146, direction closed 81:37211, session expired 81:37244, unsaved 81:37300 | Loading, error, offline, expired session, closed direction, leave guard | home/offline_categories.dart<br>verticals/direction_closed.dart<br>ui/async_view.dart<br>ui/unsaved_guard.dart | none (no REST call) | n/a<br>Note: 403 feature_disabled from server | none | offline_categories_test.dart, direction_closed_test.dart, unsaved_guard_test.dart, recovery_test.dart |

## V3.1 gaps and proposed frames

- Biometric sign-in setting on Security (CL-HS-038/040): the accepted frame `127:104502` does not draw it. The app keeps the row (without it an enabled lock cannot be turned off). Proposed by ZANGAR-FIGMA at ZANGAR-ORCHESTRATOR's request; **RU light accepted by the owner 2027-01-02** (relayed by ZANGAR-ORCHESTRATOR; other variants not shown to the owner): RU `9664:179063`, RU Dark `9664:179130`, KK `9664:179197`, KK Dark `9664:179264`, EN `9664:179331`, EN Dark `9664:179398` (texts from `packages/zangar_app_lock`, not wired into the prototype).

## Beauty booking (not active in Production)

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| Catalog 81:37335; filters 81:37408; salon 81:37468/37554/37636/37710 | Find salon, view services, masters, reviews | beauty/catalog_screen.dart<br>beauty/filters_sheet.dart<br>beauty/salon_screen.dart | B:GET /public/categories<br>B:GET /public/salons<br>B:GET /public/salons/{id}<br>B:GET /public/salons/{id}/reviews<br>B:GET /public/salons/{id}/specialists<br>B:PUT /consumer/favorites/salons/{id}<br>B:DELETE /consumer/favorites/salons/{id} | guest, consumer<br>Note: Public reads are guest | beauty.enabled, ZANGAR_BEAUTY_URL | beauty_test.dart, beauty_shots_test.dart |
| Time 81:37805; confirm 81:37901; slot taken 81:37950; pending 81:37989 | Book a visit | beauty/slot_picker.dart<br>beauty/confirm_screen.dart<br>beauty/booking_draft.dart | B:GET /public/salons/{id}/slots<br>B:GET /public/salons/{id}/next-slot<br>B:GET /catalog/services/{id}/slots<br>B:POST /consumer/appointments | guest, any, consumer<br>Note: Confirm is gated by AuthGuard | beauty.enabled, ZANGAR_BEAUTY_URL | beauty_test.dart |
| Completed 81:38049; disputed 81:38120; reschedule 81:38174; cancel 81:38233; review 81:38278; orders 81:38348 | Manage visit, pay, confirm, review | beauty/appointment_screen.dart<br>beauty/appointment_actions.dart<br>beauty/payment_section.dart<br>beauty/reschedule_screen.dart<br>beauty/review_screen.dart | B:GET /consumer/appointments/{id}<br>B:GET /consumer/appointments/{id}/cancellation-policy<br>B:POST /consumer/appointments/{id}/cancel<br>B:GET /consumer/appointments/{id}/reschedule-slots<br>B:POST /consumer/appointments/{id}/reschedule<br>B:GET /consumer/appointments/{id}/payment<br>B:PUT /consumer/appointments/{id}/payment<br>B:POST /consumer/appointments/{id}/payment/claim<br>B:POST /consumer/appointments/{id}/confirm-completion<br>B:POST /consumer/appointments/{id}/review | consumer | ZANGAR_BEAUTY_URL, beauty.enabled | beauty_test.dart |
| Master invite code 81:38425 | Accept specialist invite in Client | beauty/invite_screen.dart | B:POST /pro/invite/accept | consumer/pro | beauty.enabled, ZANGAR_BEAUTY_URL | beauty_test.dart |
| (contact privacy row) | Erase name/masked phone held by salons | beauty/hide_contact_row.dart | B:DELETE /consumer/client-contact | consumer | ZANGAR_BEAUTY_URL | beauty_test.dart |
