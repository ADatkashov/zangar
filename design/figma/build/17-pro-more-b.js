// Pro screens, second half (page "03 — Pro" 32:1486): PR-HS-037..088 (no 041/046/052/054..056/059/061/066/070) and
// PR-BE-027. Self-contained: does not use 08-screens-lib.js, whose section() restacks the other sections.
// One use_figma call = helpers() + one batchN() + `return await batchN();` (under 50000 characters).
// Frames live in own sections "Home Services (B)" 52:6197 and "Platform (B)" 52:6198 at x = 40000; a frame with
// the same name is replaced in place. Red notes under a frame mark what apps/zangar_pro does not implement
// (checked 2026-12-30). Helpers follow 12-pro-screens.js (violet Pro theme).
async function helpers() {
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
const paint = (t) => { const v = V(t), c = v.resolveForConsumer(page).value; return [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: c.r, g: c.g, b: c.b } }, 'color', v)]; };
const PEND = [], SZ = new Map();
const P = { bg: 'pro:background', card: 'pro:card', ink: 'pro:ink', hint: 'pro:muted', acc: 'pro:primary', soft: 'pro:primaryContainer', line: 'pro:outline', on: 'pro:onPrimary' };
const W = 'prim:white/0';
function theme(node) {
  const map = {}, prefix = 'pro/color/';
  for (const v of VARS) if (v.variableCollectionId === col('Theme').id && v.name.startsWith(prefix)) { const k = v.name.slice(prefix.length); map[va('Semantic', 'color/' + k).id] = v; }
  const light = col('Component').modes[0].modeId;
  for (const v of VARS) if (v.variableCollectionId === col('Component').id) { const x = v.valuesByMode[light]; if (x && map[x.id]) map[v.id] = map[x.id]; }
  for (const n of ['button/secondary/border', 'button/secondary/foreground', 'button/text/foreground']) map[va('Component', n).id] = V(P.acc);
  for (const n of [node, ...('findAll' in node ? node.findAll(() => true) : [])]) for (const k of ['fills', 'strokes']) {
    if (!(k in n) || !Array.isArray(n[k]) || !n[k].length) continue;
    let hit = false;
    const next = n[k].map((p) => { const id = p.boundVariables && p.boundVariables.color && p.boundVariables.color.id; if (!map[id]) return p; hit = true; const c = map[id].resolveForConsumer(page).value; return figma.variables.setBoundVariableForPaint({ ...p, color: { r: c.r, g: c.g, b: c.b } }, 'color', map[id]); });
    if (hit) n[k] = next;
  }
}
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
  if (o.opacity != null) n.opacity = o.opacity;
  SZ.set(n.id, o);
  return n;
}
const H = (o, ...k) => F({ align: 'CENTER', ...o, d: 'H' }, ...k);
const KK = /[әғқңөұүһіӘҒҚҢӨҰҮҺІ₸]/g;
function T(chars, style = 'body/medium', color, o = {}) {
  const t = figma.createText();
  t.fontName = TS[style].fontName; t.characters = String(chars); t.name = o.n || 'text';
  t.fontSize = TS[style].fontSize; t.lineHeight = TS[style].lineHeight;
  PEND.push(t.setTextStyleIdAsync(TS[style].id).then(() => { if (TS[style].fontName.family === 'Manrope') for (const m of t.characters.matchAll(KK)) t.setRangeFontName(m.index, m.index + 1, { family: 'Inter', style: 'Bold' }); if (t.characters.includes('★')) for (const m of t.characters.matchAll(/★+/g)) t.setRangeFills(m.index, m.index + m[0].length, paint('prim:orange/450')); }));
  t.fills = paint(color || P.ink);
  if (o.align) t.textAlignHorizontal = o.align;
  if (o.w) t.textAutoResize = 'HEIGHT';
  if (typeof o.w === 'number') t.resize(o.w, t.height);
  SZ.set(t.id, o);
  return t;
}
function N(name, variant = {}, props = {}, o = {}) {
  const c = COMP[name]; if (!c) throw new Error('no component ' + name);
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) || c.defaultVariant : c;
  const i = base.createInstance(); const set = {};
  for (const [k, v] of Object.entries(props)) { const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k); if (!key) throw new Error(name + ' has no property ' + k); set[key] = v; }
  if (Object.keys(set).length) i.setProperties(set);
  SZ.set(i.id, o); theme(i);
  return i;
}
function tint(node, color) { for (const n of node.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } return node; }
function I(name, color, size = 24) { const i = tint(COMP['Icon/' + name].createInstance(), color || P.acc); if (size !== 24) i.rescale(size / 24); i.name = 'icon'; return i; }
const circle = (icon, o = {}) => F({ n: 'icon circle', w: o.s || 44, h: o.s || 44, r: 99, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, o.i || 22));
const photo = (w, h, r = 12, o = {}) => F({ n: 'photo placeholder', w, h, r, fill: o.fill || 'pro:skeleton', align: 'CENTER', justify: 'CENTER', ...o }, I('image', o.c || P.hint, Math.min(28, h - 8)));
function btn(label, style = 'primary', o = {}) { const i = N('Button', { Style: style, State: o.state || 'Default' }, { Label: label, 'Show icon': !!o.icon }, { w: o.w || 'fill' }); if (o.icon) { const ic = i.findOne((n) => n.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + o.icon]); tint(ic, style === 'primary' || style === 'destructive' ? P.on : P.acc); } return i; }
const status = (c) => H({ n: 'status bar', w: 'fill', p: [12, 24, 4, 24], justify: 'SPACE_BETWEEN' }, T('9:41', 'body/strong', c), H({ gap: 6 }, T('●●● ▮', 'body/small', c)));
const card = (o, ...k) => F({ n: 'card', w: 'fill', p: 14, gap: 10, r: 16, fill: P.card, stroke: P.line, ...o }, ...k);
const row = (o, ...k) => H({ w: 'fill', gap: 12, ...o }, ...k);
const col2 = (title, sub, o = {}) => F({ n: 'text', w: 'fill', gap: 2 }, T(title, o.ts || 'label/large', o.c || P.ink, { n: 'title', w: 'fill' }), sub ? T(sub, 'body/small', o.sc || P.hint, { n: 'sub', w: 'fill' }) : null);
const tile = (icon, o = {}) => F({ n: 'icon tile', w: o.s || 44, h: o.s || 44, r: 12, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, o.i || 22));
const touch = (icon, o = {}) => F({ n: o.n || 'icon button 48', w: 48, h: 48, r: 14, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, 22));
const pill = (label, tone = 'brand', icon) => { const [bg, fg] = { brand: [P.soft, P.acc], solid: [P.acc, P.on], ok: ['successBg', 'successFg'], wait: ['pendingBg', 'pendingFg'], bad: ['neutralBg', 'danger'] }[tone]; return H({ n: 'status pill', p: [4, 10], r: 8, gap: 4, fill: bg }, icon ? I(icon, fg, 14) : null, T(label, 'label/badge', fg)); };
const title = (t) => T(t, 'title/medium');
const wordmark = () => H({ gap: 6, align: 'MAX' }, T('ZANGAR', 'headline/small'), T('Pro', 'title/medium', P.acc));
const header = (t, o = {}) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 }, o.back ? touch('arrow-left', { n: 'back' }) : null, F({ w: 'fill', gap: 2 }, typeof t === 'string' ? T(t, o.back ? 'title/large' : 'headline/small', P.ink, { w: 'fill' }) : t, o.sub ? T(o.sub, 'body/small', P.hint) : null), o.right ? touch(o.right, { n: o.right }) : null);
function seg(items, sel) { return H({ n: 'segmented', w: 'fill', p: 4, gap: 4, r: 16, fill: P.soft }, items.map((label, k) => H({ n: k === sel ? 'segment selected' : 'segment', w: 'fill', h: 48, r: 12, justify: 'CENTER', fill: k === sel ? P.acc : undefined }, T(label, 'label/badge', k === sel ? P.on : P.hint)))); }
const filters = (items, sel = 0) => H({ n: 'filters', w: 'fill', gap: 6, clip: true }, items.map((label, k) => H({ n: k === sel ? 'filter selected' : 'filter', h: 48, p: [0, 14], r: 24, justify: 'CENTER', fill: k === sel ? P.acc : P.card, stroke: k === sel ? undefined : P.line }, T(label, 'label/badge', k === sel ? P.on : P.ink))));
function nav(sel, items) {
  const list = items || [['home', 'Главная'], ['list', 'Заказы'], ['calendar', 'Календарь'], ['wallet', 'Доход'], ['user', 'Профиль']];
  return H({ n: 'bottom navigation', w: 'fill', p: [8, 4, 16, 4], fill: P.card, stroke: P.line }, list.map(([icon, label], k) => { const on = k === sel; return F({ n: 'nav item', w: 'fill', h: 56, gap: 4, align: 'CENTER', justify: 'CENTER' }, F({ n: 'indicator', w: 52, h: 30, r: 15, fill: on ? P.soft : undefined, align: 'CENTER', justify: 'CENTER' }, I(icon, on ? P.acc : P.hint, 20)), T(label, 'label/badge', on ? P.acc : P.hint)); }));
}
const bar = (...k) => F({ n: 'action bar', w: 'fill', p: [8, 16, 12, 16], gap: 8 }, ...k);
function screen(name, o) {
  return F({ n: name, w: 390, h: 844, fill: o.bg || P.bg, clip: true }, status(), o.header, F({ n: 'body', w: 'fill', h: 'fill', gap: o.gap == null ? 12 : o.gap, p: [4, 16, 12, 16], clip: true, align: o.align, justify: o.justify }, o.body), o.bar ? bar(o.bar) : null, o.nav == null ? null : nav(o.nav, o.items));
}
const fact = (icon, label, value, extra) => row({ n: 'fact' }, tile(icon, { s: 40, i: 20 }), F({ w: 'fill', gap: 2 }, T(label, 'body/small', P.hint), T(value, 'label/large', P.ink, { w: 'fill' })), extra);
const chev = () => I('chevron-right', P.hint, 20);
const menu = (icon, label, sub, right) => row({ n: 'menu row', p: [6, 0] }, tile(icon), col2(label, sub), right === undefined ? chev() : right);
const divider = () => F({ n: 'divider', w: 'fill', h: 1, fill: P.line });
const list = (...rows) => card({ gap: 4, p: [6, 14] }, rows.flatMap((r, k) => (k ? [divider(), r] : [r])));
const sw = (on) => N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const note = (text_, icon = 'info', tone) => row({ n: 'note', p: 12, r: 12, fill: tone === 'wait' ? 'pendingBg' : P.soft }, I(icon, tone === 'wait' ? 'pendingFg' : P.acc, 20), T(text_, 'body/small', P.ink, { w: 'fill' }));
const input = (label, value, o = {}) => F({ n: 'field', w: 'fill', gap: 6 }, label ? T(label, 'label/badge', P.hint) : null, row({ h: o.h || 48, p: [10, 12], r: 12, stroke: P.line, fill: P.card, align: o.h ? 'MIN' : 'CENTER', gap: 8 }, o.pre ? I(o.pre, P.acc, 20) : null, T(value, 'body/medium', o.placeholder ? P.hint : P.ink, { w: 'fill' }), o.icon ? I(o.icon, P.hint, 18) : null));
const kv = (l, r, o = {}) => row({ n: 'pair', justify: 'SPACE_BETWEEN' }, T(l, o.ls || 'body/medium', o.lc || P.ink, { w: 'fill' }), T(r, o.rs || 'label/large', o.rc || P.ink));
const radio = (on) => F({ n: 'radio', w: 22, h: 22, r: 11, fill: P.card, stroke: on ? P.acc : P.line, sw: 2, align: 'CENTER', justify: 'CENTER' }, on ? F({ w: 12, h: 12, r: 6, fill: P.acc }) : null);
const orderLink = (no, sub, icon = 'wrench', right) => card({ p: 12 }, row({}, tile(icon), col2(no, sub), right === undefined ? chev() : right));
// centred state (empty / error): art placeholder, title, text, optional action
const state = (icon, h, text_, o = {}) => [circle(icon, { s: 132, i: 60, c: o.c, fill: o.fill }), T(h, 'headline/small', P.ink, { w: 'fill', align: 'CENTER' }), T(text_, 'body/large', P.hint, { w: 'fill', align: 'CENTER' })];
// Grid in own section; annotation (red) below the frame.
async function put(sectionId, items) {
  await Promise.all(PEND);
  const s = await figma.getNodeByIdAsync(sectionId); const out = [];
  for (const [id, f, ann] of items) {
    const body = f.findOne((n) => n.name === 'body' && n.parent === f);
    if (body && body.children.length) { const last = body.children[body.children.length - 1]; const over = Math.round(last.y + last.height + body.paddingBottom - body.height); if (over > 0) f.resize(390, f.height + over); }
    let slot = null;
    for (const c of s.children.slice()) if (c.name === f.name || c.name === 'annotation ' + f.name) { if (c.name === f.name) slot = { x: c.x, y: c.y }; c.remove(); }
    if (!slot) { const n = s.children.filter((c) => !c.name.startsWith('annotation ')).length; slot = { x: 80 + (n % 8) * 470, y: 80 + Math.floor(n / 8) * 1500 }; }
    s.appendChild(f); f.x = slot.x; f.y = slot.y;
    if (ann) { const a = F({ n: 'annotation ' + f.name, w: 390, p: 12, r: 12, fill: P.card, stroke: 'danger', sw: 2 }, T(ann, 'body/strong', 'danger', { w: 'fill' })); await Promise.all(PEND); s.appendChild(a); a.x = f.x; a.y = f.y + f.height + 16; }
    out.push({ id, nodeId: f.id, h: Math.round(f.height) });
  }
  const m = s.children.reduce((m, c) => [Math.max(m[0], c.x + c.width + 80), Math.max(m[1], c.y + c.height + 80)], [1000, 1000]);
  s.resizeWithoutConstraints(m[0], m[1]);
  return out;
}
return { page, P, W, F, H, T, N, I, tint, paint, theme, COMP, SZ, PEND, circle, photo, btn, status, card, row, col2, tile, touch, pill, title, wordmark, header, seg, filters, nav, bar, screen, fact, chev, menu, divider, list, sw, note, input, kv, radio, orderLink, state, put };
}

