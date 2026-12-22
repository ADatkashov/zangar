# Screen 63 - Pro rating
No dedicated capture yet; the rating summary is the header card of the reviews list (61, 4.7 stars + review count). Reference has a standalone rating block with breakdown; breakdown by stars exists only as filter counts. Status stays AUDITED (not reviewed).

# Inspected (round 1b)
Reference: full "Мой рейтинг" screen (tabs Профиль/Отзывы/Статистика, 4,9 with laurels, 127 reviews, 98% recommend, "Надёжный специалист", rating distribution bars, rating dynamics chart, Все отзывы). App: the average rating (ratingAvg) appears in the profile header and the reviews screen only. The contract exposes no distribution, recommend share, trust label or time series, so those blocks are an honest absence (backend gap, not invented). A client-side distribution from the loaded reviews page would be partial, so it is not drawn. Status stays AUDITED (BLOCKED_BY_BACKEND for the stats blocks).
