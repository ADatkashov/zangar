# ZANGAR V3 component library

Figma file `7kPoFF8gwuCOJSOe2rkZzU`: pages `V3 — Foundations` (`70:2`) and `V3 — Components` (`70:3`).
Built 2026-12-30. Design only: not prototyped, not tested with users, not implemented in Flutter.

## Use in a screen script

1. Load the `figma:figma-use` skill.
2. Paste all of `design/figma/build/30-v3-lib.js` at the top of the `use_figma` code, then your screen code.
3. Work on your own page. Do not edit the two library pages; ask for a component change instead.
4. Call `await done()` before returning or screenshotting.

Helpers: `screen(app, mode, name)`, `add(parent, ...)`, `F(opts, ...)`, `T(text, style, color, opts)`,
`I(icon, color, size)`, `C(name, variant, props, opts)`, `setp(instance, props)`, `sub(node, layer)`,
`photo(node, image, layer)`, `sheet(screen, {title, sub}, ...content)`, `scrim(screen)`, `table(cols, rows)`,
`sidebar(label)`, `theme(frame, app, mode)`.

Nested buttons and tags: `setp(sub(card, 'primary'), {Label: 'Подтвердить'})`.

Rules:

- Pass every visible string as a property (RU, KK and EN). Property defaults are shared by all variants of a set.
- Colours, radii and spacing come from variables; do not paint raw hex except on photos.
- Modes: Client uses `Client Light/Dark` and shape `Client`; Business, Pro and Control use `Work Light/Dark` and `Work`.
  `screen()` and `theme()` set both.
- Navigation is the last child of the screen and takes its own space. Never float it over content.
- One primary button per screen, in the bottom zone.

## Variables and styles

- `V3/Color` (`color/*`, 4 modes), `V3/Shape` (`radius/*`, Client and Work), `V3/Space` (`space/*`).
- Text styles `V3/*` in Golos Text: display-xl 38, display 46, headline 30, title 22, section 19, subtitle 16,
  body 15, body-strong 15, label-lg 16, label 14, caption 13, caption-strong 13, micro 12, micro-strong 12.
  `₸` and Kazakh letters render in Regular, Medium, SemiBold and Bold (checked in Figma).
- Effects: `V3/elevation/card`, `overlay`, `dock`.
- Icons: `V3/Icon/<name>`, 24 px, 1.6 stroke. Names are the V2 set plus `star-filled`.

## Components (`V3/<name>`)

