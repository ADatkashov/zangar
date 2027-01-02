// ZANGAR Control, second set (part A): 22 Beauty and 29 Home Services screens for Figma page "04 — Control"
// (32:1490), sections 32:1491 and 32:1492. References: registry records in design/figma/screens.json.
// Run with use_figma (file 7kPoFF8gwuCOJSOe2rkZzU). The file is over the 50000 character limit, so send
//   `const BATCH = <n>;` + everything above the first batch marker + the single wanted `if (BATCH === n)` block.
// Self-contained: the helpers are the subset of 08-screens-lib.js / 13-control-screens.js used here (same names),
// so the library is not prepended. A frame with the same name is replaced; only sections 32:1491-32:1493 are
// resized or moved (the library section() helper is not used because it restacks every section).
// CT-HS-020 and CT-HS-027 are clones of frames 42:3351 and 42:10939.
const page = await figma.getNodeByIdAsync('32:1490'); await figma.setCurrentPageAsync(page);
const lib = figma.root.children.find((p) => p.name === '00 — Components'); await lib.loadAsync();
for (const f of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family: f[0], style: f[1] });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const COMP = Object.fromEntries(lib.findAllWithCriteria({ types: ['COMPONENT','COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET').map((c) => [c.name, c]));
const col = (n) => COLS.find((c) => c.name === n);
const va = (c, n) => { const v = VARS.find((x) => x.variableCollectionId === col(c).id && x.name === n); if (!v) throw new Error('no var ' + c + ' ' + n); return v; };
const V = (t) => { if (t.startsWith('prim:')) return va('Primitive', 'color/' + t.slice(5)); return va('Semantic', 'color/' + t); };
const paint = (t, op) => { const v = V(t), c = v.resolveForConsumer(page).value; const p = figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: c.r, g: c.g, b: c.b } }, 'color', v); return [op == null ? p : { ...p, opacity: op }]; };
const PEND = [], SZ = new Map();
const place = (k) => { const s = SZ.get(k.id); if (!s) return; if (s.w === 'fill') k.layoutSizingHorizontal = 'FILL'; if (s.h === 'fill') k.layoutSizingVertical = 'FILL'; };
function F(o = {}, ...kids) {
  const n = figma.createFrame(); n.name = o.n || (o.d === 'H' ? 'row' : 'stack');
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL'; n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO';
  n.itemSpacing = o.gap || 0;
  const [t, r = t, b = t, l = r] = [].concat(o.p || 0); n.paddingTop = t; n.paddingRight = r; n.paddingBottom = b; n.paddingLeft = l;
  n.fills = o.fill ? paint(o.fill) : [];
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
  t.fills = paint(color || 'ink');
  if (t.characters[0] === '★') t.setRangeFills(0, 1, paint('prim:orange/450'));
  if (o.align) t.textAlignHorizontal = o.align;
  if (o.w) t.textAutoResize = 'HEIGHT';
  if (typeof o.w === 'number') t.resize(o.w, t.height);
  SZ.set(t.id, o);
  return t;
}
function N(name, variant = {}, props = {}, o = {}) {
  const c = COMP[name]; if (!c) throw new Error('no component ' + name);
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) || c.defaultVariant : c;
  const i = base.createInstance();
  const set = {};
  for (const [k, v] of Object.entries(props)) { const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k); if (!key) throw new Error(name + ' has no property ' + k); set[key] = v; }
  if (Object.keys(set).length) i.setProperties(set);
  SZ.set(i.id, o);
  return i;
}
const text = (node, layer, value) => { const t = node.findOne((n) => n.type === 'TEXT' && n.name === layer); if (!t) throw new Error(node.name + ' no text ' + layer); t.characters = value; return node; };
function tint(node, color) { for (const n of node.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } return node; }
function I(name, color, size = 24) { const i = tint(COMP['Icon/' + name].createInstance(), color || 'primary'); if (size !== 24) i.rescale(size / 24); i.name = 'icon'; return i; }
const circle = (icon, o = {}) => F({ n: 'icon circle', w: o.s || 44, h: o.s || 44, r: o.r || 99, fill: o.fill || 'primaryContainer', align: 'CENTER', justify: 'CENTER' }, I(icon, o.color || 'primary', o.i || 22));
const photo = (w, h, r = 12, o = {}) => F({ n: 'photo placeholder', w, h, r, fill: o.fill || 'skeleton', align: 'CENTER', justify: 'CENTER', ...o }, I('image', 'muted', Math.min(28, h - 8)));
const badge = (kind, label) => text(N('StatusBadge', { Kind: kind }), 'text', label);
const localSection = () => page.children.find((c) => c.type === 'SECTION' && c.name === 'Local components');
const W = (t, style = 'body/medium', op, o) => { const x = T(t, style, 'prim:white/0', o); if (op != null) x.opacity = op; return x; };
function sidebar(active) {
  const c = localSection().children.find((x) => x.name === 'Control sidebar');
  const i = c.createInstance(); SZ.set(i.id, { h: 'fill' });
  const on = i.findOne((n) => n.name === 'nav:' + active);
  if (on) { on.fills = paint('prim:violet/450'); on.findOne((n) => n.type === 'TEXT').opacity = 1; }
  if (active !== 'Инфраструктура БД') i.findOne((n) => n.name === 'nav:Инфраструктура БД').visible = false;
  return i;
}
const bottomLine = (n) => { n.strokes = paint('outline'); n.strokeTopWeight = 0; n.strokeLeftWeight = 0; n.strokeRightWeight = 0; n.strokeBottomWeight = 1; return n; };
function seg(items, sel, o = {}) { return H({ n: 'segmented', p: 3, gap: 2, r: 12, fill: 'card', stroke: 'outline', ...o }, items.map((t, k) => H({ h: 32, p: [0, 14], r: 8, fill: k === sel ? 'prim:violet/450' : null }, T(t, 'label/badge', k === sel ? 'prim:white/0' : 'muted')))); }
const avatar = (t) => N('Avatar', { Size: '32', Content: 'initials' }, { Initials: t });
function topbar(crumbs, domain) {
  const parts = [].concat(crumbs);
  return bottomLine(H({ n: 'top bar', w: 'fill', h: 60, p: [0, 24], justify: 'SPACE_BETWEEN' },
    parts.length === 3 ? N('Breadcrumbs', {}, { 'Level 1': parts[0], 'Level 2': parts[1], Current: parts[2] }) : H({ gap: 8 }, parts.map((p, k) => [k ? I('chevron-right', 'muted', 14) : null, T(p, 'body/medium', k === parts.length - 1 && k ? 'ink' : 'muted')])),
    H({ gap: 16 }, domain == null ? null : seg(['Все', 'Home Services', 'Beauty'], domain), I('bell', 'ink', 20), H({ gap: 8 }, avatar('А'), T('Администратор', 'body/medium'), I('chevron-down', 'ink', 16)))));
}
function screen(name, o, ...kids) {
  return F({ n: name, d: 'H', w: 1440, h: o.h || 900, fill: 'background', clip: true },
    sidebar(o.nav), F({ n: 'main', w: 'fill', h: 'fill' }, topbar(o.crumbs, o.domain), F({ n: 'body', w: 'fill', h: 'fill', p: [20, 24], gap: 16, clip: true }, kids)));
}
function btnS(label, style = 'primary', icon, o = {}) {
  const i = N('Button', { Style: style, State: 'Default' }, { Label: label, 'Show icon': !!icon }, o);
  if (icon) { const ic = i.findOne((n) => n.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + icon]); tint(ic, style === 'primary' ? 'onPrimary' : style === 'destructive' ? 'onDanger' : 'primary'); }
  if (o.w !== 'fill') i.layoutSizingHorizontal = 'HUG'; i.resize(i.width, 40); return i;
}
const head = (title, sub, ...actions) => H({ n: 'page head', w: 'fill', justify: 'SPACE_BETWEEN', gap: 16 }, F({ gap: 2 }, T(title, 'title/large'), sub ? T(sub, 'body/small', 'muted') : null), actions.length ? H({ gap: 10 }, actions) : null);
const card = (o, ...k) => F({ n: 'card', fill: 'card', stroke: 'outline', r: 12, p: 16, gap: 12, ...o }, k);
const ibox = (icon, s = 36, fill = 'prim:violet/50', color = 'prim:violet/450') => F({ n: 'icon box', w: s, h: s, r: 8, fill, align: 'CENTER', justify: 'CENTER' }, I(icon, color, Math.round(s * 0.55)));
const kpi = (icon, label, value, sub, subColor = 'muted') => card({ w: 'fill', gap: 8 }, H({ gap: 10 }, ibox(icon), T(label, 'body/medium', 'muted')), T(value, 'headline/medium'), sub ? T(sub, 'body/small', subColor) : null);
const kpiH = (icon, label, value, sub, subColor = 'muted', tone) => card({ d: 'H', w: 'fill', align: 'CENTER', p: 14 }, ibox(icon, 40, tone ? tone + 'Bg' : 'prim:violet/50', tone ? tone + 'Fg' : 'prim:violet/450'), F({ gap: 2 }, T(label, 'body/small', 'muted'), T(value, 'title/medium'), sub ? T(sub, 'body/small', subColor) : null));
const kpis = (...k) => H({ n: 'kpis', w: 'fill', gap: 16, align: 'MIN' }, k);
const filt = (label, o = {}) => H({ n: 'filter', h: 40, p: [0, 12], gap: 10, r: 12, fill: 'card', stroke: 'outline', justify: 'SPACE_BETWEEN', ...o }, T(label, 'body/medium', 'muted'), I('chevron-down', 'muted', 16));
const search = (ph, o = {}) => H({ n: 'search', h: 40, p: [0, 12], gap: 8, r: 12, fill: 'card', stroke: 'outline', w: 'fill', ...o }, I('search', 'muted', 18), T(ph, 'body/medium', 'muted'));
const filters = (...k) => H({ n: 'filters', w: 'fill', gap: 8 }, k);
function utabs(items, sel) { return bottomLine(H({ n: 'tabs', w: 'fill', gap: 24, align: 'MIN' }, items.map((t, k) => { const x = F({ gap: 8, align: 'CENTER' }, T(t, k === sel ? 'label/badge' : 'body/medium', k === sel ? 'primary' : 'muted'), F({ n: 'indicator', w: 10, h: 2, fill: k === sel ? 'primary' : null })); x.children[1].layoutSizingHorizontal = 'FILL'; return x; }))); }
function ptabs(items, sel) { return H({ n: 'tabs', gap: 8 }, items.map((t, k) => H({ h: 36, p: [0, 16], r: 12, fill: k === sel ? 'primary' : 'card', stroke: k === sel ? null : 'outline' }, T(t, 'label/badge', k === sel ? 'onPrimary' : 'ink')))); }
const two = (a, b, color = 'ink') => F({ gap: 0 }, T(a, 'body/medium', color), T(b, 'body/small', 'muted'));
const strong = (a, color = 'ink') => T(a, 'label/badge', color);
const who = (ini, a, b) => H({ gap: 10 }, avatar(ini), b ? two(a, b) : T(a, 'body/medium'));
const itxt = (icon, t, color = 'ink') => H({ gap: 6 }, I(icon, 'prim:violet/450', 16), T(t, 'body/medium', color));
const check = (on) => N('Checkbox', { Checked: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const more = () => I('more', 'muted', 18);
const sw = (on) => N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
function table(cols, rows, o = {}) {
  const cell = (v, w, header) => { const c = H({ n: 'cell', w: w === 'fill' ? 'fill' : w, gap: 6 }, v == null ? null : typeof v === 'string' ? T(v, header ? 'body/small' : 'body/medium', header ? 'muted' : 'ink') : v); c.clipsContent = true; return c; };
  const row = (vals, header, h) => bottomLine(H({ n: header ? 'table header' : 'table row', w: 'fill', h, p: [0, 14], gap: 10, fill: header ? 'background' : 'card' }, vals.map((v, k) => cell(v, cols[k][1], header))));
  return F({ n: 'table', w: 'fill', fill: 'card', stroke: 'outline', r: 12, clip: true }, row(cols.map((c) => c[0]), true, o.hh || 40), rows.map((r) => row(r, false, o.rh || 48)), o.foot || null);
}
const pager = (text) => H({ n: 'pagination', w: 'fill', p: [4, 14], justify: 'SPACE_BETWEEN' }, T(text, 'body/small', 'muted'), N('Pagination', { Page: 'first' }));
function barChart(series, labels, colors, h = 170) {
  const max = Math.max(...series.flat());
  return H({ n: 'bar chart', w: 'fill', gap: 10, align: 'MAX' }, labels.map((l, k) => F({ w: 'fill', gap: 8, align: 'CENTER' }, H({ w: 'fill', h: h, gap: 3, align: 'MAX' }, series.map((s, j) => F({ n: 'bar', w: 'fill', h: Math.round(h * s[k] / max), fill: colors[j] }))), T(l, 'body/small', 'muted'))));
}
function lineChart(vals, w, h, labels, ticks) {
  const max = Math.max(...ticks), f = figma.createFrame(); f.name = 'line chart'; f.resize(w, h + 22); f.fills = []; f.clipsContent = false;
  const x = (k) => 44 + k * (w - 52) / (vals.length - 1), y = (v) => h - v / max * (h - 8);
  for (const t of ticks) { const l = figma.createRectangle(); l.resize(w - 44, 1); l.x = 44; l.y = y(t); l.fills = paint('outline', 0.6); f.appendChild(l); const s = T(String(t), 'body/small', 'muted'); f.appendChild(s); s.x = 0; s.y = y(t) - 9; }
  const pts = vals.map((v, k) => x(k).toFixed(1) + ' ' + y(v).toFixed(1));
  const path = (d, fill) => { const v = figma.createVector(); v.vectorPaths = [{ windingRule: 'NONZERO', data: d }]; f.appendChild(v); v.x = 44; v.y = Math.min(...vals.map(y)); v.fills = fill ? paint('prim:violet/450') : []; if (fill) v.opacity = 0.16; v.strokes = fill ? [] : paint('prim:violet/450'); v.strokeWeight = 2; };
  path('M ' + pts.join(' L ') + ' L ' + x(vals.length - 1).toFixed(1) + ' ' + h + ' L ' + x(0).toFixed(1) + ' ' + h + ' Z', true);
  path('M ' + pts.join(' L '), false);
  labels.forEach((l, k) => { const s = T(l, 'body/small', 'muted'); f.appendChild(s); s.x = 44 + k * (w - 90) / (labels.length - 1); s.y = h + 6; });
  return f;
}
function donut(parts, size, centre, sub) {
  const f = figma.createFrame(); f.name = 'donut chart'; f.resize(size, size); f.fills = []; let a = -Math.PI / 2; const sum = parts.reduce((m, p) => m + p[0], 0);
  for (const [v, c] of parts) { const e = figma.createEllipse(); e.resize(size, size); const b = a + v / sum * Math.PI * 2; e.arcData = { startingAngle: a, endingAngle: b, innerRadius: 0.68 }; e.fills = paint(c); f.appendChild(e); a = b; }
  const t = T(centre, 'title/medium', 'ink', { align: 'CENTER', w: size }), s = T(sub, 'body/small', 'muted', { align: 'CENTER', w: size }); f.appendChild(t); f.appendChild(s); t.y = size / 2 - 20; s.y = size / 2 + 4; return f;
}
const dot = (c) => F({ n: 'dot', w: 10, h: 10, r: 99, fill: c });
const kv = (a, b, o = {}) => bottomLine(H({ w: 'fill', justify: 'SPACE_BETWEEN', p: [o.p || 8, 0], gap: 12 }, typeof a === 'string' ? T(a, 'body/medium', 'muted') : a, typeof b === 'string' ? T(b, 'label/badge') : b));
const meter = (name, ratio, value, nw = 120, tw = 260) => H({ w: 'fill', gap: 12, p: [6, 0] }, T(name, 'body/medium', 'ink', { w: nw }), H({ n: 'track', w: 'fill', h: 6, r: 99, fill: 'skeleton' }, F({ n: 'value', w: Math.max(6, Math.round(tw * ratio)), h: 6, r: 99, fill: 'prim:violet/450' })), T(value, 'label/badge'));
const listRow = (lead, a, b, trail) => bottomLine(H({ w: 'fill', gap: 12, p: [8, 0] }, lead, F({ w: 'fill' }, T(a, 'label/badge'), T(b, 'body/small', 'muted')), trail));

// ---- helpers of 18-control-more-a.js ----
const st = (k, t) => badge(k, t);
const h2 = (t) => T(t, 'title/medium');
const row = (o, ...k) => H({ w: 'fill', gap: 16, align: 'MIN', ...o }, k);
const colm = (o, ...k) => F({ w: 'fill', gap: 16, ...o }, k);
const input = (value, o = {}) => H({ n: 'input', w: 'fill', h: 40, p: [0, 12], gap: 8, r: 12, fill: 'card', stroke: o.on ? 'primary' : 'outline', justify: 'SPACE_BETWEEN' }, H({ gap: 8 }, o.icon ? I(o.icon, 'muted', 18) : null, T(value, 'body/medium', o.ph ? 'muted' : 'ink')), o.trail ? I(o.trail, 'muted', 16) : null);
const field = (label, value, o = {}) => F({ n: 'field', w: o.w || 'fill', gap: 6 }, label ? T(label, 'label/badge') : null, input(value, o));
const area = (label, value, o = {}) => F({ n: 'field', w: 'fill', gap: 6 }, label ? T(label, 'label/badge') : null, F({ n: 'textarea', w: 'fill', h: o.h || 76, p: 12, r: 12, fill: 'card', stroke: 'outline' }, T(value, 'body/medium', o.ph === false ? 'ink' : 'muted', { w: 'fill' })));
const notice = (icon, t, tone = 'primary') => { const bg = { primary: 'confirmedBg', pending: 'pendingBg', success: 'successBg', danger: 'prim:violet/50' }[tone]; const fg = { primary: 'confirmedFg', pending: 'pendingFg', success: 'successFg', danger: 'danger' }[tone]; return H({ n: 'notice', w: 'fill', gap: 10, p: [10, 14], r: 12, fill: bg }, I(icon, fg, 18), T(t, 'body/small', fg, { w: 'fill' })); };
const timeline = (items) => F({ n: 'timeline', w: 'fill', gap: 10 }, items.map(([a, b]) => H({ w: 'fill', gap: 12, align: 'MIN' }, F({ p: [5, 0, 0, 0] }, dot('prim:violet/450')), F({ w: 'fill' }, T(a, 'label/badge'), T(b, 'body/small', 'muted')))));
const radio = (on, label) => N('Radio', { Selected: on ? 'true' : 'false', State: 'Default' }, { Label: label, 'Show label': true });
const cbl = (on, label) => N('Checkbox', { Checked: on ? 'true' : 'false', State: 'Default' }, { Label: label, 'Show label': true });
const acts = (...k) => H({ n: 'actions', w: 'fill', gap: 10, justify: 'MAX' }, k);
const tag = (t, icon) => H({ h: 26, p: [0, 10], gap: 6, r: 99, fill: 'primaryContainer' }, icon ? I(icon, 'primary', 14) : null, T(t, 'label/badge', 'onPrimaryContainer'));
const sq = (icon) => F({ n: 'icon button', w: 32, h: 32, r: 8, fill: 'card', stroke: 'outline', align: 'CENTER', justify: 'CENTER' }, I(icon, 'muted', 16));
const stars = (n, date) => H({ w: 'fill', justify: 'SPACE_BETWEEN' }, H({ gap: 2 }, [1,2,3,4,5].map((k) => I('star', k <= n ? 'prim:orange/450' : 'muted', 16))), T(date, 'body/small', 'muted'));
const emptyBlock = (icon, title, sub, action) => F({ n: 'state', w: 'fill', h: 'fill', gap: 12, align: 'CENTER', justify: 'CENTER' }, ibox(icon, 64), h2(title), T(sub, 'body/medium', 'muted', { w: 380, align: 'CENTER' }), action || null);
// auth screens: no sidebar, centred card
function auth(name, cardW, ...kids) {
  return F({ n: name, w: 1440, h: 1024, fill: 'background', clip: true },
    H({ n: 'top bar', w: 'fill', h: 72, p: [0, 40], justify: 'SPACE_BETWEEN' }, H({ gap: 10 }, F({ n: 'logo placeholder', w: 36, h: 36, r: 12, fill: 'prim:violet/600', align: 'CENTER', justify: 'CENTER' }, W('Z', 'title/medium')), T('ZANGAR Control', 'title/medium')), H({ gap: 6 }, T('RU', 'label/badge'), I('chevron-down', 'ink', 16))),
    F({ n: 'body', w: 'fill', h: 'fill', align: 'CENTER', justify: 'CENTER' }, card({ n: 'auth card', w: cardW, p: 40, gap: 16, r: 24, align: 'CENTER' }, kids)));
}
const illu = (icon) => F({ n: 'illustration placeholder', w: 200, h: 130, r: 24, fill: 'primaryContainer', align: 'CENTER', justify: 'CENTER' }, I(icon, 'primary', 64));
const otp = (digits) => H({ n: 'otp', gap: 10 }, digits.map((d, k) => F({ n: 'digit', w: 52, h: 56, r: 12, fill: 'card', stroke: (d && k === 5) || (!d && k === 0) ? 'primary' : 'outline', align: 'CENTER', justify: 'CENTER' }, T(d || ' ', 'title/large'))));
const link = (t, icon) => H({ gap: 8 }, icon ? I(icon, 'primary', 18) : null, T(t, 'label/badge', 'primary'));
const thumb = (s = 36) => F({ n: 'photo placeholder', w: s, h: s, r: 99, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, I('user', 'muted', Math.round(s * 0.55)));
// ---- placement: own rows below existing content; only the three original sections are resized/shifted ----
const HSIDS = 'CT-HS-001 CT-HS-002 CT-HS-003 CT-HS-004 CT-HS-005 CT-HS-006 CT-HS-007 CT-HS-008 CT-HS-020 CT-HS-025 CT-HS-027 CT-HS-028 CT-HS-029 CT-HS-030 CT-HS-031 CT-HS-032 CT-HS-033 CT-HS-034 CT-HS-036 CT-HS-038 CT-HS-039 CT-HS-040 CT-HS-041 CT-HS-042 CT-HS-043 CT-HS-044 CT-HS-045 CT-HS-046 CT-HS-047'.split(' ');
const BEIDS = 'CT-BE-005 CT-BE-006 CT-BE-007 CT-BE-008 CT-BE-009 CT-BE-010 CT-BE-011 CT-BE-012 CT-BE-013 CT-BE-015 CT-BE-016 CT-BE-017 CT-BE-018 CT-BE-019 CT-BE-020 CT-BE-021 CT-BE-022 CT-BE-029 CT-BE-030 CT-BE-031 CT-BE-032 CT-BE-033'.split(' ');
async function put(list) {
  await Promise.all(PEND);
  const out = [];
  for (const [id, f, noteText] of list) {
    const be = id.startsWith('CT-BE'); const k = (be ? BEIDS : HSIDS).indexOf(id); if (k < 0) throw new Error('unknown ' + id);
    const s = await figma.getNodeByIdAsync(be ? '32:1492' : '32:1491');
    for (const c of s.children.slice()) if (c.id !== f.id && (c.name === f.name || c.name === 'annotation ' + id)) c.remove();
    s.appendChild(f); f.x = 80 + (k % 8) * 1520; f.y = 1200 + Math.floor(k / 8) * 1340;
    let bottom = f.y + f.height;
    if (noteText) { const a = F({ n: 'annotation ' + id, w: f.width, p: 12, r: 12, fill: 'card', stroke: 'danger', sw: 2 }, T(noteText, 'body/strong', 'danger', { w: 'fill' })); await Promise.all(PEND); s.appendChild(a); a.x = f.x; a.y = bottom + 20; bottom = a.y + a.height; }
    s.resizeWithoutConstraints(Math.max(s.width, f.x + f.width + 80), Math.max(s.height, bottom + 80));
    const body = f.findOne((n) => n.name === 'body'); let over = 0;
    if (body && body.layoutMode === 'VERTICAL' && body.children.length) { const last = body.children[body.children.length - 1]; over = Math.round(last.y + last.height + body.paddingBottom - body.height); }
    out.push({ id, nodeId: f.id, over: over > 0 ? over : 0 });
  }
  const hs = await figma.getNodeByIdAsync('32:1491'), be = await figma.getNodeByIdAsync('32:1492'), pl = await figma.getNodeByIdAsync('32:1493');
  be.y = hs.y + hs.height + 200; pl.y = be.y + be.height + 200;
  return out;
}

// fixed column widths for tables whose default sizing clips content
function widths(frame, W, gap) { for (const r of frame.findAll((n) => n.name === 'table header' || n.name === 'table row')) { r.itemSpacing = gap; r.paddingLeft = r.paddingRight = 10; r.children.forEach((c, k) => { if (W[k] === 'fill') c.layoutSizingHorizontal = 'FILL'; else { c.layoutSizingHorizontal = 'FIXED'; c.resize(W[k], c.height); } }); } }

// ==== batch 0: CT-BE-005..009 ====
if (BATCH === 0) {
// ==== batch B1: CT-BE-005..009 ====
const salonHead = () => head('Салон «Лаванда-Тест»', 'Алматы, ул. Примерная, 12 · подключён 04.11.2026', st('success','Активен'), btnS('Изменить','secondary'), btnS('Ограничить','secondary','block'));
const tabs = (i) => utabs(['Обзор','Филиалы','Мастера','Услуги','Портфолио','История'], i);
const a = screen('CT-BE-005 · Salon detail', { nav: 'Бизнес', crumbs: ['Бизнес','Салон «Лаванда-Тест»'], domain: 2 },
  salonHead(), tabs(0),
  kpis(kpi('calendar','Записи за месяц','164','↑ 9%','successFg'), kpi('check','Завершено','141','86%'), kpi('star','Рейтинг','4,8','41 отзыв'), kpi('user','Мастера','6','5 принимают записи')),
  row({},
    card({ w: 'fill', gap: 0 }, h2('Профиль'), [['Город','Алматы'],['Адрес','ул. Примерная, 12'],['Координаты','43.2380, 76.9450'],['Часовой пояс','Asia/Almaty'],['Владелец (subject)','9f3c...a81e'],['Комиссия ZANGAR','0%']].map(([k,v]) => kv(k,v))),
    card({ w: 'fill', gap: 0 }, h2('Часы работы'), kv('Пн – Пт','10:00 – 20:00'), kv('Суббота','10:00 – 19:00'), kv('Воскресенье','Выходной'), notice('clock','Расписание меняет только салон в ZANGAR Business.'))));
const b = screen('CT-BE-006 · Salon create', { nav: 'Бизнес', crumbs: ['Бизнес','Подключение салона'], domain: 2 },
  head('Подключить салон','Создаёт партнёра Beauty и связывает аккаунт владельца'),
  row({},
    card({ w: 'fill' }, h2('Данные салона'), row({}, field('Название *','Студия «Пион-Пример»'), field('Город *','Астана',{trail:'chevron-down'})), row({}, field('Адрес','ул. Тестовая, 45'), field('Часовой пояс','Asia/Almaty')), row({}, field('Широта','51.1280'), field('Долгота','71.4300')), field('Идентификатор аккаунта владельца *','b27d4e10-0000-4000-8000-000000000000'), acts(btnS('Отмена','secondary'), btnS('Подключить','primary'))),
    card({ w: 320 }, h2('Что произойдёт'), ['Салон появится в реестре Beauty','Владелец получит доступ в ZANGAR Business','В каталоге клиента салон виден после добавления услуг, мастеров и расписания'].map((t) => H({ w: 'fill', gap: 12 }, ibox('check'), T(t,'body/medium','ink',{ w: 'fill' }))))));
const c = screen('CT-BE-007 · Salon branches', { nav: 'Бизнес', crumbs: ['Бизнес','Салон «Лаванда-Тест»','Филиалы'], domain: 2 },
  salonHead(), tabs(1),
  table([['Филиал','fill'],['Город',120],['Мастера',160],['Часы',170],['Статус',150]],
    [['01','Основной','ул. Примерная, 12','6 мастеров','10:00 – 20:00','success','Активен'],['02','На Образцовом','пр. Образцовый, 40','3 мастера','11:00 – 21:00','success','Активен'],['03','Демо-молл','мкр. Демо, 1, 2 этаж','0 мастеров','Не заданы','pending','Черновик']].map(([i,n,ad,m,h,k,s]) => [who(i,n,ad),'Алматы',m,h,st(k,s)]), { rh: 56 }),
  notice('info','Филиалы добавляет салон. Control проверяет и может отключить филиал.'));
const d = screen('CT-BE-008 · Specialists', { nav: 'Специалисты', crumbs: 'Специалисты', domain: 2 },
  head('Специалисты','Проверка и ограничения мастеров Beauty'),
  utabs(['На проверке · 2','Подтверждённые · 87','Ограниченные · 1','Все'],0),
  filters(search('Имя мастера или салон'), filt('Город: все'), filt('Специализация: все')),
  table([['Мастер','fill'],['Салон',220],['Что проверить',170],['Обновлён',130],['Статус',150]],
    [['МТ','Мастер Тестова А.','Парикмахер-колорист','Салон «Лаванда-Тест»','Документы, фото','27.12, 10:15','pending','На проверке'],['МП','Мастер Примеров Б.','Барбер','Барбершоп «Север-Демо»','Фото профиля','26.12, 18:02','pending','На проверке'],['МО','Мастер Образцова В.','Nail-мастер','Nail-студия «Мята»','—','20.12, 09:40','success','Подтверждён'],['ММ','Мастер Макетов Г.','Массажист','SPA «Тихий сад»','Жалоба клиента','19.12, 14:11','danger','Ограничен'],['МД','Мастер Демидова Д.','Бровист','Brow-бар «Дуга»','—','12.12, 12:30','success','Подтверждён'],['МУ','Мастер Учебный Е.','Стилист','Салон «Янтарь-Тест»','Фото не загружено','11.12, 16:05','neutral','Возвращён']].map(([i,n,sp,sl,w,u,k,s]) => [who(i,n,sp),sl,w,u,st(k,s)]), { rh: 52, foot: pager('1–6 из 90') }));
const e = screen('CT-BE-009 · Specialist detail', { nav: 'Специалисты', crumbs: ['Специалисты','Мастер Тестова А.'], domain: 2 },
  head('Мастер Тестова А.','Салон «Лаванда-Тест» · Алматы', st('pending','На проверке'), btnS('Отклонить','secondary','close'), btnS('Подтвердить','primary','check')),
  row({},
    card({ w: 'fill', h: 368, gap: 0 }, h2('Профиль'), who('МТ','Мастер Тестова А.','Аккаунт Pro привязан'), kv('Специализация','Стрижки, окрашивание'), kv('Услуги салона','8'), kv('Принимает записи','Да'), kv('Записей завершено','0')),
    card({ w: 'fill', h: 368 }, h2('Материалы на проверке'), row({ gap: 10 }, photo(240,120,12), photo(240,120,12)), cbl(true,'Фото профиля соответствует правилам'), cbl(true,'Имя и специализация заполнены'), cbl(false,'Документы о квалификации проверены'))),
  card({ w: 'fill' }, h2('Комментарий для салона'), area('Причина обязательна при отклонении','Например: фото низкого качества')));
return put([
  ['CT-BE-005', a, 'Не реализовано: кнопка «Изменить» (API не редактирует салон), вкладки «Филиалы» и «Портфолио», показатель за месяц (в API только за всё время), координаты, владелец и комиссия в профиле.'],
  ['CT-BE-006', b],
  ['CT-BE-007', c, 'Не реализовано: филиалы салона (нет API и экрана в Control).'],
  ['CT-BE-008', d, 'Не реализовано: отдельный реестр мастеров Beauty и очередь проверки (нет списка мастеров в API). Есть только мастера внутри карточки салона с ограничением и восстановлением.'],
  ['CT-BE-009', e, 'Не реализовано: отдельная карточка проверки мастера, материалы, чек-лист, подтверждение и отклонение (в API только ограничить или восстановить мастера с причиной).']]);
}

// ==== batch 1: CT-BE-010..017 ====
if (BATCH === 1) {
// ==== batch B2: CT-BE-010..017 ====
const tile = (name, sub, k, s, tone) => card({ w: 270, p: 6, gap: 4 }, photo(258,124,8,{ fill: tone }), T(name,'label/badge'), T(sub,'body/small','muted'), st(k,s));
const a = screen('CT-BE-010 · Portfolio', { nav: 'Каталог', crumbs: ['Каталог','Портфолио'], domain: 2 },
  head('Портфолио и фото','Фото услуг, мастеров и логотипы салонов', btnS('Одобрить выбранные','primary','check')),
  utabs(['На проверке · 12','Опубликованные','Скрытые'],0),
  H({ w: 'fill', gap: 12, wrap: true, align: 'MIN' }, [['Салон «Лаванда-Тест»','Окрашивание','pending','На проверке'],['Nail-студия «Мята»','Маникюр','pending','На проверке'],['SPA «Тихий сад»','Интерьер','danger','Скрыто'],['Барбершоп «Север-Демо»','Стрижка','pending','На проверке'],['Brow-бар «Дуга»','Брови','success','Опубликовано'],['Салон «Янтарь-Тест»','Укладка','pending','На проверке'],['Студия «Пион-Пример»','Макияж','pending','На проверке'],['Салон «Лаванда-Тест»','Уход за лицом','success','Опубликовано']].map(([n,s,k,t]) => tile(n,s,k,t,'skeleton'))));
const b = screen('CT-BE-011 · Services', { nav: 'Каталог', crumbs: ['Каталог','Услуги'], domain: 2 },
  head('Услуги салонов','Названия, цены и длительность, которые видит клиент'),
  filters(search('Услуга или салон'), filt('Категория: все'), filt('Статус: все')),
  table([['Услуга','fill'],['Салон',220],['Категория',180],['Цена',110],['Длительность',120],['Статус',140]],
    [['ЖС','Женская стрижка','Фиксированная цена','Салон «Лаванда-Тест»','Стрижки и укладки','8 000 ₸','60 мин','success','Активна'],['ОК','Окрашивание в тон','Цена «от»','Салон «Лаванда-Тест»','Окрашивание','от 18 000 ₸','150 мин','pending','На проверке'],['МП','Маникюр с покрытием','Фиксированная цена','Nail-студия «Мята»','Ногти','7 000 ₸','90 мин','success','Активна'],['СБ','Стрижка + борода','Фиксированная цена','Барбершоп «Север-Демо»','Барбершоп','9 500 ₸','75 мин','success','Активна'],['МС','Массаж спины','Цена «от»','SPA «Тихий сад»','Массаж и тело','от 10 000 ₸','45 мин','danger','Скрыта'],['КБ','Коррекция бровей','Фиксированная цена','Brow-бар «Дуга»','Брови и ресницы','3 500 ₸','30 мин','neutral','Выключена']].map(([i,n,p,sl,cat,pr,d,k,s]) => [who(i,n,p),sl,cat,pr,d,st(k,s)]), { rh: 50, foot: pager('1–6 из 214') }));
const c = screen('CT-BE-012 · Categories', { nav: 'Каталог', crumbs: ['Каталог','Категории'], domain: 2 },
  head('Категории','Общий справочник направления Beauty', btnS('Новая категория','primary','plus')),
  table([['Категория','fill'],['Код',160],['Қазақша',190],['English',170],['Порядок',80],['Услуг',90],['Статус',140]],
    [['Барбершоп','barber','Барбершоп','Barbershop','10','38 услуг'],['Стрижки и укладки','hair','Шаш қию және сәндеу','Haircuts & styling','20','71 услуг'],['Окрашивание','coloring','Бояу','Coloring','30','26 услуг'],['Ногти','nails','Тырнақ','Nails','40','44 услуг'],['Брови и ресницы','brows_lashes','Қас және кірпік','Brows & lashes','50','19 услуг'],['Лицо и уход','facial','Бет және күтім','Facial & skincare','60','9 услуг'],['Макияж','makeup','Макияж','Makeup','70','7 услуг'],['Массаж и тело','massage_body','Массаж және дене','Massage & body','80','0 услуг']].map(([n,code,kk,en,o,cnt],i) => [H({ gap: 10 }, ibox('wrench',28), strong(n)), code, kk, en, o, cnt, i < 7 ? st('success','Активна') : st('neutral','Выключена')]), { rh: 44 }));
const d = screen('CT-BE-013 · Category edit', { nav: 'Каталог', crumbs: ['Каталог','Категории','Ногти'], domain: 2 },
  head('Ногти','Код nails используется в фильтрах и не меняется', btnS('Отмена','secondary'), btnS('Сохранить','primary')),
  row({},
    card({ w: 'fill' }, h2('Названия'), field('Русский *','Ногти'), field('Қазақша *','Тырнақ'), field('English *','Nails'), row({}, field('Код','nails',{ph:true}), field('Порядок сортировки','40'))),
    card({ w: 360 }, h2('Видимость'), H({ w: 'fill', gap: 12 }, F({ w: 'fill' }, T('Категория активна','label/badge'), T('Показывается клиентам и салонам','body/small','muted')), sw(true)), notice('error','Выключение скрывает категорию из каталога. Уже созданные записи не меняются.','pending'))));
const e = screen('CT-BE-015 · Appointments history', { nav: 'Заказы и записи', crumbs: ['Заказы и записи','История'], domain: 2 },
  head('Записи','Реестр Beauty. Данные клиента не раскрываются', btnS('Экспорт','secondary','send')),
  utabs(['Активные · 100','История · 272'],1),
  filters(search('Номер записи или услуга'), filt('Салон: все'), filt('Статус: все'), filt('21.12 – 28.12')),
  table([['Номер',100],['Салон и мастер','fill'],['Услуги',200],['Визит',120],['Сумма',120],['Оплата',130],['Статус',150]],
    [['BP-10460','Салон «Янтарь-Тест»','Мастер Учебный Е.','Укладка волос','27.12, 18:00','6 000 ₸','Подтверждена','success','Завершена'],['BP-10455','Brow-бар «Дуга»','Мастер Демидова Д.','Коррекция бровей','27.12, 12:00','3 500 ₸','—','danger','Неявка'],['BP-10449','SPA «Тихий сад»','Любой мастер','Массаж спины','26.12, 15:00','от 10 000 ₸','—','neutral','Отменена'],['BP-10441','Салон «Лаванда-Тест»','Мастер Тестова А.','Окрашивание в тон','26.12, 10:00','от 18 000 ₸','Спорная','success','Завершена'],['BP-10433','Салон «Янтарь-Тест»','Мастер Учебный Е.','Укладка волос','25.12, 18:00','6 000 ₸','Подтверждена','success','Завершена'],['BP-10427','SPA «Тихий сад»','Любой мастер','Массаж спины','24.12, 15:00','от 10 000 ₸','—','neutral','Отменена']].map(([no,sl,m,sv,v,sum,p,k,s]) => [strong(no), two(sl,m), sv, v, sum, p, st(k,s)]), { rh: 50, foot: pager('1–6 из 272') }));
const f = screen('CT-BE-016 · Appointment detail', { nav: 'Заказы и записи', crumbs: ['Заказы и записи','BP-10460'], domain: 2 },
  head('Запись BP-10460','Салон «Янтарь-Тест» · создана 25.12, 19:12', st('success','Завершена')),
  row({},
    card({ w: 'fill', h: 380, gap: 0 }, h2('Визит'), [['Дата и время','27.12, 18:00 – 18:45'],['Мастер','Учебный Е.'],['Город','Астана'],['Адрес','пр. Пробный, 71'],['Клиент','Скрыт'],['Подтверждение клиента','27.12, 19:05']].map(([k,v]) => kv(k,v))),
    card({ w: 'fill', h: 380, gap: 0 }, h2('Услуги и оплата'), [['Укладка волос · 45 мин','6 000 ₸'],['Буфер после визита','10 мин'],['Итого','6 000 ₸'],['Способ','Перевод'],['Оплата','Подтверждена салоном'],['Комиссия ZANGAR','0 ₸']].map(([k,v]) => kv(k,v))),
    card({ w: 'fill', h: 380 }, h2('История'), timeline([['Создана клиентом','25.12, 19:12'],['Подтверждена салоном','25.12, 19:30'],['Мастер принял','25.12, 20:02'],['Визит начат','27.12, 18:04'],['Визит завершён','27.12, 18:47'],['Оплата подтверждена','27.12, 19:20']]))));
const rv = (n, t, meta) => card({ w: 'fill' }, stars(n,'27.12.2026'), T(t,'body/medium'), T(meta,'body/small','muted'), H({ gap: 8 }, btnS('Опубликовать','primary','check'), btnS('Не публиковать','secondary')));
const g = screen('CT-BE-017 · Reviews', { nav: 'Отзывы', crumbs: 'Отзывы', domain: 2 },
  head('Отзывы Beauty','Отзыв виден клиентам только после публикации'),
  utabs(['На модерации · 5','Опубликованные · 184'],0),
  row({}, rv(5,'Всё прошло отлично, мастер учла пожелания по длине.','Женская стрижка · Салон «Лаванда-Тест» · Тестова А.'), rv(4,'Хороший маникюр, но начали на 10 минут позже.','Маникюр с покрытием · Nail-студия «Мята» · Образцова В.')),
  row({}, rv(2,'Долго ждал, борода подровнена неровно.','Стрижка + борода · Барбершоп «Север-Демо» · Примеров Б.'), rv(5,'Аккуратно и быстро.','Коррекция бровей · Brow-бар «Дуга» · Демидова Д.')));
return put([
  ['CT-BE-010', a, 'Не реализовано: модерация портфолио и фото (нет API и экрана в Control).'],
  ['CT-BE-011', b, 'Не реализовано: общий реестр услуг салонов, поиск и фильтры (нет списка услуг в API). Услуги видны только в карточке салона, там их можно ограничить или восстановить.'],
  ['CT-BE-012', c, 'Не реализовано: создание категорий, колонки «Код», «Қазақша», «English», «Порядок», «Услуг», «Статус». В приложении список активных категорий только для чтения.'],
  ['CT-BE-013', d, 'Не реализовано: редактирование категории (у API нет управления категориями).'],
  ['CT-BE-015', e, 'Не реализовано: пагинация, поиск, период и экспорт записей (GET /control/appointments фильтрует только по салону и статусу).'],
  ['CT-BE-016', f, 'Не реализовано: город, адрес, подтверждение клиента, буфер после визита и история оплаты в деталях записи.'],
  ['CT-BE-017', g]]);
}

// ==== batch 2: CT-BE-018..022, 029..033 ====
if (BATCH === 2) {
const a = screen('CT-BE-018 · Complaints', { nav: 'Споры и поддержка', crumbs: 'Споры и поддержка', domain: 2 },
  head('Жалобы и споры','Beauty: обращения по записям, отзывам и оплате'),
  utabs(['Открытые · 4','В работе · 2','Решённые'],0),
  filters(search('Номер обращения или записи'), filt('Тип: все'), filt('Приоритет: все')),
  table([['Обращение',100],['Тип','fill'],['Салон',240],['Запись',110],['Срок ответа',160],['Статус',140]],
    [['BD-031','Оплата не подтверждена','Салон «Лаванда-Тест»','BP-10441','через 3 ч','danger','Спор'],['BD-030','Жалоба на мастера','SPA «Тихий сад»','BP-10402','через 1 день','pending','Открыта'],['BD-029','Жалоба на отзыв','Барбершоп «Север-Демо»','BP-10388','через 2 дня','pending','Открыта'],['BD-027','Отмена в последний момент','Nail-студия «Мята»','BP-10350','просрочен на 2 ч','confirmed','В работе'],['BD-024','Качество услуги','Салон «Янтарь-Тест»','BP-10310','—','success','Решена']].map(([no,t,sl,z,d,k,s]) => [strong(no), t, sl, z, d, st(k,s)]), { rh: 46, foot: pager('1–5 из 9') }));
const b = screen('CT-BE-019 · Dispute detail', { nav: 'Споры и поддержка', crumbs: ['Споры и поддержка','BD-031'], domain: 2 },
  head('Спор BD-031: оплата не подтверждена','Запись BP-10441 · Салон «Лаванда-Тест»', st('danger','Спор'), btnS('Запросить информацию','secondary'), btnS('Вынести решение','primary')),
  row({},
    colm({}, card({ w: 'fill' }, h2('Ход разбора'), timeline([['Клиент отметил оплату переводом · 18 000 ₸','26.12, 13:10'],['Салон отклонил: «перевод не поступил»','26.12, 15:02'],['Клиент открыл обращение: «перевод отправлен»','26.12, 16:40'],['Оператор принял в работу','27.12, 09:15']])), card({ w: 'fill' }, h2('Решение'), area('Комментарий виден клиенту и салону','Опишите основание решения'))),
    card({ w: 374, gap: 0 }, h2('Стороны и оплата'), [['Клиент','Скрыт'],['Салон','Лаванда-Тест'],['Услуга','Окрашивание в тон'],['Сумма','18 000 ₸'],['Способ','Перевод'],['Деньги через ZANGAR','Не проходят']].map(([k,v]) => kv(k,v)), notice('error','Control не двигает деньги: решение фиксирует позицию платформы.','pending'))));
const restrictions = (name) => screen(name, { nav: 'Клиенты', crumbs: ['Клиенты','Ограничения'], domain: 2 },
  head('Ограничения','Салоны, мастера и клиенты Beauty', btnS('Наложить ограничение','primary','plus')),
  filters(search('Салон, мастер или код клиента'), filt('Тип: все'), filt('Статус: все')),
  table([['Объект','fill'],['Мера',270],['Причина',240],['Срок',120],['Кто',100],['Статус',140]],
    [['ST','SPA «Тихий сад»','Салон','Скрыт из каталога','Повторные жалобы на качество','до 10.01.2027','Оператор 2','danger','Действует'],['ММ','Мастер Макетов Г.','Специалист','Новые записи запрещены','Жалоба клиента на проверке','бессрочно','Оператор 1','danger','Действует'],['К#','Клиент #7Q21','Клиент','Запись только после подтверждения','3 неявки за месяц','до 15.01.2027','Оператор 3','pending','Частично'],['BД','Brow-бар «Дуга»','Салон','Скрыт из каталога','Неверный адрес','снято 20.12','Оператор 2','neutral','Снято']].map(([i,n,t,m,r,d,o,k,s]) => [who(i,n,t), m, r, d, o, st(k,s)]), { rh: 52 }));
const c = restrictions('CT-BE-020 · Restrictions');
const d = restrictions('CT-BE-021 · Restriction new');
const overlay = figma.createFrame(); overlay.name = 'modal overlay'; overlay.resize(1440, 900); overlay.fills = []; d.appendChild(overlay); overlay.layoutPositioning = 'ABSOLUTE'; overlay.x = 0; overlay.y = 0;
const dim = figma.createRectangle(); dim.name = 'scrim'; dim.resize(1440, 900); dim.fills = paint('ink'); dim.opacity = 0.5; overlay.appendChild(dim);
const dlg = card({ n: 'dialog', w: 520, p: 24, r: 24, gap: 14 }, h2('Ограничить салон'), T('SPA «Тихий сад»','body/small','muted'), field('Мера','Скрыть из каталога',{trail:'chevron-down'}), field('Срок','14 дней',{trail:'chevron-down'}), area('Причина *','Повторные жалобы на качество услуг',{ph:false}), notice('error','Действующие записи сохраняются. Действие попадёт в журнал администраторов.','pending'), acts(btnS('Отмена','secondary'), btnS('Ограничить','destructive','block')));
overlay.appendChild(dlg); dlg.x = 460; dlg.y = 190;
const e = screen('CT-BE-022 · Audit', { nav: 'Администраторы', crumbs: ['Администраторы','Журнал действий'], domain: 0 },
  head('Журнал действий','Неизменяемая история действий операторов', btnS('Экспорт','secondary','send')),
  filters(search('Объект или действие'), filt('Оператор: все'), filt('Действие: все'), filt('21.12 – 28.12')),
  table([['Время',120],['Оператор',120],['Действие',220],['Объект','fill'],['Направление',150],['Результат',140]],
    [['28.12, 09:41','Оператор 2','Скрыл салон из каталога','SPA «Тихий сад»','Beauty','success','Выполнено'],['28.12, 09:12','Оператор 1','Опубликовал отзыв','Отзыв к BP-10388','Beauty','success','Выполнено'],['27.12, 18:30','Оператор 3','Изменил правило отмены','Настройки Beauty','Beauty','success','Выполнено'],['27.12, 17:02','Оператор 1','Подтвердил компанию','Мастерская «Тестовый дом»','Home Services','success','Выполнено'],['27.12, 12:45','Оператор 3','Включил функцию','chat_enabled · DEV','Beauty','success','Выполнено'],['26.12, 20:10','Оператор 2','Подключить салон','Студия «Пион-Пример»','Beauty','danger','Отказано'],['26.12, 11:05','Оператор 1','Снял ограничение','Brow-бар «Дуга»','Beauty','success','Выполнено']].map(([t,o,ac,ob,dm,k,s]) => [t,o,ac,ob,tag(dm),st(k,s)]), { rh: 42, foot: pager('1–7 из 312') }));
// states
const salonsHead = () => head('Салоны','Партнёры направления Beauty', btnS('Экспорт','secondary','send'), btnS('Подключить салон','primary','plus'));
const salonsFilters = () => filters(search('Название или адрес'), filt('Город: все'), filt('Статус: все'), filt('Рейтинг: любой'));
const bar = (w, h = 14) => F({ n: 'skeleton', w, h, r: 99, fill: 'skeleton' });
const l = screen('CT-BE-029 · State loading', { nav: 'Бизнес', crumbs: 'Бизнес', domain: 2 }, salonsHead(), salonsFilters(),
  card({ w: 'fill', p: 0, gap: 0 }, [1,2,3,4,5,6,7].map(() => H({ w: 'fill', gap: 16, p: [12,16] }, bar(30,30), F({ w: 'fill', gap: 6 }, bar(440), bar(280,10)), bar(314), bar(80,22)))));
const em = screen('CT-BE-030 · State empty', { nav: 'Бизнес', crumbs: 'Бизнес', domain: 2 }, salonsHead(), salonsFilters(),
  emptyBlock('grid','Салоны не найдены','Измените фильтры или подключите первый салон направления Beauty.', btnS('Подключить салон','primary','plus')));
const er = screen('CT-BE-031 · State error', { nav: 'Заказы и записи', crumbs: 'Заказы и записи', domain: 2 }, head('Записи','Реестр Beauty. Данные клиента не раскрываются', btnS('Экспорт','secondary','send')),
  emptyBlock('error','Не удалось загрузить записи','Сервис Beauty ответил ошибкой. Home Services продолжает работать. Код запроса: 5f2c-9a11.', btnS('Повторить','primary')));
const off = screen('CT-BE-032 · State offline', { nav: 'Главная', crumbs: 'Главная', domain: 0 }, head('Обзор платформы','Сводные показатели по всем направлениям'),
  emptyBlock('wifi-off','Нет подключения к интернету','Проверьте соединение. Данные загрузятся после повторной попытки.', btnS('Повторить','primary')));
const part = screen('CT-BE-033 · State partial', { nav: 'Главная', crumbs: 'Главная', domain: 0 }, head('Обзор платформы','Сводные показатели по всем направлениям', seg(['Сегодня','Неделя','Месяц'],1), filt('21.12 – 27.12.2026')),
  notice('error','Beauty временно недоступен: итоги показаны только по Home Services.','pending'),
  kpis(kpi('list','Заказы','435','только Home Services'), kpi('user','Клиенты','2 904','только Home Services'), kpi('grid','Партнёры','68','только Home Services'), kpi('error','Требуют внимания','3','только Home Services')),
  row({}, card({ w: 'fill', h: 250 }, h2('Динамика заказов'), barChart([[109,104,118,127,132,112,75]], ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'], ['primary'], 156)), card({ w: 374, h: 250 }, h2('Beauty'), T('Нет данных. Значения не заменяются нулями.','body/medium','muted'), btnS('Повторить','secondary'))));
return put([
  ['CT-BE-018', a, 'Не реализовано: жалобы и споры Beauty (нет API и экрана в Control).'],
  ['CT-BE-019', b, 'Не реализовано: разбор спора и решение по Beauty (нет API и экрана в Control).'],
  ['CT-BE-020', c, 'Не реализовано: реестр ограничений, сроки и меры, ограничения клиентов. Есть только ограничить или восстановить салон, мастера или услугу с причиной.'],
  ['CT-BE-021', d, 'Не реализовано: выбор меры и срока. В приложении диалог ограничения только с причиной.'],
  ['CT-BE-022', e, 'Не реализовано: общий журнал по направлениям, поиск, фильтры, колонки «Направление» и «Результат», экспорт. В Beauty есть отдельный список действий (действие, объект, оператор, причина, время).'],
  ['CT-BE-029', l, 'Не реализовано: скелетон. В Beauty во время загрузки показывается круговой индикатор.'],
  ['CT-BE-030', em],
  ['CT-BE-031', er, 'Не реализовано: код запроса в тексте ошибки.'],
  ['CT-BE-032', off],
  ['CT-BE-033', part, 'Не реализовано: сводный обзор «Все направления» и баннер о недоступности одного направления (сводного эндпоинта нет).']]);
}

// ==== batch 3: CT-HS-001..008 ====
if (BATCH === 3) {
const center = (t, s='body/medium', c='muted', w=380) => T(t, s, c, { w, align: 'CENTER' });
const a1 = auth('CT-HS-001 · Вход', 488, illu('lock'), T('Вход в ZANGAR Control','headline/medium'), center('Панель управления платформой Home Services. Для сотрудников и администраторов.'), input('Рабочая почта',{ph:true}), input('Пароль',{ph:true,icon:'lock'}), H({ w: 'fill', justify: 'SPACE_BETWEEN' }, cbl(true,'Запомнить меня'), link('Забыли пароль?')), btnS('Войти','primary',null,{w:'fill'}), H({ gap: 8 }, I('shield','muted',16), T('Безопасный доступ · Сохранение конфиденциальности данных','body/small','muted')));
const a2 = auth('CT-HS-002 · Подтверждение входа (код)', 544, illu('shield'), T('Подтверждение входа','headline/medium'), center('Код подтверждения отправлен на номер телефона администратора','body/large'), T('+7 700 000 00 00','body/strong'), otp(['3','8','4','7','1','9']), btnS('Подтвердить','primary','check-circle',{w:'fill'}), H({ gap: 8 }, I('clock','primary',18), T('Отправить код повторно через 00:52','body/medium','muted')));
const qr = F({ n: 'QR placeholder', w: 176, h: 176, r: 12, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, T('QR','headline/small','muted'));
const step = (n, t) => H({ w: 'fill', gap: 10 }, F({ w: 24, h: 24, r: 99, fill: 'primaryContainer', align: 'CENTER', justify: 'CENTER' }, T(n,'label/badge','primary')), T(t,'body/small','ink',{ w: 'fill' }));
const a3 = auth('CT-HS-003 · MFA enrollment (QR)', 624, illu('shield'), T('Дополнительная проверка безопасности','title/large'), T('Подтвердите вход с помощью приложения-аутентификатора','body/medium','muted'), H({ w: 'fill', gap: 24, align: 'MIN' }, qr, F({ w: 'fill', gap: 10 }, step('1','Откройте приложение-аутентификатор (Google Authenticator, Microsoft Authenticator и др.)'), step('2','Отсканируйте QR-код'), step('3','Введите 6-значный код из приложения'), T('Код подтверждения','label/badge'), otp(['','','','','','']))), btnS('Подтвердить','primary','shield',{w:320}), link('Использовать другой способ'));
const a4 = auth('CT-HS-004 · Восстановление доступа', 448, illu('lock'), T('Восстановление доступа','title/large'), center('Введите email или номер телефона, указанный при регистрации','body/medium','muted',340), input('Email или номер телефона',{ph:true}), btnS('Продолжить','primary',null,{w:'fill'}), link('Вернуться ко входу','arrow-left'));
const a5 = auth('CT-HS-005 · Доступ запрещён', 568, illu('lock'), T('Доступ запрещён','headline/medium'), center('У вас недостаточно прав для просмотра этой страницы','body/large','muted',420), btnS('Вернуться на главную','primary','home',{w:280}), link('Обратиться к администратору','chat'));
// CT-HS-006
const period = () => H({ w: 'fill', gap: 10 }, seg(['Сегодня','Вчера','7 дней','30 дней'],0), filt('27.12.2026 — 27.12.2026'));
const orderRow = (ini, no, ad, sum) => listRow(F({ w: 36, h: 36, r: 8, fill: 'primaryContainer', align: 'CENTER', justify: 'CENTER' }, I('wrench','primary',18)), no, ad, T(sum,'label/badge'));
const legend = (c, l, v, p) => H({ w: 'fill', gap: 8 }, dot(c), T(l,'body/small','ink',{ w: 110 }), T(v,'label/badge','ink',{ w: 44 }), T(p,'body/small','muted'));
const city = (n, name, ratio, v) => H({ w: 'fill', gap: 10, p: [4,0] }, T(n,'body/small','muted'), T(name,'body/medium','ink',{ w: 90 }), F({ n: 'bar', w: Math.round(130*ratio), h: 8, r: 99, fill: 'prim:violet/450' }), F({ w: 'fill', h: 1 }), T(v,'label/badge'));
const a6 = screen('CT-HS-006 · Dashboard (главная панель)', { nav: 'Главная', crumbs: 'Главная панель', domain: 1, h: 1040 },
  period(),
  kpis(kpiH('list','Заказы','8 426','↑ 12%','successFg'), kpiH('check-circle','Выполнены','8 138','↑ 11%','successFg'), kpiH('wallet','Оплаченный оборот','₸ 42 580 000','↑ 14%','successFg'), kpiH('user','Клиенты','152 409','↑ 6%','successFg')),
  row({}, card({ w: 'fill', h: 260 }, h2('Динамика заказов'), lineChart([120,150,160,390,520,640,860,1248,1100], 720, 170, ['00:00','06:00','12:00','18:00','23:00'], [0,500,1000,1500])),
    card({ w: 374, h: 260 }, h2('Статусы заказов'), H({ w: 'fill', gap: 14 }, donut([[6280,'successFg'],[1045,'prim:violet/450'],[620,'pendingFg'],[326,'primary'],[155,'skeleton']], 120, '8 426', 'всего'), F({ w: 'fill', gap: 6 }, legend('successFg','Выполнено','6 280'.replace(' ',' '),'74,5%'), legend('prim:violet/450','В работе','1 045','12,4%'), legend('pendingFg','Назначен','620','7,4%'), legend('primary','Новый','326','3,9%'), legend('skeleton','Отменено','155','1,8%'))))),
  row({}, card({ w: 'fill', h: 230, gap: 8 }, h2('Оперативные показатели'), kv('Средняя оценка','4,8'), kv('Оплаченные заказы','7 902'), kv('Открытые споры','3'), kv('Обращения в поддержку','5')),
    card({ w: 'fill', h: 230, gap: 4 }, h2('Топ городов по заказам'), city('1','Алматы',1,'3 742'), city('2','Астана',0.58,'2 186'), city('3','Шымкент',0.26,'972'), city('4','Караганда',0.16,'611'), city('5','Актобе',0.11,'415')),
    card({ w: 'fill', h: 230, gap: 0 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Новые заказы (онлайн)'), link('Смотреть все')), orderRow('a','№ Z-000903 · Сантехника','2 мин назад · Алматы','₸ 4 200'), orderRow('b','№ Z-000902 · Электрика','3 мин назад · Алматы','₸ 7 500'), orderRow('c','№ Z-000901 · Уборка','4 мин назад · Алматы','₸ 6 300'))),
  card({ d: 'H', w: 'fill', gap: 16 }, photo(820,180,12), F({ w: 'fill', gap: 8 }, h2('Активные заказы на карте'), kv('Специалисты онлайн','284'), kv('В активных заказах','104'), kv('Свободны','180'), btnS('Открыть карту','secondary','map-pin'))));
// CT-HS-007 (ref-148)
const sev = (icon, tone, title, sub, tagTone, tagText, time) => H({ w: 'fill', gap: 12, p: [10,8] }, ibox(icon, 36, tone + 'Bg', tone + 'Fg'), F({ w: 'fill' }, T(title,'label/badge'), T(sub,'body/small','muted')), F({ gap: 4, align: 'MAX' }, st(tagTone, tagText), T(time,'body/small','muted')), I('more','muted',16));
const a7 = screen('CT-HS-007 · Центр событий', { nav: 'Главная', crumbs: ['Главная','Центр событий'], domain: 1, h: 960 },
  head('Центр событий','Системные уведомления, важные события и действия на платформе', btnS('Настройки уведомлений','secondary','wrench')),
  kpis(kpiH('bell','Все события','2 847','↑ 12%','successFg'), kpiH('error','Критические','12','↑ 3','danger','pending'), kpiH('info','Предупреждения','48','↓ 20%','successFg','pending'), kpiH('info','Информационные','2 787','↑ 13%','successFg')),
  utabs(['Лента событий','Критические 12','Предупреждения 48','Подтверждения','Системные'],0),
  filters(filt('Период: Последние 7 дней',{w:260}), filt('Тип события: Все',{w:220}), filt('Важность: Все',{w:220}), search('Поиск по событиям…')),
  row({}, card({ w: 'fill', gap: 2 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('События (2 847)'), filt('Сначала новые',{h:34})),
      sev('error','pending','Сбой в интеграции с платёжным сервисом','Не удалось выполнить часть операций оплаты.','danger','Критическое','Сегодня, 14:27'), sev('check','success','Заказ №Z-100542 успешно завершён','Специалист: Айдар К., услуга: установка кондиционера.','success','Подтверждение','Сегодня, 14:12'), sev('user','confirmed','Новая заявка на подключение бизнеса','Компания «Пример Сервис»','confirmed','Информационное','Сегодня, 13:58'), sev('info','pending','Высокая нагрузка на сервис заказов','Время ответа API увеличено до 1,8 с.','pending','Предупреждение','Сегодня, 13:41'), sev('check','success','Проведена выплата партнёру','Компания «Тестовый дом», сумма 125 000 ₸.','success','Подтверждение','Сегодня, 12:30'), sev('info','confirmed','Обновление каталога услуг','Добавлено 3 услуги, изменено 5 услуг.','confirmed','Информационное','Сегодня, 11:20'), pager('1–6 из 2 847')),
    colm({ w: 330 }, card({ w: 'fill', gap: 8 }, H({ gap: 8 }, h2('Важно сейчас'), st('danger','3')), notice('error','Сбой в платёжном сервисе: часть платежей не обрабатывается.','pending'), notice('info','Высокая нагрузка на API: время ответа 1,8 с.','pending'), notice('clock','Задержка обработки заказов: на 12% больше обычного.','pending')),
      card({ w: 'fill' }, h2('События за 7 дней'), H({ w: 'fill', gap: 14 }, donut([[2787,'prim:violet/450'],[428,'successFg'],[48,'pendingFg'],[12,'danger']], 110, '2 847', 'событий'), F({ w: 'fill', gap: 6 }, legend('prim:violet/450','Инфо','2787',''), legend('successFg','Подтвержд.','428',''), legend('pendingFg','Предупр.','48',''), legend('danger','Критич.','12','')))))));
// CT-HS-008 (ref-068)
const cat = (icon, label, n, on) => H({ w: 'fill', gap: 8, p: [6,8], r: 8, fill: on ? 'primaryContainer' : null }, I(icon,'primary',16), T(label, on ? 'label/badge' : 'body/medium'), F({ w: 'fill', h: 1 }), T(n,'body/small','muted'));
const ev = (icon, tone, title, sub, time, k, label, on) => bottomLine(H({ w: 'fill', gap: 10, p: [8,8], fill: on ? 'primaryContainer' : null }, ibox(icon,32,tone+'Bg',tone+'Fg'), F({ w: 'fill' }, T(title,'label/badge'), T(sub,'body/small','muted')), T(time,'body/small','muted'), st(k,label)));
function bottomLine(n) { n.strokes = paint('outline'); n.strokeTopWeight = 0; n.strokeLeftWeight = 0; n.strokeRightWeight = 0; n.strokeBottomWeight = 1; return n; }
const a8 = screen('CT-HS-008 · Требуют внимания', { nav: 'Главная', crumbs: ['Главная панель','Центр событий'], domain: 1, h: 900 },
  head('Центр событий','Все важные события платформы, предупреждения и системные уведомления'),
  kpis(kpiH('error','Требуют внимания','12',null,'muted','pending'), kpiH('bell','Новых событий','28'), kpiH('calendar','Событий за 24 часа','156'), kpiH('check-circle','Стабильность сервисов','98.7%',null,'muted','success')),
  row({}, card({ w: 200, gap: 2, p: 10 }, T('Категории событий','label/badge'), cat('list','Все события','156',true), cat('error','Критические','4'), cat('info','Предупреждения','8'), cat('info','Информационные','42'), cat('calendar','Заказы','36'), cat('wallet','Платежи','12'), cat('user','Пользователи','18'), cat('grid','Компании','14'), cat('user','Специалисты','11'), cat('wrench','Система','9')),
    card({ w: 'fill', gap: 8, p: 12 }, utabs(['Лента событий','Важные (12)'],0), filters(search('Поиск по событиям…'), filt('Все категории'), filt('Все уровни'), filt('За 24 часа')),
      ev('error','pending','Массовые отмены заказов в г. Алматы','Отменено 27 заказов за последние 30 минут','14:24','danger','Критическое',true), ev('info','pending','Высокая нагрузка на серверы','Загрузка превышает 85%','13:52','pending','Предупреждение'), ev('user','confirmed','Новая компания на проверку','ТОО «Пример» подала заявку','13:37','confirmed','Инфо'), ev('wallet','pending','Проблема с оплатой','Не прошли 5 платежей подряд','12:46','pending','Предупреждение'), ev('check','success','Выполнен план по заказам','Достигнут дневной план','12:10','confirmed','Инфо'), ev('chat','confirmed','Жалоба от клиента','Заказ №HS-48271 — требуется рассмотрение','11:58','danger','Требует внимания'), pager('Показано 1–6 из 156')),
    card({ w: 250, gap: 8, p: 12 }, h2('Детали события'), T('Массовые отмены заказов в г. Алматы','label/badge','ink',{w:'fill'}), st('danger','Критическое'), T('Сегодня, 14:24','body/small','muted'), T('Описание','label/badge'), T('За последние 30 минут отменено 27 заказов (на 62% больше среднего).','body/small','ink',{w:'fill'}), T('Возможная причина','label/badge'), T('Проблемы с доступностью части специалистов.','body/small','ink',{w:'fill'}), T('Рекомендации','label/badge'), T('• Проверить доступность специалистов\n• Уточнить причину отмен\n• Перераспределить заказы','body/small','ink',{w:'fill'}), btnS('Открыть список заказов','primary',null,{w:'fill'}))));
return put([
  ['CT-HS-001', a1, 'Не реализовано: вход по почте и паролю внутри приложения, «Запомнить меня», «Забыли пароль?». В приложении вход по телефону и SMS-коду (ADR-009); для PROD — системный браузер Keycloak (пароль и TOTP).'],
  ['CT-HS-002', a2],
  ['CT-HS-003', a3, 'Не реализовано в приложении: настройка TOTP по QR-коду (выполняется в Keycloak через системный браузер).'],
  ['CT-HS-004', a4, 'Не реализовано: восстановление доступа (такого экрана в приложении нет).'],
  ['CT-HS-005', a5, 'Не реализовано: «Обратиться к администратору». В приложении вместо этого ссылка на настройки.'],
  ['CT-HS-006', a6, 'Не реализовано: карта активных заказов и счётчики специалистов онлайн на главной. Доставки и курьеры из референса заменены на заказы и специалистов: в Home Services их нет.'],
  ['CT-HS-007', a7, 'Не реализовано: панель «Важно сейчас», диаграмма за 7 дней, настройки уведомлений, фильтры типа и важности, поиск. Системные события платформа не собирает.'],
  ['CT-HS-008', a8, 'Не реализовано: категории событий, панель деталей с причиной и рекомендациями, «Стабильность сервисов», поиск. В приложении лента событий с уровнями, вкладками и периодом.']]);
}

// ==== batch 4: CT-HS-020, 025, 027..031 ====
if (BATCH === 4) {
const c20 = (await figma.getNodeByIdAsync('42:3351')).clone(); c20.name = 'CT-HS-020 · Бизнес: сотрудники';
const c27 = (await figma.getNodeByIdAsync('42:10939')).clone(); c27.name = 'CT-HS-027 · Специалисты: заявки на подключение';
const a25 = screen('CT-HS-025 · Бизнес: создание партнёра', { nav: 'Бизнес', crumbs: ['Бизнес','Подключение партнёра'], domain: 1 },
  head('Подключение партнёра','Создаёт партнёра и привязывает бизнес-пользователя'),
  row({}, card({ w: 'fill', p: 20 }, field('Название партнёра','Например, ИП Сервис Алматы',{ph:true}), field('Идентификатор пользователя (subject)','usr_000000000000'), T('Идентификатор из системы входа, не e-mail и не телефон','body/small','muted'), H({ gap: 8 }, I('error','danger',16), T('Этот пользователь уже привязан к партнёру (already_linked)','body/small','danger')), H({ gap: 16 }, btnS('Создать партнёра','primary'), link('Очистить'))),
    card({ w: 300 }, H({ w: 'fill', gap: 12, align: 'MIN' }, ibox('info'), F({ w: 'fill', gap: 4 }, T('Информация','label/badge'), T('Список партнёров появится в следующих версиях','body/small','muted',{w:'fill'}))))));
const hero = (statusKind, statusText, trailing, extra) => card({ d: 'H', w: 'fill', gap: 16, align: 'CENTER' }, photo(104,104,12), F({ w: 'fill', gap: 6 }, h2('Жумабеков Айдос'), T('Мастер по сантехнике','body/small','muted'), H({ gap: 10 }, st(statusKind, statusText), T('ID: SP-4827','body/small','muted'), extra || null), H({ gap: 14 }, H({ gap: 4 }, I('star','prim:orange/450',16), T('4.9 (236 отзывов)','body/medium')), itxt('list','348 заказов'), itxt('check-circle','98% успеха'))), trailing);
const docRow = (name, status) => H({ w: 'fill', gap: 10, p: [4,0] }, I('shield','primary',16), T(name,'body/small'), F({ w: 'fill', h: 1 }), st(status === 'ok' ? 'success' : 'pending', status === 'ok' ? 'Подтверждено' : 'Проверяется'), I('search','muted',16));
const stat = (icon, v, l) => card({ w: 'fill', p: 10, gap: 4 }, I(icon,'primary',20), T(v,'title/medium'), T(l,'body/small','muted'));
const a28 = screen('CT-HS-028 · Специалисты: профиль', { nav: 'Специалисты', crumbs: ['Специалисты','Список специалистов','Профиль специалиста'], domain: 1, h: 1140 },
  head('Профиль специалиста', null),
  hero('success','Активен', H({ gap: 8 }, btnS('Редактировать','secondary','wrench'), btnS('Заблокировать','secondary','block'), btnS('Деактивировать','primary','lock'))),
  utabs(['Общая информация','Заказы','Рейтинг и отзывы','График','Документы','История изменений'],0),
  row({}, colm({}, card({ w: 'fill', gap: 8 }, h2('Контактные данные'), itxt('phone','+7 700 000 00 01'), itxt('send','aidos.zh@example.kz'), itxt('map-pin','Алматы'), itxt('calendar','Дата регистрации: 15 окт 2026'), itxt('clock','Последняя активность: сегодня, 14:32')),
      card({ w: 'fill', gap: 8 }, h2('Навыки и специализации'), H({ w: 'fill', gap: 8, wrap: true }, tag('Сантехника','wrench'), tag('Установка смесителей'), tag('Ремонт труб'), tag('Установка унитаза'), tag('Прочистка засоров'), tag('Монтаж водонагревателя'))),
      card({ w: 'fill', gap: 4 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Верификация и документы'), st('success','Проверен')), docRow('Удостоверение личности','ok'), docRow('Справка об отсутствии судимости','ok'), docRow('Сертификаты / допуски','ok'))),
    colm({}, card({ w: 'fill', gap: 8 }, h2('Показатели'), row({ gap: 8 }, stat('star','4.9','Рейтинг'), stat('list','348','Выполнено'), stat('check-circle','98%','Успешных'), stat('clock','12 мин','Средний отклик'))),
      card({ w: 'fill', gap: 8 }, h2('Привязка к компании'), H({ w: 'fill', gap: 10 }, ibox('grid'), two('Zangar Service','Сервисная компания'), st('success','Привязан'), F({ w: 'fill', h: 1 }), btnS('Изменить привязку','secondary'))),
      card({ w: 'fill', gap: 8 }, h2('График и доступность'), itxt('calendar','График работы: Пн – Сб, 09:00 – 20:00'), H({ gap: 8 }, dot('successFg'), T('Доступен для новых заказов','body/medium')), btnS('Настроить график','secondary','calendar')),
      card({ w: 'fill', gap: 8 }, h2('Дополнительная информация'), kv('Наличие транспорта','Да'), kv('Инструменты','Полный комплект'), kv('Языки','Русский, Казахский')))));
const docCard = (title, file, date, k, s) => H({ w: 'fill', gap: 12, p: 10, r: 12, stroke: 'outline' }, photo(72,52,8), F({ w: 'fill' }, T(title,'label/badge'), T(file,'body/small','muted'), T(date,'body/small','muted')), st(k,s), sq('search'), sq('send'));
const stepper = H({ n: 'stepper', gap: 16 }, ['Загрузка документов','Проверка (текущий)','Решение','Завершено'].map((l,i) => F({ align: 'CENTER', gap: 4 }, F({ w: 22, h: 22, r: 99, fill: i < 1 ? 'primary' : 'card', stroke: i < 2 ? 'primary' : 'outline', sw: 2, align: 'CENTER', justify: 'CENTER' }, i < 1 ? I('check','onPrimary',14) : null), T(l,'body/small','muted'))));
const chk = (on, a, b) => H({ w: 'fill', gap: 10 }, cbl(on,a));
const a29 = screen('CT-HS-029 · Специалисты: проверка документов', { nav: 'Специалисты', crumbs: ['Специалисты','Проверка документов','Документы специалиста'], domain: 1, h: 980 },
  head('Проверка документов специалиста', null),
  card({ d: 'H', w: 'fill', gap: 16, align: 'CENTER' }, photo(104,104,12), F({ w: 'fill', gap: 6 }, h2('Жумабеков Айдос'), T('Мастер по сантехнике','body/small','muted'), H({ gap: 10 }, st('success','Заявка на проверке'), T('ID: SP-4827','body/small','muted')), H({ gap: 14 }, H({ gap: 4 }, I('star','prim:orange/450',16), T('4.9 (236 отзывов)','body/medium')), itxt('calendar','Заявка: 12 окт 2026, 10:24'))), F({ gap: 10, p: 12, r: 12, stroke: 'outline' }, H({ gap: 10 }, T('Статус проверки','label/badge'), st('confirmed','На проверке')), stepper)),
  row({}, card({ w: 'fill' }, h2('Загруженные документы'), docCard('Удостоверение личности','udostoverenie.pdf (2.4 МБ)','Загружено: 12 окт 2026, 10:24','success','Корректный'), docCard('Сертификат / диплом','diplom_santehnika.pdf (3.1 МБ)','Загружено: 12 окт 2026, 10:25','success','Корректный'), docCard('Фото специалиста','photo.jpg (1.2 МБ)','Загружено: 12 окт 2026, 10:25','success','Корректный'), docCard('Допуск к работам (при необходимости)','dopusk.pdf (1.8 МБ)','Загружено: 12 окт 2026, 10:26','pending','Требует уточнения')),
    colm({ w: 400 }, card({ w: 'fill', gap: 8 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Чек-лист проверки'), T('3 из 4','label/badge')), H({ w: 'fill', h: 6, r: 99, fill: 'skeleton' }, F({ w: 270, h: 6, r: 99, fill: 'primary' })), chk(true,'Личность подтверждена'), chk(true,'Квалификация подтверждена'), chk(true,'Фото соответствует'), chk(false,'Допуск к работам')),
      card({ w: 'fill' }, h2('Комментарий проверяющего'), area(null,'В допуске не указана область работ. Просьба загрузить актуальный документ с указанием категории.',{ph:false}), T('95 / 500','body/small','muted')),
      row({ gap: 8 }, btnS('Запросить исправления','secondary','chat'), btnS('Подтвердить документы','primary','check')))));
const orders = [['Z-100782','11 дек. 2026, 16:24','СА','Сериков Алмас','01','Установка смесителя','₸ 32 000'],['Z-100776','10 дек. 2026, 19:05','КА','Ким Алина','02','Ремонт протечки','₸ 28 000'],['Z-100769','9 дек. 2026, 14:17','ДЕ','Досанов Ерлан','03','Замена труб','₸ 85 000'],['Z-100763','7 дек. 2026, 11:08','СА','Саидахметова Алия','04','Установка водонагревателя','₸ 140 000'],['Z-100758','6 дек. 2026, 18:30','НД','Нурланов Даулет','05','Монтаж радиаторов','₸ 120 000'],['Z-100751','4 дек. 2026, 15:42','БМ','Бекова Мадина','06','Устранение течи','₸ 25 000'],['Z-100745','3 дек. 2026, 17:09','ТМ','Тажибаев Марат','07','Установка фильтра','₸ 47 000'],['Z-100741','1 дек. 2026, 13:26','АР','Амангельдин Руслан','08','Замена сифона','₸ 18 000']];
const sideItem = (icon, t, on) => H({ w: 'fill', gap: 10, p: [8,10], r: 8, fill: on ? 'primaryContainer' : null }, I(icon,'primary',16), T(t, on ? 'label/badge' : 'body/medium', on ? 'primary' : 'ink'));
const a30 = screen('CT-HS-030 · Специалисты: история заказов', { nav: 'Специалисты', crumbs: ['Специалисты','История заказов'], domain: 1 },
  head('История выполненных заказов','Все завершённые заказы выбранного специалиста', seg(['Всё время','3 месяца','6 месяцев','Год'],1)),
  row({},
    card({ w: 230, gap: 8 }, H({ gap: 10 }, thumb(48), two('Жумабеков Айдос','Мастер-сантехник')), st('success','Активен'), H({ gap: 4 }, I('star','prim:orange/450',16), T('4.9 (236 отзывов)','body/small')), itxt('phone','+7 700 000 00 01'), itxt('grid','Zangar Service'), itxt('calendar','Работает с 10.03.2025'), itxt('user','Выполнено заказов 284'), itxt('wallet','Оборот ₸ 6 540 000'), F({ w: 'fill', gap: 2 }, sideItem('user','Основная информация'), sideItem('wrench','Навыки и специализации'), sideItem('calendar','Расписание и доступность'), sideItem('list','История заказов',true), sideItem('star','Рейтинг и показатели'), sideItem('shield','Документы'), sideItem('grid','Привязки к компаниям'), sideItem('menu','Действия'))),
    colm({ gap: 12 }, kpis(kpiH('check-circle','Выполненных заказа','284'), kpiH('wallet','Общая сумма','₸ 6 540 000'), kpiH('clock','Средний чек','₸ 23 028'), kpiH('check','Успешных заказов','98%')),
      filters(search('Поиск по заказам…'), filt('Услуга: Все услуги',{w:170}), filt('Клиент: Все клиенты',{w:180}), filt('Сумма: Любая',{w:140}), btnS('Экспорт','secondary','send')),
      table([['№ заказа',92],['Дата завершения ↓',160],['Клиент','fill'],['Услуга',150],['Сумма',84],['Статус',104],['Действия',96]], orders.map(([no,d,ini,n,p,sv,sum]) => [strong(no), T(d,'body/small'), who(ini,n,'+7 700 000 00 '+p), T(sv,'body/small'), strong(sum), st('success','Выполнен'), btnS('Детали','secondary')]), { rh: 50, foot: pager('Показано 1–8 из 284') }))));
const distr = (n, p, ratio, cnt) => H({ w: 'fill', gap: 8 }, I('star','prim:orange/450',14), T(n,'body/small','ink',{w:12}), T(p,'label/badge','ink',{w:36}), H({ w: 110, h: 6, r: 99, fill: 'skeleton' }, F({ w: Math.max(3, Math.round(110*ratio)), h: 6, r: 99, fill: 'primary' })), T(cnt,'body/small','muted'));
const metric = (icon, label, v, d) => card({ w: 'fill', gap: 6, p: 12 }, ibox(icon,30), T(label,'body/small','muted',{w:'fill'}), T(v,'title/medium'), T(d,'body/small','successFg'));
const good = (t) => H({ w: 'fill', gap: 8 }, I('check-circle','successFg',16), T(t,'body/small','ink',{w:'fill'}));
const a31 = screen('CT-HS-031 · Специалисты: рейтинг и показатели', { nav: 'Специалисты', crumbs: ['Специалисты','Рейтинг и показатели'], domain: 1, h: 980 },
  head('Рейтинг и показатели специалиста', null),
  card({ d: 'H', w: 'fill', align: 'CENTER', gap: 14 }, thumb(56), F({ w: 'fill' }, H({ gap: 10 }, h2('Жумабеков Айдос'), st('success','Активен')), T('Мастер-сантехник','body/small','muted'), link('Zangar Service','grid')), btnS('Открыть профиль','secondary','chevron-right'), btnS('Редактировать','primary','wrench')),
  kpis(kpiH('star','Средняя оценка','4.9 / 5.0','↑ +0.1 за 30 дней','successFg'), kpiH('chat','Отзывы','236','↑ +18%','successFg'), kpiH('list','Выполненные заказы','310','↑ +12%','successFg'), kpiH('check-circle','Доля успешных','98.7%','↑ +1.2 п.п.','successFg')),
  row({}, card({ w: 'fill', h: 270 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Динамика показателей'), seg(['Оценка','Заказы','Отзывы','Успешность'],0)), lineChart([4.42,4.58,4.52,4.7,4.8,4.9], 660, 160, ['Июл','Авг','Сен','Окт','Ноя','Дек'], [0,1,2,3,4,5])),
    card({ w: 420, h: 270 }, h2('Распределение оценок'), H({ w: 'fill', gap: 12 }, donut([[194,'primary'],[31,'prim:violet/450'],[9,'pendingFg'],[2,'skeleton']], 120, '236', 'отзывов'), F({ w: 'fill', gap: 6 }, distr('5','82%',.82,'(194)'), distr('4','13%',.13,'(31)'), distr('3','4%',.04,'(9)'), distr('2','1%',.01,'(2)'), distr('1','0%',0,'(0)'))))),
  row({}, card({ w: 'fill', gap: 10 }, h2('Ключевые показатели (30 дней)'), row({ gap: 8 }, metric('clock','Среднее время выполнения','2 ч 40 мин','↓ -12%'), metric('calendar','Соблюдение сроков','98%','↑ +1 п.п.'), metric('list','Повторные заказы','42%','↑ +6 п.п.'), metric('user','Отмены по специалисту','0.6%','↓ -0.4 п.п.'))),
    card({ w: 420, gap: 8 }, h2('Сильные стороны'), good('Высокие оценки клиентов (4.9)'), good('Соблюдение сроков (98%)'), good('Большой опыт (310 заказов)'), good('Высокая доля повторных заказов (42%)'))));
const res = await put([
  ['CT-HS-020', c20, 'Не реализовано: приглашения сотрудников, роли, телефоны и даты. В карточке компании доступны специалисты и привязка аккаунта.'],
  ['CT-HS-025', a25],
  ['CT-HS-027', c27, 'Не реализовано: «Экспорт», «Пригласить специалиста», фильтры по специализации и городу. Заявки: вкладки по статусам, поиск, одобрение и отклонение.'],
  ['CT-HS-028', a28, 'Не реализовано: фото, e-mail, город, список навыков, «Средний отклик», транспорт, инструменты, языки, настройка графика из Control, блокировка с выбором причины.'],
  ['CT-HS-029', a29, 'Не реализовано: просмотр и скачивание файлов, чек-лист, комментарий, «Запросить исправления», этапы проверки. В профиле только список документов со статусом; загружаются из Pro.'],
  ['CT-HS-030', a30, 'Не реализовано: боковое меню специалиста, сводные суммы, фильтры по услуге, клиенту и сумме, экспорт, переключатель периода. Есть список заказов с поиском и постраничным выводом.'],
  ['CT-HS-031', a31, 'Не реализовано: сравнения за период, переключатели графика, время выполнения, соблюдение сроков, повторные заказы, отмены. Есть оценка, отзывы, выполненные заказы, распределение, график и сильные стороны.']]);
// post-layout fixes for CT-HS-029, 030, 031
const br = a29.findOne((n) => n.type === 'INSTANCE' && n.name === 'Button').parent; br.layoutMode = 'VERTICAL'; br.counterAxisAlignItems = 'MAX';
widths(a30, [74,132,'fill',160,70,110,72], 6);
for (const b of a30.findAll((n) => n.type === 'INSTANCE' && n.name === 'Button' && n.parent.name === 'cell')) { b.layoutSizingHorizontal = 'FIXED'; b.resize(70, 34); b.paddingLeft = b.paddingRight = 6; }
const old = a31.findOne((n) => n.name === 'line chart'), host = old.parent; old.remove();
const nl = lineChart([0.42,0.58,0.52,0.7,0.8,0.9], 660, 160, ['Июл','Авг','Сен','Окт','Ноя','Дек'], [0,0.2,0.4,0.6,0.8,1]); host.appendChild(nl);
await Promise.all(PEND);
for (const t of nl.findAll((n) => n.type === 'TEXT' && n.x === 0)) t.characters = (4 + Number(t.characters)).toFixed(1);
return res;
}

// ==== batch 5: CT-HS-032..034, 036, 038, 039 ====
if (BATCH === 5) {
// CT-HS-032
const svc = [['Установка кондиционера','Климатическая техника','АН','Айдар Нурланов','★ 4,9 (312)','39 000 ₸','2 ч 30 мин','success','Активна'],['Чистка кондиционера','Климатическая техника','ЕС','Ерлан Сагынов','★ 4,8 (219)','15 000 ₸','1 ч 30 мин','success','Активна'],['Монтаж радиатора','Отопление','ДК','Даурен Касымов','★ 4,9 (187)','28 000 ₸','2 ч','success','Активна'],['Ремонт стиральной машины','Бытовая техника','БА','Бекзат Аманов','★ 4,7 (154)','18 000 ₸','1 ч 30 мин','pending','На модерации'],['Устранение протечки','Сантехника','НТ','Нурлан Тулеев','★ 4,9 (396)','12 000 ₸','1 ч','success','Активна']];
const a32 = screen('CT-HS-032 · Специалисты: услуги специалиста', { nav: 'Каталог', crumbs: ['Каталог услуг','Услуги специалистов'], domain: 1 },
  head('Услуги специалистов', null, btnS('Добавить услугу','primary','plus')),
  card({ d: 'H', w: 'fill', align: 'MAX' }, search('Поиск по услуге…',{w:220}), field('Специалист','Все специалисты',{trail:'chevron-down'}), field('Категория','Все категории',{trail:'chevron-down'}), field('Статус','Все статусы',{trail:'chevron-down'}), sq('clock')),
  table([['',40],['Услуга ↕','fill'],['Специалист ↕',220],['Цена ↕',110],['Длительность ↕',130],['Статус ↕',150],['Действия',120]],
    svc.map(([n,cat,i,w,r,p,d,k,s]) => [check(false), H({ gap: 10 }, ibox('wrench'), two(n,cat)), who(i,w,r), strong(p), itxt('clock',d), st(k,s), H({ gap: 6 }, sq('wrench'), sq('list'), sq('more'))]), { rh: 56, foot: pager('Показано 1–5 из 142') }));
// CT-HS-033
const a33 = screen('CT-HS-033 · Специалисты: привязка аккаунта Pro', { nav: 'Специалисты', crumbs: ['Специалисты','Привязка к компании'], domain: 1, h: 940 },
  head('Привязка аккаунта ZANGAR Pro к компании','Свяжите профиль специалиста (Pro) с компанией для выполнения заказов.'),
  ptabs(['Найти существующий аккаунт','Пригласить в ZANGAR Pro'],0),
  card({ w: 'fill' }, h2('Поиск специалиста'), H({ w: 'fill', gap: 10 }, search('Телефон, имя или ID аккаунта Pro'), btnS('Найти','primary')), H({ w: 'fill', gap: 16, p: 16, r: 12, fill: 'primaryContainer' }, thumb(64), F({ gap: 4 }, h2('Жолдас Ерлан'), T('Аккаунт Pro: #PRO-78456','body/medium','muted'), H({ gap: 8 }, tag('Сантехник'), st('success','Активен'))), F({ w: 'fill', h: 1 }), F({ align: 'MAX' }, T('Регистрация','body/small','muted'), T('18 ноя 2026','label/badge')))),
  card({ w: 'fill' }, h2('Настройка привязки'), row({}, field('Компания *','Zangar Service (ID: BZ-1024)',{trail:'chevron-down'}), field('Роль в компании *','Мастер',{trail:'chevron-down'})), row({}, F({ w: 'fill', gap: 6 }, T('Специализации *','label/badge'), H({ w: 'fill', h: 40, p: [0,8], gap: 8, r: 12, fill: 'card', stroke: 'outline' }, tag('Мастер  ×'), tag('Бригадир  ×'))), field('Зона специализации','Алматы (все районы)',{trail:'chevron-down'})), cbl(true,'Отправить уведомление специалисту'), H({ gap: 10 }, btnS('Привязать к компании','primary'), btnS('Отмена','secondary'))));
// CT-HS-034
const opt = (on, icon, t, sub) => H({ w: 'fill', gap: 10, p: 12, r: 12, fill: on ? 'primaryContainer' : 'card', stroke: on ? 'primary' : 'outline' }, radio(on, t), I(icon, on ? 'primary' : 'danger', 18));
const happen = (t) => H({ w: 'fill', gap: 8, align: 'MIN' }, I('check','danger',16), T(t,'body/small','ink',{w:'fill'}));
const side = (icon, t, on) => H({ w: 'fill', gap: 10, p: [9,10], r: 8, fill: on ? 'primaryContainer' : null }, I(icon,'primary',16), T(t, on ? 'label/badge' : 'body/medium', on ? 'primary' : 'ink'));
const info = (icon, l, v) => H({ w: 'fill', gap: 10 }, I(icon,'muted',18), two(v,l));
const a34 = screen('CT-HS-034 · Специалисты: блокировка и деактивация', { nav: 'Специалисты', crumbs: ['Специалисты','Профиль специалиста','Блокировка и деактивация'], domain: 1, h: 1040 },
  head('Блокировка и деактивация специалиста', null),
  card({ d: 'H', w: 'fill', gap: 32, align: 'CENTER' }, H({ gap: 12 }, thumb(56), F({ gap: 4 }, T('Жумабеков Айдос','label/badge'), st('success','Активен'), T('ID: PRO-01587','body/small','muted'))), two('★ 4.9 (236 заказов)','Рейтинг'), two('Zangar Service','Компания'), F({ gap: 6 }, T('Специализация','body/small','muted'), H({ gap: 6 }, tag('Сантехника'), tag('Установка техники'), tag('+1')))),
  row({},
    card({ w: 220, gap: 2, p: 10 }, side('user','Основная информация'), side('shield','Документы'), side('wrench','Навыки и специализации'), side('calendar','Расписание и доступность'), side('list','История заказов'), side('star','Рейтинг и показатели'), side('grid','Привязка к компании'), side('block','Блокировка и деактивация',true)),
    card({ w: 'fill' }, notice('error','Блокировка ограничивает работу специалиста: он не сможет принимать новые заказы, данные и история сохраняются.','danger'), T('Выберите действие','label/badge'), row({ gap: 10 }, opt(true,'lock','Заблокировать'), opt(false,'block','Деактивировать')), field('Причина блокировки *','Нарушение правил платформы',{trail:'chevron-down'}), area('Комментарий (обязательно)','Повторные жалобы клиентов на несоблюдение сроков и качество работ. Блокировка на 7 дней для проверки.',{ph:false}), T('Срок блокировки','label/badge'), H({ gap: 16 }, radio(true,'На 7 дней'), radio(false,'На 14 дней'), radio(false,'На 30 дней'), filt('Другой срок')), notice('info','После блокировки специалист будет уведомлён в ZANGAR Pro и по SMS.'), acts(btnS('Отмена','secondary'), btnS('Заблокировать специалиста','destructive','lock'))),
    colm({ w: 220 }, card({ w: 'fill', gap: 10 }, T('Текущий статус','label/badge'), st('success','Активен'), info('calendar','На платформе с','12 мая 2026'), info('check-circle','Выполнено заказов','236'), info('star','Рейтинг','4.9'), info('shield','Нарушений','0')), card({ w: 'fill', gap: 8 }, T('Что произойдёт','label/badge','danger'), happen('Отключится приём новых заказов'), happen('Клиенты не смогут выбрать специалиста'), happen('Текущие заказы останутся доступными'), happen('История, рейтинг и данные сохранятся')))));
// CT-HS-036 (ref-062)
const prog = (p, c='prim:violet/450') => H({ gap: 8 }, H({ w: 60, h: 6, r: 99, fill: 'skeleton' }, p ? F({ w: Math.round(60*p/100), h: 6, r: 99, fill: c }) : null), T(p + '%','body/small'));
const ords = [['#HS-12847','Ремонт стиральной машины','Алия С.','+7 700 000 00 01','БК','Бекзат К.','confirmed','В работе',60,'Сегодня, 12:30','В работе 1 ч 58 мин'],['#HS-12846','Установка кондиционера','Ерлан Т.','+7 700 000 00 02','РМ','Руслан М.','neutral','Назначен',0,'Сегодня, 15:00','До начала 26 мин'],['#HS-12845','Сантехнические работы','Мадина А.','+7 700 000 00 03','АС','Айбек С.','confirmed','В работе',45,'Сегодня, 11:00','В работе 3 ч 28 мин'],['#HS-12844','Ремонт электрики','Данияр Н.','+7 700 000 00 04',null,'—','neutral','Новый',0,'Сегодня, 16:00','Ожидает назначения'],['#HS-12843','Уборка квартиры','Жанна К.','+7 700 000 00 05','АБ','Аружан Б.','success','Выполнен',100,'Сегодня, 10:30','Завершён в 12:14'],['#HS-12842','Ремонт холодильника','Серик О.','+7 700 000 00 06','МД','Марат Д.','danger','Проблемный',30,'Сегодня, 09:00','Требует внимания']];
const a36 = screen('CT-HS-036 · Заказы: мониторинг', { nav: 'Заказы и записи', crumbs: ['Главная','Мониторинг заказов'], domain: 1 },
  head('Мониторинг заказов','Оперативный контроль всех заказов платформы Home Services', H({ gap: 8 }, dot('successFg'), T('Обновлено: сегодня, 14:28','body/small','muted')), sq('clock')),
  kpis(kpiH('list','Всего заказов','1 428','+ 12% к вчера'), kpiH('clock','В работе','386','+ 8%','successFg'), kpiH('check','Выполнено сегодня','892','+ 15%','successFg','success'), kpiH('error','Проблемные','24','+ 3','danger','pending'), kpiH('close','Отменено сегодня','56','- 18%','danger')),
  utabs(['Все заказы 1 428','Новые 187','Назначены 386','В работе 312','Выполнены 892','Проблемные 24','Отменены 56'],0),
  filters(search('Поиск по № заказа, клиенту, специалисту'), filt('Сегодня, 25 янв'), filt('Алматы'), filt('Услуга',{w:130}), filt('Статус',{w:130})),
  table([['№ заказа',100],['Услуга','fill'],['Клиент',160],['Специалист',130],['Статус',136],['Прогресс',110],['Время',150],['',30]],
    ords.map(([no,s,c,p,i,sp,k,t,pr,tm,sub]) => [strong(no), s, two(c,p), i ? who(i,sp) : '—', st(k,t), prog(pr, k==='success'?'successFg':'prim:violet/450'), two(tm,sub, 'ink'), I('more','muted',16)]), { rh: 50, foot: pager('Показано 1–6 из 1 428') }));
// CT-HS-038 (ref-004)
const kc = (tone, icon, l, v, sub) => H({ w: 'fill', gap: 12, p: 14, r: 12, fill: tone + 'Bg', align: 'MIN' }, I(icon, tone + 'Fg', 22), F({ gap: 2 }, T(l,'body/small'), T(v,'title/large'), T(sub,'body/small', tone + 'Fg')));
const probs = [['Z-100847','АК','Айгерим К.','Ремонт сантехники','ЕК','Ерлан К.','danger','Просрочен','10 дек, 18:00','+2 дня','danger','Требует внимания'],['Z-100839','НС','Нурлан С.','Электромонтаж',null,'—','pending','Нет специалиста','11 дек, 14:00','+1 день','confirmed','Назначить'],['Z-100832','ДМ','Динара М.','Установка кондиционера','БА','Бекзат А.','danger','Жалоба клиента','11 дек, 16:00','','danger','Есть жалоба'],['Z-100826','ЕР','Ермек Р.','Ремонт стиральной машины','ЖТ','Жандос Т.','pending','Долгое выполнение','12 дек, 10:00','','confirmed','В работе'],['Z-100820','АС','Алия С.','Сборка мебели',null,'—','pending','Отказ специалиста','12 дек, 12:00','','confirmed','Переназначить']];
const a38 = screen('CT-HS-038 · Заказы: проблемные и просроченные', { nav: 'Заказы и записи', crumbs: ['Заказы','Проблемные заказы'], domain: 1 },
  head('Проблемные заказы','Просроченные и требующие внимания заказы'),
  ptabs(['Все проблемные 24','Просроченные 12','Жалобы 5','Требуют решения 7'],0),
  filters(filt('Все города',{w:200}), filt('Все категории услуг',{w:220}), filt('Все проблемы',{w:200}), filt('Период',{w:200}), link('Сбросить')),
  row({ gap: 12 }, kc('pending','clock','Просроченные','12','+3 за сегодня'), kc('pending','error','Жалобы клиентов','5','Требуют ответа'), kc('confirmed','info','Требуют решения','7','В работе'), kc('confirmed','info','Всего проблемных','24','↓ -18% за 7 дней')),
  H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Найдено заказов: 24','label/badge'), btnS('Экспорт','secondary','send')),
  table([['',40],['№ заказа',90],['Клиент',150],['Услуга','fill'],['Специалист',120],['Проблема',170],['Срок выполнения',130],['Статус',160],['Действия',100]],
    probs.map(([no,ci,cl,sv,si,sp,k,p,d,late,sk,s]) => [check(false), strong(no,'primary'), who(ci,cl), sv, si ? who(si,sp) : '—', st(k,p), two(d, late || ' '), st(sk,s), H({ gap: 6 }, sq('search'), sq('wrench'), sq('more'))]), { rh: 52 }));
// CT-HS-039 (ref-016)
const info2 = (label, value) => H({ w: 'fill', gap: 12, p: [6,0] }, T(label,'body/small','muted',{w:200}), T(value,'body/medium','ink',{w:'fill'}));
const stepper = H({ n: 'stepper', w: 'fill', justify: 'SPACE_BETWEEN' }, [['Создан','12 мая, 10:24'],['Назначен','12 мая, 10:31'],['В работе','12 мая, 11:05'],['Завершён',' '],['Закрыт',' ']].map(([l,d],i) => F({ align: 'CENTER', gap: 4 }, F({ w: 24, h: 24, r: 99, fill: i < 3 ? 'primary' : 'card', stroke: i < 3 ? null : 'outline', sw: 2, align: 'CENTER', justify: 'CENTER' }, i < 3 ? I('check','onPrimary',14) : null), T(l,'label/badge'), T(d,'body/small','muted'))));
const sum = (l, v) => F({ gap: 4 }, T(l,'body/small','muted'), v);
const a39 = screen('CT-HS-039 · Заказы: карточка (обзор)', { nav: 'Заказы и записи', crumbs: ['Заказы','Все заказы','Заказ № Z-100526'], domain: 1, h: 1040 },
  head('Заказ № Z-100526', null, btnS('История изменений','secondary','clock'), btnS('Скачать PDF','secondary','send'), btnS('Действия','primary','chevron-down')),
  card({ d: 'H', w: 'fill', justify: 'SPACE_BETWEEN', align: 'CENTER' }, two('Z-100526','Создан: 12 мая 2026, 10:24'), st('pending','В работе'), sum('Сумма заказа', h2('24 000 ₸')), sum('Способ оплаты', itxt('wallet','Онлайн')), sum('Тип заказа', itxt('home','Услуга на дому'))),
  row({},
    colm({ w: 340, gap: 12 }, card({ w: 'fill', gap: 8 }, itxt('user','Клиент'), H({ gap: 10 }, thumb(44), F({ gap: 2 }, T('Айдар Касымов','label/badge'), T('ID: CLI-08421','body/small','muted'), T('+7 700 000 00 18','body/small'))), btnS('Написать в чат','secondary','chat')), card({ w: 'fill', gap: 8 }, itxt('map-pin','Адрес выполнения'), T('г. Алматы, ул. Примерная, 124, кв. 56','body/medium','ink',{w:'fill'}), btnS('На карте','secondary','map-pin')), card({ w: 'fill', gap: 8 }, itxt('wrench','Услуга'), H({ gap: 10 }, photo(72,72,8), F({ gap: 2 }, T('Установка кондиционера','label/badge'), T('Бытовая техника › Кондиционеры','body/small','muted'), H({ gap: 6 }, tag('1 шт.'), st('success','Гарантия')))), H({ w: 'fill', justify: 'MAX' }, h2('24 000 ₸'))), card({ w: 'fill', gap: 8 }, itxt('user','Назначенный специалист'), H({ gap: 10 }, thumb(44), two('Жумабеков Айдос','ID: PRO-01587 · ★ 4.9 (236)'), sq('phone'), sq('chat')))),
    colm({ gap: 12 }, card({ w: 'fill' }, itxt('clock','Статус заказа'), stepper), card({ w: 'fill', gap: 2 }, utabs(['Детали заказа','Материалы','Фото и файлы','Комментарии'],0), info2('Описание клиента','Установить кондиционер в гостиной. Нужна консультация по месту размещения.'), info2('Дата и время выполнения','12 мая 2026, 14:00 – 17:00'), info2('Длительность (план)','≈ 2 ч 30 мин'), info2('Стоимость услуги','24 000 ₸'), info2('Статус оплаты','Оплачено'), info2('Способ оплаты','Онлайн (Kaspi Pay)'), info2('Дополнительные условия','Демонтаж старого кондиционера — не требуется'), info2('Комментарий администратора','Клиент подтвердил время. Специалист выехал.')), acts(btnS('Переназначить специалиста','secondary','user'), btnS('Изменить','secondary','wrench'), btnS('Отменить заказ','secondary','close')))));
const res = await put([
  ['CT-HS-032', a32, 'Не реализовано: «Добавить услугу», выбор специалиста и категории, фото, копирование и редактирование услуги. Есть поиск, фильтр по статусу, сортировка, привязка и отвязка услуги.'],
  ['CT-HS-033', a33, 'Не реализовано: поиск аккаунта Pro, приглашение, роль, специализации, зона и уведомление. Привязка в приложении: выбор партнёра и специалиста, ввод идентификатора аккаунта.'],
  ['CT-HS-034', a34, 'Не реализовано: выбор причины, комментарий и срок блокировки, уведомление по SMS, боковое меню. Есть ограничить / снять ограничение и деактивировать / активировать с подтверждением.'],
  ['CT-HS-036', a36, 'Не реализовано: колонка «Прогресс», сравнения с вчерашним днём и KPI «Отменено сегодня».'],
  ['CT-HS-038', a38, 'Не реализовано: отдельная страница проблемных заказов, причины проблем, экспорт и быстрые действия. В приложении это сегмент «Проблемные» в списке заказов.'],
  ['CT-HS-039', a39, 'Не реализовано: «Скачать PDF», «Изменить», переназначение специалиста из карточки, материалы и комментарий администратора в деталях.']]);
widths(a38, [24,76,130,'fill',115,170,102,162,100], 6);
return res;
}

// ==== batch 6: CT-HS-040..047 ====
if (BATCH === 6) {
const TABS = ['Обзор','Смета и доп. работы','Исполнитель','Фотоотчёт','Коммуникации','Статусы'];
const shell = (name, tab, body, h) => screen(name, { nav: 'Заказы и записи', crumbs: ['Заказы','Заказ Z-100526'], domain: 1, h: h || 900 },
  H({ w: 'fill', justify: 'SPACE_BETWEEN' }, H({ gap: 12 }, T('Заказ Z-100526','title/large'), st('success','В работе')), H({ gap: 8 }, btnS('История','secondary','clock'), btnS('Обновить','secondary'), btnS('Сохранить','primary'))),
  utabs(TABS, tab), body);
const orderCard = () => card({ d: 'H', w: 'fill', gap: 16, align: 'CENTER' }, photo(96,88,8), F({ gap: 2 }, T('Установка смесителя','label/badge'), itxt('list','Z-100526'), itxt('calendar','12 мая 2026, 14:00 – 16:00'), itxt('map-pin','Алматы, ул. Примерная, 45')), F({ w: 'fill', h: 1 }), two('Ерлан Сагидуллин','Клиент · +7 700 000 00 01'), sq('phone'), sq('chat'));
const a40 = shell('CT-HS-040 · Заказы: история изменений', 5, row({}, colm({ gap: 12 }, orderCard(), card({ w: 'fill' }, h2('История изменений'), timeline([['Заказ создан клиентом','12.05.2026, 10:24'],['Специалист назначен · Жумабеков Айдос','12.05.2026, 10:31'],['Смета согласована клиентом','12.05.2026, 13:42'],['Специалист выехал','12.05.2026, 13:50'],['Работы начаты','12.05.2026, 14:05']]))), card({ w: 300, gap: 8 }, h2('Статус заказа'), st('success','В работе'), kv('Создан','12 мая, 10:24'), kv('Назначен','12 мая, 10:31'), kv('В работе','12 мая, 14:05'))));
const lineRow = (n, t, q, p, s) => H({ w: 'fill', gap: 8, p: [5,4] }, I('menu','muted',14), T(n,'body/small','ink',{w:20}), T(t,'body/medium','ink',{w:'fill'}), T(q,'body/medium','ink',{w:60}), T(p,'body/medium','ink',{w:80}), T(s,'body/medium','ink',{w:80}), I('more','muted',16));
// CT-HS-041 (ref-001)
const li = (icon, l, v) => H({ w: 'fill', gap: 10 }, I(icon,'muted',16), T(l,'body/small','muted',{w:120}), T(v,'body/medium'));
const stepQ = (q) => H({ gap: 8, p: [2,8], r: 8, stroke: 'outline' }, I('minus','ink',14), T(q,'label/badge'), I('plus','ink',14));
const extra = [['Штробление стены под трассу','3','м','2 000 ₸','6 000 ₸'],['Удлинение трассы (медная труба)','2','м','3 500 ₸','7 000 ₸'],['Дренажный насос','1','шт','12 000 ₸','12 000 ₸']];
const a41 = screen('CT-HS-041 · Заказы: смета и дополнительные работы', { nav: 'Заказы и записи', crumbs: ['Заказы','Заказ №Z-84217','Смета'], domain: 1, h: 980 },
  head('Смета и дополнительные работы', null),
  row({}, card({ w: 'fill', gap: 8 }, H({ gap: 12 }, h2('Заказ №Z-84217'), st('confirmed','В работе')), li('user','Клиент','Иванов Сергей · +7 700 000 00 17'), li('wrench','Услуга','Установка кондиционера'), li('map-pin','Адрес','г. Алматы, ул. Примерная, 150, кв. 24'), li('calendar','Дата и время','14 февр. 2026, 14:00'), li('user','Специалист','Казбеков Алишер')), card({ w: 420 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Базовая стоимость'), h2('25 000 ₸')), kv('Установка кондиционера (базовая услуга)','25 000 ₸'))),
  card({ w: 'fill' }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Дополнительные работы'), btnS('Добавить работу','secondary','plus')),
    table([['',40],['Работа / Материал','fill'],['Количество',130],['Ед. изм.',80],['Цена за ед.',140],['Сумма',120],['',30]], extra.map(([t,q,u,p,s]) => [check(false), t, stepQ(q), u, p, strong(s), I('more','muted',16)]), { rh: 46 }),
    row({}, area('Комментарий к смете (для клиента)','Дополнительные работы согласованы с клиентом на месте.',{ph:false,h:60}), F({ w: 380, gap: 0 }, kv('Базовая стоимость','25 000 ₸'), kv('Дополнительные работы','25 000 ₸'), H({ w: 'fill', justify: 'SPACE_BETWEEN', p: 10, r: 8, fill: 'primaryContainer' }, h2('Итого к оплате'), h2('50 000 ₸')))),
    H({ w: 'fill', justify: 'SPACE_BETWEEN' }, btnS('Отменить','secondary'), H({ gap: 10 }, btnS('Сохранить черновик','secondary'), btnS('Сохранить смету','primary')))));
// CT-HS-042
const a42 = shell('CT-HS-042 · Заказы: исполнитель', 2, row({}, colm({ gap: 12 }, orderCard(), card({ w: 'fill' }, h2('Исполнитель'), H({ w: 'fill', gap: 14 }, thumb(64), F({ gap: 2 }, h2('Жумабеков Айдос'), T('Мастер по сантехнике','body/small','muted'), H({ gap: 4 }, I('star','prim:orange/450',16), T('4.9 (236 заказов)','body/small'))), F({ w: 'fill', h: 1 }), sq('phone'), sq('chat')), kv('Компания','Zangar Service'), kv('ID специалиста','PRO-01587'), kv('Назначен','12 мая, 10:31'))), card({ w: 300, gap: 8 }, h2('Статус сметы'), st('success','Согласована клиентом'), T('Согласовано: 12 мая 2026, 13:42','body/small','muted'))));
// CT-HS-043 (ref-109)
const grid = () => H({ w: 'fill', gap: 8 }, [1,2,3,4].map(() => photo(96,96,8)));
const side43 = (title, sub, icon) => card({ w: 'fill' }, H({ w: 'fill', gap: 10 }, ibox(icon), two(title, sub), F({ w: 'fill', h: 1 }), btnS('Добавить фото','secondary','plus')), grid());
const a43 = screen('CT-HS-043 · Заказы: фотоотчёт', { nav: 'Заказы и записи', crumbs: ['Заказы','Заказ Z-100526','Фотоотчёт'], domain: 1 },
  head('Фотоотчёт по заказу Z-100526', null, st('success','Выполнен'), sq('chevron-left'), sq('chevron-right'), btnS('Скачать отчёт','secondary','send')),
  H({ w: 'fill', gap: 24 }, itxt('wrench','Установка смесителя'), itxt('calendar','12 мая 2026, 14:00 – 16:00'), itxt('user','Айдар Касымов'), itxt('map-pin','Алматы, ул. Примерная, 45')),
  utabs(['Детали заказа','Хронология','Смета','Фотоотчёт','Отзывы','Документы'],3),
  row({}, side43('До выполнения','Фото до начала работ (4 фото)','image'), side43('После выполнения','Фото результата работ (4 фото)','check-circle')),
  H({ w: 'fill', gap: 16, p: 16, r: 12, fill: 'primaryContainer' }, I('check-circle','primary',28), two('Фотоотчёт подтверждён','Работы выполнены, результат соответствует заявке.'), F({ w: 'fill', h: 1 }), F({ gap: 6 }, itxt('check-circle','Подтверждён специалистом · 12 мая 2026, 16:05'), itxt('check-circle','Проверен администратором · 12 мая 2026, 16:20'))),
  H({ w: 'fill', justify: 'SPACE_BETWEEN' }, btnS('Редактировать','secondary','wrench'), H({ gap: 10 }, btnS('Отклонить фотоотчёт','secondary','close'), btnS('Подтвердить фотоотчёт','primary','check'))));
// CT-HS-044
const msg = (who_, t, time) => H({ w: 'fill', gap: 10, p: [8,0], align: 'MIN' }, thumb(32), F({ w: 'fill' }, T(who_,'label/badge'), T(t,'body/medium','ink',{w:'fill'}), T(time,'body/small','muted')));
const a44 = shell('CT-HS-044 · Заказы: коммуникации', 4, row({}, colm({ gap: 12 }, orderCard(), card({ w: 'fill', gap: 4 }, h2('Коммуникации по заказу'), msg('Обращение в поддержку','Клиент уточнил время приезда специалиста.','12.05.2026, 13:05'), msg('Запрос звонка','Клиент просит перезвонить.','12.05.2026, 13:20'), msg('Действие оператора','Время подтверждено с клиентом.','12.05.2026, 13:25'), btnS('Открыть переписку клиента и специалиста','secondary','chat'))), card({ w: 340 }, h2('Внутренняя заметка'), area(null,'Заметка видна только сотрудникам Control'), acts(btnS('Добавить','primary')))));
// CT-HS-045 (ref-046)
const day = (d, k) => F({ n: 'day', w: 36, h: 30, r: 8, fill: k === 2 ? 'primary' : k === 1 ? 'primaryContainer' : null, align: 'CENTER', justify: 'CENTER' }, T(d,'body/small', k === 2 ? 'onPrimary' : k === 3 ? 'muted' : 'ink'));
const weeks = [[['27',3],['28',3],['29',3],['30',3],['31',3],['1'],['2']],[['3'],['4'],['5'],['6'],['7'],['8'],['9']],[['10'],['11'],['12'],['13'],['14'],['15',1],['16']],[['17'],['18',2],['19'],['20'],['21'],['22'],['23']],[['24'],['25'],['26'],['27'],['28'],['1',3],['2',3]]];
const cal = F({ n: 'calendar', gap: 4, p: 12, r: 12, stroke: 'outline' }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, I('chevron-left','ink',16), T('Февраль 2026','label/badge'), I('chevron-right','ink',16)), H({ gap: 4 }, ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'].map((d) => F({ w: 36, h: 24, align: 'CENTER', justify: 'CENTER' }, T(d,'body/small','muted')))), weeks.map((w) => H({ gap: 4 }, w.map(([d,k]) => day(d,k)))));
const slot = (t, on) => H({ w: 'fill', p: [8,12], r: 12, fill: on ? 'primaryContainer' : 'card', stroke: on ? 'primary' : 'outline' }, radio(!!on, t));
const a45 = screen('CT-HS-045 · Заказы: перенос даты и времени', { nav: 'Заказы и записи', crumbs: ['Заказы','Заказ №Z-78492','Перенос даты и времени'], domain: 1 },
  H({ gap: 10 }, I('calendar','primary',24), T('Перенос даты и времени заказа','title/large')),
  row({}, card({ w: 320 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Заказ №Z-78492'), st('confirmed','Назначен')), H({ gap: 10 }, ibox('wrench',40), two('Установка кондиционера','Бытовая техника')), T('Клиент','body/small','muted'), itxt('user','Иванов Сергей Алексеевич'), itxt('phone','+7 700 000 00 18'), itxt('map-pin','г. Алматы, ул. Примерная, 14, кв. 56'), T('Специалист','body/small','muted'), H({ gap: 10 }, thumb(44), two('Нурлан Касымов','★ 4,9 (328 заказов)')), T('Текущие дата и время','label/badge'), itxt('calendar','15 февраля 2026, сб'), itxt('clock','14:00 – 16:00')),
    card({ w: 'fill' }, H({ gap: 8 }, I('calendar','primary',20), h2('Выберите новую дату и время')), H({ w: 'fill', gap: 24, align: 'MIN' }, F({ gap: 8 }, T('Новая дата','label/badge'), cal), F({ w: 'fill', gap: 8 }, T('Новый временной слот','label/badge'), slot('09:00 – 11:00'), slot('11:00 – 13:00'), slot('14:00 – 16:00',true), slot('16:00 – 18:00'), slot('18:00 – 20:00'))), area('Комментарий к переносу (необязательно)','Укажите причину переноса (например, по просьбе клиента)',{h:64}), acts(btnS('Отмена','secondary'), btnS('Подтвердить перенос','primary','calendar')))));
// CT-HS-046 (ref-147)
const reason = (t, on) => H({ w: 'fill', p: [7,12], r: 8, fill: on ? 'primaryContainer' : 'card', stroke: on ? 'primary' : 'outline' }, radio(!!on, t));
const li2 = (icon, l, v) => H({ w: 'fill', gap: 10, p: [6,0] }, I(icon,'muted',16), T(l,'body/small','muted',{w:90}), T(v,'body/medium','ink',{w:'fill'}));
const a46 = screen('CT-HS-046 · Заказы: отмена заказа', { nav: 'Заказы и записи', crumbs: ['Заказы','Заказ Z-100526','Отмена заказа'], domain: 1, h: 960 },
  H({ gap: 12 }, sq('arrow-left'), T('Отмена заказа','title/large')),
  row({}, card({ w: 'fill', gap: 8 }, H({ gap: 12 }, ibox('home',44), F({ gap: 2 }, H({ gap: 8 }, h2('Заказ Z-100526'), st('success','В работе')), T('Создан 12 мая 2026, 14:00','body/small','muted'))), T('Причина отмены *','label/badge'), reason('Отмена по запросу клиента',true), reason('Отмена по запросу бизнеса'), reason('Специалист недоступен'), reason('Невозможность выполнения работ'), reason('Дубликат заказа'), reason('Другая причина'), area('Комментарий (обязательно при выборе «Другая причина»)','Укажите подробности отмены…',{h:56}), notice('info','Внимание. После отмены заказ будет закрыт. Клиент и бизнес получат уведомление, при оплате средства возвращаются по правилам платформы.','pending'), acts(btnS('Отмена','secondary'), btnS('Отменить заказ','primary'))),
    card({ w: 360, gap: 4 }, h2('Информация о заказе'), li2('wrench','Услуга','Ремонт сантехники'), li2('calendar','Дата и время','12 мая 2026, 14:00 – 16:00'), li2('map-pin','Адрес','г. Алматы, ул. Примерная, 150, кв. 32'), li2('user','Клиент','Нурлан Ахметов · +7 700 000 00 12'), li2('grid','Бизнес','Алматы Сервис'), li2('user','Специалист','Айдар Касымов · ★ 4.9'), li2('wallet','Сумма заказа','₸ 25 000'))));
// CT-HS-047 (ref-063)
const map = F({ n: 'map placeholder', w: 910, h: 420, r: 12, fill: 'skeleton', clip: true });
const mapRoot = F({ n: 'map canvas', w: 910, h: 420 }); mapRoot.layoutMode = 'NONE'; map.layoutMode = 'NONE';
const pin = (x, y, icon, color, label) => { const p = F({ n: 'pin', w: 30, h: 30, r: 99, fill: color, align: 'CENTER', justify: 'CENTER' }, I(icon,'onPrimary',16)); map.appendChild(p); p.x = x; p.y = y; if (label) { const l = F({ n: 'pin label', p: [4,8], r: 8, fill: 'card', stroke: 'outline' }, T(label,'body/small')); map.appendChild(l); l.x = x + 34; l.y = y; } };
mapRoot.remove();
pin(90,90,'error','danger'); pin(160,86,'wrench','primary'); pin(210,110,'send','primary','Z-105842 · В пути · 12 мин'); pin(420,70,'wrench','primary','Z-105847 · В работе'); pin(310,160,'clock','pendingFg'); pin(130,200,'wrench','primary'); pin(90,300,'check','successFg'); pin(330,250,'error','danger','Z-105845 · Просрочен · 28 мин'); pin(520,270,'check','successFg','Z-105840 · Выполняется · 8 мин'); pin(600,180,'wrench','primary'); pin(230,330,'wrench','primary');
const cityT = T('Алматы','title/medium'); map.appendChild(cityT); cityT.x = 240; cityT.y = 190;
const tg = (l) => H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T(l,'body/small'), sw(true));
const act47 = [['Z-105847','Ремонт сантехники','Иванов А. С.','Кузнецов И.','confirmed','В работе','до 23:10','Алматы, Абая 128'],['Z-105842','Установка кондиционера','Смирнова Е. В.','Петров Д.','confirmed','В пути','12 мин','Алматы, Сейфуллина 204'],['Z-105840','Электромонтаж','Ким А. Д.','Ибраев М.','success','Выполняется','8 мин','Алматы, Толе би 56'],['Z-105845','Ремонт стиральной машины','Волкова Н. П.','Сидоров А.','danger','Просрочен','28 мин','Алматы, Райымбека 310']];
const a47 = screen('CT-HS-047 · Заказы: карта активных заказов', { nav: 'Заказы и записи', crumbs: ['Главная','Операции','Карта активных заказов'], domain: 1, h: 1220 },
  head('Карта активных заказов', null, H({ gap: 8 }, dot('successFg'), T('Обновление: 22:14','body/small','muted')), sq('clock'), sq('image')),
  kpis(kpiH('list','Активные','642','+12%','successFg'), kpiH('clock','В работе','318'), kpiH('send','В пути','176'), kpiH('check','Выполняются','124'), kpiH('error','Просрочены','24',null,'danger','pending')),
  row({}, card({ w: 220, gap: 8, p: 12 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Фильтры','label/badge'), link('Сбросить')), field('Город','Алматы',{trail:'chevron-down'}), T('Статус заказа','label/badge'), cbl(true,'В работе'), cbl(true,'В пути'), cbl(true,'Выполняется'), cbl(false,'Просрочен'), field('Категория услуги','Все услуги',{trail:'chevron-down'}), field('Период','Сегодня',{trail:'chevron-down'}), tg('Только активные'), tg('Показывать маршруты'), btnS('Применить','primary',null,{w:'fill'})),
    colm({ gap: 12 }, seg(['Карта','Список'],0), map, H({ gap: 16 }, itxt('map-pin','Активный заказ'), itxt('send','В пути'), itxt('wrench','В работе'), itxt('check-circle','Выполняется'), itxt('clock','Ожидание'), itxt('error','Просрочен')))),
  card({ w: 'fill', gap: 8 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2('Активные заказы (642)'), btnS('Экспорт','secondary','send')), table([['№ заказа',90],['Услуга','fill'],['Клиент',120],['Специалист',110],['Статус',136],['Время',70],['Локация',190],['',24]], act47.map(([n,s,c,p,k,t,tm,l]) => [strong(n,'primary'), s, c, p, st(k,t), tm, l, I('more','muted',16)]), { rh: 36, hh: 32 })));
return put([
  ['CT-HS-040', a40, 'В референсе ref-101 показана только вкладка «Смета»; содержимое вкладки «Статусы» взято из приложения (журнал событий заказа). Не реализовано: кнопка «Сохранить».'],
  ['CT-HS-041', a41, 'Не реализовано: добавление и изменение позиций, комментарий для клиента, черновик и сохранение сметы. Control только читает смету специалиста.'],
  ['CT-HS-042', a42, 'В референсе ref-101 показана только вкладка «Смета»; содержимое вкладки «Исполнитель» взято из приложения (специалист и компания). Не реализовано: кнопка «Сохранить».'],
  ['CT-HS-043', a43, 'Не реализовано: добавление и редактирование фото, скачивание отчёта, подтверждение и отклонение фотоотчёта. Control только показывает фото специалиста.'],
  ['CT-HS-044', a44, 'В референсе ref-101 показана только вкладка «Смета»; содержимое вкладки «Коммуникации» взято из приложения (события, обращения, запросы звонка, заметки, переписка по праву CHAT_REVIEW). Не реализовано: кнопка «Сохранить».'],
  ['CT-HS-045', a45, 'Не реализовано: страница с календарём и слотами. В приложении диалог переноса: дата, время и обязательная причина.'],
  ['CT-HS-046', a46, 'Не реализовано: отдельная страница отмены. В приложении диалог с категорией и причиной.'],
  ['CT-HS-047', a47, 'Не реализовано: маршруты, время до прибытия, имя клиента в таблице, экспорт.']]);
}
