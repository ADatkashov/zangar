// STATUS 2026-12-29: NOT RUN. The Figma Starter plan MCP call limit was reached first; syntax-checked only.
// Client · Home Services screens (requires 08-screens-lib.js).
const A = use('client');
const head = (title, right = [], back = true) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 }, back ? I('arrow-left', A.acc) : null, T(title, back ? 'title/large' : 'headline/medium', A.ink, { w: 'fill' }), right);
const heart = () => F({ n: 'favorite', w: 32, h: 32, r: 99, fill: A.card, align: 'CENTER', justify: 'CENTER' }, I('heart', A.ink, 18));
const sectionTitle = (title, all = true) => H({ n: 'section title', w: 'fill', justify: 'SPACE_BETWEEN' }, T(title, 'title/medium'), all ? T('Все  ›', 'label/large', A.acc) : null);
function tile(title, price) {
  const i = L('Local/Service tile', () => F({ n: 'tile', w: 173, fill: A.card, stroke: A.line, r: 14, clip: true },
    F({ n: 'media', w: 'fill', h: 100, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, I('image', A.hint, 28)),
    F({ n: 'info', w: 'fill', p: 10, gap: 4 }, T('Название услуги', 'label/badge', A.ink, { n: 'title', w: 'fill' }),
      H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('от 5 000 ₸', 'body/medium', A.acc, { n: 'price' }), I('chevron-right', A.acc, 18)))));
  text(i, 'title', title); text(i, 'price', price); return i;
}
const pair = (a, b) => H({ w: 'fill', gap: 12, align: 'MIN' }, a, b);
function cat(label, icon) {
  const i = L('Local/Category tile', () => F({ n: 'category', w: 80, h: 84, r: 14, fill: A.soft, align: 'CENTER', justify: 'CENTER', gap: 6, p: 4 }, I('wrench', A.acc, 28), T('Категория', 'label/overline', A.ink, { n: 'label', w: 'fill', align: 'CENTER' })));
  const t = i.findOne((n) => n.name === 'label'); t.characters = label; t.textCase = 'ORIGINAL'; t.letterSpacing = { unit: 'PERCENT', value: 0 };
  return swapIcon(i, icon);
}
function master(name, role, rating) {
  const i = L('Local/Master tile', () => F({ n: 'master', w: 173, fill: A.card, stroke: A.line, r: 14, clip: true },
    F({ n: 'media', w: 'fill', h: 120, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, I('user', A.hint, 40)),
    F({ n: 'info', w: 'fill', p: 10, gap: 2 }, T('Имя', 'label/large', A.ink, { n: 'name', w: 'fill' }), T('Роль', 'body/small', A.hint, { n: 'role' }), T('★ 4,9', 'body/small', A.ink, { n: 'rating' }))));
  text(i, 'name', name); text(i, 'role', role); text(i, 'rating', rating); return i;
}
// CL-HS-001 Home (reference is three scroll positions; built as one long screen)
const home = phone('CL-HS-001 · Главная', { h: 2040, gap: 14,
  head: [status(), H({ n: 'header', w: 'fill', p: [8, 16], justify: 'SPACE_BETWEEN' }, T('ZANGAR', 'headline/small', A.acc), I('bell', A.ink))],
  body: [
    H({ gap: 6 }, I('map-pin', A.ink, 20), T('Алматы', 'body/strong'), I('chevron-down', A.ink, 16)),
    N('SearchField', { State: 'Default' }, {}, { w: 'fill' }),
    H({ n: 'hero banner', w: 'fill', h: 170, r: 20, fill: 'client:bannerStart', p: 20, justify: 'SPACE_BETWEEN' },
      F({ gap: 16 }, T('Домашние услуги\nдля вашего дома', 'title/large', 'onPrimary'), H({ fill: 'onPrimary', r: 99, p: [10, 16], gap: 8 }, T('Заказать услугу  →', 'label/badge', A.ink))),
      photo(90, 110, 16)),
    sectionTitle('Категории услуг'),
    H({ w: 'fill', gap: 12 }, cat('Сантехника', 'wrench'), cat('Электрика', 'star'), cat('Ремонт', 'home'), cat('Уборка', 'check')),
    H({ w: 'fill', gap: 12 }, cat('Сборка мебели', 'inbox'), cat('Мелкий ремонт', 'wrench'), cat('Климат', 'image'), cat('Другие услуги', 'grid')),
    sectionTitle('Популярные услуги'),
    pair(tile('Монтаж освещения', 'от 5 000 ₸'), tile('Установка смесителя', 'от 6 000 ₸')),
    pair(tile('Установка унитаза', 'от 15 000 ₸'), tile('Установка розеток', 'от 3 000 ₸')),
    sectionTitle('Мастера рядом', false),
    pair(master('Тест Мастеров', 'Сантехник', '★ 4,9 (127)'), master('Пример Демов', 'Электрик', '★ 4,8 (96)')),
    sectionTitle('Сезонные услуги', false),
    pair(tile('Обслуживание кондиционера', 'от 8 000 ₸'), tile('Утепление окон', 'от 6 000 ₸')),
    sectionTitle('Специальные предложения', false),
    H({ n: 'offer banner', w: 'fill', h: 112, r: 18, fill: A.soft, p: 16, justify: 'SPACE_BETWEEN' }, F({ gap: 6 }, T('Скидка 10%', 'title/large', A.acc), T('на установку кондиционера', 'body/small'), H({ fill: 'onPrimary', r: 99, p: [6, 14] }, T('Подробнее  →', 'label/badge', A.acc))), photo(100, 64, 12)),
    sectionTitle('Рекомендуемые услуги', false),
    pair(tile('Поклейка обоев', 'от 4 500 ₸'), tile('Сборка мебели', 'от 5 000 ₸')),
    sectionTitle('Повторить заказ', false),
    H({ n: 'repeat order', w: 'fill', p: 12, gap: 12, r: 14, fill: A.card, stroke: A.line }, circle('wrench', { r: 10 }), F({ w: 'fill', gap: 2 }, T('Установка смесителя', 'label/badge'), T('Заказ от 12 янв', 'body/small', A.hint)), H({ stroke: A.acc, r: 10, p: [8, 12] }, T('Заказать снова', 'label/badge', A.acc))),
  ],
  foot: [nav4([['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], 1)] });
// CL-HS-002 Catalog
function catRow(title, desc, rating) {
  const i = L('Local/Catalog row', () => H({ n: 'catalog row', w: 358, p: 8, gap: 14, r: 14, fill: A.card, stroke: A.line }, photo(118, 78, 10),
    F({ w: 'fill', gap: 2 }, T('Категория', 'title/medium', A.ink, { n: 'title' }), T('Описание', 'body/small', A.ink, { n: 'desc', w: 'fill' }), T('★ 4,9 (328)', 'body/medium', A.ink, { n: 'rating' })), I('chevron-right', A.ink, 20)), { w: 'fill' });
  text(i, 'title', title); text(i, 'desc', desc); text(i, 'rating', rating); return i;
}
const catalog = phone('CL-HS-002 · Услуги', { gap: 8, head: [status(), head('Услуги', [I('heart', A.acc)])],
  body: [N('SearchField', { State: 'Default' }, {}, { w: 'fill' }), H({ gap: 8 }, chip('Все', true), chip('Сантехника'), chip('Электрика'), chip('Ремонт')),
    catRow('Сантехника', 'Установка, замена и ремонт сантехники', '★ 4,9 (328)'), catRow('Электрика', 'Монтаж, ремонт и замена электрики', '★ 4,8 (192)'), catRow('Ремонт', 'Отделочные и ремонтные работы', '★ 4,8 (417)'),
    catRow('Уборка', 'Уборка квартир, домов и офисов', '★ 4,9 (255)'), catRow('Климат', 'Установка и обслуживание кондиционеров', '★ 4,8 (163)'), catRow('Сборка мебели', 'Сборка и установка мебели', '★ 4,9 (98)')],
  foot: [nav4([['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], 2)] });
// CL-HS-003 Service details
const feature = (icon, label) => H({ n: 'feature', w: 'fill', p: [10, 8], gap: 6, r: 12, fill: A.soft }, I(icon, A.acc, 22), T(label, 'body/small', A.ink, { w: 'fill' }));
const incl = (label) => H({ gap: 10 }, I('check', 'successFg', 18), T(label, 'body/medium'));
const detail = phone('CL-HS-003 · Детали услуги', { gap: 10, p: [0, 12, 12, 12], head: [status(), head('Детали услуги', [I('heart', A.ink), I('send', A.ink)])],
  body: [F({ n: 'gallery', w: 'fill', h: 204, r: 16, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 8 }, I('image', A.hint, 40), T('1/6', 'label/badge', A.hint)),
    F({ n: 'summary', w: 'fill', p: 14, gap: 6, r: 16, fill: A.card, stroke: A.line }, T('Установка смесителя', 'headline/small'), T('Установка, замена и подключение смесителей', 'body/medium', A.ink, { w: 'fill' }),
      H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('★ 4,9 (328 отзывов)', 'body/strong'), T('от 6 000 ₸', 'title/medium', A.acc)),
      H({ w: 'fill', gap: 6 }, feature('shield', 'Гарантия до 12 мес'), feature('clock', 'В удобное время'), feature('wallet', 'Прозрачная цена'))),
    F({ n: 'included', w: 'fill', p: 14, gap: 8, r: 16, fill: A.card, stroke: A.line }, T('Что входит', 'title/medium'), F({ w: 'fill', p: 12, gap: 8, r: 12, fill: A.soft, op: 0.5 }, incl('Демонтаж старого смесителя'), incl('Установка и подключение нового'), incl('Проверка на протечки'), incl('Уборка рабочего места'))),
    H({ n: 'master', w: 'fill', p: 12, gap: 14, r: 16, fill: A.card, stroke: A.line }, photo(84, 72, 12), F({ w: 'fill', gap: 2 }, T('Тест М.  ✓', 'title/medium'), T('Сантехник · 5 лет опыта', 'body/small', A.acc), T('★ 4,9 (328)', 'body/strong')), I('chevron-right', A.ink, 20))],
  foot: [F({ n: 'action bar', w: 'fill', p: [12, 12, 20, 12], fill: A.card }, btn('Заказать услугу'))] });
// CL-HS-004 Checkout details
function step(label, state) {
  return F({ n: 'step', w: 76, gap: 4, align: 'CENTER' }, F({ n: 'dot', w: 26, h: 26, r: 99, fill: state === 'current' ? A.acc : A.card, stroke: state === 'todo' ? A.line : A.acc, sw: 1.5, align: 'CENTER', justify: 'CENTER' }, I('check', state === 'current' ? A.on : state === 'done' ? A.acc : A.line, 14)), T(label, 'body/small', state === 'current' ? A.ink : A.hint, { w: 'fill', align: 'CENTER' }));
}
const field = (icon, value) => H({ n: 'field', w: 'fill', h: 48, p: [0, 10], gap: 8, r: 12, stroke: A.line, fill: A.card }, I(icon, A.acc, 20), T(value, 'body/medium', A.ink, { w: 'fill' }), I('chevron-right', A.ink, 16));
const toggle = (icon, title, sub, on) => H({ w: 'fill', p: [10, 12], gap: 12 }, I(icon, A.acc), F({ w: 'fill', gap: 2 }, T(title, 'label/badge'), T(sub, 'body/small', A.hint)), N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false }));
const checkout = phone('CL-HS-004 · Оформление — детали', { gap: 8, head: [status(), head('Оформление заказа')],
  body: [H({ n: 'stepper', w: 'fill', justify: 'SPACE_BETWEEN', align: 'MIN' }, step('Услуга', 'done'), step('Детали', 'current'), step('Адрес', 'todo'), step('Проверка', 'todo')),
    H({ w: 'fill', p: 10, gap: 14, r: 14, fill: A.card, stroke: A.line }, photo(104, 68, 10), F({ gap: 2 }, T('Установка смесителя', 'label/large'), T('от 6 000 ₸', 'title/medium', A.acc), T('★ 4,9 (328)', 'body/medium'))),
    T('Дата и время', 'title/medium'), H({ w: 'fill', gap: 10 }, field('calendar', 'Завтра, 9 дек.'), field('clock', '18:00 – 20:00')),
    T('Описание проблемы', 'title/medium'), F({ n: 'textarea', w: 'fill', h: 80, p: 12, r: 12, stroke: A.line, fill: A.card, justify: 'SPACE_BETWEEN' }, T('Нужно установить новый смеситель на кухне. Старый демонтировать.', 'body/medium', A.ink, { w: 'fill' }), T('56 / 500', 'body/small', A.hint, { w: 'fill', align: 'RIGHT' })),
    T('Фото (необязательно)', 'title/medium'), H({ w: 'fill', gap: 10 }, photo(112, 76), photo(112, 76), F({ n: 'add photo', w: 112, h: 76, r: 12, stroke: A.line, align: 'CENTER', justify: 'CENTER', gap: 4 }, I('plus', A.acc), T('Добавить фото', 'body/small', A.acc))),
    T('Дополнительно', 'title/medium'), F({ w: 'fill', r: 14, fill: A.card, stroke: A.line }, toggle('shield', 'Срочный заказ', 'Мастер приедет в приоритете', false), toggle('wrench', 'Нужна закупка материалов', 'Мастер привезёт всё необходимое', true))],
  foot: [F({ n: 'action bar', w: 'fill', p: [10, 12, 20, 12], fill: A.card }, btn('Далее'))] });
// CL-HS-007 My orders
function hsOrder(no, badgeText, badgeKind, title, cat, when, addr, labels, current) {
  const steps = labels.map((l, k) => step(l, k + 1 < current ? 'done' : k + 1 === current ? 'current' : 'todo'));
  return F({ n: 'order card', w: 'fill', r: 16, fill: A.card, stroke: A.line, clip: true },
    H({ w: 'fill', p: [8, 12], justify: 'SPACE_BETWEEN', fill: A.soft, op: 0.5 }, T('№ ' + no, 'body/medium'), badge(badgeKind, badgeText)),
    H({ w: 'fill', p: 12, gap: 14 }, photo(92, 80, 10), F({ w: 'fill', gap: 3 }, T(title, 'label/large', A.ink, { w: 'fill' }), T(cat, 'body/medium', A.acc), H({ gap: 6 }, I('calendar', A.ink, 16), T(when, 'body/small')), H({ gap: 6 }, I('map-pin', A.ink, 16), T(addr, 'body/small'))), I('chevron-right', A.ink, 20)),
    H({ n: 'stepper', w: 'fill', p: [0, 6, 12, 6], justify: 'SPACE_BETWEEN', align: 'MIN' }, steps));
}
const tabChip = (label, on) => chip(label, on);
const orders = phone('CL-HS-007 · Мои заказы', { gap: 12, head: [status(), head('Мои заказы', [I('search', A.ink)], false)],
  body: [H({ gap: 8 }, tabChip('Активные 2', true), tabChip('Завершённые'), tabChip('Отменённые')),
    hsOrder('Z-000002', 'В работе', 'confirmed', 'Установка смесителя', 'Сантехника', 'Сегодня, 18:00 – 20:00', 'ул. Примерная, 24, кв. 1', ['Заказ принят', 'Мастер в пути', 'Выполнение', 'Завершение'], 3),
    hsOrder('Z-000001', 'Назначен мастер', 'confirmed', 'Замена розетки', 'Электрика', 'Завтра, 10:00 – 12:00', 'ул. Тестовая, 102', ['Заказ принят', 'Ожидает мастера', 'Выполнение', 'Завершение'], 2),
    H({ n: 'help', w: 'fill', p: 14, gap: 14, r: 16, fill: A.soft }, I('chat', A.acc, 32), F({ w: 'fill' }, T('Нужна помощь?', 'label/large'), T('Поддержка 24/7', 'body/medium', A.acc)), I('chevron-right', A.ink, 20))],
  foot: [nav4([['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], 3)] });
const res = await section('Client · Home Services', [['CL-HS-001', home], ['CL-HS-002', catalog], ['CL-HS-003', detail], ['CL-HS-004', checkout], ['CL-HS-007', orders]]);
for (const f of [home, catalog, detail, checkout, orders]) await f.screenshot({ scale: f === home ? 0.5 : 0.7 });
return res;