// ---- batch 1: PR-HS-037..047 ----
async function batch1() {
const {P,W,F,H,T,N,I,photo,btn,card,row,col2,tile,touch,pill,title,header,seg,screen,chev,divider,note,input,kv,radio,orderLink,circle,put} = await helpers();
const nm = (id, n) => id + ' · ' + n;
const out = [];
const req = (l) => H({ gap: 4 }, T(l, 'label/badge', P.hint), T('*', 'label/badge', 'danger'));
const field = (l, v, o = {}) => F({ n: 'field', w: 'fill', gap: 6 }, req(l), input(null, v, o));
const stepper = () => F({ n: 'field', w: 'fill', gap: 6 }, req('Количество'), row({ h: 48, p: [0, 0], r: 12, stroke: P.line, fill: P.card, gap: 0, justify: 'SPACE_BETWEEN' }, touch('minus', { fill: P.card }), T('1,00', 'body/large'), touch('plus', { fill: P.card })));

out.push(['PR-HS-037', screen(nm('PR-HS-037', 'Результат рассмотрения запроса на перенос'), { header: header('Запрос на перенос', { back: true }),
 body: [F({ w: 'fill', align: 'CENTER', gap: 8, p: [12, 0, 4, 0] }, circle('check', { s: 96, i: 52, fill: 'successBg', c: 'successFg' }), T('Запрос одобрен', 'headline/small', P.ink, { w: 'fill', align: 'CENTER' }), T('Клиент согласовал перенос даты и времени выполнения заказа.', 'body/large', P.hint, { w: 'fill', align: 'CENTER' })),
  F({ n: 'new slot', w: 'fill', p: 16, r: 16, fill: P.soft, d: 'H', gap: 12 }, I('calendar', P.acc, 24), F({ w: 'fill', gap: 6 }, pill('Новые дата и время', 'solid'), T('Чт, 30 января 2027', 'title/medium'), H({ gap: 8 }, I('clock', P.acc, 18), T('14:00 – 17:00', 'title/medium')))),
  card({ fill: 'neutralBg' }, row({ align: 'MIN' }, I('chat', P.ink, 22), col2('Комментарий клиента', 'Подходит, спасибо! Жду вас в новое время.'))),
  orderLink('Заказ №ZP-01458', 'Ремонт смесителя на кухне')],
 bar: btn('Вернуться к заказу') }),
 'Не реализовано: отдельный экран результата переноса и структурированный ответ. Решение приходит сообщением в треде обращения в поддержку.']);

out.push(['PR-HS-039', screen(nm('PR-HS-039', 'Добавление позиции в смету'), { header: header('Добавить позицию', { back: true }),
 body: [seg(['Услуга', 'Материал'], 0),
  card({ gap: 14 }, field('Название', 'Установка смесителя'), row({ align: 'MIN', gap: 12 }, stepper(), field('Единица измерения', 'услуга', { icon: 'chevron-down' })), field('Стоимость за единицу', '25 000 ₸')),
  row({ p: 14, r: 16, fill: P.soft }, tile('list', { fill: P.card }), T('Итого', 'title/medium', P.ink, { w: 'fill' }), T('25 000 ₸', 'title/large')),
  btn('Сохранить позицию')] })]);

out.push(['PR-HS-040', screen(nm('PR-HS-040', 'Редактирование позиции сметы'), { header: header('Редактирование позиции', { back: true }),
 body: [row({}, circle('wrench', { s: 48 }), col2('Смета заказа №ZP-01458', 'Ремонт смесителя на кухне', { ts: 'title/medium' })),
  card({ gap: 14 }, row({}, tile('wrench', { s: 40, i: 20 }), T('Услуга', 'title/medium')), field('Название позиции', 'Замена картриджа смесителя', { icon: 'close' }), row({ align: 'MIN' }, stepper(), field('Единица измерения', 'шт.', { icon: 'chevron-down' })), field('Стоимость за 1 шт.', '12 000 ₸'),
   row({ p: 14, r: 12, fill: P.soft, justify: 'SPACE_BETWEEN' }, T('Сумма позиции', 'body/medium'), T('12 000 ₸', 'title/medium', P.acc))),
  btn('Сохранить изменения', 'primary', { icon: 'check' }), btn('Удалить позицию', 'secondary')] })]);

const way = (icon, t, sub, on) => row({ n: 'send option', p: 12, r: 14, fill: P.card, stroke: on ? P.acc : P.line }, I(icon, on ? P.acc : P.ink, 22), col2(t, sub), radio(on));
out.push(['PR-HS-042', screen(nm('PR-HS-042', 'Отправка сметы клиенту'), { gap: 8, header: header('Отправка сметы', { back: true }),
 body: [orderLink('Заказ №ZP-01458', 'Ремонт смесителя на кухне'), title('Смета для клиента'),
  card({ gap: 8 }, row({}, tile('list'), col2('Смета №S-01458.pdf', '3 позиции · 1,2 МБ'), H({ h: 48, p: [0, 12], gap: 6, r: 12, stroke: P.line }, I('search', P.acc, 16), T('Просмотр', 'label/badge'))), divider(), kv('Стоимость работ', '12 000 ₸', { ls: 'body/small' }), kv('Материалы', '8 500 ₸', { ls: 'body/small' }), row({ p: 10, r: 10, fill: P.soft, justify: 'SPACE_BETWEEN' }, T('Итого к оплате', 'label/large'), T('20 500 ₸', 'title/medium', P.acc))),
  title('Способ отправки клиенту'),
  way('chat', 'Через чат в приложении', 'Клиент получит смету в ZANGAR', true), way('inbox', 'SMS-сообщением', 'Ссылка на смету в SMS'), way('send', 'На электронную почту', 'Смета будет отправлена на email'),
  title('Комментарий для клиента'), input(null, 'Отправляю смету на согласование. Готов приступить после подтверждения.', { h: 80 }), T('76/500', 'body/small', P.hint, { w: 'fill', align: 'RIGHT' })],
 bar: btn('Отправить смету', 'primary', { icon: 'send' }) }),
 'Не реализовано: отдельный экран отправки, выбор канала (чат / SMS / email) и PDF. Смета отправляется клиенту прямо из предпросмотра (PR-HS-041).']);

const tl = (state, t, sub, last) => row({ n: 'timeline step', align: 'MIN', gap: 12 }, F({ w: 22, gap: 0, align: 'CENTER' }, state === 'done' ? circle('check', { s: 20, i: 12, fill: P.acc, c: P.on }) : radio(state === 'now'), last ? null : F({ w: 2, h: 16, fill: state === 'done' ? P.acc : P.line })), col2(t, sub, { ts: 'label/badge' }));
out.push(['PR-HS-043', screen(nm('PR-HS-043', 'Ожидание согласования сметы'), { header: header('Смета', { back: true, right: 'more' }),
 body: [row({ p: 16, r: 16, fill: 'pendingBg' }, circle('clock', { c: 'pendingFg', fill: P.card }), col2('Ожидание согласования', 'Смета отправлена клиенту. Ожидаем его решение.', { ts: 'title/medium' }), photo(64, 72, 12, { fill: P.card })),
  orderLink('Заказ №ZP-01458', 'Ремонт смесителя на кухне'),
  card({ gap: 10 }, row({ justify: 'SPACE_BETWEEN' }, T('Смета №S-00027', 'title/medium'), pill('На согласовании', 'brand', 'clock')), T('Отправлена · Сегодня, 14:20', 'body/small', P.hint), divider(),
   row({ align: 'MAX', justify: 'SPACE_BETWEEN' }, F({ gap: 2 }, T('Сумма сметы', 'body/small', P.hint), T('24 500 ₸', 'headline/small')), H({ h: 48, gap: 6 }, T('3 позиции', 'body/small'), I('chevron-down', P.ink, 18))), divider(),
   F({ w: 'fill' }, tl('done', 'Смета создана', 'Сегодня, 14:05'), tl('now', 'Отправлена клиенту', 'Сегодня, 14:20'), tl('todo', 'Согласование клиентом', 'Ожидаем ответ', true)),
   note('Клиент получит уведомление и сможет согласовать смету в приложении.'))],
 bar: row({ gap: 8 }, btn('Отменить смету', 'secondary'), btn('Редактировать', 'primary', { icon: 'list' })) }),
 'Не реализовано: «Редактировать» отправленную смету, номер сметы и время этапов. Доступна только отмена (отзыв) сметы.']);

const cell = (t, w, st = 'body/small', al) => T(t, st, P.ink, { w, align: al });
const tr = (a, b, c, d, o = {}) => row({ gap: 4, p: [6, 10], fill: o.fill }, cell(a, 'fill', o.st), b === null ? null : cell(b, 46, o.st, 'CENTER'), c === null ? null : cell(c, 64, o.st, 'RIGHT'), cell(d, 72, o.st, 'RIGHT'));
const table = (rows, total) => F({ n: 'table', w: 'fill', r: 12, fill: P.card, stroke: P.line, clip: true }, tr('Наименование', 'Кол-во', 'Цена', 'Сумма', { fill: 'neutralBg' }), rows.map((r) => tr(...r)), tr(total[0], null, null, total[1], { fill: P.soft, st: 'label/badge' }));
const sect = (icon, t) => H({ gap: 8 }, I(icon, P.acc, 18), T(t, 'label/large'));
const info = (icon, t, v) => row({ p: 10, r: 12, fill: 'neutralBg', gap: 8 }, I(icon, P.acc, 20), col2(t, v, { ts: 'label/badge' }));
out.push(['PR-HS-044', screen(nm('PR-HS-044', 'Смета согласована'), { gap: 8, header: header('Смета №S-0247', { back: true, right: 'more' }),
 body: [row({ p: 16, r: 16, fill: 'successBg' }, circle('check', { s: 48, i: 28, fill: 'successFg', c: W }), col2('Смета согласована', 'Клиент подтвердил предложенные работы и стоимость.', { ts: 'title/medium', c: 'successFg', sc: P.ink })),
  orderLink('Заказ №Z-1842', 'Ремонт смесителя на кухне'), title('Состав сметы'),
  sect('wrench', 'Работы'), table([['Замена смесителя', '1 усл.', '8 000 ₸', '8 000 ₸'], ['Демонтаж старого смесителя', '1 усл.', '3 000 ₸', '3 000 ₸']], ['Итого работы', '11 000 ₸']),
  sect('inbox', 'Материалы'), table([['Смеситель (кухонный)', '1 шт.', '24 000 ₸', '24 000 ₸'], ['Уплотнительная лента', '1 шт.', '1 200 ₸', '1 200 ₸']], ['Итого материалы', '25 200 ₸']),
  row({ p: 14, r: 14, fill: P.soft, justify: 'SPACE_BETWEEN' }, T('Общая сумма сметы', 'label/large'), T('36 200 ₸', 'title/large')),
  row({ gap: 8 }, info('calendar', 'Согласовано', '21 янв 2027, 14:26'), info('user', 'Клиент', 'Алибек С.'))],
 bar: btn('Смета подтверждена', 'primary', { icon: 'check' }) }),
 'Не реализовано: номер сметы и дата согласования (в приложении есть состав, итог и клиент).']);

const pen = () => I('list', P.acc, 18);
const er = (a, q, p, s) => row({ n: 'estimate row', p: [4, 10], gap: 4, h: 48 }, cell(a, 'fill'), cell(q, 34, 'body/small', 'CENTER'), cell(p, 60, 'body/small', 'RIGHT'), cell(s, 62, 'label/badge', 'RIGHT'), pen());
const group = (t, ...rows) => F({ n: 'group', w: 'fill', r: 12, fill: P.card, stroke: P.line, clip: true }, row({ p: [8, 10], fill: P.soft }, T(t, 'label/large')), rows);
out.push(['PR-HS-045', screen(nm('PR-HS-045', 'Смета отклонена — редактирование'), { gap: 8, header: header('Смета №SM-0147', { back: true, sub: 'Заказ №12458', right: 'more' }),
 body: [row({ p: 14, r: 16, fill: 'neutralBg', align: 'MIN' }, circle('close', { s: 36, i: 20, fill: 'danger', c: W }), col2('Смета отклонена клиентом', 'Причина: стоимость материалов выше ожидаемой. Пожалуйста, скорректируйте смету.', { ts: 'title/medium', c: 'danger', sc: P.ink })),
  card({ p: 12 }, row({}, I('chat', P.acc, 24), col2('Комментарий клиента', '«Можно заменить на более бюджетные материалы?»'), chev())),
  row({ justify: 'SPACE_BETWEEN' }, T('Смета', 'title/large'), H({ h: 48, p: [0, 14], gap: 8, r: 12, fill: P.soft }, I('list', P.acc, 18), T('Редактировать', 'label/large', P.acc))),
  group('Работы', er('Установка смесителя', '1 шт', '8 000 ₸', '8 000 ₸'), er('Замена гибкой подводки', '2 шт', '3 000 ₸', '6 000 ₸')),
  group('Материалы', er('Смеситель (стандарт)', '1 шт', '28 000 ₸', '28 000 ₸'), er('Гибкая подводка 50 см', '2 шт', '1 500 ₸', '3 000 ₸'), er('Уплотнительная лента', '1 шт', '800 ₸', '800 ₸')),
  row({ p: [6, 8], justify: 'SPACE_BETWEEN' }, T('Итого', 'title/medium'), T('45 800 ₸', 'title/large')),
  btn('Добавить позицию', 'secondary', { icon: 'plus' })],
 bar: btn('Отправить обновлённую смету', 'primary', { icon: 'send' }) }),
 'Не реализовано: причина отклонения, комментарий клиента и правка отклонённой сметы. Отклонённая смета финальна: мастер создаёт новую («Новая смета»).']);

const D = 'prim:emerald/800';
const cam = screen(nm('PR-HS-047', 'Камера — фотографирование результата'), { bg: 'pro:ink', gap: 12, header: H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 }, I('arrow-left', W, 24), F({ w: 'fill', gap: 2 }, T('Фото результата', 'title/large', W), T('Заказ №12458', 'body/small', W)), T('Авто', 'label/large', W)),
 body: [F({ n: 'viewfinder', w: 'fill', h: 460, r: 16, p: 16, fill: 'pro:muted', align: 'CENTER', justify: 'SPACE_BETWEEN' }, H({ p: [8, 14], r: 99, fill: 'pro:ink' }, T('Сделайте фото выполненной работы', 'label/badge', W)), I('image', W, 40), H({ p: 6, gap: 12, r: 99, fill: 'pro:ink' }, T('0,5', 'label/badge', W), H({ w: 36, h: 36, r: 18, justify: 'CENTER', fill: P.acc }, T('1×', 'label/badge', P.on)), T('2', 'label/badge', W))),
  row({ n: 'shutter row', justify: 'SPACE_BETWEEN', p: [8, 16] }, photo(56, 56, 12, { fill: 'pro:skeleton' }), F({ n: 'shutter', w: 76, h: 76, r: 38, fill: W, stroke: P.acc, sw: 4 }), F({ n: 'switch camera', w: 56, h: 56, r: 28, fill: 'pro:muted', align: 'CENTER', justify: 'CENTER' }, I('camera', W, 26))),
  row({ justify: 'SPACE_BETWEEN', p: [0, 4] }, H({ h: 48, p: [0, 16], r: 24, fill: P.acc }, T('Результат работы', 'label/large', P.on)), T('До работы', 'label/badge', W), T('Доп. фото', 'label/badge', W))] });
