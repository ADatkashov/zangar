// Client · Home Services screens. Compose: const PAGE_ID = '32:1478', SECTION_ID = '32:1479'; + 08-screens-lib.js + this file.
const A = use('client');
const head = (title, right = [], back = true) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 }, back ? I('arrow-left', A.acc) : null, T(title, back ? 'title/large' : 'headline/medium', A.ink, { w: 'fill' }), right);
const heart = () => F({ n: 'favorite', w: 32, h: 32, r: 99, fill: A.card, align: 'CENTER', justify: 'CENTER' }, I('heart', A.ink, 18));
const pin = (node) => { const h = heart(); node.appendChild(h); h.layoutPositioning = 'ABSOLUTE'; h.x = node.width - 40; h.y = 8; return node; };
const media = (h, icon) => pin(F({ n: 'media', w: 173, h, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, I(icon, A.hint, 32)));
const search = (hint, filter) => H({ n: 'search', w: 'fill', h: 48, p: [0, 16], gap: 12, r: 14, fill: 'client:field' }, I('search', A.ink, 20), T(hint, 'body/medium', A.ink, { w: 'fill' }), filter ? I('menu', A.ink, 20) : null);
const sectionTitle = (title, all = true) => H({ n: 'section title', w: 'fill', justify: 'SPACE_BETWEEN' }, T(title, 'title/medium'), all ? T('Все  ›', 'label/large', A.acc) : null);
function tile(title, price) {
  const i = L('Local/Service tile', () => F({ n: 'tile', w: 173, fill: A.card, stroke: A.line, r: 14, clip: true },
    media(100, 'image'),
    F({ n: 'info', w: 'fill', p: 10, gap: 4 }, T('Название услуги', 'label/badge', A.ink, { n: 'title', w: 'fill' }),
      H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('от 5 000 ₸', 'body/medium', A.acc, { n: 'price' }), I('chevron-right', A.acc, 18)))));
  text(i, 'title', title); text(i, 'price', price); return i;
}
const pair = (a, b) => H({ w: 'fill', gap: 12, align: 'MIN' }, a, b);
function cat(label, icon) {
  const i = L('Local/Category tile', () => F({ n: 'category', w: 80, h: 84, r: 14, fill: A.soft, align: 'CENTER', justify: 'CENTER', gap: 6, p: [4, 2] }, I('wrench', A.acc, 28), T('Категория', 'body/small', A.ink, { n: 'label', w: 'fill', align: 'CENTER' })));
  const t = i.findOne((n) => n.name === 'label'); t.characters = label;
  return swapIcon(i, icon);
}
function master(name, role, rating) {
  const i = L('Local/Master tile', () => F({ n: 'master', w: 173, fill: A.card, stroke: A.line, r: 14, clip: true },
    media(120, 'user'),
    F({ n: 'info', w: 'fill', p: 10, gap: 2 }, T('Имя', 'label/large', A.ink, { n: 'name', w: 'fill' }), T('Роль', 'body/small', A.hint, { n: 'role' }), T('★ 4,9', 'body/small', A.ink, { n: 'rating' }))));
  text(i, 'name', name); text(i, 'role', role); text(i, 'rating', rating); return i;
}
// CL-HS-001 Home (reference is three scroll positions; built as one long screen)
const home = phone('CL-HS-001 · Главная', { h: 2520, gap: 14,
  head: [status(), H({ n: 'header', w: 'fill', p: [8, 16], justify: 'SPACE_BETWEEN' }, T('ZANGAR', 'headline/small', A.acc), I('bell', A.ink))],
  body: [
    H({ gap: 6 }, I('map-pin', A.ink, 20), T('Алматы', 'body/strong'), I('chevron-down', A.ink, 16)),
    search('Найти услугу или мастера', true),
    H({ n: 'hero banner', w: 'fill', h: 170, r: 20, fill: 'client:bannerStart', p: 20, justify: 'SPACE_BETWEEN' },
      F({ gap: 16 }, T('Домашние услуги\nдля вашего дома', 'title/large', 'prim:white/0'), H({ fill: 'prim:white/0', r: 99, p: [10, 16], gap: 8 }, T('Заказать услугу  →', 'label/badge', 'prim:violet/850'))),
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
    sectionTitle('Недавно просмотренные', false),
    pair(tile('Установка душевой системы', 'от 12 000 ₸'), tile('Установка вытяжки', 'от 9 000 ₸')),
    sectionTitle('Повторить заказ', false),
    H({ n: 'repeat order', w: 'fill', p: 12, gap: 12, r: 14, fill: A.card, stroke: A.line }, circle('wrench', { r: 10 }), F({ w: 'fill', gap: 2 }, T('Установка смесителя', 'label/badge'), T('Заказ от 12 янв', 'body/small', A.hint)), H({ stroke: A.acc, r: 10, p: [8, 12] }, T('Заказать снова', 'label/badge', A.acc))),
    sectionTitle('Новые услуги', false),
    pair(tile('Монтаж телевизора', 'от 7 000 ₸'), tile('Подключение стиральной машины', 'от 5 500 ₸')),
  ],
  foot: [nav4([['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], 1)] });
// CL-HS-002 Catalog
function catRow(title, desc, rating) {
  const i = L('Local/Catalog row', () => H({ n: 'catalog row', w: 358, p: 6, gap: 10, r: 14, fill: A.card, stroke: A.line }, photo(108, 72, 10),
    F({ w: 'fill', gap: 2 }, T('Категория', 'label/large', A.ink, { n: 'title' }), T('Описание', 'body/small', A.ink, { n: 'desc', w: 'fill' }), T('★ 4,9 (328)', 'body/small', A.ink, { n: 'rating' })), I('chevron-right', A.ink, 20)), { w: 'fill' });
  text(i, 'title', title); text(i, 'desc', desc); text(i, 'rating', rating); return i;
}
const catalog = phone('CL-HS-002 · Услуги', { gap: 4, p: [4, 16, 0, 16], head: [status(), head('Услуги', [I('heart', A.acc)])],
  body: [search('Найти услугу'), H({ gap: 8 }, chip('Все', true), chip('Сантехника'), chip('Электрика'), chip('Ремонт'), chip('Уборка')),
    catRow('Сантехника', 'Установка, замена и ремонт сантехники', '★ 4,9 (328)'), catRow('Электрика', 'Монтаж, ремонт и замена электрики', '★ 4,8 (192)'), catRow('Ремонт', 'Отделочные и ремонтные работы', '★ 4,8 (417)'),
    catRow('Уборка', 'Уборка квартир, домов и офисов', '★ 4,9 (255)'), catRow('Климат', 'Установка и обслуживание кондиционеров', '★ 4,8 (163)'), catRow('Сборка мебели', 'Сборка и установка мебели', '★ 4,9 (98)')],
  foot: [nav4([['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], 2)] });
// CL-HS-003 Service details
const feature = (icon, label) => H({ n: 'feature', w: 'fill', p: [8, 6], gap: 4, r: 12, fill: A.soft }, I(icon, A.acc, 20), T(label, 'body/small', A.ink, { w: 'fill' }));
const incl = (label) => H({ gap: 10 }, I('check', 'successFg', 18), T(label, 'body/medium'));
const detail = phone('CL-HS-003 · Детали услуги', { gap: 8, p: [0, 12, 12, 12], head: [status(), head('Детали услуги', [I('heart', A.ink), I('send', A.ink)])],
  body: [F({ n: 'gallery', w: 'fill', h: 186, r: 16, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 8 }, I('image', A.hint, 40), T('1/6', 'label/badge', A.hint)),
    F({ n: 'summary', w: 'fill', p: [12, 14], gap: 4, r: 16, fill: A.card, stroke: A.line }, T('Установка смесителя', 'headline/small'), T('Установка, замена и подключение смесителей', 'body/medium', A.ink, { w: 'fill' }),
      H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('★ 4,9 (328 отзывов)', 'body/strong'), T('от 6 000 ₸', 'title/medium', A.acc)),
      H({ w: 'fill', gap: 6 }, feature('shield', 'Гарантия до 12 мес'), feature('clock', 'В удобное время'), feature('wallet', 'Прозрачная цена'))),
    F({ n: 'included', w: 'fill', p: [10, 14], gap: 6, r: 16, fill: A.card, stroke: A.line }, T('Что входит', 'title/medium'), F({ w: 'fill', p: [8, 12], gap: 4, r: 12, fill: A.soft, op: 0.5 }, incl('Демонтаж старого смесителя'), incl('Установка и подключение нового'), incl('Проверка на протечки'), incl('Уборка рабочего места'))),
    H({ n: 'master', w: 'fill', p: 12, gap: 14, r: 16, fill: A.card, stroke: A.line }, photo(84, 72, 12), F({ w: 'fill', gap: 2 }, T('Тест М.  ✓', 'title/medium'), T('Сантехник · 5 лет опыта', 'body/small', A.acc), T('★ 4,9 (328)', 'body/strong')), I('chevron-right', A.ink, 20))],
  foot: [F({ n: 'action bar', w: 'fill', p: [12, 12, 20, 12], fill: A.card }, btn('Заказать услугу'))] });
// CL-HS-004 Checkout details
// states: 'done' | 'current' | 'todo'; connector lines are part of each column so the row stays aligned.
function stepper(labels, current, icon = 'check') {
  const line = (on, show) => F({ n: 'connector', w: 'fill', h: 2, fill: show ? (on ? A.acc : A.line) : undefined });
  return H({ n: 'stepper', w: 'fill', align: 'MIN' }, labels.map((label, k) => {
    const state = k + 1 < current ? 'done' : k + 1 === current ? 'current' : 'todo';
    const dot = F({ n: 'dot', w: 26, h: 26, r: 99, fill: state === 'current' ? A.acc : A.card, stroke: state === 'todo' ? A.line : A.acc, sw: 1.5, align: 'CENTER', justify: 'CENTER' }, I(state === 'current' ? icon : 'check', state === 'current' ? A.on : state === 'done' ? A.acc : A.line, 14));
    const caption = T(label, 'body/small', state === 'current' ? A.ink : A.hint, { w: 'fill', align: 'CENTER' });
    PEND.push(Promise.all(PEND.slice()).then(() => { caption.fontSize = 11; })); // after the text style, so the longest label fits
    return F({ n: 'step', w: 'fill', gap: 4, align: 'CENTER' }, H({ w: 'fill' }, line(state !== 'todo', k > 0), dot, line(state === 'done', k < labels.length - 1)), caption);
  }));
}
const field = (icon, value) => H({ n: 'field', w: 'fill', h: 48, p: [0, 10], gap: 8, r: 12, stroke: A.line, fill: A.card }, I(icon, A.acc, 20), T(value, 'body/medium', A.ink, { w: 'fill' }), I('chevron-right', A.ink, 16));
const toggle = (icon, title, sub, on) => H({ w: 'fill', p: [10, 12], gap: 12 }, I(icon, A.acc), F({ w: 'fill', gap: 2 }, T(title, 'label/badge'), T(sub, 'body/small', A.hint)), N('Switch', { On: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false }));
const shot = () => { const p = photo(112, 76); const x = F({ n: 'remove', w: 22, h: 22, r: 99, fill: A.card, align: 'CENTER', justify: 'CENTER' }, I('close', A.ink, 12)); p.appendChild(x); x.layoutPositioning = 'ABSOLUTE'; x.x = 84; x.y = 6; return p; };
const checkout = phone('CL-HS-004 · Оформление — детали', { gap: 6, head: [status(), head('Оформление заказа')],
  body: [stepper(['Услуга', 'Детали', 'Адрес', 'Подтверждение'], 2),
    H({ w: 'fill', p: 10, gap: 14, r: 14, fill: A.card, stroke: A.line }, photo(104, 68, 10), F({ gap: 2 }, T('Установка смесителя', 'label/large'), T('от 6 000 ₸', 'title/medium', A.acc), T('★ 4,9 (328)', 'body/medium'))),
    T('Дата и время', 'title/medium'), H({ w: 'fill', gap: 10 }, field('calendar', 'Завтра, 9 дек.'), field('clock', '18:00 – 20:00')),
    T('Описание проблемы', 'title/medium'), F({ n: 'textarea', w: 'fill', h: 80, p: 12, r: 12, stroke: A.line, fill: A.card, justify: 'SPACE_BETWEEN' }, T('Нужно установить новый смеситель на кухне. Старый демонтировать.', 'body/medium', A.ink, { w: 'fill' }), T('56 / 500', 'body/small', A.hint, { w: 'fill', align: 'RIGHT' })),
    T('Фото (необязательно)', 'title/medium'), H({ w: 'fill', gap: 10 }, shot(), shot(), F({ n: 'add photo', w: 112, h: 76, r: 12, stroke: A.line, align: 'CENTER', justify: 'CENTER', gap: 4 }, I('plus', A.acc), T('Добавить фото', 'body/small', A.acc))),
    T('Дополнительно', 'title/medium'), F({ w: 'fill', r: 14, fill: A.card, stroke: A.line }, toggle('shield', 'Срочный заказ', 'Мастер приедет в приоритете', false), toggle('wrench', 'Нужна закупка материалов', 'Мастер привезёт всё необходимое', true))],
  foot: [F({ n: 'action bar', w: 'fill', p: [10, 12, 20, 12], fill: A.card }, btn('Далее'))] });
// CL-HS-007 My orders
function hsOrder(no, badgeText, badgeKind, title, cat, when, addr, labels, current, icon) {
  return F({ n: 'order card', w: 'fill', r: 16, fill: A.card, stroke: A.line, clip: true },
    H({ w: 'fill', p: [8, 12], justify: 'SPACE_BETWEEN', fill: A.soft, op: 0.5 }, T('№ ' + no, 'body/medium'), badge(badgeKind, badgeText)),
    H({ w: 'fill', p: 12, gap: 14 }, photo(92, 80, 10), F({ w: 'fill', gap: 3 }, T(title, 'label/large', A.ink, { w: 'fill' }), T(cat, 'body/medium', A.acc), H({ gap: 6 }, I('calendar', A.ink, 16), T(when, 'body/small')), H({ gap: 6 }, I('map-pin', A.ink, 16), T(addr, 'body/small'))), I('chevron-right', A.ink, 20)),
    F({ n: 'progress', w: 'fill', p: [0, 6, 12, 6] }, stepper(labels, current, icon)));
}
const activeTab = () => H({ n: 'tab active', gap: 8, p: [8, 8, 8, 16], r: 99, fill: A.acc }, T('Активные', 'label/badge', A.on), F({ n: 'count', w: 20, h: 20, r: 99, fill: A.card, align: 'CENTER', justify: 'CENTER' }, T('2', 'label/badge', A.acc)));
const orders = phone('CL-HS-007 · Мои заказы', { gap: 12, head: [status(), head('Мои заказы', [I('search', A.ink)], false)],
  body: [H({ gap: 6 }, activeTab(), chip('Завершённые'), chip('Отменённые')),
    hsOrder('Z-000002', 'В работе', 'confirmed', 'Установка смесителя', 'Сантехника', 'Сегодня, 18:00 – 20:00', 'ул. Примерная, 24, кв. 1', ['Заказ принят', 'Мастер в пути', 'Выполнение', 'Завершение'], 3, 'wrench'),
    hsOrder('Z-000001', 'Назначен мастер', 'confirmed', 'Замена розетки', 'Электрика', 'Завтра, 10:00 – 12:00', 'ул. Тестовая, 102', ['Заказ принят', 'Ожидает мастера', 'Выполнение', 'Завершение'], 2, 'calendar'),
    H({ n: 'help', w: 'fill', p: 14, gap: 14, r: 16, fill: A.soft }, I('chat', A.acc, 32), F({ w: 'fill' }, T('Нужна помощь?', 'label/large'), T('Поддержка 24/7', 'body/medium', A.acc)), I('chevron-right', A.ink, 20))],
  foot: [nav4([['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], 3)] });
const res = await section([['CL-HS-001', home], ['CL-HS-002', catalog], ['CL-HS-003', detail], ['CL-HS-004', checkout], ['CL-HS-007', orders]]);
for (const f of [home, catalog, detail, checkout, orders]) await f.screenshot({ scale: f === home ? 0.5 : 0.7 });
return res;
