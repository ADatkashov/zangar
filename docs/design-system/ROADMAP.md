# Not done yet

1. App screens as editable Figma frames: five Client frames and four samples exist. Work screen by screen from
   `registry/screens.json`, setting `figma.fileKey`/`nodeId` and `FIGMA_READY`.
2. Figma team library publishing, separate app files and Code Connect: not set up.
3. Wire the Business and Pro themes to the generated tokens. The values in `theme.business` and `theme.pro` mirror the
   app code (checked by each app's `theme_tokens_test.dart`).
4. Replace hard-coded styles in the apps (`python3 scripts/design_components.py report`).
5. Shared Flutter widgets for components that exist only in Figma (`dart: []` in the component registry).
6. Device checks: TalkBack, VoiceOver, iOS and web goldens.

## Figma screens (2026-12-30)
`registry/screens.json` links 453 of 473 records to a Figma frame. State variants have extra frames where the layout
differs. The other 20 records have no screen reference. Statuses were not raised: comparison was by eye, mostly in
batches, not the two rounds `AGENTS.md` requires.
- Built from the references listed in each record. The Home Services Design V2 HTML prototypes were not applied:
  compare and update the frames against `design/home-services/<app>/v2/`.
- Frames use each app's existing theme and shell, so Pro (green references) and the varying Control sidebars differ.
- Photos, maps, logo and illustrations are placeholders; some icons are stand-ins. Dark mode is mostly unchecked.
- "Не реализовано" notes come from reading code, not from running the apps. Client notes were rechecked against PR
  #1036; Beauty shows in the app only in builds with `ZANGAR_BEAUTY_URL` and with the server switch on.
- To decide: the Control finance reference shows platform commissions and payouts, while the Beauty documents say
  commission is 0% and Control moves no money.
- `10` to `19` build scripts were not re-run as saved; some exceed one `use_figma` call (see their headers).
