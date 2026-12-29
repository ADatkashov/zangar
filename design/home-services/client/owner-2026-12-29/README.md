# Client: owner references (received 2026-12-29)

Owner's original images. `../v2/` stays the current primary Client reference (owner, 2026-12-29: V2 is not old); these
images add detail for their screens. Where they disagree with V2, follow V2 and record the difference. The two Beauty
screens of the same batch are in `design/beauty/client/owner-2026-12-29/`.

| File | Screen |
|---|---|
| `home.jpg` | Home with both directions: city, search, Home and Beauty cards, payment banner, quick picks, popular nearby |
| `home-evolution.jpg` | Concept sheet: two services now, trust blocks lower on Home, 8+ services later (future verticals are not built) |
| `home-repair-category.jpg` | «Дом и ремонт»: search, category tiles, «Нужно сегодня?» banner, filter chips, service grid |
| `service-detail.jpg` | Home Services service card: gallery, badges, payment note, what is included, master, reviews, price and «Выбрать время» |

Demo data in the pictures is not product data (AGENTS.md).

## Comparison with V2 (done 2026-12-29, both rendered side by side)

The images show the same screens as the V2 prototype with a more finished visual treatment. Rule: V2 decides structure and
behaviour; the images decide visual detail where V2 and the picture show the same element.

| Screen | V2 | Image | Build |
|---|---|---|---|
| Salon tabs | filled pills | underline | underline |
| Salon services | several services, «✓ / +» | one selected, round check | several services (backend takes 1..10), round check |
| Salon master | «Выберите мастера» row before the time | not shown | keep the row (backend takes `specialistId` or any) |
| Salon day chips | weekday over number | «Вс 27» in one line | V2 |
| «Красота» filters button | inside the search field | separate round button | image |
| «Красота» quick chip | none selected | «Сегодня свободно» selected | none selected by default (backend `availableToday`) |
| Home header | «ZANGAR◆», theme button | «Z ZANGAR», no theme button | keep the app's current brand mark; theme stays reachable |
| Home lower part | «Рекомендуем вам» | cut off | V2 |
| Service card reviews | name and text | plus date and photo | date and photo only if the API returns them |

In both: verified mark, district, free times in list cards, «Выполнено N раз», master experience, «Дома» and «Написать»
for a salon are shown only where the backend provides the data; otherwise they are absent and recorded as a deviation.
