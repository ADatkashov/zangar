# ZANGAR Design V3.1 — Figma setup

File `7kPoFF8gwuCOJSOe2rkZzU`. Built 2026-12-30. Design only; nothing here is implemented or QA-passed.
Named versions: "V3 final (before V3.1)" (id `2438763159424525168`) and "V3.1 baseline" (saved after this setup).

## Pages

| V3.1 page | id | V3 source | top-level nodes (V3 / V3.1) | section children | reactions (V3 = V3.1) |
| --- | --- | --- | --- | --- | --- |
| V3.1 — Client | `127:102716` | `81:229` | 18 / 18 | 558 | 2278 |
| V3.1 — Business | `127:140442` | `81:238` | 57 / 57 | 673 | 2515 |
| V3.1 — Pro | `127:202323` | `81:237` | 60 / 60 | 595 | 3800 |
| V3.1 — Control | `127:245566` | `81:6291` | 6 / 6 | 816 | 13468 |
| V3.1 — Foundations | `127:428520` | `70:2` | 10 / 10 | - | 0 |
| V3.1 — Components | `127:99208` | `70:3` | 18 / 19 (logo section added) | - | 0 |

"Section children" counts direct children of sections plus loose top-level nodes. V3 pages were not edited.

## Rules for the next agents

- Edit only your `V3.1 — *` page. Only the design-system agent edits `V3.1 — Components` and `V3.1 — Foundations`.
- **Build script:** `design/figma/build/30-v3-lib.js` loads the V3 library. For V3.1 change its `LIB` lookup to the page
  `V3.1 — Components`; otherwise new instances point back to V3. Component names are unchanged (`V3/...`); the new
  logo is `V3.1/Logo`, which the script's `V3/` name filter does not pick up.
- **Variables are shared with V3.** Do not change the value of an existing variable. Add new variables or new modes.
- **Text styles and effect styles (`V3/*`) are shared too.** Editing one changes V3. Create `V3.1/*` styles instead.
- `figma.skipInvisibleInstanceChildren` is `true` by default; set it to `false` for any reference audit.
- Run heavy read scripts one at a time. Parallel or whole-page walks of Business and Control failed with
  "Unknown error in async plugin code"; splitting by section worked.

## Variable collections

| Collection | id | modes | variables |
| --- | --- | --- | --- |
| V3/Color | `VariableCollectionId:70:4` | Client Light `70:0`, Client Dark `70:1`, Work Light `70:2`, Work Dark `70:3` | 26 |
| V3/Shape | `VariableCollectionId:70:31` | Client `70:4`, Work `70:5` | 8 |
| V3/Space | `VariableCollectionId:70:40` | Value `70:6` | 11 |
| Semantic (V2) | `VariableCollectionId:1:2` | Light, Dark | 34 |
| Primitive (V2) | `VariableCollectionId:2:2` | Value | 85 |
| Theme (V2) | `VariableCollectionId:2:143` | Light, Dark | 43 |
| Component (V2) | `VariableCollectionId:2:217` | Light, Dark | 24 |

No variable, mode or value was added or changed by this setup.

## V3 -> V3.1 id mapping

1. **Stored tag (preferred).** Each V3.1 page, section, section child and component carries shared plugin data
   `zangar/v3id` with its V3 id. It survives moves and renames. Nodes created later have no tag.

   ```js
   const page = await figma.getNodeByIdAsync('127:102716'); await page.loadAsync();
   const map = {};
   for (const n of page.findAll((x) => !!x.getSharedPluginData('zangar', 'v3id'))) map[n.getSharedPluginData('zangar', 'v3id')] = n.id;
   return map['81:823']; // V3 Client home -> V3.1 id
   ```

   Duplicating a tagged node copies the tag, so check for duplicates before trusting a mapping.

2. **Deeper layers.** Start from the mapped frame and walk both trees by child index. This holds only while the V3.1
   frame's structure is unchanged.

Examples: Client home `81:823` -> `127:102836`; section ids follow the order of the V3 page.

## Components

- 152 components and component sets copied; instance-swap icon defaults and all nested instances point to the copies.
- Sets referenced most: `V3/Button` `127:99348`, `V3/Logo` `127:99296`, `Logo/Proposed V3` `127:100723`.
  Find any other by name on `127:99208`, or by its `zangar/v3id` tag.
- Page-local component on Control: `CT/Sidebar (local, V3 Control only)` `129:889506` (copy of `91:48595`). The name
  was not changed; rename it if wanted.

## Logo proposal (owner approval pending, not placed on screens)

Set `V3.1/Logo` `149:980605`, in section `149:980606` on `V3.1 — Components`. Properties: `App`, `Form`.
The mark is cloned from `Logo/Proposed V3`, so the Z geometry is identical in all 24 variants.

| App | Lockup | Mark | Icon light | Icon dark | Icon mono | Store 1024 |
| --- | --- | --- | --- | --- | --- | --- |
| Client | `149:980478` | `149:980484` | `149:980489` | `149:980494` | `149:980499` | `149:980504` |
| Business | `149:980509` | `149:980516` | `149:980521` | `149:980526` | `149:980531` | `149:980536` |
| Pro | `149:980541` | `149:980548` | `149:980553` | `149:980558` | `149:980563` | `149:980568` |
| Control | `149:980573` | `149:980580` | `149:980585` | `149:980590` | `149:980595` | `149:980600` |

