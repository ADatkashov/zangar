// Pro screens, first half of the remaining list (page "03 — Pro" 32:1486): 18 Beauty + 24 Home Services frames,
// plus loading / empty / error state frames for Beauty. Self-contained (compact copy of the 08 and 12 helpers).
// One use_figma call = kit() + one batch function + `return await batchN(await kit(figma));`
// (the whole file is over the 50000-character limit of one call). drop() places a new row under the section content.
// Offline states have the error layout and are not built separately.

async function kit(figma) {
const page = await figma.getNodeByIdAsync('32:1486'); await figma.setCurrentPageAsync(page);
const lib = figma.root.children.find((p) => p.name === '00 — Components'); await lib.loadAsync();
for (const f of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family: f[0], style: f[1] });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const COMP = Object.fromEntries(lib.findAllWithCriteria({ types: ['COMPONENT','COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET').map((c) => [c.name, c]));
const col = (n) => COLS.find((c) => c.name === n);
const va = (c, n) => { const v = VARS.find((x) => x.variableCollectionId === col(c).id && x.name === n); if (!v) throw new Error('no var ' + c + ' ' + n); return v; };
const V = (t) => { if (t.startsWith('prim:')) return va('Primitive', 'color/' + t.slice(5)); const [a, b] = t.split(':'); return b ? va('Theme', a + '/color/' + b) : va('Semantic', 'color/' + a); };
const paint = (t, op) => { const v = V(t), c = v.resolveForConsumer(page).value; const p = figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: c.r, g: c.g, b: c.b } }, 'color', v); return [op == null ? p : { ...p, opacity: op }]; };
const PEND = [], SZ = new Map();
const P = { bg: 'pro:background', card: 'pro:card', ink: 'pro:ink', hint: 'pro:muted', acc: 'pro:primary', soft: 'pro:primaryContainer', line: 'pro:outline', on: 'pro:onPrimary' };
function theme(node) {
  const map = {}; const prefix = 'pro/color/';
  for (const v of VARS.filter((v) => v.variableCollectionId === col('Theme').id && v.name.startsWith(prefix))) { const n = v.name.slice(prefix.length); try { map[va('Semantic', 'color/' + n).id] = v; } catch (e) {} }
  const light = col('Component').modes[0].modeId;
  for (const v of VARS) if (v.variableCollectionId === col('Component').id) { const x = v.valuesByMode[light]; if (x && map[x.id]) map[v.id] = map[x.id]; }
  for (const n of ['button/secondary/border', 'button/secondary/foreground', 'button/text/foreground']) map[va('Component', n).id] = V(P.acc);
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
  t.fills = paint(color || P.ink);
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
  SZ.set(i.id, o); theme(i);
  return i;
}
function tint(node, color) { for (const n of node.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } return node; }
function I(name, color, size = 24) { const i = tint(COMP['Icon/' + name].createInstance(), color || P.acc); if (size !== 24) i.rescale(size / 24); i.name = 'icon'; return i; }
const circle = (icon, o = {}) => F({ n: 'icon circle', w: o.s || 44, h: o.s || 44, r: o.r || 99, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.color || P.acc, o.i || 22));
const photo = (w, h, r = 12, o = {}) => F({ n: 'photo placeholder', w, h, r, fill: o.fill || 'pro:skeleton', align: 'CENTER', justify: 'CENTER', ...o }, I('image', P.hint, Math.min(28, h - 8)));
function btn(label, style = 'primary', o = {}) { const i = N('Button', { Style: style, State: o.state || 'Default' }, { Label: label, 'Show icon': !!o.icon }, { w: o.w || 'fill' }); if (o.icon) { const ic = i.findOne((n) => n.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + o.icon]); tint(ic, style === 'primary' || style === 'destructive' ? P.on : P.acc); } return i; }
const status = () => H({ n: 'status bar', w: 'fill', p: [12, 24, 4, 24], justify: 'SPACE_BETWEEN' }, T('9:41', 'body/strong'), H({ gap: 6 }, T('●●● ▮', 'body/small')));
function phone(name, { head = [], body = [], foot = [], h = 844, bg, gap = 12, p = [8, 16, 12, 16] }) {
  return F({ n: name, w: 390, h, fill: bg || P.bg, clip: true }, head, F({ n: 'body', w: 'fill', h: 'fill', gap, p, clip: true }, body), foot);
}
const overflow = (s) => { const b = s.findOne((n) => n.name === 'body' && n.parent === s); if (!b) return 0; const last = b.children[b.children.length - 1]; return last ? Math.round(last.y + last.height + b.paddingBottom - b.height) : 0; };
// ---- helpers of 12-pro-screens.js ----
const W = 'prim:white/0';
const card = (o, ...k) => F({ n: 'card', w: 'fill', p: 14, gap: 10, r: 16, fill: P.card, stroke: P.line, ...o }, ...k);
const row = (o, ...k) => H({ w: 'fill', gap: 12, ...o }, ...k);
const col2 = (title, sub, o = {}) => F({ n: 'text', w: 'fill', gap: 2 }, T(title, o.ts || 'label/large', o.c || P.ink, { n: 'title', w: 'fill' }), sub ? T(sub, 'body/small', o.sc || P.hint, { n: 'sub', w: 'fill' }) : null);
const tile = (icon, o = {}) => F({ n: 'icon tile', w: o.s || 44, h: o.s || 44, r: 12, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, o.i || 22));
const touch = (icon, o = {}) => F({ n: o.n || 'icon button 48', w: 48, h: 48, r: 14, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, 22));
const pill = (label, tone = 'brand') => { const [bg, fg] = { brand: [P.soft, P.acc], ok: ['successBg', 'successFg'], wait: ['pendingBg', 'pendingFg'], bad: ['neutralBg', 'danger'] }[tone]; return H({ n: 'status pill', p: [4, 10], r: 8, fill: bg }, T(label, 'label/badge', fg)); };
const title = (t) => T(t, 'title/medium');
const wordmark = () => H({ gap: 6, align: 'MAX' }, T('ZANGAR', 'headline/small', P.ink), T('Pro', 'title/medium', P.acc));
const header = (t, o = {}) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 },
  o.back ? touch('arrow-left', { n: 'back' }) : null,
  F({ w: 'fill', gap: 2 }, typeof t === 'string' ? T(t, o.back ? 'title/large' : 'headline/small', P.ink, { w: 'fill' }) : t, o.sub ? T(o.sub, 'body/small', P.hint) : null),
  o.right === null ? null : (o.rightNode || touch(o.right || 'bell', { n: o.right || 'notifications' })));
