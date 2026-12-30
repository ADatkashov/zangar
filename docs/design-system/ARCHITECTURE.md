# Architecture

```
Figma variables  <-- figma-script (sync) ---  tokens.json (Git, reviewed)
      |                                            |
      +-- export-tokens.js --> compare (drift)     validate -> generate
                                                   |
                                    tokens.g.dart -> theme / widgets -> apps
                                                   |
                                       tests, goldens, CI (no Figma needed)
```

- Figma is where visual decisions are made; the versioned snapshot in Git is what gets built. A change made in Figma
  enters the product only through a reviewed edit of `tokens.json` (the drift report lists the differences).
- There is one design package, `zangar_design`. Apps may override the shared theme with a token theme
  (`ZTokenPro*`, `ZTokenBusiness*`); they may not declare their own widget with a shared widget's name (CI).
- Tokens carry no business logic.
- A new business direction adds a theme under `theme.<direction>` only when it has an approved visual difference.
  Beauty uses the shared values today, so it has no theme of its own.
