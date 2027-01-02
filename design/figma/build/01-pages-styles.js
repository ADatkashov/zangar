// Standalone use_figma script.
// ---- build: 01-pages-styles ----
// 00 = design system; app pages hold one section per direction. Existing pages and sections are kept.
const names = ['00 — Foundations', '00 — Components', '00 — Patterns', '01 — Client', '02 — Business', '03 — Pro', '04 — Control', '05 — Brand & Assets', '06 — Prototypes', '99 — Archive'];
const directions = ['Home Services', 'Beauty', 'Platform'];
const sections = { '01 — Client': directions, '02 — Business': directions, '03 — Pro': directions, '04 — Control': directions, '05 — Brand & Assets': ['Logo', 'Imagery', 'App icons'] };
if (figma.root.children.length === 1 && !names.includes(figma.root.children[0].name)) figma.root.children[0].name = names[0];
for (const name of names) {
  let p = figma.root.children.find((x) => x.name === name);
  if (!p) { p = figma.createPage(); p.name = name; }
  await p.loadAsync();
  let y = 0;
  for (const title of sections[name] || []) {
    let s = p.children.find((c) => c.type === 'SECTION' && c.name === title);
    if (!s) { s = figma.createSection(); s.name = title; p.appendChild(s); s.x = 0; s.y = y; s.resizeWithoutConstraints(2400, 1200); }
    y = s.y + s.height + 200;
  }
}
const fonts = await figma.listAvailableFontsAsync();
const have = (fam) => fonts.filter((f) => f.fontName.family === fam).map((f) => f.fontName.style);
// name, family, style, size, line height, letter spacing %
const text = [
  ['display/small', 'Manrope', 'ExtraBold', 36, 44],
  ['headline/medium', 'Manrope', 'ExtraBold', 28, 35],
  ['headline/small', 'Manrope', 'Bold', 24, 31],
  ['title/large', 'Manrope', 'Bold', 24, 32],
  ['title/medium', 'Manrope', 'Bold', 18, 24],
  ['body/large', 'Inter', 'Regular', 16, 24],
  ['body/strong', 'Inter', 'Semi Bold', 16, 24],
  ['body/medium', 'Inter', 'Regular', 14, 20],
  ['body/small', 'Inter', 'Regular', 13, 18],
  ['label/large', 'Inter', 'Semi Bold', 16, 24],
  ['label/badge', 'Inter', 'Semi Bold', 13, 16],
  ['label/overline', 'Inter', 'Semi Bold', 12, 16, 6],
];
const existing = await figma.getLocalTextStylesAsync();
for (const [name, family, style, size, lh, ls] of text) {
  await figma.loadFontAsync({ family, style });
  const s = existing.find((x) => x.name === name) || figma.createTextStyle();
  s.name = name; s.fontName = { family, style }; s.fontSize = size; s.lineHeight = { unit: 'PIXELS', value: lh };
  if (ls) { s.letterSpacing = { unit: 'PERCENT', value: ls }; s.textCase = 'UPPER'; }
}
const fx = await figma.getLocalEffectStylesAsync();
for (const [name, y, radius, a] of [['elevation/1', 1, 3, 0.08], ['elevation/2', 8, 24, 0.16]]) {
  const s = fx.find((x) => x.name === name) || figma.createEffectStyle();
  s.name = name; s.effects = [{ type: 'DROP_SHADOW', color: { r: 0, g: 0, b: 0, a }, offset: { x: 0, y }, radius, spread: 0, visible: true, blendMode: 'NORMAL' }];
}
return { pages: figma.root.children.map((p) => [p.name, p.id]), manrope: have('Manrope'), inter: have('Inter').length, textStyles: (await figma.getLocalTextStylesAsync()).length };