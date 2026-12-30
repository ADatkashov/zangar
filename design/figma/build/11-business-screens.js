// Business screens (page 02: Home Services 32:1483, Beauty 32:1484, Platform 32:1485).
// Compose one use_figma call: const PAGE_ID = '32:1482', SECTION_ID = '32:1485'; + 08-screens-lib.js + `const BATCH = 1;` + this file.
// The whole file does not fit in one call: paste the common part (up to `const BATCHES`), only the batch you need (keep the
// other entries as `null,`), and the two closing lines.
// BATCH: 0 dashboard, 1 HS orders, 2 HS disputes/services/team, 3 Beauty A, 4 Beauty B, 5 Platform (one call each, 50 000 char limit).
// SECTION_ID is only needed by the library; put() below picks the section itself. Run batch 0 first.
use('business');
{
// Overrides of library helpers (block scope): icon circle, photo and badge without icon; T with { plain: true }.
const circle = (icon, o = {}) => F({ n: 'icon circle', w: o.s || 40, h: o.s || 40, r: o.r || 12, fill: o.fill || CUR.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.color || CUR.acc, o.i || 22));
const photo = (w, h, r = 12) => F({ n: 'photo placeholder', w, h, r, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, I('image', CUR.hint, Math.min(28, h - 8)));
const badge = (kind, label) => { const i = text(N('StatusBadge', { Kind: kind }), 'text', label); const ic = i.findOne((n) => n.name === 'icon'); if (ic) ic.visible = false; return i; };
function chip(label, on) { const c = N('Chip', { Selected: on ? 'true' : 'false', State: 'Default' }, { Label: label }); c.fills = paint(on ? CUR.acc : CUR.card); c.strokes = on ? [] : paint(CUR.soft); for (const t of c.findAll((n) => n.type === 'TEXT')) t.fills = paint(on ? CUR.on : CUR.ink); for (const k of c.children) if (k.type === 'INSTANCE') k.visible = false; c.paddingLeft = c.paddingRight = 12; return c; }
const Tb = (chars, style, color, o = {}) => { const t = T(chars, style, color, o); if (o.plain) PEND.push(PEND[PEND.length - 1].then(() => { t.textCase = 'ORIGINAL'; t.letterSpacing = { unit: 'PIXELS', value: 0 }; })); return t; };
// ---- Business helpers ----
const W = 'prim:white/0'; // header ink: white in both modes
function logo() { return L('Local/Biz logo', () => { const petal = (tl, tr, br, bl, op) => { const p = F({ n: 'petal', w: 14, h: 14, fill: W, op }); p.topLeftRadius = tl; p.topRightRadius = tr; p.bottomRightRadius = br; p.bottomLeftRadius = bl; return p; };
  return H({ n: 'logo', gap: 8 }, F({ gap: 2 }, H({ gap: 2 }, petal(7,7,3,7,1), petal(7,7,7,3,0.8)), H({ gap: 2 }, petal(7,3,7,7,0.9), petal(3,7,7,7,1))), F({ align: 'CENTER' }, Tb('ZANGAR', 'body/strong', W), H({ r: 99, fill: 'prim:violet/450', p: [0, 8] }, Tb('BUSINESS', 'label/overline', W)))); }); }
function gradient(n) { const stop = (t, position) => { const v = V(t), c = v.resolveForConsumer(page).value; return { position, color: { r: c.r, g: c.g, b: c.b, a: 1 }, boundVariables: { color: figma.variables.createVariableAlias(v) } }; }; n.fills = [{ type: 'GRADIENT_LINEAR', gradientTransform: [[0.6, 0.4, 0], [-0.4, 0.6, 0.4]], gradientStops: [stop('prim:violet/650', 0), stop('prim:violet/550', 0.55), stop('prim:violet/450', 1)] }]; return n; }
function header(o = {}) {
  const kids = [H({ n: 'status bar', w: 'fill', p: [12, 24, 4, 24], justify: 'SPACE_BETWEEN' }, Tb('9:41', 'body/strong', W), Tb('●●● ▮', 'body/small', W)),
    H({ n: 'brand row', w: 'fill', p: [4, 16], gap: 10 }, o.back ? I('arrow-left', W) : null, logo(), F({ n: 'spacer', w: 'fill', h: 1 }), (o.right || []).map((r) => typeof r === 'string' ? I(r, W) : r))];
  if (o.title) kids.push(H({ n: 'title row', w: 'fill', p: [2, 20, 0, 20], justify: o.center ? 'CENTER' : 'MIN' }, Tb(o.title, 'title/medium', W)));
  if (o.sub) kids.push(H({ n: 'subtitle row', w: 'fill', p: [0, 20], justify: o.center ? 'CENTER' : 'MIN' }, Tb(o.sub, 'body/small', W)));
  if (o.extra) kids.push(F({ n: 'header extra', w: 'fill', gap: 8, p: [8, 16, 0, 16] }, o.extra));
  const n = F({ n: 'header', w: 'fill', gap: 2, p: [0, 0, 14, 0] }, kids); gradient(n); n.bottomLeftRadius = 24; n.bottomRightRadius = 24; return n;
}
const hchips = (labels, sel = 0) => H({ n: 'header chips', w: 'fill', gap: 6 }, labels.map((l, k) => H({ r: 99, p: [8, 12], fill: k === sel ? CUR.card : 'prim:violet/450' }, Tb(l, 'label/badge', k === sel ? CUR.acc : W))));
const seg = (labels, sel = 0) => { const n = H({ n: 'segmented', w: 'fill', p: 4, gap: 4, r: 14 }, labels.map((l, k) => H({ n: 'segment', w: 'fill', justify: 'CENTER', p: [8, 4], r: 10, fill: k === sel ? CUR.card : null }, Tb(l, 'label/badge', k === sel ? CUR.acc : W)))); n.fills = paint('prim:violet/450'); return n; };
const chips = (labels, sel = 0) => H({ n: 'filters', w: 'fill', gap: 6 }, labels.map((l, k) => chip(l, k === sel)));
const card = (o, ...k) => F({ n: 'card', w: 'fill', p: 12, gap: 8, r: 16, fill: CUR.card, stroke: CUR.soft, ...o }, ...k);
const line = () => F({ n: 'divider', w: 'fill', h: 1, fill: CUR.soft });
const col2 = (title, sub, o = {}) => F({ n: 'texts', w: 'fill', gap: 2 }, Tb(title, o.ts || 'label/large', o.color || CUR.ink, { w: 'fill' }), [].concat(sub || []).map((s) => Tb(s, 'body/small', CUR.hint, { w: 'fill' })));
const row = (lead, title, sub, right, o = {}) => H({ n: 'row', w: 'fill', gap: 12, p: o.p || [2, 0], align: o.align || 'CENTER', fill: o.fill, r: o.r2, stroke: o.stroke }, typeof lead === 'string' ? circle(lead, o) : lead, col2(title, sub, o), right);
const list = (rows, o = {}) => card(o, rows.map((r, k) => k ? [line(), r] : [r]));
const chev = () => I('chevron-right', CUR.acc, 20);
const av = (initials, size = 48) => N('Avatar', { Size: String(size), Content: 'initials' }, { Initials: initials });
const right = (...k) => F({ n: 'right', gap: 4, align: 'MAX' }, ...k);
const section_ = (t, link) => H({ n: 'section title', w: 'fill', justify: 'SPACE_BETWEEN' }, Tb(t, 'title/medium'), link ? Tb(link, 'label/badge', CUR.acc) : null);
const note = (t, icon = 'info') => H({ n: 'note', w: 'fill', p: 12, gap: 10, r: 14, fill: CUR.soft }, I(icon, CUR.acc, 20), Tb(t, 'body/small', CUR.ink, { w: 'fill' }));
const stat = (value, label, o = {}) => F({ n: 'stat', w: 'fill', p: o.p || 10, gap: 2, r: 14, fill: o.fill || CUR.card, stroke: CUR.soft, align: o.align || 'MIN' }, o.icon ? I(o.icon, o.color || CUR.acc, 20) : null, Tb(value, o.ts || 'title/medium'), Tb(label, 'body/small', CUR.hint, { w: 'fill', align: o.align === 'CENTER' ? 'CENTER' : 'LEFT' }));
const g = (...k) => H({ n: 'grid row', w: 'fill', gap: 8, align: 'MIN' }, ...k);
function field(label, value) { const i = N('TextField', { State: 'Filled' }, { Label: label, 'Show helper': false }, { w: 'fill' }); return text(i, 'value', value); }
function select(label, value) { const i = N('Select', { State: 'Default' }, { Label: label, 'Show helper': false }, { w: 'fill' }); return text(i, 'value', value); }
function search(hint) { const i = N('SearchField', { State: 'Default' }, {}, { w: 'fill' }); return text(i, 'value', hint); }
const sw = (on) => N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const radio = (on) => N('Radio', { Selected: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const check = (on, label) => N('Checkbox', { Checked: on ? 'true' : 'false', State: 'Default' }, { Label: label });
function steps(labels, cur, o = {}) { const k = []; labels.forEach((l, i) => { const done = i < cur, now = i === cur; if (i) k.push(F({ n: 'connector', w: 'fill', p: [11, 0, 0, 0] }, F({ w: 'fill', h: 2, fill: i <= cur ? CUR.acc : CUR.soft })));
  k.push(F({ n: 'step', align: 'CENTER', gap: 4 }, F({ w: 24, h: 24, r: 99, fill: done || now ? CUR.acc : CUR.card, stroke: done || now ? null : CUR.line, align: 'CENTER', justify: 'CENTER' }, done ? I('check', CUR.on, 16) : now ? F({ w: 8, h: 8, r: 99, fill: CUR.on }) : null), Tb(l, 'label/overline', now ? CUR.acc : CUR.hint, { plain: true }))); });
  return H({ n: 'stepper', w: 'fill', align: 'MIN', gap: 2, ...o }, k); }
const NAV = { hs: [['home','Главная'],['list','Заказы'],['grid','Услуги'],['user','Команда'],['user','Профиль']], be: [['home','Главная'],['calendar','Записи'],['user','Команда'],['wallet','Финансы'],['more','Ещё']] };
function nav(kind, sel, over) {
  const items = over || NAV[kind];
  const n = L('Local/Biz nav', () => H({ n: 'bottom nav', w: 390, p: [8, 4, 16, 4], gap: 0, fill: CUR.card, stroke: CUR.soft }, [1,2,3,4,5].map((k) => F({ n: 'item ' + k, w: 'fill', r: 12, p: [6, 0], gap: 2, align: 'CENTER' }, I('home', CUR.hint, 22), Tb('Пункт', 'label/overline', CUR.hint, { n: 'label', plain: true })))), { w: 'fill' });
  items.forEach(([icon, label], k) => { const item = n.findOne((x) => x.name === 'item ' + (k + 1)); const ic = item.findOne((x) => x.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + icon]); const on = k + 1 === sel; tint(ic, on ? CUR.acc : CUR.hint); const t = item.findOne((x) => x.type === 'TEXT'); t.characters = label; t.fills = paint(on ? CUR.acc : CUR.hint); item.fills = on ? paint(CUR.soft) : []; });
  return n;
}
function screen(id, title, { head, body = [], foot = [], h = 844, gap = 10, p = [10, 12, 10, 12] }) { return F({ n: id + ' · ' + title, w: 390, h, fill: CUR.bg, clip: true }, head, F({ n: 'body', w: 'fill', h: 'fill', gap, p, clip: true }, body), foot); }
const bar = (...k) => F({ n: 'action bar', w: 'fill', p: [8, 12, 16, 12], gap: 8 }, ...k);
const SEC = { hs: '32:1483', be: '32:1484', pf: '32:1485' };
async function put(dir, screens) {
  await Promise.all(PEND);
  const s = await figma.getNodeByIdAsync(SEC[dir]);
  const names = screens.map((f) => f.name), ids = screens.map((f) => f.id);
  for (const c of s.children.slice()) if (names.includes(c.name) && !ids.includes(c.id)) c.remove();
  let x = s.children.filter((c) => !ids.includes(c.id)).reduce((m, c) => Math.max(m, c.x + c.width + 80), 80);
  for (const f of screens) { s.appendChild(f); f.x = x; f.y = 80; x += f.width + 80; }
  const size = s.children.reduce((m, c) => [Math.max(m[0], c.x + c.width + 80), Math.max(m[1], c.y + c.height + 80)], [2400, 1200]);
  s.resizeWithoutConstraints(size[0], size[1]);
  let top = 0;
  for (const other of page.children.filter((c) => c.type === 'SECTION' && c.name !== 'Local components').sort((a, b) => a.y - b.y)) { other.y = top; top += other.height + 200; }
  for (const f of screens) { const o = overflow(f); if (o > 0) f.resize(390, f.height + o); }
  return screens.map((f) => [f.name.split(' ')[0], f.id, overflow(f), Math.round(f.height)]);
}
const BATCHES = [
async () => {
const quick=(icon,label)=>F({n:'quick action',w:'fill',h:80,p:[6,2],gap:4,r:14,fill:CUR.card,align:'CENTER',justify:'CENTER'},I(icon,CUR.acc,24),Tb(label,'label/overline',CUR.ink,{w:'fill',align:'CENTER',plain:true}));
const kpi=(icon,v,l,fill,c,w)=>F({n:'kpi',w:w||'fill',p:7,gap:2,r:12,fill},I(icon,c,18),Tb(v,'label/large'),Tb(l,'label/overline',CUR.hint,{w:'fill',plain:true}));
const order=(icon,no,what,when,kind,st)=>row(icon,no,[what,when],H({gap:2},badge(kind,st),chev()),{r:99,s:34,i:18,p:[0,0]});
const s=screen('BZ-HS-011','Главная',{gap:8,p:[8,10,4,10],
 head:header({right:['bell','user'],extra:[Tb('Добро пожаловать!','headline/small',W),H({gap:8},I('home',W,20),Tb('Мастер Сервис Алматы','body/medium',W),badge('success','Активна'),I('chevron-right',W,20)),H({w:'fill',gap:6},quick('plus','Добавить\nуслугу'),quick('calendar','График\nработы'),quick('user','Специалисты'),quick('list','Аналитика'))]}),
 body:[card({p:10},section_('Обзор за сегодня','Подробнее →'),g(kpi('inbox','12','Новых',CUR.soft,CUR.acc),kpi('check-circle','9','В работе','successBg','successFg'),kpi('clock','3','Ожидают','pendingBg','pendingFg'),kpi('wallet','156 000 ₸','Выручка','successBg','successFg',100))),
  H({n:'promo',w:'fill',p:10,gap:10,r:16,fill:CUR.soft},circle('star',{r:99,s:36}),F({w:'fill',gap:2},Tb('Развивайте бизнес в ZANGAR','label/badge',CUR.acc,{w:'fill'}),Tb('Добавляйте услуги, привлекайте клиентов и увеличивайте заказы','label/overline',CUR.ink,{w:'fill',plain:true})),I('close',CUR.hint,16)),
  list([H({w:'fill',justify:'SPACE_BETWEEN'},Tb('Последние заказы','label/large'),Tb('Все заказы →','label/badge',CUR.acc)),order('home','№HS-45821','Сантехник · Замена смесителя','Сегодня, 14:20','success','В работе'),order('wrench','№HS-45820','Электрик · Установка розетки','Сегодня, 13:05','pending','Ожидает'),order('grid','№HS-45819','Ремонт · Покраска стен','Сегодня, 11:30','confirmed','Завершён')],{gap:4,p:10})],
 foot:nav('hs',1,[['home','Главная'],['list','Заказы'],['grid','Услуги'],['user','Специалисты'],['menu','Ещё']])});
return await put('hs',[s]);
},
async () => {
const order = (icon, no, what, addr, when, price, kind, st) => card({ p: 12 }, H({ w: 'fill', gap: 10 }, circle(icon, { r: 99 }), col2(no, [what, '⌖ ' + addr, '▣ ' + when]), right(Tb(price, 'label/large'), badge(kind, st)), chev()));
const orders = screen('BZ-HS-016', 'Заказы', { gap: 8, head: header({ back: true, right: ['search', 'menu'], title: 'Заказы', extra: [H({ gap: 6 }, ['Все 128', 'Новые 12', 'В работе 9', 'Ожидают 3'].map((l, k) => H({ r: 99, p: [7, 10], fill: k ? 'prim:violet/450' : CUR.card }, Tb(l, 'label/badge', k ? W : CUR.acc))))] }),
  body: [order('wrench', '№HS-45828', 'Сантехник · Замена смесителя', 'Алматы, ул. Абая, 150', 'Сегодня, 14:20', '18 000 ₸', 'confirmed', 'Новый'),
    order('wrench', '№HS-45824', 'Электрик · Установка розетки', 'Алматы, ул. Сатпаева, 45', 'Сегодня, 13:05', '12 000 ₸', 'success', 'В работе'),
    order('home', '№HS-45819', 'Ремонт · Покраска стен', 'Алматы, пр. Достык, 98', 'Сегодня, 11:30', '85 000 ₸', 'pending', 'Ожидает'),
    order('wrench', '№HS-45817', 'Сантехник · Устранение протечки', 'Алматы, ул. Навои, 23', 'Вчера, 19:10', '15 000 ₸', 'confirmed', 'Завершён'),
    order('wrench', '№HS-45816', 'Электрик · Замена автомата', 'Алматы, ул. Жандосова, 77', 'Вчера, 17:40', '22 000 ₸', 'confirmed', 'Завершён')],
  foot: nav('hs', 2) });
const info = (icon, label, value, ...act) => H({ n: 'info row', w: 'fill', gap: 12 }, I(icon, CUR.acc, 22), F({ w: 'fill', gap: 0 }, Tb(label, 'body/small', CUR.hint), Tb(value, 'body/medium', CUR.ink, { w: 'fill' })), act.map((a) => circle(a, { r: 99, s: 36, i: 18 })));
const comment = (t) => [H({ gap: 10 }, I('chat', CUR.acc, 20), Tb('Комментарий клиента', 'body/small', CUR.hint)), F({ w: 'fill', p: 10, r: 10, fill: CUR.soft }, Tb(t, 'body/small', CUR.ink, { w: 'fill' }))];
const incoming = screen('BZ-HS-017', 'Новый заказ', { head: header({ right: ['bell', 'user'] }),
  body: [card({ gap: 10, p: 14 }, H({ w: 'fill', gap: 10, p: 8, r: 14, fill: 'pendingBg' }, circle('clock', { r: 99, fill: 'pendingFg', color: CUR.on }), F({ w: 'fill' }, Tb('Новый заказ', 'title/medium', 'pendingFg'), Tb('Требуется ваше решение', 'body/small')), H({ r: 99, p: [6, 10], gap: 6, fill: CUR.card }, I('clock', 'danger', 18), Tb('02:57', 'label/large', 'danger'))),
    H({ w: 'fill', justify: 'SPACE_BETWEEN', align: 'MIN' }, F({}, Tb('№HS-45829', 'title/large'), Tb('Сантехник · Замена смесителя', 'body/medium')), Tb('18 000 ₸', 'title/medium')),
    line(), info('map-pin', 'Адрес', 'Алматы, ул. Абая, 150, кв. 32', 'grid'), line(), info('calendar', 'Желаемое время', 'Сегодня, 15:00 – 17:00'), line(), info('user', 'Клиент', 'Ануар М.', 'phone'), line(),
    comment('Старый смеситель течёт, нужно заменить на новый.'),
    H({ w: 'fill', gap: 8 }, btn('Отклонить', 'secondary'), btn('Принять заказ')),
    note('После принятия заказа вы сможете назначить исполнителя из своей команды.'))],
  foot: nav('hs', 2) });
const stepsBar = (labels, cur) => F({ w: 'fill', p: [8, 4], r: 14, fill: CUR.card }, steps(labels, cur));
const master = (name, meta, ...act) => H({ n: 'master', w: 'fill', gap: 10 }, av(name.split(' ').map((s) => s[0]).join('')), F({ w: 'fill', gap: 2 }, Tb(name, 'label/large'), meta.map((m) => Tb(m, 'body/small', CUR.hint))), act.map((a) => circle(a, { r: 99, s: 36, i: 18 })));
const detail = screen('BZ-HS-018', 'Детали заказа', { gap: 8, head: header({ back: true, right: ['more'], title: 'Заказ №HS-45829', center: true, extra: [stepsBar(['Создан', 'В работе', 'Выполнение', 'Завершение'], 1)] }),
  body: [card({}, H({ w: 'fill', gap: 10 }, circle('wrench', { r: 99 }), col2('Сантехник', 'Замена смесителя'), right(Tb('18 000 ₸', 'title/medium'), badge('pending', 'В работе'))), line(), info('map-pin', 'Адрес', 'Алматы, ул. Абая, 150, кв. 32', 'grid'), info('calendar', 'Дата и время', 'Сегодня, 15:00 – 17:00'), info('user', 'Клиент', 'Ануар М.', 'phone', 'chat')),
    card({}, comment('Старый смеситель течёт, нужно заменить на новый.')),
    card({}, Tb('Исполнитель', 'title/medium'), master('Ерлан К.', ['Сантехник', '★ 4,9 (124 заказа)'], 'phone', 'chat')),
    card({}, Tb('Фото от клиента (2)', 'label/large'), H({ gap: 8 }, photo(80, 72), photo(80, 72), F({ w: 80, h: 72, r: 12, stroke: CUR.acc, align: 'CENTER', justify: 'CENTER' }, I('plus', CUR.acc, 20), Tb('Добавить', 'body/small', CUR.acc))))],
  foot: bar(H({ w: 'fill', gap: 8 }, btn('Изменить', 'secondary'), btn('Завершить заказ'))) });
const summary = (kind, st, extra = []) => card({}, H({ w: 'fill', gap: 10 }, circle('wrench', { r: 99, s: 48 }), col2('Сантехник', 'Замена смесителя'), right(Tb('18 000 ₸', 'title/medium'), badge(kind, st))), extra);
const meta = (icon, t) => H({ w: 'fill', gap: 8 }, I(icon, CUR.acc, 18), Tb(t, 'body/medium'));
const pick = (name, stats, free, freeColor, on) => card({ p: 10, stroke: on ? CUR.acc : CUR.soft }, H({ w: 'fill', gap: 10 }, av(name.split(' ').map((s) => s[0]).join('')), F({ w: 'fill', gap: 0 }, Tb(name, 'label/large'), Tb(stats, 'body/small', CUR.hint), Tb('● ' + free, 'body/small', freeColor)), radio(on)));
const assign = screen('BZ-HS-021', 'Назначить мастера', { gap: 8, head: header({ back: true, right: ['more'], title: 'Назначить мастера', sub: 'Заказ №HS-45829', center: true }),
  body: [summary('pending', 'Ожидает', [line(), meta('calendar', 'Сегодня, 15:00 – 17:00'), meta('map-pin', 'Алматы, ул. Абая, 150, кв. 32')]), Tb('Выберите мастера', 'title/medium'), search('Поиск по имени'), chips(['Все 12', 'Свободны 7', 'Заняты 4']),
    pick('Ерлан К.', '★ 4,9 (124 заказа)', 'Свободен', 'successFg', true), pick('Данияр Т.', '★ 4,8 (98 заказов)', 'Свободен', 'successFg'), pick('Бекзат М.', '★ 4,7 (76 заказов)', 'Занят до 16:30', CUR.hint), pick('Айдос С.', '★ 4,9 (210 заказов)', 'Свободен', 'successFg')],
  foot: bar(btn('Назначить мастера'), btn('Отмена', 'secondary')) });
const stage = (on, done, label, time) => H({ n: 'stage', w: 'fill', gap: 10, p: [6, 8], r: 99, fill: on ? CUR.soft : null }, F({ w: 22, h: 22, r: 99, fill: done ? CUR.acc : CUR.card, stroke: done ? null : on ? CUR.acc : CUR.line, align: 'CENTER', justify: 'CENTER' }, done ? I('check', CUR.on, 14) : on ? F({ w: 10, h: 10, r: 99, fill: CUR.acc }) : null), Tb(label, on ? 'label/badge' : 'body/medium', CUR.ink, { w: 'fill' }), time ? Tb(time, 'body/small', CUR.hint) : null);
const exec = screen('BZ-HS-024', 'Выполнение заказа', { gap: 8, head: header({ back: true, right: ['more'], title: 'Выполнение заказа', sub: 'Заказ №HS-45829', center: true }),
  body: [summary('pending', 'В работе', [line(), meta('calendar', 'Сегодня, 15:00 – 17:00'), meta('map-pin', 'Алматы, ул. Абая, 150, кв. 32')]), steps(['Создан', 'Принят', 'Назначен', 'В работе', 'Завершение'], 3),
    card({}, Tb('Исполнитель', 'title/medium'), master('Ерлан К.', ['★ 4,9 (124 заказа)'], 'phone', 'chat')),
    card({ gap: 2 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb('Этапы работ', 'title/medium'), Tb('2 из 4', 'body/small', CUR.hint)), stage(false, true, 'Выезд на адрес', '15:00'), stage(false, true, 'Диагностика', '15:20'), stage(true, false, 'Выполнение работ'), stage(false, false, 'Завершение и фотоотчёт')),
    card({}, Tb('Фото с места работ', 'title/medium'), H({ gap: 8 }, photo(80, 72), photo(80, 72), F({ w: 80, h: 72, r: 12, stroke: CUR.line, align: 'CENTER', justify: 'CENTER' }, I('camera', CUR.acc, 20), Tb('ещё', 'body/small', CUR.acc)))),
    card({}, row('list', 'Комментарий мастера', 'Замена смесителя, проверка герметичности.'))] });
return await put('hs', [orders, incoming, detail, assign, exec]);
},
async () => {
const ini = (n) => n.split(' ').map((s) => s[0]).join('');
const head = (title, sub, extra, o = {}) => header({ back: true, right: ['more'], title, sub, center: true, extra, ...o });
const bigTile = (icon, fill, color) => circle(icon, { s: 36, i: 20, fill, color });
const disp = (icon, fill, color, no, meta, title, desc, kind, st, when) => card({}, H({ w: 'fill', gap: 10, align: 'MIN' }, bigTile(icon, fill, color), F({ w: 'fill', gap: 2 }, Tb(no, 'label/large'), Tb(meta, 'body/small', CUR.hint, { w: 'fill' }), Tb(title, 'label/badge', CUR.ink, { w: 'fill' }), Tb(desc, 'body/small', CUR.hint, { w: 'fill' })), right(badge(kind, st), Tb(when, 'body/small', CUR.hint), chev())));
const disputes = screen('BZ-HS-031', 'Споры', { gap: 8, head: head('Споры', 'Обращения по заказам', [search('Поиск по номеру или теме')]),
  body: [chips(['Все 12', 'Открытые 4', 'На рассмотрении 3']),
    disp('chat', 'neutralBg', 'danger', 'Спор №DSP-1024', 'Заказ HS-45829 · Алия М.', 'Недовольство качеством работ', 'Протекает смеситель после замены', 'danger', 'Открыт', 'Сегодня, 16:42'),
    disp('clock', 'pendingBg', 'pendingFg', 'Спор №DSP-1018', 'Заказ HS-45790 · Ерлан К.', 'Несогласие со стоимостью', 'Клиент оспаривает итоговую сумму', 'pending', 'Проверка', 'Сегодня, 12:10'),
    disp('check-circle', 'successBg', 'successFg', 'Спор №DSP-1007', 'Заказ HS-45631 · Динара С.', 'Возврат оплаты', 'Запрос на частичный возврат', 'success', 'Решён', 'Вчера, 18:27'),
    disp('error', 'neutralBg', 'danger', 'Спор №DSP-1003', 'Заказ HS-45590 · Тимур А.', 'Работы не выполнены в срок', 'Мастер не приехал в согласованное время', 'danger', 'Открыт', 'Вчера, 14:05')],
  foot: nav('hs', 3, [['home','Главная'],['list','Заказы'],['chat','Споры'],['user','Мастера'],['user','Профиль']]) });
const party = (icon, who, when, t) => H({ n: 'position', w: 'fill', gap: 10, p: 8, r: 12, stroke: CUR.soft, align: 'MIN' }, circle(icon, { s: 32, i: 18 }), F({ w: 'fill', gap: 2 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb(who, 'label/badge'), Tb(when, 'body/small', CUR.hint)), Tb(t, 'body/small', CUR.ink, { w: 'fill' })));
const kv = (icon, k, v) => H({ w: 'fill', gap: 10 }, I(icon, CUR.acc, 20), Tb(k, 'label/badge', CUR.ink, { w: 'fill' }), Tb(v, 'body/small'));
const dispute = screen('BZ-HS-032', 'Детали спора', { gap: 8, head: head('Спор №DSP-1024', 'Заказ HS-45829'),
  body: [card({}, H({ w: 'fill', gap: 10 }, circle('wrench', { r: 99 }), col2('Сантехник', 'Замена смесителя'), Tb('18 000 ₸', 'title/medium')), H({ w: 'fill', gap: 10, p: 8, r: 10, fill: 'neutralBg' }, I('chat', 'danger', 22), F({ w: 'fill' }, Tb('Открыт', 'label/badge', 'danger'), Tb('На рассмотрении в ZANGAR Control', 'body/small')))),
    chips(['Детали', 'Переписка 3', 'Файлы 6', 'Решение']),
    card({}, Tb('Суть обращения', 'title/medium'), row('error', 'Недовольство качеством работ', 'После замены смесителя появилась протечка под раковиной.', null, { color: 'danger', s: 32, i: 18, align: 'MIN' }), line(), kv('user', 'Инициатор спора', 'Клиент (Алия М.)'), kv('calendar', 'Дата обращения', 'Сегодня, 16:42')),
    card({}, Tb('Доказательства', 'title/medium'), H({ w: 'fill', gap: 8 }, photo(78, 66), photo(78, 66), photo(78, 66), F({ w: 'fill', h: 66, r: 12, fill: CUR.soft, align: 'CENTER', justify: 'CENTER' }, Tb('+3', 'title/medium')))),
    card({}, Tb('Позиции сторон', 'title/medium'), party('user', 'Клиент (Алия М.)', 'Сегодня, 16:42', 'Просьба устранить протечку и повторно проверить качество работ.'), party('grid', 'Компания (Сантехник)', 'Сегодня, 17:10', 'Готовы повторно выехать и устранить проблему.'), btn('Добавить комментарий', 'secondary', { icon: 'chat' }))] });
const svc = (name, desc, meta, kind, st) => card({ p: 10 }, H({ w: 'fill', gap: 10 }, photo(56, 56), F({ w: 'fill', gap: 2 }, Tb(name, 'label/large', CUR.ink, { w: 'fill' }), Tb(desc, 'body/small', CUR.hint, { w: 'fill' }), Tb(meta, 'body/small', CUR.ink, { w: 'fill' })), right(badge(kind, st), I('more', CUR.acc, 20))));
const services = screen('BZ-HS-033', 'Мои услуги', { gap: 8, head: head('Мои услуги', 'Управление услугами компании', [search('Поиск услуги')]),
  body: [chips(['Все 24', 'Активные 20', 'Неактивные 3']),
    svc('Сантехника', 'Ремонт, установка, замена', '128 заказов · от 5 000 ₸', 'success', 'Активна'), svc('Электрика', 'Монтаж, ремонт, замена', '96 заказов · от 5 000 ₸', 'success', 'Активна'), svc('Ремонт кондиционеров', 'Обслуживание и заправка', '— заказов · от 8 000 ₸', 'pending', 'Модерация'), svc('Мелкий ремонт', 'Бытовые работы по дому', '67 заказов · от 3 000 ₸', 'success', 'Активна'), svc('Отделочные работы', 'Покраска, плитка, обои', '12 заказов · от 10 000 ₸', 'neutral', 'Неактивна'),
    btn('Добавить услугу', 'primary', { icon: 'plus' })],
  foot: nav('hs', 3) });
const priceOpt = (on, t, s) => H({ w: 'fill', gap: 6, p: 8, r: 12, fill: on ? CUR.soft : CUR.card, stroke: on ? CUR.acc : CUR.soft }, radio(on), F({ w: 'fill' }, Tb(t, 'label/badge', on ? CUR.acc : CUR.ink, { w: 'fill' }), Tb(s, 'body/small', CUR.ink, { w: 'fill' })));
const extra = (on, t, p) => H({ w: 'fill', justify: 'SPACE_BETWEEN' }, check(on, t), H({ r: 99, p: [6, 10], fill: CUR.soft }, Tb(p, 'label/badge')));
const price = screen('BZ-HS-036', 'Добавление услуги — цена', { gap: 8, head: head('Добавление услуги', 'Шаг 3 из 5', null, { back: false }),
  body: [F({ w: 'fill', p: [8, 8], r: 14, fill: CUR.card }, steps(['Категория', 'Детали', 'Цена', 'Фото', 'Проверка'], 2)),
    card({}, Tb('Стоимость услуги', 'title/medium'), H({ w: 'fill', gap: 8 }, priceOpt(true, 'Фиксированная цена', 'Одна цена за услугу'), priceOpt(false, 'Диапазон цен', 'Цена «от …»')), field('Стоимость, ₸ *', '8 000'), note('Укажите итоговую стоимость услуги. Комиссия ZANGAR будет рассчитана автоматически.')),
    card({}, Tb('Дополнительно (по желанию)', 'title/medium'), extra(true, 'Выезд мастера', '+1 000 ₸'), line(), extra(false, 'Срочный вызов (в день)', '+2 000 ₸'), line(), btn('Добавить опцию', 'secondary', { icon: 'plus' }))],
  foot: bar(H({ w: 'fill', gap: 8 }, btn('Назад', 'secondary', { w: 130 }), btn('Продолжить'))) });
const cat = (icon, name, n) => card({ p: 12 }, row(icon, name, n, chev(), { s: 56, i: 30, ts: 'title/medium' }));
const cats = screen('BZ-HS-045', 'Категории услуг', { gap: 8, head: head('Категории услуг', null, [search('Поиск категории')]),
  body: [cat('wrench', 'Сантехника', '4 услуги'), cat('star', 'Электрика', '3 услуги'), cat('home', 'Ремонт', '2 услуги'), cat('check', 'Уборка', '2 услуги'), cat('grid', 'Сборка мебели', '1 услуга')] });
const emp = (name, role, rating, kind, st, pro) => card({ p: 10 }, H({ w: 'fill', gap: 10 }, av(ini(name), 64), F({ w: 'fill', gap: 2 }, Tb(name, 'label/large', CUR.ink, { w: 'fill' }), Tb(role, 'body/small'), Tb('★ ' + rating, 'body/small')), right(badge(kind, st), H({ gap: 4 }, I('phone', CUR.ink, 14), Tb(pro, 'body/small'))), chev()));
const team = screen('BZ-HS-047', 'Команда', { gap: 8, head: head('Команда', null, null, { back: false }),
  body: [search('Поиск сотрудника'), btn('Добавить сотрудника', 'primary', { icon: 'plus' }), chips(['Все (8)', 'Активные (6)', 'Неактивные (2)']),
    emp('Ерлан Ахметов', 'Сантехник', '4,9 (126)', 'success', 'Активен', 'В ZANGAR Pro'), emp('Айбек Нурланов', 'Электрик', '4,8 (87)', 'success', 'Активен', 'В ZANGAR Pro'), emp('Данияр Кожахмет', 'Мастер по ремонту', '4,7 (54)', 'pending', 'Занят', 'В ZANGAR Pro'), emp('Руслан Сарсенов', 'Монтажник', '4,6 (39)', 'neutral', 'Неактивен', 'Не подключён')],
  foot: nav('hs', 4) });
const role = (icon, label, on) => F({ n: 'role', w: 'fill', p: 10, gap: 4, r: 12, fill: on ? CUR.soft : CUR.card, stroke: on ? CUR.acc : CUR.soft, align: 'CENTER' }, I(icon, on ? CUR.acc : CUR.hint, 24), Tb(label, 'label/badge', on ? CUR.acc : CUR.ink));
const add = screen('BZ-HS-048', 'Добавление сотрудника', { gap: 8, head: head('Добавление сотрудника'),
  body: [card({}, Tb('Основная информация', 'title/medium'), H({ w: 'fill', gap: 10 }, F({ gap: 4, align: 'CENTER' }, circle('camera', { s: 80, r: 99 }), Tb('Добавить фото', 'body/small')), F({ w: 'fill', gap: 6 }, field('ФИО *', 'Например: Ерлан Ахметов'), field('Телефон *', '+7 700 000 00 00')))),
    card({}, Tb('Роль в компании', 'title/medium'), H({ w: 'fill', gap: 8 }, role('user', 'Мастер', true), role('grid', 'Бригадир'), role('inbox', 'Менеджер'))),
    card({}, select('Специализация *', 'Выберите специализацию')),
    card({}, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb('Подключение к ZANGAR Pro', 'title/medium'), sw(true)), Tb('Сотрудник получит доступ к приложению ZANGAR Pro для работы с заказами.', 'body/small', CUR.ink, { w: 'fill' }))],
  foot: bar(btn('Добавить сотрудника')) });
const invite = screen('BZ-HS-068', 'Пригласить сотрудника', { gap: 8, head: head('Пригласить сотрудника'),
  body: [card({}, row('user', 'Добавьте сотрудника в команду', 'Пригласите мастера в ZANGAR Business и подключите его к приложению ZANGAR Pro.', null, { s: 64, i: 36, align: 'MIN' })),
    card({}, field('Номер телефона *', '+7 701 123 45 67'), field('ФИО *', 'Нурлан Сагынов'), select('Специализация *', 'Электрик'), select('Тип занятости', 'Основная занятость')),
    card({}, row('calendar', 'График работы', 'Пн – Сб, 09:00 – 19:00', chev())),
    note('Сотруднику будет отправлено SMS с приглашением в приложение ZANGAR Pro.')],
  foot: bar(btn('Отправить приглашение', 'primary', { icon: 'send' })) });
const who = (extra) => card({}, H({ w: 'fill', gap: 12 }, av('ЕА', 64), F({ w: 'fill', gap: 2 }, Tb('Ерлан Ахметов', 'title/medium'), Tb('Сантехник', 'body/medium'), badge('success', 'Активен')), extra));
const day = (on, d, from, to) => H({ n: 'day', w: 'fill', gap: 8 }, F({ w: 150 }, check(on, d)), on ? [from, to].map((t) => H({ w: 'fill', p: [8, 8], r: 10, stroke: CUR.soft, justify: 'SPACE_BETWEEN' }, Tb(t, 'body/medium'), I('chevron-down', CUR.hint, 16))) : H({ w: 'fill', p: [8, 10], r: 10, fill: CUR.bg }, Tb('Выходной', 'body/medium', CUR.hint)));
const sched = screen('BZ-HS-051', 'Рабочий график', { gap: 8, head: head('Рабочий график'),
  body: [who(circle('calendar')), chips(['Недельный график', 'Исключения (выходные)']),
    card({ gap: 4 }, ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница'].map((d) => day(true, d, '09:00', '19:00')), day(true, 'Суббота', '10:00', '18:00'), day(false, 'Воскресенье')),
    note('График учитывается при назначении новых заказов и отображается клиентам.', 'calendar')],
  foot: bar(btn('Сохранить график')) });
const events = { 1: [[0, 2, '09:00', 'Смеситель'], [4, 1.5, '13:00', 'Труба'], [7, 2, '16:00', 'Унитаз']], 2: [[2, 1.5, '11:00', 'Прочистка']], 3: [[6, 2, '15:00', 'Бойлер']], 5: [[1, 2, '10:00', 'Ремонт']] };
const grid = () => { const times = F({ n: 'times', gap: 0, p: [40, 0, 0, 0] }, Array.from({ length: 11 }, (_, i) => F({ w: 34, h: 30 }, Tb((9 + i) + ':00', 'label/overline', CUR.hint))));
  const cols = ['Пн\n8', 'Вт\n9', 'Ср\n10', 'Чт\n11', 'Пт\n12', 'Сб\n13', 'Вс\n14'].map((d, i) => { const body = F({ n: 'column', w: 44, h: 330, stroke: CUR.soft }); body.layoutMode = 'NONE'; body.resize(44, 330); body.fills = []; for (const [at, len, t, what] of events[i] || []) { const e = F({ n: 'booking', w: 42, h: len * 30, r: 6, p: 3, fill: CUR.soft, clip: true }, Tb(t, 'label/overline', CUR.acc), Tb(what, 'label/overline', CUR.ink, { plain: true, w: 36 })); body.appendChild(e); e.x = 1; e.y = at * 30; }
    return F({ w: 44, align: 'CENTER' }, H({ w: 44, h: 40, justify: 'CENTER', r: 8, fill: i === 1 ? CUR.acc : null }, Tb(d, 'label/overline', i === 1 ? CUR.on : CUR.ink, { align: 'CENTER', plain: true })), body); });
  return H({ n: 'week grid', w: 'fill', gap: 0, align: 'MIN' }, times, cols); };
const legend = (fill, t) => H({ gap: 6 }, F({ w: 16, h: 16, r: 4, fill, stroke: CUR.soft }), Tb(t, 'body/small'));
const cal = screen('BZ-HS-065', 'График сотрудника', { gap: 8, head: head('График сотрудника'),
  body: [who(H({ r: 10, p: [6, 10], gap: 4, fill: CUR.soft }, I('star', CUR.acc, 18), Tb('4,9', 'title/medium'))), card({ p: 10 }, chips(['Неделя', 'Месяц']), H({ w: 'fill', justify: 'SPACE_BETWEEN' }, I('chevron-left', CUR.acc, 20), Tb('8 – 14 дек 2026', 'label/large'), I('chevron-right', CUR.acc, 20)), grid(), H({ gap: 16 }, legend(CUR.soft, 'Назначенный заказ'), legend(CUR.card, 'Свободное время')), btn('Настроить график', 'secondary'))] });
const kpi = (icon, v, l) => stat(v, l, { icon, align: 'CENTER', p: 6, ts: 'label/large' });
const colbar = (d, v, max, on) => F({ n: 'bar', w: 'fill', align: 'CENTER', justify: 'MAX', gap: 4, h: 130 }, F({ w: 28, h: v * 5, r: 6, fill: on ? CUR.acc : 'prim:violet/150' }), Tb(d, 'body/small', CUR.hint), Tb(String(v), 'label/badge'));
const eff = (name, r, n, score) => H({ w: 'fill', gap: 10 }, av(ini(name), 32), F({ w: 'fill' }, Tb(name, 'label/badge'), Tb(r, 'body/small', CUR.hint)), F({ align: 'CENTER' }, Tb(n, 'label/large'), Tb('заказов', 'body/small', CUR.hint)), H({ r: 99, p: [4, 8], gap: 4, fill: CUR.soft }, I('star', CUR.acc, 14), Tb(score, 'label/badge')), chev());
const stats = screen('BZ-HS-052', 'Статистика команды', { gap: 8, head: head('Статистика команды'),
  body: [chips(['Сегодня', 'Неделя', 'Месяц', 'Период'], 1), g(kpi('user', '12', 'Активных'), kpi('check-circle', '86', 'Заказов'), kpi('wallet', '2,15 млн ₸', 'Выручка'), kpi('star', '4,8', 'Рейтинг')),
    card({}, Tb('Выполненные заказы', 'title/medium'), H({ w: 'fill', align: 'MAX' }, [['Пн', 12], ['Вт', 14], ['Ср', 11], ['Чт', 16], ['Пт', 15], ['Сб', 12], ['Вс', 6]].map(([d, v]) => colbar(d, v, 16, d === 'Чт')))),
    card({}, section_('Эффективность сотрудников', 'Все →'), eff('Ерлан Ахметов', 'Сантехник', '28', '4,9'), line(), eff('Айдос Нұрланов', 'Электрик', '24', '4,8'), line(), eff('Динара Қасымова', 'Клинер', '18', '4,8')),
    card({}, Tb('Загрузка команды', 'title/medium'), H({ w: 'fill', gap: 16 }, F({ w: 80, h: 80, r: 99, stroke: CUR.acc, sw: 10, align: 'CENTER', justify: 'CENTER' }, Tb('92%', 'title/medium')), F({ w: 'fill', gap: 4 }, Tb('● Заняты на заказах — 11', 'body/small'), Tb('● Свободны — 1', 'body/small'), Tb('● Неактивны — 1', 'body/small'))))] });
const star = (n) => H({ gap: 2 }, [1,2,3,4,5].map((k) => { const s = I('star', k <= n ? CUR.acc : CUR.hint, 14); if (k <= n) for (const v of s.findAll((x) => x.type === 'VECTOR')) v.fills = paint(CUR.acc); return s; }));
const dist = (k, pct) => H({ w: 'fill', gap: 6 }, Tb(k + ' ★', 'body/small'), F({ w: 'fill', h: 8, r: 4, fill: CUR.soft, clip: true }, F({ w: Math.max(1, pct * 1.4), h: 8, r: 4, fill: CUR.acc })), F({ w: 32 }, Tb(pct + '%', 'body/small')));
const rev = (name, date, n, t, pics) => card({}, H({ w: 'fill', gap: 10, align: 'MIN' }, av(name[0], 32), F({ w: 'fill', gap: 2 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb(name, 'label/badge'), I('more', CUR.hint, 18)), Tb(date, 'body/small', CUR.hint), star(n), Tb(t, 'body/small', CUR.ink, { w: 'fill' }), pics ? H({ gap: 6 }, photo(84, 60, 8), photo(84, 60, 8), photo(84, 60, 8)) : null)));
const reviews = screen('BZ-HS-055', 'Отзывы сотрудника', { gap: 8, head: head('Оценки и отзывы сотрудника'),
  body: [who(F({ align: 'CENTER', gap: 2 }, H({ r: 10, p: [6, 10], gap: 4, fill: CUR.soft }, I('star', CUR.acc, 18), Tb('4,9', 'title/medium')), Tb('86 отзывов', 'body/small'))),
    card({}, H({ w: 'fill', gap: 14 }, F({ align: 'CENTER', gap: 4 }, Tb('4,9', 'headline/medium'), star(5)), F({ w: 'fill', gap: 2 }, dist(5, 92), dist(4, 6), dist(3, 2), dist(2, 0), dist(1, 0)))),
    chips(['Все отзывы (86)', 'С фото (24)', 'По услугам']),
    rev('Айгуль Т.', '18 дек 2026', 5, 'Быстро приехал, качественно установил смеситель. Всё аккуратно, спасибо!', true), rev('Болат К.', '15 дек 2026', 5, 'Отличный мастер! Заменил трубы, всё объяснил, дал рекомендации.'), rev('Динара С.', '10 дек 2026', 4, 'Работа выполнена хорошо, приехал вовремя. Небольшая задержка по материалам.')] });
return await put('hs', [disputes, dispute, services, price, cats, team, add, invite, sched, cal, stats, reviews]);
},
async () => {
const head = (title, o = {}) => header({ title, back: o.back !== false, ...o });
const kpi = (v, l) => stat(v, l, { p: 12 });
const quick = (icon, label) => F({ n: 'quick action', w: 'fill', h: 72, r: 14, gap: 4, fill: CUR.card, stroke: CUR.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, CUR.acc, 22), Tb(label, 'label/badge'));
const appt = (time, dur, title, who, kind, st, price) => card({}, H({ w: 'fill', gap: 12 }, F({ w: 48, gap: 2 }, Tb(time, 'label/large'), Tb(dur, 'body/small', CUR.hint)), col2(title, who), right(badge(kind, st), Tb(price, 'label/large'))));
const dash = screen('BZ-BE-001', 'Главная (салон)', { gap: 10, head: head('Студия «Лаванда»', { back: false, right: ['bell'], sub: 'Алматы · пн, 28 декабря' }),
  body: [g(kpi('12', 'Записей сегодня'), kpi('3', 'Ждут подтверждения')), g(kpi('78%', 'Загрузка мастеров'), kpi('184 000 ₸', 'Подтверждённые оплаты')),
    H({ w: 'fill', gap: 8 }, quick('plus', 'Запись'), quick('wrench', 'Услуги'), quick('user', 'Клиенты'), quick('clock', 'График')),
    section_('Ближайшие записи', 'Все записи →'), appt('12:00', '150 м', 'Окрашивание', 'Дана К. · Мадина', 'pending', 'Ожидает', 'от 32 000 ₸'), appt('12:30', '90 м', 'Маникюр', 'Асем Н. · Айгерим', 'confirmed', 'Назначена', '9 000 ₸'), appt('14:00', '60 м', 'Стрижка', 'Алия Т. · Мадина', 'success', 'Принята', '7 000 ₸')],
  foot: nav('be', 1) });
// calendar day grid: 3 masters, 10:00-19:00, 56px per hour
const tone = { ok: ['successBg','successFg'], info: ['business:primaryContainer','business:primary'], warn: ['pendingBg','pendingFg'], off: ['neutralBg','neutralFg'] };
const colW = 103;
const colm = (name, items) => { const body = F({ n: 'column', w: colW, h: 504 }); body.layoutMode = 'NONE'; body.resize(colW, 504); body.strokes = paint(CUR.soft);
  for (let h = 1; h < 9; h++) { const l = F({ w: colW, h: 1, fill: CUR.soft }); body.appendChild(l); l.x = 0; l.y = h * 56; }
  for (const [at, len, t, who, k] of items) { const [bg, fg] = tone[k]; const e = F({ n: 'booking', w: colW - 4, h: len * 56 - 2, r: 8, p: [2, 6], fill: bg, clip: true }, Tb(t, 'label/badge', fg), Tb(who, 'body/small', fg)); body.appendChild(e); e.x = 2; e.y = at * 56; }
  return F({ w: colW }, H({ w: colW, h: 34, justify: 'CENTER' }, Tb(name, 'label/badge')), body); };
const grid = H({ n: 'day grid', w: 'fill', align: 'MIN', fill: CUR.card, stroke: CUR.soft, r: 14, clip: true }, F({ w: 46, p: [34, 0, 0, 0] }, Array.from({ length: 9 }, (_, i) => F({ w: 46, h: 56, p: [2, 6] }, Tb((10 + i) + ':00', 'body/small', CUR.hint)))),
  colm('Мадина', [[0, 1.5, 'Стрижка', 'Алия Т.', 'ok'], [2, 2.5, 'Окрашивание', 'Дана К.', 'info'], [6, 1, 'Укладка', 'Жанна С.', 'warn']]),
  colm('Айгерим', [[0.5, 2, 'Маникюр', 'Асем Н.', 'info'], [3, 1, 'Перерыв', ' ', 'off'], [4.5, 1.5, 'Педикюр', 'Сауле М.', 'info']]),
  colm('Томирис', [[1, 1, 'Брови', 'Айым Б.', 'info'], [2, 3, 'Обучение', 'отсутствие', 'off'], [6, 2, 'Макияж', 'Камила Е.', 'warn']]));
const day = screen('BZ-BE-002', 'Записи: день', { gap: 10, head: head('Записи', { back: false, right: ['search', 'menu'], extra: [seg(['День', 'Неделя', 'Месяц'], 0)] }),
  body: [chips(['Все', 'Мадина', 'Айгерим', 'Томирис']), H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb('Пн, 28 декабря', 'label/large'), badge('neutral', '9 записей')), grid], foot: nav('be', 2) });
const fab = F({ n: 'fab', w: 52, h: 52, r: 14, fill: CUR.acc, align: 'CENTER', justify: 'CENTER' }, I('plus', CUR.on, 24)); day.appendChild(fab); fab.layoutPositioning = 'ABSOLUTE'; fab.x = 322; fab.y = 702;
const person = (ini, t, s, rightIcon) => row(av(ini), t, s, I(rightIcon, CUR.hint, 20));
const item = (icon, t, s, p) => row(icon, t, s, Tb(p, 'label/large'));
const pending = screen('BZ-BE-006', 'Запись: ожидает подтверждения', { gap: 10, head: head('Запись', { right: ['more'] }),
  body: [card({ gap: 4 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb('№ BT-10482', 'label/large'), badge('pending', 'Ожидает')), Tb('Окрашивание + укладка', 'title/medium'), Tb('Пн, 28 декабря · 12:00–14:30 · 150 мин', 'body/small', CUR.hint), H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb('Стоимость', 'body/medium', CUR.hint), Tb('от 32 000 ₸', 'title/medium'))),
    list([person('Д', 'Дана К.', '+7 7•• ••• •• 41', 'chat'), person('М', 'Мастер не назначен', 'любой свободный', 'chevron-right')]),
    list([item('wrench', 'Окрашивание корней', '120 мин + 15 мин буфер', 'от 24 000 ₸'), item('star', 'Укладка', '30 мин', '8 000 ₸')]),
    note('Подтверждение с выбранным мастером сразу переводит запись в «Назначена».')],
  foot: F({ w: 'fill' }, bar(btn('Подтвердить', 'primary', { icon: 'check' }), H({ w: 'fill', gap: 8 }, btn('Назначить мастера', 'secondary'), btn('Отклонить', 'destructive'))), nav('be', 2)) });
const dayPick = (d, n, on) => F({ n: 'day', w: 'fill', p: [6, 0], r: 12, fill: on ? CUR.acc : CUR.card, stroke: on ? null : CUR.soft, align: 'CENTER' }, Tb(d, 'body/small', on ? CUR.on : CUR.ink), Tb(n, 'title/medium', on ? CUR.on : CUR.ink));
const slot = (t, on) => H({ n: 'slot', r: 99, p: [10, 16], fill: on ? CUR.soft : CUR.card, stroke: CUR.soft }, Tb(t, 'label/badge', on ? CUR.acc : CUR.ink));
const create = screen('BZ-BE-012', 'Новая запись: время и клиент', { gap: 8, head: head('Новая запись', { sub: 'Шаг 2 из 2 · время и клиент' }),
  body: [H({ w: 'fill', gap: 8 }, F({ w: 'fill', h: 5, r: 3, fill: CUR.acc }), F({ w: 'fill', h: 5, r: 3, fill: CUR.acc })),
    H({ w: 'fill', gap: 4 }, [['Пн','28'],['Вт','29'],['Ср','30'],['Чт','31'],['Пт','1'],['Сб','2'],['Вс','3']].map(([d, n], k) => dayPick(d, n, k === 1))),
    H({ gap: 8 }, ['10:00','10:30','11:00','13:30','15:00'].map((t, k) => slot(t, k === 3))), H({ gap: 8 }, slot('16:30'), slot('17:00')),
    Tb('Клиент', 'label/badge', CUR.hint), field('Имя', 'Дана К.'), field('Телефон', '+7 7•• ••• •• 41'), field('Комментарий', 'Необязательно'),
    card({}, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb('29 дек, 13:30–16:00', 'body/medium', CUR.hint), Tb('от 32 000 ₸', 'label/large')))],
  foot: bar(btn('Создать запись', 'primary', { icon: 'check' })) });
const svc = (name, meta, price, kind, st) => row('wrench', name, meta, right(Tb(price, 'label/large'), badge(kind, st)));
const services = screen('BZ-BE-017', 'Услуги салона', { head: head('Услуги', { right: ['search'], extra: [hchips(['Все 6', 'Волосы', 'Ногти', 'Брови'])] }),
  body: [list([svc('Женская стрижка', '60 мин · буфер 10', '7 000 ₸', 'success', 'Активна'), svc('Окрашивание корней', '120 мин · буфер 15', 'от 24 000 ₸', 'success', 'Активна'), svc('Укладка', '30 мин', '8 000 ₸', 'success', 'Активна'), svc('Маникюр с покрытием', '90 мин · буфер 10', '9 000 ₸', 'success', 'Активна'), svc('Ламинирование бровей', '60 мин', '8 500 ₸', 'success', 'Активна'), svc('Вечерний макияж', '75 мин', '15 000 ₸', 'neutral', 'Скрыта')])],
  foot: F({ w: 'fill' }, bar(btn('Добавить услугу', 'primary', { icon: 'plus' })), nav('be', 5)) });
const spec = (i, name, role, kind, st) => row(av(i), name, role, badge(kind, st));
const specialists = screen('BZ-BE-022', 'Команда салона', { head: head('Команда', { back: false, right: ['bell'], extra: [hchips(['Все 4', 'Доступны', 'Приглашены'])] }),
  body: [list([spec('М', 'Мадина Ж.', 'Колорист · ★ 4,9', 'success', 'Доступна'), spec('А', 'Айгерим О.', 'Мастер маникюра · ★ 4,8', 'success', 'Доступна'), spec('Т', 'Томирис А.', 'Бровист, визажист', 'neutral', 'Недоступна'), spec('Н', 'Нурай С.', 'Приглашение отправлено', 'pending', 'Ожидает')])],
  foot: F({ w: 'fill' }, bar(btn('Пригласить мастера', 'primary', { icon: 'plus' })), nav('be', 3)) });
const invite = screen('BZ-BE-023', 'Приглашение мастера', { gap: 8, head: head('Пригласить мастера'),
  body: [field('Имя мастера', 'Нурай С.'), field('Телефон', '+7 7•• ••• •• 08'), select('Специализация', 'Мастер маникюра'), Tb('Услуги', 'label/badge', CUR.hint),
    list([check(true, 'Маникюр с покрытием'), check(true, 'Педикюр'), check(false, 'Ламинирование бровей')], { gap: 0, p: [4, 12] }),
    note('Мастер получит приглашение и подтвердит его в ZANGAR Pro, войдя по своему номеру.', 'inbox')],
  foot: bar(btn('Отправить приглашение', 'primary', { icon: 'send' })) });
const wd = (d, t, on) => row(F({ w: 1, h: 1 }), d, t, sw(on), { p: [0, 0] });
const schedule = screen('BZ-BE-025', 'График мастера', { gap: 8, head: head('График', { sub: 'Мадина Ж.' }),
  body: [list([['Понедельник','10:00–19:00'],['Вторник','10:00–19:00'],['Среда','12:00–20:00'],['Четверг','10:00–19:00'],['Пятница','10:00–20:00'],['Суббота','11:00–18:00']].map(([d, t]) => H({ w: 'fill' }, col2(d, t), sw(true))).concat([H({ w: 'fill' }, col2('Воскресенье', 'Выходной'), sw(false))]), { gap: 4, p: [6, 12] }),
    note('График мастера не может выходить за часы работы салона.')],
  foot: F({ w: 'fill' }, bar(btn('Сохранить график')), nav('be', 3)) });
const res = await put('be', [dash, day, pending, create, services, specialists, invite, schedule]);
day.children.find((c) => c.name === 'fab').y = day.height - 142;
return res;
},
async () => {
const head = (title, o = {}) => header({ title, back: o.back !== false, ...o });
const rules = screen('BZ-BE-031', 'Правила записи и отмены', { gap: 8, head: head('Правила записи'),
  body: [Tb('Запись', 'label/badge', CUR.hint), select('Минимум до визита', 'За 2 часа'), select('Максимум вперёд', '60 дней'), select('Шаг сетки времени', '30 минут'),
    card({}, H({ w: 'fill', gap: 8 }, col2('Автоподтверждение', 'Без участия администратора'), sw(false))),
    Tb('Отмена и перенос клиентом', 'label/badge', CUR.hint), select('Бесплатная отмена', 'Не позднее чем за 3 часа'), select('Переносов на одну запись', 'Не более 2'), select('Допустимое опоздание', '15 минут')],
  foot: bar(btn('Сохранить правила')) });
const salon = screen('BZ-BE-027', 'Профиль салона', { gap: 8, head: head('Салон'),
  body: [card({}, H({ w: 'fill', gap: 12 }, circle('grid', { s: 64, r: 16, i: 28 }), F({ w: 'fill', gap: 2 }, Tb('Логотип', 'label/large'), Tb('Заменить', 'label/badge', CUR.acc)), badge('success', 'Активен'))),
    field('Название', 'Студия «Лаванда»'), field('Описание', 'Уход за волосами и ногтями'), field('Телефон салона', '+7 7•• ••• •• 00'), select('Город', 'Алматы'), field('Адрес', 'ул. Примерная, 10'),
    list([row('clock', 'Часы работы', 'Пн–Сб, 10:00–20:00', chev()), row('map-pin', 'Филиалы', '2 адреса', chev())])],
  foot: bar(btn('Сохранить')) });
const client = (name, meta) => row(av(name[0]), name, meta, chev());
const clients = screen('BZ-BE-032', 'Клиенты', { head: head('Клиенты', { right: ['search'], extra: [hchips(['Все', 'Постоянные', 'Новые', 'Потерянные'])] }),
  body: [list([client('Дана К.', '+7 7•• ••• •• 41 · 8 визитов · был(а) 24 дек'), client('Алия Т.', '+7 7•• ••• •• 17 · 5 визитов · 12 дек'), client('Асем Н.', '+7 7•• ••• •• 93 · 2 визита · 3 дек'), client('Жанна С.', '+7 7•• ••• •• 06 · Новый клиент'), client('Сауле М.', '+7 7•• ••• •• 58 · 12 визитов · 1 дек'), client('Камила Е.', '+7 7•• ••• •• 72 · 1 визит · 14 окт')])],
  foot: nav('be', 5) });
const kv = (k, v) => H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb(k, 'body/medium'), Tb(v, 'label/large'));
const op = (t, s, kind, st) => row('wallet', t, s, badge(kind, st));
const finance = screen('BZ-BE-034', 'Финансы', { gap: 10, head: head('Финансы', { back: false, right: ['bell'], extra: [seg(['Сегодня', 'Неделя', 'Месяц', 'Период'], 2)] }),
  body: [card({ gap: 2 }, Tb('Подтверждённые оплаты за декабрь', 'body/small', CUR.hint), Tb('2 480 000 ₸', 'headline/medium'), Tb('Комиссия ZANGAR: 0 ₸ · прямая оплата салону', 'body/small', CUR.hint)),
    g(stat('214 000 ₸', 'Ждут проверки'), stat('11 600 ₸', 'Средний чек')), card({ gap: 4 }, kv('Наличные', '620 000 ₸'), kv('Перевод', '1 140 000 ₸'), kv('QR салона', '720 000 ₸')),
    section_('Операции', 'Аналитика →'), list([op('BT-10455 · 32 000 ₸', 'Перевод · 28 дек', 'pending', 'Проверить'), op('BT-10450 · 9 000 ₸', 'QR · 27 дек', 'success', 'Получено'), op('BT-10441 · 7 000 ₸', 'Наличные · 27 дек', 'danger', 'Спор')])],
  foot: nav('be', 4) });
const barc = (v, l) => F({ n: 'bar', w: 'fill', align: 'CENTER', justify: 'MAX', gap: 4, h: 140 }, Tb(String(v), 'body/small'), F({ w: 56, h: Math.round(v / 6.5), r: 8, fill: CUR.acc }), Tb(l, 'body/small', CUR.hint));
const spec = (i, name, s, sum) => row(av(i), name, s, Tb(sum, 'label/large'));
const analytics = screen('BZ-BE-035', 'Аналитика', { gap: 10, head: head('Аналитика', { extra: [seg(['Неделя', 'Месяц', 'Квартал', 'Период'], 1)] }),
  body: [g(stat('214', 'Записей'), stat('71%', 'Загрузка')), g(stat('6%', 'Отмены'), stat('2%', 'Неявки')),
    card({}, Tb('Оплаты по неделям, тыс. ₸', 'label/large'), H({ w: 'fill', align: 'MAX' }, barc(520, '1–7'), barc(610, '8–14'), barc(705, '15–21'), barc(645, '22–28'))),
    Tb('Мастера', 'title/medium'), list([spec('М', 'Мадина Ж.', '92 записи · 82%', '1 240 000 ₸'), spec('А', 'Айгерим О.', '81 запись · 74%', '810 000 ₸'), spec('Т', 'Томирис А.', '41 запись · 48%', '430 000 ₸')])],
  foot: nav('be', 4) });
const review = (stars, date, t, body) => card({ gap: 4 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, Tb(stars, 'body/medium', 'pendingFg'), Tb(date, 'body/small', CUR.hint)), Tb(t, 'label/large', CUR.ink, { w: 'fill' }), Tb(body, 'body/medium', CUR.ink, { w: 'fill' }));
const reviews = screen('BZ-BE-037', 'Отзывы салона', { gap: 10, head: head('Отзывы', { extra: [hchips(['Опубликованные', 'На модерации'])] }),
  body: [card({}, H({ gap: 12 }, Tb('4,9', 'headline/medium'), F({ gap: 2 }, Tb('★★★★★', 'body/medium', 'pendingFg'), Tb('64 отзыва', 'body/small', CUR.hint)))),
    review('★★★★★', '26 декабря', 'Окрашивание корней · Мадина Ж.', 'Цвет получился ровным, всё вовремя.'), review('★★★★★', '22 декабря', 'Маникюр с покрытием · Айгерим О.', 'Аккуратно и быстро.'), review('★★★★☆', '19 декабря', 'Женская стрижка · Мадина Ж.', 'Понравилось, но немного задержались с началом.')],
  foot: nav('be', 5) });
const chatRow = (i, t, s, rightNode) => row(av(i), t, s, rightNode);
const chats = screen('BZ-BE-039', 'Сообщения', { head: head('Сообщения'),
  body: [list([chatRow('Д', 'Дана К. · BT-10482', 'Можно прийти на 10 минут позже?', badge('confirmed', '2')), chatRow('А', 'Асем Н. · BT-10479', 'Спасибо, буду вовремя', Tb('10:14', 'body/small', CUR.hint)), chatRow('М', 'Мадина Ж. · команда', 'Краску привезли', Tb('вчера', 'body/small', CUR.hint))])] });
const msg = (who, t, time) => { const i = text(N('ChatMessage', { Author: who, State: 'Default' }, { Message: t }, { w: 'fill' }), 'text', time); const m = i.findOne((n) => n.name === 'Message'); PEND.push(figma.loadFontAsync(m.fontName).then(() => { if (m.width > 250) { m.textAutoResize = 'HEIGHT'; m.resize(250, m.height); } })); return i; };
const chat = screen('BZ-BE-040', 'Чат по записи', { gap: 10, head: head('Дана К.', { sub: 'BT-10482 · 28 дек, 12:00', right: ['list'] }),
  body: [msg('other', 'Здравствуйте! Можно прийти на 10 минут позже?', '11:02'), msg('me', 'Здравствуйте, Дана. Да, мастер подождёт.', '11:05'), msg('other', 'Спасибо!', '11:06'), msg('me', 'Если задержитесь дольше — предупредите, пожалуйста.', '11:07')],
  foot: N('ChatComposer', { State: 'Default' }, {}, { w: 'fill' }) });
return await put('be', [salon, rules, clients, finance, analytics, reviews, chats, chat]);
},
async () => {
const brand = () => { const petal = (tl, tr, br, bl, fill) => { const p = F({ w: 30, h: 30, fill }); p.topLeftRadius = tl; p.topRightRadius = tr; p.bottomRightRadius = br; p.bottomLeftRadius = bl; return p; };
  return F({ n: 'brand', w: 'fill', gap: 4, align: 'CENTER' }, F({ gap: 3 }, H({ gap: 3 }, petal(15,15,6,15,CUR.acc), petal(15,15,15,6,'prim:violet/450')), H({ gap: 3 }, petal(15,6,15,15,'prim:violet/450'), petal(6,15,15,15,CUR.acc))), Tb('ZANGAR', 'headline/medium'), H({ r: 99, fill: CUR.acc, p: [2, 14] }, Tb('BUSINESS', 'label/overline', W))); };
const status = () => H({ n: 'status bar', w: 'fill', p: [12, 24, 4, 24], justify: 'SPACE_BETWEEN' }, Tb('9:41', 'body/strong'), Tb('●●● ▮', 'body/small'));
const art = (icon, h = 130) => F({ n: 'illustration placeholder', w: 'fill', h, r: 24, fill: CUR.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, 'prim:violet/150', 64));
const center = (t, style, color) => Tb(t, style, color, { w: 'fill', align: 'CENTER' });
const signin = screen('BZ-HS-002', 'Вход в бизнес-аккаунт', { gap: 14, p: [4, 20, 16, 20], head: [status(), H({ w: 'fill', p: [0, 20], justify: 'MAX' }, H({ r: 12, p: [8, 12], gap: 6, fill: CUR.card }, I('grid', CUR.acc, 18), Tb('RU', 'label/badge', CUR.acc), I('chevron-down', CUR.acc, 16)))],
  body: [brand(), center('Вход в бизнес-аккаунт', 'headline/small'), center('Введите номер телефона, чтобы войти или зарегистрировать компанию', 'body/medium'),
    text(N('PhoneInput', { State: 'Default' }, { Label: 'Номер телефона', 'Show helper': false }, { w: 'fill' }), 'value', '700 123 45 67'),
    btn('Продолжить  →'), H({ w: 'fill', gap: 12 }, F({ w: 'fill', h: 1, fill: CUR.line }), Tb('или', 'body/small', CUR.hint), F({ w: 'fill', h: 1, fill: CUR.line })), btn('Войти с Passkey', 'secondary', { icon: 'lock' }), art('grid', 140)] });
const form = (on, icon, t, s) => F({ n: 'business form', w: 'fill', h: 124, p: 10, gap: 4, r: 14, fill: on ? CUR.soft : CUR.card, stroke: on ? CUR.acc : CUR.soft }, H({ gap: 10 }, radio(on), I(icon, CUR.acc, 24)), Tb(t, 'label/large'), Tb(s, 'body/small', CUR.hint, { w: 'fill' }));
const company = screen('BZ-HS-005', 'Регистрация компании', { gap: 10, p: [0, 20, 16, 20], head: [status(), H({ w: 'fill', p: [0, 16] }, I('arrow-left', CUR.acc))],
  body: [brand(), center('Регистрация компании', 'headline/small'), center('Укажите сведения о вашей компании', 'body/medium'),
    Tb('Форма бизнеса *', 'label/badge'), H({ w: 'fill', gap: 8 }, form(true, 'home', 'ТОО', 'Юридическое лицо'), form(false, 'inbox', 'ИП', 'Индивидуальный предприниматель')),
    field('БИН *', 'Введите БИН (12 цифр)'), field('Название компании *', 'Официальное название по документам'), select('Сфера деятельности *', 'Выберите основную сферу'), btn('Продолжить  →')] });
const tl = (state, title, time) => N('TimelineStep', { State: state }, { Title: title, Time: time || ' ', 'Show time': !!time }, { w: 'fill' });
const applied = screen('BZ-HS-008', 'Заявка на подключение', { gap: 10, p: [4, 20, 16, 20], head: status(),
  body: [brand(), center('Заявка на подключение', 'headline/small'), center('Ваша заявка отправлена на проверку модераторами ZANGAR', 'body/medium'), art('task-alt', 120),
    card({ gap: 0 }, tl('done', 'Заявка отправлена', '08 дек 2026, 14:32'), tl('current', 'Проверка данных', 'Обычно занимает до 1 рабочего дня'), tl('upcoming', 'Решение по заявке'), tl('upcoming', 'Подключение компании')),
    note('Мы проверяем ваши данные (БИН, компанию и контактную информацию). О результате сообщим в приложении и по SMS.'),
    btn('Обновить статус', 'secondary'), btn('Выйти', 'text')] });
const nf = (icon, fill, color, title, sub, time, unread) => card({ p: 10, fill }, H({ w: 'fill', gap: 10 }, circle(icon, { r: 99, color, fill: CUR.card }), col2(title, sub, { ts: 'label/badge' }), right(Tb(time, 'body/small', CUR.hint), unread ? F({ w: 8, h: 8, r: 99, fill: 'danger' }) : null)));
const notifications = screen('BZ-HS-015', 'Уведомления', { gap: 6, head: header({ back: true, right: ['check'], title: 'Уведомления', center: true, extra: [H({ w: 'fill', gap: 8, justify: 'CENTER' }, ['Все', 'Заказы', 'Компания', 'Система'].map((l, k) => H({ r: 99, p: [8, 14], fill: k ? 'prim:violet/450' : CUR.card }, Tb(l, 'label/badge', k ? W : CUR.acc))))] }),
  body: [Tb('Сегодня', 'label/badge'), nf('calendar', CUR.card, CUR.acc, 'Новый заказ №HS-45828', 'Услуга: Сантехник · Замена смесителя', '14:26', true), nf('check-circle', 'successBg', 'successFg', 'Заказ завершён №HS-45819', 'Клиент подтвердил выполнение', '13:10'), nf('clock', 'pendingBg', 'pendingFg', 'Требуется назначить специалиста', 'Заказ №HS-45824 ждёт назначения', '12:37', true), nf('user', CUR.soft, CUR.acc, 'Новый специалист', 'Айдар Н. отправил заявку в вашу компанию', '11:02'),
    Tb('Вчера', 'label/badge'), nf('wallet', CUR.card, CUR.acc, 'Оплата по заказу №HS-45817', 'Получен платёж: 25 000 ₸', '19:48'), nf('home', CUR.card, CUR.acc, 'Заявка компании одобрена', 'Компания успешно прошла проверку', '16:20'), nf('info', CUR.card, CUR.acc, 'Обновление приложения', 'Доступна новая версия ZANGAR Business', '10:05')] });
const head = (title) => header({ back: true, right: ['more'], title, center: true });
const set = (icon, k, v) => H({ w: 'fill', gap: 12 }, I(icon, CUR.acc, 22), Tb(k, 'body/medium'), Tb(v, 'body/small', CUR.ink, { w: 'fill', align: 'RIGHT' }), I('chevron-right', CUR.acc, 18));
const big = (icon, t, s) => H({ w: 'fill', gap: 12, p: [2, 0] }, I(icon, CUR.acc, 24), col2(t, s), chev());
const profile = screen('BZ-HS-064', 'Профиль компании', { gap: 8, head: head('Профиль компании'),
  body: [card({}, H({ w: 'fill', gap: 12 }, circle('home', { s: 72, r: 16, i: 36 }), F({ w: 'fill', gap: 2 }, Tb('ZANGAR Services', 'title/medium'), Tb('ТОО «ZANGAR Services»', 'body/small'), badge('success', 'Верифицирована')), chev())),
    card({}, Tb('Основная информация', 'label/large'), set('calendar', 'Сфера деятельности', 'Бытовые услуги'), line(), set('grid', 'Описание', 'Сантехника, электрика…')),
    card({}, Tb('Контактные данные', 'label/large'), set('phone', 'Телефон', '+7 701 123 45 67'), line(), set('inbox', 'E-mail', 'business@zangar.kz')),
    card({}, Tb('Адрес и график работы', 'label/large'), set('map-pin', 'Адрес', 'г. Алматы, ул. Толе би, 123'), line(), set('calendar', 'График работы', 'Пн – Сб, 09:00 – 19:00')),
    list([big('bell', 'Уведомления', 'Заказы, сообщения, события'), big('shield', 'Безопасность', 'Пароль, вход, активные сессии'), big('chat', 'Поддержка', 'Помощь и обратная связь')])],
  foot: nav('hs', 5) });
const locked = (icon, k, v) => H({ w: 'fill', gap: 8, p: 8, r: 10, fill: CUR.card }, I(icon, CUR.acc, 18), Tb(k, 'body/small'), Tb(v, 'body/small', CUR.ink, { w: 'fill', align: 'RIGHT' }), I('lock', CUR.hint, 18));
const edit = screen('BZ-HS-063', 'Редактировать компанию', { gap: 8, head: head('Редактировать компанию'),
  body: [H({ w: 'fill', gap: 14 }, circle('home', { s: 80, r: 16, i: 40 }), F({ gap: 6 }, Tb('ZANGAR Services', 'title/medium'), badge('success', 'Верифицирована'))),
    field('Публичное название *', 'ZANGAR Services'), field('Описание деятельности', 'Бытовые услуги: сантехника, электрика, ремонт'), field('Контактный телефон *', '+7 701 123 45 67'), field('Электронная почта *', 'business@zangar.kz'),
    card({ fill: CUR.soft, gap: 6 }, Tb('Юридические данные', 'label/large'), locked('home', 'Юридическое название', 'ТОО «ZANGAR Services»'), locked('list', 'БИН', '220540012345')),
    note('Юридические данные можно изменить через ZANGAR Control.')],
  foot: bar(btn('Сохранить изменения')) });
const wsRow = (icon, t, s, on) => row(icon, t, s, radio(on), { s: 44 });
const ws = F({ n: 'BZ-BE-041 · Рабочее пространство', w: 390, h: 844, fill: CUR.bg, clip: true },
  F({ n: 'dimmed parent', w: 'fill', h: 'fill' }, header({ title: 'Ещё' }), F({ w: 'fill', p: 12 }, card({}, row('home', 'Студия «Лаванда»', 'Beauty · Алматы')))),
  F({ n: 'bottom sheet', w: 'fill', p: [10, 16, 24, 16], gap: 12, fill: CUR.card }, F({ w: 'fill', align: 'CENTER' }, F({ w: 40, h: 4, r: 2, fill: CUR.soft })), Tb('Рабочее пространство', 'title/medium'), Tb('Доступны направления, к которым подключён ваш аккаунт.', 'body/small', CUR.hint, { w: 'fill' }),
    list([wsRow('wrench', 'Студия «Лаванда»', 'Beauty · салон красоты', true), wsRow('home', 'Мастер Сервис Пример', 'Home Services · услуги на дому', false)]), btn('Переключить')));
const sheet = ws.children[1]; sheet.topLeftRadius = 24; sheet.topRightRadius = 24;
const scrim = figma.createRectangle(); scrim.name = 'scrim'; scrim.fills = paint('ink'); scrim.opacity = 0.5; ws.appendChild(scrim); scrim.layoutPositioning = 'ABSOLUTE'; scrim.resize(390, 844 - sheet.height); scrim.x = 0; scrim.y = 0;
return await put('pf', [signin, company, applied, notifications, profile, edit, ws]);
},
];
return await BATCHES[BATCH]();
}
