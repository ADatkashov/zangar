# ZANGAR Client V3: UX audit and research (2026-12-30)

## 1. Evidence
- Current UI rendered at 400x800 dp @2x from `apps/zangar_client/test/{design,home_design,beauty,account,order_chat,direct_payment}_shots_test.dart`
  (`ZANGAR_SHOTS`, `ZANGAR_FONTS`, `ZANGAR_DESIGN_FONTS`; `ZANGAR_PHOTOS` for Home). Names below in `code` are those captures.
  Data is test fixtures and photos are placeholders, so artwork quality is not judged from them.
- Real DEV: `design/verification/client/dev-2026-12-22/`, `dev-2026-12-24/`. These are older than the current code.
- Not checked: KK/EN layouts, real devices, screen readers. No user research or analytics exist; severities are expert judgement.

## 2. Main tasks today (signed in; typing not counted)
| Task | Path | Taps / screens |
|---|---|---|
| Order a home service | Home card → details → «Заказать» → time field → day → slot → Далее → address row → saved address → Далее → Отправить | 9-10 / 5 + 2 sheets |
| Same, as guest | «Заказать» → sign-in sheet → phone → SMS code → then the path above | +3 taps, +2 screens, before any time or total |
| Book beauty | Home «Красота» → salon → service → (master) → day → slot → Записаться → Подтвердить | 7 / 4 |
| See active order, write to master | Home active card → history → «Связаться» | 2 / 3 |
| Repeat a past order | scroll Home to «repeat» block (order set by Control), or Orders → Завершённые → order | scroll + 1-3 |
| Manage cancel/reschedule | Orders → order → «Управлять» → action → form → send | 5+ / 4 |

## 3. UX problems
Severity: P1 blocks or seriously slows a main task, P2 significant, P3 polish.

| # | Sev | Problem | Evidence |
|---|---|---|---|
| 1 | P1 | Home is a stack of promos. At 400x800 the first screen holds header, city, search, active order, one direction card and pay banner; categories and services are below the fold. Three large purple/lilac blocks compete (direction, «Оплата после работы», hero banner); «0% комиссии» appears twice. | `01-home`, `home-light` |
| 2 | P1 | Home is very long and uniform: up to ~10 sections of identical 2-column grids. Repeat, masters and offers have no priority. | `home-dark` |
| 3 | P1 | Home Services checkout is long: time is hidden behind a field and sheet, saved address is not preselected (only a server draft fills it), confirm re-shows editable description and photos. | `04-checkout-details`, `05-checkout-address`, `32-checkout-confirm`; `checkout_controller.dart` |
| 4 | P1 | Sign-in wall at «Заказать», before time and address. | `service_details_screen.dart:169`, `auth_guard.dart`; slots are not in the public matcher of `SecurityConfig` |
| 5 | P1 | Large text is capped at 1.2x on Home and Services hub (WCAG 1.4.4 asks 200%). Home also scales type with screen width. | `super_home.dart:125`, `services_hub.dart:32` |
| 6 | P2 | The Services tab repeats Home (search, direction cards, pay banner, categories). With one active direction (Beauty is off in Production) it is an extra step to the catalog. | `services_hub.dart`, `02-catalog` |
| 7 | P2 | Two products in one app: beauty picks service, master, day and slot inline on one screen; home services uses a 4-step wizard with sheets. Order cards, detail screens and favourites also differ. | `salon-booking-light`, `04-checkout-details`, `orders-light` vs `07-orders`, `visit-light` |
| 8 | P2 | Stepper reads wrong: the current step shows a check mark like a finished one. | `04-checkout-details`, `05-checkout-address` |
| 9 | P2 | Order tracking is spread over history, chat, estimate and result screens. The Home active card shows only title and status (no master, time, unread or required action). History puts the timeline above everything, so actions are one dock button plus scroll. | `01-home`, `11-order-history`, `12-estimate` |
| 10 | P2 | Search is split into Services / Masters / Companies tabs and a separate beauty search. A guest cannot search both directions at once. | `31-search`, `catalog-light` |
| 11 | P2 | Small grey text: support card, step labels, nav labels and card meta are about 10-11 sp on tinted surfaces. Contrast not measured. | `07-orders`, `04-checkout-details` |
| 12 | P2 | Weak imagery and trust: list rows without a photo fall back to the same briefcase icon; categories are icon chips; «Пока нет отзывов» repeats on every DEV category. | `31-search`, `07-orders`, `client-catalog-all.png` |
| 13 | P2 | Visit and summary screens are stacks of equal bordered boxes; status, time and address have no hierarchy. | `visit-light`, `confirm-light` |
| 14 | P3 | Headers are inconsistent (centred title + boxed back, left title + plain arrow, logo hero); buttons mix gradient and flat. | `34-settings`, `41-support-hub`, `19-addresses`, DEV `client-details.png` |
| 15 | P3 | Offline Home shows an empty city chip and keeps the pay banner above the error. | `49-offline-home` |
| 16 | P3 | DEV catalog contains a junk service («зангар» with a screenshot as photo): content moderation matter, not UI. | `dev-2026-12-22/client-catalog-1-plumbing.png` |

