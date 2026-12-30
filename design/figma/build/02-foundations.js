// Standalone use_figma script (carries its own helpers).
const PAGE = '00 — Foundations';
// ---- lib ----
await figma.setCurrentPageAsync(figma.root.children.find((p) => p.name === PAGE));
for (const [family, style] of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold']]) await figma.loadFontAsync({ family, style });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const FX = Object.fromEntries((await figma.getLocalEffectStylesAsync()).map((s) => [s.name, s]));
const PEND = [], REF = new Map(), SZ = new Map();
const V = (name, col = 'Semantic') => { const c = COLS.find((x) => x.name === col); const v = VARS.find((x) => x.variableCollectionId === c.id && x.name === name); if (!v) throw new Error('no var ' + col + ' ' + name); return v; };
// 'card' = Semantic color/card, 'client:card' = Theme client colour. Light or Dark comes from the frame's variable mode.
const CV = (t) => { const [a, b] = t.split(':'); return b ? V(a + '/color/' + b, 'Theme') : V('color/' + a, 'Semantic'); };
const setMode = (node, mode) => { for (const n of ['Semantic', 'Theme', 'Component']) { const c = COLS.find((x) => x.name === n); node.setExplicitVariableModeForCollection(c, c.modes.find((m) => m.name === mode).modeId); } return node; };
const paint = (t) => [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: 0.5, g: 0.5, b: 0.5 } }, 'color', CV(t))];
const SPACE = { 4: ['spacing/xs'], 8: ['spacing/sm'], 12: ['space/12','Primitive'], 16: ['spacing/md'], 20: ['space/20','Primitive'], 24: ['spacing/lg'], 32: ['spacing/xl'], 48: ['space/48','Primitive'] };
const sp = (n, field, val) => { n[field] = val; if (SPACE[val]) n.setBoundVariable(field, V(...SPACE[val])); };
const place = (k) => { const s = SZ.get(k.id); if (!s) return; if (s.w === 'fill') k.layoutSizingHorizontal = 'FILL'; if (s.h === 'fill') k.layoutSizingVertical = 'FILL'; };
function box(n, o = {}, kids = []) {
  if (o.n) n.name = o.n;
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL';
  n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO';
  if (o.gap != null) sp(n, 'itemSpacing', o.gap);
  if (o.p != null) { const [t, r = t, b = t, l = r] = [].concat(o.p); sp(n, 'paddingTop', t); sp(n, 'paddingRight', r); sp(n, 'paddingBottom', b); sp(n, 'paddingLeft', l); }
  n.fills = o.fill ? paint(o.fill) : [];
  if (o.stroke) { n.strokes = paint(o.stroke); n.strokeWeight = o.sw || 1; }
  if (o.r) for (const k of ['topLeftRadius','topRightRadius','bottomLeftRadius','bottomRightRadius']) n.setBoundVariable(k, V('radius/' + o.r));
  if (o.align) n.counterAxisAlignItems = o.align;
  if (o.justify) n.primaryAxisAlignItems = o.justify;
  if (o.fx) PEND.push(n.setEffectStyleIdAsync(FX[o.fx].id));
  for (const k of kids.flat()) if (k) { n.appendChild(k); place(k); }
  const fw = typeof o.w === 'number', fh = typeof o.h === 'number';
  if (fw || fh) { n.resize(fw ? o.w : Math.max(n.width, 1), fh ? o.h : Math.max(n.height, 1)); n.layoutSizingHorizontal = fw ? 'FIXED' : 'HUG'; n.layoutSizingVertical = fh ? 'FIXED' : 'HUG'; }
  if (o.minH) n.minHeight = o.minH;
  SZ.set(n.id, o);
  return n;
}
const F = (o, ...kids) => box(figma.createFrame(), o, kids);
function T(chars, style = 'body/medium', color = 'ink', o = {}) {
  const t = figma.createText();
  t.fontName = TS[style].fontName; t.characters = String(chars); t.name = o.n || o.tp || 'text';
  PEND.push(t.setTextStyleIdAsync(TS[style].id));
  t.fontSize = TS[style].fontSize; t.lineHeight = TS[style].lineHeight;
  t.fills = paint(color);
  if (o.align) t.textAlignHorizontal = o.align;
  if (typeof o.w === 'number') { t.resize(o.w, t.height); t.textAutoResize = 'HEIGHT'; }
  if (o.w === 'fill') t.textAutoResize = 'HEIGHT';
  SZ.set(t.id, o);
  const refs = {}; if (o.tp) refs.characters = o.tp; if (o.bp) refs.visible = o.bp; if (o.tp || o.bp) REF.set(t.id, refs);
  if (o.hide) t.visible = false;
  return t;
}
function column(title, ...kids) {
  const x = figma.currentPage.children.reduce((m, c) => Math.max(m, c.x + c.width + 80), 0);
  const s = F({ n: 'Section / ' + title, gap: 24, p: 32, fill: 'background', r: 'lg', stroke: 'outline' }, T(title, 'headline/medium'), ...kids);
  s.x = x; s.y = 0; return s;
}
// ---- build: 02-foundations ----
// Colour sections are replaced on every run (values and tokens change); the other sections are built once.
const has = (title) => figma.currentPage.children.some((c) => c.name === 'Section / ' + title);
const at = {};
for (const title of ['Colour · light (Semantic)', 'Colour · dark (Semantic)', 'Colour · dark (Semantic / Dark)', 'App themes']) for (const c of figma.currentPage.children.filter((c) => c.name === 'Section / ' + title)) { at[title.replace(' / Dark', '')] = c.x; c.remove(); }
const hex = (c) => '#' + [c.r, c.g, c.b].map((x) => Math.round(x * 255).toString(16).padStart(2, '0')).join('').toUpperCase();
const byId = Object.fromEntries(VARS.map((v) => [v.id, v]));
const val = (v, mode) => { const col = COLS.find((c) => c.id === v.variableCollectionId); const m = col.modes.find((x) => x.name === mode) || col.modes[0]; const x = v.valuesByMode[m.modeId]; return x && x.type === 'VARIABLE_ALIAS' ? val(byId[x.id], mode) : x; };
const swatch = (token, label, mode = 'Light') => F({ d: 'H', gap: 12, align: 'CENTER', w: 360 },
  F({ fill: token, w: 72, h: 44, r: 'sm', stroke: 'outline' }),
  F({ gap: 0 }, T(label, 'body/strong'), T(hex(val(CV(token), mode)), 'body/small', 'muted')));