const seg = (items, sel) => H({ n: 'segmented', w: 'fill', p: 4, gap: 4, r: 16, fill: P.soft }, items.map((it, k) => { const [label, icon] = [].concat(it); const on = k === sel; return H({ n: on ? 'segment selected' : 'segment', w: 'fill', h: 48, gap: 6, r: 12, justify: 'CENTER', fill: on ? P.card : undefined }, icon ? I(icon, on ? P.acc : P.hint, 16) : null, T(label, 'label/badge', on ? P.acc : P.hint)); }));
const domain = (k) => seg([['Дом и ремонт', 'wrench'], ['Красота', 'star']], k);
const filters = (items, sel = 0) => H({ n: 'filters', w: 'fill', gap: 6, clip: true }, items.map((label, k) => H({ n: k === sel ? 'filter selected' : 'filter', h: 48, p: [0, 14], r: 24, justify: 'CENTER', fill: k === sel ? P.acc : P.card, stroke: k === sel ? undefined : P.line }, T(label, 'label/badge', k === sel ? P.on : P.ink))));
function nav(sel, beauty) {
  const items = [['home', 'Главная'], ['list', beauty ? 'Записи' : 'Заказы'], ['calendar', 'Календарь'], ['wallet', 'Доход'], ['user', 'Профиль']];
  return H({ n: 'bottom navigation', w: 'fill', p: [8, 4, 16, 4], fill: P.card, stroke: P.line }, items.map(([icon, label], k) => { const on = k === sel; return F({ n: 'nav item', w: 'fill', h: 56, gap: 4, align: 'CENTER', justify: 'CENTER' }, F({ n: 'indicator', w: 52, h: 30, r: 15, fill: on ? P.soft : undefined, align: 'CENTER', justify: 'CENTER' }, I(icon, on ? P.acc : P.hint, 20)), T(label, 'label/badge', on ? P.acc : P.hint)); }));
}
const bar = (...k) => F({ n: 'action bar', w: 'fill', p: [8, 16, 12, 16], gap: 8 }, ...k);
const screen = (id, name, o) => phone(id + ' · ' + name, { head: [status(), o.header], body: o.body, foot: [o.bar ? bar(o.bar) : null, o.nav === undefined ? null : nav(o.nav, o.beauty)], gap: o.gap || 12, p: [4, 16, 12, 16] });
const fact = (icon, label, value, extra) => row({ n: 'fact', align: 'CENTER' }, tile(icon, { s: 40, i: 20 }), F({ w: 'fill', gap: 2 }, T(label, 'body/small', P.hint), T(value, 'label/large', P.ink, { w: 'fill' })), extra);
const menu = (icon, label, sub, right) => row({ n: 'menu row', p: [6, 0] }, tile(icon, { s: 44 }), col2(label, sub), right === undefined ? I('chevron-right', P.hint, 20) : right);
const divider = () => F({ n: 'divider', w: 'fill', h: 1, fill: P.line });
const list = (...rows) => card({ gap: 4, p: [6, 14] }, rows.flatMap((r, k) => (k ? [divider(), r] : [r])));
const note = (text_, icon = 'info', tone) => row({ n: 'note', p: 12, r: 12, fill: tone === 'wait' ? 'pendingBg' : P.soft }, I(icon, tone === 'wait' ? 'pendingFg' : P.acc, 20), T(text_, 'body/small', P.ink, { w: 'fill' }));
function steps(labels, current) {
  return H({ n: 'progress', w: 'fill', align: 'MIN' }, labels.map((label, k) => {
    const state = k < current ? 'done' : k === current ? 'current' : 'todo';
    const line = (show, on) => F({ n: 'connector', w: 'fill', h: 2, fill: show ? (on ? P.acc : P.line) : undefined });
    return F({ n: 'step ' + state, w: 'fill', gap: 4, align: 'CENTER' }, H({ w: 'fill' }, line(k > 0, state !== 'todo'), F({ w: 24, h: 24, r: 99, fill: state === 'todo' ? P.card : P.acc, stroke: state === 'todo' ? P.line : P.acc, align: 'CENTER', justify: 'CENTER' }, I('check', state === 'todo' ? P.line : P.on, 14)), line(k < labels.length - 1, state === 'done')), T(label, 'body/small', state === 'current' ? P.acc : P.hint, { w: 'fill', align: 'CENTER' }));
  }));
}
const map = (h, chipText) => F({ n: 'map placeholder', w: 'fill', h, r: 16, fill: 'pro:skeleton', align: 'CENTER', justify: 'CENTER', gap: 8 }, tile('map-pin', { fill: P.card }), T('Карта', 'body/small', P.hint), chipText ? H({ p: [6, 12], r: 99, fill: P.card }, T(chipText, 'label/badge')) : null);
const input = (label, value, o = {}) => F({ n: 'field', w: 'fill', gap: 6 }, T(label, 'label/badge', P.hint), row({ h: o.h || 48, p: [10, 12], r: 12, stroke: P.line, fill: P.card, align: o.h ? 'MIN' : 'CENTER' }, T(value, 'body/medium', o.placeholder ? P.hint : P.ink, { w: 'fill' }), o.icon ? I(o.icon, P.hint, 18) : null));
const heroBox = (fill, ...k) => F({ n: 'hero', w: 'fill', p: 18, gap: 6, r: 20, fill }, ...k);
// ---- additions ----
const center = (t, style, color) => T(t, style, color, { w: 'fill', align: 'CENTER' });
const between = (a, b) => row({ justify: 'SPACE_BETWEEN' }, a, b);
const art = (icon, label, s = 160) => F({ n: 'illustration placeholder', w: 'fill', h: s, gap: 6, align: 'CENTER', justify: 'CENTER' }, circle(icon, { s: s - 40, i: Math.round((s - 40) / 2) }), T(label, 'body/small', P.hint));
const logo = (s) => F({ n: 'logo placeholder', w: s, h: s, r: 24, fill: P.soft, align: 'CENTER', justify: 'CENTER' }, T('Лого', 'body/small', P.hint));
const radio = (on) => F({ n: on ? 'radio selected' : 'radio', w: 22, h: 22, r: 99, stroke: on ? P.acc : P.line, sw: on ? 7 : 2, fill: P.card });
const call = () => H({ gap: 8 }, touch('phone', { n: 'call request' }), touch('chat', { n: 'chat' }));
const soft = (label) => H({ n: 'small action', h: 48, p: [0, 12], r: 12, fill: P.soft }, T(label, 'label/badge', P.acc));
// Modal overlay (scrim + bottom sheet or centred dialog) over an already built screen.
function overlay(f, kind, kids) {
  const scrim = F({ n: 'scrim', w: 390, h: f.height, fill: 'ink' }); scrim.opacity = 0.5;
  f.appendChild(scrim); scrim.layoutPositioning = 'ABSOLUTE'; scrim.x = 0; scrim.y = 0;
  const sheet = kind === 'sheet'
    ? F({ n: 'bottom sheet', w: 390, p: [12, 16, 16, 16], gap: 12, r: 24, fill: P.card }, F({ w: 'fill', align: 'CENTER' }, F({ n: 'handle', w: 40, h: 4, r: 99, fill: P.line })), kids)
    : F({ n: 'dialog', w: 334, p: 20, gap: 12, r: 24, fill: P.card }, kids);
  f.appendChild(sheet); sheet.layoutPositioning = 'ABSOLUTE';
  sheet.x = kind === 'sheet' ? 0 : 28; sheet.y = kind === 'sheet' ? f.height - sheet.height : Math.round((f.height - sheet.height) / 2);
  return f;
}
const sk = (w, h, r = 8) => F({ n: 'skeleton', w, h, r, fill: 'pro:skeleton' });
function skeleton(kind) {
  if (kind === 'calendar') return [sk('fill', 40, 14), card({ p: 12, gap: 12 }, [[54, 85, 38], [70, 46, 92], [77, 46, 62], [54, 85, 38]].map((r) => row({ gap: 6, align: 'MIN' }, r.map((h) => sk(108, h)))))];
  if (kind === 'form') return [0, 1, 2, 3, 4].flatMap(() => [sk(96, 8, 4), sk('fill', 40, 12)]);
  if (kind === 'list') return [sk('fill', 28, 14), [0, 1, 2, 3, 4].map(() => card({}, row({}, sk(32, 32, 10), F({ w: 'fill', gap: 6 }, sk(150, 10, 5), sk(96, 8, 4)), sk(48, 16))))];
  return [card({ gap: 14 }, sk(152, 14, 7), sk(100, 10, 5), sk(228, 10, 5)), [0, 1].map(() => card({}, row({}, sk(32, 32, 10), F({ w: 'fill', gap: 6 }, sk(120, 10, 5), sk(76, 8, 4)), sk(36, 16)))), card({ gap: 14 }, sk(200, 10, 5), sk(164, 10, 5), sk(190, 10, 5))];
}
// Clone of a default screen with the body replaced by a loading / empty / error state.
function stateOf(base, kind, o = {}) {
  const f = base.clone(); f.name = base.name + ' · ' + kind;
  const body = f.children.find((c) => c.name === 'body');
  for (const c of body.children.slice()) c.remove();
  for (const c of f.children.slice()) if (c.name === 'action bar') c.remove();
  const add = (k) => { body.appendChild(k); place(k); };
  if (kind === 'loading') { skeleton(o.kind).flat().forEach(add); return f; }
  body.primaryAxisAlignItems = 'CENTER';
  const [icon, t, sub, action] = kind === 'error' ? ['error', 'Не удалось загрузить', 'Сервер не ответил. Данные не изменены — попробуйте ещё раз.', 'Повторить'] : o.empty;
  add(F({ n: 'state', w: 'fill', gap: 10, p: [0, 16], align: 'CENTER' }, circle(icon, { s: 72, i: 30 }), center(t, 'title/medium'), center(sub, 'body/small', P.hint), action ? btn(action, 'primary', { w: 'hug' }) : null));
  return f;
}
// Places [[id, frame, note?, states?]] as a new row under the section content; notes are red text under the frame.
async function drop(secId, items) {
  await Promise.all(PEND.splice(0));
  const s = await figma.getNodeByIdAsync(secId);
  const flat = [];
  for (const [id, f, note_] of items) { const o = overflow(f); if (o > 0) f.resize(390, f.height + o); flat.push({ id, f, note: note_ }); }
  const names = flat.map((x) => x.f.name);
  for (const c of s.children.slice()) if ((names.includes(c.name) && !flat.some((x) => x.f.id === c.id)) || (c.type === 'TEXT' && names.some((n) => c.name === 'note ' + n))) c.remove();
  const mine = flat.map((x) => x.f.id);
  let y = s.children.filter((c) => !mine.includes(c.id)).reduce((m, c) => Math.max(m, c.y + c.height), 0) + 120;
  let x = 80, rowH = 0, k = 0;
  const out = [];
  for (const it of flat) {
    if (k === 8) { y += rowH + 100; x = 80; rowH = 0; k = 0; }
    s.appendChild(it.f); it.f.x = x; it.f.y = y; let h = it.f.height;
    if (it.note) { const t = T('Не реализовано: ' + it.note, 'body/small', 'danger', { w: 390, n: 'note ' + it.f.name }); await Promise.all(PEND.splice(0)); t.name = 'note ' + it.f.name; s.appendChild(t); t.x = x; t.y = y + h + 12; h += 12 + t.height; }
    rowH = Math.max(rowH, h); x += 470; k++;
    out.push({ id: it.id, name: it.f.name, nodeId: it.f.id });
  }
  const size = s.children.reduce((m, c) => [Math.max(m[0], c.x + c.width + 80), Math.max(m[1], c.y + c.height + 80)], [2400, 1200]);
  s.resizeWithoutConstraints(size[0], size[1]);
  let top = 0;
  for (const other of page.children.filter((c) => c.type === 'SECTION' && c.name !== 'Local components').sort((a, b) => a.y - b.y)) { other.y = top; top += other.height + 200; }
  return out;
}
return { P, PEND, W, paint, F, H, T, N, I, tint, circle, photo, btn, status, phone, card, row, col2, tile, touch, pill, title, wordmark, header, seg, domain, filters, nav, bar, screen, fact, menu, divider, list, note, steps, map, input, heroBox, center, between, art, logo, radio, call, soft, overlay, sk, skeleton, stateOf, drop, overflow, page };
}

