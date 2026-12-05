# Component library (derived from the exported Client screens)

Every component below appears in at least one exported PNG; states marked "not designed" are gaps. Tokens: see TOKENS.md. Flutter names are proposals.

| Component | Seen in | States designed | States missing | Flutter proposal |
|---|---|---|---|---|
| App bar (back, title, optional action) | all non-root screens | default | title alignment differs (HS-003 right, others left/centre): fix = left-aligned; scrolled elevation | `ZangarAppBar` |
| Bottom navigation (Главная, Каталог, Заказы, Профиль) | HS-001, 017, 025 | selected pill | badge count, dark | `NavigationBar` themed |
| Primary button | HS-008, 014, 015, 016 | enabled, disabled (HS-008) | loading, pressed, focus | `FilledButton` |
| Secondary (outlined) / text button | HS-019, 015 | enabled | disabled, loading | `OutlinedButton`, `TextButton` |
| Destructive button | HS-022 | enabled | loading | `FilledButton` + danger colour |
| Service card (icon, title, hint, price, chevron) | HS-003, 004, 005 | default | pressed, loading skeleton, long-text wrap | `ServiceCard` |
| Category tile | HS-002 | default | pressed, skeleton | `CategoryTile` |
| Search field | HS-005 | focused with value, clear | empty, no results, error | `SearchBar` |
| Chip (filter/choice) | HS-006 | selected, unselected | disabled | `ChoiceChip` |
| Radio row | HS-006 | selected, unselected | disabled | `RadioListTile` |
| Range slider | HS-006 | single thumb (defect) | two-thumb range, disabled | `RangeSlider` |
| Bottom sheet (handle, title, close, sticky actions) | HS-006, 022 | open | keyboard open | `showModalBottomSheet` |
| Status pill (icon + text) | HS-017, 019, 021, 023 | pending, confirmed, declined, cancelled, completed (future) | unify icons across screens | `StatusPill` |
| Timeline (steps) | HS-019, 018 | done, current, upcoming | failed step | `StatusTimeline` |
| Info/error banner (soft amber) | HS-015 | warning | success, info (indigo), dismiss | `InlineBanner` |
| "Скоро" pill + info card (future marker) | HS-009, 011, 026, 027, 028 | default | — | `FutureBadge`, `FutureNotice` |
| List row with chevron (settings) | HS-025 | default, with tag | with value (done), toggle | `ListTile` |
| Date strip / time-slot chip | HS-012/013 | selected, busy | loading, no slots, error | `DayStrip`, `SlotChip` |
| Text field (address, comment) | HS-008, 010 | filled | error, focus, counter | `TextFormField` themed |
| Summary card (label/value rows) | HS-014, 015, 019 | default | skeleton | `SummaryCard` |
| Empty state (illustration optional, message, action) | — | NOT DESIGNED | all | `EmptyState` |
| Error screen / retry | HS-015 (submit only) | NOT DESIGNED for lists | all | `ErrorState` |
| Skeleton loader | — | NOT DESIGNED | all | `Skeleton` |
| Toast/snackbar | — | NOT DESIGNED | all | `SnackBar` themed |
| Dialog (confirm) | HS-022 is a sheet | — | alert dialog | `AlertDialog` |

Rules
- Future markers: any screen or control without a backend contract must show `FutureBadge` and be listed in BACKEND_CAPABILITY_MATRIX.md; never ship as active.
- One status-pill component for all lists and details; colours from TOKENS.md.
- No component depends on ratings, reviews, master names, payments or photos in the current scope.