| Component | Properties and variants |
| --- | --- |
| Logo | App=Client, Business, Pro, Control |
| Button | Label, Show icon, Icon; Style=Primary, Secondary, Tonal, Text, Danger; State=Default, Pressed, Disabled, Loading; Size=L (56), M (48) |
| IconButton | Icon, Show badge; Style=Plain, Tonal, OnImage |
| Chip | Label, Show icon, Icon, Show count, Count; State=Default, Selected, Disabled |
| Input | Label, Value, Show icon, Icon, Show helper, Helper; State=Empty, Filled, Focused, Error, Disabled |
| Search | Text, Show filter; State=Empty, Filled |
| OTP | State=Empty, Filled, Error (6 cells) |
| Toggle | On=True, False |
| Checkbox | Type=Checkbox, Radio; Checked=True, False |
| Segmented | Label 1-3; Items=2, 3; Active=1, 2, 3 |
| StatusTag | Label (always set it), Show icon; Tone=Neutral, Info, Success, Warning, Danger |
| Rating | Value, Count, Show count; Type=Inline, Input |
| Divider | none |
| StatusBar | OnImage=False, True |
| AppBar | City (Home), Title, Chip, Show chip, Show action; Type=Home, Root, Back, OnImage |
| SectionHeader | Title, Action, Show action |
| NavBar/Client | Label 1-4; Active=1-4: Главная, Поиск, Заказы, Профиль |
| NavBar/Pro | Label 1-4; Active=1-4: Сегодня, Расписание, Доход, Профиль |
| NavBar/Business | Label 1-5; Active=1-5: Сегодня, Заказы, График, Команда, Бизнес |
| NavBar/Control | Label 1-5; Active=1-5 (phone Control) |
| CountBadge | Count |
| SidebarItem | Label, Icon, Show count; State=Default, Active |
| Control/Sidebar | use sidebar('label') from the helper |
| Control/TopBar | Title, Direction, Initials (set w:'fill') |
| HeroCard | Headline; photo is fills[0] (keep the scrim fill) |
| CategoryCard | Title, Meta, Show meta; layer `photo` |
| CategoryCircle | Title; layer `photo` |
| ServiceCard | Title, Price; layer `photo`; nested `rating` |
| LiveOrderCard | Icon, Title, Meta; Tone=Inverse, Soft |
| NoticeLine | Icon, Text |
| PriceBar | Title, Meta; nested `button` |
| Avatar | Initials; Size=40, 56; Type=Initials, Photo (layer `photo`) |
| ListRow | Title, Subtitle, Show subtitle, Trailing, Show trailing, Show chevron, Icon; Leading=None, Icon, Avatar, Thumb (layer `photo`); nested `avatar` |
| OrderCard | Time, Title, Price, Show price, Meta; Actions=None, One, Two; nested `tag`, `primary`, `secondary` |
| MasterRow | Name, Meta, Busy note; State=Default, Selected, Busy; nested `avatar` |
| SummaryLine | Label, Value; Type=Default, Total |
| TimelineItem | Title, Time, Show time; State=Done, Current, Next |
| RequestCard | Kind, Title, Price, Meta, Suggestion, Show suggestion; Urgency=Normal, Urgent; nested `countdown`, `primary`, `secondary` |
| JobCard | Number, Time, Title, Address, Client, Client note; nested `tag`, `avatar`, `chat`, `call` |
| StageBar | Caption 1-5 (the one matching Stage is shown); Stage=1-5 |
| SlideAction | Label Idle, Label Dragging, Label Armed, Label Done, Label Disabled; State=Idle, Dragging, Armed, Done, Disabled |
| KPI | Label, Value, Note, Show note; Tone=Neutral, Warning, Danger, Success |
| DayChip | Weekday, Day; State=Default, Selected, Disabled |
| TimeSlot | Time; State=Default, Selected, Busy |
| CalendarCell | Day, Show dot; State=Default, Today, Selected, Disabled |
| LaneHeader | Name, Count (Master) or Unassigned name, Unassigned count; Type=Master, Unassigned |
| DayEvent | Time, Title, Reason; Kind=Confirmed, Pending, Blocked, Free, Unassigned (width 112, set h: 60 min = 72) |
| NowLine | place with abs |
| SheetHeader | Title, Subtitle, Show subtitle; use sheet() from the helper |
| Dialog | Title, Body (Default) or Destructive title, Destructive body; Type=Default, Destructive; nested `primary`, `secondary` |
| Snackbar | Text, Action, Show action |
| Banner | Title/Text/Icon per tone (`Title Warning`, ...); Tone=Info, Warning, Danger |
| State/Empty, State/Error, State/Offline | Icon, Title, Body, Show button; nested `button` |
| State/NoAccess | Icon, Title, Body |
| State/Loading | skeleton |
| TableCell | Text, Sub; Type=Head, Text, TwoLine, Status, Checked, Unchecked, Action; use table() from the helper |
| FilterChip | Label (Default) or Active label; State=Default, Active |
| QueueItem | Ref, Title, Meta, Amount, Show amount; State=Default, Selected, Overdue; nested `age` |

## Reference assemblies (on `V3 — Foundations`)

Client home light `78:2`, dark `78:136`, KK `78:867`; Business today `78:246`; Pro current job `78:385`, dark
`78:977`; Control queue 1440 `78:513`. They show composition with the library; they are not final screens.
Sample data only; the data checks in `direction.md` still apply.

## Not covered yet

- No map, chat bubble, photo grid or upload tile, chart, or date/time picker component.
- No interactive prototype links or motion in Figma; motion values are in `direction.md`.
- 200% text and EN strings are not checked. 600 dp rail and two-pane tablet layouts have no component.