async function batch1(K) {
const { P, F, H, T, I, btn, card, row, col2, tile, pill, title, header, seg, domain, screen, menu, list, note, steps, touch, between, center, stateOf, drop } = K;
const BE = '32:1488';
const week = () => row({ n: 'week', gap: 3 }, [['Пн', '28', '4'], ['Вт', '29', '3'], ['Ср', '30', '5'], ['Чт', '31', '2'], ['Пт', '1', '6'], ['Сб', '2', '7'], ['Вс', '3', '—']].map(([d, n, c], k) => F({ n: k === 0 ? 'day selected' : 'day', w: 'fill', h: 62, r: 14, gap: 2, align: 'CENTER', justify: 'CENTER', fill: k === 0 ? P.acc : P.card, stroke: k === 0 ? undefined : P.line }, T(d, 'body/small', k === 0 ? P.on : P.hint), T(n, 'title/medium', k === 0 ? P.on : P.ink), T(c, 'body/small', k === 0 ? P.on : P.hint))));
const visit = (time, dur, name, hall, st, tone = 'ok') => card({ n: 'visit card', p: 12 }, row({ align: 'CENTER' }, F({ w: 48, gap: 2 }, T(time, 'label/large'), T(dur, 'body/small', P.hint)), col2(name, hall), pill(st, tone)));
const cal = (id, name, sel, body) => screen(id, name, { nav: 2, beauty: true, header: header('Календарь'), body: [domain(1), seg(['День', 'Неделя', 'Месяц'], sel), body] });
const s3 = cal('PR-BE-003', 'Calendar week', 1, [week(), title('Пн, 28 декабря'), visit('10:00', '90 м', 'Женская стрижка', 'Зал 1', 'Принята'), visit('12:00', '150 м', 'Окрашивание + укладка', 'Зал 1', 'Назначена', 'wait'), visit('16:00', '60 м', 'Укладка', 'Зал 1', 'Принята'), title('Вт, 29 декабря'), visit('11:00', '60 м', 'Женская стрижка', 'Зал 1', 'Принята'), visit('13:30', '150 м', 'Окрашивание', 'Зал 2', 'Принята')]);
const counts = ['', '6 зап.', '4 зап.', '2 зап.', '4 зап.', '5 зап.', '', '3 зап.', '6 зап.', '4 зап.', '2 зап.', '4 зап.', '5 зап.', '', '3 зап.', '6 зап.', '4 зап.', '2 зап.', '4 зап.', '5 зап.', '', '3 зап.', '6 зап.', '4 зап.', '2 зап.', '4 зап.', '5 зап.', '', '3 зап.', '6 зап.', '4 зап.', '2 зап.', '', '', ''];
const days = ['30', ...Array.from({ length: 31 }, (_, k) => String(k + 1)), '1', '2', '3'];
const monthGrid = card({ p: [8, 4], gap: 2 }, row({ gap: 2 }, ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'].map((d) => center(d, 'body/small', P.hint))), [0, 1, 2, 3, 4].map((w) => row({ gap: 2 }, days.slice(w * 7, w * 7 + 7).map((d, k) => { const i = w * 7 + k, on = i === 28, out = i === 0 || i > 31; return F({ n: on ? 'day selected' : 'day', w: 'fill', h: 46, r: 12, align: 'CENTER', justify: 'CENTER', fill: on ? P.acc : undefined }, T(d, 'body/strong', on ? P.on : out ? P.hint : P.ink), counts[i] ? T(counts[i], 'body/small', on ? P.on : P.hint) : null); }))));
const s4 = cal('PR-BE-004', 'Calendar month', 2, [between(touch('chevron-left', { n: 'prev', fill: P.card }), title('Декабрь 2026')), monthGrid, title('28 декабря · 3 записи'), visit('10:00', '90 м', 'Женская стрижка', 'Зал 1', 'Принята'), visit('12:00', '150 м', 'Окрашивание + укладка', 'Зал 1', 'Назначена', 'wait')]);
const monthHead = s4.findOne((n) => n.name === 'row' && n.findOne((x) => x.name === 'prev'));
const nx = touch('chevron-right', { n: 'next', fill: P.card }); monthHead.appendChild(nx);
const summary = (st, tone) => card({}, between(T('№ BT-10482', 'body/small', P.hint), pill(st, tone)), T('Окрашивание + укладка', 'title/medium', P.ink, { w: 'fill' }), T('Пн, 28 декабря · 12:00–14:30 · 150 мин\nСтудия «Лаванда», ул. Примерная, 10', 'body/small', P.hint, { w: 'fill' }));
const flow = (k) => steps(['Назначена', 'Принята', 'Пришёл', 'Идёт', 'Готово'], k);
const services = () => list(menu('star', 'Окрашивание корней', '120 мин + 15 мин буфер', T('от 24 000 ₸', 'label/large')), menu('star', 'Укладка', '30 мин', T('8 000 ₸', 'label/large')));
const chat = () => card({ p: [8, 14] }, menu('chat', 'Чат по записи', 'Клиент салона · 1 новое сообщение'));
const det = (id, name, st, tone, k, mid, bar) => screen(id, name, { nav: 1, beauty: true, header: header('Запись', { back: true }), body: [summary(st, tone), flow(k), mid], bar });
const s6 = det('PR-BE-006', 'Detail accepted', 'Принята', 'ok', 1, [services(), chat()], [btn('Клиент пришёл', 'primary', { icon: 'check' }), row({ gap: 8 }, btn('Опаздывает', 'secondary'), btn('Перенос или отмена', 'secondary')), btn('Начать услугу', 'secondary')]);
const s7 = det('PR-BE-007', 'Detail arrived', 'Клиент пришёл', 'brand', 2, [services(), note('Проверьте услуги с клиентом до начала работы.'), chat()], btn('Начать услугу'));
const s8 = det('PR-BE-008', 'Detail in progress', 'Идёт · с 12:05', 'brand', 3, [services(), card({ p: [8, 14] }, menu('plus', 'Предложить дополнение', 'Нужно согласие клиента')), chat()], btn('Завершить услугу', 'primary', { icon: 'check' }));
const kv = (a, b, strong) => between(T(a, 'body/medium', P.hint), T(b, strong ? 'label/large' : 'body/medium'));
const s9 = screen('PR-BE-009', 'Addon approval', { nav: 1, beauty: true, header: header('Дополнение', { back: true }), body: [card({}, row({ align: 'MIN' }, col2('Уход для волос', '+20 мин · +4 000 ₸'), pill('Ждём клиента', 'wait'))), card({ gap: 4 }, kv('Было', '150 мин · от 32 000 ₸'), kv('Станет', '170 мин · от 36 000 ₸', true)), note('Цена и время изменятся только после согласия клиента в приложении ZANGAR.', 'shield')], bar: btn('Отозвать предложение', 'secondary') });
const s10 = det('PR-BE-010', 'Detail completed', 'Завершена', 'brand', 5, [services(), card({ gap: 6 }, between(T('Оплата салону', 'body/medium', P.hint), pill('Ждёт подтверждения салона', 'wait')), kv('Сумма', '32 000 ₸', true)), note('Оплату принимает и подтверждает салон.', 'wallet')], null);
const e = (icon, t, sub, action) => ({ empty: [icon, t, sub, action] });
const states = (base, kind, emp) => [['loading', { kind }], ['empty', emp], ['error', {}]].map(([k, o]) => [base.name, stateOf(base, k, o)]);
const res = await drop(BE, [['PR-BE-003', s3, 'залы визитов в API отсутствуют'], ...states(s3, 'calendar', e('calendar', 'Неделя свободна', 'С 28 декабря по 3 января записей нет.')), ['PR-BE-004', s4, 'месячный вид (в приложении только день и неделя); залы визитов']]);
const res2 = await drop(BE, [...states(s4, 'calendar', e('calendar', 'В этом месяце записей нет', 'Переключите месяц, чтобы посмотреть другие даты.')), ['PR-BE-006', s6, 'отметки «Клиент пришёл» и «Опаздывает», перенос/отмена мастером, чат по записи'], ['PR-BE-007', s7, 'статус «Клиент пришёл» и чат по записи'], ['PR-BE-008', s8, 'дополнения к услуге и чат по записи'], ['PR-BE-010', s10, 'статус «ждёт подтверждения оплаты» для мастера не проверен в API']]);
const res3 = await drop(BE, [['PR-BE-009', s9, 'согласование дополнений (нет API)'], ...states(s9, 'detail', e('plus', 'Дополнений нет', 'Для этой услуги салон не настроил дополнения.', 'Назад к записи'))]);
return [...res, ...res2, ...res3];
}

async function batch2(K) {
const { P, F, H, T, I, btn, card, row, col2, pill, title, header, seg, screen, menu, list, note, steps, between, center, radio, input, overlay, stateOf, drop } = K;
const BE = '32:1488';
const summary = (st, tone) => card({}, between(T('№ BT-10482', 'body/small', P.hint), pill(st, tone)), T('Окрашивание + укладка', 'title/medium', P.ink, { w: 'fill' }), T('Пн, 28 декабря · 12:00–14:30 · 150 мин\nСтудия «Лаванда», ул. Примерная, 10', 'body/small', P.hint, { w: 'fill' }));
const base = (id, name, st, tone, extra) => screen(id, name, { nav: 1, beauty: true, header: header('Запись', { back: true }), body: [summary(st, tone), extra] });
const s11 = base('PR-BE-011', 'Late', 'Принята', 'ok');
const opt = (t, sub, on) => row({ p: [8, 0] }, col2(t, sub), radio(on));
overlay(s11, 'sheet', [title('Клиент опаздывает'), list(opt('На 10 минут', 'Успеваем', true), opt('На 20 минут', 'Нужно согласие салона', false), opt('Не знаю, когда придёт', null, false)), btn('Сообщить салону')]);
const dlg = (t, body, a, b, danger) => [T(t, 'title/large', P.ink, { w: 'fill' }), T(body, 'body/medium', P.ink, { w: 'fill' }), row({ gap: 10 }, btn(a, 'secondary'), btn(b, danger ? 'destructive' : 'primary'))];
const s12 = base('PR-BE-012', 'No show', 'Принята', 'ok');
overlay(s12, 'dialog', dlg('Отметить неявку?', 'Доступно после начала времени записи и допустимого опоздания. Салон и клиент увидят отметку.', 'Ждать', 'Неявка', true));
const s14 = base('PR-BE-014', 'Complete confirm', 'Идёт · с 12:05', 'brand', list(menu('star', 'Окрашивание корней', '120 мин + 15 мин буфер', T('от 24 000 ₸', 'label/large'))));
overlay(s14, 'dialog', dlg('Завершить услугу?', 'Клиенту придёт просьба подтвердить выполнение, салон увидит запись как завершённую.', 'Отмена', 'Завершить', false));
const s13 = screen('PR-BE-013', 'Cancel reschedule', { nav: 1, beauty: true, header: header('Перенос или отмена', { back: true }), body: [seg(['Перенести', 'Отменить'], 0), card({ gap: 2 }, T('Пн, 28 декабря · 12:00–14:30', 'label/large'), T('Окрашивание + укладка', 'body/small', P.hint)), input('Причина', 'Плохое самочувствие', { icon: 'chevron-down' }), input('Желаемая дата', '29 декабря', { icon: 'calendar' }), input('Желаемое время', '14:00', { icon: 'clock' }), input('Комментарий салону', 'Могу принять после обеда'), note('Время изменит салон после согласования с клиентом.')], bar: btn('Отправить запрос', 'primary', { icon: 'send' }) });
const s18 = screen('PR-BE-018', 'Income period', { nav: 3, beauty: true, header: header('Доход'), body: [seg(['Неделя', 'Месяц', 'Период'], 2), card({ gap: 2 }, T('Ваше вознаграждение', 'body/small', P.hint), T('412 000 ₸', 'headline/medium'))] });
const days = ['30', ...Array.from({ length: 31 }, (_, k) => String(k + 1)), '1', '2', '3'];
const grid = card({ p: [8, 4], gap: 0 }, row({ gap: 2 }, ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'].map((d) => center(d, 'body/small', P.hint))), [0, 1, 2, 3, 4].map((w) => row({ gap: 2 }, days.slice(w * 7, w * 7 + 7).map((d, k) => { const i = w * 7 + k, on = i === 28; return F({ n: on ? 'day selected' : 'day', w: 'fill', h: 40, r: 12, align: 'CENTER', justify: 'CENTER', fill: on ? P.acc : undefined }, T(d, 'body/strong', on ? P.on : (i === 0 || i > 31) ? P.hint : P.ink)); }))));
overlay(s18, 'sheet', [title('Период'), row({ gap: 8 }, input('С', '1 декабря', { icon: 'calendar' }), input('По', '28 декабря', { icon: 'calendar' })), grid, btn('Применить')]);
return await drop(BE, [['PR-BE-011', s11, 'отметка об опоздании (нет API)'], ['PR-BE-012', s12, 'неявка отмечается только салоном (ZANGAR Business), у мастера нет API'], ['PR-BE-013', s13, 'запрос переноса/отмены мастером (нет API)'], ['PR-BE-013s', stateOf(s13, 'loading', { kind: 'form' })], ['PR-BE-013s', stateOf(s13, 'error')], ['PR-BE-014', s14], ['PR-BE-018', s18, 'расчёт вознаграждения и выбор периода (нет правил выплат и API)']]);
}

async function batch3(K) {
const { P, F, H, T, I, btn, card, row, col2, tile, pill, title, header, screen, menu, list, note, between, center, input, circle, photo, stateOf, drop } = K;
const BE = '32:1488';
const s20 = screen('PR-BE-020', 'Profile edit', { beauty: true, header: header('Мои данные', { back: true }), body: [F({ n: 'avatar edit', w: 'fill', gap: 8, align: 'CENTER' }, circle('camera', { s: 96, i: 30 }), T('Изменить фото', 'label/large', P.acc)), input('Имя', 'Мадина Ж.'), input('Специализация', 'Колорист', { icon: 'chevron-down' }), input('Опыт', '6 лет', { icon: 'chevron-down' }), input('О себе', 'Сложное окрашивание и уход'), input('Телефон', '+7 7•• ••• •• 24', { icon: 'lock' }), note('Изменения профиля видит салон. Номер телефона меняется через вход.')], bar: btn('Сохранить') });
const cell = () => photo(114, 114, 14, { fill: P.soft });
const add = F({ n: 'add photo', w: 114, h: 114, r: 14, stroke: P.acc, align: 'CENTER', justify: 'CENTER', gap: 4 }, I('plus', P.acc, 24), T('Добавить', 'label/badge', P.acc)); add.dashPattern = [6, 4];
const s21 = screen('PR-BE-021', 'Portfolio', { nav: 4, beauty: true, header: header('Портфолио', { back: true }), body: [F({ n: 'grid', w: 'fill', gap: 8 }, row({ gap: 8 }, cell(), cell(), cell()), row({ gap: 8 }, cell(), cell(), cell()), row({ gap: 8 }, cell(), cell(), add)), note('Публикуйте фото только с согласия клиента и без лиц.', 'shield')] });
const svc = (n, m, p) => menu('star', n, m, T(p, 'label/large'));
const s22 = screen('PR-BE-022', 'Services', { nav: 4, beauty: true, header: header('Мои услуги', { back: true }), body: [list(svc('Окрашивание корней', '120 мин', 'от 28 000 ₸'), svc('Женская стрижка', '60 мин', '7 000 ₸'), svc('Укладка', '30 мин', '8 000 ₸'), svc('Тонирование', '90 мин', 'от 18 000 ₸')), note('Список, цены и длительность настраивает салон.', 'lock')] });
const review = (stars, date, service, text_) => { const s = T(stars, 'body/medium', P.hint, { w: 'fill' }); K.PEND.push(Promise.all(K.PEND.slice()).then(() => s.setRangeFills(0, stars.length, K.paint('prim:orange/450')))); return card({ n: 'review', gap: 4 }, between(s, T(date, 'body/small', P.hint)), T(service, 'label/large'), T(text_, 'body/medium', P.ink, { w: 'fill' })); };
const big = T('4,9', 'headline/medium');
const st = T('★★★★★', 'body/medium', P.ink); K.PEND.push(Promise.all(K.PEND.slice()).then(() => st.setRangeFills(0, 5, K.paint('prim:orange/450'))));
const s24 = screen('PR-BE-024', 'Reviews', { nav: 4, beauty: true, header: header('Отзывы', { back: true }), body: [card({}, row({}, big, F({ w: 'fill', gap: 2 }, st, T('38 отзывов', 'body/small', P.hint)))), review('★★★★★', '26 декабря', 'Окрашивание корней', 'Цвет получился ровным, всё вовремя.'), review('★★★★★', '21 декабря', 'Укладка', 'Держалась весь вечер.'), review('★★★★☆', '19 декабря', 'Женская стрижка', 'Понравилось, но немного задержались с началом.')] });
const readAll = H({ n: 'read all', h: 48, justify: 'CENTER' }, T('Прочитать все', 'label/badge', P.acc));
const s25 = screen('PR-BE-025', 'Notifications', { beauty: true, header: header('Уведомления', { back: true, rightNode: readAll }), body: [list(menu('calendar', 'Новая запись BT-10482', 'Окрашивание · 2 мин назад', pill('Новое')), menu('send', 'Запись перенесена', 'BT-10460 · вчера, 11:05'), menu('close', 'Клиент отменил запись', 'BT-10447 · вчера, 18:20'), menu('star', 'Новый отзыв', 'Укладка · 21 дек'))] });
const s26 = screen('PR-BE-026', 'Invite', { beauty: true, header: header('Приглашение', { right: null }), body: [card({ gap: 8, align: 'CENTER' }, circle('home', { s: 76, i: 32, r: 20 }), center('Студия «Лаванда»', 'title/medium'), center('Алматы, ул. Примерная, 10', 'body/small', P.hint), pill('Приглашает вас мастером')), list(menu('user', 'Имя в салоне', 'Мадина Ж.', null), menu('star', 'Услуги', '4 услуги', null), menu('clock', 'Действует до', '4 января 2027', null)), note('Салон увидит ваше имя, график и записи. Отключиться можно через салон.', 'shield')], bar: [btn('Принять приглашение', 'primary', { icon: 'check' }), btn('Отклонить', 'secondary')] });
const e = (icon, t, sub, action) => ({ empty: [icon, t, sub, action] });
const states = (id, base, kind, emp) => [['loading', { kind }], emp && ['empty', emp], ['error', {}]].filter(Boolean).map(([k, o]) => [id, stateOf(base, k, o)]);
const r1 = await drop(BE, [['PR-BE-020', s20, 'редактирование профиля и фото мастера (нет API)'], ...states('s', s20, 'form', null), ['PR-BE-021', s21, 'портфолио мастера (нет API)'], ...states('s', s21, 'list', e('image', 'Портфолио пустое', 'Добавьте примеры работ — клиенты увидят их при выборе мастера.', 'Добавить фото'))]);
const r2 = await drop(BE, [['PR-BE-022', s22, 'список услуг мастера (нет GET /pro/services)'], ...states('s', s22, 'list', e('star', 'Услуги не назначены', 'Салон ещё не выбрал услуги, которые вы выполняете.', 'Написать администратору')), ['PR-BE-024', s24], ...states('s', s24, 'list', e('star', 'Отзывов пока нет', 'Отзывы появятся после завершённых визитов и модерации.'))]);
const r3 = await drop(BE, [['PR-BE-025', s25, 'уведомление о новом отзыве'], ...states('s', s25, 'list', e('bell', 'Уведомлений нет', 'Здесь появятся назначения и изменения записей.')), ['PR-BE-026', s26, 'карточка приглашения с «Принять/Отклонить» (в приложении — ввод одноразового кода салона)'], ...states('s', s26, 'detail', e('inbox', 'Приглашений нет', 'Попросите администратора салона пригласить ваш номер.', 'Обновить'))]);
return [...r1, ...r2, ...r3].filter((x) => x.id !== 's');
}

async function batch4(K) {
const { P, F, H, T, N, I, btn, phone, status, card, row, col2, tile, center, art, logo, circle, touch, wordmark, note, drop } = K;
const HS = '32:1487';
const brand = () => F({ n: 'brand', w: 'fill', gap: 2, align: 'CENTER' }, wordmark(), T('Home Services', 'body/small', P.hint));
const s1 = phone('PR-HS-001 · Splash Screen', { p: [0, 16], body: F({ n: 'splash', w: 'fill', h: 'fill', gap: 16, align: 'CENTER', justify: 'CENTER' }, logo(180), T('ZANGAR', 'headline/medium', P.ink), T('P R O', 'title/medium', P.acc)) });
const lang = (t, on) => H({ n: 'language', h: 48, p: [0, 16], r: 24, justify: 'CENTER', fill: on ? P.soft : undefined }, T(t, 'label/large', on ? P.acc : P.hint));
const pi = N('PhoneInput', { State: 'Default' }, { Label: 'Номер телефона', 'Show helper': false }, { w: 'fill' });
const s2 = phone('PR-HS-002 · Вход по номеру телефона', { head: [status()], gap: 16, p: [32, 20, 20, 20], body: [F({ w: 'fill', gap: 8, align: 'CENTER' }, logo(80), brand()), T('Вход в аккаунт', 'headline/medium', P.ink, { w: 'fill' }), T('Введите номер телефона, чтобы войти или создать аккаунт в ZANGAR Pro.', 'body/large', P.hint, { w: 'fill' }), pi, btn('Продолжить'), F({ n: 'spacer', w: 'fill', h: 'fill' }), H({ w: 'fill', justify: 'CENTER', gap: 4 }, lang('Русский', true), lang('Қазақша'), lang('English'))] });
const otp = N('OTPInput', { State: 'Default' }, { 'Show helper': false }, {});
const s3 = phone('PR-HS-003 · Подтверждение шестизначного SMS-кода', { head: [status()], gap: 18, p: [8, 20, 20, 20], body: [H({ w: 'fill', gap: 12 }, touch('arrow-left', { n: 'back' }), F({ w: 'fill', align: 'CENTER' }, brand()), F({ w: 48, h: 1 })), T('Подтвердите номер телефона', 'headline/medium', P.ink, { w: 'fill' }), T('Мы отправили SMS-код на ваш номер телефона. Введите 6-значный код из сообщения.', 'body/large', P.hint, { w: 'fill' }), F({ w: 'fill', align: 'CENTER' }, otp), btn('Подтвердить'), center('Не получили код?', 'body/medium', P.hint), center('Отправить код ещё раз', 'label/large', P.acc), F({ w: 'fill', align: 'CENTER' }, H({ n: 'own phone', p: [12, 20], gap: 8, r: 24, fill: P.soft }, I('phone', P.acc, 18), T('+7 707 *** ** 45', 'label/large')))] });
const account = (id, name, icon, label, t, body, extras, bottom) => phone(id + ' · ' + name, { head: [status()], gap: 14, p: [8, 20, 16, 20], body: [brand(), art(icon, label, 190), center(t, 'headline/medium'), center(body, 'body/large', P.hint), extras, F({ n: 'spacer', w: 'fill', h: 'fill' }), bottom] });
const help = () => card({ fill: P.soft, stroke: undefined }, row({}, I('chat', P.acc, 28), col2('Нужна помощь?', 'Свяжитесь с поддержкой', { sc: P.acc }), I('chevron-right', P.hint, 20)));
const sp = N('Spinner', { Size: '48' }, {}, {});
const s5 = account('PR-HS-005', 'Ожидание подключения к компании', 'clock', 'Иллюстрация: мастер ждёт компанию', 'Ожидание подключения', 'Компания ещё не подключила ваш аккаунт', [F({ w: 'fill', align: 'CENTER' }, sp), center('Мы сообщим вам, когда компания предоставит доступ к ZANGAR Pro.', 'body/medium', P.hint)], help());
const s6 = account('PR-HS-006', 'Мастер успешно подключён к компании', 'check', 'Иллюстрация: рукопожатие', 'Вы подключены\nк компании', 'Теперь вы работаете в составе компании и можете использовать все возможности ZANGAR Pro.', [card({}, row({}, tile('home', { s: 56 }), col2('Компания «ДомСервис»', 'Проверенная компания')))], btn('Перейти в приложение'));
const s7 = account('PR-HS-007', 'Аккаунт не привязан к компании', 'block', 'Иллюстрация: компания не привязана', 'Аккаунт не привязан\nк компании', 'Ваш аккаунт ещё не подключён к компании в ZANGAR. Подключение мастеров выполняется через приложение ZANGAR Control администратором компании.', [card({ fill: P.soft, stroke: undefined }, row({ align: 'MIN' }, I('info', P.acc, 24), col2('Важно знать', '• Подключение выполняет компания через ZANGAR Control.\n• Самостоятельно выбрать или подключиться к компании нельзя.', { sc: P.ink })))], F({ w: 'fill', gap: 8 }, btn('Проверить подключение'), btn('Обратиться в поддержку', 'secondary')));
const s8 = account('PR-HS-008', 'Доступ к аккаунту ограничен', 'lock', 'Иллюстрация: замок', 'Доступ к аккаунту\nограничен', 'Временно ограничен доступ к вашему аккаунту. Это может быть связано с проверкой данных или нарушением правил платформы.', [card({ fill: P.soft, stroke: undefined }, row({ align: 'MIN' }, I('info', P.acc, 24), col2('Что делать?', 'Обратитесь в поддержку, чтобы узнать подробности и решить вопрос.', { sc: P.ink })))], btn('Обратиться в поддержку', 'primary', { icon: 'chat' }));
const s9 = account('PR-HS-009', 'Мастер деактивирован компанией', 'user', 'Иллюстрация: деактивированный пропуск', 'Ваш аккаунт\nдеактивирован\nкомпанией', 'Компания, с которой вы работали, деактивировала ваш аккаунт. Доступ к заказам закрыт.', [note('Для уточнения причины и дальнейших действий свяжитесь с представителем вашей компании или с поддержкой ZANGAR.')], btn('Связаться с поддержкой', 'primary', { icon: 'chat' }));
const r1 = await drop(HS, [['PR-HS-001', s1], ['PR-HS-002', s2], ['PR-HS-003', s3], ['PR-HS-005', s5], ['PR-HS-006', s6, 'отметка «Проверенная компания» (в профиле нет поля проверки)'], ['PR-HS-007', s7, 'отдельный экран по макету (в приложении — упрощённое состояние «Аккаунт мастера не привязан»)'], ['PR-HS-008', s8], ['PR-HS-009', s9]]);
for (const x of r1) await (await figma.getNodeByIdAsync(x.nodeId)).screenshot({ scale: 0.4 });
return r1;
}

async function batch5(K) {
const { P, F, H, T, N, I, btn, screen, header, wordmark, card, row, col2, tile, touch, pill, title, between, center, art, circle, note, filters, seg, soft, radio, drop } = K;
const HS = '32:1487';
const fit = (f) => { f.itemSpacing = 4; for (const c of f.children) c.paddingLeft = c.paddingRight = 9; return f; };
const avail = (t) => H({ n: 'availability pill', h: 48, p: [0, 14], gap: 8, r: 24, fill: P.card, stroke: P.line }, F({ w: 8, h: 8, r: 99, fill: 'successFg' }), T(t, 'label/badge'), I('chevron-down', P.hint, 16));
const top = () => header(wordmark());
const kpi = (icon, n, label, on) => F({ n: 'stat', w: 'fill', p: 10, gap: 4, r: 14, fill: on ? P.acc : P.soft, align: 'CENTER' }, H({ gap: 8 }, I(icon, on ? P.on : P.acc, 20), T(n, 'headline/small', on ? P.on : P.ink)), T(label, 'body/small', on ? P.on : P.ink));
const compact = (icon, no, name, addr, time, st, tone) => card({ p: 12 }, row({ align: 'MIN' }, I(icon, P.acc, 22), F({ w: 'fill', gap: 2 }, between(T(no, 'label/large'), pill(st, tone)), T(name, 'body/strong', P.ink, { w: 'fill' }), between(H({ gap: 4 }, I('map-pin', P.hint, 14), T(addr, 'body/small', P.hint)), H({ gap: 4 }, I('clock', P.hint, 14), T(time, 'body/small', P.hint))))));
const s11 = screen('PR-HS-011', 'Сводка заказов за сегодня', { nav: 0, header: top(), body: [row({ align: 'CENTER' }, F({ w: 'fill', gap: 2 }, T('Заказы сегодня', 'headline/small'), T('Чт, 11 декабря 2026', 'body/small', P.hint)), avail('Доступен')), row({ gap: 8 }, kpi('calendar', '3', 'Назначено'), kpi('send', '1', 'В работе', true), kpi('check', '2', 'Завершено')), between(title('Сегодняшние заказы'), T('Всего: 6', 'body/small', P.hint)), compact('wrench', 'Z-100236', 'Ремонт смесителя', 'ул. Абая, 45', '10:00 – 12:00', 'В работе', 'brand'), compact('wrench', 'Z-100237', 'Установка стиральной машины', 'ул. Сатпаева, 78', '13:00 – 14:30', 'Назначен', 'brand'), compact('wrench', 'Z-100238', 'Ремонт электропроводки', 'ул. Толе би, 120', '15:00 – 17:00', 'Назначен', 'brand'), compact('check', 'Z-100234', 'Прочистка канализации', 'ул. Назарбаева, 33', '08:00 – 09:30', 'Завершён', 'ok'), card({ p: [8, 14] }, row({ h: 32 }, T('Показать все заказы', 'label/large', P.acc, { w: 'fill' }), I('chevron-right', P.hint, 20)))] });
const s13 = screen('PR-HS-013', 'Мастер недоступен для новых заказов', { nav: 0, header: top(), gap: 16, body: [T('Вы недоступны', 'headline/medium', P.ink, { w: 'fill' }), T('Сейчас вы не принимаете новые заказы', 'body/large', P.hint, { w: 'fill' }), art('calendar', 'Иллюстрация: календарь с запретом', 260), note('Недоступен для новых заказов. Новые заказы не будут назначаться.', 'block', 'wait'), btn('Стать доступным', 'primary', { icon: 'send' })] });
const s14 = screen('PR-HS-014', 'Новый назначенный заказ — уведомление', { nav: 0, header: top(), body: [row({ align: 'CENTER' }, F({ w: 'fill', gap: 8 }, T('Здравствуйте,\nАсан!', 'headline/small', P.ink, { w: 'fill' }), avail('Доступен для заказов')), N('Avatar', { Size: '64', Content: 'initials' }, { Initials: 'А' })), row({ n: 'new order banner', p: 16, r: 16, fill: P.acc }, I('bell', P.on, 40), F({ w: 'fill', gap: 2 }, T('Новый заказ', 'title/large', P.on), T('Вам назначен новый заказ.\nПроверьте детали и примите его.', 'body/small', P.on, { w: 'fill' }))), card({}, between(pill('Назначен вам'), T('№ Z-100042', 'body/small', P.hint)), row({}, tile('wrench'), col2('Ремонт сантехники', 'Устранение протечки, замена фитинга')), row({}, I('map-pin', P.acc, 18), T('г. Алматы, ул. Сатпаева, 90, кв. 24', 'body/medium', P.ink, { w: 'fill' }), I('chevron-right', P.hint, 18)), row({}, I('calendar', P.acc, 18), T('Сегодня, 11 декабря', 'body/medium', P.ink, { w: 'fill' })), row({}, I('clock', P.acc, 18), T('14:00 – 16:00 (≈ 2 ч)', 'body/medium', P.ink, { w: 'fill' })), btn('Принять заказ', 'primary', { icon: 'check' }), btn('Открыть детали', 'secondary'))] });
const order = (no, name, client, addr, date, time, st, tone, on) => card({ p: 12, fill: on ? P.soft : P.card }, between(T(no, 'label/large'), pill(st, tone)), row({ align: 'CENTER' }, F({ w: 'fill', gap: 2 }, T(name, 'body/strong', P.ink, { w: 'fill' }), T(client, 'body/small', P.hint), T(addr, 'body/small', P.hint)), F({ gap: 2 }, T(date, 'body/small'), T(time, 'body/small', P.hint)), I('chevron-right', P.hint, 18)));
const search = N('SearchField', { State: 'Default' }, {}, { w: 'fill' });
const ph = search.findOne((n) => n.type === 'TEXT');
if (ph) { for (const seg_ of ph.getStyledTextSegments(['fontName'])) await figma.loadFontAsync(seg_.fontName); ph.characters = 'Поиск по номеру, услуге или адресу'; }
const s16 = screen('PR-HS-016', 'Все заказы', { nav: 1, header: header('Все заказы'), gap: 10, body: [fit(filters(['Все 12', 'Новые 2', 'Активные 3', 'История 7'], 0)), search, order('№ Z-10456', 'Установка смесителя', 'Иванов Сергей', 'ул. Сатпаева, 28, кв. 56', 'Сегодня, 21 янв.', '14:00 – 15:30', 'Новый', 'brand', true), order('№ Z-10453', 'Ремонт стиральной машины', 'Айдарова Алия', 'пр. Абая, 102, кв. 17', 'Сегодня, 21 янв.', '10:00 – 13:00', 'В работе', 'ok'), order('№ Z-10447', 'Прочистка канализации', 'Касымов Ерлан', 'ул. Толе би, 45, кв. 8', 'Сегодня, 21 янв.', '16:00 – 18:00', 'В пути', 'brand'), order('№ Z-10432', 'Замена розетки', 'Нурланова Динара', 'ул. Аль-Фараби, 12, кв. 24', 'Вчера, 20 янв.', '11:00 – 12:30', 'Завершён', 'bad')] });
const active = (no, name, client, time, addr, st, tone, action, icon, style) => card({ n: 'active order', p: 12, gap: 6 }, between(pill(st, tone), T(no, 'body/small', P.hint)), row({}, F({ w: 'fill', gap: 2 }, T(name, 'label/large', P.ink, { w: 'fill' }), T(client, 'body/small', P.hint), T(time, 'body/small', P.hint), T(addr, 'body/small', P.hint)), I('chevron-right', P.hint, 18)), btn(action, style || 'primary', { icon }));
const s18 = screen('PR-HS-018', 'Активные заказы', { nav: 1, header: header('Активные заказы', { back: true }), gap: 10, body: [fit(filters(['Все заказы', 'Новые 3', 'Активные 3', 'История'], 2)), T('Активных заказов: 3', 'body/small', P.hint), active('#Z-10842', 'Ремонт стиральной машины', 'Айдр Нурланов', 'Сегодня, 10:00 – 12:00', 'ул. Абая, 45, кв. 23', 'В пути', 'brand', 'Открыть маршрут', 'send'), active('#Z-10837', 'Установка смесителя', 'Динара Сатпаева', 'Сегодня, 12:30 – 14:00', 'пр. Сейфуллина, 102, оф. 5', 'На месте', 'ok', 'Начать работу', 'send'), active('#Z-10829', 'Ремонт электропроводки', 'Ерлан Касымов', 'Сегодня, 14:00 – 16:00', 'ул. Толе би, 78, кв. 12', 'В работе', 'wait', 'Завершить работу', 'check', 'secondary')] });
const chipx = (t, on) => H({ n: on ? 'chip selected' : 'chip', h: 40, p: [0, 14], gap: 6, r: 12, justify: 'CENTER', fill: on ? P.acc : P.soft }, on ? I('check', P.on, 14) : null, T(t, 'label/badge', on ? P.on : P.ink));
const sort = (t, on) => row({ h: 28 }, radio(on), T(t, 'body/medium', P.ink, { w: 'fill' }));
const s20 = screen('PR-HS-020', 'Фильтрация заказов', { nav: 1, header: header('Фильтрация заказов', { back: true, sub: 'Настройте фильтры, чтобы быстро найти заказы.' }), body: [card({}, title('Статус заказа'), F({ d: 'H', w: 'fill', gap: 8, wrap: true }, chipx('Все'), chipx('Новые', true), chipx('Активные'), chipx('Завершённые'), chipx('Отменённые'))), card({}, title('Период'), F({ d: 'H', w: 'fill', gap: 8, wrap: true }, chipx('Все'), chipx('Сегодня', true), chipx('Завтра'), chipx('7 дней'))), card({}, title('Сортировка'), sort('Сначала новые', true), sort('Сначала ближайшие по времени', false))], bar: [btn('Применить'), btn('Сбросить', 'secondary')] });
const info = (icon, label, value, extra) => row({ align: 'CENTER' }, I(icon, P.acc, 22), F({ w: 'fill', gap: 2 }, T(label, 'body/small', P.hint), T(value, 'label/large', P.ink, { w: 'fill' })), extra);
const line = () => F({ n: 'divider', w: 'fill', h: 1, fill: P.line });
const s22 = screen('PR-HS-022', 'Подтверждение назначения', { nav: 1, header: header('Назначен новый заказ', { back: true }), body: [T('Вам назначен заказ. Ознакомьтесь с деталями и подтвердите, что готовы его выполнить.', 'body/medium', P.hint, { w: 'fill' }), card({ gap: 12 }, row({ align: 'MIN' }, tile('wrench', { s: 56, i: 28 }), col2('Установка смесителя', 'Заказ №4587 · Сантехнические работы', { ts: 'title/medium' }), pill('Новый')), line(), info('map-pin', 'Адрес клиента', 'г. Алматы, ул. Абая, 150, кв. 32', I('chevron-right', P.hint, 18)), info('calendar', 'Дата и время', 'Сегодня, 15 января · 14:00 – 16:00'), info('list', 'Заметки клиента', 'Заменить старый смеситель на новый. Новый смеситель уже куплен, лежит на месте.'), btn('Принять заказ', 'primary', { icon: 'check' }), btn('Отказаться', 'secondary'))] });
const s25 = screen('PR-HS-025', 'Отменённый заказ', { nav: 1, header: header('Детали заказа', { back: true }), body: [row({ n: 'cancel banner', p: 14, r: 16, fill: 'neutralBg' }, I('block', 'danger', 30), col2('Заказ отменён', 'Этот заказ больше не активен и не требует дальнейших действий.', { c: 'danger', sc: P.ink })), between(T('№ ZG-7842', 'label/large'), T('Отменён 16 янв 2025, 14:28', 'body/small', P.hint)), card({ gap: 12 }, row({}, tile('wrench'), col2('Установка смесителя', 'Сантехнические работы')), line(), info('map-pin', 'Адрес клиента', 'г. Алматы, ул. Абая, 156, кв. 42'), info('calendar', 'Дата и время (план)', '16 янв 2025, 15:00'), note('Причина отмены: отменено клиентом'), info('user', 'Клиент', 'Ерлан С.')), btn('Вернуться к заказам', 'secondary', { icon: 'arrow-left' })] });
const res = await drop(HS, [['PR-HS-011', s11], ['PR-HS-013', s13], ['PR-HS-014', s14], ['PR-HS-016', s16], ['PR-HS-018', s18], ['PR-HS-020', s20, 'фильтр по типу услуги и сортировка по расстоянию (нет данных в API)'], ['PR-HS-022', s22, 'ориентировочная стоимость (нет цены в заказе мастера)'], ['PR-HS-025', s25, 'телефон клиента и кнопки связи на отменённом заказе не показываются (номер скрыт по правилам безопасности)']]);
return res;
}

async function batch6(K) {
const { P, F, H, T, N, I, btn, screen, header, card, row, col2, tile, pill, title, between, center, art, circle, note, steps, map, input, radio, call, soft, drop } = K;
const HS = '32:1487';
const info = (icon, label, value, extra, sub) => row({ align: 'CENTER' }, I(icon, P.acc, 22), F({ w: 'fill', gap: 1 }, T(label, 'body/small', P.hint), T(value, 'label/large', P.ink, { w: 'fill' }), sub ? T(sub, 'body/small', P.hint) : null), extra);
const line = () => F({ n: 'divider', w: 'fill', h: 1, fill: P.line });
const orderTop = (st, tone, sub) => between(F({ gap: 2 }, T('Заказ №12458', 'title/medium'), T(sub || 'Ремонт смесителя', 'body/medium')), pill(st, tone));
const h = (t, more) => header(t, { back: true, right: more ? 'more' : 'bell' });
const s26 = screen('PR-HS-026', 'Адрес клиента на карте', { nav: 1, header: h('Адрес клиента на карте', true), gap: 8, body: [card({ gap: 4 }, orderTop('В работе'), T('Сегодня, 14:00 – 16:00', 'body/small', P.hint)), map(160, '4,7 км · 16 мин'), card({}, info('map-pin', 'Адрес клиента', 'ул. Абая, 102, кв. 34', soft('Копировать'))), card({ p: [8, 14] }, info('user', 'Клиент', 'Алия Н.', call())), card({}, info('list', 'Комментарий клиента', 'Протекает смеситель на кухне, нужен ремонт или замена.'))], bar: btn('Построить маршрут', 'primary', { icon: 'send' }) });
const s28 = screen('PR-HS-028', 'Подтверждение выезда', { nav: 1, header: h('Подтвердите выезд', true), body: [center('Вы готовы выехать к клиенту?', 'title/medium'), art('send', 'Иллюстрация: автомобиль и маршрут', 140), card({}, orderTop('Принят'), line(), info('map-pin', 'Адрес клиента', 'ул. Абая, 102, кв. 34'), info('calendar', 'Запланированное время', 'Сегодня, 14:00 – 16:00'), info('send', 'Расстояние и время в пути', '4,7 км · ≈ 16 мин', soft('Маршрут')))], bar: [btn('Подтвердить выезд', 'primary', { icon: 'send' }), btn('Отмена', 'secondary')] });
const s30 = screen('PR-HS-030', 'Подтверждение прибытия', { nav: 1, header: h('Подтверждение прибытия'), body: [art('map-pin', 'Иллюстрация: прибытие к клиенту', 160), card({}, orderTop('В пути'), line(), info('map-pin', 'Адрес клиента', 'ул. Абая, 102, кв. 34', soft('Карта')), info('calendar', 'Запланированное время', 'Сегодня, 14:00 – 16:00'), info('user', 'Клиент', 'Алия Н.', call()))], bar: [btn('Подтвердить прибытие', 'primary', { icon: 'map-pin' }), btn('Я ещё в пути', 'secondary')] });
const s31 = screen('PR-HS-031', 'Статус «На месте»', { nav: 1, header: h('Заказ №12458'), body: [row({ n: 'on site hero', p: 14, r: 16, fill: P.soft }, circle('map-pin', { s: 72, i: 34, fill: P.card }), col2('На месте', 'Вы прибыли к клиенту.\nМожно начинать работы.', { ts: 'title/large' })), card({ gap: 12 }, info('wrench', 'Сантехника', 'Ремонт смесителя', pill('На месте', 'ok')), line(), info('user', 'Клиент', 'Алия Н.', call()), line(), info('map-pin', 'Адрес', 'ул. Абая, 102, кв. 34', soft('На карте')), line(), info('calendar', 'Назначенное время', 'Сегодня, 14:00 – 16:00'), line(), info('list', 'Комментарий клиента', 'Протекает смеситель на кухне, нужен ремонт или замена.'))], bar: btn('Начать выполнение работ', 'primary', { icon: 'send' }) });
const s32 = screen('PR-HS-032', 'Начало выполнения работ', { nav: 1, header: h('Начало выполнения работ', true), body: [card({}, orderTop('На месте', 'ok'), steps(['Принят', 'В пути', 'На месте', 'В работе', 'Готово'], 2)), card({ gap: 12 }, row({ align: 'MIN' }, tile('wrench'), col2('Задача', 'Протекает смеситель на кухне, нужен ремонт или замена.')), line(), info('map-pin', 'Адрес клиента', 'ул. Абая, 102, кв. 34', soft('На карте')), line(), info('user', 'Клиент', 'Алия Н.', call()), line(), info('calendar', 'Запланированное время', 'Сегодня, 14:00 – 16:00'), line(), info('list', 'Примечание клиента', 'Удобно начать сразу, есть доступ к кухне.'))], bar: btn('Начать выполнение работ', 'primary', { icon: 'send' }) });
const s34 = screen('PR-HS-034', 'Информация о клиенте и связь с ним', { nav: 1, header: h('О клиенте', true), body: [card({ gap: 12 }, row({}, N('Avatar', { Size: '64', Content: 'initials' }, { Initials: 'АН' }), col2('Алия Н.', 'Клиент', { ts: 'title/large' })), row({ gap: 8 }, btn('Позвонить', 'secondary', { icon: 'phone' }), btn('Написать', 'primary', { icon: 'chat' }))), card({}, info('map-pin', 'Адрес заказа', 'ул. Абая, 102, кв. 34', soft('На карте'), 'Алматы')), card({ gap: 12 }, title('Информация о заказе'), between(T('Заказ №12458', 'label/large'), pill('В работе')), info('wrench', 'Услуга', 'Ремонт смесителя'), info('calendar', 'Время', 'Сегодня, 14:00 – 16:00'), info('list', 'Комментарий клиента', 'Протекает смеситель на кухне, нужен ремонт или замена.'))] });
const reason = (t, on) => row({ n: 'reason', h: 40, p: [0, 12], r: 10, fill: on ? P.soft : P.card, stroke: on ? P.acc : P.line }, radio(on), T(t, 'body/small', P.ink, { w: 'fill' }));
const s35 = screen('PR-HS-035', 'Возникла проблема при выполнении заказа', { nav: 1, header: h('Сообщить о проблеме'), gap: 8, body: [card({ gap: 2 }, pill('Активный заказ'), T('№ ZG-10458 · Сантехника · Ремонт смесителя', 'label/large', P.ink, { w: 'fill' }), T('Сегодня, 14:00 – 16:00 · ул. Абая, 45, кв. 27', 'body/small', P.hint)), row({ n: 'problem banner', p: 12, r: 12, fill: 'neutralBg' }, I('error', 'danger', 24), col2('Возникла проблема при выполнении заказа?', 'Опишите ситуацию, чтобы компания могла оперативно помочь.', { sc: P.ink })), title('Причина проблемы'), F({ w: 'fill', gap: 4 }, reason('Нужны дополнительные материалы', true), reason('Объём работ больше, чем в заказе'), reason('Техническая сложность (непредвиденные работы)'), reason('Нет доступа к месту работ'), reason('Другое')), input('Комментарий', 'Опишите проблему подробнее…', { placeholder: true, h: 72 }), T('0 / 500', 'body/small', P.hint, { w: 'fill', align: 'RIGHT' })], bar: [btn('Отправить запрос', 'primary', { icon: 'send' }), btn('Отмена', 'secondary')] });
const s36 = screen('PR-HS-036', 'Запрос переноса даты и времени', { nav: 1, header: header('Запрос переноса', { back: true, sub: 'Изменение даты и времени заказа', right: null }), body: [card({}, row({ align: 'MIN' }, tile('wrench'), col2('Заказ №4258', 'Установка смесителя', { ts: 'title/medium' }), pill('В работе')), info('map-pin', 'Адрес', 'г. Алматы, ул. Абая, 141, кв. 56'), info('calendar', 'Текущие дата и время', 'Сегодня, 24 янв, 14:00 – 16:00')), title('Новая дата и время'), input('Новая дата', 'Завтра, 25 янв 2025', { icon: 'chevron-right' }), input('Временной интервал', '16:00 – 18:00', { icon: 'chevron-right' }), title('Причина переноса'), input('Причина', 'Необходим дополнительный материал, который будет доступен завтра.', { h: 88 }), T('63 / 200', 'body/small', P.hint, { w: 'fill', align: 'RIGHT' })], bar: [btn('Отправить запрос', 'primary', { icon: 'send' }), btn('Отмена', 'secondary')] });
const res = await drop(HS, [['PR-HS-026', s26], ['PR-HS-028', s28], ['PR-HS-030', s30], ['PR-HS-031', s31], ['PR-HS-032', s32], ['PR-HS-034', s34, 'фото, рейтинг и число заказов клиента (нет в API)'], ['PR-HS-035', s35, 'приложение фото к сообщению о проблеме (бэкенд не принимает)'], ['PR-HS-036', s36]]);
return res;
}
