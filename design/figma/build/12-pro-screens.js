// Pro screens (page "03 — Pro"). Compose: const PAGE_ID = '32:1486'; let SECTION_ID = '32:1487'; const ONLY = [];
// + 08-screens-lib.js + this file (ONLY = registry ids to rebuild; empty = all).
// Lib + this file is over the 50000-character limit of one use_figma call: per call, keep the helpers and only the
// def() blocks being rebuilt.
// Visual language: Design V2 (design/home-services/pro/v2) with the violet Pro theme; flows V2 does not show
// follow the earlier HS references and design/beauty/pro. No client phone, no consumer identity in Beauty.
const P = use('pro');
const W = 'prim:white/0';
const card = (o, ...k) => F({ n: 'card', w: 'fill', p: 14, gap: 10, r: 16, fill: P.card, stroke: P.line, ...o }, ...k);
const row = (o, ...k) => H({ w: 'fill', gap: 12, ...o }, ...k);
const col2 = (title, sub, o = {}) => F({ n: 'text', w: 'fill', gap: 2 }, T(title, o.ts || 'label/large', o.c || P.ink, { n: 'title', w: 'fill' }), sub ? T(sub, 'body/small', o.sc || P.hint, { n: 'sub', w: 'fill' }) : null);
const tile = (icon, o = {}) => F({ n: 'icon tile', w: o.s || 44, h: o.s || 44, r: 12, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, o.i || 22));
const touch = (icon, o = {}) => F({ n: o.n || 'icon button 48', w: 48, h: 48, r: 14, fill: o.fill || P.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, o.c || P.acc, 22));
const pill = (label, tone = 'brand') => {
  const [bg, fg] = { brand: [P.soft, P.acc], ok: ['successBg', 'successFg'], wait: ['pendingBg', 'pendingFg'], bad: ['neutralBg', 'danger'] }[tone];
  return H({ n: 'status pill', p: [4, 10], r: 8, fill: bg }, T(label, 'label/badge', fg));
};
const title = (t) => T(t, 'title/medium');
const wordmark = () => H({ gap: 6, align: 'MAX' }, T('ZANGAR', 'headline/small', P.ink), T('Pro', 'title/medium', P.acc));
// Header: top-level pages have a title and the bell; subpages add a back tile (48 dp).
const header = (t, o = {}) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 },
  o.back ? touch('arrow-left', { n: 'back' }) : null,
  F({ w: 'fill', gap: 2 }, typeof t === 'string' ? T(t, o.back ? 'title/large' : 'headline/small', P.ink, { w: 'fill' }) : t, o.sub ? T(o.sub, 'body/small', P.hint) : null),
  o.right === null ? null : touch(o.right || 'bell', { n: o.right || 'notifications' }));
