# ZANGAR logo (approved)

**Status: approved by the owner on 2027-01-02**, as relayed by ZANGAR-ORCHESTRATOR (the owner's answer «Да, все» in the ORCHESTRATOR chat; RU light shown): the flat Z, the four app icons and colours, the lockup with Control. Figma `V3.1 — Components` (`127:99208`), section `149:980606`, set
`V3.1/Logo` `149:980605` (properties `App`, `Form`). The V3.1 lockup `V3/Logo` `127:99296` uses the new mark so that
screens show it; V3 is unchanged.

## Mark

One slanted Z for all four apps: top bar, diagonal, bottom bar, taken from the mark already drawn in
`packages/zangar_design/lib/src/home/zangar_logo.dart`. The three overlapping shapes are now one 10-point outline, so the
diagonal no longer sticks out past the bars (the nubs visible at 1024). Round joins, stroke about 7% of the height.

Coordinates in a unit box (width = 1.18 x height): (.22,.02) (.99,.02) (.879,.405) (.436,.60) (.74,.60) (.63,.98)
(.01,.98) (.19,.62) (.689,.40) (.34,.40).

The current app code draws the older overlapping shapes and a gradient; the proposal is flat. Code was not changed.

## Lockups and marks

Mark in `color/primary`, wordmark "ZANGAR" in `color/ink`; Business and Pro carry a pill, Control the word "Control".
Lockup and mark follow the light or dark theme. Monochrome: black on white (or white on black).

## App icons

| App | Shape cue (visible without colour) | Light | Dark (background `#121116`) |
| --- | --- | --- | --- |
| Client | Z alone | white on `#4C32BF`, 8.35:1 | `#B3A2FF`, 8.53:1 |
| Business | Z with a base bar (counter) | white on `#241C36`, 16.22:1 | white, 18.79:1 |
| Pro | Z with a dot (the person on the job) | white on `#8A3F00`, 7.52:1 | `#FFB46B`, 10.73:1 |
| Control | Z inside a ring (oversight) | white on `#14603F`, 7.57:1 | `#8FE0B8`, 12.10:1 |

Mono icons are black on white and now differ by shape. Store 1024 variants: Client `149:980504`, Business `149:980536`,
Pro `149:980568`, Control `149:980600`. All four fit inside the Android adaptive safe circle (radius 313 of 1024;
farthest painted point 303 to 310).

## To decide

1. Approve the flat mark without nubs, or keep a gradient.
2. Approve the three shape cues and the four background colours.
3. Approve showing the mark in the Control lockup (V3 showed text only).

## Not done

No export of PNG/SVG, Android adaptive or iOS tinted layers, favicon or splash. No check on real launchers at small
sizes. No trademark or similarity search. Icons are not placed in any app.