out.push(['PR-HS-047', cam, 'Не реализовано: собственная камера (сетка, зум, режимы «До/Результат»). Приложение открывает системную камеру телефона.']);

return await put('52:6197', out);
}

// ---- batch 2: PR-HS-048..060 ----
async function batch2() {
const {P,W,F,H,T,N,I,photo,btn,card,row,col2,tile,touch,pill,title,header,seg,nav,screen,chev,divider,note,input,kv,radio,orderLink,circle,sw,wordmark,paint,put} = await helpers();
const nm = (id, n) => id + ' · ' + n;
const out = [];
const abs = (p, c, x, y) => { p.appendChild(c); c.layoutPositioning = 'ABSOLUTE'; c.x = x; c.y = y; return c; };
const hdr = (t, sub, more = true) => header(t, { back: true, sub, right: more ? 'more' : null });
const thumb = (w, h, on) => { const p = photo(w, h, 12, on ? { stroke: P.acc, sw: 2 } : {}); return p; };

const gal = (on) => { const p = thumb(114, 114, on); abs(p, on ? circle('check', { s: 24, i: 14, fill: P.acc, c: P.on }) : radio(false), 82, 8); return p; };
out.push(['PR-HS-048', screen(nm('PR-HS-048', 'Выбор фотографий из галереи'), { gap: 10, header: hdr('Выбор фотографий', 'Заказ №Z-100256'),
 body: [row({ p: 12, r: 12, fill: P.soft }, tile('camera', { fill: P.card }), col2('Добавьте фотографии по заказу', 'Можно выбрать до 20 фото. Поддерживаются JPG, PNG.')),
  row({ justify: 'SPACE_BETWEEN' }, T('Выбрано: 6 из 20', 'title/medium'), H({ h: 48 }, T('Снять выбор', 'label/large', P.acc))),
  F({ n: 'grid', w: 'fill', d: 'H', wrap: true, gap: 8 }, [1,1,1,1,1,0,0,0,0].map((v) => gal(!!v)))],
 bar: btn('Добавить 6 фото', 'primary', { icon: 'plus' }) }),
 'Не реализовано: своя галерея с выбором внутри приложения. Используется системный выбор фотографий телефона.']);

const big = photo(358, 360, 16);
abs(big, pill('После работ', 'solid', 'check'), 12, 12); abs(big, touch('chevron-left', { fill: 'pro:ink', c: W }), 8, 156); abs(big, touch('chevron-right', { fill: 'pro:ink', c: W }), 302, 156);
out.push(['PR-HS-049', screen(nm('PR-HS-049', 'Предварительный просмотр фотографии'), { header: hdr('Предварительный просмотр', 'Фото 2 из 5'),
 body: [big, row({ gap: 8 }, [0,1,2,3,4].map((k) => thumb(65, 72, k === 1))), card({ p: 12 }, row({}, tile('wrench'), col2('Результат работ', 'Установленный смеситель после замены'), I('list', P.acc, 20)))],
 bar: row({ gap: 8 }, btn('Удалить', 'secondary', { w: 116 }), btn('Использовать фото', 'primary', { icon: 'check' })) }),
 'Не реализовано: пометка «После работ» и подпись к фото с редактированием. Есть полноэкранный просмотр, стрелки, миниатюры, «Удалить».']);

const prog = (pct, w) => F({ n: 'progress track', w, h: 8, r: 4, fill: 'neutralBg', d: 'H' }, F({ n: 'progress', w: Math.round(w * pct), h: 8, r: 4, fill: P.acc }));
const up = (name, size, st) => card({ p: 10 }, row({ gap: 10 }, photo(64, 52, 10), F({ w: 96, gap: 2 }, T(name, 'label/badge'), T(size, 'body/small', P.hint)),
  st === 'ok' ? row({ gap: 6 }, I('check-circle', 'successFg', 18), T('Загружено', 'body/small', 'successFg')) : st === 'now' ? F({ w: 'fill', gap: 4 }, H({ gap: 6 }, I('clock', P.acc, 16), T('Загрузка... 72%', 'body/small', P.acc)), prog(0.72, 112)) : row({ gap: 6 }, I('clock', P.hint, 18), T('В очереди', 'body/small', P.hint)),
  I(st === 'ok' ? 'more' : 'close', P.ink, 20)));
out.push(['PR-HS-050', screen(nm('PR-HS-050', 'Загрузка фотографий'), { gap: 8, header: hdr('Загрузка фотографий', 'Заказ №Z-100147'),
 body: [row({ p: 12, r: 12, fill: P.soft }, tile('camera', { fill: P.card }), col2('Загружаем фотографии', 'Не закрывайте приложение до завершения загрузки.')),
  kv('Загружено 3 из 6', '50%'), prog(0.5, 358), T('Осталось: ~ 20 секунд • 12,8 МБ из 25,6 МБ', 'body/small', P.hint),
  up('IMG_3412.jpg', '4,2 МБ', 'ok'), up('IMG_3413.jpg', '5,1 МБ', 'ok'), up('IMG_3414.jpg', '3,8 МБ', 'ok'), up('IMG_3415.jpg', '4,9 МБ', 'now'), up('IMG_3416.jpg', '4,1 МБ', 'q'), up('IMG_3417.jpg', '3,5 МБ', 'q')],
 bar: btn('Продолжить после загрузки', 'primary', { icon: 'check' }) }),
 'Не реализовано: имена файлов и оценка оставшегося времени (системный выбор отдаёт только содержимое файла).']);

const err = screen(nm('PR-HS-051', 'Ошибка загрузки фотографии'), { header: hdr('Загрузка фотографий', 'Заказ №Z-100147'),
 body: [['до_работы_1.jpg', '2,4 МБ'], ['до_работы_2.jpg', '2,1 МБ'], ['процесс_1.jpg', '0%']].map(([n, s]) => card({ p: 10 }, row({}, photo(96, 60, 10), col2(n, s))))  });
const scrim = F({ n: 'scrim', w: 390, h: 844, fill: 'pro:ink' }); scrim.opacity = 0.45; abs(err, scrim, 0, 0);
const dlg = F({ n: 'dialog', w: 342, p: 20, gap: 12, r: 24, fill: P.card, align: 'CENTER' },
 row({ justify: 'MAX' }, I('close', P.ink, 22)), F({ w: 72, h: 72, r: 16, fill: 'neutralBg', align: 'CENTER', justify: 'CENTER' }, I('image', 'danger', 40)),
 T('Не удалось загрузить фото', 'title/large', P.ink, { w: 'fill', align: 'CENTER' }), T('Проверьте подключение к интернету и попробуйте ещё раз.', 'body/medium', P.hint, { w: 'fill', align: 'CENTER' }),
 row({ p: 12, r: 12, fill: 'neutralBg' }, I('wifi-off', P.ink, 22), T('Нет стабильного соединения', 'body/medium', P.ink, { w: 'fill' }), I('info', P.ink, 18)),
 btn('Повторить'), btn('Отмена', 'secondary'));
abs(err, dlg, 24, 240);
out.push(['PR-HS-051', err]);

const check = (t) => row({ gap: 8 }, I('check-circle', P.acc, 18), T(t, 'body/small', P.ink, { w: 'fill' }), T('1 шт.', 'body/small', P.hint));
const ph = (l) => F({ w: 'fill', gap: 4 }, pill(l), photo(161, 96, 10));
const sh = (icon, t) => H({ gap: 8 }, I(icon, P.acc, 18), T(t, 'label/large'));
out.push(['PR-HS-053', screen(nm('PR-HS-053', 'Итоговый отчёт о выполненной работе'), { gap: 8, header: hdr('Итоговый отчёт', null, false),
 body: [card({ p: 12, gap: 6 }, row({}, tile('wrench'), col2('Заказ №Z-10427', 'Ремонт смесителя'), pill('Выполнен', 'ok')), H({ gap: 6 }, I('calendar', P.hint, 14), T('Сегодня, 15 янв 2027, 14:20 – 16:05', 'body/small')), H({ gap: 6 }, I('map-pin', P.hint, 14), T('г. Алматы, ул. Примерная, 128, кв. 45', 'body/small'))),
  card({ p: 12, gap: 6 }, sh('check-circle', 'Выполненные работы'), check('Диагностика смесителя'), check('Замена картриджа смесителя'), check('Проверка герметичности и тест')),
  card({ p: 12, gap: 8 }, sh('image', 'Фотографии'), row({ gap: 8 }, ph('До начала работ'), ph('После выполнения работ'))),
  card({ p: 12, gap: 6 }, sh('list', 'Использованные материалы'), kv('Картридж для смесителя · 1 шт.', '5 500 ₸', { ls: 'body/small', rs: 'body/small' }), kv('Уплотнительное кольцо · 2 шт.', '600 ₸', { ls: 'body/small', rs: 'body/small' }), row({ p: 10, r: 10, fill: P.soft, justify: 'SPACE_BETWEEN' }, T('Итоговая стоимость', 'label/large'), T('6 100 ₸', 'title/medium'))),
  card({ p: 12, gap: 6 }, sh('chat', 'Комментарий мастера'), row({ p: 8, r: 8, fill: 'neutralBg' }, T('Заменил картридж и уплотнительные кольца. Течь устранена, смеситель работает исправно.', 'body/small', P.ink, { w: 'fill' })))],
 bar: btn('Продолжить к завершению заказа', 'primary', { icon: 'send' }) }),
 'Не реализовано: комментарий мастера (действие завершения не принимает комментарий).']);

const job = (icon, no, name, addr, time, st, tone, fill) => F({ n: 'job', w: 'fill', d: 'H', p: 10, gap: 10, r: 14, fill: fill || P.card, stroke: P.line }, tile(icon, { s: 36, i: 18, fill: P.card }), F({ w: 'fill', gap: 2 }, row({ justify: 'SPACE_BETWEEN', gap: 4 }, T(no, 'label/large'), st ? pill(st, tone) : null), T(name, 'body/small'), addr ? T(addr, 'body/small', P.hint) : null, H({ gap: 4 }, I('clock', P.hint, 12), T(time, 'body/small', P.hint))));
const at = (t, j) => row({ n: 'timeline row', align: 'MIN', gap: 8 }, T(t, 'body/small', P.hint, { w: 44 }), F({ w: 8, h: 8, r: 4, fill: P.acc }), j);
out.push(['PR-HS-057', screen(nm('PR-HS-057', 'Расписание на день'), { gap: 8, header: header(wordmark(), { right: 'bell' }), nav: 2,
 body: [title('Расписание на день'), row({ gap: 8 }, touch('chevron-left', { fill: P.card }), row({ h: 48, p: [0, 12], r: 14, fill: P.card, stroke: P.line, gap: 8 }, I('calendar', P.acc, 18), T('Сегодня, 11 декабря', 'label/large', P.ink, { w: 'fill' }), I('chevron-down', P.ink, 18)), touch('chevron-right', { fill: P.card })),
  at('09:00', job('wrench', 'Z-100147', 'Ремонт смесителя', 'Алматы, ул. Примерная, 145', '09:00 – 10:30', 'Завершён', 'ok', 'successBg')),
  at('10:30', job('clock', 'Перерыв', 'Свободное время', null, '10:30 – 13:00', null, null, 'neutralBg')),
  at('13:00', job('wrench', 'Z-100148', 'Установка розетки', 'Алматы, пр. Примерный, 62', '13:00 – 15:30', 'В работе', 'brand', P.soft)),
  at('15:30', job('wrench', 'Z-100149', 'Ремонт унитаза', 'Алматы, ул. Тестовая, 88', '15:30 – 16:30', 'Запланирован', 'wait'))],
 bar: btn('Добавить доступное время', 'primary', { icon: 'calendar' }) }),
 'Не реализовано: перерывы и кнопка «Добавить доступное время» (график задаёт компания в ZANGAR Business).']);

const day = ([d, n], k) => F({ n: 'day', w: 'fill', h: 58, r: 12, gap: 2, align: 'CENTER', justify: 'CENTER', fill: k === 3 ? P.acc : P.card, stroke: k === 3 ? undefined : P.line }, T(d, 'body/small', k === 3 ? P.on : k > 4 ? 'danger' : P.hint), T(n, 'title/medium', k === 3 ? P.on : k > 4 ? 'danger' : P.ink));
const slot = (t, j) => at(t, j);
out.push(['PR-HS-058', screen(nm('PR-HS-058', 'Расписание на неделю'), { gap: 8, header: header('Расписание на неделю', { back: true }), nav: 2,
 body: [card({ p: 8, gap: 6 }, row({ justify: 'SPACE_BETWEEN' }, touch('chevron-left', { fill: P.card }), title('8 – 14 декабря 2026'), touch('chevron-right', { fill: P.card })), row({ gap: 4 }, [['Пн','8'],['Вт','9'],['Ср','10'],['Чт','11'],['Пт','12'],['Сб','13'],['Вс','14']].map(day))),
  kv('Четверг, 11 декабря', '3 заказа', { ls: 'title/medium', rs: 'body/small', rc: P.hint }),
  slot('09:00', job('wrench', 'Z-100147', 'Ремонт смесителя', null, '09:00 – 10:30', 'В работе', 'solid', P.soft)),
  slot('10:30', job('clock', 'Перерыв', 'Свободное время', null, '10:30 – 12:00', null, null, 'neutralBg')),
  slot('13:00', job('wrench', 'Z-100148', 'Установка розетки', null, '13:00 – 15:00', 'Запланирован', 'brand')),
  slot('16:30', job('wrench', 'Z-100149', 'Ремонт унитаза', null, '16:30 – 18:00', 'Запланирован', 'brand'))] }),
 'Не реализовано: перерывы в расписании (в графике компании их нет).']);

const wd = (d, on) => F({ n: 'weekday', w: 'fill', h: 56, r: 12, gap: 4, align: 'CENTER', justify: 'CENTER', fill: on ? P.acc : 'neutralBg' }, T(d, 'label/badge', on ? P.on : P.hint), on ? I('check-circle', P.on, 16) : radio(false));
const interval = (t) => row({ h: 48, p: [0, 14], r: 12, fill: P.card, stroke: P.line }, I('clock', P.ink, 18), T(t, 'label/large', P.ink, { w: 'fill' }), I('close', P.hint, 18));
const extra = (icon, t, sub, v) => card({ p: [8, 12] }, row({}, tile(icon, { s: 40, i: 20 }), col2(t, sub), v ? T(v, 'body/small') : null, chev()));
out.push(['PR-HS-060', screen(nm('PR-HS-060', 'Управление доступностью'), { gap: 8, header: header(wordmark(), { back: true, right: 'bell' }), nav: 2,
 body: [T('Управление доступностью', 'title/large'), T('Настройте, когда вы доступны для заказов. Изменения действуют в рамках рабочего графика компании.', 'body/small', P.hint, { w: 'fill' }),
  card({ p: 12 }, row({}, tile('calendar'), col2('Я доступен для заказов', 'Клиенты видят вас в поиске и могут назначать новые заказы.'), sw(true))),
  title('Рабочие дни'), row({ gap: 4 }, ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'].map((d, k) => wd(d, k < 5))),
  title('Рабочие интервалы'), interval('09:00 – 13:00'), interval('14:00 – 18:00'), btn('Добавить интервал', 'secondary', { icon: 'plus' }),
  title('Дополнительно'), extra('calendar', 'Исключения', 'Отпуск, выходные, личные дела'), extra('bell', 'Минимальное уведомление', 'За сколько времени можно назначить заказ', '2 часа')],
 bar: btn('Сохранить изменения') }),
 'Не реализовано: редактирование рабочих дней и интервалов, исключения, минимальное уведомление. График задаёт компания; мастер меняет только переключатель доступности.']);
return await put('52:6197', out);
}

// ---- batch 3: PR-HS-062..071 ----
async function batch3() {
const {P,W,F,H,T,N,I,photo,btn,card,row,col2,tile,touch,pill,title,header,seg,screen,chev,divider,note,input,kv,radio,orderLink,circle,list,menu,nav,put} = await helpers();
const nm = (id, n) => id + ' · ' + n;
const out = [];
const abs = (p, c, x, y) => { p.appendChild(c); c.layoutPositioning = 'ABSOLUTE'; c.x = x; c.y = y; return c; };
const avatar = (s = '48') => N('Avatar', { Size: s, Content: 'icon' }, {});

out.push(['PR-HS-062', screen(nm('PR-HS-062', 'Детали отзыва'), { gap: 10, header: header('Детали отзыва', { back: true }), nav: 4,
 body: [orderLink('Заказ Z-100147', 'Ремонт смесителя', 'wrench', H({ gap: 6 }, pill('Завершён', 'ok'), chev())),
  card({ gap: 10 }, row({}, avatar(), col2('Клиент', '11 декабря 2026, 16:45\n★★★★★'), T('5,0', 'headline/small')),
   T('Отличная работа! Мастер приехал вовремя, быстро нашёл причину протечки и аккуратно заменил смеситель. Всё работает, никаких проблем. Рекомендую!', 'body/medium', P.ink, { w: 'fill' }),
   row({ gap: 8 }, photo(104, 90, 10), photo(104, 90, 10), photo(104, 90, 10)),
   row({ p: 10, r: 12, fill: P.soft, align: 'MIN' }, tile('user', { s: 40, i: 20, fill: P.card }), col2('Мой ответ · 17:10', 'Спасибо за высокую оценку и доверие! Рад, что всё работает.'), T('Изменить', 'label/badge', P.acc)))],
 bar: [btn('Написать клиенту', 'secondary', { icon: 'chat' }), btn('К заказу')] }),
 'Не реализовано: имя и фото клиента (личность скрыта правилами), фото в отзыве, ответ мастера и «Написать клиенту».']);

const dist = (s, pct, v) => row({ n: 'rating row', gap: 8 }, T(s + ' ★', 'body/small', P.ink, { w: 28 }), F({ w: 'fill', h: 8, r: 4, d: 'H', fill: 'neutralBg' }, pct ? F({ w: Math.max(6, Math.round(220 * pct)), h: 8, r: 4, fill: P.acc }) : null), T(v, 'body/small', P.hint, { w: 64, align: 'RIGHT' }));
const chart = F({ n: 'rating chart', w: 'fill', d: 'H', align: 'MAX', justify: 'SPACE_BETWEEN', h: 104 }, [['июл',48],['авг',56],['сен',58],['окт',66],['ноя',66],['дек',76]].map(([m, h]) => F({ gap: 4, align: 'CENTER' }, F({ w: 10, h: 10, r: 5, fill: P.acc }), F({ w: 36, h, r: 6, fill: P.soft }), T(m, 'body/small', P.hint))));
const tabs = row({ n: 'tabs', gap: 0 }, ['Профиль', 'Отзывы', 'Статистика'].map((t, k) => F({ w: 'fill', h: 48, align: 'CENTER', justify: 'SPACE_BETWEEN', p: [12, 0, 0, 0] }, T(t, 'label/large', k === 1 ? P.acc : P.hint), F({ w: 'fill', h: 3, fill: k === 1 ? P.acc : P.line }))));
out.push(['PR-HS-063', screen(nm('PR-HS-063', 'Рейтинг мастера'), { gap: 10, header: header('Мой рейтинг', { back: true }), nav: 4,
 body: [tabs, row({ p: 14, r: 16, fill: P.soft, gap: 16 }, F({ align: 'CENTER', gap: 2 }, T('4,9', 'headline/medium'), T('★★★★★', 'body/medium')), F({ w: 'fill', gap: 4 }, T('Рейтинг мастера', 'title/medium'), T('127 отзывов', 'body/small'), T('98% рекомендуют', 'body/small'), T('Надёжный специалист', 'body/small'))),
  card({ gap: 6 }, title('Распределение оценок'), dist('5', 0.88, '112 (88%)'), dist('4', 0.09, '11 (9%)'), dist('3', 0.02, '3 (2%)'), dist('2', 0.01, '1 (1%)'), dist('1', 0, '0 (0%)')),
  card({}, row({ justify: 'SPACE_BETWEEN' }, title('Динамика рейтинга'), pill('4,9  +0,3', 'ok')), chart),
  card({ p: [8, 14] }, menu('chat', 'Все отзывы (127)'))] }),
 'Не реализовано: вкладки, доля рекомендующих, «Надёжный специалист» и динамика рейтинга. Есть оценка, распределение и переход к отзывам.']);

const disp = (no, sub, date, st, tone) => card({ gap: 8, p: 14 }, row({ justify: 'SPACE_BETWEEN' }, T('Заказ №' + no, 'title/medium'), pill(st, tone)), row({}, T(sub, 'body/medium', P.ink, { w: 'fill' }), chev()), H({ gap: 8 }, I('calendar', P.hint, 16), T(date, 'body/small', P.hint)));
out.push(['PR-HS-064', screen(nm('PR-HS-064', 'Список споров по моим заказам'), { header: header('Мои споры', { back: true }), nav: 0,
 body: [T('Споры по моим заказам', 'body/large', P.ink, { w: 'fill', align: 'CENTER' }),
  disp('Z-100132', 'Клиент не согласен с объёмом работ', '22 янв 2027, 14:20', 'На рассмотрении', 'wait'),
  disp('Z-100118', 'Вопрос по стоимости материалов', '18 янв 2027, 10:05', 'Решён', 'ok'),
  disp('Z-100104', 'Претензия к качеству работ', '12 янв 2027, 16:40', 'Отклонён', 'bad')] })]);

const msg = (who, t, time, me) => row({ n: 'message', p: 8, r: 10, gap: 8, align: 'MIN', fill: me ? P.soft : undefined }, avatar('40'), F({ w: 'fill', gap: 2 }, row({ justify: 'SPACE_BETWEEN' }, T(who, 'label/badge'), T(time, 'body/small', P.hint)), T(t, 'body/small', P.ink, { w: 'fill' })));
const tl = (on, t, sub) => row({ gap: 10, align: 'MIN' }, on === 'done' ? circle('check', { s: 20, i: 12, fill: P.acc, c: P.on }) : radio(on === 'now'), col2(t, sub, { ts: 'label/badge' }));
const sec = (t) => T(t, 'label/large');
out.push(['PR-HS-065', screen(nm('PR-HS-065', 'Детали спора'), { gap: 8, header: header('Детали спора', { back: true }), nav: 1,
 body: [card({ p: 12 }, row({ align: 'MIN' }, tile('wrench'), col2('Заказ Z-100147', 'Ремонт смесителя\n10 дек 2026, 09:00 – 10:30'), pill('На рассмотрении', 'wait'))),
  sec('Участники спора'), card({ p: 10, gap: 6 }, row({}, avatar('40'), col2('Клиент', 'Имя скрыто')), divider(), row({}, avatar('40'), col2('Мастер (вы)', 'Арман Тестов'))),
  sec('Причина спора'), card({ p: 10 }, row({ align: 'MIN' }, tile('error', { c: 'danger', fill: 'neutralBg', s: 40, i: 20 }), col2('Не устраивает качество работы', 'Клиент считает, что проблема не решена — смеситель всё ещё подтекает.'))),
  sec('Переписка по спору'), card({ p: 8, gap: 4 }, msg('Клиент', 'Добрый день. После ремонта кран по-прежнему подтекает, посмотрите, пожалуйста.', '14:26'), msg('Вы', 'Здравствуйте. Готов приехать повторно сегодня вечером.', '14:40', true)),
  card({ p: [4, 14] }, menu('chat', 'Написать сообщение')),
  sec('Материалы спора (3)'), row({ gap: 8 }, photo(83, 70, 10), photo(83, 70, 10), photo(83, 70, 10), F({ w: 83, h: 70, r: 10, fill: P.soft, align: 'CENTER', justify: 'CENTER', gap: 2 }, I('plus', P.acc, 18), T('Добавить', 'label/badge', P.acc))),
  sec('Статус рассмотрения'), F({ w: 'fill', gap: 8 }, tl('done', 'Спор создан', '10 дек, 14:26'), tl('now', 'Рассмотрение', 'Мы анализируем материалы и примем решение в течение 24 часов.'), tl('todo', 'Решение'))],
 bar: row({ gap: 8 }, btn('Материалы', 'secondary', { icon: 'plus' }), btn('В поддержку', 'primary', { icon: 'chat' })) }),
 'Не реализовано: участники спора, материалы спора, «Добавить материалы», «Написать в поддержку», время этапов. Решение принимает поддержка (Control).']);

const fld = (icon, l, v, drop) => row({ n: 'field card', p: [8, 14], r: 12, fill: P.card, stroke: P.line }, I(icon, P.acc, 22), col2(l, v, { ts: 'body/small', c: P.hint, sc: P.ink }), drop ? I(drop, P.ink, 20) : null);
const small = (l, v) => input(l, v);
const ava = photo(112, 112, 56);
abs(ava, circle('camera', { s: 36, i: 18, fill: P.acc, c: P.on }), 76, 76);
out.push(['PR-HS-067', screen(nm('PR-HS-067', 'Редактирование личных данных'), { gap: 8, header: header('Редактирование личных данных', { back: true }),
 body: [row({ align: 'MIN', gap: 14 }, ava, F({ w: 'fill', gap: 8 }, small('Имя *', 'Алексей'), small('Фамилия *', 'Примеров'), small('Отчество', 'Тестович'))),
  fld('phone', 'Телефон *', '+7 700 000 00 00'), fld('send', 'Эл. почта', 'alexey@example.kz'), fld('calendar', 'Дата рождения', '15.04.1988', 'chevron-down'), fld('map-pin', 'Город', 'Алматы', 'chevron-down'),
  T('* Обязательные поля', 'body/small', P.hint)],
 bar: [btn('Сохранить изменения'), btn('Отмена', 'secondary')] }),
 'Не реализовано: редактирование. Экран только для чтения (имя ведёт компания); нет фото, отчества, эл. почты, даты рождения и города.']);

out.push(['PR-HS-068', screen(nm('PR-HS-068', 'Информация о компании'), { header: header('Информация о компании', { back: true }),
 body: [row({ p: 16, r: 16, fill: P.soft, gap: 16 }, tile('home', { s: 88, i: 48, fill: P.card }), F({ w: 'fill', gap: 6 }, T('Алматы Сервис', 'title/large'), T('Сервисная компания', 'body/medium', P.hint), pill('Подключена', 'solid', 'check'))),
  fld('home', 'Название компании', 'Алматы Сервис', 'chevron-right'), fld('list', 'БИН / ИНН', '000000000000', 'chevron-right'), fld('map-pin', 'Юридический адрес', 'г. Алматы, ул. Примерная, 285, офис 402', 'chevron-right'), fld('phone', 'Контактный телефон', '+7 700 000 00 00', 'chevron-right'), fld('send', 'Эл. почта', 'info@example.kz', 'chevron-right')],
 bar: btn('Редактировать информацию', 'primary', { icon: 'list' }) }),
 'Не реализовано: БИН, адрес, телефон, эл. почта и редактирование. API отдаёт только название компании.']);

const cat = (icon, t, on) => H({ n: 'category', w: 175, h: 48, p: [0, 10], gap: 8, r: 12, fill: on ? P.soft : P.card, stroke: on ? P.acc : P.line }, I(icon, P.acc, 18), T(t, 'label/badge', P.ink, { w: 'fill' }), on ? I('check-circle', P.acc, 18) : null);
const edit = (t) => row({ justify: 'SPACE_BETWEEN' }, title(t), T('Редактировать', 'label/badge', P.acc));
const skill = (t) => H({ n: 'skill', p: [6, 12], r: 99, fill: P.soft }, T(t, 'body/small'));
out.push(['PR-HS-069', screen(nm('PR-HS-069', 'Моя специализация'), { gap: 8, header: header('Моя специализация', { back: true }),
 body: [card({ p: 12 }, row({}, tile('wrench'), col2('Мастер по сантехнике', 'Основная специализация'), H({ h: 48, p: [0, 12], r: 12, fill: P.soft }, T('Изменить', 'label/badge', P.acc)))),
  edit('Категории услуг'), F({ w: 'fill', d: 'H', wrap: true, gap: 8 }, cat('wrench', 'Сантехника', true), cat('grid', 'Отопление', true), cat('grid', 'Водоснабжение'), cat('wrench', 'Канализация', true), cat('inbox', 'Установка техники')),
  edit('Навыки'), F({ w: 'fill', d: 'H', wrap: true, gap: 8 }, ['Монтаж труб', 'Ремонт смесителей', 'Устранение протечек', 'Установка унитаза', 'Подключение бойлера', 'Замена радиаторов'].map(skill)),
  list(menu('inbox', 'Опыт работы', '7 лет'), menu('check-circle', 'Квалификация', 'Сертифицированный мастер'), menu('user', 'О себе', 'Сантехник. Быстро и качественно решаю бытовые задачи.'))],
 bar: btn('Сохранить изменения') }),
 'Не реализовано: категории, навыки, квалификация, «О себе» и любое редактирование. Есть специализации и опыт от компании и статус проверки.']);

const lang = (code, t, sub, on) => row({ n: 'language', p: 16, gap: 16, r: 16, fill: on ? P.soft : P.card, stroke: on ? P.acc : P.line }, F({ n: 'flag placeholder', w: 56, h: 42, r: 8, fill: 'pro:skeleton', align: 'CENTER', justify: 'CENTER' }, T(code, 'label/badge', P.hint)), col2(t, sub, { ts: 'title/medium' }), radio(on));
out.push(['PR-HS-071', screen(nm('PR-HS-071', 'Выбор языка'), { header: header('Выбор языка', { back: true, sub: 'Выберите язык приложения' }),
 body: [lang('KZ', 'Қазақ тілі', 'Қазақша', true), lang('RU', 'Русский', 'Русский'), lang('EN', 'English', 'English'), photo(358, 220, 16, { fill: P.soft })],
 bar: btn('Подтвердить') })]);
return await put('52:6197', out);
}

// ---- batch 4: PR-HS-072..080 ----
async function batch4() {
const {P,W,F,H,T,N,I,photo,btn,card,row,col2,tile,touch,pill,title,header,seg,filters,screen,chev,divider,note,input,kv,radio,circle,list,menu,nav,sw,put} = await helpers();
const nm = (id, n) => id + ' · ' + n;
const out = [];
const abs = (p, c, x, y) => { p.appendChild(c); c.layoutPositioning = 'ABSOLUTE'; c.x = x; c.y = y; return c; };
const opt = (t, sub, on, kind) => row({ n: 'theme option', p: 14, gap: 16, r: 16, fill: on ? P.soft : P.card, stroke: on ? P.acc : P.line }, F({ n: 'theme preview', w: 64, h: 84, r: 10, p: 8, gap: 6, fill: kind === 'dark' ? 'pro:ink' : 'pro:skeleton' }, F({ w: 48, h: 10, r: 4, fill: kind === 'dark' ? 'pro:muted' : P.card }), F({ w: 32, h: 8, r: 4, fill: kind === 'dark' ? 'pro:muted' : P.card }), F({ w: 48, h: 26, r: 6, fill: kind === 'system' ? 'pro:ink' : kind === 'dark' ? 'pro:muted' : P.card })), col2(t, sub, { ts: 'title/medium' }), radio(on));
out.push(['PR-HS-072', screen(nm('PR-HS-072', 'Выбор темы'), { header: header('Выбор темы', { back: true, sub: 'Настройте внешний вид приложения' }),
 body: [opt('Светлая', 'Дневная тема, подходит для работы', true), opt('Тёмная', 'Комфортна в темноте и при слабом освещении', false, 'dark'), opt('Как в системе', 'Тема меняется автоматически', false, 'system'), photo(358, 200, 16, { fill: P.soft })],
 bar: btn('Сохранить') })]);

const sec = (icon, t, sub, right) => card({ p: [6, 14] }, menu(icon, t, sub, right));
out.push(['PR-HS-073', screen(nm('PR-HS-073', 'Безопасность аккаунта'), { gap: 8, header: header('Безопасность', { back: true }), nav: 4,
 body: [sec('shield', 'Смена пароля', 'Обновите пароль для защиты аккаунта'), sec('phone', 'Подтверждение номера', '+7 700 000 00 00', pill('Подтверждён', 'ok')), sec('lock', 'Двухфакторная защита', 'Вход по SMS-коду', sw(true)), sec('user', 'Биометрический вход', 'Вход по отпечатку / Face ID', sw(true)),
  title('Активные сессии'), list(menu('phone', 'Samsung Galaxy S23', 'Алматы, Казахстан · Сейчас', pill('Текущая', 'ok')), menu('grid', 'Windows', 'Алматы, Казахстан · 12 янв, 10:24', I('more', P.ink, 20))),
  btn('Выйти со всех устройств', 'destructive')] }),
 'Не реализовано: смена пароля, подтверждение номера, двухфакторный и биометрический переключатели, список сессий и выход со всех устройств. Есть только Passkey и «Активные устройства».']);

const key = (icon, t, sub, b) => card({ p: [8, 14] }, row({}, tile(icon), col2(t, sub), b ? pill(b, 'ok') : null, chev()));
const tinted = (icon, t, sub) => row({ n: 'tinted note', p: 14, r: 16, fill: P.soft, align: 'MIN' }, circle(icon, { s: 40, i: 20, fill: P.card }), col2(t, sub));
out.push(['PR-HS-074', screen(nm('PR-HS-074', 'Управление Passkey'), { header: header('Управление Passkey', { back: true, sub: 'Вход без пароля — быстро и безопасно' }),
 body: [row({ p: 16, r: 16, fill: P.soft, gap: 16 }, tile('lock', { s: 64, i: 34, fill: P.acc, c: P.on }), F({ w: 'fill', gap: 4 }, H({ gap: 8 }, T('Passkey', 'title/large'), pill('Активно', 'solid')), T('Входите в аккаунт с помощью отпечатка, Face ID или кода устройства.', 'body/small', P.ink, { w: 'fill' }))),
  title('Мои ключи доступа'), key('phone', 'Samsung Galaxy S24', 'Этот телефон · Добавлен 10 дек 2026', 'Основной'), key('grid', 'MacBook Pro', 'Добавлен 5 дек 2026'),
  card({ p: [6, 14] }, row({ h: 48 }, I('plus', P.acc, 22), T('Добавить Passkey', 'label/large', P.acc))),
  tinted('shield', 'Как это работает?', 'Passkey хранится на вашем устройстве и позволяет входить в ZANGAR Pro без пароля.')] }),
 'Не реализовано: отметки «Основной» и «Этот телефон» (у ключа есть только название и дата добавления).']);

const dev = (icon, name, sub) => card({ p: 12 }, row({}, tile(icon, { s: 56, i: 28 }), col2(name, sub), H({ h: 48, p: [0, 12], r: 24, stroke: P.line }, T('Завершить', 'label/badge', P.acc))));
out.push(['PR-HS-075', screen(nm('PR-HS-075', 'Активные устройства'), { header: header('Активные устройства', { back: true, sub: 'Где выполнен вход в ваш аккаунт' }),
 body: [row({ p: 16, r: 16, fill: P.soft, gap: 16 }, tile('phone', { s: 56, i: 30, fill: P.card }), F({ w: 'fill', gap: 4 }, H({ gap: 8 }, T('Samsung Galaxy S24', 'title/medium'), pill('Текущее', 'solid')), T('Алматы, Казахстан\nСейчас', 'body/small', P.hint))),
  dev('grid', 'MacBook Pro', 'Последняя активность:\nСегодня, 08:17'), dev('phone', 'iPad Air', 'Последняя активность:\nВчера, 21:36'), dev('phone', 'iPhone 14', 'Последняя активность:\n10 дек 2026, 14:22'),
  tinted('shield', 'Безопасность', 'Если вы не узнаёте устройство, завершите его сессию и проверьте настройки входа.')] }),
 'Не реализовано: другие устройства, модель, место, время активности и «Завершить» (нет API сессий). Показывается только это устройство.']);

const faq = (icon, t) => row({ n: 'faq row', h: 48 }, I(icon, P.acc, 20), T(t, 'body/medium', P.ink, { w: 'fill' }), chev());
out.push(['PR-HS-076', screen(nm('PR-HS-076', 'Помощь и поддержка'), { gap: 10, header: header('Помощь и поддержка', { back: true }), nav: 4,
 body: [row({ p: 16, r: 16, fill: P.soft }, col2('Чем мы можем помочь?', 'Ответы на частые вопросы и связь с поддержкой ZANGAR', { ts: 'title/medium' }), I('chat', P.acc, 64)),
  title('Часто задаваемые вопросы'), list(faq('phone', 'Как принимать и выполнять заказы?'), faq('wallet', 'Как формируется оплата?'), faq('list', 'Как работать со сметой?'), faq('camera', 'Как загружать фото работ?'), faq('calendar', 'Как настроить расписание?'), faq('user', 'Как изменить данные профиля?')),
  card({ p: [4, 14], fill: 'neutralBg' }, faq('info', 'Больше ответов в справочном центре'))],
 bar: btn('Написать в поддержку', 'primary', { icon: 'chat' }) }),
 'Не реализовано: справочный центр (нет настроенного адреса).']);

const lbl = (t) => T(t, 'label/large');
out.push(['PR-HS-077', screen(nm('PR-HS-077', 'Создание обращения'), { gap: 10, header: header('Создание обращения', { back: true }),
 body: [lbl('Категория'), input(null, 'Техническая поддержка', { pre: 'chat', icon: 'chevron-down' }), lbl('Тема'), input(null, 'Не могу принять заказ', { icon: 'close' }), lbl('Описание'),
  F({ n: 'description', w: 'fill', h: 140, r: 12, p: 12, fill: P.card, stroke: P.line, justify: 'SPACE_BETWEEN' }, T('При попытке принять заказ появляется ошибка. Приложение обновлено, интернет стабильный.', 'body/medium', P.ink, { w: 'fill' }), T('92/1000', 'body/small', P.hint, { w: 'fill', align: 'RIGHT' })),
  H({ gap: 4 }, lbl('Вложения'), T('(необязательно)', 'body/small', P.hint)), row({ h: 48, p: [0, 14], r: 12, fill: P.soft }, I('plus', P.acc, 20), T('Добавить файл', 'label/large', P.acc)), card({ p: 10 }, row({}, photo(44, 48, 8), col2('screenshot.png', '1,2 МБ'), I('close', P.ink, 20)))],
 bar: btn('Отправить', 'primary', { icon: 'send' }) }),
 'Не реализовано: поле «Тема» и вложения (в контракте обращения их нет).']);

const req = (no, date, t, sub, st, tone, icon) => card({ gap: 4, p: 12 }, kv('№ ' + no, date, { ls: 'body/small', rs: 'body/small', rc: P.hint }), T(t, 'label/large'), T(sub, 'body/small', P.hint, { w: 'fill' }), row({ justify: 'SPACE_BETWEEN' }, pill(st, tone, icon), chev()));
out.push(['PR-HS-078', screen(nm('PR-HS-078', 'Мои обращения'), { gap: 8, header: header('Мои обращения', { back: true, right: 'search' }),
 body: [filters(['Все', 'Открытые 2', 'В работе 1', 'Закрытые']), req('ZP-004832', '10 дек 2026, 14:27', 'Проблема с принятием заказа', 'Не могу принять заказ, появляется ошибка.', 'Открыто', 'bad', 'clock'), req('ZP-004801', '9 дек 2026, 11:03', 'Изменение специализации', 'Прошу добавить новую услугу в профиль.', 'В работе', 'brand', 'clock'), req('ZP-004742', '7 дек 2026, 16:20', 'Вопрос по верификации', 'Какие документы нужны для подтверждения?', 'Закрыто', 'ok', 'check-circle'), req('ZP-004711', '5 дек 2026, 09:14', 'Не приходят уведомления', 'Не получаю push-уведомления о новых заказах.', 'Закрыто', 'ok', 'check-circle')],
 bar: btn('Создать обращение', 'primary', { icon: 'plus' }) }),
 'Не реализовано: поиск, номера обращений, фильтры и статусы «Открыто / В работе / Закрыто». В API только «открыто» и «есть ответ».']);

const b = (author, message, time) => { const me = author === 'me'; return row({ n: 'message row', justify: me ? 'MAX' : 'MIN' }, F({ n: me ? 'bubble me' : 'bubble support', w: 290, p: [10, 12], gap: 4, r: 14, fill: me ? P.soft : P.card, stroke: me ? undefined : P.line }, me ? null : T('Служба поддержки', 'label/badge'), T(message, 'body/medium', P.ink, { w: 'fill' }), T(time, 'body/small', P.hint, { w: 'fill', align: 'RIGHT' }))); };
out.push(['PR-HS-079', screen(nm('PR-HS-079', 'Детали обращения'), { gap: 8, header: header('Обращение #Z-4587', { back: true }),
 body: [card({ gap: 8 }, row({}, tile('chat'), col2('#Z-4587', 'Проблема с доступом к заказу', { ts: 'title/medium' }), pill('В работе', 'solid')), divider(), H({ gap: 8 }, I('calendar', P.hint, 18), T('Создано: 10 дек 2026, 14:26', 'body/small')), H({ gap: 8 }, I('user', P.hint, 18), T('Исполнитель: Служба поддержки', 'body/small'))),
  title('Сообщения'), T('10 декабря 2026', 'body/small', P.hint, { w: 'fill', align: 'CENTER' }),
  b('me', 'Здравствуйте! Не могу открыть детали заказа Z-100458. Пишет ошибку доступа.', '14:26'), b('other', 'Здравствуйте! Проверяем информацию. Вернёмся с ответом в ближайшее время.', '14:40'), b('other', 'Проблема устранена. Попробуйте открыть заказ ещё раз.', '15:03'), b('me', 'Спасибо, всё работает!', '15:05')],
 bar: N('ChatComposer', { State: 'Default' }, {}, { w: 'fill' }) }),
 'Не реализовано: номер обращения, статус «В работе», исполнитель и вложения в переписке.']);

const lo = screen(nm('PR-HS-080', 'Подтверждение выхода из аккаунта'), { header: header('Настройки', { back: true }),
 body: [list(menu('grid', 'Язык', 'Русский'), menu('star', 'Тема', 'Системная'), menu('bell', 'Уведомления'), menu('lock', 'Passkey', 'Управление ключами входа'), menu('phone', 'Активные устройства', 'Это устройство'))] });
const scrim = F({ n: 'scrim', w: 390, h: 844, fill: 'pro:ink' }); scrim.opacity = 0.45; abs(lo, scrim, 0, 0);
const sheet = F({ n: 'bottom sheet', w: 390, p: [10, 16, 20, 16], gap: 12, r: 24, fill: P.card, align: 'CENTER' }, F({ w: 48, h: 4, r: 2, fill: P.line }), row({ justify: 'MAX' }, I('close', P.ink, 22)), F({ w: 64, h: 64, r: 16, fill: 'neutralBg', align: 'CENTER', justify: 'CENTER' }, I('arrow-left', 'danger', 32)),
 T('Выйти из аккаунта?', 'title/large'), T('Вы выйдете из ZANGAR Pro на этом устройстве. Для повторного входа потребуется номер телефона и код из SMS.', 'body/medium', P.hint, { w: 'fill', align: 'CENTER' }), btn('Выйти', 'destructive'), btn('Отмена', 'secondary'));
sheet.bottomLeftRadius = 0; sheet.bottomRightRadius = 0;
abs(lo, sheet, 0, 844 - sheet.height);
out.push(['PR-HS-080', lo]);
return await put('52:6197', out);
}

// ---- batch 5: PR-HS-081..088, PR-BE-027 ----
async function batch5() {
const {P,W,F,H,T,N,I,photo,btn,card,row,col2,tile,touch,pill,title,wordmark,header,seg,screen,chev,note,radio,circle,state,nav,list,menu,divider,put} = await helpers();
const nm = (id, n) => id + ' · ' + n;
const out = [];
const abs = (p, c, x, y) => { p.appendChild(c); c.layoutPositioning = 'ABSOLUTE'; c.x = x; c.y = y; return c; };
const mid = { align: 'CENTER', justify: 'CENTER', gap: 16 };
const empty = (id, name, o, extra = []) => screen(nm(id, name), { header: o.header, nav: o.nav, bg: P.card, ...mid, body: [...state(o.icon, o.h, o.text, o.st || {}), ...extra] });
const two = () => H({ gap: 8 }, touch('bell', { fill: P.card }), touch('user', { fill: P.card }));
const tabsHdr = (t, items) => F({ w: 'fill', gap: 8 }, header(t, { right: 'bell' }), F({ w: 'fill', p: [0, 16] }, seg(items, 0)));
out.push(['PR-HS-081', empty('PR-HS-081', 'Нет назначенных заказов', { header: F({ w: 'fill', gap: 4 }, header(wordmark(), { right: 'bell' }), F({ w: 'fill', p: [0, 16], gap: 8 }, title('Мои заказы'), seg(['Назначенные 0', 'Активные', 'Завершённые'], 0))), nav: 1, icon: 'list', h: 'Нет назначенных заказов', text: 'Пока вам не назначили заказы. Новые заказы появятся здесь автоматически.' }, [btn('Обновить', 'secondary', { w: 180 })])]);
out.push(['PR-HS-082', empty('PR-HS-082', 'Нет активных заказов', { header: tabsHdr('Заказы', ['Активные', 'Доступные', 'История']), nav: 1, icon: 'list', h: 'Нет активных заказов', text: 'У вас пока нет принятых заказов. Выбирайте новые заказы на вкладке «Доступные».' }, [btn('Перейти к доступным заказам', 'primary', { w: 'fill' })]),
 'Не реализовано: вкладка «Доступные» (заказы назначает компания). Кнопка в приложении открывает сегмент «Новые».']);
out.push(['PR-HS-083', empty('PR-HS-083', 'История заказов пуста', { header: header('История заказов', { back: true }), nav: 1, icon: 'clock', h: 'История заказов пуста', text: 'Здесь будут отображаться все ваши завершённые заказы.' })]);
out.push(['PR-HS-084', empty('PR-HS-084', 'Нет уведомлений', { header: header('Уведомления', { back: true }), nav: 0, icon: 'bell', h: 'Нет уведомлений', text: 'Здесь будут важные обновления по вашим заказам и работе' })]);
out.push(['PR-HS-085', empty('PR-HS-085', 'Нет отзывов', { header: header('Отзывы', { back: true }), icon: 'star', h: 'Пока нет отзывов', text: 'После завершения заказов здесь появятся отзывы клиентов о вашей работе.' }, [note('Выполняйте заказы качественно и в срок, чтобы получать больше положительных отзывов.')])]);
out.push(['PR-HS-086', empty('PR-HS-086', 'Нет подключения к интернету', { header: header(wordmark(), { right: 'bell' }), nav: 0, icon: 'wifi-off', h: 'Нет подключения\nк интернету', text: 'Проверьте соединение с сетью и попробуйте ещё раз.' }, [btn('Повторить', 'primary', { w: 300 })])]);
out.push(['PR-HS-087', empty('PR-HS-087', 'Ошибка сервера', { header: header(wordmark(), { right: 'bell' }), nav: 0, icon: 'error', st: { c: 'danger', fill: 'neutralBg' }, h: 'Ошибка сервера', text: 'Сейчас на нашей стороне временные технические проблемы. Попробуйте ещё раз через несколько минут.' }, [btn('Повторить')])]);

const sk = (w, h, r = 8) => F({ n: 'skeleton', w, h, r, fill: 'pro:skeleton' });
const skRow = () => card({ d: 'H', p: 14 }, sk(56, 56, 12), F({ w: 'fill', gap: 8 }, sk(200, 14), sk(160, 12), sk(90, 12)));
out.push(['PR-HS-088', screen(nm('PR-HS-088', 'Skeleton UI'), { header: header(wordmark(), { right: 'bell' }), nav: 0, gap: 14,
 body: [F({ n: 'hero skeleton', w: 'fill', h: 130, r: 16, p: 14, fill: 'pro:skeleton', justify: 'MAX' }, F({ w: 180, h: 16, r: 8, fill: P.card })), row({ justify: 'SPACE_BETWEEN', p: [0, 8] }, [0,1,2,3].map(() => F({ gap: 8, align: 'CENTER' }, sk(56, 56, 14), sk(68, 10)))), skRow(), skRow(), skRow()] })]);
const hs = await put('52:6197', out);

// Beauty-styled platform screen: four tabs as in the reference.
const items = [['home', 'Главная'], ['calendar', 'Записи'], ['wallet', 'Доход'], ['user', 'Профиль']];
const top = () => F({ w: 'fill', gap: 4 }, header(H({ gap: 8 }, T('ZANGAR', 'headline/small'), pill('PRO', 'solid')), { right: 'bell' }), F({ w: 'fill', p: [0, 16] }, T('Профиль', 'headline/small')));
const def = screen(nm('PR-BE-027', 'Workspace'), { header: top(), nav: 3, items, body: [card({}, row({}, tile('user'), col2('Мадина Ж.', 'Beauty · Студия «Лаванда»')))] });
const scrim = F({ n: 'scrim', w: 390, h: 844, fill: 'pro:ink' }); scrim.opacity = 0.5; abs(def, scrim, 0, 0);
const way = (icon, t, sub, on) => row({ n: 'workspace option', p: [8, 0] }, tile(icon), col2(t, sub), radio(on));
const sheet = F({ n: 'bottom sheet', w: 390, p: [10, 16, 20, 16], gap: 12, r: 24, fill: P.card, align: 'CENTER' }, F({ w: 40, h: 4, r: 2, fill: P.line }), F({ w: 'fill', gap: 4 }, T('Рабочее пространство', 'title/large'), T('Доступны направления, к которым подключён ваш аккаунт.', 'body/small', P.hint, { w: 'fill' })),
 card({ gap: 2, p: [4, 14] }, way('star', 'Студия «Лаванда»', 'Beauty · мастер', true), divider(), way('wrench', 'Мастер Сервис Пример', 'Home Services · специалист')), btn('Переключить'));
sheet.bottomLeftRadius = 0; sheet.bottomRightRadius = 0; abs(def, sheet, 0, 844 - sheet.height);
const states = [['loading', null], ['error', ['error', 'Не удалось проверить доступ', 'Сервер не ответил. Данные не изменены — попробуйте ещё раз.']], ['offline', ['wifi-off', 'Нет соединения', 'Проверьте интернет. Изменения без связи не сохраняются.']]];
const pf = [['PR-BE-027', def]];
for (const [key, s] of states) {
  const f = def.clone(); f.name = 'PR-BE-027 · Workspace — ' + key;
  f.children.filter((c) => c.name === 'scrim' || c.name === 'bottom sheet').forEach((c) => c.remove());
  const body = f.findOne((n) => n.name === 'body' && n.parent === f);
  body.children.slice().forEach((c) => c.remove());
  if (!s) { const bl = F({ n: 'title skeleton', w: 'fill', h: 48, r: 12, fill: 'pro:skeleton' }); body.appendChild(bl); bl.layoutSizingHorizontal = 'FILL';
    for (let k = 0; k < 5; k++) { const c = card({ d: 'H', p: 14, align: 'CENTER' }, sk(48, 48, 12), F({ w: 'fill', gap: 8 }, sk(200, 14), sk(130, 12)), sk(56, 24, 12)); body.appendChild(c); c.layoutSizingHorizontal = 'FILL'; } }
  else { body.primaryAxisAlignItems = 'CENTER'; body.counterAxisAlignItems = 'CENTER'; body.itemSpacing = 16;
    const [ic, h, t] = s; for (const n of [...state(ic, h, t, {}), btn('Повторить', 'primary', { w: 240 })]) { body.appendChild(n); if (n.type === 'TEXT') n.layoutSizingHorizontal = 'FILL'; } }
  pf.push(['PR-BE-027/' + key, f]);
}
pf[0].push('Не реализовано: ничего в самом листе выбора; фон под ним — упрощённый профиль.');
pf[0].length = 2;
pf[1].push('Не реализовано: skeleton при проверке доступа. Приложение показывает оболочку Home Services или заставку.');
pf[2].push('Не реализовано: полноэкранная ошибка проверки. Текущее пространство продолжает работать, сверху баннер с «Повторить».');
pf[3].push('Не реализовано: отдельный офлайн-экран переключения. Действует тот же баннер с «Повторить».');
const pl = await put('52:6198', pf);
return { hs, pl };
}
