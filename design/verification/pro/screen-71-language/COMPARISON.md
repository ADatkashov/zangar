# Screen 71 - Language choice
Round 1 (major GAP): bottom sheet instead of the full-screen reference. Round 2 (fixed): full screen (back, title Выбор языка, hint, three selectable cards Қазақша/Русский/English, Подтвердить applies and closes; ProfileChoiceScreen, keys lang-opt-*/lang-confirm). Kept deviations: no flag icons, native-name subtitle line, skyline illustration or green header (no assets in the design system). Status DESIGN_LOCAL_VERIFIED (headless 400dp light only).

## Round 3 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 3. Before/after: compare-round3-*.png. Delta (major): plain AppBar vs emerald band with title + hint line on a rounded sheet - fixed (hint moved into the band, ProfileGreenScaffold). Kept deviations: no flags/skyline illustration assets, no native-name subtitle line. Confirm button Подтвердить matches. Pinned at the bottom on the sheet surface.