Keep: guest browsing, inline beauty booking, direct-payment explanations, honest empty states, map address picker, order chat.

## 4. Principles from research
| Principle | Source |
|---|---|
| Field count affects checkout usability more than step count; prefill, hide optional fields behind links. (E-commerce research, applied here by analogy.) | [Baymard](https://baymard.com/blog/checkout-flow-average-form-fields) |
| Offer account creation late; do not ask for it before the user sees value. | [Baymard](https://baymard.com/blog/checkout-flow-average-form-fields), [NN/g login walls](https://www.nngroup.com/articles/login-walls/) |
| 3-5 persistent bottom destinations; hidden items are missed. | [NN/g mobile navigation](https://www.nngroup.com/articles/mobile-navigation-patterns/) |
| Super app: one shared navigation and component language across mini apps; show features in context. | [web.dev mini apps](https://web.dev/articles/mini-apps/mini-app-about), [Miquido](https://www.miquido.com/blog/super-app-design/) |
| Service before specialist, with «any available» (practitioner guidance, not measured). | [Affective](https://weareaffective.com/learning-centre/how-should-i-design-apps-for-beauty-and-salon-businesses), [Cal.com](https://cal.com/scheduling/beauty/salons) |
| Show the full price before commitment. | [Sharetribe booking flow](https://www.sharetribe.com/academy/design-booking-flow-service-marketplace/) |
| Status should be available on demand and pushed when it changes. | [NN/g status trackers](https://www.nngroup.com/videos/status-trackers/) |
| Targets at least 24x24 CSS px (AA); we take 48x48 dp for primary and list controls. | [WCAG 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum) |

## 5. V3 information architecture
Bottom bar (4): **Главная · Поиск · Заказы · Профиль**.
- «Сервисы» tab is replaced by «Поиск»: one search field, direction switch (hidden when only one direction is available), categories
  with photos when the field is empty, results grouped Services / Masters / Companies or Salons as chips, not separate screens.
  This revisits the earlier V2 «Сервисы» tab decision, so it needs the owner's approval; fallback: keep the tab and merge search into it.
- Directions live on Home as two compact entries; a disabled direction takes no space and the layout does not look empty.
- Notifications stay in the Home header; favourites, addresses, payments, reviews, support stay in Profile.

Home order: header (city, bell) → search → **live order card** (only if any) → categories with photos → «Повторить» (returning users)
→ one banner carousel → popular → masters → remaining Control-ordered blocks. Control still controls the section list; the client
fixes the top four zones. Payment and «0%» become one quiet line, not a banner.

### Redesigned flows
- **Order (home service)**: details → one checkout screen with When (day strip + slots inline), Where (preselected address, map only
  to change it), What (description and photos, optional, collapsed), price line, sticky «Отправить». Target 4 taps from Home with a
  saved address and today's slot (card, Заказать, slot, Отправить); 2 screens.
- **Guest**: browse, pick slot, type address; sign in (6-digit OTP, ADR-009) on «Отправить», then submit the kept selection.
- **Beauty booking**: keep inline; use the same day strip, slot chip, sticky bar and summary components as home services.
- **Order hub** (one screen for both directions): status headline and next expected step, one primary action by state (approve
  estimate / confirm work / pay / rate), master with chat, map only while location is shared, then details, photos, documents,
  timeline collapsed. Cancel, reschedule, dispute under «Управлять».
- **Repeat**: «Повторить» on Home and completed orders opens checkout with service and address prefilled.
- Text scales to 200%: grids collapse to one column, no width-based type scaling.

## 6. Key screens to design first
| # | Screen | Content priority | Real data |
|---|---|---|---|
| 1 | Home (guest, returning, with active order) | city, search, live order, categories, repeat, offers | `GET /me/home`, `/me/orders?tab=active`, `/verticals` |
| 2 | Search / catalog | field, direction, categories, filters, results | `/me/catalog/services\|masters\|companies`, `/me/catalog/categories`, `/public/salons` (beauty) |
| 3 | Service details | photos, title, price type, next step, included, warranty, specialist, reviews | `ServiceDetails`, `/me/catalog/services/{id}/reviews` |
| 4 | Checkout (one screen) | slot, address, price, optional details | `/services/{id}/slots?date`, `/me/addresses`, `/me/geo/search`, `POST /booking-requests` |
| 5 | Order hub | status, action, master/chat, map, estimate, pay | `OrderDetail` (events, actions, master), `master-location`, chat, estimates, payment options |
| 6 | Orders list | required action first, then time, status, price, unread | `OrderCard` (`unreadChatMessages`, `paymentState`, `stages`) + beauty appointments |
| 7 | Salon + booking | cover, rating, services, master, slot, total | current beauty endpoints; Beauty stays off in Production |
| 8 | Sign-in at commitment | reason, phone, 6-digit code, return to selection | existing `zangar_identity` flow |
| 9 | Profile | identity, addresses, favourites, payments, support, settings | existing `/me` endpoints |

Each with loading, empty, error, offline, light/dark, RU/KK/EN.

### Variants to compare
- Home: (A) search-first with photo categories; (B) direction-first with two large photo cards; (C) activity-first feed.
- Checkout: (A) single screen with inline blocks; (B) 3 steps with sticky summary; (C) single screen, collapsed rows opening sheets.
- Order hub: (A) status hero + action; (B) map-first; (C) timeline-first (current).
Criteria: taps to goal, primary action visible without scrolling at 360x640, one-thumb reach, survives 200% text and KK strings,
works with no photo / one direction, needs no missing data. Record scores and the winner.

## 7. Visual direction (to test in Figma)
One indigo accent for actions only; neutral warm-white/near-black surfaces; per-direction tint only on imagery and chips. Real
photography as the emotional layer (owner-approved or partner-uploaded, no new paid stock). One type family (owner to confirm Inter
or Manrope), body 16, minimum 12. One header pattern, one button style, one card radius. Motion: card-to-detail transition, slot
selection haptic, status change; respect reduced motion.

## 8. Backend changes
| Change | Needed for | Status |
|---|---|---|
| Public read of `/services/{id}/slots` with rate limit, or else keep slot choice behind sign-in | guest picks time before sign-in | **Required** for that flow only; security review |
| Keep the guest selection locally until sign-in (draft endpoint needs an account) | same | client only |
| Preselected address: last used / default flag in `AddressView` | checkout | optional (client can take the last saved) |
| Next available slot on service or salon card | «сегодня 14:00» in lists | optional; do not show without it |
| Unified search across directions | one result list | optional (client can call both) |
| Category and banner images managed in Control | photo categories on Home/Search | optional; else bundled owner-approved artwork |
| ETA for the master | «приедет через N мин» | optional; only coordinates exist, show no ETA |
| Client voice call to master | call button | not available; show chat only |

## 9. Open owner decisions
Tab change to «Поиск»; font; logo asset; whether guest slot selection is worth the public endpoint; source of photography.