function seg(items, sel, o = {}) {
  return H({ n: 'segmented', w: 'fill', p: 4, gap: 4, r: 16, fill: P.soft }, items.map((it, k) => {
    const [label, icon] = [].concat(it); const on = k === sel;
    return H({ n: on ? 'segment selected' : 'segment', w: 'fill', h: 48, gap: 6, r: 12, justify: 'CENTER', fill: on ? P.card : undefined }, icon ? I(icon, on ? P.acc : P.hint, 16) : null, T(label, 'label/badge', on ? P.acc : P.hint));
  }));
}
const domain = (k) => seg([['Дом и ремонт', 'wrench'], ['Красота', 'star']], k);
const filters = (items, sel = 0) => H({ n: 'filters', w: 'fill', gap: 6, clip: true }, items.map((label, k) => H({ n: k === sel ? 'filter selected' : 'filter', h: 48, p: [0, 14], r: 24, justify: 'CENTER', fill: k === sel ? P.acc : P.card, stroke: k === sel ? undefined : P.line }, T(label, 'label/badge', k === sel ? P.on : P.ink))));
// Five tabs as in Design V2 and apps/zangar_pro (the library BottomNavigation has four), so this one is local.
function nav(sel, beauty) {
  const items = [['home', 'Главная'], ['list', beauty ? 'Записи' : 'Заказы'], ['calendar', 'Календарь'], ['wallet', 'Доход'], ['user', 'Профиль']];
  return H({ n: 'bottom navigation', w: 'fill', p: [8, 4, 16, 4], fill: P.card, stroke: P.line }, items.map(([icon, label], k) => {
    const on = k === sel;
    return F({ n: 'nav item', w: 'fill', h: 56, gap: 4, align: 'CENTER', justify: 'CENTER' }, F({ n: 'indicator', w: 52, h: 30, r: 15, fill: on ? P.soft : undefined, align: 'CENTER', justify: 'CENTER' }, I(icon, on ? P.acc : P.hint, 20)), T(label, 'label/badge', on ? P.acc : P.hint));
  }));
}
const bar = (...k) => F({ n: 'action bar', w: 'fill', p: [8, 16, 12, 16], gap: 8 }, ...k);
const screen = (id, name, o) => phone(id + ' · ' + name, { head: [status(), o.header], body: o.body, foot: [o.bar ? bar(o.bar) : null, o.nav === undefined ? null : nav(o.nav, o.beauty)], gap: o.gap || 12, p: [4, 16, 12, 16] });
const fact = (icon, label, value, extra) => row({ n: 'fact', align: 'CENTER' }, tile(icon, { s: 40, i: 20 }), F({ w: 'fill', gap: 2 }, T(label, 'body/small', P.hint), T(value, 'label/large', P.ink, { w: 'fill' })), extra);
const menu = (icon, label, sub, right) => row({ n: 'menu row', p: [6, 0] }, tile(icon, { s: 44 }), col2(label, sub), right === undefined ? I('chevron-right', P.hint, 20) : right);
const divider = () => F({ n: 'divider', w: 'fill', h: 1, fill: P.line });
const list = (...rows) => card({ gap: 4, p: [6, 14] }, rows.flatMap((r, k) => (k ? [divider(), r] : [r])));
const sw = (on) => N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const note = (text_, icon = 'info', tone) => row({ n: 'note', p: 12, r: 12, fill: tone === 'wait' ? 'pendingBg' : P.soft }, I(icon, tone === 'wait' ? 'pendingFg' : P.acc, 20), T(text_, 'body/small', P.ink, { w: 'fill' }));
function orderCard(no, name, who, price, st, tone, actions, icon = 'wrench') {
  return card({ n: 'order card' }, row({ align: 'MIN' }, tile(icon), F({ w: 'fill', gap: 3 }, row({ justify: 'SPACE_BETWEEN' }, T(no, 'body/small', P.hint), pill(st, tone)), T(name, 'label/large', P.ink, { w: 'fill' }), T(who, 'body/small', P.hint, { w: 'fill' }), price ? T(price, 'label/large', P.acc) : null)), actions ? row({ gap: 8 }, actions) : null);
}
// Horizontal progress (refs 29, 33): done, current, upcoming.
function steps(labels, current) {
  return H({ n: 'progress', w: 'fill', align: 'MIN' }, labels.map((label, k) => {
    const state = k < current ? 'done' : k === current ? 'current' : 'todo';
    const line = (show, on) => F({ n: 'connector', w: 'fill', h: 2, fill: show ? (on ? P.acc : P.line) : undefined });
    return F({ n: 'step ' + state, w: 'fill', gap: 4, align: 'CENTER' }, H({ w: 'fill' }, line(k > 0, state !== 'todo'), F({ w: 24, h: 24, r: 99, fill: state === 'todo' ? P.card : P.acc, stroke: state === 'todo' ? P.line : P.acc, align: 'CENTER', justify: 'CENTER' }, I('check', state === 'todo' ? P.line : P.on, 14)), line(k < labels.length - 1, state === 'done')), T(label, 'body/small', state === 'current' ? P.acc : P.hint, { w: 'fill', align: 'CENTER' }));
  }));
}
const HS_STEPS = ['Принят', 'В пути', 'На месте', 'Работа', 'Готово'];
const map = (h, chipText) => F({ n: 'map placeholder', w: 'fill', h, r: 16, fill: 'pro:skeleton', align: 'CENTER', justify: 'CENTER', gap: 8 }, tile('map-pin', { fill: P.card }), T('Карта', 'body/small', P.hint), chipText ? H({ p: [6, 12], r: 99, fill: P.card }, T(chipText, 'label/badge')) : null);
const input = (label, value, o = {}) => F({ n: 'field', w: 'fill', gap: 6 }, T(label, 'label/badge', P.hint), row({ h: o.h || 48, p: [10, 12], r: 12, stroke: P.line, fill: P.card, align: o.h ? 'MIN' : 'CENTER' }, T(value, 'body/medium', o.placeholder ? P.hint : P.ink, { w: 'fill' }), o.icon ? I(o.icon, P.hint, 18) : null));
const stat = (label, value, hint, icon) => F({ n: 'stat', w: 'fill', p: 12, gap: 2, r: 16, fill: P.card, stroke: P.line }, row({ justify: 'SPACE_BETWEEN' }, T(label, 'body/small', P.hint), icon ? I(icon, P.acc, 16) : null), T(value, 'headline/small'), T(hint, 'body/small', P.hint));
const heroBox = (fill, ...k) => F({ n: 'hero', w: 'fill', p: 18, gap: 6, r: 20, fill }, ...k);
const bubbleShot = (w, h, label) => { const p = photo(w, h, 14, { fill: 'pro:skeleton' }); if (label) { const tag = H({ p: [4, 10], r: 8, fill: P.card }, T(label, 'label/badge')); p.appendChild(tag); tag.layoutPositioning = 'ABSOLUTE'; tag.x = 8; tag.y = h - tag.height - 8; } return p; };
const removable = (w, h) => { const p = photo(w, h, 14, { fill: 'pro:skeleton' }); const x = touch('close', { n: 'remove', fill: P.card, c: P.ink }); p.appendChild(x); x.layoutPositioning = 'ABSOLUTE'; x.x = w - 52; x.y = 4; return p; };
const orderHead = (no, name, sub, st, tone, icon = 'wrench') => card({}, row({ align: 'MIN' }, tile(icon), col2(no, name + (sub ? '\n' + sub : '')), pill(st, tone)));
const bubble = (author, message, time) => { const b = N('ChatMessage', { Author: author, State: 'Default' }, { Message: message }, { w: 'fill' }); const t = b.findOne((n) => n.type === 'TEXT' && /^\d\d:\d\d$/.test(n.characters)); if (t) t.characters = time; return b; };
const week = (days, sel) => row({ n: 'week', gap: 3 }, days.map(([d, n, c], k) => F({ n: k === sel ? 'day selected' : 'day', w: 'fill', h: 62, r: 14, gap: 2, align: 'CENTER', justify: 'CENTER', fill: k === sel ? P.acc : P.card, stroke: k === sel ? undefined : P.line }, T(d, 'body/small', k === sel ? P.on : P.hint), T(n, 'title/medium', k === sel ? P.on : P.ink), c ? T(c, 'body/small', k === sel ? P.on : P.hint) : null)));
const slot = (time, name, who, st, tone) => row({ n: 'slot', align: 'MIN' }, T(time, 'body/small', P.hint, { w: 44 }), F({ w: 'fill', p: 12, gap: 4, r: 14, fill: P.card, stroke: P.line }, T(name, 'label/large', P.ink, { w: 'fill' }), T(who, 'body/small', P.hint), pill(st, tone)));

// ---- screens: [registry id | frame id, section id, builder] ----
const HS = '32:1487', BE = '32:1488';
const S = [];
const def = (id, sec, make) => S.push([id, sec, make]);

