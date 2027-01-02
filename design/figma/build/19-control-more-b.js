// ZANGAR Control (web, 1440 px), second half: the screens built on Figma page "04 — Control" (32:1490) in the
// sections "Home Services (B)" and "Platform (B)" at x = 40000 (CT-HS-048..117 and CT-BE-024/025/027/028).
// Run with use_figma (file 7kPoFF8gwuCOJSOe2rkZzU): code = `const BATCH = <n>;` + the part of this file up to
// "// ---- batches" + the wanted `if (BATCH === n)` block (the whole file is over the 50000 character limit).
// Run batches in order 1..9: batch 2 clones CT-HS-055 (batch 1), batch 7 clones CT-HS-066 (batch 3). A frame with the same name is replaced; nothing outside these two sections is moved.
// Assembled from the calls that built the frames, with the small layout fixes applied afterwards folded in; the
// assembled file as a whole has not been re-run against Figma.
const SRC = String.raw`
// ---- helpers (condensed from 08-screens-lib.js and 13-control-screens.js) ----
const page = await figma.getNodeByIdAsync('32:1490'); await figma.setCurrentPageAsync(page);
const lib = figma.root.children.find((p) => p.name === '00 — Components'); await lib.loadAsync();
for (const f of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family: f[0], style: f[1] });
const COLS = await figma.variables.getLocalVariableCollectionsAsync(), VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const COMP = Object.fromEntries(lib.findAllWithCriteria({ types: ['COMPONENT','COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET').map((c) => [c.name, c]));
const va = (c, n) => { const id = COLS.find((x) => x.name === c).id; const v = VARS.find((x) => x.variableCollectionId === id && x.name === n); if (!v) throw new Error('no var ' + n); return v; };
const V = (t) => t.startsWith('prim:') ? va('Primitive', 'color/' + t.slice(5)) : va('Semantic', 'color/' + t);
const paint = (t, op) => { const v = V(t), c = v.resolveForConsumer(page).value; const p = figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: c.r, g: c.g, b: c.b } }, 'color', v); return [op == null ? p : { ...p, opacity: op }]; };
const PEND = [], SZ = new Map();
const place = (k) => { const s = SZ.get(k.id); if (!s) return; if (s.w === 'fill') k.layoutSizingHorizontal = 'FILL'; if (s.h === 'fill') k.layoutSizingVertical = 'FILL'; };
function F(o = {}, ...kids) {
  const n = figma.createFrame(); n.name = o.n || (o.d === 'H' ? 'row' : 'stack');
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL'; n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO'; n.itemSpacing = o.gap || 0;
  const [t, r = t, b = t, l = r] = [].concat(o.p || 0); n.paddingTop = t; n.paddingRight = r; n.paddingBottom = b; n.paddingLeft = l;
  n.fills = o.fill ? paint(o.fill) : []; if (o.stroke) { n.strokes = paint(o.stroke); n.strokeWeight = o.sw || 1; }
  if (o.r) n.cornerRadius = o.r; if (o.align) n.counterAxisAlignItems = o.align; if (o.justify) n.primaryAxisAlignItems = o.justify;
  n.clipsContent = !!o.clip; if (o.wrap) { n.layoutWrap = 'WRAP'; n.counterAxisSpacing = o.gap || 0; }
  for (const k of kids.flat(4)) if (k) { n.appendChild(k); place(k); }
  const fw = typeof o.w === 'number', fh = typeof o.h === 'number';
  if (fw || fh) { n.resize(fw ? o.w : Math.max(n.width, 1), fh ? o.h : Math.max(n.height, 1)); n.layoutSizingHorizontal = fw ? 'FIXED' : 'HUG'; n.layoutSizingVertical = fh ? 'FIXED' : 'HUG'; }
  SZ.set(n.id, o); return n;
}
const H = (o, ...k) => F({ align: 'CENTER', ...o, d: 'H' }, ...k);
const KK = /[әғқңөұүһіӘҒҚҢӨҰҮҺІ₸]/g;
function T(chars, style = 'body/medium', color = 'ink', o = {}) {
  const t = figma.createText(); t.fontName = TS[style].fontName; t.characters = String(chars); t.name = 'text';
  t.fontSize = TS[style].fontSize; t.lineHeight = TS[style].lineHeight;
  PEND.push(t.setTextStyleIdAsync(TS[style].id).then(() => { if (TS[style].fontName.family === 'Manrope') for (const m of t.characters.matchAll(KK)) t.setRangeFontName(m.index, m.index + 1, { family: 'Inter', style: 'Bold' }); }));
  t.fills = paint(color); if (t.characters[0] === '★') t.setRangeFills(0, 1, paint('prim:orange/450'));
  if (o.align) t.textAlignHorizontal = o.align;
  if (o.w) { t.textAutoResize = 'HEIGHT'; if (typeof o.w === 'number') t.resize(o.w, t.height); }
  SZ.set(t.id, o); return t;
}
const P = (s, color = 'muted', style = 'body/small') => T(s, style, color, { w: 'fill' });
function N(name, variant = {}, props = {}, o = {}) {
  const c = COMP[name]; if (!c) throw new Error('no component ' + name);
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) || c.defaultVariant : c;
  const i = base.createInstance(); const set = {};
  for (const [k, v] of Object.entries(props)) { const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k); if (!key) throw new Error(name + ' has no property ' + k); set[key] = v; }
  if (Object.keys(set).length) i.setProperties(set); SZ.set(i.id, o); return i;
}
function tint(node, color) { for (const n of node.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } return node; }
const IA = { edit: 'wrench', delete: 'remove-circle', bolt: 'wrench', copy: 'inbox' };
function I(name, color = 'muted', size = 24) { name = IA[name] || name; const c = COMP['Icon/' + name]; if (!c) throw new Error('no icon ' + name); const i = tint(c.createInstance(), color); if (size !== 24) i.rescale(size / 24); i.name = 'icon'; return i; }
const badge = (kind, label) => { const b = N('StatusBadge', { Kind: kind }); b.findOne((n) => n.type === 'TEXT' && n.name === 'text').characters = label; return b; };
const sbar = page.children.find((c) => c.type === 'SECTION' && c.name === 'Local components').children.find((x) => x.name === 'Control sidebar');
function sidebar(active) { const i = sbar.createInstance(); SZ.set(i.id, { h: 'fill' }); const on = i.findOne((n) => n.name === 'nav:' + active); if (on) { on.fills = paint('prim:violet/450'); on.findOne((n) => n.type === 'TEXT').opacity = 1; } i.findOne((n) => n.name === 'nav:Инфраструктура БД').visible = false; return i; }
const bottomLine = (n) => { n.strokes = paint('outline'); n.strokeTopWeight = 0; n.strokeLeftWeight = 0; n.strokeRightWeight = 0; n.strokeBottomWeight = 1; return n; };
const avatar = (t) => N('Avatar', { Size: '32', Content: 'initials' }, { Initials: t });
const btn = (label, style = 'secondary', icon) => { const i = N('Button', { Style: style, State: 'Default' }, { Label: label, 'Show icon': !!icon }); if (icon) { const ic = i.findOne((n) => n.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + (IA[icon] || icon)]); tint(ic, style === 'primary' || style === 'destructive' ? 'onPrimary' : 'primary'); } i.layoutSizingHorizontal = 'HUG'; i.resize(i.width, 40); return i; };
const prim = (l, icon) => btn(l, 'primary', icon);
function topbar(crumbs) { const parts = [].concat(crumbs);
  return bottomLine(H({ n: 'top bar', w: 'fill', h: 60, p: [0, 24], justify: 'SPACE_BETWEEN' }, H({ gap: 8 }, parts.map((p, k) => [k ? I('chevron-right', 'muted', 14) : null, T(p, 'body/medium', k === parts.length - 1 && k ? 'ink' : 'muted')])),
    H({ gap: 16 }, I('search', 'ink', 20), I('bell', 'ink', 20), H({ gap: 8 }, avatar('А'), T('Администратор', 'body/medium'), I('chevron-down', 'ink', 16))))); }
function screen(id, title, nav, crumbs, o, ...kids) {
  const f = F({ n: id + ' · ' + title, d: 'H', w: 1440, h: o.h || 900, fill: 'background', clip: true }, sidebar(nav), F({ n: 'main', w: 'fill', h: 'fill' }, topbar(crumbs), F({ n: 'body', w: 'fill', h: 'fill', p: [20, 24], gap: o.gap || 14, clip: true }, kids)));
  return f;
}
const head = (title, sub, ...actions) => H({ n: 'page head', w: 'fill', justify: 'SPACE_BETWEEN', gap: 16 }, F({ gap: 2 }, typeof title === 'string' ? T(title, 'title/large') : title, sub ? T(sub, 'body/small', 'muted') : null), actions.length ? H({ gap: 10 }, actions) : null);
const back = (title, badgeNode) => H({ gap: 12 }, H({ w: 32, h: 32, r: 8, fill: 'card', stroke: 'outline', justify: 'CENTER' }, I('arrow-left', 'primary', 18)), T(title, 'title/large'), badgeNode || null);
const card = (o, title, ...k) => F({ n: 'card', fill: 'card', stroke: 'outline', r: 12, p: 16, gap: 10, ...o }, title ? (typeof title === 'string' ? T(title, 'title/medium') : title) : null, k);
const row = (...k) => H({ w: 'fill', gap: 14, align: 'MIN' }, k);
const col = (w, ...k) => F({ n: 'column', w, gap: 14 }, k);
const ibox = (icon, s = 36, fill = 'prim:violet/50', color = 'prim:violet/450') => F({ n: 'icon box', w: s, h: s, r: 8, fill, align: 'CENTER', justify: 'CENTER' }, I(icon, color, Math.round(s * 0.55)));
const subC = (s) => !s ? 'muted' : /^[↑+]/.test(s) ? 'successFg' : /^[−↓-]/.test(s) ? 'danger' : 'muted';
const kpis = (list) => H({ n: 'kpis', w: 'fill', gap: 12, align: 'MIN' }, list.map(([ic, l, v, s, tone]) => card({ d: 'H', w: 'fill', align: 'CENTER', p: 12 }, null, ibox(ic, 36, tone ? (tone === 'danger' ? 'background' : tone + 'Bg') : 'prim:violet/50', tone ? (tone === 'danger' ? 'danger' : tone + 'Fg') : 'prim:violet/450'), F({ w: 'fill', gap: 1 }, P(l), T(v, 'title/medium'), s ? T(s, 'body/small', subC(s)) : null))));
const filt = (label, w) => H({ n: 'filter', h: 40, w: w || undefined, p: [0, 12], gap: 10, r: 12, fill: 'card', stroke: 'outline', justify: 'SPACE_BETWEEN' }, T(label, 'body/medium', 'muted'), I('chevron-down', 'muted', 16));
const search = (ph, w = 'fill') => H({ n: 'search', h: 40, w, p: [0, 12], gap: 8, r: 12, fill: 'card', stroke: 'outline' }, I('search', 'muted', 18), T(ph, 'body/medium', 'muted'));
const filters = (ph, ...f) => H({ n: 'filters', w: 'fill', gap: 8 }, ph ? search(ph) : null, f.map((x) => typeof x === 'string' ? filt(x) : x));
const utabs = (items, sel = 0) => bottomLine(H({ n: 'tabs', w: 'fill', gap: 24, align: 'MIN' }, items.map((t, k) => { const x = F({ gap: 8, align: 'CENTER' }, T(t, k === sel ? 'label/badge' : 'body/medium', k === sel ? 'primary' : 'muted'), F({ n: 'indicator', w: 10, h: 2, fill: k === sel ? 'primary' : null })); x.children[1].layoutSizingHorizontal = 'FILL'; return x; })));
const ptabs = (items, sel = 0) => H({ n: 'tabs', gap: 8 }, items.map((t, k) => H({ h: 34, p: [0, 14], r: 12, fill: k === sel ? 'primary' : 'card', stroke: k === sel ? null : 'outline' }, T(t, 'label/badge', k === sel ? 'onPrimary' : 'ink'))));
const check = (on) => N('Checkbox', { Checked: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const sw = (on) => N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const KIND = { s: 'success', c: 'confirmed', p: 'pending', d: 'danger', n: 'neutral' };
// cell mini-language: '_' checkbox, '…' more, '!s:text' badge (s|c|p|d|n), '#text' link, '@INI|name|sub' person, '%icon:text' tag, '+1'/'+0' switch, '^icon|name|sub' icon+text, '*edit' action icons, '=ratio|text' meter, 'a|b' two lines
function cell(v, header) {
  if (v == null || v === '') return null; if (typeof v !== 'string') return v;
  if (header) return T(v, 'body/small', 'muted');
  if (v === '_') return check(false); if (v === '…') return I('more', 'muted', 18);
  if (v[0] === '!') return badge(KIND[v[1]], v.slice(3));
  if (v[0] === '#') return T(v.slice(1), 'label/badge', 'primary');
  if (v[0] === '@') { const [i, a, b] = v.slice(1).split('|'); return H({ gap: 10 }, avatar(i), b ? F({}, T(a, 'body/medium'), T(b, 'body/small', 'muted')) : T(a, 'body/medium')); }
  if (v[0] === '%') { const [i, t] = v.slice(1).split(':'); return H({ h: 24, p: [0, 8], gap: 6, r: 99, fill: 'primaryContainer' }, i ? I(i, 'primary', 14) : null, T(t, 'label/badge', 'onPrimaryContainer')); }
  if (v === '+1' || v === '+0') return sw(v === '+1');
  if (v[0] === '^') { const [i, a, b] = v.slice(1).split('|'); return H({ gap: 10 }, ibox(i, 30), b ? F({}, T(a, 'body/medium'), T(b, 'body/small', 'muted')) : T(a, 'body/medium')); }
  if (v[0] === '*') return H({ gap: 12 }, v.slice(1).split(',').map((i) => I(i, i === 'delete' ? 'danger' : 'primary', 18)));
  if (v[0] === '=') { const [r, t] = v.slice(1).split('|'); return F({ w: 'fill', gap: 3 }, T(t, 'body/small'), track(+r, 90)); }
  if (v.includes('|')) { const [a, b] = v.split('|'); return F({}, T(a, 'body/medium'), T(b, 'body/small', 'muted')); }
  return T(v, 'body/medium');
}
// cols: 'title:width' (width 'f' = fill); rows: arrays of cell strings
function table(cols, rows, o = {}) {
  const C = cols.map((c) => { const k = c.lastIndexOf(':'); return [c.slice(0, k), c.slice(k + 1)]; });
  const line = (vals, hdr, h) => bottomLine(H({ n: hdr ? 'table header' : 'table row', w: 'fill', h, p: [0, 14], gap: 10, fill: hdr ? 'background' : 'card' }, vals.map((v, k) => { const w = C[k][1]; const c = H({ n: 'cell', w: w === 'f' ? 'fill' : +w, gap: 6 }, cell(v, hdr)); c.clipsContent = true; return c; })));
  return F({ n: 'table', w: 'fill', fill: 'card', stroke: 'outline', r: 12, clip: true }, line(C.map((c) => c[0]), true, o.hh || 38), rows.map((r) => line(r, false, o.rh || 46)), o.foot ? pager(o.foot) : null);
}
const pager = (text) => H({ n: 'pagination', w: 'fill', p: [4, 14], justify: 'SPACE_BETWEEN' }, T(text, 'body/small', 'muted'), N('Pagination', { Page: 'first' }));
const track = (ratio, tw, color = 'prim:violet/450') => H({ n: 'track', w: tw, h: 6, r: 99, fill: 'skeleton' }, F({ n: 'value', w: Math.max(6, Math.round(tw * ratio)), h: 6, r: 99, fill: color }));
const meter = (name, ratio, value, nw = 120, tw = 180) => H({ w: 'fill', gap: 10, p: [4, 0] }, T(name, 'body/small', 'ink', { w: nw }), track(ratio, tw), T(value, 'label/badge'));
function barChart(vals, labels, w, h = 130) { const max = Math.max(...vals); return H({ n: 'bar chart', w: 'fill', gap: 4, align: 'MAX' }, vals.map((v, k) => F({ w: 'fill', gap: 6, align: 'CENTER' }, H({ w: 'fill', h: h, align: 'MAX' }, F({ n: 'bar', w: 'fill', h: Math.max(4, Math.round(h * v / max)), r: 2, fill: 'prim:violet/450' })), labels[k] ? T(labels[k], 'body/small', 'muted') : null))); }
function lineChart(vals, w, h, labels, ticks) {
  const max = Math.max(...ticks), min = Math.min(...ticks), f = figma.createFrame(); f.name = 'line chart'; f.resize(w, h + 22); f.fills = []; f.clipsContent = false;
  const x = (k) => 44 + k * (w - 52) / (vals.length - 1), y = (v) => h - (v - min) / (max - min) * (h - 8);
  for (const t of ticks) { const l = figma.createRectangle(); l.resize(w - 44, 1); l.x = 44; l.y = y(t); l.fills = paint('outline', 0.6); f.appendChild(l); const s = T(String(t), 'body/small', 'muted'); f.appendChild(s); s.x = 0; s.y = y(t) - 9; }
  const pts = vals.map((v, k) => x(k).toFixed(1) + ' ' + y(v).toFixed(1));
  const path = (d, fill) => { const v = figma.createVector(); v.vectorPaths = [{ windingRule: 'NONZERO', data: d }]; f.appendChild(v); v.x = 44; v.y = Math.min(...vals.map(y)); v.fills = fill ? paint('prim:violet/450') : []; if (fill) v.opacity = 0.16; v.strokes = fill ? [] : paint('prim:violet/450'); v.strokeWeight = 2; };
  path('M ' + pts.join(' L ') + ' L ' + x(vals.length - 1).toFixed(1) + ' ' + h + ' L ' + x(0).toFixed(1) + ' ' + h + ' Z', true); path('M ' + pts.join(' L '), false);
  labels.forEach((l, k) => { const s = T(l, 'body/small', 'muted'); f.appendChild(s); s.x = 44 + k * (w - 90) / (labels.length - 1); s.y = h + 6; });
  return f;
}
const DC = ['prim:violet/450', 'primary', 'successFg', 'pendingFg', 'danger', 'outline'];
// donut with legend: items [name, percent]
function donutBox(items, centre, sub, size = 130) {
  const f = figma.createFrame(); f.name = 'donut chart'; f.resize(size, size); f.fills = []; let a = -Math.PI / 2; const sum = items.reduce((m, p) => m + p[1], 0);
  items.forEach(([, v], k) => { const e = figma.createEllipse(); e.resize(size, size); const b = a + v / sum * Math.PI * 2; e.arcData = { startingAngle: a, endingAngle: b, innerRadius: 0.68 }; e.fills = paint(DC[k]); f.appendChild(e); a = b; });
  const t = T(centre, 'label/badge', 'ink', { align: 'CENTER', w: size }), s = T(sub, 'body/small', 'muted', { align: 'CENTER', w: size }); f.appendChild(t); f.appendChild(s); t.y = size / 2 - 16; s.y = size / 2 + 1;
  return H({ w: 'fill', gap: 12 }, f, F({ w: 'fill', gap: 6 }, items.map(([n, v], k) => H({ w: 'fill', gap: 6 }, F({ n: 'dot', w: 8, h: 8, r: 99, fill: DC[k] }), P(n, 'ink'), T(String(v).replace('.', ',') + '%', 'label/badge')))));
}
const kv = (k, v, p = 7) => bottomLine(H({ w: 'fill', justify: 'SPACE_BETWEEN', p: [p, 0], gap: 12 }, typeof k === 'string' ? T(k, 'body/medium', 'muted') : k, typeof v === 'string' ? (v[0] === '!' || v[0] === '#' || v[0] === '%' ? cell(v) : T(v, 'label/badge')) : v));
const kvs = (list, p) => F({ w: 'fill' }, list.map(([k, v]) => kv(k, v, p)));
const listRow = (lead, a, b, trail) => bottomLine(H({ w: 'fill', gap: 10, p: [7, 0] }, lead, F({ w: 'fill' }, P(a, 'ink', 'label/badge'), b ? P(b) : null), trail || null));
const inp = (label, value, sel, h) => F({ n: 'field', w: 'fill', gap: 4 }, label ? T(label, 'body/small', 'muted') : null, H({ w: 'fill', h: h || 36, p: h ? [8, 12] : [0, 12], r: 8, fill: 'card', stroke: 'outline', justify: 'SPACE_BETWEEN', align: h ? 'MIN' : 'CENTER' }, T(value, 'body/medium', 'ink', h ? { w: 'fill' } : {}), sel ? I('chevron-down', 'muted', 16) : null));
const frow = (label, value, sel, lw = 190) => H({ w: 'fill', gap: 12 }, T(label, 'body/medium', 'ink', { w: lw }), inp(null, value, sel));
const swRow = (on, a, b) => H({ w: 'fill', gap: 12 }, sw(on), F({ w: 'fill' }, P(a, 'ink', 'label/badge'), b ? P(b) : null));
const swLine = (on, a, b, icon) => bottomLine(H({ w: 'fill', gap: 10, p: [6, 0] }, icon ? ibox(icon, 30) : null, F({ w: 'fill' }, P(a, 'ink', 'body/medium'), b ? P(b) : null), sw(on)));
const radio = (on, a, b) => H({ w: 'fill', gap: 10, p: 8, r: 8, fill: on ? 'primaryContainer' : null }, F({ n: 'radio', w: 18, h: 18, r: 99, stroke: on ? 'primary' : 'outline', sw: on ? 5 : 2, fill: 'card' }), F({ w: 'fill' }, P(a, 'ink', 'label/badge'), b ? P(b) : null));
const ph = (w, h, label, icon = 'image') => F({ n: 'photo placeholder', w, h, r: 12, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 4 }, I(icon, 'muted', Math.min(28, h - 8)), label ? T(label, 'body/small', 'muted') : null);
const note = (text, fill = 'primaryContainer', color = 'onPrimaryContainer', icon = 'error') => H({ w: 'fill', gap: 8, p: [8, 12], r: 8, fill }, I(icon, color, 16), P(text, color));
const msg = (ini, name, time, text) => H({ w: 'fill', gap: 8, align: 'MIN' }, avatar(ini), F({ w: 'fill', gap: 4 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T(name, 'label/badge'), T(time, 'body/small', 'muted')), F({ w: 'fill', p: [8, 12], r: 12, fill: 'primaryContainer' }, P(text, 'ink'))));
const step = (state, a, b) => H({ w: 'fill', gap: 10, align: 'MIN', p: [3, 0] }, F({ n: 'step dot', w: 14, h: 14, r: 99, fill: state === 2 ? 'successFg' : state === 1 ? 'primary' : 'card', stroke: state ? null : 'outline', sw: 2 }), F({ w: 'fill' }, P(a, 'ink', 'label/badge'), b ? P(b) : null));
const actions = (...b) => H({ w: 'fill', gap: 10 }, b);
const right = (...b) => H({ w: 'fill', gap: 10, justify: 'MAX' }, b);
// ---- placement: own sections at x = 40000, grid of 6 per row; red notes below frames ----
const PITCH_X = 1520, PITCH_Y = 1180, PER = 6;
async function put(sectionName, start, list) {
  await Promise.all(PEND);
  let s = page.children.find((c) => c.type === 'SECTION' && c.name === sectionName);
  if (!s) { s = figma.createSection(); s.name = sectionName; page.appendChild(s); s.x = 40000; s.y = sectionName.startsWith('Home') ? 0 : 15000; s.resizeWithoutConstraints(PER * PITCH_X + 80, 1300); }
  const out = [];
  list.forEach(([id, f, red], i) => {
    const k = start + i, x = 80 + (k % PER) * PITCH_X, y = 80 + Math.floor(k / PER) * PITCH_Y;
    for (const c of s.children.slice()) if (c !== f && (c.name === f.name || c.name === 'note ' + id)) c.remove();
    s.appendChild(f); f.x = x; f.y = y;
    if (red) { const t = T(red, 'body/medium', 'danger', { w: 1440 }); t.name = 'note ' + id; s.appendChild(t); t.x = x; t.y = y + f.height + 16; }
    const body = f.findOne((n) => n.name === 'body'); const last = body && body.children[body.children.length - 1];
    out.push({ id, nodeId: f.id, over: last ? Math.round(last.y + last.height + 20 - body.height) : 0 });
  });
  await Promise.all(PEND);
  const h = s.children.reduce((m, c) => Math.max(m, c.y + c.height + 80), 1300);
  s.resizeWithoutConstraints(PER * PITCH_X + 80, h);
  return { section: s.id, out };
}
return { figma, page, F, H, T, P, N, I, COMP, paint, tint, badge, avatar, btn, prim, screen, head, back, card, row, col, ibox, kpis, filt, search, filters, utabs, ptabs, check, sw, cell, table, pager, track, meter, barChart, lineChart, donutBox, kv, kvs, listRow, inp, frow, swRow, swLine, radio, ph, note, msg, step, actions, right, bottomLine, put };
`;
const p0 = await figma.getNodeByIdAsync('32:1490');
const L = await new (Object.getPrototypeOf(async function(){}).constructor)('figma', SRC)(figma);

