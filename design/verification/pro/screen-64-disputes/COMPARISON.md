# Screen 64 - My disputes
Round 1 audit (capture pro64). Very close: title, 3 cards with order number, status badge, reason, date, chevron. Deviations: reference subtitle 'Споры по моим заказам' absent; reference has big header + bottom nav on Главная tab, app list is a pushed screen with back. Status stays AUDITED (candidate for DESIGN_LOCAL_VERIFIED after a second round).

## Round 2 (compare + fix, 2026-12-22)
Note: row 64 is DisputesScreen (lib/ui/disputes_screen.dart), not ReviewsScreen. Fixed deltas: added the reference subtitle `Споры по моим заказам` (3 languages, `disputesSubtitle`); card extracted to lib/ui/dispute_list_card.dart with title 20 px, reason bodyLarge, date with year (`22 янв 2025, 14:20`, as in the reference), larger date icon/chevron, more card padding; badge/title row wraps instead of truncating at 320 dp / 200 % text.
Evidence: compare-round2-a.png (after round-2 typography, badge adjacent), compare-round2-final.png (badge right aligned), after-512.png, after-320-200pct.png (title and badge wrap, reason keeps its existing 2-line limit).
Kept deviations: status badge stays the shared ZStatusBadge (outlined with icon: design-system rule that colour never carries status alone) versus the reference's solid tint pill without icon; back arrow/centered title/bottom nav come from the app shell (screen is a pushed route, reference is shown on the Главная tab); reference card shadow vs ZCard outline. Status candidate DESIGN_LOCAL_VERIFIED after owner review.

## Round 3 (evidence compare-round3.png)
Delta fixed: the trailing chevron is now vertically centred on the card's right edge like the mock (was on the date row). Remaining: shared outlined status badge with icon, ZCard outline vs the mock shadow, back/title/bottom nav belong to the app shell.

## Round 4 (2026-12-24, evidence compare-round4.png: reference | capture | overlay)
Re-captured and compared again; no code change.
Verdict: PASSED visual comparison with recorded deviations.
Remaining: shared outlined status badge with icon (status is never colour-only); card outline instead of shadow; title alignment; back arrow and bottom nav come from the shell (the capture renders the screen as root).