def('PR-HS-010', HS, (id) => screen(id, 'Главная', { nav: 0,
  header: header(wordmark(), { sub: 'Вторник, 29 декабря · Алматы' }),
  body: [domain(0),
    heroBox('prim:emerald/800', row({}, I('user', W, 24), T('Вы на линии', 'label/large', W, { w: 'fill' }), sw(true)), T('Готовы к работе', 'headline/medium', W), T('Алматы · Дом и ремонт', 'body/small', W)),
    title('Сегодня'),
    row({}, stat('Мой доход', '8 000 ₸', 'Подтверждено', 'wallet'), stat('Активные', '3', 'В процессе', 'list')),
    row({}, stat('Новые', '0', 'Требуют внимания', 'clock'), stat('Завершены', '1', 'За период', 'check')),
    row({ justify: 'SPACE_BETWEEN' }, title('Текущая работа'), H({ h: 48 }, T('Все  ›', 'label/large', P.acc))),
    orderCard('#HS-1024', 'Установка смесителя', 'Айгерим С. · 10:00 · 29 дек.', '6 000 ₸', 'Принят', 'brand'),
    orderCard('#HS-1025', 'Замена розетки', 'Марат А. · 11:30 · 29 дек.', '3 000 ₸', 'Принят', 'brand')] }));

def('PR-HS-012', HS, (id) => screen(id, 'Доступность', { nav: 0, header: header('Доступность', { back: true }),
  body: [F({ n: 'availability', w: 'fill', p: 22, gap: 16, r: 24, fill: P.soft },
    row({ align: 'MIN' }, T('Доступен для\nновых заказов', 'headline/medium', P.ink, { w: 'fill' }), sw(true)),
    row({ align: 'MAX' }, T('Вы будете получать новые назначения от вашей компании.', 'body/large', P.ink, { w: 'fill' }), tile('calendar', { s: 96, i: 56, fill: P.card }))),
    note('Статус доступности влияет на получение новых заказов. Вы можете изменить его в любое время.'),
    btn('Сохранить')] }));

def('PR-HS-017', HS, (id) => {
  const act = () => [btn('Открыть', 'secondary'), btn('Подтвердить')];
  return screen(id, 'Новые заказы', { nav: 1, header: header('Заказы'),
    body: [domain(0), filters(['Все', 'Новые 3', 'Активные', 'История'], 1),
      F({ w: 'fill', gap: 2 }, title('Новые назначенные заказы'), T('Подтвердите их, чтобы начать выполнение.', 'body/small', P.hint)),
      orderCard('#HS-1028', 'Ремонт смесителя', 'Иван П. · Сегодня, 14:00 – 15:30\nул. Примерная, 123, кв. 45', null, 'Новый', 'brand', act()),
      orderCard('#HS-1029', 'Замена розетки', 'Айгерим Н. · Сегодня, 16:00 – 17:00\nул. Тестовая, 45, кв. 12', null, 'Новый', 'brand', act()),
      orderCard('#HS-1030', 'Подключение стиральной машины', 'Алексей С. · Завтра, 10:00 – 11:30\nул. Демо, 98, кв. 7', null, 'Новый', 'brand', act())] });
});

def('PR-HS-021', HS, (id) => screen(id, 'Новый заказ', { nav: 1, header: header('Детали нового заказа', { back: true }),
  body: [note('Новый назначенный заказ. Ожидает вашего подтверждения.', 'calendar'),
    card({}, row({ justify: 'SPACE_BETWEEN' }, T('Заказ №ZP-01458', 'body/strong'), pill('Новый')), T('Установка смесителя', 'title/large'),
      divider(), fact('user', 'Клиент', 'Нурлан А.', row({ gap: 8 }, touch('phone', { n: 'call request' }), touch('chat', { n: 'chat' }))),
      fact('calendar', 'Дата и время', 'Сегодня, 15 янв, 14:00 – 16:00'),
      fact('map-pin', 'Адрес', 'г. Алматы, ул. Примерная, 150, кв. 32', I('chevron-right', P.hint, 20)),
      map(88), fact('list', 'Описание работ', 'Демонтаж старого смесителя, установка нового, проверка герметичности.'))],
  bar: [btn('Принять заказ'), btn('Отказаться', 'secondary')] }));

def('PR-HS-023', HS, (id) => screen(id, 'Отказ от назначения', { nav: 1, header: header('Отказ от назначения', { back: true }),
  body: [row({ align: 'MIN' }, tile('calendar', { c: 'danger', fill: 'neutralBg', s: 56, i: 28 }), col2('Отказаться от заказа?', 'Вы откажетесь от назначения на этот заказ. Компания будет уведомлена.', { ts: 'title/large' })),
    orderCard('Заказ №12458', 'Ремонт смесителя', 'ул. Примерная, 102, кв. 34\nСегодня, 14:00 – 16:00', null, 'Новый', 'brand'),
    input('Причина отказа *', 'Выберите причину', { placeholder: true, icon: 'chevron-down' }),
    input('Комментарий', 'Укажите подробности (необязательно)', { placeholder: true, h: 96 }),
    T('0 / 500', 'body/small', P.hint, { w: 'fill', align: 'RIGHT' })],
  bar: [btn('Отказаться от заказа', 'destructive'), btn('Отмена', 'secondary')] }));

def('PR-HS-024', HS, (id) => screen(id, 'Детали заказа', { nav: 1, header: header('Детали заказа', { back: true, right: 'more' }),
  body: [card({}, row({ justify: 'SPACE_BETWEEN' }, T('Заказ №4587', 'title/medium'), pill('Принят')),
      row({}, tile('wrench'), col2('Установка смесителя', 'Сантехнические работы')), divider(), steps(HS_STEPS, 0)),
    card({}, fact('calendar', 'Дата и время', 'Сегодня, 25 янв. · 14:00 – 16:00'), fact('map-pin', 'Адрес', 'Алматы, ул. Примерная, 150, кв. 45', I('chevron-right', P.hint, 20))),
    card({}, fact('user', 'Клиент', 'Айнур М.', row({ gap: 8 }, touch('phone', { n: 'call request' }), touch('chat', { n: 'chat' })))),
    card({}, fact('list', 'Описание работ', 'Демонтаж старого смесителя, установка нового смесителя, проверка герметичности.')),
    card({}, fact('inbox', 'Материалы (со слов клиента)', 'Смеситель и гибкая подводка у клиента'))],
  bar: btn('Начать выезд', 'primary', { icon: 'send' }) }));

