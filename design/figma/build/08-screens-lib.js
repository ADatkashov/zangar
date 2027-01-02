// ZANGAR screen helpers for use_figma (file 7kPoFF8gwuCOJSOe2rkZzU). Usage:
// 1. One call's `code` = `const PAGE_ID = '...', SECTION_ID = '...';` + this whole file + your screen script.
//    use_figma cannot import files, so paste the text. Keep each call under 50000 characters (this file is about 12000):
//    split screens over several calls; section() keeps earlier screens and replaces frames with the same name.
// 2. Page id | section ids (Home Services, Beauty, Platform):
//    01 Client   32:1478 | 32:1479 32:1480 32:1481
//    02 Business 32:1482 | 32:1483 32:1484 32:1485
//    03 Pro      32:1486 | 32:1487 32:1488 32:1489
//    04 Control  32:1490 | 32:1491 32:1492 32:1493
// 3. Screen script: use('client' | 'pro' | 'business'); build with F/H/T/N/I/btn/chip/phone; end with
//    `const res = await section([['XX-000', frame]]); return res;` and screenshot the frames against the reference.
//    Control screens use use('control') (core Semantic colours) and F() with their own width.
// 4. Dark check: setMode(frame, 'Dark'). Return to Light with setMode(frame, 'Light').
// 5. Colours are tokens only ('ink', 'client:accent', 'prim:white/0'). Photos are photo() placeholders.
const page = await figma.getNodeByIdAsync(PAGE_ID); await figma.setCurrentPageAsync(page);
const lib = figma.root.children.find((p) => p.name === '00 — Components'); await lib.loadAsync();
for (const f of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family: f[0], style: f[1] });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const COMP = Object.fromEntries(lib.findAllWithCriteria({ types: ['COMPONENT','COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET').map((c) => [c.name, c]));
const col = (n) => COLS.find((c) => c.name === n);
const va = (c, n) => { const v = VARS.find((x) => x.variableCollectionId === col(c).id && x.name === n); if (!v) throw new Error('no var ' + c + ' ' + n); return v; };
// token: 'ink' (Semantic) | 'client:accent' (Theme) | 'prim:violet/800' (Primitive)
const V = (t) => { if (t.startsWith('prim:')) return va('Primitive', 'color/' + t.slice(5)); const [a, b] = t.split(':'); return b ? va('Theme', a + '/color/' + b) : va('Semantic', 'color/' + a); };
// The literal colour must be the resolved one: re-binding the same variable on an instance keeps the literal.
const paint = (t, op) => { const v = V(t), c = v.resolveForConsumer(page).value; const p = figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: c.r, g: c.g, b: c.b } }, 'color', v); return [op == null ? p : { ...p, opacity: op }]; };
const PEND = [], SZ = new Map();
const APP = {
  client: { bg: 'client:page', card: 'client:card', ink: 'client:ink', hint: 'client:hint', acc: 'client:accent', soft: 'client:accentSoft', line: 'client:cardBorder', on: 'onPrimary', map: { primary: 'accent', primaryContainer: 'accentSoft', onPrimaryContainer: 'accent', confirmedFg: 'accent', confirmedBg: 'accentSoft', background: 'page', card: 'card', ink: 'ink', muted: 'hint', outline: 'cardBorder' } },
  pro: { bg: 'pro:background', card: 'pro:card', ink: 'pro:ink', hint: 'pro:muted', acc: 'pro:primary', soft: 'pro:primaryContainer', line: 'pro:outline', on: 'pro:onPrimary' },
  business: { bg: 'business:background', card: 'business:card', ink: 'ink', hint: 'muted', acc: 'business:primary', soft: 'business:primaryContainer', line: 'outline', on: 'business:onPrimary' },
  control: { bg: 'background', card: 'card', ink: 'ink', hint: 'muted', acc: 'primary', soft: 'primaryContainer', line: 'outline', on: 'onPrimary', map: {} },
};
let CUR = APP.client, KEY = 'client';
const use = (k) => { KEY = k; return (CUR = APP[k]); };
const setMode = (node, mode) => { for (const n of ['Semantic', 'Theme', 'Component']) { const c = col(n); node.setExplicitVariableModeForCollection(c, c.modes.find((m) => m.name === mode).modeId); } return node; };
// Library components are bound to core Semantic/Component colours; rebind an instance to the current app theme.
function theme(node) {
  const map = {};
  const prefix = KEY + '/color/';
  const pairs = CUR.map ? Object.entries(CUR.map) : VARS.filter((v) => v.variableCollectionId === col('Theme').id && v.name.startsWith(prefix)).map((v) => [v.name.slice(prefix.length), v.name.slice(prefix.length)]);
  for (const [from, to] of pairs) map[va('Semantic', 'color/' + from).id] = V(KEY + ':' + to);
  const light = col('Component').modes[0].modeId;
  for (const v of VARS) if (v.variableCollectionId === col('Component').id) { const x = v.valuesByMode[light]; if (x && map[x.id]) map[v.id] = map[x.id]; }
  if (KEY !== 'control') for (const n of ['button/secondary/border', 'button/secondary/foreground', 'button/text/foreground']) map[va('Component', n).id] = V(CUR.acc);
  for (const n of [node, ...('findAll' in node ? node.findAll(() => true) : [])]) for (const k of ['fills', 'strokes']) {
    if (!(k in n) || !Array.isArray(n[k]) || !n[k].length) continue;
    let hit = false;
    const next = n[k].map((p) => { const id = p.boundVariables && p.boundVariables.color && p.boundVariables.color.id; if (!map[id]) return p; hit = true; const c = map[id].resolveForConsumer(page).value; return figma.variables.setBoundVariableForPaint({ ...p, color: { r: c.r, g: c.g, b: c.b } }, 'color', map[id]); });
    if (hit) n[k] = next;
  }
  return node;
}
const place = (k) => { const s = SZ.get(k.id); if (!s) return; if (s.w === 'fill') k.layoutSizingHorizontal = 'FILL'; if (s.h === 'fill') k.layoutSizingVertical = 'FILL'; };
function F(o = {}, ...kids) {
  const n = figma.createFrame(); n.name = o.n || (o.d === 'H' ? 'row' : 'stack');
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL'; n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO';
  n.itemSpacing = o.gap || 0;
  const [t, r = t, b = t, l = r] = [].concat(o.p || 0); n.paddingTop = t; n.paddingRight = r; n.paddingBottom = b; n.paddingLeft = l;
  n.fills = o.fill ? paint(o.fill, o.op) : [];
  if (o.stroke) { n.strokes = paint(o.stroke); n.strokeWeight = o.sw || 1; }
  if (o.r) n.cornerRadius = o.r;
  if (o.align) n.counterAxisAlignItems = o.align;
  if (o.justify) n.primaryAxisAlignItems = o.justify;
  n.clipsContent = !!o.clip;
  if (o.wrap) { n.layoutWrap = 'WRAP'; n.counterAxisSpacing = o.gap || 0; }
  for (const k of kids.flat(4)) if (k) { n.appendChild(k); place(k); }
  const fw = typeof o.w === 'number', fh = typeof o.h === 'number';
  if (fw || fh) { n.resize(fw ? o.w : Math.max(n.width, 1), fh ? o.h : Math.max(n.height, 1)); n.layoutSizingHorizontal = fw ? 'FIXED' : 'HUG'; n.layoutSizingVertical = fh ? 'FIXED' : 'HUG'; }
  SZ.set(n.id, o);
  return n;
}
const H = (o, ...k) => F({ align: 'CENTER', ...o, d: 'H' }, ...k);
const KK = /[әғқңөұүһіӘҒҚҢӨҰҮҺІ₸]/g;
function T(chars, style = 'body/medium', color, o = {}) {
  const t = figma.createText();
  t.fontName = TS[style].fontName; t.characters = String(chars); t.name = o.n || 'text';
  t.fontSize = TS[style].fontSize; t.lineHeight = TS[style].lineHeight;
  PEND.push(t.setTextStyleIdAsync(TS[style].id).then(() => { if (TS[style].fontName.family === 'Manrope') for (const m of t.characters.matchAll(KK)) t.setRangeFontName(m.index, m.index + 1, { family: 'Inter', style: 'Bold' }); }));
  t.fills = paint(color || CUR.ink);
  if (t.characters[0] === '★') t.setRangeFills(0, 1, paint('prim:orange/450'));
  if (o.align) t.textAlignHorizontal = o.align;
  if (o.w) t.textAutoResize = 'HEIGHT';
  if (typeof o.w === 'number') t.resize(o.w, t.height);
  SZ.set(t.id, o);
  return t;
}
// Library instance; props keyed by property name without the #id suffix.
function N(name, variant = {}, props = {}, o = {}) {
  const c = COMP[name]; if (!c) throw new Error('no component ' + name);
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) || c.defaultVariant : c;
  const i = base.createInstance();
  const set = {};
  for (const [k, v] of Object.entries(props)) { const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k); if (!key) throw new Error(name + ' has no property ' + k); set[key] = v; }
  if (Object.keys(set).length) i.setProperties(set);
  SZ.set(i.id, o); theme(i);
  return i;
}
const text = (node, layer, value) => { const t = node.findOne((n) => n.type === 'TEXT' && n.name === layer); if (!t) throw new Error(node.name + ' no text ' + layer); t.characters = value; return node; };
function tint(node, color) { for (const n of node.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } return node; }
function I(name, color, size = 24) { const i = tint(COMP['Icon/' + name].createInstance(), color || CUR.acc); if (size !== 24) i.rescale(size / 24); i.name = 'icon'; return i; }
const circle = (icon, o = {}) => F({ n: 'icon circle', w: o.s || 44, h: o.s || 44, r: o.r || 99, fill: o.fill || CUR.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.color || CUR.acc, o.i || 22));
// Neutral photo placeholder (no copied imagery).
const photo = (w, h, r = 12, o = {}) => F({ n: 'photo placeholder', w, h, r, fill: o.fill || 'skeleton', align: 'CENTER', justify: 'CENTER', ...o }, I('image', CUR.hint, Math.min(28, h - 8)));
const badge = (kind, label) => text(N('StatusBadge', { Kind: kind }), 'text', label);
function btn(label, style = 'primary', o = {}) { const i = N('Button', { Style: style, State: o.state || 'Default' }, { Label: label, 'Show icon': !!o.icon }, { w: o.w || 'fill' }); if (o.icon) { const ic = i.findOne((n) => n.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + o.icon]); tint(ic, style === 'primary' ? CUR.on : CUR.acc); } return i; }
function chip(label, on) { const c = N('Chip', { Selected: on ? 'true' : 'false', State: 'Default' }, { Label: label }); c.fills = paint(on ? CUR.acc : CUR.card); c.strokes = on ? [] : paint(CUR.line); for (const t of c.findAll((n) => n.type === 'TEXT')) t.fills = paint(on ? CUR.on : CUR.ink); for (const k of c.children) if (k.type === 'INSTANCE') k.visible = false; c.paddingLeft = c.paddingRight = 12; return c; }
const status = () => H({ n: 'status bar', w: 'fill', p: [12, 24, 4, 24], justify: 'SPACE_BETWEEN' }, T('9:41', 'body/strong'), H({ gap: 6 }, T('●●● ▮', 'body/small')));
// Library BottomNavigation (4 items) with swapped icons and labels.
function nav4(items, sel) {
  const n = N('BottomNavigation', { Selected: String(sel) }, {}, { w: 'fill' });
  items.forEach(([icon, label], k) => { const item = n.findOne((x) => x.name === 'item ' + (k + 1)); const ic = item.findOne((x) => x.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + icon]); tint(ic, k + 1 === sel ? CUR.acc : CUR.hint); text(item, 'Label ' + (k + 1), label); });
  return n;
}
// Local components: created once in section "Local components", then instantiated.
function localSection() {
  let s = page.children.find((c) => c.type === 'SECTION' && c.name === 'Local components');
  if (!s) { s = figma.createSection(); s.name = 'Local components'; s.x = 0; s.y = -900; s.resizeWithoutConstraints(2400, 700); }
  return s;
}
function L(name, make, o = {}) {
  const s = localSection();
  let c = s.children.find((x) => x.name === name);
  if (!c) { const f = make(); c = figma.createComponentFromNode(f); c.name = name; s.appendChild(c); const prev = s.children.slice(0, -1).reduce((m, x) => Math.max(m, x.x + x.width + 40), 40); c.x = prev; c.y = 60; s.resizeWithoutConstraints(Math.max(s.width, prev + c.width + 40), Math.max(s.height, c.height + 120)); }
  const i = c.createInstance(); SZ.set(i.id, o); return i;
}
const swapIcon = (node, name, color) => { const ic = node.findOne((x) => x.type === 'INSTANCE' && x.name === 'icon'); ic.swapComponent(COMP['Icon/' + name]); tint(ic, color || CUR.acc); return node; };
// Screen shell: fixed phone frame; body grows between header and footer.
function phone(name, { head = [], body = [], foot = [], h = 844, bg, gap = 12, p = [8, 16, 12, 16] }) {
  const s = F({ n: name, w: 390, h, fill: bg || CUR.bg, clip: true }, head, F({ n: 'body', w: 'fill', h: 'fill', gap, p, clip: true }, body), foot);
  return s;
}
const overflow = (s) => { const b = s.findOne((n) => n.name === 'body' && n.parent === s); if (!b) return 0; const last = b.children[b.children.length - 1]; return last ? Math.round(last.y + last.height + b.paddingBottom - b.height) : 0; };
// Appends screens to the direction section, keeping other frames; a frame with the same name is replaced.
async function section(screens) {
  await Promise.all(PEND);
  const s = await figma.getNodeByIdAsync(SECTION_ID);
  const names = screens.map(([, f]) => f.name);
  for (const c of s.children.slice()) if (names.includes(c.name) && !screens.some(([, f]) => f.id === c.id)) c.remove();
  let x = s.children.filter((c) => !screens.some(([, f]) => f.id === c.id)).reduce((m, c) => Math.max(m, c.x + c.width + 80), 80);
  for (const [, f] of screens) { s.appendChild(f); f.x = x; f.y = 80; x += f.width + 80; }
  const size = s.children.reduce((m, c) => [Math.max(m[0], c.x + c.width + 80), Math.max(m[1], c.y + c.height + 80)], [2400, 1200]);
  s.resizeWithoutConstraints(size[0], size[1]);
  let top = 0;
  for (const other of page.children.filter((c) => c.type === 'SECTION' && c.name !== 'Local components').sort((a, b) => a.y - b.y)) { other.y = top; top += other.height + 200; }
  return { section: s.id, screens: screens.map(([id, f]) => ({ id, nodeId: f.id, overflow: overflow(f) })) };
}
// ---- end lib ----
