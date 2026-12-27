# Screen 63 - Pro rating
No dedicated capture yet; the rating summary is the header card of the reviews list (61, 4.7 stars + review count). Reference has a standalone rating block with breakdown; breakdown by stars exists only as filter counts. Status stays AUDITED (not reviewed).

# Inspected (round 1b)
Reference: full "Мой рейтинг" screen (tabs Профиль/Отзывы/Статистика, 4,9 with laurels, 127 reviews, 98% recommend, "Надёжный специалист", rating distribution bars, rating dynamics chart, Все отзывы). App: the average rating (ratingAvg) appears in the profile header and the reviews screen only. The contract exposes no distribution, recommend share, trust label or time series, so those blocks are an honest absence (backend gap, not invented). A client-side distribution from the loaded reviews page would be partial, so it is not drawn. Status stays AUDITED (BLOCKED_BY_BACKEND for the stats blocks).

## Round 2 (2026-12-24, evidence compare-round2.png: reference | capture | overlay)
This round built the missing screen (lib/ui/rating_screen.dart); the earlier note «no capture» is obsolete. It uses the server average and count, and a per-star distribution counted from the loaded reviews, drawn only when they are the complete published set (hidden past the 200 cap); «Все отзывы (N)» returns to the list. Captures also checked at 320 dp / 200 % and dark.
Verdict: NOT passed as a full-screen match: the mock's tabs Профиль/Статистика, «98% рекомендуют», «Надёжный специалист», the info (i) and the rating-history chart have no Pro contract data and are absent; laurel art is not drawn.