def('PR-HS-029', HS, (id) => screen(id, 'В пути', { nav: 1, header: header('Заказ №12458', { back: true, right: 'more' }),
  body: [card({}, row({}, tile('send'), col2('В пути', 'Вы направляетесь к клиенту')), steps(HS_STEPS, 1)),
    map(220),
    card({}, fact('map-pin', 'Адрес клиента', 'ул. Примерная, 102, кв. 34'), fact('calendar', 'Время визита', 'Сегодня, 14:00 – 16:00'), fact('list', 'Комментарий клиента', 'Протекает смеситель на кухне.'))],
  bar: [btn('Открыть навигацию', 'primary', { icon: 'send' }), row({ gap: 8 }, btn('Позвонить', 'secondary', { icon: 'phone' }), btn('Написать', 'secondary', { icon: 'chat' })), btn('Я на месте', 'text')] }));

def('PR-HS-033', HS, (id) => screen(id, 'В работе', { nav: 1, header: header('Активный заказ', { back: true, right: 'more' }),
  body: [card({}, row({ align: 'MIN' }, tile('wrench'), col2('Заказ №12432', 'Ремонт смесителя · Сантехника'), T('15 000 ₸', 'title/medium')), steps(HS_STEPS, 3),
      row({ p: 10, r: 12, fill: P.soft }, I('clock', P.acc, 22), col2('Работа выполняется', 'Фиксируйте результат'), pill('00:28:14'))),
    card({ gap: 8 }, fact('map-pin', 'Адрес клиента', 'ул. Примерная, 102, кв. 34', I('chevron-right', P.hint, 20))),
    card({ gap: 8 }, fact('user', 'Клиент', 'Айгерим С.', row({ gap: 8 }, touch('phone', { n: 'call request' }), touch('chat', { n: 'chat' })))),
    list(menu('list', 'Смета', 'Согласована · 15 000 ₸'), menu('image', 'Фото до работ', '3 фото'), menu('camera', 'Фото после работ', 'Добавить фото'))],
  bar: btn('Завершить работы', 'primary', { icon: 'check' }) }));

def('PR-HS-027', HS, (id) => screen(id, 'Маршрут', { nav: 1, header: header('Маршрут до клиента', { back: true }),
  body: [map(270, '4,7 км · ≈ 16 мин'),
    card({}, row({ justify: 'SPACE_BETWEEN' }, T('Заказ №12458', 'title/medium'), pill('Принят')), T('Ремонт смесителя', 'body/medium'), divider(),
      fact('map-pin', 'Адрес клиента', 'ул. Примерная, 102, кв. 34'), fact('send', 'Маршрут', '4,7 км · ≈ 16 мин', H({ h: 48, p: [0, 12], r: 12, fill: P.soft }, T('В картах', 'label/badge', P.acc))), fact('list', 'Комментарий клиента', 'Протекает смеситель на кухне.'))],
  bar: btn('Начать маршрут', 'primary', { icon: 'send' }) }));

def('PR-HS-046', HS, (id) => screen(id, 'Фото до работ', { header: header('Фото до начала работ', { back: true, sub: 'Заказ №Z-100147', right: 'more' }),
  body: [card({}, row({}, photo(72, 72, 12, { fill: 'pro:skeleton' }), col2('Установка смесителя', 'ул. Примерная, 128, кв. 45\nСегодня, 10:00 – 12:00'), I('chevron-right', P.hint, 20))),
    note('Зафиксируйте текущее состояние. Сделайте 2–10 фото до начала работ: это поможет в случае спора.', 'camera'),
    title('Фотографии (0 из 10)'),
    F({ n: 'drop zone', w: 'fill', h: 140, r: 16, stroke: P.line, fill: P.card, align: 'CENTER', justify: 'CENTER', gap: 6 }, I('camera', P.acc, 32), T('Добавьте фото', 'label/large'), T('Снимите камерой или выберите из галереи', 'body/small', P.hint)),
    row({ gap: 8 }, btn('Сделать фото', 'secondary', { icon: 'camera' }), btn('Из галереи', 'secondary', { icon: 'image' })),
    title('Рекомендации по фото'), row({}, I('grid', P.acc, 20), T('Снимайте общий вид и детали', 'body/medium')), row({}, I('star', P.acc, 20), T('Достаточное освещение, без бликов', 'body/medium')), row({}, I('image', P.acc, 20), T('Хорошее качество и чёткий кадр', 'body/medium'))],
  bar: btn('Продолжить', 'primary', { state: 'Disabled' }) }));

def('PR-HS-052', HS, (id) => screen(id, 'Фото после работ', { header: header('Фото после работ', { back: true, sub: 'Добавьте фото результата' }),
  body: [card({}, row({ align: 'MIN' }, tile('wrench'), col2('Заказ №ZP-01458', 'Ремонт смесителя\nг. Алматы, ул. Примерная, 125, кв. 32'), pill('В работе'))),
    card({}, row({ justify: 'SPACE_BETWEEN' }, title('Фотографии после работ'), T('3 из 20', 'body/medium', P.hint)),
      row({ gap: 8, align: 'MIN' }, removable(161, 208), F({ gap: 8 }, removable(161, 100), removable(161, 100))),
      F({ n: 'add photo', w: 'fill', h: 110, r: 16, stroke: P.line, align: 'CENTER', justify: 'CENTER', gap: 4 }, I('camera', P.acc, 28), T('Добавить фото', 'label/large', P.acc), T('до 20 фотографий', 'body/small', P.hint)))],
  bar: btn('Перейти к итоговому отчёту', 'primary', { icon: 'list' }) }));

