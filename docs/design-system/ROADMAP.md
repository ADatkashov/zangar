# Not done yet

1. App screens as editable Figma frames: five Client frames and four samples exist. Work screen by screen from
   `registry/screens.json`, setting `figma.fileKey`/`nodeId` and `FIGMA_READY`.
2. Figma team library publishing, separate app files and Code Connect: not set up.
3. Wire the Business and Pro themes to the generated tokens. The values in `theme.business` and `theme.pro` mirror the
   app code (checked by each app's `theme_tokens_test.dart`).
4. Replace hard-coded styles in the apps (`python3 scripts/design_components.py report`).
5. Shared Flutter widgets for components that exist only in Figma (`dart: []` in the component registry).
6. Device checks: TalkBack, VoiceOver, iOS and web goldens.