// ---- shared by batches 5 and 8 ----
const payFin = (id, title, crumbs, nav) => { const { screen, head, row, col, card, swRow, inp, H, btn, prim } = L;
  return screen(id, title, nav, crumbs, { h: 960, gap: 10 },
  head('Настройки платежей','Способы оплаты, сборы, выплаты и правила расчётов платформы'),
  row(col('fill',
    card({ w: 'fill', gap: 6 }, 'Способы оплаты', swRow(true,'Банковская карта','Visa, Mastercard'), swRow(true,'Kaspi QR','Оплата по QR-коду'), swRow(true,'Наличные исполнителю','Оплата после выполнения'), swRow(false,'Счёт для бизнеса','Для корпоративных клиентов')),
    card({ w: 'fill' }, 'Комиссии и сборы', inp('Комиссия платформы, %','12'), inp('Минимальный сбор, ₸','300'), inp('Комиссия за возврат, %','0')),
    card({ w: 'fill' }, 'Возвраты', inp('Срок подачи на возврат','14 дней после выполнения',true), swRow(true,'Автовозврат при отмене до назначения','Без участия оператора'))),
   col('fill',
    card({ w: 'fill' }, 'Выплаты партнёрам', inp('Периодичность выплат','Еженедельно',true), inp('День выплаты','Понедельник',true), inp('Минимальная сумма выплаты, ₸','10 000'), swRow(true,'Удерживать средства до закрытия спора','Выплата после решения')),
    card({ w: 'fill' }, 'Ограничения', inp('Максимальная сумма платежа, ₸','1 000 000'), inp('Лимит оплаты наличными, ₸','100 000')),
    card({ w: 'fill' }, 'Фискализация', swRow(true,'Отправлять чек клиенту','После успешной оплаты'), inp('Провайдер чеков','Не выбран',true)),
    H({ w: 'fill', gap: 10, justify: 'MAX' }, btn('Отмена'), prim('Сохранить изменения','check'))))); };

// ---- batches ----
if (BATCH === 1) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,filt,search,filters,utabs,table,check,sw,badge,cell,swRow,swLine,inp,ph,note,right,kvs,put} = L;
const H3 = 'Home Services (B)', CAT = 'Каталог';
const list = [], errs = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
// 048
const est = (cols, rows) => table(cols, rows, { rh: 34, hh: 32 });
S('CT-HS-048', () => screen('CT-HS-048','Заказы: оплата по заказу','Заказы и записи',['Заказы','Заказ Z-100526'], { h: 960 },
  head(H({ gap: 12 }, T('Заказ Z-100526','title/large'), badge('success','В работе')), null, btn('История','secondary','clock'), btn('Обновить'), prim('Сохранить')),
  utabs(['Обзор','Смета и доп. работы','Исполнитель','Фотоотчёт','Коммуникации','Статусы'], 1),
  row(col('fill',
      card({ d: 'H', w: 'fill', align: 'CENTER', gap: 16 }, null, ph(76,70), F({ w: 'fill', gap: 2 }, T('Установка смесителя','label/badge'), P('Z-100526'), P('12 мая 2026, 14:00 – 16:00'), P('Алматы, ул. Примерная, 45')), cell('@ЕС|Ерлан Тестов|+7 700 000 00 01'), I('phone','primary',20), I('chat','primary',20)),
      card({ w: 'fill' }, 'Смета работ', est(['№:30','Наименование работы:f','Кол-во:60','Цена, ₸:80','Сумма, ₸:80',':24'], [['1','Демонтаж старого смесителя','1','3 000','3 000','…'],['2','Установка нового смесителя','1','7 000','7 000','…'],['3','Подключение и проверка системы','1','2 000','2 000','…']]), btn('Добавить работу','secondary','plus'),
        T('Дополнительные работы и услуги','title/medium'), est([':30','Работа:f','Кол-во:60','Цена, ₸:80','Сумма, ₸:80',':24'], [[check(true),'Замена гибкой подводки (комплект)','1','4 500','4 500','…'],[check(true),'Герметизация соединений','1','1 500','1 500','…'],[check(false),'Выезд за пределы города','1','5 000','5 000','…']]), btn('Добавить доп. работу','secondary','plus'))),
    col(360,
      card({ w: 'fill', gap: 4 }, 'Итог по смете', kvs([['Основные работы','12 000 ₸'],['Дополнительные работы','6 000 ₸'],['Материалы (по чекам)','0 ₸']], 5), H({ w: 'fill', justify: 'SPACE_BETWEEN', p: 10, r: 8, fill: 'primaryContainer' }, T('Итого к оплате','label/badge'), T('18 000 ₸','title/medium'))),
      card({ w: 'fill' }, 'Статус сметы', badge('success','Согласована клиентом'), P('Согласовано: 12 мая 2026, 13:42'), filt('Изменить статус', 328)),
      card({ w: 'fill' }, 'Документы', H({ gap: 10 }, ibox('inbox'), F({}, T('Смета.pdf','body/medium'), T('256 КБ','body/small','muted'))), btn('Скачать смету','secondary','send'))))));
// 049
const svc = [['Чистка кондиционера','Климатическая техника','от 10 000 ₸','s:Опубликована','15.01.2025, 12:40'],['Ремонт стиральной машины','Бытовая техника','от 15 000 ₸','s:Опубликована','14.01.2025, 18:20'],['Установка смесителя','Сантехника','от 8 000 ₸','s:Опубликована','14.01.2025, 11:05'],['Замена розетки','Электрика','от 3 500 ₸','s:Опубликована','13.01.2025, 16:30'],['Покраска стен','Ремонт и отделка','от 2 000 ₸/м²','p:Черновик','12.01.2025, 10:15'],['Настройка телевизора','Электроника','от 5 000 ₸','s:Опубликована','11.01.2025, 14:50'],['Установка люстры','Электрика','от 6 000 ₸','s:Опубликована','11.01.2025, 09:20'],['Сборка мебели','Мебель','от 12 000 ₸','d:Скрыта','10.01.2025, 17:10']];
S('CT-HS-049', () => screen('CT-HS-049','Каталог: категории', CAT, ['Главная','Каталог услуг'], {},
  head('Каталог услуг', null, btn('Импорт / Экспорт','secondary','send'), prim('Добавить услугу','plus')),
  utabs(['Услуги','Категории','Подкатегории','Пакеты услуг'], 0),
  filters('Поиск по услугам…', filt('Все категории',260), filt('Все статусы',220), btn('Сбросить')),
  table([':20','Услуга:f','Категория:210','Цена:130','Статус:150','Дата обновления:150','Действия:90'], svc.map(([n,c,pr,s,d]) => ['_', H({ gap: 12 }, ph(36,32), T(n)), '%:'+c, pr, '!'+s, d, '*edit,copy,delete']), { foot: 'Найдено: 142 услуги' })),
  'Примечание: эталон ref-106 показывает вкладку «Услуги»; отдельного эталона вкладки «Категории» нет. Не реализовано: пакеты услуг, импорт/экспорт каталога.');
// 050
const sub = [['wrench','Сантехника','Ремонт, установка и замена сантехники','12','s:Активна','1','10.12.2026, 14:28'],['bolt','Электрика','Электромонтажные и ремонтные работы','10','s:Активна','2','10.12.2026, 14:20'],['wrench','Отделочные работы','Покраска, штукатурка, обои и др.','8','s:Активна','3','09.12.2026, 17:55'],['grid','Климатическая техника','Установка и обслуживание кондиционеров','6','s:Активна','4','09.12.2026, 16:10'],['inbox','Сборка мебели','Сборка и разборка мебели','7','s:Активна','5','08.12.2026, 19:40'],['lock','Мелкий ремонт','Бытовые ремонтные работы по дому','5','n:Неактивна','6','08.12.2026, 12:07']];
S('CT-HS-050', () => screen('CT-HS-050','Каталог: подкатегории', CAT, ['Каталог услуг','Категории','Бытовые услуги','Подкатегории'], {},
  head(F({ gap: 2 }, back('Подкатегории'), T('Категория: Бытовые услуги','body/small','muted')), null, filt('Бытовые услуги',220)),
  H({ w: 'fill', justify: 'SPACE_BETWEEN' }, L.ptabs(['Подкатегории (12)','Услуги (48)','Настройки категории'],0), prim('Добавить подкатегорию','plus')),
  filters(null, search('Поиск по подкатегориям…', 320), filt('Статус: Все',170), filt('Сортировка: По порядку',220)),
  table([':20','Название подкатегории:f','Услуг:80','Статус:140','Порядок:100','Дата обновления:160','Действия:80'], sub.map(([i,n,d,q,s,o,dt]) => ['_', '^'+i+'|'+n+'|'+d, q, '!'+s, o, dt, '*edit,delete']), { rh: 52, foot: 'Показано 1–6 из 12' })),
  'Не реализовано: подкатегории — категории в контракте control плоские (нет parentId).');
// 051 / 052
const catForm = (id, title, crumb) => screen(id, title, CAT, ['Каталог услуг','Категории', crumb], { h: 960 },
  back(crumb),
  row(col('fill', card({ w: 'fill' }, 'Основная информация', inp('Название категории *','Климатическая техника'), inp('Описание *','Установка, обслуживание и ремонт кондиционеров, обогревателей, вентиляции и другой климатической техники.',false,56), right(T('115 / 500','body/small','muted')),
        T('Иконка категории','body/small','muted'), H({ gap: 10 }, ['grid','inbox','list','home','shield','wrench'].map((i,k) => F({ w: 52, h: 44, r: 8, fill: 'primaryContainer', stroke: k ? null : 'primary', align: 'CENTER', justify: 'CENTER' }, I(i, k ? 'muted' : 'primary', 22)))),
        T('Параметры категории','title/medium'), swRow(true,'Активная категория','Отображается в каталоге и доступна для заказов'), swRow(false,'Показывать на главной','Выводить категорию на главной странице каталога')),
      H({ gap: 10 }, prim('Сохранить изменения','check'), btn('Отмена'))),
    col(400, card({ w: 'fill' }, 'Изображение категории', ph(368,170), btn('Заменить изображение','secondary','send'), P('PNG, JPG до 10 МБ (рекомендуемо 16:9)')),
      card({ w: 'fill' }, 'Дополнительные настройки', inp('Порядок в списке','1'), inp('Родительская категория','Бытовые услуги',true)))));
S('CT-HS-051', () => catForm('CT-HS-051','Каталог: создание категории','Создание категории'), 'Примечание: эталон ref-194 показывает только редактирование; форма создания повторяет его.');
S('CT-HS-052', () => catForm('CT-HS-052','Каталог: редактирование категории','Редактирование категории'));
// 054 / 055
const svcForm = (id, title, crumb, edit) => screen(id, title, CAT, ['Каталог услуг','Услуги', crumb], { h: 960 },
  back(crumb),
  row(col('fill', card({ w: 'fill', gap: 8 }, 'Основная информация', inp('Название услуги *','Установка кондиционера'),
        edit ? inp('Категория *','Климатическая техника › Кондиционеры',true) : row(inp('Категория *','Климатическая техника',true), inp('Подкатегория *','Установка и монтаж',true)),
        inp('Описание услуги','Профессиональная установка кондиционера с подключением, настройкой и проверкой работы оборудования.',false,56), right(T('100 / 500','body/small','muted')),
        edit ? null : T('Параметры услуги','title/medium'), row(inp('Цена, ₸ *', edit ? '29 900' : '39 000'), inp('Длительность *','2 ч 30 мин',true)),
        edit ? T('Параметры публикации','title/medium') : null, edit ? row(F({ w: 'fill', gap: 4 }, T('Статус публикации','body/small','muted'), H({ w: 'fill', h: 36, p: [0,12], r: 8, fill: 'successBg', justify: 'SPACE_BETWEEN' }, T('Опубликована','label/badge','successFg'), sw(true))), inp('Отображение','Для всех регионов',true)) : null,
        edit ? note('Услуга активна и отображается в каталоге для клиентов.') : null),
      edit ? H({ w: 'fill', justify: 'SPACE_BETWEEN' }, H({ gap: 10 }, prim('Сохранить изменения','check'), btn('Отменить изменения')), btn('Удалить услугу','destructive','delete')) : H({ gap: 10 }, prim('Сохранить','check'), btn('Отмена'))),
    col(390, card({ w: 'fill' }, 'Изображения услуги', ph(358,160), H({ gap: 8 }, [0,1,2].map(() => ph(82,56)), F({ w: 82, h: 56, r: 8, stroke: 'outline', align: 'CENTER', justify: 'CENTER' }, I('plus','primary',20))), P('PNG, JPG до 10 МБ, не более 5 изображений')),
      card({ w: 'fill', gap: 4 }, edit ? 'Дополнительно' : 'Дополнительные настройки', edit ? [[true,'Показывать в рекомендациях'],[true,'Разрешить онлайн-оплату'],[false,'Требуется выезд специалиста']].map(([on,t]) => H({ gap: 10, p: [4,0] }, check(on), T(t))) : [swLine(true,'Активная услуга',null,'calendar'), swLine(true,'Отображать на витрине',null,'star'), swLine(false,'Популярная услуга',null,'grid')]))));