def('PR-HS-054', HS, (id) => screen(id, 'Подтверждение завершения', { header: header('Подтверждение завершения', { back: true, right: null }),
  body: [card({}, row({}, tile('check'), col2('Заказ №ZP-10427', 'Ремонт смесителя'), pill('К завершению'))),
    card({}, title('Итог выполненных работ'), fact('wrench', 'Работа', 'Ремонт смесителя (замена картриджа)'), fact('wallet', 'Итоговая стоимость', '18 000 ₸')),
    card({}, title('Фотографии результата (2)'), row({ gap: 8 }, bubbleShot(161, 140, 'После ремонта'), bubbleShot(161, 140, 'Проверка'))),
    note('Вы подтверждаете завершение заказа? После подтверждения заказ будет закрыт, редактирование станет недоступно.', 'error', 'wait')],
  bar: [btn('Подтвердить завершение'), btn('Отменить', 'secondary')] }));

def('PR-HS-055', HS, (id) => screen(id, 'Заказ завершён', { header: header(wordmark(), { right: null }), gap: 16,
  body: [F({ w: 'fill', p: [24, 0, 0, 0], gap: 16, align: 'CENTER' }, circle('check', { s: 112, i: 64, fill: 'successBg', color: 'successFg' }), T('Заказ успешно\nзавершён', 'headline/medium', P.ink, { w: 'fill', align: 'CENTER' }), T('Работы выполнены, отчёт и фотографии сохранены в заказе.', 'body/large', P.hint, { w: 'fill', align: 'CENTER' })),
    card({}, row({ align: 'MIN' }, tile('wrench'), col2('Заказ №Z-01458', 'Ремонт смесителя'), pill('Завершён', 'ok')), T('ул. Примерная, 105, кв. 27\n25 янв. 2025, 14:30', 'body/small', P.hint), divider(), row({ justify: 'SPACE_BETWEEN' }, T('Итоговая сумма', 'label/large'), T('25 000 ₸', 'headline/small', P.acc)))],
  bar: [btn('К заказам', 'primary', { icon: 'list' }), btn('На главную', 'secondary', { icon: 'home' })] }));

const line = (icon, name, sub, qty, price, more) => row({ n: 'estimate line', p: [4, 0] }, tile(icon, { s: 40 }), col2(name, sub), F({ align: 'MAX', gap: 2 }, T(qty, 'body/small', P.hint), T(price, 'label/large')), more ? touch('more', { n: 'line menu', fill: P.card }) : null);
def('PR-HS-038', HS, (id) => screen(id, 'Создание сметы', { nav: 1, header: header('Создание сметы', { back: true, right: null }),
  body: [card({}, row({}, tile('wrench'), col2('Заказ №ZP-01458', 'Ремонт смесителя на кухне'), I('chevron-right', P.hint, 20))),
    title('Основная информация'), input('Название сметы', 'Замена и подключение смесителя'),
    input('Описание (необязательно)', 'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.', { h: 72 }),
    title('Позиции сметы'), list(line('wrench', 'Смеситель кухонный', null, '1 шт.', '35 000 ₸', true), line('wrench', 'Установка смесителя', null, '1 услуга', '12 000 ₸', true)),
    btn('Добавить позицию', 'secondary', { icon: 'plus' }),
    card({}, row({ justify: 'SPACE_BETWEEN' }, T('Итого', 'label/large'), T('47 000 ₸', 'title/large')))],
  bar: btn('Сохранить смету') }));

def('PR-HS-041', HS, (id) => screen(id, 'Просмотр сметы', { header: header('Предпросмотр сметы', { back: true, right: null }),
  body: [card({}, row({}, tile('wrench'), col2('Заказ №ZP-01458', 'Ремонт смесителя на кухне'), pill('Смета')), divider(),
      fact('user', 'Клиент', 'Айгерим Н.', row({ gap: 8 }, touch('phone', { n: 'call request' }), touch('chat', { n: 'chat' }))),
      fact('map-pin', 'Адрес', 'Алматы, ул. Примерная, 90, кв. 45'), fact('calendar', 'Дата и время', 'Чт, 30 янв · 14:00 – 17:00')),
    title('Смета работ и материалов'),
    list(line('wrench', 'Замена смесителя', null, '1 услуга', '12 000 ₸'), line('wrench', 'Смеситель для кухни', null, '1 шт', '24 900 ₸'), line('inbox', 'Расходные материалы', null, '1 компл.', '2 500 ₸')),
    F({ n: 'totals', w: 'fill', p: 14, gap: 6, r: 16, fill: P.soft }, row({ justify: 'SPACE_BETWEEN' }, T('Стоимость работ', 'body/medium'), T('12 000 ₸', 'body/strong')), row({ justify: 'SPACE_BETWEEN' }, T('Материалы', 'body/medium'), T('27 400 ₸', 'body/strong')), divider(), row({ justify: 'SPACE_BETWEEN' }, T('Итого к оплате', 'title/medium'), T('39 400 ₸', 'headline/small', P.acc))),
    note('Смета предварительная. Итоговая стоимость может измениться после осмотра на месте.')],
  bar: btn('Отправить клиенту на согласование') }));

