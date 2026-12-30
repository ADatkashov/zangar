// Client screens, second set (page 01 — Client): the rest of Beauty (CL-BE-002..042) and Home Services (CL-HS-012..051).
// One use_figma call:
//   const PAGE_ID = '32:1478', SECTION_ID = '32:1479';   // put() takes the section id of each batch itself
//   + 08-screens-lib.js + the "helpers" block of 10-client-screens.js
//   + "{" + the "helpers" block below + ONE batch + "}"   (the braces let these helpers shadow those of script 10).
// Each batch appends a new row under the existing frames. Red notes were checked against apps/zangar_client on
// 2026-12-30. Not built: CL-HS-050 (summary collage, not a screen), CL-PF-003..005 (no visual reference).
// ---- helpers ----
// Helpers that differ from script 10.
const info = (text, icon = 'info') => H({ n: 'info', w: 'fill', p: 12, gap: 10, r: 14, fill: A.soft, align: 'MIN' }, icon ? I(icon, A.acc, 20) : null, T(text, 'body/small', A.ink, { w: 'fill' }));
const sw = (on) => N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const check = (on) => N('Checkbox', { Checked: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const textarea = (value, count, h = 88, c) => F({ n: 'textarea', w: 'fill', h, p: 12, r: 12, stroke: A.line, fill: A.card, justify: 'SPACE_BETWEEN' }, T(value, 'body/medium', c || A.ink, { w: 'fill' }), count ? small(count, DIM, { w: 'fill', align: 'RIGHT' }) : null);
const addPhoto = (w = 100, h = 76, label = 'Добавить') => F({ n: 'add photo', w, h, r: 12, stroke: A.acc, align: 'CENTER', justify: 'CENTER', gap: 4 }, I('camera', A.acc), small(label, A.acc));
const field = (label, value, o = {}) => F({ n: 'field', w: 'fill', gap: 4 }, label ? T(label, 'label/badge') : null, H({ n: 'input', w: 'fill', h: 48, p: [0, 14], gap: 10, r: 14, fill: A.card, stroke: A.line }, o.icon ? I(o.icon, o.ic || A.ink, 20) : null, T(value, 'body/medium', o.hint ? DIM : A.ink, { w: 'fill' }), o.right ? I(o.right, A.ink, 18) : null));
const searchBox = (hint, o = {}) => H({ n: 'search', w: 'fill', h: 48, p: [0, 14], gap: 10, r: 14, fill: 'client:field', stroke: A.line }, I('search', A.ink, 20), T(hint, 'body/medium', o.value ? A.ink : DIM, { w: 'fill' }), o.icon ? I(o.icon, A.ink, 18) : null);
// Appends one new row below the section content; annotations go under their frames; later sections shift down.
async function put(sectionId, items) {
  await Promise.all(PEND);
  const s = await figma.getNodeByIdAsync(sectionId);
  for (const [, f] of items) for (const c of s.children.slice()) if (c.id !== f.id && (c.name === f.name || c.name === 'annotation ' + f.name.split(' · ')[0])) c.remove();
  const mine = items.map(([, f]) => f.id);
  const y = s.children.filter((c) => !mine.includes(c.id)).reduce((m, c) => Math.max(m, c.y + c.height), 0) + 120;
  let x = 80; const out = [];
  for (const [id, f, note] of items) {
    s.appendChild(f); f.x = x; f.y = y;
    if (note) {
      const a = F({ n: 'annotation ' + id, w: f.width, p: 12, r: 12, fill: 'card', stroke: 'danger', sw: 2 }, T('Не реализовано: ' + note, 'body/strong', 'danger', { w: 'fill' }));
      s.appendChild(a); await Promise.all(PEND); a.x = x; a.y = y + f.height + 16;
    }
    x += f.width + 80; out.push({ id, nodeId: f.id, overflow: overflow(f) });
  }
  const size = s.children.reduce((m, c) => [Math.max(m[0], c.x + c.width + 80), Math.max(m[1], c.y + c.height + 80)], [2400, 1200]);
  s.resizeWithoutConstraints(size[0], size[1]);
  let top = 0;
  for (const o of page.children.filter((c) => c.type === 'SECTION' && c.name !== 'Local components').sort((a, b) => a.y - b.y)) { o.y = top; top += o.height + 200; }
  return out;
}
// Line icons with the path data of design/beauty/client/screens.js (the library has no beauty icons).
const P = { comb: 'M4 4h16v4H8v12H4zM11 8v8M14 8v8M17 8v8M20 8v8', scissors: 'M6 6a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM6 15a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM8 11l12-8M8 16l12 6M12 12l4 3', makeup: 'M5 3h4v10H5zM6 13v8h2v-8M14 5h7v16h-7zM16 8h3M16 12h3M16 16h3', nails: 'M7 3h4v7H7zM5 10h8v11H5zM17 3h3v18h-3zM17 8h3', brow: 'M3 15c5-7 13-8 18-3M5 17c5-5 10-6 14-3M6 8l1-3M12 7V4M18 8l2-3', care: 'M7 8h10v13H7zM10 8V4h7M14 4v2M10 12h4M10 15h4', spa: 'M12 20C5 20 2 13 2 9c5 0 8 3 10 7 2-4 5-7 10-7 0 4-3 11-10 11zM12 16c-4-4-4-8 0-12 4 4 4 8 0 12z', grid: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z', alert: 'M12 3L2 21h20zM12 10v4M12 17h.1', repeat: 'M4 9a7 7 0 0 1 12-3l3 3M19 4v5h-5M20 15a7 7 0 0 1-12 3l-3-3M5 20v-5h5', route: 'M12 21s7-6 7-12a7 7 0 0 0-14 0c0 6 7 12 7 12zM9 9l6-2-2 6-1-3z', power: 'M12 3v9M7 6a8 8 0 1 0 10 0', headset: 'M4 14v-2a8 8 0 0 1 16 0v2M4 14h3v5H4zM17 14h3v5h-3zM19 19c0 2-3 2-6 2', trash: 'M4 7h16M10 7V4h4v3M6 7l1 14h10l1-14M10 11v6M14 11v6', globe: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM3 12h18M12 3c3 3 3 15 0 18-3-3-3-15 0-18z', laptop: 'M5 5h14v10H5zM2 18h20', doc: 'M6 3h9l4 4v14H6zM9 12h7M9 16h7', logout: 'M14 4H5v16h9M10 12h11M17 8l4 4-4 4', refresh: 'M20 11a8 8 0 1 0-2 6M20 4v7h-7', card: 'M3 6h18v12H3zM3 10h18M6 14h4', arrow: 'M4 12h15M13 6l6 6-6 6', clip: 'M6 4h12v17H6zM9 4V2h6v2M9 10h6M9 14h6', briefcase: 'M4 8h16v12H4zM9 8V5h6v3M4 13h16', building: 'M5 21V4h9v17M14 10h5v11M8 8h3M8 12h3M8 16h3M3 21h18', mail: 'M3 6h18v12H3zM3 7l9 7 9-7', key: 'M8 15a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM11 9l9 0M17 9v4M20 9v3', layers: 'M12 3l9 5-9 5-9-5zM3 13l9 5 9-5', expand: 'M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7' };
function S(key, color, size = 24) {
  const n = figma.createNodeFromSvg('<svg width="24" height="24" viewBox="0 0 24 24" fill="none"><path d="' + P[key] + '" stroke="#000000" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>');
  n.name = 'icon ' + key; n.fills = [];
  for (const v of n.findAll(() => true)) if ('strokes' in v && v.strokes.length) v.strokes = paint(color || A.acc);
  if (size !== 24) n.rescale(size / 24);
  return n;
}
const absolute = (parent, child, x, y) => { parent.appendChild(child); child.layoutPositioning = 'ABSOLUTE'; child.x = x; child.y = y; return child; };
const NAVS = [['home', 'Главная'], ['grid', 'Сервисы'], ['inbox', 'Заказы'], ['user', 'Профиль']];
const tabbar = (sel, items = NAVS) => nav4(items, sel);
// Dimmed screen with a bottom sheet (or a centred dialog).
async function overlay(f, sheet, dialog) {
  await Promise.all(PEND);
  const scrim = F({ n: 'scrim', w: 390, h: f.height, fill: A.ink }); scrim.opacity = 0.45; absolute(f, scrim, 0, 0);
  f.appendChild(sheet); sheet.layoutPositioning = 'ABSOLUTE'; await Promise.all(PEND);
  sheet.x = dialog ? (390 - sheet.width) / 2 : 0; sheet.y = dialog ? Math.round((f.height - sheet.height) / 2) : f.height - sheet.height;
  return f;
}
const sheetBox = (...k) => F({ n: 'bottom sheet', w: 390, p: [20, 18, 24, 18], gap: 12, r: 24, fill: A.card }, ...k);
const hug = (b) => { PEND.push(Promise.all(PEND.slice()).then(() => { b.layoutSizingHorizontal = 'HUG'; })); return b; };
const cta = (sub, price, label, off) => F({ n: 'total bar', w: 'fill', fill: A.card }, hr(), H({ w: 'fill', p: [10, 16, 20, 16], justify: 'SPACE_BETWEEN' }, F({}, small(sub), T(price, 'headline/small', A.acc)), hug(btn(label, 'primary', { w: 'hug', state: off ? 'Disabled' : 'Default' }))));
const oneCta = (label, o = {}) => F({ n: 'action bar', w: 'fill', fill: A.card }, hr(), actions(btn(label, 'primary', o)));
const chips = (labels, on = [], wrap) => H({ n: 'chips', w: 'fill', gap: 8, wrap, clip: !wrap }, labels.map((l, i) => chip(l, on.includes(i))));
const cityPill = () => H({ n: 'city pill', p: [5, 10], r: 8, fill: A.soft, gap: 4 }, I('map-pin', A.acc, 14), T('Алматы ⌄', 'label/badge', A.acc));
const sec = (t, right) => H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2(t), right ? T(right, 'label/large', A.acc) : null);
const CATS = [['comb', 'Барбер'], ['scissors', 'Стрижки'], ['makeup', 'Окрашивание'], ['nails', 'Ногти'], ['brow', 'Брови'], ['care', 'Уход'], ['spa', 'Макияж'], ['grid', 'Массаж']];
const catTile = ([k, t]) => F({ n: 'category ' + t, w: 'fill', h: 72, r: 14, fill: A.soft, gap: 6, align: 'CENTER', justify: 'CENTER' }, S(k), T(t, 'label/badge'));
const cats = () => F({ n: 'categories', w: 'fill', gap: 8 }, row2({ gap: 8 }, CATS.slice(0, 4).map(catTile)), row2({ gap: 8 }, CATS.slice(4).map(catTile)));
const heart = (liked) => F({ n: 'favorite', w: 32, h: 32, r: 99, fill: A.card, align: 'CENTER', justify: 'CENTER' }, I('heart', liked ? 'danger' : A.ink, 18));
const salon = (name, rate, addr, price, liked) => { const p = photo(342, 96, 10); absolute(p, heart(liked), 302, 8); return card({ p: 8 }, p, row2({ justify: 'SPACE_BETWEEN' }, T(name, 'label/large'), T(rate, 'body/small')), row2({ justify: 'SPACE_BETWEEN' }, small(addr), T('от ' + price, 'label/badge', A.acc))); };
const S1 = (l) => salon('Студия «Лаванда-Тест»', '★ 4,8 (41)', 'ул. Примерная, 12', '4 000 ₸', l);
const S2 = (l) => salon('Барбершоп «Север-Демо»', '★ 4,7 (28)', 'пр. Образцовый, 3', '4 500 ₸', l);
const S3 = (l) => salon('Nail-студия «Мята»', 'Пока нет оценок', 'мкр. Демо, 8', '5 000 ₸', l);
const beautyHead = (title) => bhead(title, cityPill());
const salonHead = (tab) => [bhead('Лаванда-Тест', sq('heart', 'danger')), F({ w: 'fill', p: [0, 16], gap: 10 }, centered('★ 4,8 (41 отзыв) · Открыто до 20:00', 'body/small', DIM), chips(['Услуги', 'Мастера', 'Отзывы', 'О салоне'], [tab]))];
const choice = (on, left, right) => card({ d: 'H', align: 'CENTER', stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card, gap: 12 }, left, right);
const summary = () => card({ gap: 2 }, row2({ justify: 'SPACE_BETWEEN' }, T('Студия «Лаванда-Тест»', 'label/large'), T('Изменить', 'label/large', A.acc)), kv('Женская стрижка · 60 мин', '8 000 ₸'), hr(), kv('Маникюр с покрытием · 60 мин', '5 000 ₸'));
const confirmBody = () => [summary(), h2('Детали записи'), kvCard(kv('Когда', 'Пн, 28 декабря · 16:00 – 18:00'), kv('Мастер', 'Тестова А.'), kv('Адрес', 'ул. Примерная, 12'), kv('Длительность', '120 мин')), h2('Оплата'), kvCard(kv('Стоимость услуг', '13 000 ₸'), kv('Комиссия ZANGAR', '0 ₸'), kv('Итого салону', '13 000 ₸')), info('Платите салону напрямую после визита. Способ оплаты выбирается в записи.', 'shield')];
const numSteps = (cur) => H({ n: 'stepper', w: 'fill', align: 'MIN' }, ['Создана', 'Подтверждена', 'Визит', 'Завершена'].map((t, k) => F({ w: 'fill', gap: 4, align: 'CENTER' }, F({ n: 'dot', w: 26, h: 26, r: 99, fill: k <= cur ? A.acc : A.soft, align: 'CENTER', justify: 'CENTER' }, k < cur ? I('check', A.on, 14) : T(String(k + 1), 'label/badge', k === cur ? A.on : DIM)), small(t, k <= cur ? A.acc : DIM))));
const two = (a, ia, b, ib, bColor) => row2({ gap: 10 }, soft(a, ia, { w: 'fill', r: 12, h: 40, color: A.acc }), soft(b, ib, { w: 'fill', r: 12, h: 40, color: bColor || A.acc }));
const salonMini = () => card({ gap: 10 }, row2({}, avatar('МТ'), col1(T('Студия «Лаванда-Тест»', 'label/large'), small('Мастер Тестова А.'))), two('Чат', 'chat', 'Маршрут', 'map-pin'));
const bookingInfo = (extra = []) => kvCard([['Когда', 'Пн, 28 декабря · 16:00'], ['Адрес', 'ул. Примерная, 12'], ['Женская стрижка', '8 000 ₸'], ['Маникюр с покрытием', '5 000 ₸'], ['Итого · 120 мин', '13 000 ₸'], ...extra].map(([k, v]) => kv(k, v)));
const day = (w, d, on) => F({ w: 45, h: 56, r: 12, fill: on ? A.acc : A.card, stroke: on ? A.acc : A.line, align: 'CENTER', justify: 'CENTER' }, small(w, on ? A.on : A.ink), T(d, 'title/medium', on ? A.on : A.ink));
const days = (sel) => H({ n: 'days', w: 'fill', gap: 7 }, [['пн', '28'], ['вт', '29'], ['ср', '30'], ['чт', '31'], ['пт', '1'], ['сб', '2'], ['вс', '3']].map(([w, d], k) => day(w, d, k === sel)));
const stateView = (iconNode, title, message, action, o = {}) => F({ n: 'state', w: 'fill', h: 'fill', gap: 14, align: 'CENTER', justify: 'CENTER', p: [0, 24] }, F({ w: 80, h: 80, r: 24, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, iconNode), centered(title, 'title/large'), centered(message, 'body/medium', DIM), action ? hug(btn(action, 'primary', { w: 'hug' })) : null);
const skel = (w, h, r = 8) => F({ n: 'skeleton', w, h, r, fill: A.soft });
const otp = (digits, cur) => row2({ gap: 8 }, digits.map((v, k) => F({ n: 'otp cell', w: 'fill', h: 52, r: 12, fill: A.card, stroke: k === cur ? A.acc : A.line, sw: k === cur ? 2 : 1, align: 'CENTER', justify: 'CENTER' }, T(v || ' ', 'headline/small'))));
const brand = () => F({ n: 'brand placeholder', w: 'fill', gap: 8, align: 'CENTER' }, F({ w: 56, h: 56, r: 16, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('star', A.on, 28)), T('ZANGAR', 'headline/medium'));

// ---- batch B1 (32:1480) ----
const NB = 'в приложении Client нет экранов Beauty. ';
const srch = (h) => searchBox(h, { icon: 'menu' });
const vert = (t, sub, ic) => F({ w: 'fill', h: 130, p: 14, gap: 4, r: 18, fill: A.soft, justify: 'SPACE_BETWEEN' }, F({ w: 'fill', gap: 4 }, T(t, 'title/medium'), small(sub, DIM, { w: 'fill' })), F({ w: 'fill', align: 'MAX' }, ic));
const be2 = screen('CL-BE-002 · Сервисы', { head: [beautyHead('Сервисы')], body: [srch('Услуга, салон или мастер…'),
  row2({}, vert('Дом и ремонт', 'Сантехника, электрика, уборка', I('wrench', A.acc, 40)), vert('Красота', 'Волосы, ногти, барбер, уход', S('scissors', A.acc, 40))),
  F({ n: 'banner', w: 'fill', p: 16, gap: 4, r: 18, fill: 'client:bannerStart' }, T('Оплата напрямую', 'title/medium', 'prim:white/0'), T('Один аккаунт для всех сервисов · 0% комиссии', 'body/small', 'prim:white/0')),
  h2('Популярные направления'), cats()], foot: [tabbar(2)] });
const be3 = screen('CL-BE-003 · Каталог красоты', { head: [beautyHead('Красота')], body: [srch('Салон, услуга или мастер…'), cats(), chips(['Сегодня свободно', 'Рядом', 'По рейтингу', 'По названию'], [2]), sec('Салоны', '28'), S1(true), S2()], foot: [tabbar(2)] });
const be4 = screen('CL-BE-004 · Результаты поиска', { head: [beautyHead('Поиск')], body: [searchBox('стрижка', { value: true, icon: 'close' }), chips(['Сегодня свободно', 'Рядом', 'По рейтингу'], [0]), h2('Найдено: 2'), S1(true), S2(), centered('Поиск по названию салона, мастеру и услуге', 'body/small', DIM)], foot: [tabbar(2)] });
const backdrop = (name) => screen(name, { head: [beautyHead('Красота')], body: [srch('Салон, услуга или мастер…'), cats()], foot: [tabbar(2)] });
const label = (t) => T(t, 'label/badge');
const be5 = backdrop('CL-BE-005 · Фильтры');
await overlay(be5, sheetBox(T('Фильтры', 'title/large'), label('Категория'), chips(['Все', 'Барбершоп', 'Стрижки', 'Окрашивание', 'Ногти', 'Брови', 'Макияж'], [2], true), label('Сортировка'), chips(['По рейтингу', 'По названию', 'Рядом'], [0], true),
  row2({ justify: 'SPACE_BETWEEN' }, col1(T('Свободно сегодня', 'label/large'), small('Есть хотя бы одно окно')), sw(true)), small('Для сортировки «Рядом» нужен доступ к геопозиции.'), btn('Показать салоны'), centered('Сбросить', 'label/large', A.acc)));
const be6 = backdrop('CL-BE-006 · Выбор города');
await overlay(be6, sheetBox(T('Ваш город', 'title/large'), ['Алматы', 'Астана', 'Шымкент'].map((c, n) => choice(!n, T(c, 'label/large', A.ink, { w: 'fill' }), radio(!n)))));
const svcRow = ([t, d, p], on) => choice(on, col1(T(t, 'label/large'), small(d)), H({ gap: 8 }, T(p, 'label/large', A.acc), I(on ? 'check' : 'plus', A.acc, 16)));
const be8 = screen('CL-BE-008 · Салон: выбраны услуги', { head: salonHead(0), body: [h2('Выберите услуги'), [['Женская стрижка', '60 мин', '8 000 ₸'], ['Укладка волос', '45 мин', '6 000 ₸'], ['Маникюр с покрытием', '60 мин', '5 000 ₸'], ['Окрашивание в тон', '150 мин', 'от 18 000 ₸']].map((v, n) => svcRow(v, n === 0 || n === 2)), small('До 10 услуг одного салона, не более 8 часов.')], foot: [cta('2 услуги · 120 мин', '13 000 ₸', 'Выбрать время →')] });
const review = (stars, t, s, d) => card({}, row2({ justify: 'SPACE_BETWEEN' }, T(stars, 'body/medium', 'prim:orange/450'), small(d)), T(t, 'body/medium', A.ink, { w: 'fill' }), small(s));
const be10 = screen('CL-BE-010 · Салон: отзывы', { head: salonHead(2), body: [row2({ justify: 'SPACE_BETWEEN' }, h2('Отзывы'), T('★ 4,8 (41)', 'body/small')),
  review('★★★★★', 'Всё прошло отлично, мастер учла пожелания по длине.', 'Женская стрижка · Тестова А.', '27 декабря'), review('★★★★', 'Хороший маникюр, но начали на 10 минут позже.', 'Маникюр с покрытием · Образцова В.', '22 декабря'), review('★★★★★', 'Чисто, спокойно, записывали без ожидания.', 'Укладка волос', '15 декабря')] });
await Promise.all(PEND);
for (const t of be10.findAll((n) => n.type === 'TEXT' && n.characters.startsWith('★★'))) t.fills = paint('prim:orange/450');
const be11 = screen('CL-BE-011 · Салон: о салоне', { head: salonHead(3), body: [h2('Часы работы'), kvCard(kv('Понедельник – пятница', '10:00 – 20:00'), kv('Суббота', '10:00 – 19:00'), kv('Воскресенье', 'Выходной')),
  h2('Адрес'), card({}, T('Алматы, ул. Примерная, 12', 'body/medium'), T('Открыть в картах', 'label/large', A.acc)), h2('Направления'), chips(['Стрижки и укладки', 'Окрашивание', 'Ногти'], [], true), h2('Оплата'), info('Напрямую салону после визита · 0% комиссии ZANGAR', null)] });
return await put('32:1480', [['CL-BE-002', be2, NB + 'Карточка «Красота» на экране «Сервисы» никуда не ведёт.'], ['CL-BE-003', be3, NB + 'Каталог салонов.'], ['CL-BE-004', be4, NB + 'Поиск салонов.'], ['CL-BE-005', be5, NB + 'Фильтры салонов.'], ['CL-BE-006', be6, NB + 'Списка городов для Beauty нет в API.'], ['CL-BE-008', be8, NB + 'Выбор услуг салона.'], ['CL-BE-010', be10, NB + 'Отзывы салона.'], ['CL-BE-011', be11, NB + 'Страница «О салоне».']]);

// ---- batch B2 (32:1480) ----
const NB = 'в приложении Client нет экранов Beauty. ';
const personCircle = () => F({ w: 48, h: 48, r: 99, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I('user', A.acc, 22));
const m = (av, name, sub, on) => choice(on, H({ w: 'fill', gap: 10 }, av, col1(T(name, 'label/large'), sub ? small(sub) : null)), radio(on));
const be12 = screen('CL-BE-012 · Выбор мастера', { head: [bhead('Выбор мастера')], body: [summary(), h2('Кто будет выполнять'), m(personCircle(), 'Любой свободный мастер', 'Салон назначит мастера'), m(avatar('МТ'), 'Мастер Тестова А.', null, true), m(avatar('МП'), 'Мастер Примеров Б.'), m(avatar('МО'), 'Мастер Образцова В.')], foot: [cta('2 услуги · 120 мин', '13 000 ₸', 'Далее →')] });
const who = (av, name, on) => card({ w: 112, h: 116, align: 'CENTER', justify: 'CENTER', stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card }, av, T(name, 'label/badge', A.ink, { align: 'CENTER', w: 'fill' }));
const be14 = screen('CL-BE-014 · Нет свободного времени', { head: [bhead('Дата и время')], body: [row2({ gap: 8 }, who(personCircle(), 'Любой свободный'), who(avatar('МТ'), 'Тестова А.', true), who(avatar('МП'), 'Примеров Б.')), h2('Когда вам удобно?'), days(2),
  card({ align: 'CENTER', p: 24, gap: 10 }, F({ w: 80, h: 80, r: 24, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I('clock', A.acc, 36)), centered('На 30 декабря всё занято', 'label/large'), centered('Выберите другую дату или любого свободного мастера.', 'body/small', DIM), soft('Любой свободный мастер', null, { r: 12, h: 40, color: A.acc }))], foot: [cta('Время не выбрано', '13 000 ₸', 'Далее →', true)] });
const repeatInfo = H({ n: 'info', w: 'fill', p: 12, gap: 10, r: 14, fill: A.soft, align: 'MIN' }, S('repeat', A.ink, 20), T('Услуги и мастер взяты из записи BP-10310. Цены актуальные, выберите новое время.', 'body/small', A.ink, { w: 'fill' }));
const be16 = screen('CL-BE-016 · Повторить запись', { head: [bhead('Повторить запись')], body: [repeatInfo, confirmBody()], foot: [cta('Проверьте время', '13 000 ₸', 'Выбрать время →')] });
const be17 = screen('CL-BE-017 · Слот заняли', { head: [bhead('Подтверждение записи')], body: confirmBody() });
await overlay(be17, sheetBox(T('Это время уже заняли', 'title/large'), T('Пока вы подтверждали запись, окно 16:00 забронировали. Выбранные услуги сохранены.', 'body/small', DIM, { w: 'fill' }), btn('Выбрать другое время'), soft('Любой свободный мастер', null, { r: 12, color: A.acc })));
const be18 = screen('CL-BE-018 · Запись создана', { h: 920, head: [bhead('Запись BP-10482')], body: [row2({ justify: 'SPACE_BETWEEN' }, badge('pending', 'Ожидает подтверждения'), small('28 дек · 16:00')), numSteps(0), h2('Запись создана'), small('Салон подтвердит запись. Мы сообщим об изменении статуса.', DIM, { w: 'fill' }), salonMini(), bookingInfo(), two('Перенести', null, 'Отменить', null, 'danger')], foot: [tabbar(3)] });
const order = (st, kind, title, price, meta, foot, act) => card({ gap: 8 }, row2({ justify: 'SPACE_BETWEEN' }, pill('Красота'), badge(kind, st)), row2({ justify: 'SPACE_BETWEEN' }, T(title, 'label/large'), T(price, 'label/large', A.acc)), small(meta), hr(), row2({ justify: 'SPACE_BETWEEN' }, small(foot), T(act + ' ›', 'label/large', A.acc)));
const ordersHead = (n) => [chips(['Активные (2)', 'Завершённые (3)'], [n]), chips(['Все', 'Дом и ремонт', 'Красота'], [2])];
const be20 = screen('CL-BE-020 · Заказы: активные записи', { head: [bhead('Мои заказы')], body: [ordersHead(0), order('Подтверждена', 'success', 'Стрижка + 1 услуга', '13 000 ₸', 'BP-10481 · Лаванда-Тест · 28 дек, 16:00', 'Оплата после визита', 'Открыть'), order('Ожидает салон', 'pending', 'Мужская стрижка', '4 500 ₸', 'BP-10490 · Север-Демо · 30 дек, 11:00', 'Оплата после визита', 'Открыть')], foot: [tabbar(3)] });
const be21 = screen('CL-BE-021 · Заказы: история', { head: [bhead('Мои заказы')], body: [ordersHead(1), order('Завершена', 'success', 'Маникюр с покрытием', '5 000 ₸', 'BP-10310 · Мята · 14 дек, 12:00', 'Оплата подтверждена', 'Оценить'), order('Отменена', 'danger', 'Укладка волос', '6 000 ₸', 'BP-10250 · Лаванда-Тест · 9 дек', 'Отменена вами', 'Повторить'), order('Неявка', 'danger', 'Коррекция бровей', '3 500 ₸', 'BP-10190 · Дуга · 2 дек', 'Отмечено салоном', 'Повторить')], foot: [tabbar(3)] });
const slot = (t, on, off) => F({ n: 'time slot', w: 'fill', h: 40, r: 10, fill: on ? A.acc : A.card, stroke: on ? A.acc : A.line, align: 'CENTER', justify: 'CENTER' }, T(t, 'body/medium', on ? A.on : off ? DIM : A.ink));
const be22 = screen('CL-BE-022 · Перенос записи', { head: [bhead('Перенести запись')], body: [info('Сейчас: пн, 28 декабря, 16:00 · Тестова А.\nУслуги, мастер и цена не меняются.', null), h2('Новое время'), days(1), row2({ gap: 8 }, slot('10:00', false, true), slot('11:30', true), slot('13:00'), slot('14:30')), row2({ gap: 8 }, slot('16:00'), slot('16:30'), slot('17:00'), slot('17:30'))], foot: [oneCta('Перенести на 29 декабря, 11:30')] });
return await put('32:1480', [['CL-BE-012', be12, NB + 'Выбор мастера.'], ['CL-BE-014', be14, NB + 'Слоты записи. Свободное время гостю недоступно (нужен токен).'], ['CL-BE-016', be16, NB + 'Повтор записи.'], ['CL-BE-017', be17, NB + 'Обработка занятого слота (409).'], ['CL-BE-018', be18, NB + 'Запись создана. Чата с салоном нет и в API.'], ['CL-BE-020', be20, NB + 'Записи в «Моих заказах».'], ['CL-BE-021', be21, NB + 'История записей.'], ['CL-BE-022', be22, NB + 'Перенос записи.']]);

// ---- batch B3 (32:1480) ----
const NB = 'в приложении Client нет экранов Beauty. ';
const stateCard = (ic, title, sub) => card({ align: 'CENTER', p: 22, gap: 10 }, F({ w: 80, h: 80, r: 24, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I(ic, A.acc, 36)), centered(title, 'label/large'), centered(sub, 'body/small', DIM));
const be23 = screen('CL-BE-023 · Отмена записи', { h: 866, head: [bhead('Запись BP-10481')], body: [numSteps(1), salonMini(), bookingInfo()], foot: [tabbar(3)] });
await overlay(be23, sheetBox(T('Отменить запись?', 'title/large'), small('28 декабря, 16:00 · Студия «Лаванда-Тест»'), T('Причина (необязательно)', 'label/badge'), textarea('Изменились планы', null, 76), F({ n: 'danger button', w: 'fill', h: 48, r: 14, fill: 'danger', align: 'CENTER', justify: 'CENTER' }, T('Отменить запись', 'body/strong', 'onDanger')), soft('Оставить запись', null, { r: 12, color: A.acc })));
const be24 = screen('CL-BE-024 · Запись отменена', { head: [bhead('Запись BP-10481')], body: [row2({ justify: 'SPACE_BETWEEN' }, badge('danger', 'Отменена'), small('28 дек · 16:00')), stateCard('close', 'Запись отменена', 'Причина: изменились планы'), bookingInfo(), btn('Повторить запись')], foot: [tabbar(3)] });
const notif = (ic, t, s, time, unread) => card({ d: 'H', align: 'MIN', gap: 12 }, ic, F({ w: 'fill', gap: 2 }, T(t, 'label/large', A.ink, { w: 'fill' }), small(s), small(time)), unread ? F({ w: 8, h: 8, r: 99, fill: A.acc }) : null);
const be25 = screen('CL-BE-025 · Уведомления', { head: [bhead('Уведомления', sq('check'))], gap: 10, body: [h2('Сегодня'), notif(I('clock', A.ink, 20), 'Напоминание: визит сегодня в 16:00', 'Студия «Лаванда-Тест» · BP-10481', '14:00', true), notif(I('check', A.ink, 20), 'Запись подтверждена', 'Мужская стрижка · BP-10490', '09:12', true), h2('Ранее'), notif(I('user', A.ink, 20), 'Назначен мастер', 'Тестова А. · BP-10481', '27 декабря'), notif(S('repeat', A.ink, 20), 'Запись перенесена', 'Новое время: 28 декабря, 16:00', '26 декабря'), notif(I('close', A.ink, 20), 'Запись отменена', 'Укладка волос · BP-10250', '9 декабря')] });
const be26 = screen('CL-BE-026 · Настройки уведомлений', { head: [bhead('Настройки уведомлений')], body: [card({ d: 'H', align: 'CENTER' }, col1(T('Push-уведомления', 'label/large'), small('Статусы записей и оплаты')), sw(true)), info('Уведомления в приложении остаются, даже если push выключены.', null)] });
const msg = (t, time, me, w) => H({ n: 'message', w: 'fill', justify: me ? 'MAX' : 'MIN' }, F({ n: 'bubble', p: [10, 12], gap: 2, r: 14, fill: me ? A.acc : A.soft, align: 'MAX' }, T(t, 'body/medium', me ? A.on : A.ink, w ? { w } : {}), small(time, me ? A.on : DIM)));
const be27 = screen('CL-BE-027 · Чат с салоном', { head: [bhead('Чат')], gap: 8, body: [card({ d: 'H', align: 'CENTER', gap: 12 }, avatar('СЛ'), col1(T('Студия «Лаванда-Тест»', 'label/large'), small('Запись BP-10481 · 28 дек, 16:00'))), centered('Сегодня', 'body/small', DIM), msg('Здравствуйте! Ждём вас в 16:00.', '13:58'), msg('Добрый день! Можно прийти на 10 минут раньше?', '14:03', true, 270), msg('Да, конечно.', '14:05')],
  foot: [F({ n: 'composer', w: 'fill', fill: A.card }, hr(), H({ w: 'fill', p: [10, 16, 20, 16], gap: 8 }, field(null, 'Сообщение', { hint: true }), F({ n: 'send', w: 52, h: 48, r: 14, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, S('arrow', A.on, 20))))] });
for (const k of be27.findOne((n) => n.name === 'composer').findAll((n) => n.name === 'field')) k.layoutSizingHorizontal = 'FILL';
const payHead = (kind, st) => [row2({ justify: 'SPACE_BETWEEN' }, badge('success', 'Визит завершён'), badge(kind, st)), kvCard(kv('Салон', 'Лаванда-Тест'), kv('Услуги', 'Стрижка, маникюр'), kv('Комиссия ZANGAR', '0 ₸'), kv('К оплате салону', '13 000 ₸'))];
const hist = (a, b) => [h2('История'), kvCard(kv(a[0], a[1]), kv(b[0], b[1]))];
const warn = (...k) => F({ n: 'warning', w: 'fill', p: 12, gap: 2, r: 14, fill: 'pendingBg' }, ...k);
const wt = (t, s) => T(t, s || 'body/small', 'pendingFg', { w: 'fill' });
const be29 = screen('CL-BE-029 · Оплата: ждёт подтверждения салона', { head: [bhead('Оплата')], body: [payHead('pending', 'Проверяется'), warn(wt('Вы отметили оплату. Она считается проведённой только после подтверждения салоном.')), hist(['Выбран перевод', '18:05'], ['Вы отметили оплату', '18:07'])] });
const be30 = screen('CL-BE-030 · Оплата подтверждена', { head: [bhead('Оплата')], body: [payHead('success', 'Подтверждена'), stateCard('check', 'Салон подтвердил оплату', '13 000 ₸ · перевод'), hist(['Вы отметили оплату', '18:07'], ['Салон подтвердил', '18:20'])], foot: [oneCta('Оценить визит')] });
const be31 = screen('CL-BE-031 · Оплата оспорена', { head: [bhead('Оплата')], body: [payHead('danger', 'Спор'), warn(wt('Салон не подтвердил оплату', 'label/large'), wt('Причина: перевод не поступил.')), hist(['Вы отметили оплату', '18:07'], ['Салон отклонил', '18:40']), soft('Обратиться в поддержку', null, { r: 12, color: A.acc })], foot: [oneCta('Отметить оплату повторно')] });
return await put('32:1480', [['CL-BE-023', be23, NB + 'Отмена записи.'], ['CL-BE-024', be24, NB + 'Отменённая запись.'], ['CL-BE-025', be25, NB + 'Уведомления о записях; напоминаний по времени визита нет и в API.'], ['CL-BE-026', be26, NB + 'Настройки уведомлений Beauty.'], ['CL-BE-027', be27, 'чата клиента с салоном нет ни в приложении, ни в API Beauty.'], ['CL-BE-029', be29, NB + 'Ожидание подтверждения оплаты.'], ['CL-BE-030', be30, NB + 'Подтверждённая оплата.'], ['CL-BE-031', be31, NB + 'Спор по оплате. Обращения в поддержку по спору нет и в API Beauty.']]);

// ---- batch B4 (32:1480) ----
const NB = 'в приложении Client нет экранов Beauty. ';
const LOGIN = 'отдельного входа для Beauty в таком виде нет: приложение использует общий вход по телефону (кадры CL-HS-026/027, код из 6 цифр).';
const stars = T('★★★★★', 'body/medium', 'prim:orange/450');
await Promise.all(PEND); stars.fontSize = 36; stars.lineHeight = { unit: 'PIXELS', value: 46 }; stars.fills = paint('prim:orange/450');
const be32 = screen('CL-BE-032 · Отзыв о визите', { head: [bhead('Как всё прошло?')], body: [card({ d: 'H', align: 'CENTER', gap: 12 }, avatar('МТ'), col1(T('Мастер Тестова А.', 'label/large'), small('Лаванда-Тест · 13 000 ₸')), badge('success', 'Оплачен')), F({ w: 'fill', align: 'CENTER' }, stars), centered('Отлично · 5 из 5', 'label/large', A.acc), T('Что понравилось?', 'label/badge'), chips(['Вовремя', 'Качественно', 'Чисто и аккуратно'], [0, 1], true), T('Ваш отзыв', 'label/badge'), textarea('Всё прошло отлично, мастер учла пожелания по длине.', null, 96), card({ d: 'H', align: 'CENTER' }, T('Сохранить салон в избранное', 'label/large', A.ink, { w: 'fill' }), sw(true))], foot: [oneCta('Отправить отзыв')] });
const be33 = screen('CL-BE-033 · Отзыв отправлен на модерацию', { body: [stateView(I('check', A.acc, 36), 'Спасибо за отзыв', 'Он появится на странице салона после проверки. Имя автора не показывается.', 'К моим заказам')] });
const be34 = screen('CL-BE-034 · Избранные салоны', { head: [bhead('Избранное')], gap: 10, body: [S1(true), S2(true), S3(true)], foot: [tabbar(4)] });
const be35 = screen('CL-BE-035 · Избранное: пусто', { head: [bhead('Избранное')], body: [stateView(I('heart', A.acc, 36), 'Пока ничего нет', 'Нажмите на сердце на карточке салона, и он появится здесь.', 'Открыть каталог')], foot: [tabbar(4)] });
const be37 = screen('CL-BE-037 · Вход: номер телефона', { head: [bhead('Вход в ZANGAR')], body: [N('PhoneInput', { State: 'Filled' }, { Label: 'Номер телефона', 'Show helper': false }, { w: 'fill' }), small('Отправим SMS с кодом из 6 цифр.')], foot: [oneCta('Получить код')] });
const be38 = screen('CL-BE-038 · Вход: код из SMS', { head: [bhead('Введите код')], body: [small('Код отправлен на +7 (700) 000-00-00'), otp(['4', '1', '9', '', '', ''], 3), centered('Отправить повторно через 0:42', 'body/small', DIM)], foot: [oneCta('Войти', { state: 'Disabled' })] });
const skelCard = () => card({ p: 8, gap: 8 }, skel(342, 96, 10), skel(220, 14), skel(150, 11));
const be39 = screen('CL-BE-039 · Загрузка каталога', { head: [beautyHead('Красота')], body: [skel(358, 46, 14), [0, 1].map(() => row2({ gap: 8 }, [0, 1, 2, 3].map(() => skel(83, 72, 14)))), skel(120, 20), skelCard(), skelCard()], foot: [tabbar(2)] });
const state = (name, ic, title, msg, action) => screen(name, { head: [beautyHead('Красота')], body: [stateView(ic, title, msg, action)], foot: [tabbar(2)] });
const be40 = state('CL-BE-040 · Каталог: ничего не найдено', I('grid', A.acc, 36), 'Салонов не найдено', 'Попробуйте изменить фильтры, категорию или город.', 'Сбросить фильтры');
const be41 = state('CL-BE-041 · Ошибка загрузки', S('alert', A.acc, 36), 'Что-то пошло не так', 'Не удалось загрузить салоны. Попробуйте ещё раз.', 'Повторить');
const be42 = state('CL-BE-042 · Нет сети', I('wifi-off', A.acc, 36), 'Нет подключения к интернету', 'Проверьте соединение и попробуйте снова.', 'Повторить');
return await put('32:1480', [['CL-BE-032', be32, NB + 'Отзыв о визите в салон.'], ['CL-BE-033', be33, NB + 'Отзыв на модерации.'], ['CL-BE-034', be34, NB + 'Избранные салоны.'], ['CL-BE-035', be35, NB + 'Пустое избранное салонов.'], ['CL-BE-037', be37, LOGIN], ['CL-BE-038', be38, LOGIN], ['CL-BE-039', be39, NB + 'Загрузка каталога салонов.'], ['CL-BE-040', be40, NB + 'Пустой каталог.'], ['CL-BE-041', be41, NB + 'Ошибка загрузки салонов.'], ['CL-BE-042', be42, NB + 'Офлайн-состояние каталога салонов.']]);

// ---- batch H1 (32:1479) ----
const order = (title, right) => orderCard(title, ['№ Z-000002'], right, { pw: 96, ph: 64 });
const person = (name, sub, time) => H({ w: 'fill', gap: 10 }, avatar('ЕС', 44), col1(T(name, 'label/large'), small(sub)), time ? small(time) : null);
const quote = (t) => F({ w: 'fill', p: 12, r: 12, fill: A.soft }, T(t, 'body/medium', A.ink, { w: 'fill' }));
const line = (ic, t, v) => H({ w: 'fill', gap: 10, p: [4, 0] }, F({ w: 28, h: 28, r: 8, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, ic), T(t, 'body/medium', A.ink, { w: 'fill' }), T(v, 'label/large'));
const hs12 = screen('CL-HS-012 · Согласование сметы', { h: 996, head: [header('Согласование сметы')], gap: 10, body: [order('Установка смесителя', pill('Смета от мастера')),
  card({}, person('Ерлан С.', 'Мастер', 'Сегодня, 17:40'), quote('Сформировал смету на материалы и работы. Пожалуйста, ознакомьтесь и подтвердите.')),
  card({ gap: 6 }, h2('Смета'), line(I('wrench', A.acc, 18), 'Работа мастера (установка)', '4 000 ₸'), hr(), line(S('layers', A.acc, 18), 'Смеситель (материал)', '11 500 ₸'), hr(), line(S('layers', A.acc, 18), 'Расходные материалы (прокладки, лента и др.)', '500 ₸'), hr(), kv('Итого', '16 000 ₸', true), info('Сумма может измениться при изменении объёма работ и материалов.')),
  card({}, H({ gap: 8 }, I('camera', A.acc, 20), T('Фото материалов', 'label/large')), row2({ gap: 8 }, photo(79, 80), photo(79, 80), photo(79, 80), F({ w: 'fill', h: 80, r: 12, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, T('+3', 'title/medium', A.acc))))],
  foot: [actions(btn('Подтвердить смету'), soft('Обсудить изменения'))] });
const shot = (label, on) => { const p = photo(161, 150, 12); absolute(p, S('expand', A.ink, 18), 134, 10); absolute(p, H({ p: [4, 12], r: 99, fill: on ? A.acc : A.ink }, T(label, 'label/badge', on ? A.on : A.card)), 8, 118); return p; };
const hs13 = screen('CL-HS-013 · Результат работ', { h: 920, head: [header('Результат работ')], gap: 10, body: [order('Установка смесителя', badge('success', 'Выполнено')),
  card({}, h2('Фото отчёт'), row2({ gap: 10 }, shot('До'), shot('После', true))),
  card({}, h2('Комментарий мастера'), person('Ерлан С.', 'Сегодня, 19:05'), quote('Установил новый смеситель, проверил на протечки. Всё работает исправно.')),
  card({}, h2('Подтверждение'), hr(), H({ w: 'fill', gap: 10 }, check(true), T('Работы выполнены качественно и без замечаний', 'body/medium', A.ink, { w: 'fill' })))],
  foot: [actions(btn('Подтвердить выполнение'), soft('Есть замечания'))] });
const reason = (t, on) => H({ w: 'fill', p: [10, 12], gap: 12 }, radio(on), T(t, 'body/medium', A.ink, { w: 'fill' }));
const hs15 = screen('CL-HS-015 · Отмена заказа', { h: 906, head: [header('Отмена заказа')], gap: 10, body: [order('Установка смесителя', pill('В работе')),
  card({ gap: 8 }, h2('Причина отмены'), list(reason('Изменились планы', true), reason('Нашёл другого мастера'), reason('Услуга больше не нужна'), reason('Другая причина'))),
  T('Комментарий (необязательно)', 'label/large'), textarea('Уточните причину отмены', '0 / 500', 96, DIM), info('Отмена заказа возможна бесплатно, пока мастер не начал выполнение работ.')],
  foot: [actions(btn('Отменить заказ'), soft('Вернуться к заказу'))] });
const addr = (ic, t, a, on) => card({ d: 'H', align: 'CENTER', gap: 12, stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card }, ic, col1(T(t, 'label/large'), small(a, A.ink)), I('more', A.ink, 18), on ? F({ w: 24, h: 24, r: 99, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('check', A.on, 14)) : radio(false));
const hs19 = screen('CL-HS-019 · Мои адреса', { head: [header('Мои адреса')], gap: 8, body: [addr(I('home', A.acc), 'Дом', 'ул. Примерная, 24, кв. 56', true), addr(S('building', A.acc), 'Родители', 'ул. Образцовая, 102'), addr(S('briefcase', A.acc), 'Работа', 'пр. Демо, 77, офис 5'),
  F({ n: 'map placeholder', w: 'fill', h: 170, r: 16, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 6 }, I('map-pin', A.acc, 36), small('Карта')),
  list(item('map-pin', 'Указать на карте'))], foot: [actions(btn('Добавить адрес', 'primary', { icon: 'plus' }))] });
const row = (ic, label, value, right) => H({ w: 'fill', p: [8, 12], gap: 12 }, F({ w: 28, h: 28, r: 8, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, ic), T(label, 'body/medium', A.ink, { w: 'fill' }), value ? T(value, 'body/medium', A.ink) : null, right || null);
const chev = () => I('chevron-right', A.ink, 16);
const hs20 = screen('CL-HS-020 · Редактировать профиль', { h: 1070, head: [header('Редактировать профиль')], gap: 8, body: [
  card({ d: 'H', align: 'CENTER', gap: 12 }, avatar('АТ', 72), col1(T('Арман Тестов', 'title/medium'), small('+7 700 000 00 00 ✓', A.ink)), chev()),
  h2('Личные данные'), list(row(I('user', A.acc, 18), 'Имя', 'Арман'), row(I('user', A.acc, 18), 'Фамилия', 'Тестов'), row(S('globe', A.acc, 18), 'Язык приложения', 'Русский', chev())),
  h2('Безопасность'), list(row(I('shield', A.acc, 18), 'Пароль', '••••••••', chev()), row(S('key', A.acc, 18), 'Passkey (биометрия)', 'Настроено', chev()), row(I('phone', A.acc, 18), 'Вход по номеру', '+7 700 000 00 00', chev())),
  h2('Уведомления'), list(row(I('bell', A.acc, 18), 'Push-уведомления', null, sw(true)), row(S('mail', A.acc, 18), 'Email-уведомления', null, sw(false)), row(I('chat', A.acc, 18), 'SMS-уведомления', null, sw(true))),
  h2('Прочее'), list(row(I('map-pin', A.acc, 18), 'Мои адреса', '1 адрес', chev()), row(S('card', A.acc, 18), 'Способы оплаты', '•••• 4587', chev()))],
  foot: [actions(btn('Сохранить изменения'))] });
const logo = (t) => F({ n: 'payment logo placeholder', w: 40, h: 40, r: 10, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, T(t, 'label/badge', A.acc));
const pay = (l, t, s, on) => H({ w: 'fill', p: [8, 12], gap: 12 }, logo(l), col1(T(t, 'label/large'), s ? small(s) : null), on ? F({ w: 24, h: 24, r: 99, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('check', A.on, 14)) : radio(false));
const hs21 = screen('CL-HS-021 · Способы оплаты', { head: [header('Способы оплаты')], gap: 8, body: [h2('Основной способ'), card({ p: 0, stroke: A.acc, fill: A.soft }, pay('K', 'Kaspi Pay', '•••• 4587', true)),
  h2('Другие способы'), list(pay('H', 'Halyk Bank', '•••• 1123'), pay('Card', 'Банковская карта', 'Visa / Mastercard / Мир'), pay('A', 'Apple Pay'), pay('G', 'Google Pay')),
  soft('Добавить карту', 'plus', { color: A.acc }), list(item('clock', 'История платежей')), list(item('clock', 'Автоплатежи')), info('Ваши платежи защищены\nИспользуем современные стандарты безопасности и шифрование данных.', 'shield')] });
const ord = (kind, st, no, t, s, when, price, rate) => card({ gap: 8 }, row2({ justify: 'SPACE_BETWEEN' }, badge(kind, st), small(no)), H({ w: 'fill', gap: 12 }, photo(72, 68, 10), F({ w: 'fill', gap: 2 }, T(t, 'label/large'), small(s, A.ink), H({ gap: 6 }, I('calendar', A.acc, 14), small(when, A.ink))), F({ align: 'MAX', gap: 4 }, I('chevron-right', A.ink, 18), price ? T(price, 'label/large') : null, rate ? T(rate, 'body/small') : null)));
const hs23 = screen('CL-HS-023 · Мои заказы (вариант «Все»)', { head: [header('Мои заказы')], gap: 8, body: [chips(['Все', 'Активные (2)', 'Завершённые', 'Отменённые'], [0]),
  ord('confirmed', 'В работе', '№ HS-10458', 'Сантехник', 'Замена смесителя', 'Сегодня, 14:00 – 16:00', '12 000 ₸'), ord('pending', 'Назначен мастер', '№ HS-10457', 'Кондиционер', 'Чистка и обслуживание', 'Завтра, 10:00 – 12:00', '15 000 ₸'), ord('success', 'Завершён', '№ HS-10456', 'Сборка мебели', 'Сборка шкафа', '5 дек, 16:00 – 18:00', '8 000 ₸', '★ 5,0'), ord('danger', 'Отменён', '№ HS-10455', 'Электрик', 'Установка розеток', '3 дек, 11:00 – 13:00')],
  foot: [tabbar(2, [['home', 'Главная'], ['grid', 'Заказы'], ['grid', 'Услуги'], ['user', 'Профиль']])] });
const dot = (on) => F({ w: 8, h: 8, r: 99, fill: 'prim:white/0', op: on ? 1 : 0.4 });
const hs24 = phone('CL-HS-024 · Сплэш', { bg: 'client:bannerStart', head: [H({ n: 'status bar', w: 'fill', p: [12, 24, 4, 24], justify: 'SPACE_BETWEEN' }, T('9:41', 'body/strong', 'prim:white/0'), T('●●● ▮', 'body/small', 'prim:white/0'))],
  body: [F({ w: 'fill', h: 'fill', gap: 20, align: 'CENTER', justify: 'CENTER' }, F({ n: 'brand placeholder', w: 104, h: 104, r: 32, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('star', 'prim:white/0', 56)), T('ZANGAR', 'headline/medium', 'prim:white/0'), centered('Сервисы для\nвашей повседневной жизни', 'body/medium', 'prim:white/0'))],
  foot: [H({ w: 'fill', justify: 'CENTER', gap: 10, p: [0, 0, 120, 0] }, dot(), dot(true), dot())] });
await Promise.all(PEND);
for (const t of hs24.findAll((n) => n.type === 'TEXT' && n.characters === 'ZANGAR')) { t.fontSize = 44; t.lineHeight = { unit: 'PIXELS', value: 56 }; }
await Promise.all(PEND); hs12.findOne((n) => n.name === 'photo placeholder').resize(56, 56);
return await put('32:1479', [['CL-HS-012', hs12, 'фото материалов и сообщение мастера в смете; кнопка «Обсудить изменения» открывает поддержку, переписки по смете нет.'], ['CL-HS-013', hs13], ['CL-HS-015', hs15, 'комментарий в приложении ограничен 300 символами (в макете 500).'], ['CL-HS-019', hs19], ['CL-HS-020', hs20, 'пароль (вход только по коду из SMS), строка «Вход по номеру», переключатели Push/Email/SMS на этом экране.'], ['CL-HS-021', hs21, 'реальные карты, Apple Pay, Google Pay и автоплатежи. Сохранённые способы есть только в тестовом (mock) режиме онлайн-оплаты; в режиме прямой оплаты показывается история.'], ['CL-HS-023', hs23, 'вкладка «Все», номера HS-#### и цена на карточке. В приложении вкладки «Активные / Завершённые / Отменённые» и номера Z-.'], ['CL-HS-024', hs24]]);

// ---- batch H2 (32:1479) ----
const back = () => H({ w: 'fill', p: [4, 16] }, I('arrow-left', A.acc));
const tick = () => F({ w: 24, h: 24, r: 99, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('check', A.on, 14));
const chead = (t) => header(t, { center: true });
const hs28 = screen('CL-HS-028 · Регистрация', { head: [back()], body: [brand(), centered('Регистрация', 'headline/medium'), centered('Заполните данные, чтобы создать аккаунт', 'body/medium'),
  field('Имя', 'Арман', { icon: 'user' }), field('Фамилия', 'Тестов', { icon: 'user' }), field('Город', 'Алматы', { icon: 'map-pin', right: 'chevron-down' }),
  H({ w: 'fill', gap: 10 }, check(true), T('Я принимаю Пользовательское соглашение и Политику конфиденциальности', 'body/small', A.ink, { w: 'fill' })), btn('Создать аккаунт')] });
const city = (name, sub, on) => card({ d: 'H', align: 'CENTER', gap: 12, stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card }, I('map-pin', A.acc, 22), col1(T(name, 'body/strong'), sub ? small(sub) : null), on ? tick() : radio(false));
const hs29 = screen('CL-HS-029 · Выбор города (список)', { h: 890, head: [back()], gap: 8, body: [brand(), centered('Выберите город', 'headline/medium'), centered('В каком городе вы находитесь?', 'body/medium'), searchBox('Поиск города'),
  city('Алматы', 'Рекомендуемый город', true), city('Астана'), city('Шымкент'), city('Караганда'), city('Актобе'), card({ d: 'H', align: 'CENTER', gap: 12 }, I('more', A.acc, 22), T('Другой город', 'body/strong', A.ink, { w: 'fill' }), radio(false))], foot: [actions(btn('Продолжить'))] });
const tile = (n) => card({ d: 'H', align: 'CENTER', p: 4, gap: 10 }, photo(64, 52, 10), T(n, 'label/large'));
const hs30 = screen('CL-HS-030 · Выбор города (сетка фото)', { h: 880, head: [back()], gap: 8, body: [brand(), centered('Выберите город', 'headline/medium'), centered('Укажите ваш город, чтобы получать\nактуальные услуги и предложения', 'body/small', DIM), photo(358, 70, 14), searchBox('Поиск города...'),
  city('Алматы', 'Ваш текущий город', true), h2('Популярные города'), row2({ gap: 8 }, tile('Алматы'), tile('Астана')), row2({ gap: 8 }, tile('Шымкент'), tile('Актобе')), row2({ gap: 8 }, tile('Караганда'), tile('Павлодар'))],
  foot: [actions(btn('Продолжить'), centered('Выбрать позже', 'label/large', A.acc))] });
const nav = (ic, l, v) => H({ w: 'fill', p: [8, 4], gap: 12 }, ic, F({ w: 'fill', gap: 2 }, small(l), T(v, 'label/large')), I('chevron-right', A.ink, 16));
const hs32 = screen('CL-HS-032 · Подтверждение заказа', { h: 896, head: [chead('Подтверждение заказа')], gap: 10, body: [
  card({ d: 'H', gap: 12, align: 'CENTER' }, photo(100, 96, 12), F({ w: 'fill', gap: 4 }, T('Сантехнические работы', 'label/large', A.ink, { w: 'fill' }), small('Установка, ремонт и замена сантехники', A.ink, { w: 'fill' }), T('от 5 000 ₸', 'title/medium'))),
  card({ gap: 0 }, nav(I('map-pin', A.acc), 'Адрес', 'ул. Примерная, 45, кв. 12'), hr(), nav(I('calendar', A.acc), 'Дата и время', 'Завтра, 10 дек, 14:00 – 16:00')),
  card({}, H({ gap: 8 }, S('doc', A.acc, 18), T('Описание задачи', 'label/large')), textarea('Течёт смеситель на кухне. Нужна замена.', null, 52), small('34/500', DIM, { w: 'fill', align: 'RIGHT' })),
  card({}, H({ gap: 8 }, I('image', A.acc, 18), T('Фото', 'label/large'), small('(необязательно)')), row2({ gap: 10 }, removable(90, 80), removable(90, 80), addPhoto(90, 80, 'Добавить фото'))),
  card({ gap: 4 }, row2({ gap: 8 }, I('wallet', A.acc, 18), T('Ориентировочная стоимость', 'body/medium', A.ink, { w: 'fill' }), T('от 5 000 ₸', 'label/large')), small('Точную стоимость мастер назовёт после осмотра'))],
  foot: [actions(btn('Отправить заказ'))] });
const map = F({ n: 'map placeholder', w: 'fill', h: 210, r: 16, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 6 }, I('map-pin', A.acc, 36), T('Алматы', 'title/medium'));
const ms = searchBox('Поиск адреса на карте...'); map.appendChild(ms); ms.layoutPositioning = 'ABSOLUTE'; ms.resize(334, 40); ms.x = 12; ms.y = 12;
const lab = (ic, t) => H({ gap: 8 }, ic, T(t, 'label/badge'));
const small3 = (ic, l, v) => F({ w: 'fill', gap: 4 }, lab(ic, l), field(null, v));
const hs33 = screen('CL-HS-033 · Добавить адрес', { h: 880, head: [chead('Добавить адрес')], gap: 8, body: [map,
  F({ w: 'fill', align: 'CENTER' }, F({ n: 'grabber', w: 44, h: 4, r: 2, fill: A.line })), lab(I('map-pin', A.acc, 18), 'Адрес'), field(null, 'ул. Примерная, 45'),
  row2({ gap: 24 }, small3(S('building', A.acc, 18), 'Квартира', '12'), small3(S('layers', A.acc, 18), 'Подъезд', '2'), small3(S('layers', A.acc, 18), 'Этаж', '5')),
  lab(I('chat', A.acc, 18), 'Комментарий к адресу (необязательно)'), field(null, 'Домофон 12, серая дверь'),
  H({ w: 'fill', gap: 10, p: [6, 0] }, I('home', A.acc, 20), T('Сделать основным адресом', 'body/medium', A.ink, { w: 'fill' }), sw(true))], foot: [actions(btn('Сохранить адрес'))] });
const medallion = (ic) => F({ w: 'fill', align: 'CENTER' }, F({ w: 80, h: 80, r: 20, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, ic));
const lang = (code, t, s, on) => card({ d: 'H', align: 'CENTER', gap: 12, stroke: on ? A.acc : A.line }, F({ n: 'flag placeholder', w: 40, h: 28, r: 6, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, T(code, 'label/badge', A.acc)), col1(T(t, 'body/strong'), small(s)), radio(on));
const hs35 = screen('CL-HS-035 · Язык приложения', { head: [chead('Язык приложения')], body: [medallion(S('globe', A.acc, 44)), centered('Выберите язык, на котором вам\nудобно пользоваться приложением', 'body/medium'), lang('KK', 'Қазақша', 'Қолданбаның тілі'), lang('RU', 'Русский', 'Язык приложения', true), lang('EN', 'English', 'App language')], foot: [actions(btn('Сохранить'))] });
const mini = (mode, services) => { const bg = mode === 'light' ? A.card : A.ink, fg = mode === 'light' ? A.ink : A.card;
  const p = F({ n: 'theme preview ' + mode, w: services ? 150 : 96, h: 118, r: 14, p: 8, gap: 6, fill: bg, stroke: A.ink, sw: 2, align: 'CENTER', clip: true }, T('9:41', 'label/badge', fg), S('grid', A.acc, 22),
    services ? [F({ w: 'fill', h: 20, r: 6, fill: A.soft }), H({ gap: 6 }, ['Услуги', 'Такси', 'Еда', 'Покупки'].map((t) => F({ align: 'CENTER', gap: 2 }, F({ w: 22, h: 22, r: 6, fill: A.soft }), T(t, 'body/small', fg))))] : [0, 1, 2].map(() => F({ w: 'fill', h: 10, r: 4, fill: A.soft })));
  if (mode === 'system') { const half = F({ n: 'dark half', w: p.width / 2, h: 118, fill: A.ink }); half.opacity = 0.55; absolute(p, half, p.width / 2, 0); }
  return p; };
const theme2 = (m, t, s, on, services) => card({ d: 'H', align: 'CENTER', gap: 12, stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card }, mini(m, services), col1(T(t, 'label/large'), small(s, DIM, { w: 'fill' })), radio(on));
const hs36 = screen('CL-HS-036 · Тема (мультисервисные превью)', { head: [chead('Тема приложения')], body: [centered('Выберите предпочитаемую тему оформления', 'body/small', DIM), theme2('light', 'Светлая тема', 'Классический светлый интерфейс', true, true), theme2('dark', 'Тёмная тема', 'Комфортный тёмный интерфейс', false, true), theme2('system', 'Системная тема', 'Следовать настройкам системы', false, true)], foot: [actions(btn('Сохранить'))] });
const hs37 = screen('CL-HS-037 · Тема (список)', { head: [chead('Тема')], body: [centered('Выберите тему оформления\nприложения', 'body/medium'), theme2('light', 'Светлая', 'Классическая светлая тема', true), theme2('dark', 'Тёмная', 'Комфортная тёмная тема'), theme2('system', 'Системная', 'Следовать настройкам системы')], foot: [actions(btn('Сохранить'))] });
const dev = (ic, n, s, cur) => card({ d: 'H', align: 'CENTER', gap: 12, stroke: cur ? A.acc : A.line }, F({ w: 40, h: 40, r: 10, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, ic), F({ w: 'fill', gap: 4 }, H({ gap: 8 }, T(n, 'label/large'), cur ? pill('Текущее') : null), small(s)), I('more', A.ink, 20));
const hs40 = screen('CL-HS-040 · Активные устройства', { head: [chead('Активные устройства')], body: [medallion(S('laptop', A.acc, 44)), centered('Устройства, на которых выполнен\nвход в ваш аккаунт', 'body/medium'), dev(I('phone', A.acc), 'Samsung Galaxy S24', 'Алматы, Казахстан • 6 дек 2026, 09:41', true), dev(S('laptop', A.acc), 'Windows (Chrome)', 'Алматы, Казахстан • 5 дек 2026, 18:20'), dev(I('phone', A.acc), 'iPad (Safari)', 'Астана, Казахстан • 3 дек 2026, 14:07'), info('Не узнаёте устройство? Завершите его сеанс, чтобы защитить аккаунт.')],
  foot: [actions(btn('Завершить все сеансы, кроме текущего'))] });
const hs42 = screen('CL-HS-042 · Создать обращение', { head: [chead('Создать обращение')], gap: 10, body: [h2('Тема обращения'), field(null, 'Проблема с заказом', { icon: 'wrench', ic: A.acc, right: 'chevron-down' }), h2('Описание'), textarea('Опишите вашу проблему, укажите номер заказа при наличии', null, 110, DIM), small('0 / 1000', DIM, { w: 'fill', align: 'RIGHT' }),
  H({ gap: 6 }, h2('Прикрепить файлы'), T('(до 5)', 'body/medium')), row2({ gap: 10 }, removable(90, 86), removable(90, 86), addPhoto(90, 86, 'Добавить файл')), small('Фото, скриншоты или документы (JPG, PNG, PDF, до 10 МБ)', DIM, { w: 'fill' }), info('Мы ответим в приложении и отправим уведомление, как только будет решение.')],
  foot: [actions(btn('Отправить обращение', 'primary', { icon: 'send' }))] });
return await put('32:1479', [['CL-HS-028', hs28], ['CL-HS-029', hs29, 'вариант списком не используется: в приложении выбран вариант с сеткой городов (CL-HS-030).'], ['CL-HS-030', hs30, 'фотографии городов: вместо них цветные градиенты с иконками.'], ['CL-HS-032', hs32], ['CL-HS-033', hs33], ['CL-HS-035', hs35, 'флаги: в приложении буквенные плитки.'], ['CL-HS-036', hs36, 'превью мультисервисной главной (Такси, Еда, Покупки).'], ['CL-HS-037', hs37], ['CL-HS-040', hs40, 'город и страна входа: сервер не возвращает геолокацию сеанса.'], ['CL-HS-042', hs42, 'вложения PDF и документы: принимаются только изображения.']]);

// ---- batch H3 (32:1479) ----
const chead = (t) => header(t, { center: true });
const NAV5 = [['home', 'Главная'], ['calendar', 'Заказы'], ['bell', 'Уведомления'], ['user', 'Профиль']];
const NAVH = [['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']];
const box = (ic) => F({ w: 40, h: 40, r: 10, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, ic);
const appeal = (ic, no, t, s, date, kind, st) => card({ d: 'H', gap: 12, align: 'MIN' }, box(ic), F({ w: 'fill', gap: 3 }, row2({ justify: 'SPACE_BETWEEN' }, small(no, A.ink), badge(kind, st)), T(t, 'label/large'), small(s, A.ink), row2({ justify: 'SPACE_BETWEEN' }, small(date), I('chevron-right', A.ink, 16))));
const hs43 = screen('CL-HS-043 · Мои обращения', { head: [chead('Мои обращения')], gap: 10, body: [chips(['Все', 'Открытые 2', 'В работе 1', 'Закрытые'], [0]),
  appeal(I('wrench', A.acc, 20), '#Z-58291', 'Проблема с заказом', 'Заказ №12345, не назначен мастер', '6 дек 2026, 14:20', 'confirmed', 'Открыто'), appeal(S('card', A.acc, 20), '#Z-58260', 'Вопрос по оплате', 'Не проходит оплата картой', '5 дек 2026, 18:47', 'pending', 'В работе'), appeal(I('star', A.acc, 20), '#Z-58177', 'Отзывы и рейтинг', 'Как изменить отзыв о мастере?', '3 дек 2026, 11:04', 'success', 'Закрыто')],
  foot: [actions(btn('Создать обращение', 'primary', { icon: 'chat' })), tabbar(4, NAV5)] });
const support = (when, t) => H({ w: 'fill', gap: 10, align: 'MIN' }, F({ w: 36, h: 36, r: 99, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, S('headset', A.acc, 20)), F({ w: 'fill', gap: 4 }, H({ gap: 6 }, T('Поддержка', 'label/badge'), small('• ' + when)), F({ w: 'fill', p: 10, r: 12, fill: A.soft }, T(t, 'body/small', A.ink, { w: 'fill' }))));
const hs44 = screen('CL-HS-044 · Обращение: переписка', { h: 920, head: [chead('Обращение #Z-58291')], gap: 10, body: [
  card({ d: 'H', gap: 12, align: 'MIN' }, box(I('wrench', A.acc, 20)), F({ w: 'fill', gap: 3 }, row2({ justify: 'SPACE_BETWEEN' }, T('Проблема с заказом', 'label/large'), badge('confirmed', 'Открыто')), small('Заказ №12345, не назначен мастер', A.ink), small('6 дек 2026, 14:20'))),
  h2('Переписка'), card({ gap: 12 }, F({ w: 'fill', gap: 4, align: 'MAX' }, small('Вы • 6 дек, 14:20'), F({ w: 290, p: 10, gap: 8, r: 12, fill: A.soft, align: 'MAX' }, T('Добрый день! Оформил заказ №12345, но мастер до сих пор не назначен. Помогите, пожалуйста.', 'body/small', A.ink, { w: 'fill' }), H({ gap: 8 }, photo(88, 84, 10), photo(88, 84, 10)))),
    support('6 дек, 15:05', 'Здравствуйте!\nСпасибо за обращение. Мы уже проверяем ваш заказ и вернёмся с ответом в ближайшее время.'), support('6 дек, 16:12', 'Мастер назначен. Проверьте, пожалуйста, детали заказа №12345 в разделе «Заказы». Если останутся вопросы — напишите нам.'),
    H({ w: 'fill', p: 12, gap: 12, r: 12, fill: 'successBg' }, I('check', 'successFg', 24), col1(T('Обращение закрыто', 'label/large'), small('Решено 6 дек 2026, 16:12', A.ink))))],
  foot: [actions(btn('Написать в поддержку', 'primary', { icon: 'chat' }))] });
const prow = (ic, t, color) => card({ d: 'H', align: 'CENTER', gap: 12 }, box(ic), T(t, 'body/strong', color || A.ink, { w: 'fill' }), I('chevron-right', A.ink, 16));
const hs45 = screen('CL-HS-045 · Выход из аккаунта (подтверждение)', { head: [header('Профиль', { center: true, back: false })], gap: 7, body: [
  card({ d: 'H', align: 'CENTER', gap: 12 }, F({ w: 56, h: 56, r: 99, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I('user', A.acc)), col1(T('Арман Тестов', 'label/large'), small('+7 700 000 00 00')), I('chevron-right', A.ink, 16)),
  prow(I('shield', A.acc, 20), 'Безопасность аккаунта'), prow(S('headset', A.acc, 20), 'Поддержка'), prow(I('lock', A.acc, 20), 'Конфиденциальность'), prow(I('bell', A.acc, 20), 'Уведомления'), prow(I('map-pin', A.acc, 20), 'Мои адреса'), prow(I('star', A.acc, 20), 'Мои отзывы'), prow(I('info', A.acc, 20), 'О приложении'), prow(S('logout', 'danger', 20), 'Выйти из аккаунта', 'danger')],
  foot: [tabbar(4, NAVH)] });
const tile = (ic, fill) => F({ w: 64, h: 64, r: 16, fill: fill || A.soft, align: 'CENTER', justify: 'CENTER' }, ic);
await overlay(hs45, F({ n: 'dialog', w: 358, p: 20, gap: 12, r: 24, fill: A.card, align: 'CENTER' }, tile(S('logout', 'danger', 32), 'neutralBg'), centered('Выйти из аккаунта?', 'title/large'), centered('Вы будете разлогинены и вернётесь\nна экран входа.', 'body/medium', DIM), btn('Выйти'), soft('Отмена', null, { color: A.acc })), true);
const hs46 = screen('CL-HS-046 · Вы вышли из аккаунта', { body: [F({ w: 'fill', gap: 14, align: 'CENTER', p: [90, 0, 0, 0] }, F({ n: 'brand placeholder', w: 88, h: 88, r: 28, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('star', A.on, 44)), centered('До новых встреч!', 'headline/medium'), centered('Вы вышли из аккаунта', 'body/medium'), btn('Войти в аккаунт', 'primary', { icon: 'user' }), soft('Зарегистрироваться'), H({ gap: 8, p: [8, 0] }, I('arrow-left', A.acc, 20), T('Вернуться на главную', 'body/medium')))],
  foot: [photo(390, 150, 0)] });
const del = (ic, t) => H({ w: 'fill', p: [10, 14], gap: 12 }, box(ic), T(t, 'body/medium', A.ink, { w: 'fill' }));
const hs47 = screen('CL-HS-047 · Удаление аккаунта', { head: [chead('Удаление аккаунта')], gap: 12, body: [
  H({ w: 'fill', p: 14, gap: 14, r: 16, fill: 'neutralBg', align: 'MIN' }, F({ w: 52, h: 52, r: 16, fill: A.card, align: 'CENTER', justify: 'CENTER' }, S('trash', 'danger', 28)), F({ w: 'fill', gap: 6 }, T('Вы действительно хотите удалить аккаунт?', 'title/medium', A.ink, { w: 'fill' }), small('Это действие необратимо. Мы удалим:', A.ink, { w: 'fill' }))),
  list(del(I('user', A.acc, 20), 'Ваш профиль и личные данные'), del(S('layers', A.acc, 20), 'Историю заказов, отзывы и обращения'), del(S('card', A.acc, 20), 'Сохранённые способы оплаты'), del(I('bell', A.acc, 20), 'Настройки и уведомления')),
  card({ d: 'H', gap: 12, align: 'CENTER' }, check(true), T('Я понимаю, что все данные будут безвозвратно удалены', 'body/medium', A.ink, { w: 'fill' }))],
  foot: [actions(H({ n: 'danger button', w: 'fill', h: 48, r: 99, fill: 'danger', gap: 8, justify: 'CENTER' }, S('trash', 'onDanger', 20), T('Удалить аккаунт', 'body/strong', 'onDanger')), soft('Отмена', null, { color: A.acc }))] });
const hs48 = screen('CL-HS-048 · Заказы: пусто', { head: [header('Заказы', { center: true, back: false })], body: [chips(['Все', 'Активные', 'Завершённые', 'Отменённые'], [0]),
  F({ w: 'fill', h: 'fill', gap: 14, align: 'CENTER', justify: 'CENTER' }, photo(260, 230, 24), centered('У вас пока нет заказов', 'title/large'), centered('Закажите любую услугу для дома\nи отслеживайте её здесь', 'body/medium'), btn('Выбрать услугу', 'primary', { icon: 'search' }))], foot: [tabbar(3, NAVH)] });
const hs49 = screen('CL-HS-049 · Нет подключения к интернету', { head: [H({ w: 'fill', p: [8, 16] }, I('arrow-left', A.acc))], body: [F({ w: 'fill', h: 'fill', gap: 14, align: 'CENTER', justify: 'CENTER' }, F({ n: 'illustration placeholder', w: 300, h: 220, r: 24, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I('wifi-off', A.acc, 110)), centered('Нет подключения\nк интернету', 'title/large'), centered('Проверьте подключение к сети\nи попробуйте ещё раз', 'body/medium'), btn('Повторить'), soft('Настройки сети', 'wifi-off'))], foot: [tabbar(3, NAVH)] });
const sk = (w, h, r = 8) => F({ n: 'skeleton', w, h, r, fill: A.soft });
const svcSk = () => card({ gap: 10 }, row2({ gap: 10 }, sk(56, 52, 10), F({ gap: 8 }, sk(82, 14), sk(60, 14))), sk(150, 14));
const masterSk = () => H({ gap: 8 }, sk(44, 44, 99), F({ gap: 8 }, sk(60, 11), sk(46, 11)));
const hs51 = screen('CL-HS-051 · Главная: скелетон', { h: 900, head: [H({ w: 'fill', p: [8, 16], gap: 10 }, F({ w: 32, h: 32, r: 10, fill: A.acc }), T('ZANGAR', 'title/large', A.ink, { w: 'fill' }), sq('bell', A.acc))], gap: 12, body: [
  H({ w: 'fill', h: 48, p: [0, 14], gap: 14, r: 14, fill: A.card, stroke: A.line }, I('search', A.ink, 20), sk(250, 12)),
  F({ w: 'fill', h: 150, r: 16, p: 16, gap: 14, fill: A.soft, justify: 'CENTER' }, sk(170, 14), sk(130, 14), sk(90, 14)),
  H({ w: 'fill', justify: 'CENTER', gap: 8 }, F({ w: 8, h: 8, r: 99, fill: A.acc }), F({ w: 8, h: 8, r: 99, fill: A.line }), F({ w: 8, h: 8, r: 99, fill: A.line })),
  H({ w: 'fill', gap: 10, clip: true }, [0, 1, 2, 3, 4].map(() => F({ gap: 8, align: 'CENTER' }, sk(72, 68, 14), sk(56, 10)))),
  h2('Рекомендуемые услуги'), row2({ gap: 8 }, svcSk(), svcSk()), sec('Популярные мастера', 'Все мастера  ›'), H({ w: 'fill', gap: 16, clip: true }, masterSk(), masterSk(), masterSk())], foot: [tabbar(1, NAVH)] });
return await put('32:1479', [['CL-HS-043', hs43, 'статус «В работе» и вкладка с ним: в приложении фильтры «Все / Открытые / Закрытые».'], ['CL-HS-044', hs44], ['CL-HS-045', hs45], ['CL-HS-046', hs46], ['CL-HS-047', hs47, 'мгновенное удаление: приложение отправляет запрос на удаление, его можно отменить до даты исполнения.'], ['CL-HS-048', hs48, 'вкладка «Все» и иллюстрация: в приложении вкладки «Активные / Завершённые / Отменённые».'], ['CL-HS-049', hs49, 'кнопка «Настройки сети»: есть только «Повторить».'], ['CL-HS-051', hs51]]);
