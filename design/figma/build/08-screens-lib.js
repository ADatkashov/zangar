// STATUS 2026-12-29: NOT RUN. The Figma Starter plan MCP call limit was reached first; syntax-checked only.
// Shared helpers for app screens on page Patterns. Prepend to 09..13 and run with use_figma.
const page = figma.root.children.find((p) => p.name === 'Patterns'); await figma.setCurrentPageAsync(page);
const lib = figma.root.children.find((p) => p.name === 'Components'); await lib.loadAsync();
for (const f of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family: f[0], style: f[1] });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const COMP = Object.fromEntries(lib.findAllWithCriteria({ types: ['COMPONENT','COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET').map((c) => [c.name, c]));
const col = (n) => COLS.find((c) => c.name === n);
const va = (c, n) => { const v = VARS.find((x) => x.variableCollectionId === col(c).id && x.name === n); if (!v) throw new Error('no var ' + c + ' ' + n); return v; };
// token: 'ink' (Semantic) | 'client:accent' (Theme) | 'prim:violet/800' (Primitive)
const V = (t) => { if (t.startsWith('prim:')) return va('Primitive', 'color/' + t.slice(5)); const [a, b] = t.split(':'); return b ? va('Theme', a + '/color/' + b) : va('Semantic', 'color/' + a); };
const paint = (t, op) => { const p = figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: 0.5, g: 0.5, b: 0.5 } }, 'color', V(t)); return [op == null ? p : { ...p, opacity: op }]; };
const PEND = [], SZ = new Map();
const APP = {
  client: { bg: 'client:page', card: 'client:card', ink: 'client:ink', hint: 'client:hint', acc: 'client:accent', soft: 'client:accentSoft', line: 'client:cardBorder', on: 'onPrimary' },
  pro: { bg: 'pro:background', card: 'card', ink: 'ink', hint: 'muted', acc: 'pro:primary', soft: 'pro:primaryContainer', line: 'outline', on: 'pro:onPrimary' },
  business: { bg: 'business:background', card: 'business:card', ink: 'ink', hint: 'muted', acc: 'business:primary', soft: 'business:primaryContainer', line: 'prim:violet/100', on: 'business:onPrimary' },
};
let CUR = APP.client;
const use = (k) => (CUR = APP[k]);
function theme(node) {
  const map = {};
  const put = (from, to) => { map[from.id] = V(to); };
  put(V('primary'), CUR.acc); put(V('primaryContainer'), CUR.soft); put(V('onPrimaryContainer'), CUR.acc); put(V('confirmedFg'), CUR.acc); put(V('confirmedBg'), CUR.soft);
  for (const [n, t] of [['button/primary/background', CUR.acc], ['button/secondary/border', CUR.acc], ['button/secondary/foreground', CUR.acc], ['button/text/foreground', CUR.acc], ['input/focusBorder', CUR.acc], ['navigationBar/indicator', CUR.soft]]) put(va('Component', n), t);
  for (const n of [node, ...('findAll' in node ? node.findAll(() => true) : [])]) for (const k of ['fills', 'strokes']) {
    if (!(k in n) || !Array.isArray(n[k]) || !n[k].length) continue;
    let hit = false;
    const next = n[k].map((p) => { const id = p.boundVariables && p.boundVariables.color && p.boundVariables.color.id; if (!map[id]) return p; hit = true; return figma.variables.setBoundVariableForPaint(p, 'color', map[id]); });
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
function chip(label, on) { const c = N('Chip', { Selected: on ? 'true' : 'false', State: 'Default' }, { Label: label }); c.fills = paint(on ? CUR.acc : CUR.card); c.strokes = on ? [] : paint(CUR.line); for (const t of c.findAll((n) => n.type === 'TEXT')) t.fills = paint(on ? CUR.on : CUR.ink); return c; }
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
async function section(title, screens) {
  await Promise.all(PEND);
  let s = page.children.find((c) => c.type === 'SECTION' && c.name === title);
  if (s) s.remove();
  s = figma.createSection(); s.name = title;
  const y = page.children.filter((c) => c !== s).reduce((m, c) => Math.max(m, c.y + c.height + 200), 0);
  s.x = 0; s.y = y;
  let x = 80, maxH = 0;
  for (const [id, f] of screens) { s.appendChild(f); f.x = x; f.y = 80; x += f.width + 80; maxH = Math.max(maxH, f.height); }
  s.resizeWithoutConstraints(x, maxH + 160);
  return { section: s.id, screens: screens.map(([id, f]) => ({ id, nodeId: f.id, overflow: overflow(f) })) };
}
// ---- end lib ----