- Lockup and Mark use `color/primary` and `color/ink`, so they follow the theme mode.
- Icons use fixed colours (proposal): Client `#4C32BF`, Business `#241C36`, Pro `#8A3F00`, Control `#14603F`.
  Dark: `#121116` with tint `#B3A2FF` / `#FFFFFF` / `#FFB46B` / `#8FE0B8`. Mono: black on white, identical for all apps.
- Open points for approval: the source shape has small stroke-join nubs on the middle bar, visible at 1024; apps differ
  by colour only; Android adaptive and iOS tinted layers are not exported; contrast was not measured.

## Flow starting points

Names are the same as on the V3 page. Ids are V3.1 frames.

**Client (16).** Order (light / dark / KK / EN): `127:102836` `127:105331` `127:107708` `127:110085`.
Guest sign-in: `127:102754` `127:105250` `127:107627` `127:110004`.
First launch: `127:102718` `127:105214` `127:107591` `127:109968`.
System and server states: `127:105186` `127:107461` `127:109838` `127:112215`.

**Business (60).** Order in each row: RU light / dark / KK / EN.

| Flow | ids |
| --- | --- |
| Вход и регистрация | `127:140444` `127:145079` `127:149527` `127:153977` |
| Сегодня | `127:140625` `127:145260` `127:149708` `127:154158` |
| Заказы | `127:141359` `127:145994` `127:150442` `127:154892` |
| График | `127:141826` `127:146461` `127:150911` `127:155361` |
| Салон (Beauty) | `127:143364` `127:147999` `127:152449` `127:156899` |
| Уведомления | `127:140691` `127:145326` `127:149774` `127:154224` |
| Всё сделано | `127:144486` `127:149121` `127:153571` `127:158021` |
| Заказов нет | `127:144517` `127:149152` `127:153602` `127:158052` |
| Ошибка загрузки | `127:144603` `127:149238` `127:153688` `127:158138` |
| Нет соединения | `127:144624` `127:149259` `127:153709` `127:158159` |
| Офлайн | `127:144655` `127:149290` `127:153740` `127:158190` |
| Нет доступа | `127:144665` `127:149300` `127:153750` `127:158200` |
| Не привязан | `127:144686` `127:149321` `127:153771` `127:158221` |
| Конфликт | `127:144709` `127:149344` `127:153794` `127:158244` |
| Компания не открылась | `127:144728` `127:149363` `127:153813` `127:158263` |

**Pro (32).**

| Flow | ids |
| --- | --- |
| job flow (light/dark/KK/EN) | `127:202559` `127:204864` `127:207169` `127:209473` |
| urgent assignment (light/dark/KK/EN) | `127:202597` `127:204902` `127:207207` `127:209511` |
| urgent assignment, specimen frames | `127:211727` `127:212032` `127:212316` `127:213121` `127:214083` `127:212640` (KK) |
| main flow RU / sign in (dark, KK, EN) | `127:203712` `127:206017` `127:208321` `127:210626` |
| Beauty (light/dark/KK/EN) | `127:204093` `127:206398` `127:208702` `127:211007` |
| states tour (light/dark/KK/EN) | `127:202501` `127:205041` `127:207346` `127:209650` |
| specimens 320x568, 360x800, 412x915, 320x568 KK | `127:211602` `127:211947` `127:212231` `127:212515` |
| specimens 200% text, tablet 800x1280 | `127:212857` `127:213862` |

**Control (32).** Order in each row: RU light / RU dark / KK / EN.

| Flow | ids |
| --- | --- |
| Вход · компьютер | `127:245569` `127:255230` `127:264891` `127:274552` |
| Вход · телефон | `127:245586` `127:255247` `127:264908` `127:274569` |
| Решение спора | `127:245697` `127:255358` `127:265019` `127:274680` |
| Красота · телефон | `127:252188` `127:261849` `127:271510` `127:281171` |
| Нет доступа | `127:247663` `127:257324` `127:266985` `127:276646` |
| Загрузка и ошибка | `127:247682` `127:257343` `127:267004` `127:276665` |
| Рост и ИИ (pending #1064) | `127:253697` `127:263358` `127:273019` `127:282680` |
| Комиссия, онлайн-режим | `127:253018` `127:262679` `127:272340` `127:282001` |

## How the copies were made and checked

`PageNode.clone()` remapped reaction destinations and flow starting points. It did not remap instances, and it turned
standalone components on the library page into instances; those were replaced with component clones, then all
instances were swapped. Lost icon tints and renamed icon layers were restored from the V3 node.

Checked by script against V3, node by node: equal structure, reactions equal after id remapping with none pointing into
V3, flow starting points equal, no instance pointing to a V3 component, equal text, geometry, fills, strokes,
visibility, `overflowDirection` and `numberOfFixedChildren` on the screen pages.

Limits of the checks: no prototype was clicked through in presentation mode; prototype device and background settings
were not compared; V3 "unchanged" rests on the scripts writing only to V3.1 ids, on equal structure and instance
mapping between V3 and V3.1, and on V3 reactions staying inside their page, not on a diff against the saved version.
Raw node counts from the first inventory were lower than later ones on V3 pages (Figma loads instance sublayers
lazily, the likely cause).
