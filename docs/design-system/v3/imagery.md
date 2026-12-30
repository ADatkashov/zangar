# ZANGAR V3 imagery, maps and logo

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Components` (`70:3`), section `V3 — Imagery` (`89:49124`).
Design only; nothing here is in app code.

## How made

- Photos: Figma `generate_image`, model `gpt-image-2.5-flare`, existing plan AI credits. No purchase was made.
  Prompts ask for gloved hands and no faces; bare skin came out drawn, so those were regenerated.
- Illustrations: two 3x2 sheets from the same model (transparent background), cut into 12 sprites locally;
  white contact shadows were darkened so they work on light and dark.
- Maps: drawn as vectors by script (fictional Almaty-like grid, real street names used as sample labels).
  No third-party tiles or OpenStreetMap data, so no attribution is needed. Apps draw real maps with the KUNDE
  Maps SDK (MapLibre); KUNDE was not touched.
- Logo marks: redrawn as vectors from the Dart painters.

## Rights caveat

The images are AI generated. Rights to ship them inside the apps, and possible resemblance to existing works,
have not been confirmed. Catalogue, service and salon images in production must come from the catalogue
(Control uploads). Treat these as design mock-ups until the owner approves bundling any of them.

## Photo assets (image hash)

| Name | Hash |
| --- | --- |
| img/home-hero | `c02d826276864a59b9f0ec0a192b440b1cb6d836` |
| img/welcome-home | `54dac18857bfc5fe622ec36ad3b7ff70481b686f` |
| img/cat-plumbing | `c60e1502a898483d474fb733f824b15434c7ea6e` |
| img/cat-electrical | `4ea2acccb4b0149a71ce33eac362c031dbb6dd85` |
| img/cat-cleaning | `19364de93ce1aa49619c3329998405b2e8713bfc` |
| img/cat-climate | `56fa5f03c5c710dfaa21e35990bf76f87b864132` |
| img/cat-furniture | `6e27eb34584439158eb55c0eee1e94cee411ada6` |
| img/cat-finishing | `f0eed8ff29717353dacc3e2fac7cdfe3eca0872d` |
| img/cat-appliances | `4a9e289e287f766f4dc031c76d6983901d6276b9` |
| img/cat-handyman (also "small repairs", "other") | `fe9ef3b09826885b4da3ca02a181713f33694d91` |
| img/problem-faucet-before | `058929e0f90059f87023a549a1a40fe906fe98a4` |
| img/faucet-after | `36a3ec7892e903a405f0afe31c6d2aebbed52971` |
| img/problem-leak | `fa05d6ec136527ce5b31aa174371051eb3ba415c` |
| img/beauty-salon | `31bed531d6833bd676d0a4c9f1b83cfa4d5ab485` |
| img/beauty-barber | `c494745aac1b2fb77e7791027bb45a1e99e6a4d8` |
| img/beauty-nails | `1ae28c5a9d2c0c612c03b728355930919998feb5` |

## Illustrations (`ill/<name>`, nodes `89:49125`-`89:49136`)

empty `48dce7a2…`, search `67795fcf…`, offline `c634515f…`, error `c76099d8…`, access `6f1e8aa9…`,
success `62565283…`, chat `e2caf8a0…`, wallet `eceae320…`, location `2df4735a…`, notify `85fd3337…`,
reviews `8e2c17f8…`, schedule `9599b68f…`. Source sheets `89:49122`, `89:49123`.

## Maps and logo

- `V3/Map` (`89:49288`): Theme=Light `89:49216`, Theme=Dark `89:49273`. 1600x1200, street crossing at 800,600;
  place inside a clipping frame and draw pins and routes above.
- `V3/Logo` (`71:205`) now shows the current marks: Client gem (`ZangarGemMark`), Business four-petal clover,
  Pro house (`ProHouseMark`), Control wordmark only (`ControlWordmark`).
- `Logo/Proposed V3` (`89:49809`): the slanted Z. Not approved by the owner.
- Comparison board: `89:49994`.
- Facts for the owner: the slanted Z is already in code (`ZangarLogo` in the Client Home header, Control sidebar
  and sign-in). The Pro launcher icon is green, while `ProHouseMark` in code is violet. The Control launcher icon
  is a shield that no in-app logo uses.

## What was swapped

- All old placeholder photos on `V3 — Client`, `Pro`, `Control`, `Components` and `Foundations`, mapped by the
  text next to each image (`Business` had none).
- Empty, error and offline illustration frames: Client, Pro, Business. Old shapes are hidden, not deleted; the
  new layer is `art`.
- Maps: Client, Pro, Control map frames. Old shapes are hidden; `V3/Map` is inserted, with a `route` layer where
  a route applies.

Screens added after this pass must use the hashes and components above.

## Extra components (section `V3 — Extra components`, `89:50103`)

`V3/Tabs` `89:50143`, `V3/ChatBubble` `89:50150`, `V3/ChartFrame` `89:50151`, `V3/SidePanel` `89:50176`,
`V3/DatePicker` `89:50180`. Rating input already exists (`V3/Rating`, Type=Input). Existing screens still use their
local versions; they were not replaced.

## Not checked

- Contrast of text over each new photo was not measured (only looked at on sample screens).
- Screens were sampled by screenshot, not all reviewed one by one.