def('PR-HS-056', HS, (id) => {
  const dots = [8, 10, 12, 15, 18, 22, 25];
  const cells = ['', ...Array.from({ length: 31 }, (_, k) => String(k + 1)), '', '', ''];
  const weekRow = (w) => row({ gap: 2 }, cells.slice(w * 7, w * 7 + 7).map((d, k) => F({ n: 'day ' + d, w: 'fill', h: 48, r: 12, gap: 2, align: 'CENTER', justify: 'CENTER', fill: d === '11' ? P.acc : undefined }, d ? T(d, 'body/strong', d === '11' ? P.on : k > 4 ? 'danger' : P.ink) : null, dots.includes(+d) || d === '11' ? F({ w: 5, h: 5, r: 99, fill: d === '11' ? P.on : P.acc }) : null)));
  return screen(id, 'Календарь', { nav: 2, header: header('Календарь'),
    body: [domain(0), seg(['День', 'Неделя', 'Месяц'], 2),
      card({ p: [8, 4], gap: 2 }, row({ justify: 'SPACE_BETWEEN' }, touch('chevron-left', { n: 'prev', fill: P.card }), title('Декабрь 2026'), touch('chevron-right', { n: 'next', fill: P.card })),
        row({ gap: 2 }, ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'].map((d, k) => T(d, 'body/small', k > 4 ? 'danger' : P.hint, { w: 'fill', align: 'CENTER' }))),
        [0, 1, 2, 3, 4].map(weekRow)),
      row({ justify: 'SPACE_BETWEEN' }, title('Заказы на 11 декабря'), T('3 заказа', 'body/small', P.hint)),
      slot('09:00', 'Z-100147 · Ремонт смесителя', 'ул. Примерная, 145', 'В работе', 'brand'),
      slot('13:00', 'Z-100148 · Установка розетки', 'ул. Тестовая, 62', 'Запланирован', 'wait'),
      slot('16:30', 'Z-100149 · Ремонт унитаза', 'ул. Демо, 88', 'Запланирован', 'wait')] });
});

def('PR-HS-059', HS, (id) => screen(id, 'Мой рабочий график', { nav: 2, header: header('Мой рабочий график', { back: true }),
  body: [seg(['Расписание', 'Календарь', 'Доступность'], 0),
    card({}, row({}, tile('lock'), col2('График установлен компанией', 'Изменяется в ZANGAR Business'), I('info', P.acc, 20))),
    seg(['Неделя', 'Месяц'], 0),
    row({ justify: 'SPACE_BETWEEN' }, touch('chevron-left', { n: 'prev' }), title('8 – 14 декабря'), touch('chevron-right', { n: 'next' })),
    week([['Пн', '8'], ['Вт', '9'], ['Ср', '10'], ['Чт', '11'], ['Пт', '12'], ['Сб', '13'], ['Вс', '14']], 3),
    title('Четверг, 11 декабря'),
    row({ p: 12, r: 12, fill: 'successBg' }, I('clock', 'successFg', 20), col2('Рабочее время', '09:00 – 18:00')),
    card({}, title('Мой рабочий график'), row({ justify: 'SPACE_BETWEEN' }, T('Рабочие дни', 'body/medium'), T('Пн – Пт', 'body/strong')), divider(), row({ justify: 'SPACE_BETWEEN' }, T('Рабочие часы', 'body/medium'), T('09:00 – 18:00', 'body/strong'))),
    note('По вопросам изменения графика обратитесь к администратору вашей компании.')] }));

def('PR-HS-019', HS, (id) => screen(id, 'История заказов', { nav: 1, header: header('Заказы'),
  body: [domain(0), filters(['Все', 'Новые', 'Активные', 'История'], 3),
    row({ justify: 'SPACE_BETWEEN' }, col2('История заказов', 'Завершённые и отменённые', { ts: 'title/medium' }), H({ h: 48, p: [0, 14], gap: 8, r: 12, stroke: P.line, fill: P.card }, I('menu', P.acc, 18), T('Фильтр', 'label/badge'))),
    T('Сегодня, 14 янв 2025', 'body/strong'),
    orderCard('Заказ №5487', 'Ремонт смесителя', 'Айбек Н. · 14 янв, 15:20\nг. Алматы, ул. Примерная, 128, кв. 45', '12 000 ₸', 'Завершён', 'ok'),
    orderCard('Заказ №5483', 'Устранение протечки', 'Динара С. · 14 янв, 11:05\nг. Алматы, ул. Тестовая, 56, кв. 12', '18 000 ₸', 'Завершён', 'ok'),
    T('Вчера, 13 янв 2025', 'body/strong'),
    orderCard('Заказ №5476', 'Установка бойлера', 'Самат И. · 13 янв, 10:15\nг. Алматы, ул. Демо, 18', null, 'Отменён', 'bad', null, 'block')] }));

const ntf = (icon, t, sub, time, unread) => row({ n: 'notification', p: 12, r: 14, align: 'MIN', fill: unread ? P.soft : P.card, stroke: P.line }, tile(icon, { fill: unread ? P.card : P.soft }), col2(t, sub), F({ gap: 6, align: 'MAX' }, T(time, 'body/small', P.hint), unread ? F({ w: 8, h: 8, r: 99, fill: P.acc }) : null));
def('PR-HS-015', HS, (id) => screen(id, 'Уведомления', { nav: 0, header: header('Уведомления', { back: true, right: 'more' }),
  body: [filters(['Все 12', 'Заказы 6', 'Расписание 2', 'Система 4']), T('Сегодня', 'body/small', P.hint),
    ntf('inbox', 'Назначен новый заказ', 'Заказ №Z-100245 · Сантехника\nАлматы, ул. Примерная, 150', '14:32', true),
    ntf('calendar', 'Изменено время заказа', 'Заказ №Z-100238 перенесён на\nзавтра, 10 дек. в 14:00', '12:18', true),
    ntf('info', 'Напоминание о заказе', 'Завтра у вас 2 запланированных заказа', '10:00'),
    T('Вчера', 'body/small', P.hint),
    ntf('check', 'Заказ завершён', 'Заказ №Z-100221 успешно закрыт', '18:47'),
    ntf('calendar', 'Изменение в расписании', 'Обновлён ваш рабочий график', '15:20'),
    ntf('bell', 'Обновление приложения', 'Доступна новая версия ZANGAR Pro', '11:06')] }));

const orange = (t) => { const k = t.characters.lastIndexOf('★'); PEND.push(Promise.all(PEND.slice()).then(() => { t.setRangeFills(0, k + 1, paint('prim:orange/450')); })); return t; };
const review = (stars, date, text_, service, no) => card({ n: 'review' }, row({}, N('Avatar', { Size: '48', Content: 'icon' }, {}), F({ w: 'fill', gap: 2 }, T('Клиент', 'label/large'), orange(T(stars, 'body/small', P.ink))), T(date, 'body/small', P.hint)), T(text_, 'body/medium', P.ink, { w: 'fill' }), row({ p: [8, 10], r: 10, fill: P.soft, justify: 'SPACE_BETWEEN' }, T(service, 'body/small'), T(no, 'body/small', P.hint)));
def('PR-HS-061', HS, (id) => screen(id, 'Отзывы', { nav: 4, header: header('Отзывы клиентов', { back: true }),
  body: [heroBox(P.acc, T('Средний рейтинг', 'body/small', P.on), T('4,9 / 5', 'headline/medium', P.on), T('128 отзывов', 'body/small', P.on)),
    filters(['Все', '5 ★', '4 ★', '3 ★', '1–2 ★']),
    review('★★★★★ 5,0', '10 дек.', 'Отличная работа! Быстро и аккуратно заменил смеситель. Всё работает, спасибо!', 'Ремонт смесителя', 'Заказ Z-100147'),
    review('★★★★☆ 4,0', '8 дек.', 'Качественно установил розетку, всё аккуратно. Приехал вовремя.', 'Установка розетки', 'Заказ Z-100138'),
    review('★★★★★ 5,0', '6 дек.', 'Починил унитаз, теперь всё отлично. Рекомендую!', 'Ремонт унитаза', 'Заказ Z-100132')] }));

const idCard = (name, sub) => card({ n: 'identity' }, row({}, N('Avatar', { Size: '64', Content: 'initials' }, { Initials: name.split(' ').map((x) => x[0]).join('') }), col2(name, sub, { ts: 'title/medium' }), pill('Проверен', 'ok')));
def('PR-HS-066', HS, (id) => screen(id, 'Профиль', { nav: 4, header: header('Профиль'),
  body: [domain(0), idCard('Арман Тестов', 'Мастер по сантехнике\n★ 4,9 · 128 заказов'),
    list(menu('user', 'Мои данные'), menu('wrench', 'Мои специализации', 'Сантехника, монтаж, ремонт'), menu('star', 'Отзывы', 'Оценки клиентов')),
    list(menu('calendar', 'Мой график', 'Сегодня: 2 заказа'), menu('bell', 'Уведомления'), menu('grid', 'Настройки', 'Язык, тема, устройство'), menu('chat', 'Помощь и поддержка'))] }));

const simple = (icon, label, sub, value) => card({ p: [8, 14] }, menu(icon, label, sub, value ? H({ gap: 8 }, T(value, 'body/small', P.hint), I('chevron-right', P.hint, 20)) : undefined));
def('PR-HS-070', HS, (id) => screen(id, 'Настройки', { nav: 4, header: header('Настройки приложения', { back: true }),
  body: [simple('bell', 'Уведомления', 'Заказы, сообщения, изменения'), simple('info', 'Язык', null, 'Русский'), simple('grid', 'Тема оформления', null, 'Системная'), simple('list', 'О приложении', null, 'Версия 1.1.0 (DEV)'),
    btn('Выйти из аккаунта', 'secondary', { icon: 'arrow-left' })] }));

// ---- Beauty: the client is never identified ("Клиент салона"). ----
const appt = (time, name, sub, st, tone, actions) => orderCard(time, name, sub, null, st, tone, actions, 'star');
def('PR-BE-001', BE, (id) => screen(id, 'Сегодня', { nav: 0, beauty: true,
  header: header(wordmark(), { sub: 'Вторник, 29 декабря · Студия «Лаванда»' }),
  body: [domain(1),
    heroBox('prim:emerald/800', row({}, I('user', W, 24), T('Вы на линии', 'label/large', W, { w: 'fill' }), sw(true)), T('Готовы к работе', 'headline/medium', W), T('Клиенты могут выбрать вас', 'body/small', W)),
    row({}, stat('Записи', '4', 'Сегодня', 'list'), stat('Ждут ответа', '1', 'Нужен ответ', 'clock'), stat('Занято', '5 ч', 'За день')),
    title('Нужно ответить'),
    appt('12:00 · 150 мин', 'Окрашивание + укладка', 'Клиент салона · от 32 000 ₸', 'Назначена', 'wait', [btn('Принять'), btn('Открыть', 'secondary')]),
    title('Расписание дня'),
    appt('10:00 · 90 мин', 'Женская стрижка', 'Клиент салона · Зал 1', 'Принята', 'brand')] }));

def('PR-BE-005', BE, (id) => screen(id, 'Запись: подтверждение', { nav: 1, beauty: true, header: header('№ BT-10482', { back: true }),
  body: [card({}, row({ justify: 'SPACE_BETWEEN' }, pill('Ждёт вашего ответа', 'wait'), T('Онлайн-запись', 'body/small', P.hint)), T('Окрашивание + укладка', 'title/large'), T('Пн, 28 декабря · 12:00–14:30 · 150 мин\nСтудия «Лаванда», ул. Примерная, 10', 'body/medium', P.hint, { w: 'fill' })),
    steps(['Назначена', 'Принята', 'Пришёл', 'Идёт', 'Готово'], 0),
    list(menu('star', 'Окрашивание корней', '120 мин + 15 мин буфер', T('от 24 000 ₸', 'label/large')), menu('star', 'Укладка', '30 мин', T('8 000 ₸', 'label/large'))),
    card({}, row({ justify: 'SPACE_BETWEEN' }, T('Итого', 'body/medium', P.hint), T('от 32 000 ₸', 'title/medium'))),
    note('Если откажетесь, запись вернётся салону для назначения другого мастера.')],
  bar: [btn('Принять запись', 'primary', { icon: 'check' }), btn('Отказаться', 'destructive')] }));

def('PR-BE-002', BE, (id) => screen(id, 'Календарь: день', { nav: 2, beauty: true, header: header('Календарь'),
  body: [domain(1), seg(['День', 'Неделя', 'Месяц'], 0),
    week([['Пн', '28', '4'], ['Вт', '29', '3'], ['Ср', '30', '5'], ['Чт', '31', '2'], ['Пт', '1', '6'], ['Сб', '2', '7'], ['Вс', '3', '—']], 0),
    title('Записи на 28 декабря'),
    slot('10:00', 'Стрижка · 10:00–11:30', 'Клиент салона · Зал 1', 'Принята', 'brand'),
    slot('12:00', 'Окрашивание + укладка', 'Клиент салона', 'Ждёт принятия', 'wait'),
    slot('14:45', 'Перерыв', '14:45–15:30', 'Перерыв', 'brand'),
    slot('16:00', 'Укладка', 'Клиент салона', 'Назначена', 'wait')] }));

def('PR-BE-017', BE, (id) => {
  const bars = [32, 46, 38, 58, 48, 66, 55];
  return screen(id, 'Доход', { nav: 3, beauty: true, header: header('Мой доход'),
    body: [domain(1), seg(['Неделя', 'Месяц', 'Период'], 1),
      heroBox(P.acc, T('Ваше вознаграждение за декабрь', 'body/small', P.on), T('412 000 ₸', 'headline/medium', P.on), T('Расчёт по правилам салона · выплачивает салон', 'body/small', P.on)),
      row({}, stat('Выполнено услуг', '46', 'За декабрь', 'check'), stat('Сумма услуг', '1 030 000 ₸', 'До расчёта', 'wallet')),
      title('Динамика'),
      card({}, row({ h: 90, align: 'MAX', justify: 'SPACE_BETWEEN' }, bars.map((h, k) => F({ gap: 4, align: 'CENTER' }, F({ n: 'bar', w: 30, h, r: 8, fill: k === 5 ? P.acc : P.soft }), T(['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][k], 'body/small', P.hint))))),
      title('По визитам'),
      list(menu('star', 'Окрашивание + укладка', '28 дек · сумма 32 000 ₸', T('12 800 ₸', 'label/large')), menu('star', 'Женская стрижка', '27 дек · сумма 7 000 ₸', T('2 800 ₸', 'label/large')))] });
});

def('PR-BE-015', BE, (id) => screen(id, 'Чаты', { nav: 1, beauty: true, header: header('Сообщения', { back: true }),
  body: [list(menu('chat', 'Запись BT-10482', 'Клиент салона: Буду через 10 минут', N('Badge', { Type: 'count' }, { Count: '1' })), menu('home', 'Администратор салона', 'Краску привезли', T('10:14', 'body/small', P.hint)), menu('chat', 'Запись BT-10460', 'Спасибо!', T('вчера', 'body/small', P.hint)))] }));

def('PR-BE-016', BE, (id) => screen(id, 'Чат по записи', { nav: 1, beauty: true, header: header('Чат #BT-10482', { back: true }),
  body: [card({ p: [8, 14] }, menu('user', 'Клиент салона', 'BT-10482 · 28 дек, 12:00')),
    bubble('other', 'Здравствуйте! Буду через 10 минут.', '11:52'), bubble('me', 'Хорошо, жду вас.', '11:53'), bubble('other', 'Можно оставить прежний оттенок?', '11:54'), bubble('me', 'Да, обсудим на месте.', '11:55')],
  bar: N('ChatComposer', { State: 'Default' }, {}, { w: 'fill' }) }));

def('PR-BE-023', BE, (id) => {
  const day = (d, h) => col2(d, h);
  return screen(id, 'Мой график', { nav: 2, beauty: true, header: header('Мой график', { back: true }),
    body: [list(day('Понедельник', '10:00–19:00 · перерыв 14:45–15:30'), day('Вторник', '10:00–19:00'), day('Среда', '12:00–20:00'), day('Четверг', '10:00–19:00'), day('Пятница', '10:00–20:00'), day('Суббота', '11:00–18:00'), day('Воскресенье', 'Выходной')),
      card({}, row({}, tile('calendar'), col2('Отпуск 12–18 января', 'Согласован салоном')))],
    bar: btn('Запросить выходной', 'secondary') });
});

def('PR-BE-019', BE, (id) => screen(id, 'Профиль', { nav: 4, beauty: true, header: header('Профиль'),
  body: [domain(1), idCard('Мадина Ж.', 'Колорист · Студия «Лаванда»\n★ 4,9 · 38 отзывов'),
    list(menu('image', 'Портфолио', '8 работ'), menu('star', 'Мои услуги', '4 услуги'), menu('clock', 'Мой график', 'Пн–Сб, 10:00–19:00'), menu('chat', 'Отзывы', '38 опубликованных'), menu('grid', 'Настройки и безопасность')),
    card({ p: [10, 14] }, row({}, T('Доступна для записи', 'label/large', P.ink, { w: 'fill' }), sw(true)))] }));

// ---- run ----
const out = [], made = [];
for (const sec of [HS, BE]) {
  const todo = S.filter(([id, s]) => s === sec && (!ONLY.length || ONLY.includes(id)));
  if (!todo.length) continue;
  SECTION_ID = sec;
  const frames = todo.map(([id, , make]) => [id, make(id)]);
  await Promise.all(PEND);
  for (const [, f] of frames) { const o = overflow(f); if (o > 0) f.resize(390, f.height + o); }
  const res = await section(frames);
  out.push(...res.screens); made.push(...frames.map(([, f]) => f));
}
return { screens: out, made: made.map((f) => f.id) };
