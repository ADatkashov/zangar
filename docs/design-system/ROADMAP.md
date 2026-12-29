# Not done yet

1. App screens as editable Figma frames: only samples exist. Work screen by screen from `registry/screens.json`,
   setting `figma.fileKey`/`nodeId` and `FIGMA_READY`.
2. Figma workspace structure, shared library, Dark as a variable mode, Code Connect: need a paid Figma plan
   (owner decision).
3. Migrate `BizColors` and the Business accent theme to tokens after PR #1032 (Design V2 changes these values).
4. Replace hard-coded styles in the apps (`python3 scripts/design_components.py report`).
5. Shared Flutter widgets for components that exist only in Figma (`dart: []` in the component registry).
6. Device checks: TalkBack, VoiceOver, iOS and web goldens.