const names = (col) => VARS.filter((v) => v.variableCollectionId === COLS.find((c) => c.name === col).id && v.resolvedType === 'COLOR').map((v) => v.name);
const semantic = (mode) => setMode(F({ n: mode, gap: 16, p: 24, r: 'lg', fill: 'background' }, ...names('Semantic').map((n) => swatch(n.split('/')[1], n.split('/')[1], mode))), mode);
const light = column('Colour · light (Semantic)', semantic('Light'));
const dark = column('Colour · dark (Semantic)', semantic('Dark'), T('Same variables as the light column, with the frame set to the Dark mode of the collections.', 'body/small', 'muted', { w: 400 }));
const themes = ['client','pro','business'].map((app) => F({ gap: 12 }, T('Theme · ' + app + ' (light / dark)', 'title/medium'),
  F({ d: 'H', gap: 16 }, ...['Light', 'Dark'].map((mode) => setMode(F({ n: mode, gap: 8, p: 12, r: 'lg', fill: 'background' }, ...names('Theme').filter((n) => n.startsWith(app + '/')).map((n) => swatch(app + ':' + n.split('/')[2], n.split('/')[2], mode))), mode)))));
const theme = column('App themes', ...themes);
const rebuilt = [light, dark, theme];
if (has('Type scale')) {
  await Promise.all(PEND);
  let x = 0; for (const s of rebuilt) { const t = s.name.replace('Section / ', ''); s.x = at[t] ?? x; x = s.x + s.width + 80; }
  await light.screenshot({ scale: 0.4 }); await dark.screenshot({ scale: 0.4 }); await theme.screenshot({ scale: 0.3 });
  return rebuilt.map((s) => [s.name, s.id, s.width, s.height]);
}
const type = column('Type scale', ...Object.keys(TS).map((n) => F({ gap: 4 }, T(n + ' · ' + TS[n].fontName.family + ' ' + TS[n].fontName.style + ' · ' + TS[n].fontSize + '/' + TS[n].lineHeight.value, 'body/small', 'muted'), T('Привет · Сәлем әғқңөұүһі · Hello 12 500 ₸', n, 'ink'))),
  T('Manrope for headings, Inter for body. Inter is the fallback for Kazakh letters and the tenge sign. Support OS text scale up to 200%. Reserve +35% width for RU/KK/EN.', 'body/small', 'muted', { w: 520 }));
const spacing = [4,8,12,16,20,24,32,48].map((s) => { const bar = F({ fill: 'primary', w: s, h: 16 }); bar.setBoundVariable('width', V('space/' + s, 'Primitive')); return F({ d: 'H', gap: 12, align: 'CENTER' }, T('space ' + s, 'body/medium', 'ink', { w: 90 }), bar); });
const radii = F({ d: 'H', gap: 16 }, ...['sm','md','lg','sheet','pill'].map((r) => F({ gap: 8, align: 'CENTER' }, F({ fill: 'primaryContainer', stroke: 'primary', w: 72, h: 72, r }), T('radius/' + r, 'body/small'))));
const elev = F({ d: 'H', gap: 32, p: 16 }, ...['elevation/1','elevation/2'].map((e) => F({ fill: 'card', p: 24, r: 'lg', fx: e, w: 160, h: 96 }, T(e, 'body/strong'))));
const layout = column('Spacing, radius, elevation', F({ gap: 8 }, ...spacing), radii, elev, T('Prefer borders to shadows. Screen horizontal padding 16, card padding 16–20, list gap 12.', 'body/small', 'muted', { w: 460 }));
const docs = column('Motion, layout, accessibility',
  ...[['Motion', 'state 120 ms · enter/exit 200 ms · sheet 300 ms. Easing standard (0.2,0,0,1), exit (0.4,0,1,1). Respect "reduce motion": fades instead of slides, static skeletons.'],
    ['Breakpoints (proposed, not tokenised)', 'compact < 600 · medium 600–839 · expanded ≥ 840. Compact: bottom navigation. Medium: navigation rail. Expanded: sidebar.'],
    ['Touch targets', 'At least 48×48 dp (size/minTarget), at least 8 dp between targets.'],
    ['Accessibility', 'WCAG 2.2 AA. Status is always icon + text, never colour alone. Disabled controls say what is missing. Focus order follows reading order; sheets trap focus and have a close control.'],
    ['Usage', 'Components page is the source for component names; the code registry is docs/design-system/registry/components.json in the repository. Sample content is fictional.']]
    .map(([h, b]) => F({ gap: 4 }, T(h, 'title/medium'), T(b, 'body/medium', 'muted', { w: 420 }))));
await Promise.all(PEND);
let x = 0; for (const s of [light, dark, theme, type, layout, docs]) { s.x = x; x += s.width + 80; }
await light.screenshot(); await type.screenshot(); await layout.screenshot(); await theme.screenshot({ scale: 0.4 });
return [light, dark, theme, type, layout, docs].map((s) => [s.name, s.id, s.width, s.height]);