# Screen 76 - Help and support
Round 1 audit (capture pro76help). Same blocks: banner, FAQ list, Написать в поддержку. Deviations: FAQ rows expand in place (chevron down) vs reference opening an item (chevron right); icons differ; the app has no 'Больше ответов в справочном центре' row (no help-centre URL in the contract) and one extra FAQ (availability); headset illustration absent. Status stays AUDITED.

## Round 3 (evidence compare-round3.png, after-round3*.png)
Deltas fixed: hairline dividers between FAQ rows and compact row density like the mock (the ExpansionTile no longer draws its own expanded borders). Checked 369x800 (capture), 320 dp, dark (no overflow).
Remaining: rows expand in place (chevron down) instead of opening an item; no "Больше ответов в справочном центре" row (no help-centre URL in the contract); extra availability FAQ; headset is a Material icon, not the mock's illustration.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: white header variant; 'Write to support' title was dark on green (now onPrimary); removed the stale 'support chat is not connected' text and the duplicate intro. Remaining: no help-centre row (no URL), FAQ expands in place (down chevron), one extra availability question, admin-contact note, simpler headset glyph, no bottom nav on the pushed page.