S('CT-HS-054', () => svcForm('CT-HS-054','Каталог: создание услуги','Создание услуги', false));
S('CT-HS-055', () => svcForm('CT-HS-055','Каталог: редактирование услуги','Редактирование услуги', true), 'Примечание: ref-187 — искажённый вариант создания услуги (нечитаемый текст), макет построен по ref-175.');
// 057
S('CT-HS-057', () => screen('CT-HS-057','Каталог: управление изображениями', CAT, ['Каталог услуг','Услуги','Управление изображениями'], {},
  head('Управление изображениями услуг','Добавляйте, редактируйте и управляйте изображениями для услуг', btn('Массовая загрузка','secondary','send'), prim('Добавить изображения','plus')),
  card({ d: 'H', w: 'fill', align: 'CENTER', gap: 16, p: 12 }, null, F({ w: 320, gap: 4 }, inp('Услуга','Ремонт кондиционера',true)), ph(56,44), F({ w: 'fill' }, T('Ремонт кондиционера','label/badge'), T('Категория: Климатическая техника','body/small','muted')), badge('success','Активна'), btn('Перейти к услуге')),
  row(card({ w: 'fill' }, 'Изображения услуги (5)', H({ w: 'fill', gap: 10 }, F({ gap: 4 }, badge('confirmed','Главное'), ph(130,110)), [1,2,3,4].map(() => ph(126,138))), F({ w: 156, h: 130, r: 12, stroke: 'outline', align: 'CENTER', justify: 'CENTER', gap: 6 }, I('plus','primary',24), T('Добавить фото','label/badge'), T('JPG, PNG, WEBP до 10 МБ','body/small','muted'))),
    card({ w: 320 }, 'Параметры изображения', H({ gap: 12 }, ph(130,110), F({ gap: 6 }, cell('repair-ac-main.jpg|Название файла'), cell('1,8 МБ|Размер'), cell('1920 × 1080|Разрешение'))), swRow(true,'Главное изображение','Отображается в каталоге и карточке услуги'), btn('Заменить изображение','secondary','send'), btn('Удалить','destructive','delete')))),
  'Не реализовано: управление изображениями услуг — в control API есть изображения только для категорий и баннеров.');
const res = await put(H3, 0, list);
return { ...res, errs };
}
if (BATCH === 2) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,sw,badge,cell,swRow,swLine,inp,frow,ph,note,right,kv,kvs,listRow,step,lineChart,donutBox,put} = L;
const H3 = 'Home Services (B)', CAT = 'Каталог', FIN = 'Финансы';
const list = [], errs = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
const swL = (on, t) => H({ gap: 6 }, sw(on), T(t,'body/small'));
// 058
const pop = [['wrench','Ремонт сантехники','Сантехника','4,9 (2 846)','12 540',1,1,'Высокий'],['bolt','Электромонтажные работы','Электрика','4,8 (1 982)','9 731',1,1,'Высокий'],['grid','Установка кондиционера','Климат','4,8 (1 403)','8 290',1,0,'Высокий'],['wrench','Покраска стен','Ремонт','4,7 (1 219)','6 745',1,1,'Средний'],['grid','Укладка плитки','Ремонт','4,8 (987)','5 982',0,1,'Средний'],['home','Ремонт дверей','Мастер на час','4,7 (826)','4 391',1,0,'Средний'],['wrench','Устранение засоров','Сантехника','4,9 (764)','4 210',0,1,'Средний'],['inbox','Сборка мебели','Мастер на час','4,8 (1 107)','3 975',0,0,'Низкий']];
S('CT-HS-058', () => screen('CT-HS-058','Каталог: популярные и рекомендуемые', CAT, ['Каталог услуг','Управление','Популярные и рекомендуемые услуги'], {},
  head('Популярные и рекомендуемые услуги','Управляйте подборками услуг на главном экране клиентского приложения', btn('Предпросмотр в приложении','secondary','search'), prim('Добавить в подборку','plus')),
  utabs(['Все услуги (128)','Популярные (12)','Рекомендуемые (8)'],1),
  filters('Поиск услуги…', filt('Все категории',200), filt('Статус: Любой',160), filt('Популярные и рекомендуемые',260)),
  table([':20','Услуга:f','Категория:120','Рейтинг:110','Популярность:100','Популярная:80','Рекомендуемая:100','Приоритет:110','Порядок:60',':20'], pop.map(([i,n,c,r,v,a,b,pr],k) => ['_','^'+i+'|'+n,'%:'+c,'★ '+r,v,'+'+a,'+'+b,filt(pr,108),String(k+1),'…']), { rh: 46, foot: 'Показано 8 из 12 популярных услуг' })),
  'Примечание: в приложении есть признак «featured» услуги; рейтинг, популярность, приоритет и порядок перетаскиванием — Не реализовано.');
// 059
const cov = [['Ремонт сантехники','Сантехника','18 из 20',1,1,1],['Электромонтажные работы','Электрика','17 из 20',1,1,0],['Установка кондиционера','Климат','12 из 20',1,1,1],['Покраска стен','Ремонт','20 из 20',1,1,1],['Укладка плитки','Ремонт','15 из 20',1,0,1],['Ремонт дверей','Мастер на час','10 из 20',1,0,0],['Устранение засоров','Сантехника','19 из 20',1,1,1],['Сборка мебели','Мастер на час','14 из 20',1,1,0]];
S('CT-HS-059', () => screen('CT-HS-059','Каталог: доступность по городам', CAT, ['Каталог услуг','Управление','Доступность услуг по городам'], {},
  head('Доступность услуг по городам','Настройте, в каких городах отображаются услуги и заказы для клиентов', btn('Региональный охват','secondary','map-pin'), prim('Массовая настройка','plus')),
  utabs(['По услугам (128)','По городам (20)'],0),
  filters('Поиск услуги…', filt('Все категории',200), filt('Все города',180), filt('Статус: Любой',160)),
  table([':20','Услуга:f','Категория:120','Охват городов:110','Алматы:90','Астана:90','Шымкент:100','Ещё:80',':20'], cov.map(([n,c,v,a,b,d]) => ['_','^wrench|'+n,'%:'+c,v.replace(' городов',''),sw(a),sw(b),sw(d),v.startsWith('20')?'!s:Везде':'+ ещё','…']), { rh: 46, foot: 'Показано 8 из 128 услуг' })),
  'Не реализовано: матрица «услуга × город» — в приложении вкладка «Города» показывает только список городов со счётчиками.');
// 060
S('CT-HS-060', () => { const src = figma.currentPage.findOne((n) => n.type === 'FRAME' && n.name.startsWith('CT-HS-055 ·')); const c = src.clone(); c.name = 'CT-HS-060 · Каталог: атрибуты услуги'; return c; },
  'Примечание: эталоны ref-117/175 не содержат отдельного экрана атрибутов — повторяют форму услуги. В приложении атрибуты редактируются блоком в редакторе услуги (service_attributes.dart).');
// 062
const two = (l, v) => [l, v];
S('CT-HS-062', () => screen('CT-HS-062','Финансы: детали платежа', FIN, ['Финансы','Платежи и транзакции','Детали платежа'], {},
  back('Детали платежа'),
  row(col('fill',
     card({ w: 'fill' }, null, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, badge('success','Платеж успешно завершён'), T('12.12.2026, 14:28','body/small','muted')), T('₸ 24 000','headline/medium'), kvs([['Транзакция','#TR-9F4D2E'],['Тип операции','Оплата заказа'],['Метод оплаты','Kaspi Pay'],['Комиссия платформы','− ₸ 1 200 (5%)'],['Зачислено на баланс','₸ 22 800']],6)),
     card({ w: 'fill' }, 'История операции', step(2,'Платёж создан','12.12.2026, 14:28'), step(2,'Оплата подтверждена (Kaspi Pay)','12.12.2026, 14:28'), step(2,'Комиссия списана','12.12.2026, 14:28'), step(2,'Средства зачислены исполнителю','12.12.2026, 14:29'))),
   col('fill',
     card({ w: 'fill' }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Связанный заказ','title/medium'), btn('Открыть заказ')), T('Z-100546','label/badge','primary'), H({ w: 'fill', gap: 12 }, ph(56,44), F({ w: 'fill' }, T('Ремонт сантехники','label/badge'), T('Замена смесителя','body/small','muted')), F({ gap: 4 }, badge('success','Выполнен'), T('₸ 24 000','label/badge')))),
     card({ w: 'fill' }, 'Участники платежа', listRow(ibox('user'),'Клиент','Айбек Тестов', T('+7 700 000 00 01','body/small','primary')), listRow(ibox('grid'),'Исполнитель','ИП «Сервис Плюс»', T('+7 700 000 00 02','body/small','primary'))),
     card({ w: 'fill' }, 'Дополнительно', kvs([['ID в платёжной системе','KP-784592301'],['Валюта','KZT'],['Источник','Мобильное приложение (Client)'],['IP клиента','203.0.113.12']],6), H({ gap: 10 }, btn('Оформить возврат','secondary','clock'), prim('Скачать чек (PDF)','send')))))),
  'Не реализовано: отдельный экран — в приложении сведения о платеже открываются в диалоге; метод Kaspi Pay, чек PDF и IP клиента не поддерживаются.');
