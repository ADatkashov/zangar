# Concept comparison (home screen only, as the owner instructed)
Evidence: A and C PNGs reviewed visually; B could not be recovered, so B is NOT scored (no invented rating).

| Criterion | A Premium Minimal | C Professional Luxury |
|---|---|---|
| Visual appeal | clean, calm, photo-led | rich, editorial, dark |
| Brand uniqueness | medium (generic minimal) | high |
| Typography | Manrope headline strong, readable | serif headline elegant; Cyrillic OK |
| Usability | 4x2 icon grid, one accent, short page | long single-column cards, more scrolling |
| Trust | good | good, but luxury tone may feel distant for plumbing |
| Photo quality | natural master portraits, apartment photos | moody staged photos |
| Navigation | Главная/Каталог/Заказы/Профиль (as requested) | Stitch swapped Каталог for an unrequested "Чат" |
| Flutter feasibility | simple tokens; matches shipped `zangar_client` theme (indigo `#3730A3`, warm `#FAF7F2`) | needs overlays/blur; Stitch drifted from the brass `#B08D57` to amber and added gradient overlays (against the brief) |
| Design-system scalability | light-first; dark derives cleanly | dark-only; a light variant needs rework |
| Accessibility | secondary text is light grey (contrast to be measured) | amber on black high contrast; small 10-11 px labels |

Decision: **Concept A** is the base for all further screens (continuity with the existing Flutter app and Stitch MVP, lowest risk, light+dark derivable). C contributes ideas for a later "premium tier" and the dark theme tone. Caveat: B was not evaluated; if B shows up in the Stitch project it can be reviewed and the decision revisited.