// 065
S('CT-HS-065', () => screen('CT-HS-065','Финансы: детали выплаты', FIN, ['Финансы','Выплаты партнёрам','Выплата №P-100487'], {},
  back('Выплата №P-100487'),
  card({ d: 'H', w: 'fill', align: 'CENTER', gap: 16 }, null, ibox('home',44), F({ w: 'fill', gap: 2 }, T('Сумма выплаты','body/small','muted'), H({ gap: 14 }, T('₸ 312 000','title/large'), badge('success','Выплачено')), T('Выплата партнёру за заказы: 01.12.2026 – 07.12.2026','body/small','muted')), btn('Скачать акт','secondary','send'), btn('Скачать выписку','secondary','send'), prim('Повторить выплату','clock')),
  row(col(480,
     card({ w: 'fill', gap: 4 }, 'Получатель', kvs([['Партнёр','#ТОО «Алматы Сервис»'],['БИН','000000000010'],['Расчётный счёт (IBAN)','KZ00 0000 0000 0000 0000'],['Банк','АО «Kaspi Bank»']],5)),
     card({ w: 'fill', gap: 2 }, 'Детали выплаты', kvs([['Период','01.12.2026 – 07.12.2026'],['Дата создания','07.12.2026, 10:24'],['Дата выплаты','07.12.2026, 14:36'],['Транзакция (банк)','TRX-DEMO-0001'],['Идентификатор в системе','P-100487'],['Способ выплаты','Банковский перевод'],['Инициатор','Система (автоматически)']],4))),
   col('fill',
     card({ w: 'fill', gap: 4 }, 'Структура выплаты', kvs([['Сумма по выполненным заказам','₸ 360 000'],['Комиссия платформы (12%)','− ₸ 43 200'],['Корректировки (возвраты, штрафы)','− ₸ 4 800']],5), H({ w: 'fill', justify: 'SPACE_BETWEEN', p: 10, r: 8, fill: 'primaryContainer' }, T('Итого к выплате','label/badge'), T('₸ 312 000','title/medium'))),
     card({ w: 'fill' }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Заказы в выплате (12)','title/medium'), T('Смотреть все →','label/badge','primary')), table(['№ заказа:100','Дата завершения:f','Сумма заказа:100','Комиссия:100','К выплате:90'], [['#Z-100529','07.12.2026, 12:18','₸ 40 000','− ₸ 4 800','₸ 35 200'],['#Z-100526','07.12.2026, 11:04','₸ 28 000','− ₸ 3 360','₸ 24 640'],['#Z-100521','06.12.2026, 18:27','₸ 60 000','− ₸ 7 200','₸ 52 800']], { rh: 40 }))))),
  'Не реализовано: отдельный экран выплаты, банковские реквизиты, акт/выписка и повтор перевода — в приложении есть только диалог начислений.');
const res = await put(H3, 8, list);
return { ...res, errs };
}
if (BATCH === 3) {
const {H,T,prim,btn,screen,head,card,row,filt,filters,table,kpis,lineChart,donutBox,put} = L;
const FIN = 'Финансы'; const list = [], errs = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
const po = [['P-000785','ИП «Мастер Сервис»|БИН 000000000001','%:Компания','₸ 2 400 000','Halyk Bank','12.12.2026, 10:24','12.12.2026, 14:31','s:Выплачено'],['P-000784','Толеуов Нуржан|ИИН 000000000002','%:Специалист','₸ 360 000','Kaspi Bank','12.12.2026, 09:58','—','c:В обработке'],['P-000783','ТОО «СанТех Плюс»|БИН 000000000003','%:Компания','₸ 1 800 000','Halyk Bank','11.12.2026, 18:12','11.12.2026, 19:05','s:Выплачено'],['P-000782','Сатпаева Алия|ИИН 000000000004','%:Специалист','₸ 240 000','Kaspi Bank','11.12.2026, 16:47','11.12.2026, 17:26','s:Выплачено'],['P-000781','ИП «Электрик 24/7»|БИН 000000000005','%:Компания','₸ 1 200 000','ForteBank','10.12.2026, 15:30','10.12.2026, 16:04','s:Выплачено'],['P-000780','Ибраев Ерлан|ИИН 000000000006','%:Специалист','₸ 480 000','Kaspi Bank','10.12.2026, 11:21','—','d:Отклонено'],['P-000779','ТОО «Дом Сервис»|БИН 000000000007','%:Компания','₸ 3 600 000','Halyk Bank','09.12.2026, 14:09','09.12.2026, 15:17','s:Выплачено']];
S('CT-HS-064', () => screen('CT-HS-064','Финансы: выплаты партнёрам', FIN, ['Финансы','Выплаты партнёрам'], {},
  head('Выплаты партнёрам','Перечисления средств партнёрам и сервисным компаниям', filt('01 дек. 2026 – 12 дек. 2026',250), prim('Создать выплату','plus')),
  kpis([['wallet','Всего выплат','₸ 18 420 000','↑ +12,6%'],['check','Выплачено','₸ 16 980 000','92,2%','success'],['clock','В обработке','₸ 840 000','4,6%'],['close','Отклонено','₸ 600 000','3,2%','danger']]),
  filters('Поиск: партнёр, ИИН/БИН, счёт…', filt('Все партнёры',180), filt('Все статусы',180), filt('Все периоды',180)),
  table([':20','№ выплаты:80','Получатель:f','Тип:100','Сумма:90','Банк:90','Дата создания:120','Дата выплаты:120','Статус:120',':20'], po.map(([n,who,t,s,b,d1,d2,st]) => ['_','#'+n,who,t,s,b,d1,d2,'!'+st,'…']), { rh: 46, foot: 'Показано 7 из 124 выплат' })),
  'Примечание: в приложении выплаты — начисления по партнёрам; банковские реквизиты и статус перевода — Не реализовано.');
const days = [['12.12.2026','426','₸ 1 268 000','₸ 139 000','₸ 189 000','₸ 24 000','₸ 1 079 000'],['11.12.2026','398','₸ 1 204 000','₸ 132 000','₸ 180 000','₸ 18 000','₸ 1 006 000'],['10.12.2026','447','₸ 1 356 000','₸ 149 000','₸ 203 000','₸ 31 000','₸ 1 122 000'],['09.12.2026','405','₸ 1 220 000','₸ 134 000','₸ 182 000','₸ 27 000','₸ 1 011 000'],['Итого за период','4 876','₸ 12 840 000','₸ 1 412 000','₸ 1 926 000','₸ 340 000','₸ 11 144 000']];
S('CT-HS-066', () => screen('CT-HS-066','Финансы: отчёты и экспорт', FIN, ['Финансы','Финансовые отчёты'], { h: 960 },
  head('Финансовые отчёты','Аналитика по платежам, комиссиям, возвратам и выплатам', btn('Запланированные отчёты','secondary','calendar'), btn('Экспорт','secondary','send')),
  filters(null, filt('Финансовый отчёт',220), filt('01.12.2026 — 12.12.2026',260), filt('Все города',200), filt('Все категории',220), prim('Сформировать','plus')),
  kpis([['wallet','Оборот заказов','₸ 12 840 000','↑ +16,8%'],['list','Доход платформы','₸ 1 926 000','↑ +18,4%'],['grid','Комиссии','₸ 1 412 000','↑ +17,9%'],['clock','Возвраты','₸ 340 000','− 9,7%','danger'],['home','Выплаты партнёрам','₸ 11 144 000','↑ +16,3%']]),
  row(card({ w: 'fill' }, 'Динамика оборота и дохода платформы', lineChart([700,900,860,1100,1050,1300,1250,1450,1400,1900,1700,2100], 620, 120, ['01.12','03.12','05.12','07.12','09.12','12.12'], [0,1000,2000,3000])), card({ w: 370 }, 'Структура дохода', donutBox([['Домашние услуги',56.8],['Красота и здоровье',18.7],['Ремонт и стройка',12.4],['Другие услуги',12.1]], '₸ 1,9 млн', 'доход', 120))),
  table(['Дата:f','Заказы:90','Оборот заказов:140','Комиссия:120','Доход платформы:140','Возвраты:100','Выплаты партнёрам:150'], days, { rh: 34, hh: 32 })),
  'Не реализовано: графики и запланированные отчёты — в приложении доступна только выгрузка строк в CSV.');
const res = await put('Home Services (B)', 13, list);
return { ...res, errs };
}
if (BATCH === 4) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,badge,inp,ph,note,kvs,listRow,step,msg,radio,lineChart,donutBox,meter,avatar,put} = L;
const H3 = 'Home Services (B)', SP = 'Споры и поддержка', REV = 'Отзывы';
const list = [], errs = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
const files = (names, w = 96) => H({ w: 'fill', gap: 8, align: 'MIN' }, names.map((n) => F({ gap: 2 }, ph(w,64), T(n,'body/small','muted'))));
// 068
S('CT-HS-068', () => {
  const orderCard = card({ w: 'fill', gap: 2 }, 'Заказ Z-100546', kvs([['Услуга','Ремонт сантехники'],['Стоимость','₸ 24 000'],['Дата выполнения','11.12.2026, 15:30']],4));
  const money = card({ w: 'fill', gap: 2 }, 'Финансовые данные', kvs([['Сумма заказа','₸ 24 000'],['Комиссия платформы (10%)','− ₸ 2 400'],['К выплате исполнителю','₸ 21 600'],['Статус удержания','%:Средства удержаны']],4));
  const sides = card({ w: 'fill', gap: 2 }, 'Стороны спора', listRow(ibox('user'),'Бекенов Айбек (Клиент)','+7 700 000 00 01', I('chat','primary',18)), listRow(ibox('grid'),'ИП «МастерДом» (Исполнитель)','Тулеуов Нуржан · +7 700 000 00 02', I('chat','primary',18)));
  const desc = card({ w: 'fill' }, 'Описание сторон', ptabs(['Позиция клиента','Позиция исполнителя'],0), P('После ремонта кран продолжает протекать. Прошу устранить проблему или вернуть оплату.','ink'));
  const top = card({ d: 'H', w: 'fill', align: 'CENTER', gap: 14 }, null, ibox('shield',40), F({ w: 'fill' }, T('Суть спора','label/badge'), P('Клиент утверждает, что услуга выполнена некачественно: после ремонта протекает кран.','ink')), badge('pending','На рассмотрении'));
  const evid = card({ w: 'fill' }, 'Доказательства (4)', files(['photo_01.jpg','photo_02.jpg','video_01.mp4 · 0:24','чек_за_услугу.pdf'], 150));
  const side = col(270, card({ w: 'fill' }, 'Действия', prim('Принять решение','check'), btn('Запросить данные','secondary','chat'), btn('Закрыть без решения','secondary','close')),
    card({ w: 'fill', gap: 6 }, 'Ход рассмотрения', step(2,'Спор создан','11.12.2026, 16:47 · причина и фото'), step(2,'Ответ исполнителя','11.12.2026, 17:20 · не согласен'), step(1,'На рассмотрении','Ожидается решение'), step(0,'Решение','—')));
  return screen('CT-HS-068','Споры: карточка спора', SP, ['Споры и поддержка','Споры','Спор #D-100284'], { h: 1000, gap: 10 },
    head('Спор #D-100284','По заказу Z-100546 · Создан 11.12.2026, 16:47', btn('Назначить ответственным','secondary','user')),
    row(col('fill', top, row(col('fill', orderCard, money), col('fill', sides, desc)), evid), side));
});
// 069
S('CT-HS-069', () => {
  const left = col('fill', utabs(['Доказательства','Обсуждение (5)','Решение','Аудит'],0),
      card({ w: 'fill' }, null, listRow(ibox('user'),'Доказательства клиента','Жануазакова Дина · 3 файла · 11.12.2026, 16:47'), files(['IMG_4821.jpg','IMG_4822.jpg','VIDEO_0007.mp4'],160), note('Комментарий клиента: остались протечки и трещины. Прошу вернуть оплату или устранить недостатки.')),
      card({ w: 'fill' }, null, listRow(ibox('grid'),'Доказательства исполнителя','Ибраев Ерлан · 2 файла · 11.12.2026, 19:05'), files(['IMG_5198.jpg','ACT_1234.pdf'],160), note('Комментарий исполнителя: работа выполнена согласно заказу. Протечка не связана с моими работами.')),
      card({ w: 'fill', gap: 2 }, 'История рассмотрения (аудит)', step(2,'Спор открыт клиентом','11.12.2026, 16:47'), step(2,'Исполнитель предоставил доказательства','11.12.2026, 19:05'), step(1,'На рассмотрении администратором','Текущий этап')));
  const right = col(360, card({ w: 'fill', gap: 2 }, 'Спор #DSP-100248', kvs([['Заказ','#Z-100536'],['Услуга','Ремонт ванной'],['Сумма заказа','₸ 120 000'],['Клиент','Жануазакова Дина'],['Исполнитель','Ибраев Ерлан'],['Открыт','11.12.2026, 16:47'],['Срок решения','до 14.12.2026, 18:00']],4)),
      card({ w: 'fill' }, 'Решение по спору', radio(true,'В пользу клиента (возврат)'), radio(false,'В пользу исполнителя (отклонить)'), radio(false,'Частично (компенсация)'), inp('Сумма возврата','₸ 120 000'), inp('Комментарий (обязательно)','Укажите обоснование решения…',false,56), F({ gap: 8 }, btn('Сохранить черновик'), prim('Принять решение'))));
  return screen('CT-HS-069','Споры: рассмотрение доказательств', SP, ['Споры и поддержка','Споры','Спор #DSP-100248','Рассмотрение доказательств'], { h: 1020, gap: 10 },
    head('Рассмотрение доказательств','Спор #DSP-100248 · Заказ Z-100536', badge('confirmed','На рассмотрении')), row(left, right));
}, 'Не реализовано: вкладки «Обсуждение»/«Аудит» и черновик решения — доказательства и решение открываются на одном экране спора.');
// 070
S('CT-HS-070', () => {
  const c1 = col('fill', card({ w: 'fill', gap: 2 }, 'Резюме дела', kvs([['Заказ','#Z-100529'],['Услуга','Установка кондиционера'],['Сумма заказа','₸ 38 000'],['Инициатор','Клиент (Айбек Н.)'],['Исполнитель','Кондиционер Сервис'],['Причина спора','Не выполнена часть работ']],6)),
      card({ w: 'fill', gap: 4 }, 'Ход рассмотрения', step(2,'Спор создан','12 дек 2026, 14:27'), step(2,'Предоставлены доказательства','12 дек 2026, 15:03'), step(1,'На рассмотрении','12 дек 2026, 15:20'), step(0,'Решение','—')));
  const c2 = col('fill', card({ w: 'fill' }, 'Описание спора', P('Мастер установил кондиционер, но не выполнил подключение к электросети и не настроил работу. Прошу вернуть часть оплаты.','ink')),
      card({ w: 'fill' }, 'Доказательства (5)', H({ gap: 8 }, [0,1,2,3].map(() => ph(70,64)))),
      card({ w: 'fill' }, 'Позиции сторон', msg('АН','Клиент — Айбек Н.','14:27','Работа выполнена не полностью. Прошу компенсацию.'), msg('КС','Исполнитель','15:03','Установка выполнена, подключение не входило в заказ. Готовы доработать со скидкой.')));
  const c3 = col(320, card({ w: 'fill' }, 'Решение по спору', radio(true,'Удовлетворить спор','В пользу клиента. Возврат или компенсация.'), radio(false,'Отклонить спор','В пользу исполнителя. Оснований нет.'), radio(false,'Частично удовлетворить','Компенсация части суммы.'), inp('Сумма компенсации','₸ 19 000'), inp('Комментарий к решению','Компенсировать 50% стоимости из-за неполного объёма работ.',false,64), note('Решение будет окончательным, стороны получат уведомление, спор перейдёт в статус «Решён».','pendingBg','pendingFg'), prim('Подтвердить решение','check'), btn('Сохранить как черновик','secondary','inbox')));
  return screen('CT-HS-070','Споры: принятие решения', SP, ['Споры и поддержка','Споры','Спор №D-2026-0458','Принятие решения'], { h: 940 },
    head(back('Принятие решения по спору №D-2026-0458', badge('pending','На рассмотрении')), null, T('Создан: 12 дек 2026, 14:27','body/small','muted')), row(c1, c2, c3));
});
// 071
const dh = [['D-100487','Z-100529','Айбек К.','CleanHome','Уборка квартиры','₸ 32 000','s:В пользу клиента','Администратор','14.12.2026 15:24'],['D-100486','Z-100527','Жанар Т.','MasterPro','Ремонт сантехники','₸ 48 000','s:В пользу партнёра','Модератор','14.12.2026 11:03'],['D-100485','Z-100522','Ерлан С.','AlmatyRemont','Сборка мебели','₸ 27 000','s:Частичное возмещение','Аналитик','13.12.2026 18:47'],['D-100483','Z-100518','Динара М.','ElectroService','Ремонт электрики','₸ 45 000','s:В пользу клиента','Администратор','13.12.2026 14:16'],['D-100482','Z-100515','Руслан Е.','ComfortHome','Установка кондиционера','₸ 120 000','s:В пользу партнёра','Модератор','12.12.2026 20:09'],['D-100479','Z-100511','Алия Н.','MasterHouse','Мелкий ремонт','₸ 18 000','s:Частичное возмещение','Администратор','12.12.2026 16:32'],['D-100477','Z-100506','Тимур Б.','CleanHome','Химчистка дивана','₸ 25 000','s:В пользу клиента','Аналитик','11.12.2026 19:44'],['D-100475','Z-100503','Айгерим К.','MasterPro','Ремонт кухни','₸ 95 000','s:В пользу партнёра','Модератор','11.12.2026 13:27']];
S('CT-HS-071', () => {
  const tbl = table(['№ спора:80','Заказ:70','Стороны:f','Услуга:160','Сумма:80','Решение:190','Решил:110','Дата решения:120',':20'], dh.map(([n,o,c,p,s,sum,d,by,dt]) => ['#'+n,o,'Клиент: '+c+'|Партнёр: '+p,s,sum,'!'+d,by,dt,'…']), { rh: 46, foot: 'Показано 1–8 из 1 127' });
  return screen('CT-HS-071','Споры: история разрешённых', SP, ['Споры и поддержка','История разрешённых споров'], {},
    head('История разрешённых споров'),
    ptabs(['Все споры 1 248','В работе 37','Разрешённые 1 127','Отклонённые 84'],2),
    filters('Поиск по № спора, заказу или участнику…', filt('01.11.2026 – 14.12.2026',220), filt('Все услуги',160), filt('Все решения',160), btn('Скачать','secondary','send')),
    kpis([['check-circle','Разрешено споров','1 127','↑ +12,6%'],['wallet','Возвраты клиентам','₸ 8 420 000'],['list','Удержано у партнёров','₸ 3 180 000'],['clock','Средний срок решения','1,8 дня']]),
    tbl);
});
// 073 / 075
const ticket = (id, title) => {
  const c1 = col(270, card({ w: 'fill', gap: 0 }, 'Обращение', kvs([['№ тикета','SUP-104827'],['Дата создания','14 дек. 2026, 11:24'],['Канал','Мобильное прил.'],['Категория','Проблема с заказом'],['Приоритет','!p:Средний'],['Статус','!c:В работе']],4)),
       card({ w: 'fill' }, 'Клиент', listRow(avatar('АС'),'Айгерим С.','ID: C-245980 · +7 700 000 00 01')), card({ w: 'fill' }, 'Ответственный', listRow(avatar('БД'),'Бекжан Д.','Поддержка · L2')),
       card({ w: 'fill', gap: 2 }, 'Связанные данные', kvs([['Заказ','#Z-100531'],['Услуга','Кондиционер']],4)));
  const c2 = card({ w: 'fill' }, 'Тема: Мастер не приехал на заказ', msg('АС','Айгерим С.','11:24','Здравствуйте! Мастер не приехал на согласованное время (сегодня, 10:00). Заказ Z-100531. Что делать?'), H({ gap: 8 }, ph(60,44), ph(60,44), ph(60,44,'+2')), msg('БД','Бекжан Д. · Поддержка','11:37','Здравствуйте, Айгерим! Проверяем информацию по вашему заказу.'), msg('АС','Айгерим С.','12:05','Спасибо, жду ответ.'), msg('БД','Бекжан Д. · Поддержка','12:26','Новое время прибытия мастера — сегодня в 14:00. Подходит ли вам?'), utabs(['Ответ клиенту','Внутренний комментарий'],0), inp(null,'Введите сообщение…',false,56), H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('0 / 2000','body/small','muted'), prim('Отправить','send')));
  const c3 = col(260, card({ w: 'fill' }, 'Быстрые действия', btn('Решить обращение','secondary','check'), btn('Ждём клиента','secondary','clock'), btn('Передать другому','secondary','user'), btn('Закрыть без решения','secondary','close')),
      card({ w: 'fill', gap: 2 }, 'Информация о заказе', kvs([['Услуга','Кондиционер'],['Статус','!c:Назначен'],['Дата','14 дек, 10:00'],['Специалист','Руслан К.']],4)),
      card({ w: 'fill' }, 'Примечания (внутренние)', P('Согласовано новое время: 14:00. — Бекжан Д., 12:26','ink')));
  return screen(id, title, SP, ['Споры и поддержка','Обращения в поддержку','Тикет #SUP-104827'], { h: 960 },
    head(back('Тикет #SUP-104827', badge('confirmed','В работе')), null, filt('Сменить статус',170), btn('Назначить','secondary','user'), btn('Создать задачу','secondary','check')), row(c1, c2, c3));
};
S('CT-HS-073', () => ticket('CT-HS-073','Поддержка: карточка обращения'), 'Не реализовано: вложения в чате, «Создать задачу» и внутренние примечания.');
S('CT-HS-075', () => ticket('CT-HS-075','Поддержка: назначение ответственного'), 'Примечание: ref-030 не показывает отдельного состояния назначения — это карточка тикета с кнопкой «Назначить» (API: /support-requests/{id}/assignment).');
// 074
const q = [['SUP-104872','Не прошла оплата заказа','Айбек С.','Заказы','d:Высокий','−1 ч 24 мин','c:В работе','А','14 дек, 18:27'],['SUP-104871','Возврат средств','Алина М.','Оплата','p:Средний','22 мин','p:Ждёт ответа','Б','14 дек, 17:52'],['SUP-104870','Изменить данные профиля','Ерлан Ж.','Профиль','n:Низкий','56 мин','n:В очереди','—','14 дек, 17:41'],['SUP-104869','Спор по качеству услуги','Диана К.','Споры','p:Средний','1 ч 12 мин','c:В работе','Д','14 дек, 16:58'],['SUP-104868','Не видно специалиста','Руслан А.','Заказы','n:Низкий','2 ч 08 мин','n:В очереди','—','14 дек, 16:47']];
S('CT-HS-074', () => {
  const r1 = row(card({ w: 'fill' }, 'Динамика обращений', lineChart([60,95,70,105,120,150,148], 340, 90, ['8 дек','10 дек','12 дек','14 дек'], [0,100,200])), card({ w: 300 }, 'По приоритету', donutBox([['Высокий',10.9],['Средний',37.5],['Низкий',51.6]], '128', 'в очереди', 100)), card({ w: 340, gap: 4 }, 'SLA по категориям', [['Заказы',0.978],['Оплата и возвраты',0.961],['Профиль и доступ',0.949],['Прочее',0.957]].map(([n,v]) => meter(n, v, (v*100).toFixed(1).replace('.',',')+'%', 110, 110))));
  const r2 = row(card({ w: 'fill', gap: 4 }, 'Нагрузка на операторов', [['Айгерим Н.',0.95,'28'],['Бауыржан К.',0.9,'24'],['Данияр С.',0.72,'18'],['Мадина Т.',0.65,'16']].map(([n,v,c]) => meter(n, v, c+' обращений', 110, 220))), card({ w: 500 }, 'Быстрые действия', H({ gap: 8 }, btn('Распределить','secondary','list'), btn('Назначить','secondary','user')), H({ gap: 8 }, btn('Изменить приоритет'), btn('Продлить SLA','secondary','clock'))));
  const tbl = table([':20','№ обращения:90','Тема:f','Клиент:80','Категория:80','Приоритет:90','SLA:80','Статус:120','Назн.:40','Создано:90',':20'], q.map(([n,t,c,cat,pr,sla,st,a,d]) => ['_','#'+n,t,c,'%:'+cat,'!'+pr,sla,'!'+st,a,d,'…']), { rh: 36, hh: 30 });
  return screen('CT-HS-074','Поддержка: SLA и показатели', SP, ['Споры и поддержка','Поддержка','Очередь и SLA'], { h: 1060, gap: 10 },
    head(back('Очередь поддержки и SLA'), null, filt('1 дек 2026 — 14 дек 2026',250)),
    ptabs(['Очередь','SLA и показатели','Распределение нагрузки','Настройки'],0),
    kpis([['phone','В очереди','128','−12%'],['list','В работе','74','−6%'],['clock','Ожидают ответа','36','−18%'],['error','Просрочено SLA','7','−53%'],['check-circle','SLA (в срок)','96,4%','+2,1 п.п.']]),
    r1, r2, tbl);
}, 'Не реализовано: распределение нагрузки, продление SLA, динамика и диаграммы — в приложении есть очередь и SLA-показатели (/control/support/sla).');
// 076
const rv = [['А','Отличный мастер, всё сделал быстро и качественно. Рекомендую!','Айгуль М.|Z-100472','Ремонт кондиционера|КлимаСервис','12 дек 2026','★★★★★ 5.0','s:Опубликован'],['Р','Работа сделана хорошо, но немного задержались по времени.','Руслан Т.|Z-100498','Покраска стен|МастерДом','11 дек 2026','★★★★ 4.0','s:Опубликован'],['С','Качество среднее, остались недочёты.','Сауле К.|Z-100503','Сантехнические работы|СантехПро','11 дек 2026','★★★ 3.0','p:На модерации'],['Д','Не рекомендую. Мастер не приехал в назначенное время.','Данияр А.|Z-100517','Электромонтаж|ЭлектроКом','10 дек 2026','★ 1.0','d:Скрыт'],['М','Всё супер! Чисто, аккуратно и в срок. Спасибо!','Мадина Н.|Z-100529','Генеральная уборка|Чистый Дом','9 дек 2026','★★★★★ 5.0','s:Опубликован']];
S('CT-HS-076', () => {
  const tbl = table([':20','Отзыв:f','Клиент:120','Услуга / Исполнитель:170','Дата:100','Оценка:110','Статус:130','Действия:60'], rv.map(([a,t,c,s,d,r,st]) => ['_', H({ gap: 8 }, avatar(a), T(t,'body/small','ink',{ w: 260 })), c, s, d, r, '!'+st, '*search']), { rh: 54, foot: 'Показано 5 из 1 248' });
  return screen('CT-HS-076','Отзывы: все отзывы', REV, ['Отзывы и рейтинги','Все отзывы'], {},
    head(H({ gap: 12 }, T('Все отзывы','title/large'), badge('confirmed','Всего: 1 248')), null, btn('Экспорт','secondary','send')),
    kpis([['star','Средний рейтинг','4,8','+0,1 за 30 дней'],['user','Всего отзывов','1 248'],['check','Положительные (88,4%)','1 103',null,'success'],['remove-circle','Нейтральные (7,8%)','97',null,'pending'],['close','Отрицательные (3,8%)','48',null,'danger']]),
    utabs(['Все отзывы 1 248','Опубликованы 1 103','На модерации 37','Скрыты 48'],0),
    filters(null, filt('Все услуги',150), filt('Все специалисты',190), filt('Оценка: Любая',150), filt('Все статусы',150), filt('Последние 30 дней',180), search('Поиск по тексту')),
    tbl);
});
const res = await put(H3, 15, list);
return { ...res, errs };
}
if (BATCH === 5) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,badge,inp,ph,note,kv,kvs,listRow,step,msg,radio,lineChart,donutBox,meter,avatar,check,sw,swRow,put} = L;
const H3 = 'Home Services (B)', REV = 'Отзывы', MK = 'Маркетинг';
const list = [], errs = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
const chipBtn = (t, icon, c = 'primary') => H({ h: 30, p: [0,8], gap: 4, r: 8, stroke: c, fill: 'card' }, I(icon, c, 14), T(t,'label/badge',c));
// 078
S('CT-HS-078', () => {
  const main = card({ w: 'fill' }, null, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, H({ gap: 10 }, avatar('АН'), F({}, T('Айбек Н.','label/badge'), T('Клиент · ID: C-104239','body/small','muted'))), T('★★★★★ 4.0 из 5','title/medium'), F({}, T('12 дек 2026, 11:24','body/small'), T('через приложение','body/small','muted'))),
    P('«Мастер приехал вовремя, сделал установку кондиционера аккуратно и быстро. Работой в целом доволен, но после себя немного не убрал мусор.»','ink','body/medium'),
    H({ gap: 8 }, ph(120,90), ph(120,90), ph(120,90), ph(70,90,'+2')),
    H({ w: 'fill', gap: 24, p: 10, r: 8, stroke: 'outline' }, L.cell('^wrench|Услуга|Установка кондиционера'), L.cell('^inbox|Заказ|Z-100529'), L.cell('^user|Специалист|Ерлан С.'), L.cell('^grid|Бизнес|Кондиционер Сервис')),
    T('Ответы 2','title/medium'), msg('КС','Ответ бизнеса · Кондиционер Сервис','12 дек, 14:03','Спасибо за отзыв! Извиняемся за неудобства с уборкой, обязательно обсудим это с мастером.'), msg('А','Ответ администратора','12 дек, 14:27','Отзыв принят, нарушений правил не выявлено.'));
  const side = col(300, card({ w: 'fill' }, 'Модерация отзыва', H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Статус','body/medium'), badge('success','Опубликован')), T('Действия модератора','label/badge'), btn('Редактировать отзыв','secondary','edit'), btn('Скрыть из доступа','secondary','block'), btn('Удалить отзыв','destructive','delete')),
    card({ w: 'fill', gap: 4 }, 'История модерации', step(1,'Опубликован','Система · 12 дек 2026, 11:24'), step(0,'Проверен','Администратор · 12 дек 2026, 14:27'), step(0,'Создан','Система · 12 дек 2026, 11:24')));
  return screen('CT-HS-078','Отзывы: карточка отзыва', REV, ['Отзывы','Все отзывы','Отзыв R-000872'], {},
    head(back('Отзыв R-000872', badge('confirmed','Опубликован'))), row(main, side));
}, 'Не реализовано: галерея фото отзыва, редактирование и удаление отзыва администратором; имя автора скрыто контрактом.');
// 079
const cp = [['C-000328','★ (1.0) «Мастер не пришёл и игнор…»|Z-100561','Алиев Д.|Клиент','Недостоверная информация','d:Высокий','12 дек, 10:41','c:Новая','Рассмотреть'],['C-000327','★★ (2.0) «Очень грубое отношение…»|Z-100548','Жумабекова А.|Клиент','Оскорбления и лексика','d:Высокий','11 дек, 22:17','p:В работе','Рассмотреть'],['C-000326','★ (1.0) «Работа выполнена плохо…»|Z-100536','Кенжетаев Р.|Клиент','Не соответствует реальности','p:Средний','11 дек, 18:05','p:В работе','Рассмотреть'],['C-000325','★★★ (3.0) «Отзыв оставлен по ошибке…»|Z-100529','Сагындык М.|Бизнес','Не относится к заказу','n:Низкий','10 дек, 16:47','s:Решена','Подробнее'],['C-000324','★ (1.0) «Мастер просил доп. оплату…»|Z-100522','Ибраева С.|Клиент','Вымогательство доп. оплаты','d:Высокий','10 дек, 11:28','n:Отклонена','Подробнее']];
S('CT-HS-079', () => {
  const tbl = table([':20','№ жалобы:80','Отзыв / Заказ:f','Заявитель:130','Причина жалобы:190','Приоритет:100','Дата:100','Статус:110','Действия:150'], cp.map(([n,r,w,why,pr,d,st,act]) => ['_','#'+n,r,w,why,'!'+pr,d,'!'+st,H({ gap: 8 }, I('search','primary',18), chipBtn(act,'chevron-right'))]), { rh: 56 });
  return screen('CT-HS-079','Отзывы: жалобы на отзывы', REV, ['Отзывы','Жалобы на отзывы'], {},
    head(H({ gap: 12 }, T('Жалобы на отзывы','title/large'), badge('confirmed','Всего: 28')), null, btn('Экспорт','secondary','send')),
    utabs(['Все 28','Новые 8','В работе 6','Решены 12','Отклонены 2'],0),
    filters(null, filt('Все причины',170), filt('Все приоритеты',180), filt('Все статусы',160), filt('Последние 30 дней',200), search('Поиск по отзыву, заявителю, заказу…')),
    tbl, L.pager('Показывать по: 10'));
}, 'Не реализовано: приоритет жалобы и экспорт (есть список жалоб и решение по ним: /control/review-complaints).');
// 080
S('CT-HS-080', () => {
  const k = kpis([['star','Общий рейтинг платформы','4,78 / 5','↑ +0,06'],['chat','Всего отзывов','48 392','↑ +14,7%'],['check','Положительных (4–5 ★)','45 872','94,8%','success'],['remove-circle','Нейтральных (3 ★)','1 596','3,3%','pending'],['close','Отрицательных (1–2 ★)','924','1,9%','danger']]);
  const r1 = row(card({ w: 390, gap: 4 }, 'Распределение оценок', [['5 ★',0.82,'82,4% · 39 867'],['4 ★',0.13,'12,4% · 6 005'],['3 ★',0.04,'3,3% · 1 596'],['2 ★',0.02,'0,9% · 436'],['1 ★',0.02,'1,0% · 488']].map(([n,v,t]) => meter(n,v,t,36,180))), card({ w: 'fill' }, 'Динамика среднего рейтинга и количества отзывов', lineChart([4.5,4.6,4.62,4.6,4.63,4.66,4.65,4.72,4.78], 620, 120, ['1 ноя','10 ноя','20 ноя','30 ноя','12 дек'], [4.0,4.4,4.8,5.0])));
  const r2 = row(card({ w: 'fill', gap: 2 }, 'Рейтинг исполнителей (топ-5)', [['1','Айдар С.|Электрик','★ 4,98 (326)'],['2','Руслан М.|Сантехник','★ 4,97 (288)'],['3','Диана К.|Клининг','★ 4,96 (241)'],['4','Нурбол Т.|Кондиционеры','★ 4,95 (219)'],['5','Алина Ж.|Уборка квартир','★ 4,94 (203)']].map(([n,w,r]) => listRow(avatar(n), w.split('|')[0], w.split('|')[1], T(r,'label/badge')))),
    card({ w: 420, gap: 2 }, 'Рейтинг по категориям услуг', table(['Категория:f','Рейтинг:70','Отзывы:60','Динамика:80'], [['Кондиционеры','★ 4,86','7 542','↑ +0,09'],['Электрика','★ 4,82','6 891','↑ +0,07'],['Сантехника','★ 4,80','6 443','↑ +0,05'],['Клининг','★ 4,77','9 308','↑ +0,06'],['Ремонт и отделка','★ 4,73','8 617','↑ +0,04'],['Прочие услуги','★ 4,69','9 591','↑ +0,03']], { rh: 34, hh: 30 })),
    card({ w: 310 }, 'Отзывы по результату заказа', donutBox([['Успешные',94.1],['С отменой',3.4],['Со спором',1.6],['Прочие',0.9]], '48 392', 'отзыва', 110)));
  return screen('CT-HS-080','Отзывы: аналитика рейтингов', REV, ['Отзывы','Аналитика рейтингов'], { h: 960 },
    head('Аналитика рейтингов', null, filt('Период: 1 ноя — 12 дек 2026',260), filt('Город: Алматы',170), filt('Категория: Все услуги',220)), k, r1, r2);
});
// 081
S('CT-HS-081', () => {
  const k = kpis([['send','Показы','1 248 390','↑ +23,4%'],['chevron-right','Переходы','57 920','↑ +18,7%'],['user','Новые заказы','12 846','↑ +26,1%'],['wallet','Использования промокодов','4 320','↑ +31,5%'],['list','Конверсия в заказ','22,2%','↑ +2,9 п.п.']]);
  const r1 = row(card({ w: 'fill' }, 'Динамика заказов из маркетинга', lineChart([380,460,520,480,610,690,640,700,620,720,700,840], 620, 120, ['13 ноя','22 ноя','1 дек','13 дек'], [0,200,400,600,800,1000])), card({ w: 370 }, 'Источники маркетинговых заказов', donutBox([['Баннеры Client',46.3],['Промокоды',33.6],['Кампании',14.8],['Прочие',5.3]], '12 846', 'заказов', 120)));
  const r2 = row(card({ w: 'fill' }, 'Эффективность баннеров', table(['Баннер:f','Показы:80','Переходы:80','Заказы:70','Конверсия:80'], [['Бытовой ремонт','420 310','18 764','4 258','22,7%'],['Уборка дома','298 540','13 112','2 841','21,7%'],['Сантехника','276 120','11 904','2 367','19,9%']], { rh: 40, hh: 30 })),
    card({ w: 'fill' }, 'Последние маркетинговые активности', table(['Дата и время:90','Тип:110','Название:f','Результат:120'], [['13 дек, 14:20','%:Кампания','Запуск: Ремонт и отделка','s:Активна'],['13 дек, 11:05','%:Промокод','HOME10 (−10%)','s:Активирован'],['12 дек, 18:30','%:Баннер','Уборка дома (Client)','s:Опубликован'],['12 дек, 10:12','%:Кампания','Продвижение сантехники','n:Завершена']].map(([a,b,c,d]) => [a,b,c,'!'+d]), { rh: 36, hh: 30 })));
  return screen('CT-HS-081','Маркетинг: панель', MK, ['Маркетинг','Панель маркетинга'], {}, head(H({ gap: 12 }, T('Маркетинговая панель','title/large'), badge('confirmed','Home Services')), null, filt('Период: Последние 30 дней',260)), k, r1, r2);
});
// 082
S('CT-HS-082', () => {
  const tbl = table([':20','Кампания:f','Тип:120','Статус:140','Период действия:150','Бюджет:90','Расход:80','Результат:140','Действия:90'], [['Ремонт без забот|Скидка на бытовой ремонт','Промоакция','s:Активна','15 дек – 31 дек 2026','1 500 000 ₸','820 000 ₸','4 210 переходов|287 заказов'],['Чистый дом|Клининг со скидкой 20%','Скидка','s:Активна','10 дек – 24 дек 2026','800 000 ₸','410 000 ₸','2 980 переходов|196 заказов'],['Подготовка к зиме|Сантехника и отопление','Баннер','c:Запланирована','20 дек – 10 янв 2027','1 000 000 ₸','0 ₸','—'],['Мастер рядом|Быстрый вызов мастера','Привлечение','s:Активна','1 дек – 31 дек 2026','700 000 ₸','520 000 ₸','3 560 переходов|241 заказ'],['Первый заказ|Скидка 15% новым клиентам','Промокод','n:Завершена','1 ноя – 30 ноя 2026','500 000 ₸','500 000 ₸','1 840 переходов|173 заказа']].map(([a,t,s,p,b,r,res]) => ['_','^send|'+a,'%:'+t,'!'+s,p,b,r,res,'*list,edit']), { rh: 52, foot: 'Записи 1–5 из 12' });
  return screen('CT-HS-082','Маркетинг: кампании', MK, ['Маркетинг','Кампании'], {}, head('Маркетинговые кампании','Управление акциями, баннерами, промоактивностями и рекламными кампаниями для Home Services.', prim('Создать кампанию','plus')),
    kpis([['send','Всего кампаний','12'],['check','Активные','5',null,'success'],['clock','Запланированные','2',null,'pending'],['block','Завершённые','5'],['list','Общий бюджет','5 000 000 ₸'],['wallet','Расход','2 840 000 ₸']]),
    ptabs(['Все кампании','Активные (5)','Запланированные (2)','Завершённые (5)'],0),
    filters('Поиск по названию кампании…', filt('Все типы',180), filt('Все статусы',180), filt('15 дек 2026 – 31 дек 2026',260), btn('Сбросить','secondary','clock')), tbl);
});
// 083
S('CT-HS-083', () => {
  const tbl = table(['Баннер:140','Название:f','Размещение:120','Сегмент:170','Период публикации:190','Статус:140','Действия:110'], [['Ремонт квартиры','Главный экран','Все клиенты','10 дек 2026 — 31 дек 2026','s:Активен'],['Скидка на первый заказ','Главный экран','Новые клиенты','01 дек 2026 — 31 дек 2026','s:Активен'],['Подготовка к зиме','Категории','Алматы','01 дек 2026 — 28 фев 2027','s:Активен'],['Клининг со скидкой','Главный экран','Все клиенты','15 дек 2026 — 15 янв 2027','p:Запланирован'],['Установка кондиционеров','Категории','Алматы','01 янв 2027 — 31 янв 2027','p:Запланирован'],['Дизайн и ремонт','Главный экран','Постоянные клиенты','01 ноя 2026 — 30 ноя 2026','n:В архиве']].map(([n,pl,seg,p,s]) => [ph(130,38), n, '%:'+pl, '%user:'+seg, p, '!'+s, '*edit,copy,inbox']), { rh: 52, foot: 'Показано 1–6 из 12' });
  return screen('CT-HS-083','Маркетинг: баннеры', MK, ['Маркетинг','Баннеры Client'], {}, head('Баннеры Client','Управление рекламными и информационными баннерами в приложении клиента', prim('Создать баннер','plus')),
    kpis([['image','Всего баннеров','12'],['check','Активных','8',null,'success'],['clock','Запланировано','2',null,'pending'],['inbox','В архиве','2']]),
    filters('Поиск по названию', filt('Все статусы',180), filt('Все зоны',180), filt('Все сегменты',180), filt('Период публикации',210)), tbl);
});
// 084
S('CT-HS-084', () => {
  const form = card({ w: 'fill', gap: 8 }, null, utabs(['Основная информация','Дополнительно'],0), inp('Заголовок * (30/60)','Бытовой ремонт со скидкой до 20%'), inp('Текст (47/120)','Закажите проверенного мастера для дома и квартиры',false,52), inp('Текст на кнопке (CTA) * (8/20)','Заказать'), inp('Ссылка *','zangar://services/home-repair'), T('Аудитория','body/small','muted'), H({ w: 'fill', gap: 4 }, radio(true,'Все клиенты'), radio(false,'Новые'), radio(false,'Постоянные'), radio(false,'Сегмент')), row(inp('Дата начала *','15 дек 2026, 00:00'), inp('Дата окончания *','31 дек 2026, 23:59')), swRow(true,'Активный баннер','Показывать баннер в приложении'), H({ w: 'fill', gap: 10, justify: 'MAX' }, btn('Отмена'), prim('Сохранить')));
  const banner = F({ w: 'fill', p: 24, gap: 12, r: 12, fill: 'prim:violet/450' }, T('Бытовой ремонт\nсо скидкой до 20%','title/large','prim:white/0'), T('Закажите проверенного мастера\nдля дома и квартиры','body/medium','prim:white/0'), H({ h: 32, p: [0,16], r: 8, fill: 'card' }, T('Заказать ›','label/badge','primary')));
  const prev = col(520, card({ w: 'fill' }, 'Предпросмотр баннера', ptabs(['Мобильный','Web'],0), banner, note('Требования к изображению: JPG, PNG, WebP · 1200×600 px (2:1) · до 5 МБ')));
  return screen('CT-HS-084','Маркетинг: создание баннера', MK, ['Маркетинг','Баннеры','Создание баннера'], { h: 960 }, back('Создание баннера'), row(form, prev));
});
const res = await put(H3, 24, list);
return { ...res, errs };
}
if (BATCH === 6) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,badge,inp,ph,note,kv,kvs,listRow,step,msg,radio,lineChart,barChart,donutBox,meter,avatar,check,sw,swRow,swLine,frow,pager,tint,paint,put} = L;
const H3 = 'Home Services (B)', REV = 'Отзывы', MK = 'Маркетинг', AN = 'Аналитика', FIN = 'Финансы';
const errs = [];
const mk = (arr) => (id, fn, red) => { try { arr.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
// 077 rebuild (table did not fit)
const fix = []; const SF = mk(fix);
const chipBtn = (t, icon, c = 'primary') => H({ h: 28, p: [0,6], gap: 3, r: 8, stroke: c, fill: 'card' }, I(icon, c, 14), T(t,'label/badge',c));
const md = [['АБ','Алия Б.','12 дек, 14:21','Кондиционер|Z-100529','★★★','Мастер опоздал на 40 минут и не убрал мусор.','d:Жалоба'],['ДТ','Данияр Т.','12 дек, 13:10','Сантехника|Z-100517','★★★★★','Быстро и качественно устранил проблему.','p:Фейк?'],['МК','Мадина К.','12 дек, 11:47','Уборка|Z-100514','★★','Качество уборки низкое, осталась пыль.','d:Лексика'],['ЕО','Ерлан О.','11 дек, 22:05','Электромонтаж|Z-100503','★★★★','Хорошо, но цена выше согласованной.','p:Жалоба'],['СА','Сауле А.','11 дек, 19:33','Двери|Z-100498','★','Работа выполнена частично.','d:Правила']];
SF('CT-HS-077', () => {
  const tbl = table([':20','Автор:130','Услуга:110','Отзыв:f','Причина:110','Действия:200'], md.map(([a,n,d,s,st,t,r]) => ['_', '@'+a+'|'+n+'|'+d, s, F({ w: 'fill' }, T(st,'body/medium','pendingFg'), P(t,'ink')), '!'+r, H({ gap: 4 }, chipBtn('Одобрить','check'), chipBtn('Скрыть','block'), I('close','danger',18), I('more','muted',18))]), { rh: 62 });
  return screen('CT-HS-077','Отзывы: модерация', REV, ['Отзывы','Модерация отзывов'], {},
    head(H({ gap: 12 }, back('Модерация отзывов'), badge('confirmed','На проверке (128)')), null, btn('Экспорт','secondary','send')),
    utabs(['На проверке 128','Жалобы 24','Одобренные','Скрытые','Отклонённые'],0),
    filters(null, filt('Все причины',190), filt('Оценка: Любая',160), filt('Все услуги',190), filt('Бизнес / специалист',200), search('Поиск по тексту, заказу, клиенту')),
    H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Найдено: 128 отзывов','body/small','muted'), T('Сначала новые ⌄','body/small','muted')),
    tbl, H({ gap: 10 }, check(false), T('Выбрано: 0','body/small','muted'), btn('Одобрить','secondary','check'), btn('Скрыть'), btn('Отклонить','secondary','close')));
}, 'Не реализовано: причины проверки («фейк», «лексика») и массовые действия.');
const r1 = await put(H3, 23, fix);
const list = []; const S = mk(list);
// 063
S('CT-HS-063', () => payFin('CT-HS-063','Финансы: возвраты', ['Финансы','Возвраты'], FIN), 'Примечание: ref-029 показывает настройки платежей — отдельного эталона списка возвратов нет. В приложении возврат оформляется из платежа (/control/finance/payments/{id}/refund); редактирование настроек — Не реализовано.');
// 085
const pc = [['WELCOME10','Первый заказ','%:% Скидка на заказ','10%','1 на пользователя','1 дек – 31 дек 2026','s:Активный'],['HS5000','Скидка на услуги','%:₸ Фиксированная','5 000 ₸','500 использований','1 дек – 15 янв 2027','s:Активный'],['CLEAN15','Уборка дома','%:% Скидка на заказ','15%','1 на пользователя','5 дек – 31 дек 2026','s:Активный'],['REPAIR10','Ремонт и монтаж','%:% Скидка на заказ','10%','1 на пользователя','1 янв – 31 янв 2027','c:Запланирован'],['NEWUSER','Для новых клиентов','%:% Скидка на заказ','20%','1 на пользователя','1 дек – 31 мар 2027','s:Активный'],['ZANGAR500','Привет от ZANGAR','%:₸ Фиксированная','500 ₸','1 000 использований','1 дек – 31 дек 2026','s:Активный'],['SPRING10','Весенняя акция','%:% Скидка на заказ','10%','5 000 использований','1 мар – 31 мар 2027','n:Завершён'],['BLACKFRIDAY','Чёрная пятница','%:% Скидка на заказ','25%','10 000 использований','20 ноя – 30 ноя 2026','n:Завершён']];
S('CT-HS-085', () => screen('CT-HS-085','Маркетинг: промокоды', MK, ['Маркетинг','Промокоды'], {},
  head('Промокоды', null, prim('Создать промокод','plus')),
  ptabs(['Все (24)','Активные (16)','Запланированные (3)','Завершённые (4)','Отключённые (1)'],0),
  filters('Введите код или название', filt('Все типы',180), filt('Все статусы',180), filt('Любой период',200), btn('Сбросить','secondary','clock')),
  table([':20','Код промокода:110','Название:f','Тип скидки:170','Значение:80','Лимит:160','Период действия:170','Статус:130','Действия:80'], pc.map(([c,n,t,v,l,p,s]) => ['_','%:'+c,n,t,v,l,p,'!'+s,'*edit,copy']), { rh: 44, foot: 'Показано 8 из 24' })));
// 086
S('CT-HS-086', () => {
  const form = card({ w: 'fill', gap: 10 }, null, inp('Код промокода * (7/20)','HOME10'), T('Буквы и цифры без пробелов','body/small','muted'), T('Тип скидки *','body/small','muted'), H({ w: 'fill', gap: 8 }, radio(true,'Процентная скидка'), radio(false,'Фиксированная скидка')), inp('Размер скидки, % *','10'), inp('Минимальная сумма заказа, ₸','10 000'), row(inp('Лимит использований','1 000'), H({ gap: 8 }, check(false), T('Без ограничений','body/medium'))), row(inp('Начало *','15 дек 2026, 00:00'), inp('Окончание *','31 дек 2026, 23:59')), inp('Применимые услуги *','Бытовой ремонт ×   Сантехника ×   Электрика ×',true), swRow(true,'Активность','Промокод активен и доступен для использования'), H({ gap: 10 }, prim('Сохранить','check'), btn('Отмена')));
  const prev = col(340, card({ w: 'fill' }, 'Предпросмотр', F({ w: 'fill', p: 16, gap: 6, r: 12, fill: 'primaryContainer' }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('HOME10','title/large'), T('−10%','title/medium','primary')), T('Скидка 10% на услуги','body/medium'), T('от 10 000 ₸','body/small','muted')), T('Параметры промокода','label/badge'), kvs([['Тип скидки','Процентная (10%)'],['Мин. сумма заказа','10 000 ₸'],['Лимит использований','1 000'],['Период действия','15 дек — 31 дек 2026'],['Услуги','3 категории']],6), badge('success','Активен')));
  return screen('CT-HS-086','Маркетинг: создание промокода', MK, ['Маркетинг','Промокоды','Создание промокода'], { h: 940 }, head('Создание промокода'), row(form, prev));
});
// 089
const bars = (rows) => rows.map(([n,v,t]) => meter(n,v,t,100,90));
S('CT-HS-089', () => {
  const r1b = row(card({ w: 'fill' }, 'Динамика заказов', lineChart([300,420,380,520,610,560,700,842,640,690,720,760], 560, 100, ['15 ноя','24 ноя','3 дек','15 дек'], [0,500,1000])), card({ w: 340 }, 'Распределение по статусам', donutBox([['Выполнено',81.6],['В работе',9.9],['Отменено',8.5]], '12 846', 'заказов', 100)), card({ w: 210 }, 'Отмены заказов', T('8,5%','headline/medium'), T('1 091 из 12 846','body/small','muted')));
  const r2 = row(card({ w: 'fill' }, 'Выручка по заказам', T('₸ 124 860 000','title/medium'), barChart([40,55,48,62,70,58,75,80,66,90,84,95], ['15.11','','','25.11','','','5.12','','','10.12','','15.12'], 320, 90)), card({ w: 400, gap: 4 }, 'Заказы по категориям услуг', bars([['Бытовой ремонт',0.9,'4 328'],['Сантехника',0.57,'2 756'],['Электрика',0.45,'2 148'],['Клининг',0.31,'1 476'],['Прочие',0.23,'1 099']])), card({ w: 350, gap: 4 }, 'Заказы по городам', bars([['Алматы',0.9,'7 864'],['Астана',0.25,'2 147'],['Шымкент',0.14,'1 098'],['Караганда',0.07,'587'],['Другие',0.13,'1 150']])));
  const tbl = table(['№ заказа:90','Дата и время:140','Услуга:f','Клиент:110','Специалист:110','Сумма:80','Статус:130'], [['#Z-100982','15 дек 2026, 14:27','Ремонт розетки','Айдос К.','Ерлан С.','₸ 8 000','!s:Выполнен'],['#Z-100981','15 дек 2026, 13:05','Установка смесителя','Алия Т.','Руслан М.','₸ 15 000','!s:Выполнен'],['#Z-100980','15 дек 2026, 12:36','Диагностика электрики','Марат Б.','Данияр К.','₸ 12 000','!c:В работе']], { rh: 30, hh: 28 });
  return screen('CT-HS-089','Аналитика: заказы', AN, ['Аналитика','Аналитика заказов'], { h: 1020, gap: 10 },
    head('Аналитика заказов','Динамика, статусы и ключевые показатели заказов Home Services', filt('15 ноя — 15 дек 2026',220), filt('Все города',140), filt('Все услуги',140), btn('Экспорт','secondary','send')),
    kpis([['list','Всего заказов','12 846','↑ +14,2%'],['check','Выполнено','10 487','↑ +16,8%','success'],['clock','В работе','1 268','↑ +5,1%'],['close','Отменено','1 091','↑ +8,7%','danger'],['wallet','Выручка (GMV)','₸ 124 860 000','↑ +18,4%']]), r1b, r2, tbl);
}, 'Не реализовано: выбор периода, сравнение с прошлым периодом и выручка по дням — вкладка считает агрегаты по последним загруженным заказам; экспорт — во вкладке «Отчёты».');
// 090
S('CT-HS-090', () => {
  const r1b = row(card({ w: 'fill' }, 'Динамика клиентов', lineChart([289,292,295,294,299,301,303,306,308,310,311,312], 620, 120, ['15 ноя','27 ноя','6 дек','15 дек'], [260,290,320,340])), card({ w: 420 }, 'Активность клиентов', barChart([14,18,16,22,20,24,23,27,25,28,30,33], ['15.11','','','23.11','','','1.12','','','9.12','','15.12'], 380, 110)));
  const r2 = row(card({ w: 'fill' }, 'Сегментация клиентов', donutBox([['Частные клиенты',78.2],['Постоянные (3+ заказа)',14.6],['Новые (1 заказ)',5.8],['Неактивные (90+ дней)',1.4]], '312 480', 'клиентов', 110)), card({ w: 360 }, 'Удержание клиентов', T('67,4%','headline/medium'), lineChart([58,60,61,63,64,66,67], 300, 70, ['15 ноя','30 ноя','15 дек'], [50,65,80])), card({ w: 380, gap: 2 }, 'Ключевые показатели', kvs([['Среднее число заказов на клиента','3,4'],['Средний интервал между заказами','18,6 дня'],['Доля активных клиентов (30 дней)','46,8%'],['Повторные клиенты','210 420']],8)));
  return screen('CT-HS-090','Аналитика: клиенты', AN, ['Аналитика','Клиенты'], {},
    head('Аналитика клиентов', null, btn('Экспорт отчёта','secondary','send')),
    filters(null, ptabs(['Сегодня','Неделя','Месяц','Квартал','Год'],2), filt('15 ноя 2026 — 15 дек 2026',260)),
    kpis([['user','Всего клиентов','312 480','+12,4% к прошлому месяцу'],['plus','Новые клиенты','28 940','+18,7%'],['user','Активные клиенты','146 320','+9,8%'],['clock','Повторные заказы','67,4%','+4,6 п.п.'],['close','Отток клиентов','5,2%','−1,3 п.п.']]), r1b, r2);
}, 'Не реализовано: динамика, отток, сегментация и экспорт — вкладка показывает агрегаты по загруженному списку клиентов; удержание — вкладка «Конверсия и удержание».');
// 091
S('CT-HS-091', () => {
  const r1b = row(card({ w: 'fill' }, 'Динамика количества компаний', lineChart([3980,4070,4150,4200,4280,4350,4430,4500,4600,4700,4800,4892], 720, 110, ['15 дек','21 дек','27 дек','31 дек'], [3800,4400,5000])), card({ w: 380 }, 'Компании по статусу', donutBox([['Активные',92.3],['На модерации',3.6],['Заблокированные',2.1],['Неактивные',2.0]], '4 892', 'компании', 110)));
  const r2 = row(card({ w: 'fill' }, 'Выручка компаний', T('₸ 126 430 000','title/medium'), barChart([30,34,40,38,45,52,50,60,70], ['15','','19','','23','','27','','31'], 300, 60)), card({ w: 'fill' }, 'Заказы от компаний', T('78 420','title/medium'), barChart([28,36,33,40,44,50,48,61,66], ['15','','19','','23','','27','','31'], 300, 60)), card({ w: 420, gap: 4 }, 'Компании по размеру', [['Малый (1–5 спец.)',0.58,'58,4%'],['Средний (6–20)',0.29,'28,7%'],['Крупный (21+)',0.13,'12,9%']].map(([n,v,t]) => meter(n,v,t,130,160))));
  const tbl = table(['Сегмент:f','Компаний:90','Доля:70','Заказы:80','Выручка:120','Ср. чек:90','Динамика:100'], [['Клининговые сервисы','1 240','25,4%','20 345','₸ 36 480 000','₸ 1 793','↑ +14,2%'],['Ремонт и строительство','982','20,1%','16 902','₸ 28 760 000','₸ 1 702','↑ +16,8%'],['Бытовые услуги','876','17,9%','14 205','₸ 21 340 000','₸ 1 503','↑ +11,6%'],['Прочие услуги','1 140','23,3%','16 406','₸ 20 890 000','₸ 1 273','↑ +10,5%']], { rh: 30, hh: 28 });
  return screen('CT-HS-091','Аналитика: бизнес', AN, ['Аналитика','Компании'], { h: 1000, gap: 10 },
    head('Аналитика компаний','Ключевые показатели компаний на платформе ZANGAR', filt('15 дек 2026 — 31 дек 2026',250), btn('Экспорт отчёта','secondary','send')),
    kpis([['grid','Всего компаний','4 892','↑ +12,4%'],['check','Активные компании','4 512','↑ +13,8%','success'],['plus','Новые компании','586','↑ +21,6%'],['wallet','Выручка компаний','₸ 126 430 000','↑ +18,9%']]), r1b, r2, tbl);
}, 'Не реализовано: динамика, выручка по компаниям и сегменты — вкладка считает компании, покрытие услугами, города и долю заказов.');
const res = await put(H3, 31, list.slice(0, 3));
await put(H3, 35, list.slice(3));
return { fix: r1.out, ...res, errs, strays: p0.children.filter((c) => c.type !== 'SECTION').length };
}
if (BATCH === 7) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,badge,inp,ph,note,kv,kvs,listRow,step,radio,lineChart,barChart,donutBox,meter,avatar,check,sw,swRow,pager,put} = L;
const H3 = 'Home Services (B)', MK = 'Маркетинг', AN = 'Аналитика', GEO = 'География';
const errs = [];
const mk = (arr) => (id, fn, red) => { try { arr.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
const fix = []; const SF = mk(fix);
const ml = [['Скидка на уборку дома|−10% на первую уборку','%:Push','Клиенты 54 320','15 дек','!s:Завершена','Дост. 53 781|Откр. 24 916'],['Новогодние акции|Скидки до 20%','%:Email','Все 128 450','12 дек','!s:Завершена','—'],['Напоминание о заказе|Подтвердите запись','%:Push','С заказами 8 940','10 дек','!s:Завершена','Дост. 8 912|Откр. 6 437'],['Новые услуги|Химчистка мебели','%:Push','Алматы 32 160','8 дек','!c:В процессе','Дост. 28 430|Откр. 11 726'],['Подтверждение регистрации|Код и советы','%:SMS','Новые 4 980','—','!n:Черновик','—']];
SF('CT-HS-087', () => {
  const left = col('fill', kpis([['send','Отправлено','128 450','+12,4%'],['check','Доставлено','126 980','98,9%'],['chat','Открыто','56 320','44,1%']]), filters('Поиск по названию кампании', filt('Все каналы',130), filt('Все статусы',130)),
    table(['Название кампании:f','Канал:70','Аудитория:110','Отправка:60','Статус:120','Результаты:100'], ml, { rh: 52, foot: 'Строки 1–5 из 23' }));
  const right = col(320, card({ w: 'fill' }, 'Создание рассылки', T('Канал','body/small','muted'), ptabs(['Push','Email','SMS'],0), inp('Название кампании *','Акция на клининг'), inp('Сообщение * (66/160)','Скидка 10% на клининг квартиры! Заказывайте в ZANGAR до 31 декабря.',false,72), inp('Аудитория','Клиенты Алматы (32 160)',true), row(inp('Дата','16 дек 2026'), inp('Время','10:00')), swRow(false,'A/B-тест','Варианты сообщения'), prim('Запланировать рассылку','send')));
  return screen('CT-HS-087','Маркетинг: уведомления и рассылки', MK, ['Маркетинг','Рассылки','Push-уведомления и рассылки'], { h: 940 },
    head('Push-уведомления и рассылки', null, prim('Создать рассылку','plus')), ptabs(['Рассылки','Шаблоны','Аудитории','Статистика'],0), row(left, right));
}, 'Не реализовано: доставка по Email и SMS (в списке каналов есть, отправки нет) и шаблоны; рассылки строятся из кампаний (/control/marketing/mailings).');
const r1 = await put(H3, 34, fix);
const list = []; const S = mk(list);
// 092
S('CT-HS-092', () => {
  const r1b = row(card({ w: 'fill' }, 'Выполненные заказы', T('24 916','title/medium'), lineChart([1600,2000,1800,2100,2600,2400,3100,3000,3700,4200], 320, 90, ['15 дек','23 дек','31 дек'], [0,2000,5000])), card({ w: 'fill' }, 'Выручка специалистов', T('₸ 287 540 300','title/medium'), barChart([12,14,18,15,22,20,24,26,30,34,36], ['15','','19','','23','','27','','','','31'], 300, 90)), card({ w: 340 }, 'Загрузка специалистов', donutBox([['Заняты заказами',76],['Свободны',18],['Неактивны',6]], '76%', 'занятость', 100)));
  const sp = [['1','БА','Бекболат А.|ID 10456','%:Сантехника','Комфорт Сервис','312','₸ 4 980 000','=0.92|92%'],['2','ЕТ','Ерлан Т.|ID 10783','%:Электрика','Алматы Мастер','298','₸ 4 760 000','=0.88|88%'],['3','РМ','Руслан М.|ID 10921','%:Климат','ТехноКлимат','276','₸ 4 420 000','=0.86|86%'],['4','НК','Нурлан К.|ID 10397','%:Ремонт','ДомРемонт','262','₸ 4 180 000','=0.81|81%'],['5','АС','Айбек С.|ID 10654','%:Мебель','Мебель PRO','248','₸ 3 950 000','=0.78|78%']];
  return screen('CT-HS-092','Аналитика: специалисты', AN, ['Аналитика','Специалисты'], { h: 1020, gap: 10 },
    head('Аналитика специалистов', null, btn('Экспорт','secondary','send')),
    filters(null, filt('Алматы',140), filt('15 дек 2026 — 31 дек 2026',240), filt('Все категории услуг',200), filt('Все компании',170), filt('Все статусы',150)),
    kpis([['user','Активные специалисты','3 428','↑ +4,8%'],['check','Выполненные заказы','24 916','↑ +12,6%'],['wallet','Выручка специалистов','₸ 287 540 300','↑ +14,1%'],['clock','Средняя занятость','76%','+6 п.п.'],['list','Заказов на специалиста','7,3','↑ +11,5%']]), r1b,
    ptabs(['Рейтинг специалистов','Динамика по категориям','Распределение по загрузке','Топ по выручке'],0),
    table(['№:20','Специалист:f','Категория услуг:120','Компания:140','Заказы:80','Выручка:110','Загрузка:160'], sp.map(([n,a,w,c,co,o,s,m]) => [n,'@'+a+'|'+w,c,co,o,s,m]), { rh: 40, hh: 28 }));
}, 'Не реализовано: выручка, загрузка, рейтинг по заказам и фильтры — вкладка считает итоги, привязку, проверку и разбивку по компаниям.');
// 093
S('CT-HS-093', () => {
  const r1b = row(card({ w: 'fill', gap: 6 }, 'Топ услуг по количеству заказов', [['Уборка квартиры',0.95,'8 940'],['Сантехника',0.71,'6 720'],['Электромонтаж',0.58,'5 430'],['Сборка мебели',0.52,'4 860'],['Бытовая техника',0.45,'4 210']].map(([n,v,t]) => meter(n,v,t,120,120))), card({ w: 340 }, 'Спрос по категориям', donutBox([['Уборка и клининг',28.6],['Ремонт и монтаж',21.4],['Сантехника',14.2],['Электрика',10.9],['Сборка мебели',8.5],['Прочие',16.4]], '56 980', 'заказов', 100)), card({ w: 340 }, 'Выручка по категориям, млн ₸', barChart([123,89,61,47,36], ['Уборка','Ремонт','Сантех','Электр.','Мебель'], 300, 110)));
  const tbl = table(['Услуга:f','Категория:150','Заказы:80','Доля:80','Выручка:120','Средний чек:100','Изменение:100'], [['Уборка квартиры','%:Уборка и клининг','8 940','15,7%','₸ 67 890 000','₸ 7 590','↑ +13,4%'],['Услуги сантехника','%:Сантехника','6 720','11,8%','₸ 52 410 000','₸ 7 800','↑ +11,9%'],['Электромонтажные работы','%:Электрика','5 430','9,5%','₸ 40 770 000','₸ 7 510','↑ +16,2%'],['Сборка мебели','%:Сборка мебели','4 860','8,5%','₸ 35 910 000','₸ 7 390','↑ +9,8%'],['Ремонт бытовой техники','%:Ремонт и монтаж','4 210','7,4%','₸ 31 680 000','₸ 7 520','↑ +12,1%']], { rh: 38, foot: 'Строки 1–5 из 1 248' });
  return screen('CT-HS-093','Аналитика: услуги и категории', AN, ['Аналитика','Услуги и категории'], { h: 1020, gap: 10 },
    head('Аналитика услуг и категорий', null, filt('15 дек 2026 — 31 дек 2026',250), filt('Все города',160)), ptabs(['Услуги и категории','Спрос','Выручка','Объём заказов'],0),
    kpis([['grid','Активных услуг','1 248','+8,4% к прошлому периоду'],['list','Категорий','18','Без изменений'],['inbox','Заказов','56 980','+12,7%'],['wallet','Выручка','₸ 428 560 000','+14,9%'],['user','Уникальных клиентов','41 320','+10,6%']]), r1b, search('Поиск услуги или категории', 320), tbl);
}, 'Не реализовано: заказы, спрос и выручка по услугам — вкладка считает активные и рекомендуемые услуги по каталогу.');
// 094
S('CT-HS-094', () => { const src = figma.currentPage.findOne((n) => n.type === 'FRAME' && n.name.startsWith('CT-HS-066 ·')); const c = src.clone(); c.name = 'CT-HS-094 · Аналитика: финансы'; return c; },
  'Примечание: эталон ref-082 общий с CT-HS-066. В приложении вкладка «Финансы» аналитики показывает только итоги по проведённым платежам и статусы; графики и отчёт по дням — Не реализовано.');
// 095
S('CT-HS-095', () => {
  const funnel = F({ w: 'fill', gap: 6 }, [['Просмотры услуг','1 240 300','—','100,0%',420],['Переходы в карточку','362 540','29,2%','29,2%',350],['Начало оформления','112 980','31,2%','9,1%',280],['Оплаченные заказы','56 870','50,3%','4,6%',210]].map(([n,v,a,b,w]) => H({ w: 'fill', gap: 12, align: 'CENTER' }, F({ w: 440, align: 'CENTER' }, F({ w, h: 44, r: 8, fill: 'primaryContainer', align: 'CENTER', justify: 'CENTER', gap: 0 }, T(n,'body/small'), T(v,'label/badge'))), T(a,'body/small'), T(b,'body/small','muted'))));
  const cohort = table(['Когорта:f','Клиенты:70','День 0:60','День 7:60','День 14:60','День 30:60','День 60:60'], [['Ноя 2026','24 860','100%','72,4%','61,8%','46,8%','42,1%'],['Окт 2026','22 410','100%','71,9%','60,6%','45,1%','40,7%'],['Сен 2026','20 190','100%','70,1%','59,3%','44,6%','39,8%'],['Авг 2026','18 760','100%','69,5%','58,7%','43,9%','38,9%']], { rh: 34, hh: 30 });
  const r1b = row(card({ w: 'fill' }, 'Воронка конверсии', funnel), card({ w: 'fill' }, 'Когортное удержание клиентов', cohort));
  const r2 = row(card({ w: 'fill' }, 'Динамика конверсии и удержания', lineChart([40,42,43,42,44,44,45,44,46,45,47], 540, 100, ['15 ноя','30 ноя','15 дек'], [0,30,60])), card({ w: 'fill' }, 'Повторные заказы и отток', barChart([18,20,22,21,25,24,27,29,28,32,36], ['15.11','','','','','1.12','','','','','15.12'], 480, 100)));
  return screen('CT-HS-095','Аналитика: конверсия и удержание', AN, ['Аналитика','Конверсия и удержание'], { h: 1020, gap: 10 },
    head('Конверсия и удержание клиентов', null, btn('Экспорт отчёта','secondary','send')), filters(null, ptabs(['Сегодня','Неделя','Месяц','Квартал','Год'],2), filt('15 ноя 2026 — 15 дек 2026',260)),
    kpis([['list','Конверсия в заказ','18,7%','+2,9 п.п.'],['user','Удержание (30 дней)','46,8%','+6,1 п.п.'],['clock','Повторные заказы','67,4%','+4,6 п.п.'],['close','Отток клиентов','5,2%','−1,3 п.п.']]), r1b, r2);
}, 'Примечание: данные берутся из /control/analytics/retention; состав воронки и графиков в приложении может отличаться от эталона (не проверено по экрану), экспорт этой вкладки — Не реализовано.');
// 096
S('CT-HS-096', () => {
  const form = card({ w: 480, gap: 8 }, 'Параметры отчёта', row(inp('Тип отчёта','Заказы',true), inp('Период','1 дек – 14 дек 2026',true)), row(inp('Группировка','По дате',true), inp('Детализация','По дням',true)), T('Фильтры','title/medium'), row(inp('Город','Алматы ×',true), inp('Категория услуги','Все категории',true)), row(inp('Статус заказа','Завершён ×  Принят ×',true), inp('Бизнес','Все компании',true)), swRow(true,'Только оплаченные заказы','Неоплаченные не входят в отчёт'), F({ gap: 10 }, prim('Сформировать отчёт','chevron-right'), btn('Сохранить как шаблон')));
  const right = col('fill', card({ w: 'fill' }, 'Предварительный результат', kpis([['list','Заказы','1 248','↑ +12,4%'],['wallet','Выручка','₸ 8 940 000','↑ +18,7%'],['inbox','Средний чек','₸ 7 167','↑ +5,6%'],['close','Отмены','62','↑ +3,3%','danger']]), T('Динамика заказов','label/badge'), lineChart([70,85,72,95,80,100,92,104,90,110,130,112,135,140], 600, 120, ['1 дек','5 дек','10 дек','14 дек'], [0,80,160])), card({ w: 'fill' }, 'Экспорт отчёта', T('Формат файла','body/small','muted'), F({ w: 'fill', gap: 6 }, radio(false,'Excel (.xlsx)'), radio(true,'CSV (.csv)'), radio(false,'PDF (.pdf)')), note('Отчёт будет сформирован с учётом выбранных параметров и фильтров.')));
  return screen('CT-HS-096','Аналитика: отчёты и экспорт', AN, ['Аналитика','Формирование отчётов'], { h: 980 },
    head('Формирование и экспорт отчётов','Создавайте отчёты по заказам, клиентам, бизнесу, специалистам и финансам'), utabs(['Создать отчёт','Готовые отчёты','Шаблоны','Расписание'],0), row(form, right));
}, 'Не реализовано: Excel/PDF, расписание, готовые отчёты и фильтры города/категории/бизнеса/статуса в интерфейсе (есть предпросмотр, CSV и шаблоны).');
// 098
S('CT-HS-098', () => {
  const left = col('fill', card({ w: 'fill' }, 'Общая информация', row(inp('Название города *','Алматы'), inp('Страна *','Казахстан',true)), row(inp('Код города','ALA'), inp('Часовой пояс *','(GMT+5) Алматы, Астана',true)), row(inp('Широта','43.238949'), inp('Долгота','76.889709'), inp('Площадь (км²)','682'))),
    row(card({ w: 'fill' }, 'Доступность сервисов', swRow(true,'Услуги для дома','Активно'), swRow(false,'Такси и мобильность','Отключено'), swRow(false,'Доставка еды','Отключено'), swRow(false,'Покупки и маркетплейс','Отключено')), card({ w: 'fill' }, 'Режим работы и операционные настройки', inp('Рабочие часы платформы','Круглосуточно (24/7)',true), inp('Максимальное расстояние заказа','50 км',true), inp('Лимит параллельных заказов на специалиста','10'), inp('Валюта и расчёты','KZT (₸)',true))));
  const right = col(340, ph(340,130,'Фото города'), card({ w: 'fill' }, 'Статус и видимость', swRow(true,'Город активен','Доступен клиентам и специалистам'), swRow(false,'Скрыть в приложениях','Временно не показывать')), T('Последнее изменение: 15 дек 2026, 14:27','body/small','muted'), F({ gap: 8 }, btn('Отмена'), prim('Сохранить изменения','check')));
  return screen('CT-HS-098','География: настройки города', GEO, ['География','Города','Алматы'], { h: 960 },
    head(H({ gap: 12 }, T('Настройки города: Алматы','title/large'), badge('success','Активен')), null, btn('Открыть на карте','secondary','map-pin')), ptabs(['Основные','Услуги и категории','Зоны обслуживания','Тарифы','Ограничения','Дополнительно'],0), row(left, right));
}, 'Не реализовано: страна, код, часовой пояс, фото, сервисы и операционные настройки — меняются только названия, видимость и гео-рамка (PUT /control/cities/{slug}).');
// 099
const mapBox = (w, h, label) => { const c = F({ w, h, r: 12, fill: 'skeleton', p: 16, gap: 8 }, ptabs(['Зоны','Покрытие','Спрос'],0), F({ w: 'fill', h: 'fill', align: 'CENTER', justify: 'CENTER', gap: 10 }, I('map-pin','muted',32), T(label,'body/medium','muted'), H({ gap: 8 }, badge('confirmed','Алмалы'), badge('success','Бостандыкский'), badge('pending','Ауэзовский'), badge('neutral','Наурызбайский')))); return c; };
S('CT-HS-099', () => {
  const zones = card({ w: 300 }, 'Зоны обслуживания', utabs(['Зоны','Покрытие услугами'],0), prim('Создать зону','plus'), search('Поиск зоны', 268), ptabs(['Все 12','Активные 10','Неактивные 2'],0), [['Алмалы','s','Активна'],['Бостандыкский','s','Активна'],['Медеуский','s','Активна'],['Ауэзовский','s','Активна'],['Наурызбайский','n','Неактивна'],['Турксибский','s','Активна']].map(([n,s,t]) => listRow(ibox('map-pin'), n, 'Алматы', badge(s === 's' ? 'success' : 'neutral', t))));
  return screen('CT-HS-099','География: карта покрытия и зоны', GEO, ['География','Карта зон обслуживания'], { h: 960 },
    head('Карта зон обслуживания','Управление зонами, в которых работают компании и специалисты'), row(zones, mapBox(820, 700, 'Карта (плейсхолдер)')));
}, 'Не реализовано: картографическая подложка и слои «Покрытие»/«Спрос» — приложение рисует схему контуров без карты (zone_scheme.dart).');
// 100
S('CT-HS-100', () => {
  const form = card({ w: 400, gap: 8 }, null, utabs(['Основные настройки','Ограничения и параметры'],0), inp('Название зоны *','Бостандыкский район'), inp('Город *','Алматы',true), inp('Цвет на карте','#8B5CF6',true), inp('Включённые районы','Бостандыкский ×   Частично: Медеуский ×',true), T('Категории услуг в зоне','body/small','muted'), H({ gap: 8 }, check(true), T('Все категории','body/medium')), swRow(true,'Активная','Зона доступна для выбора клиентами и партнёрами'), H({ w: 'fill', gap: 10, justify: 'MAX' }, btn('Отменить'), prim('Сохранить изменения','check')));
  return screen('CT-HS-100','География: редактирование зоны', GEO, ['География','Зоны обслуживания','Редактирование зоны'], { h: 940 },
    head('Редактирование зоны'), row(mapBox(720, 700, 'Редактор контура на карте · Площадь: 42,6 км²'), form));
}, 'Не реализовано: рисование контура на карте — координаты вводятся текстом и показываются на схеме без подложки (zone_editor_screen.dart).');
const res = await put(H3, 38, list);
return { fix: r1.out, ...res, errs, strays: p0.children.filter((c) => c.type !== 'SECTION').length };
}
if (BATCH === 8) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,badge,inp,ph,note,kv,kvs,listRow,step,radio,meter,avatar,check,sw,swRow,swLine,frow,put} = L;
const H3 = 'Home Services (B)', GEO = 'География', ADM = 'Администраторы', SET = 'Настройки';
const errs = [], list = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
// 101
S('CT-HS-101', () => {
  const ds = [['Алмалинский',0.968,'62','642','5 482'],['Бостандыкский',0.941,'62','586','4 987'],['Ауэзовский',0.927,'61','514','4 201'],['Медеуский',0.919,'62','498','4 095'],['Наурызбайский',0.904,'60','372','3 155'],['Турксибский',0.898,'60','331','2 947'],['Жетысуский',0.889,'59','309','2 701'],['Алатауский',0.867,'58','276','2 346']];
  const left = card({ w: 'fill' }, null, ptabs(['По районам','По услугам'],0), filters('Поиск района', filt('Услуга: Все',140), filt('Статус: Все',140)), table(['Район:f','Покрытие:140','Услуги:60','Специалисты:90','Заказы (30 дн.):100',':20'], ds.map(([n,v,s,sp,o]) => [n,'='+v+'|'+(v*100).toFixed(1).replace('.',',')+'%',s,sp,o,'…']), { rh: 40, hh: 30 }));
  const right = col(380, F({ w: 'fill', h: 420, r: 12, fill: 'skeleton', p: 16, gap: 8 }, ptabs(['Покрытие','Заказы'],0), F({ w: 'fill', h: 'fill', align: 'CENTER', justify: 'CENTER' }, I('map-pin','muted',32), T('Карта районов (плейсхолдер)','body/medium','muted'))), card({ w: 'fill' }, 'Уровень покрытия услугами', F({ gap: 6 }, badge('confirmed','≥ 95%'), badge('success','90–94,9%'), badge('pending','85–89,9%'), badge('neutral','< 85%'))));
  return screen('CT-HS-101','География: районы и доступность', GEO, ['География','Покрытие услугами по районам'], { h: 1000, gap: 10 },
    head('Покрытие услугами по районам','Анализ доступности услуг и заполненности в разрезе районов города', filt('Последние 30 дней',200), btn('Экспорт','secondary','send')),
    kpis([['list','Районов','8'],['grid','Услуг','62'],['check','Среднее покрытие','92,4%','↑ +2,8 п.п.'],['user','Активных специалистов','3 428'],['home','Активных компаний','621']]), row(left, right));
}, 'Не реализовано: картографическая подложка и экспорт; покрытие по районам считается сервером (/control/geo/coverage).');
// 102
S('CT-HS-102', () => {
  const ad = [['АС','Айбек Серикбаев','admin@example.kz','Супер-администратор','s:Активен','Сегодня, 18:42'],['ДМ','Данияр Мейрбеков','d.operator@example.kz','Администратор','s:Активен','Сегодня, 16:15'],['АЕ','Аружан Есенова','a.support@example.kz','Оператор поддержки','s:Активен','Сегодня, 14:28'],['БТ','Бекзат Турсын','b.analyst@example.kz','Аналитик','p:Временная блокировка','Вчера, 21:37'],['СН','Салтанат Нурлан','s.marketing@example.kz','Маркетолог','n:Неактивен','3 дня назад'],['ТТ','Тимур Тулегенов','t.admin@example.kz','Администратор','d:Заблокирован','5 дней назад']];
  return screen('CT-HS-102','Администраторы: список', ADM, ['Администраторы','Список администраторов'], {},
    head('Список администраторов','Управление доступом и административными аккаунтами платформы', btn('Экспорт','secondary','send'), prim('Добавить администратора','plus')),
    kpis([['user','Всего пользователей','42'],['check','Активных','38',null,'success'],['clock','Временно заблокированных','2',null,'pending'],['block','Неактивных','2']]),
    filters('Поиск по имени, e-mail или телефону', filt('Роль: Все',200), filt('Статус: Все',200)),
    table([':20','Администратор:f','Роль:200','Статус:200','Последняя активность:160','Действия:80'], ad.map(([i,n,e,r,s,t]) => ['_','@'+i+'|'+n+'|'+e,'%user:'+r,'!'+s,t,'*edit']), { rh: 48, foot: 'Показано 6 из 42' }));
}, 'Примечание: в приложении список операторов без имён, e-mail и телефонов (оператор задаётся Identity subject), без «последней активности»; есть фильтры роли/статуса и смена роли/блокировка.');
// 103
S('CT-HS-103', () => {
  const form = card({ w: 'fill', gap: 10 }, 'Основная информация', inp('Имя *','Айбек'), inp('Фамилия *','Серикбаев'), inp('Email *','a.serikbaev@example.kz'), inp('Телефон *','+7 700 000 00 03'), T('Доступ и роль','title/medium'), inp('Роль *','Оператор поддержки',true), swRow(true,'Активен','Администратор сможет входить в систему'), H({ w: 'fill', gap: 10, justify: 'MAX' }, btn('Отмена'), prim('Сохранить','check')));
  const side = col(360, card({ w: 'fill' }, 'Новый администратор', ibox('user',44), P('Создайте аккаунт администратора, назначьте роль и уровень доступа.','muted'), T('Роли в системе','label/badge'), kvs([['Супер администратор','полный доступ'],['Администратор','основные разделы'],['Оператор поддержки','заказы и обращения'],['Аналитик','аналитика и отчёты'],['Маркетолог','маркетинг']],6)));
  return screen('CT-HS-103','Администраторы: создание', ADM, ['Администраторы','Создание администратора'], { h: 940 }, head('Создание администратора','Добавьте нового администратора и настройте его доступ к системе'), row(form, side));
}, 'Не реализовано: создание аккаунта с именем/e-mail/телефоном — приложение приглашает оператора по Identity subject и роли (invite_form.dart).');
// 104
S('CT-HS-104', () => {
  const who = col(280, card({ w: 'fill' }, null, H({ gap: 12 }, avatar('АС'), F({ gap: 4 }, T('Алибек Сарсенов','title/medium'), badge('confirmed','Супер-администратор'), badge('success','Активен'))), kvs([['E-mail','alibek@example.kz'],['Телефон','+7 700 000 00 04'],['Организация','ZANGAR (Платформа)'],['Дата создания','12 окт 2026'],['Последний вход','14 дек 2026, 18:41']],5)), card({ w: 'fill' }, null, listRow(ibox('shield'),'Двухфакторная аутентификация','Включена', I('chevron-right','muted',16))));
  const main = col('fill', card({ w: 'fill' }, null, utabs(['Общая информация','Роли и доступы','Активность','Устройства','Настройки безопасности'],0), row(col('fill', kvs([['Имя и фамилия','Алибек Сарсенов'],['E-mail','alibek@example.kz'],['Телефон','+7 700 000 00 04']],6)), col('fill', kvs([['Роль','%:Супер-администратор'],['Язык интерфейса','Русский'],['Часовой пояс','(GMT+5) Алматы']],6))), T('О себе','label/badge'), note('Ответственный за управление платформой, настройку контуров, роли и безопасность.')),
    card({ w: 'fill' }, 'Журнал активности', filters(null, filt('Все действия',160), filt('Все ресурсы',160), filt('Последние 30 дней',180)), table(['Дата и время:140','Действие:f','Ресурс:170','Детали:240'], [['14 дек 2026, 18:41','Вход в систему','Аутентификация','Успешный вход'],['14 дек 2026, 17:20','Изменение настроек','Настройки платформы','Параметры уведомлений'],['14 дек 2026, 16:05','Создание администратора','Администраторы','Создан пользователь'],['13 дек 2026, 11:32','Изменение ролей','Роли и доступы','Права роли «Модератор»']], { rh: 34, hh: 28 })));
  return screen('CT-HS-104','Администраторы: профиль', ADM, ['Администраторы','Список администраторов','Профиль администратора'], { h: 940 },
    head(back('Профиль администратора'), 'Информация, роли, доступы и активность', btn('Редактировать','secondary','edit'), btn('Заблокировать','destructive','lock')), row(who, main));
}, 'Не реализовано: отдельная карточка администратора, личные данные, 2FA и устройства — есть список, смена роли, блокировка и общий журнал аудита. ref-183 нечитаем, взят ref-132.');
// 106
S('CT-HS-106', () => {
  const se = [['A','Администратор','admin@example.kz','Администратор','Windows · Chrome','203.0.113.10','14 дек 2026, 16:20','s:Сейчас'],['B','Бауыржан С.','business@example.kz','Бизнес','Android · ZANGAR Business','203.0.113.11','14 дек 2026, 15:47','s:Сейчас'],['М','Мастер Айбек','pro@example.kz','Специалист','Android · ZANGAR Pro','203.0.113.12','14 дек 2026, 15:11','s:Сейчас'],['К','Клиент Айнур','client@example.kz','Клиент','iOS · ZANGAR','203.0.113.13','14 дек 2026, 14:03','n:5 мин назад'],['П','Поддержка','support@example.kz','Поддержка','Windows · Chrome','203.0.113.14','14 дек 2026, 13:40','n:7 мин назад']];
  return screen('CT-HS-106','Администраторы: активные сессии', ADM, ['Безопасность','Активные сессии'], {},
    head('Активные сессии','Текущие входы в админ-панель и другие системы платформы', btn('Обновить','secondary','clock'), prim('Завершить все сессии','check')), utabs(['Активные сессии','История входов','Политики сессий'],0),
    kpis([['user','Активные сессии','42','+6 за 24 часа'],['shield','Администраторы','12'],['home','Бизнес','18'],['wrench','Специалисты','11'],['chat','Поддержка','1']]),
    filters('Поиск по пользователю, email или ID сессии', filt('Роль: Все',150), filt('Город: Все',150), filt('Устройство: Все',170), filt('За всё время',150)),
    table([':20','Пользователь:f','Роль:110','Устройство:170','IP-адрес:100','Начало сессии:140','Активность:120',':20'], se.map(([i,n,e,r,d,ip,t,a]) => ['_','@'+i+'|'+n+'|'+e,'%:'+r,d,ip,t,'!'+a,'…']), { rh: 46, foot: 'Показано 5 из 42' }));
}, 'Не реализовано: сессии других пользователей хранятся в Keycloak, сервис не имеет к ним доступа (ADR-016); приложение показывает пустое состояние «Активные сессии недоступны».');
// 108
S('CT-HS-108', () => {
  const ev = [['14 дек, 18:24','Неудачная попытка входа','—','203.0.113.20','d:Неуспешно','d:Высокий'],['14 дек, 17:58','Вход в систему','admin@example.kz','203.0.113.10','s:Успешно','n:Информационный'],['14 дек, 16:37','Изменение ролей пользователя','sysadmin@example.kz','203.0.113.10','s:Успешно','d:Высокий'],['14 дек, 15:12','Создание администратора','admin@example.kz','203.0.113.10','s:Успешно','p:Средний'],['14 дек, 12:09','Изменение настроек безопасности','admin@example.kz','203.0.113.10','s:Успешно','d:Высокий'],['13 дек, 23:41','Сброс пароля пользователя','sysadmin@example.kz','203.0.113.10','s:Успешно','p:Средний'],['13 дек, 19:27','Экспорт данных (отчёт)','admin@example.kz','203.0.113.10','s:Успешно','n:Информационный']];
  return screen('CT-HS-108','Администраторы: события безопасности', SET, ['Безопасность','События безопасности'], {},
    head('События безопасности','Журнал критичных и важных действий в системе', btn('Экспорт','secondary','send'), filt('01 дек – 14 дек 2026',200)), utabs(['Все события','Подозрительные','Входы и доступ','Изменения прав','Системные'],0),
    filters('Поиск по событию, пользователю, IP…', filt('Уровень: Все',150), filt('Тип: Все',150), filt('Результат: Все',160), btn('Сбросить фильтры','secondary','clock')),
    table(['Дата и время:110','Событие:f','Пользователь:170','IP-адрес:100','Результат:120','Уровень:150',':20'], ev.map(([d,e,u,ip,r,l]) => [d,e,u,ip,'!'+r,'!'+l,'…']), { rh: 40, foot: 'Показано 1–7 из 128' }));
}, 'Не реализовано: события входа и безопасности хранятся в Keycloak (ADR-016); в приложении — пустое состояние, доступен только журнал аудита операторов.');
// 110
S('CT-HS-110', () => {
  const left = col('fill', card({ w: 'fill', gap: 6 }, 'Основные параметры', frow('Максимальное время на принятие заказа','15 минут',true,330), swLine(true,'Автоматическая отмена при отсутствии ответа'), swLine(true,'Разрешить изменение заказа после создания'), frow('Максимальное количество изменений','3 раза',true,330), frow('Время до начала услуги (минимум)','30 минут',true,330)),
    card({ w: 'fill', gap: 6 }, 'Параметры отмены и переноса', swLine(true,'Разрешить клиенту отмену заказа'), frow('Бесплатная отмена до начала услуги','2 часа',true,330), swLine(true,'Разрешить перенос заказа'), frow('Максимальное количество переносов','2 раза',true,330)));
  const right = col('fill', card({ w: 'fill', gap: 2 }, 'Статусы заказа', [['confirmed','Новый','Заказ создан, ожидает подтверждения'],['confirmed','Принят','Исполнитель принял заказ'],['pending','В работе','Услуга выполняется'],['success','Завершён','Услуга оказана, ожидает оценки'],['neutral','Отменён','Отменён клиентом или системой']].map(([k,a,b]) => H({ w: 'fill', gap: 12, h: 34 }, F({ w: 130 }, badge(k,a)), T(b,'body/small','muted',{ w: 'fill' }), I('more','muted',16)))),
    card({ w: 'fill', gap: 6 }, 'Автоматизация', swLine(true,'Автоматически назначать подходящего исполнителя'), frow('Напоминать клиенту о визите за','1 час',true,330), swLine(true,'Автоматически переводить заказ в «Завершён»'), frow('Если нет оценки в течение','24 часа',true,330)));
  return screen('CT-HS-110','Настройки: заказы', SET, ['Настройки','Настройки заказов'], { h: 940 },
    head('Настройки заказов','Управление жизненным циклом заказов, статусами, правилами и автоматизацией', btn('Сбросить изменения','secondary','clock'), prim('Сохранить изменения','check')), utabs(['Основные','Статусы и жизненный цикл','Автоматизация','Ограничения и правила'],0), row(left, right));
}, 'Не реализовано: экрана настроек заказов в приложении нет (в API есть /control/settings/orders, но он не подключён к интерфейсу).');
const res = await put(H3, 46, list);
return { ...res, errs, strays: p0.children.filter((c) => c.type !== 'SECTION').length };
}
if (BATCH === 9) {
const {F,H,T,P,I,prim,btn,screen,head,back,card,row,col,ibox,kpis,filt,search,filters,utabs,ptabs,table,badge,inp,ph,note,kv,kvs,listRow,step,sw,swRow,swLine,frow,put} = L;
const H3 = 'Home Services (B)', SET = 'Настройки';
const errs = [], list = [];
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
// 111
S('CT-HS-111', () => payFin('CT-HS-111','Настройки: платежи', ['Настройки','Настройки платежей'], SET), 'Не реализовано: редактирование настроек платежей — в приложении доступны только режим оплаты и сводка (finance_mode).');
// 112
const tp = [['Новый заказ|ORDER_CREATED','Создание заказа','Push','s:Активен','14 дек, 17:28'],['Подтверждение заказа|ORDER_CONFIRMED','Подтверждение заказа','SMS · Push','s:Активен','14 дек, 17:20'],['Назначен специалист|SPECIALIST_ASSIGNED','Назначение специалиста','Push · Email','s:Активен','14 дек, 16:54'],['Изменение статуса заказа|ORDER_STATUS_CHANGED','Изменение статуса','Push','s:Активен','14 дек, 16:37'],['Напоминание о визите|VISIT_REMINDER','Напоминание о визите','SMS · Push','s:Активен','13 дек, 12:11'],['Запрос отзыва|REVIEW_REQUEST','Запрос отзыва','SMS · Email · Push','s:Активен','13 дек, 11:26'],['Результат спора|DISPUTE_RESULT','Результат спора','Email · Push','n:Черновик','12 дек, 18:05']];
S('CT-HS-112', () => screen('CT-HS-112','Настройки: уведомления', SET, ['Настройки','Уведомления','Шаблоны уведомлений'], {},
  head('Шаблоны уведомлений','Управление текстами уведомлений для SMS, E-mail и Push', prim('Создать шаблон','plus')), utabs(['Шаблоны уведомлений','Каналы отправки','Правила отправки'],0),
  filters(null, filt('Все события',220), filt('Все каналы',180), filt('Все статусы',180), search('Поиск по названию или коду')),
  table([':20','Название шаблона:f','Событие:200','Каналы:170','Язык:110','Статус:130','Обновлено:110',':20'], tp.map(([n,e,c,s,d]) => ['_',n,e,c,'RU / KK / EN','!'+s,d,'…']), { rh: 48, foot: 'Показано 7 из 24 шаблонов' })),
  'Не реализовано: создание и правка шаблонов — сервер даёт только чтение каналов и каталога push-шаблонов (/control/settings/notifications). Отдельный эталон ref-169 (общие настройки каналов) не повторён отдельным кадром.');
// 113
const fl = [['bolt','Новые заказы в реальном времени','realtime_orders','Мгновенное получение заказов','Business','DEV · TEST · PROD','s:Активно',1],['star','Рейтинг и отзывы v2','reviews_v2','Фотоотзывы и критерии','Client','DEV · TEST · PROD','s:Активно',1],['wallet','Онлайн-оплата заказов','payments_online','Оплата в приложении','Client','DEV · TEST','p:Тестируется',1],['grid','Промокоды и акции','promos','Скидки и предложения','Client','DEV · TEST · PROD','s:Активно',1],['calendar','Планирование и расписание','scheduling','Доступное время специалиста','Business','DEV · TEST','p:Тестируется',1],['map-pin','Карта и зоны обслуживания','service_zones','Зоны и ограничения','Control','DEV · TEST · PROD','s:Активно',1],['chat','Чат по заказу','order_chat','Чат клиент–специалист','Client','DEV · TEST','p:Тестируется',0],['camera','Фотоотчёт по заказу','photo_evidence','Фото до и после работ','Pro','DEV · TEST · PROD','s:Активно',1]];
S('CT-HS-113', () => screen('CT-HS-113','Настройки: feature flags', SET, ['Настройки','Feature Flags'], {},
  head('Feature Flags','Управление экспериментальными и поэтапными функциями платформы', prim('Создать флаг','plus')), utabs(['Все функции','По продуктам','По окружениям'],0),
  filters('Поиск по названию или ключу', filt('Продукт: Все',190), filt('Окружение: Все',190), filt('Статус: Все',190)),
  table(['Функция:f','Ключ:130','Описание:220','Продукт:90','Окружения:140','Статус:130','Включено:70',':20'], fl.map(([i,n,k,d,pr,env,s,on]) => ['^'+i+'|'+n,'%:'+k,d,pr,env,'!'+s,'+'+on,'…']), { rh: 46, foot: 'Показано 8 из 8 функций' })),
  'Не реализовано: создание флага, окружения, продукты и фильтры — приложение показывает карточки флагов сервиса с переключателем (flags_screen.dart).');
// 114
const sv = [['wrench','Ремонт смесителя','Сантехника','от 8 000 ₸','s:Активна','10'],['wrench','Установка унитаза','Сантехника','от 25 000 ₸','s:Активна','20'],['grid','Замена розетки','Электрика','от 5 000 ₸','s:Активна','30'],['grid','Установка люстры','Электрика','от 15 000 ₸','s:Активна','40'],['home','Покраска стен','Ремонт и отделка','от 1 200 ₸/м²','s:Активна','50'],['home','Укладка плитки','Ремонт и отделка','от 6 000 ₸/м²','p:На паузе','60'],['inbox','Чистка кондиционера','Климатическая техника','от 12 000 ₸','s:Активна','70'],['inbox','Ремонт стиральной машины','Бытовая техника','от 10 000 ₸','s:Активна','80']];
S('CT-HS-114', () => screen('CT-HS-114','Настройки: справочники', SET, ['Настройки','Системные справочники'], {},
  head('Системные справочники','Управление справочными данными платформы Home Services', prim('Добавить запись','plus')), utabs(['Услуги','Категории','Статусы заказов','Причины отмены','Причины отказа','Дополнительные поля'],0),
  filters('Поиск по названию услуги', filt('Все категории',220), filt('Все статусы',220), btn('Экспорт','secondary','send')),
  table([':20','Услуга:f','Категория:190','Средняя цена:130','Статус:130','Порядок:70','Действия:80'], sv.map(([i,n,c,p,s,o]) => ['_','^'+i+'|'+n,'%:'+c,p,'!'+s,o,'*edit']), { rh: 42, foot: 'Показано 8 из 142 записей' })),
  'Не реализовано: единый экран справочников (статусы, причины, доп. поля) — услуги и категории ведутся в разделе «Каталог», из настроек доступны только города.');
// 115
const it = [['map-pin','Карты и геоданные','ZANGAR Maps, геокодирование, адреса и маршруты','s:Подключено','Последняя синхронизация: 14 дек 2026, 17:10'],['wallet','Платежи','Онлайн-оплата заказов и комиссий','s:Подключено','Транзакций сегодня: 128'],['chat','SMS','Отправка SMS-кодов, уведомлений и статусов','s:Подключено','Отправлено сегодня: 3 842'],['list','Аналитика','События, метрики и отчёты','p:В процессе','Настройка подключения'],['grid','API и вебхуки','Интеграция с внешними системами и партнёрами','s:Подключено','Активных ключей: 3']];
S('CT-HS-115', () => screen('CT-HS-115','Настройки: интеграции', SET, ['Настройки','Интеграции'], {},
  head('Управление интеграциями','Подключение и настройка внешних сервисов для Home Services', prim('Добавить интеграцию','plus')), utabs(['Все интеграции','Подключенные (4)','Доступные','API и вебхуки'],0),
  kpis([['check','Подключено','4',null,'success'],['clock','В процессе','1',null,'pending'],['plus','Доступно','6'],['grid','Всего интеграций','11']]),
  it.map(([i,n,d,s,m]) => card({ d: 'H', w: 'fill', align: 'CENTER', gap: 14 }, null, ibox(i,40), F({ w: 'fill' }, T(n,'label/badge'), T(d,'body/small','muted')), badge(s[0] === 's' ? 'success' : 'pending', s.slice(2)), T(m,'body/small','muted',{ w: 280 }), btn('Настроить'), I('more','muted',18)))),
  'Не реализовано: настройка и добавление интеграций — сервер отдаёт только фактические статусы (integrations_screen.dart).');
// 117
S('CT-HS-117', () => screen('CT-HS-117','Настройки: техническое обслуживание', SET, ['Настройки','Тех. обслуживание'], { h: 960, gap: 10 },
  head('Техническое обслуживание','Управление обновлениями, резервными копиями, мониторингом и обслуживанием платформы'), ptabs(['Обзор','Обслуживание','Обновления','Резервные копии','Сервисы','Плановые работы','Журнал'],0),
  kpis([['check-circle','Платформа работает','Все сервисы',null,'success'],['inbox','Версия платформы','v1.4.2','История изменений'],['calendar','Последнее обслуживание','12 янв, 03:00','Длительность: 18 мин'],['clock','Следующее окно','19 янв, 03:00','Плановое обновление']]),
  row(card({ w: 'fill' }, 'Режим обслуживания', swRow(false,'Режим обслуживания выключен','Временно ограничить доступ к платформе'), note('В обычном режиме пользователи и специалисты имеют полный доступ к Home Services (Алматы).')),
    card({ w: 'fill' }, 'Запланированное обслуживание', row(inp('Дата и время','19.01.2027, 03:00 – 05:00'), inp('Причина','Плановое обновление',true)), H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('+ Запланировать','label/badge','primary'), H({ gap: 8 }, btn('Отмена'), prim('Сохранить'))))),
  row(card({ w: 'fill' }, 'Обновления платформы', T('Доступна новая версия: v1.4.3','body/medium'), T('Улучшения производительности · Исправления ошибок','body/small','muted'), H({ gap: 10 }, prim('Установить обновление'), btn('Подробнее'))), card({ w: 'fill', gap: 4 }, 'Резервное копирование', kvs([['Последняя копия','12 янв 2027, 02:45'],['Размер','4,8 ГБ'],['Хранение','30 дней']],6), btn('Создать копию'))),
  card({ w: 'fill' }, 'Служебные операции', H({ w: 'fill', gap: 12 }, [['Очистка кэша','Выполнить'],['Переиндексация поиска','Выполнить'],['Пересчёт статистики','Выполнить'],['Проверка целостности','Запустить']].map(([a,b]) => F({ w: 'fill', p: 12, r: 8, stroke: 'outline', gap: 8 }, T(a,'label/badge'), btn(b)))))),
  'Не реализовано: версии, обновления, резервные копии, очистка кэша и переиндексация — в приложении есть ручной режим, одно плановое окно, проверка целостности и журнал.');
const res = await put(H3, 53, list);
return { ...res, errs, strays: p0.children.filter((c) => c.type !== 'SECTION').length };
}
if (BATCH === 9) {
const {F,H,T,P,prim,btn,screen,head,card,row,search,utabs,table,badge,inp,kvs,sw,check,avatar,put} = L;
const errs = [], list = [];
const NAV = 'Направления', TABS = ['Активация','Города','Компании','Функции','Правила','Уведомления'];
const NOTE = 'Не реализовано: вкладки «Направления» в приложении Control и соответствующего API Beauty нет; кадр построен по эталону (светлый и тёмный эталоны — один кадр; телефонный вариант отдельно не строился).';
const S = (id, fn, red) => { try { list.push([id, fn(), red]); } catch (e) { errs.push(id + ': ' + e.message); } };
const page = (id, title, crumb, sub, sel, ...kids) => screen(id, title, NAV, ['Направления', crumb], {}, head('Направления бизнеса', sub), utabs(TABS, sel), ...kids);
const swL = (on, t) => H({ gap: 8 }, sw(on), T(t,'body/small','muted'));
const ck = (on, t) => H({ gap: 8 }, check(on), T(t,'body/small','muted'));
S('CT-BE-024', () => page('CT-BE-024','Направления: города','Города','В каких городах клиенты видят каждое направление', 1,
  table(['Город:f','Home Services:200','Beauty:200','Салонов:180','Компаний:180'], [['Алматы',1,1,'19 салонов','44 компании'],['Астана',1,1,'7 салонов','17 компаний'],['Шымкент',1,0,'2 салона','7 компаний'],['Караганда',0,0,'0 салонов','0 компаний']].map(([c,h,b,s,k]) => [c, swL(h,'Home'), swL(b,'Beauty'), s, k]), { rh: 36, hh: 34 })), NOTE);
S('CT-BE-025', () => page('CT-BE-025','Направления: компании','Компании','Один бизнес-аккаунт может работать в нескольких направлениях', 2,
  H({ w: 'fill', gap: 8 }, F({ w: 'fill' }, search('Компания или салон', 900)), prim('Подключить компанию','plus')),
  table(['Бизнес:f','Город:100','Home Services:140','Beauty:140','Переключатель в Business:200'], [['КП','Компания «Пример Комфорт»','Алматы',1,1,1],['МТ','Мастерская «Тестовый дом»','Алматы',1,0,0],['СЛ','Салон «Лаванда-Тест»','Алматы',0,1,0],['КД','Компания «Демо-Уют»','Астана',1,1,1],['БС','Барбершоп «Север-Демо»','Алматы',0,1,0]].map(([i,n,c,h,b,v]) => ['@'+i+'|'+n, c, ck(!!h,'Home'), ck(!!b,'Beauty'), v ? '!c:Показан' : '!n:Скрыт']), { rh: 40, hh: 34 })), NOTE);
S('CT-BE-027', () => page('CT-BE-027','Направления: правила','Правила','Комиссия и отмена записей Beauty', 4,
  row(card({ w: 'fill' }, 'Комиссия платформы', T('0%','headline/medium'), T('Клиент платит салону напрямую. ZANGAR не удерживает деньги.','body/small','muted'), kvs([['Действует с','01.11.2026'],['Изменить','Только решением владельца']],6)),
    card({ w: 'fill' }, 'Правила отмены', inp('Бесплатная отмена не позже чем','за 3 часа до визита'), inp('Перенос клиентом не позже чем','за 1 час до визита'), inp('Неявок до ограничения','3 за 30 дней'), H({ w: 'fill', justify: 'MAX' }, prim('Сохранить'))))), NOTE);
S('CT-BE-028', () => page('CT-BE-028','Направления: уведомления','Уведомления','Какие события Beauty отправляют уведомления', 5,
  table(['Событие:f','Клиент:200','Салон:200','Мастер:200'], [['Новая запись',0,1,0],['Запись подтверждена',1,0,0],['Назначен мастер',1,0,1],['Перенос записи',1,1,1],['Отмена записи',1,1,1],['Напоминание за 24 часа',1,0,1],['Напоминание за 2 часа',1,0,0],['Оплата отклонена',1,0,0]].map(([e,a,b,c]) => [e, swL(!!a,'Клиент'), swL(!!b,'Салон'), swL(!!c,'Мастер')]), { rh: 36, hh: 34 })), NOTE);
const res = await put('Platform (B)', 0, list);
const sec = await figma.getNodeByIdAsync(res.section);
await sec.screenshot({ scale: 0.2 });
return { ...res, errs, secX: sec.x, secY: sec.y, strays: p0.children.filter((c) => c.type !== 'SECTION').length };
}
