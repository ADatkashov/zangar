// Client screens (page 01 — Client). Compose one use_figma call:
//   const PAGE_ID = '32:1478', SECTION_ID = '<section of the part>';
//   + 08-screens-lib.js + "helpers" below + ONE part (A: Home Services 32:1479, B: Beauty 32:1480, C/D: Platform 32:1481).
// CL-HS-001..004 and 007 are built by 09-client-home.js. Photos, maps and logos are placeholders; data is fictional.
// ---- helpers ----
const A = use('client');
const DIM = A.hint;
const header = (title, o = {}) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 },
  o.back === false ? (o.center ? F({ w: 24, h: 24 }) : null) : I('arrow-left', A.acc),
  T(title, o.big ? 'headline/medium' : 'title/large', A.ink, { w: 'fill', align: o.center ? 'CENTER' : 'LEFT' }),
  o.right || (o.center ? F({ w: 24, h: 24 }) : null));
const sq = (icon, color) => F({ n: 'square button', w: 40, h: 40, r: 12, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I(icon, color || A.ink, 20));
const bhead = (title, right) => H({ n: 'header', w: 'fill', p: [8, 16], gap: 12 }, sq('chevron-left'), T(title, 'title/large', A.ink, { w: 'fill', align: 'CENTER' }), right || F({ w: 40, h: 40 }));
const card = (o, ...k) => F({ w: 'fill', p: 12, gap: 8, r: 16, fill: A.card, stroke: A.line, ...o }, ...k);
const row2 = (o, ...k) => H({ w: 'fill', gap: 12, ...o }, ...k);
const hr = () => F({ n: 'divider', w: 'fill', h: 1, fill: A.line });
const col1 = (...k) => F({ w: 'fill', gap: 2 }, ...k);
const h2 = (t) => T(t, 'title/medium');
const small = (t, c, o) => T(t, 'body/small', c || DIM, o);
const soft = (label, icon, o = {}) => H({ n: 'soft button', w: 'fill', h: 48, r: 99, fill: A.soft, justify: 'CENTER', gap: 8, ...o }, icon ? I(icon, o.color || A.acc, 20) : null, T(label, 'body/strong', o.color || A.ink));
const pill = (label, color) => H({ n: 'pill', p: [4, 10], r: 99, fill: A.soft }, T(label, 'label/badge', color || A.acc));
const actions = (...k) => F({ n: 'action bar', w: 'fill', p: [8, 16, 20, 16], gap: 8 }, ...k);
const item = (icon, title, sub, o = {}) => H({ n: 'row', w: 'fill', p: [10, 12], gap: 12 }, icon ? I(icon, o.color || A.acc, 22) : null,
  F({ w: 'fill', gap: 2 }, T(title, 'body/strong', o.color === 'danger' ? 'danger' : A.ink, { w: 'fill' }), sub ? small(sub, DIM, { w: 'fill' }) : null),
  o.value ? T(o.value, 'body/medium', DIM) : null, o.right === null ? null : o.right || I('chevron-right', A.ink, 18));
const list = (...rows) => F({ n: 'list', w: 'fill', r: 16, fill: A.card, stroke: A.line, p: [4, 0] }, rows.flatMap((r, i) => (i ? [hr(), r] : [r])));
const info = (text, icon = 'info') => H({ n: 'info', w: 'fill', p: 12, gap: 10, r: 14, fill: A.soft, align: 'MIN' }, I(icon, A.acc, 20), T(text, 'body/small', A.ink, { w: 'fill' }));
const orderCard = (title, lines, right, o = {}) => card({ d: 'H', gap: 12, align: 'CENTER' }, photo(o.pw || 88, o.ph || 72, 10), F({ w: 'fill', gap: 3 }, T(title, 'label/large', A.ink, { w: 'fill' }), lines.map((l) => small(l, A.ink, { w: 'fill' }))), right);
const kv = (k, v, strong) => H({ n: 'kv', w: 'fill', justify: 'SPACE_BETWEEN', p: [6, 0] }, T(k, strong ? 'title/medium' : 'body/medium', strong ? A.ink : DIM), T(v, strong ? 'title/medium' : 'body/strong', strong ? A.acc : A.ink));
const kvCard = (...rows) => card({ gap: 0 }, rows.flatMap((r, i) => (i ? [hr(), r] : [r])));
const avatar = (initials, s = 48) => F({ n: 'avatar', w: s, h: s, r: 99, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, T(initials, 'label/large', A.acc));
const radio = (on) => N('Radio', { Selected: on ? 'true' : 'false', State: 'Default' }, { 'Show label': false });
const radioRow = (label, on) => H({ w: 'fill', p: [6, 12], gap: 10 }, radio(on), T(label, 'body/medium', A.ink, { w: 'fill' }));
const textarea = (value, count, h = 88) => F({ n: 'textarea', w: 'fill', h, p: 12, r: 12, stroke: A.line, fill: A.card, justify: 'SPACE_BETWEEN' }, T(value, 'body/medium', A.ink, { w: 'fill' }), small(count, DIM, { w: 'fill', align: 'RIGHT' }));
const removable = (w = 100, h = 76) => { const p = photo(w, h); const x = F({ n: 'remove', w: 22, h: 22, r: 99, fill: A.card, align: 'CENTER', justify: 'CENTER' }, I('close', A.ink, 12)); p.appendChild(x); x.layoutPositioning = 'ABSOLUTE'; x.x = w - 28; x.y = 6; return p; };
const addPhoto = (w = 100, h = 76) => F({ n: 'add photo', w, h, r: 12, stroke: A.acc, align: 'CENTER', justify: 'CENTER', gap: 4 }, I('camera', A.acc), small('Добавить', A.acc));
const tabsPill = (labels, on = 0) => H({ n: 'tabs', w: 'fill', gap: 8 }, labels.map((l, i) => chip(l, i === on)));
const tabsLine = (labels, on = 0) => H({ n: 'tabs underline', w: 'fill', align: 'MIN' }, labels.map((l, i) => F({ w: 'fill', gap: 8, align: 'CENTER' }, T(l, 'label/large', i === on ? A.acc : DIM), F({ w: 'fill', h: 2, fill: i === on ? A.acc : A.line }))));
// vertical timeline: [title, subtitle, state] with state done | current | todo
const vsteps = (items) => F({ n: 'timeline', w: 'fill' }, items.map(([title, sub, st], i) => H({ w: 'fill', gap: 12, align: 'MIN' },
  F({ w: 24, align: 'CENTER' }, F({ n: 'dot', w: 22, h: 22, r: 99, fill: st === 'done' ? A.acc : A.card, stroke: st === 'todo' ? A.line : A.acc, sw: 2, align: 'CENTER', justify: 'CENTER' }, st === 'done' ? I('check', A.on, 12) : st === 'current' ? F({ w: 10, h: 10, r: 99, fill: A.acc }) : null), i < items.length - 1 ? F({ w: 2, h: 26, fill: A.line }) : null),
  F({ w: 'fill', gap: 1 }, T(title, 'label/large', A.ink, { w: 'fill' }), small(sub, DIM, { w: 'fill' })))));
// horizontal progress: labels, index of the current step
const hsteps = (labels, cur) => H({ n: 'stepper', w: 'fill', align: 'MIN' }, labels.map((l, k) => F({ w: 'fill', gap: 4, align: 'CENTER' },
  H({ w: 'fill' }, F({ w: 'fill', h: 2, fill: k > 0 ? (k <= cur ? A.acc : A.line) : undefined }), F({ n: 'dot', w: 24, h: 24, r: 99, fill: k === cur ? A.acc : A.card, stroke: k <= cur ? A.acc : A.line, sw: 1.5, align: 'CENTER', justify: 'CENTER' }, I('check', k === cur ? A.on : k < cur ? A.acc : A.line, 12)), F({ w: 'fill', h: 2, fill: k < labels.length - 1 ? (k < cur ? A.acc : A.line) : undefined })),
  small(l, k === cur ? A.ink : DIM, { w: 'fill', align: 'CENTER' }))));
const NAV = { hs: [['home', 'Главная'], ['grid', 'Услуги'], ['calendar', 'Заказы'], ['user', 'Профиль']], sa: [['home', 'Главная'], ['grid', 'Сервисы'], ['calendar', 'Заказы'], ['user', 'Профиль']] };
const tabbar = (k, sel) => nav4(NAV[k], sel);
const searchBox = (hint, o = {}) => H({ n: 'search', w: 'fill', h: 48, p: [0, 14], gap: 10, r: 14, fill: 'client:field' }, I('search', A.ink, 20), T(hint, 'body/medium', o.value ? A.ink : DIM, { w: 'fill' }), o.icon ? I(o.icon, A.ink, 18) : null);
const title2 = (t, all) => H({ w: 'fill', justify: 'SPACE_BETWEEN' }, h2(t), all ? T('Все  ›', 'label/large', A.acc) : null);
const brand = () => F({ n: 'brand placeholder', w: 'fill', gap: 8, align: 'CENTER' }, F({ w: 56, h: 56, r: 16, fill: A.acc, align: 'CENTER', justify: 'CENTER' }, I('star', A.on, 28)), T('ZANGAR', 'headline/medium'));
const centered = (t, style, c) => T(t, style, c || A.ink, { w: 'fill', align: 'CENTER' });
const hero = (icon) => F({ n: 'hero', w: 'fill', gap: 12, align: 'CENTER' }, circle(icon, { s: 88, r: 24, i: 44 }));
const screen = (name, o) => phone(name, { ...o, head: [status(), ...(o.head || [])] });
// Finish a part: append, then report body overflow.
const done = async (frames) => section(frames.map((f) => [f.name.split(' · ')[0], f]));

// ---- part A: Home Services (SECTION_ID 32:1479) ----
const map = F({ n: 'map placeholder', w: 'fill', h: 170, r: 16, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 6 }, I('map-pin', A.acc, 36), small('Карта'));
const floor = (label, v) => F({ w: 'fill', p: [8, 12], r: 12, stroke: A.line, fill: A.card }, small(label), T(v, 'body/strong'));
const hs5 = screen('CL-HS-005 · Оформление — адрес', { head: [header('Оформление заказа')], gap: 10,
  body: [hsteps(['Услуга', 'Детали', 'Адрес', 'Подтверждение'], 2), h2('Адрес выполнения'), map,
    card({ d: 'H', align: 'CENTER' }, I('map-pin', A.acc), T('ул. Примерная, 24, кв. 1', 'body/medium', A.ink, { w: 'fill' }), I('chevron-right', A.ink, 18)),
    h2('Подъезд / Этаж / Квартира'), row2({ gap: 10 }, floor('Подъезд', '3'), floor('Этаж', '5'), floor('Квартира', '56')),
    info('Комментарий к адресу\nДомофон не работает, позвоните по телефону.', 'chat'),
    list(item('home', 'Сохранить адрес', 'Добавить в мои адреса', { right: N('Switch', { On: 'true', State: 'Default' }, { 'Show label': false }) }))],
  foot: [actions(btn('Далее'))] });
const hs6 = screen('CL-HS-006 · Заказ оформлен', { gap: 12,
  body: [F({ w: 'fill', p: [16, 0, 0, 0], gap: 8, align: 'CENTER' }, circle('check', { s: 88, r: 26, i: 48, fill: A.acc, color: A.on }), centered('Заказ оформлен!', 'headline/medium'), centered('Ваш заказ № Z-000002 принят.\nМастер скоро свяжется с вами.', 'body/medium')),
    orderCard('Установка смесителя', ['Завтра, 9 дек., 18:00 – 20:00', 'ул. Примерная, 24, кв. 1'], T('6 000 ₸', 'title/medium', A.acc), { pw: 72 }),
    card({ gap: 10 }, row2({ gap: 8 }, I('info', A.acc, 20), h2('Что дальше?')), vsteps([['Заказ принят', 'Сейчас', 'done'], ['Мастер свяжется с вами', 'В ближайшее время', 'todo'], ['Выполнение услуги', 'В согласованное время', 'todo'], ['Завершение и оплата', 'После выполнения', 'todo']]))],
  foot: [actions(btn('Отслеживать заказ'), soft('На главную'))] });
const method = (title, sub, on) => card({ d: 'H', align: 'CENTER', stroke: on ? A.acc : A.line, p: [8, 12] }, col1(T(title, 'body/strong'), small(sub)), radio(on));
const hs9 = screen('CL-HS-009 · Оплата заказа (напрямую)', { h: 900, head: [header('Оплата заказа')], gap: 8,
  body: [orderCard('Установка смесителя', ['Сантехника', '9 дек., 18:00 – 20:00', 'ул. Примерная, 24, кв. 1'], null),
    kvCard(kv('Стоимость услуги', '6 000 ₸'), kv('Комиссия ZANGAR', '0 ₸'), kv('К оплате исполнителю', '6 000 ₸', true)),
    h2('Как вы платите?'), method('Kaspi QR', 'QR исполнителя', true), method('Удалённый платёж', 'На реквизиты исполнителя', false), method('Наличные', 'Мастеру на месте', false), method('Карта на терминале', 'POS-терминал исполнителя', false),
    info('ZANGAR не принимает и не хранит деньги. Оплату подтверждает исполнитель.', 'shield')],
  foot: [actions(btn('Я оплатил 6 000 ₸'))] });
const check = (label) => H({ w: 'fill', gap: 10 }, N('Checkbox', { Checked: 'true', State: 'Default' }, { 'Show label': false }), T(label, 'body/medium', A.ink, { w: 'fill' }));
// Manrope has no star glyph: Inter, all five in orange.
const stars = () => { const t = T('★★★★★', 'body/medium', 'prim:orange/450', { w: 'fill', align: 'CENTER' }); PEND.push(Promise.all(PEND.slice()).then(() => { t.fontSize = 34; t.lineHeight = { unit: 'PIXELS', value: 44 }; t.fills = paint('prim:orange/450'); })); return t; };
const hs10 = screen('CL-HS-010 · Оцените мастера', { head: [header('Оцените мастера')], gap: 10,
  body: [card({ d: 'H', align: 'CENTER', gap: 12 }, avatar('ТМ'), col1(T('Тест М.', 'title/medium'), small('Сантехник', A.acc))),
    card({ align: 'CENTER' }, centered('Как прошла услуга?', 'title/medium'), stars(), centered('Отлично!', 'body/medium'),
      small('Ваш отзыв (необязательно)'), textarea('Качественно и быстро установил смеситель.', '42 / 500', 76), small('Добавить фото (необязательно)'), row2({ gap: 10 }, removable(), removable(), addPhoto()),
      check('Мастер приехал вовремя'), check('Работа выполнена качественно'), check('После работы оставил порядок'))],
  foot: [actions(btn('Отправить отзыв'))] });
const stagePhoto = (label) => F({ w: 'fill', gap: 4, align: 'CENTER' }, photo(100, 80), small(label, A.ink));
const hs11 = screen('CL-HS-011 · История заказа', { h: 1040, head: [header('История заказа')], gap: 10,
  body: [orderCard('Установка смесителя', ['Сантехника', '№ Z-000002'], pill('Выполняется')),
    card({}, vsteps([['Заказ создан', '9 дек., 10:24 · Вы оформили заказ.', 'done'], ['Мастер назначен', '9 дек., 10:27 · Тест М. принял заказ.', 'done'], ['Мастер в пути', '9 дек., 17:25 · Мастер выехал к вам.', 'done'], ['Выполнение услуги', '9 дек., 18:05 · Мастер выполняет работы.', 'current'], ['Завершение и оплата', 'Ожидается', 'todo']])),
    card({}, h2('Фото по этапам'), row2({ gap: 8 }, stagePhoto('До'), stagePhoto('В процессе'), stagePhoto('После'))),
    list(item('inbox', 'Документы заказа', 'Смета, акт выполненных работ'))],
  foot: [actions(btn('Связаться с мастером', 'primary', { icon: 'chat' }), soft('Изменить или отменить заказ'))] });
const pick = (icon, v, o = {}) => H({ w: 'fill', h: 48, p: [0, 12], gap: 10, r: 12, fill: o.soft ? A.soft : A.card, stroke: o.soft ? undefined : A.line }, I(icon, A.acc, 20), T(v, 'body/medium', A.ink, { w: 'fill' }), o.soft ? null : I('chevron-right', A.ink, 16));
const hs14 = screen('CL-HS-014 · Перенос даты и времени', { h: 872, head: [header('Перенос даты и времени')], gap: 10,
  body: [orderCard('Установка смесителя', ['№ Z-000002'], pill('В работе')),
    card({}, h2('Текущие дата и время'), row2({ gap: 8 }, pick('calendar', 'Сегодня, 9 дек.', { soft: true }), pick('clock', '18:00 – 20:00', { soft: true }))),
    card({}, h2('Новая дата и время'), pick('calendar', 'Чт, 11 дек.'), pick('clock', '14:00 – 16:00')),
    card({}, h2('Причина переноса'), textarea('Не смогу быть дома в назначенное время.', '39 / 500', 100)),
    info('Мастер подтвердит перенос. Вы получите уведомление о решении.')],
  foot: [actions(btn('Отправить запрос'), soft('Отмена'))] });
const hs16 = screen('CL-HS-016 · Открытие спора', { h: 972, head: [header('Открытие спора')], gap: 10,
  body: [orderCard('Установка смесителя', ['№ Z-000002'], pill('Завершён')),
    card({ gap: 0 }, h2('Причина спора'), radioRow('Не выполнены работы', true), radioRow('Некачественное выполнение'), radioRow('Дополнительные расходы'), radioRow('Повреждение имущества'), radioRow('Другое')),
    h2('Описание проблемы'), textarea('Смеситель установлен, но протекает. Прошу исправить работу.', '60 / 500'),
    h2('Фото (необязательно)'), row2({ gap: 10 }, removable(), removable(), addPhoto()),
    info('Спор будет рассмотрен службой поддержки. Мы свяжемся с вами.')],
  foot: [actions(btn('Отправить спор'))] });
const msg = (who, ini, time, text) => H({ w: 'fill', gap: 10, align: 'MIN' }, avatar(ini, 40), F({ w: 'fill', gap: 4 }, row2({ justify: 'SPACE_BETWEEN' }, T(who, 'label/large'), small(time)), F({ w: 'fill', p: [8, 10], r: 10, fill: A.soft }, T(text, 'body/small', A.ink, { w: 'fill' }))));
const hs17 = screen('CL-HS-017 · Детали спора', { h: 960, head: [header('Детали спора')], gap: 10,
  body: [orderCard('Установка смесителя', ['№ Z-000002'], badge('declined', 'Спор открыт')), hsteps(['Открыт', 'Рассмотрение', 'Решение', 'Завершён'], 0),
    card({}, h2('Описание спора'), textarea('Смеситель установлен, но протекает, вода капает под раковиной.', ' ', 68), row2({ gap: 8 }, photo(100, 72), photo(100, 72), photo(100, 72))),
    card({ gap: 12 }, h2('Сообщения'), msg('Вы', 'АК', 'Сегодня, 19:12', 'Смеситель протекает, прикрепляю фото.'), msg('Тест М.', 'ТМ', '19:35', 'Понял. Готов приехать завтра и устранить проблему.'), msg('Поддержка ZANGAR', 'Z', '19:40', 'Спор принят в работу.'))],
  foot: [actions(btn('Добавить сообщение'), soft('Отменить спор'))] });
const fav = (name, desc, meta) => card({ d: 'H', align: 'CENTER', p: 10, gap: 12 }, photo(88, 76, 10), col1(T(name, 'label/large'), small(desc, A.ink, { w: 'fill' }), T(meta, 'body/small', A.ink)), I('heart', A.acc));
const hs22 = screen('CL-HS-022 · Избранное', { head: [header('Избранное')], gap: 8,
  body: [tabsPill(['Услуги (5)'], 0), fav('Сантехник', 'Ремонт, установка, замена', '★ 4,8 · от 6 000 ₸'), fav('Электрик', 'Монтаж, ремонт, диагностика', '★ 4,9 · от 6 000 ₸'), fav('Кондиционеры', 'Установка и обслуживание', '★ 4,7 · от 12 000 ₸'), fav('Сборка мебели', 'Сборка и установка мебели', '★ 4,8 · от 5 000 ₸'), fav('Ремонт и отделка', 'Покраска, шпаклёвка', '★ 4,7 · от 10 000 ₸')],
  foot: [tabbar('hs', 4)] });
const found = (name, desc, r, price) => card({ d: 'H', p: 10, gap: 12, align: 'MIN' }, photo(100, 96, 12), F({ w: 'fill', gap: 3 }, T(name, 'label/large', A.ink, { w: 'fill' }), small(desc, DIM, { w: 'fill' }), row2({ gap: 12 }, T(r, 'body/small'), T(price, 'label/badge', A.ink))), I('heart', A.ink, 20));
const hs31 = screen('CL-HS-031 · Результаты поиска', { head: [H({ w: 'fill', p: [8, 16], gap: 10 }, I('arrow-left', A.acc), searchBox('Сантехник', { value: true, icon: 'close' }))], gap: 10,
  body: [tabsLine(['Услуги (12)', 'Мастера (4)', 'Компании (2)']), row2({ gap: 8 }, chip('Алматы'), chip('Сначала популярные')), small('Найдено 12 услуг'),
    found('Сантехнические работы', 'Установка, ремонт и замена сантехники', '★ 4,9 (234)', 'от 5 000 ₸'), found('Установка унитаза', 'Монтаж и подключение унитаза', '★ 4,9 (81)', 'от 15 000 ₸'), found('Ремонт смесителя', 'Устранение протечек, замена деталей', '★ 4,8 (112)', 'от 3 000 ₸'), found('Установка водонагревателя', 'Монтаж и подключение бойлера', '★ 4,9 (42)', 'от 20 000 ₸')],
  foot: [tabbar('hs', 2)] });
const catTile = (label, icon) => F({ w: 80, h: 82, r: 16, fill: A.soft, gap: 6, align: 'CENTER', justify: 'CENTER' }, I(icon, A.acc, 30), T(label, 'body/small', A.ink));
const svc = (name, r, price) => F({ w: 'fill', r: 14, fill: A.card, stroke: A.line, clip: true }, photo(173, 90, 0), F({ w: 'fill', p: 10, gap: 4 }, T(name, 'label/badge', A.ink, { w: 'fill' }), row2({ justify: 'SPACE_BETWEEN', gap: 4 }, T(r, 'body/small'), T(price, 'label/large', A.acc))));
const hs52 = screen('CL-HS-052 · Дом и ремонт · concept', { h: 988, gap: 12,
  head: [H({ w: 'fill', p: [8, 16], gap: 8 }, sq('arrow-left'), T('Дом и ремонт', 'title/large', A.ink, { w: 'fill', align: 'CENTER' }), pill('Алматы'))],
  body: [searchBox('Сантехник, электрик, уборка…', { icon: 'menu' }),
    row2({ gap: 12 }, catTile('Сантехника', 'wrench'), catTile('Электрика', 'star'), catTile('Уборка', 'check'), catTile('Климат', 'image')),
    row2({ gap: 12 }, catTile('Ремонт', 'home'), catTile('Мебель', 'inbox'), catTile('Техника', 'lock'), catTile('Все', 'grid')),
    H({ w: 'fill', p: 16, r: 18, fill: 'client:bannerStart', justify: 'SPACE_BETWEEN' }, F({ gap: 6 }, T('Нужно сегодня?', 'title/large', 'prim:white/0'), T('Мастера с выездом', 'body/medium', 'prim:white/0'), H({ fill: 'prim:white/0', r: 99, p: [8, 14] }, T('Подобрать  →', 'label/badge', 'prim:violet/850'))), I('wrench', 'prim:white/0', 64)),
    title2('Популярные услуги', true), row2({ gap: 8 }, chip('Все', true), chip('Фикс. цена'), chip('Срочно'), chip('Рейтинг 4,8+')),
    row2({}, svc('Установка смесителя', '★ 4,9', '6 000 ₸'), svc('Замена розетки', '★ 4,9', '3 000 ₸')),
    row2({}, svc('Генеральная уборка', '★ 4,8', 'от 12 000 ₸'), svc('Чистка кондиционера', '★ 4,9', 'от 8 000 ₸'))],
  foot: [tabbar('hs', 2)] });
// ChatMessage does not wrap long text, so bubbles are drawn here.
const bubble = (text, time, me) => H({ n: 'message', w: 'fill', justify: me ? 'MAX' : 'MIN' }, F({ n: 'bubble', p: [10, 14], gap: 2, r: 18, fill: me ? A.acc : A.card, stroke: me ? undefined : A.line, align: 'MAX' }, T(text, 'body/medium', me ? A.on : A.ink, text.length > 30 ? { w: 250 } : {}), small(time, me ? A.on : DIM)));
// The order chat has no attachments: the library composer's camera button is hidden.
const composer = () => { const c = N('ChatComposer', { State: 'Default' }, {}, { w: 'fill' }); c.children[0].visible = false; return c; };
const chat = screen('CL-HS-CHAT · Чат по заказу', { head: [H({ w: 'fill', p: [8, 16], gap: 12 }, I('arrow-left', A.ink), avatar('ТМ', 40), col1(T('Тест Мастеров', 'title/medium'), small('Заказ № Z-000002 · Мастер в пути'))), hr()], gap: 8,
  body: [centered('Вчера', 'label/badge', A.acc), bubble('Здравствуйте! Заказ принял, буду завтра к 14:00.', '18:02'), bubble('Здравствуйте, отлично. Жду вас', '18:05', true), centered('Сегодня', 'label/badge', A.acc), bubble('Уже выезжаю', '13:31'), bubble('Подъезд 2', '13:33', true), bubble('Позвоните в домофон, квартира на третьем этаже', '13:34', true), bubble('Хорошо, буду через 15 минут', '13:40')],
  foot: [F({ w: 'fill', p: [8, 16, 0, 16] }, row2({ gap: 8 }, chip('Жду вас'), chip('Подъезд 2'), chip('Позвоните в домофон'))), actions(composer())] });
return await done([hs5, hs6, hs9, hs10, hs11, hs14, hs16, hs17, hs22, hs31, hs52, chat]);

// ---- part B: Beauty (SECTION_ID 32:1480) ----
const direction = (t, sub, icon) => F({ w: 'fill', h: 130, p: 14, gap: 4, r: 18, fill: A.soft, justify: 'SPACE_BETWEEN' }, F({ w: 'fill', gap: 4 }, T(t, 'title/medium'), small(sub, DIM, { w: 'fill' })), F({ w: 'fill', align: 'MAX' }, I(icon, A.acc, 40)));
const be1 = screen('CL-BE-001 · Главная с записью · concept', { gap: 14,
  head: [H({ w: 'fill', p: [8, 16], justify: 'SPACE_BETWEEN' }, F({}, small('Город'), T('Алматы ⌄', 'body/strong')), sq('bell'))],
  body: [searchBox('Услуга, салон или мастер…', { icon: 'menu' }), row2({}, direction('Дом и ремонт', 'Сантехника, электрика, уборка', 'wrench'), direction('Красота', 'Волосы, ногти, барбер, уход', 'star')),
    title2('Ближайшая запись', true), card({ d: 'H', align: 'CENTER' }, I('clock', A.ink), col1(T('Сегодня в 16:00 · Женская стрижка', 'label/large'), small('Студия «Лаванда-Тест» · Подтверждена'))),
    title2('Салоны рядом', true), card({ p: 8 }, photo(342, 110, 12), row2({ justify: 'SPACE_BETWEEN' }, T('Студия «Лаванда-Тест»', 'label/large'), T('★ 4,8 (41)', 'body/small')), row2({ justify: 'SPACE_BETWEEN' }, small('ул. Примерная, 12'), T('от 4 000 ₸', 'label/badge', A.acc)))],
  foot: [tabbar('sa', 1)] });
const service = (name, dur, price) => card({ d: 'H', align: 'CENTER' }, col1(T(name, 'label/large'), small(dur)), T(price, 'label/large', A.acc), I('plus', A.acc, 18));
const hug = (b) => { PEND.push(Promise.all(PEND.slice()).then(() => { b.layoutSizingHorizontal = 'HUG'; })); return b; };
const totalBar = (sub, price, label, off) => F({ w: 'fill', fill: A.card }, hr(), H({ w: 'fill', p: [10, 16, 20, 16], justify: 'SPACE_BETWEEN' }, F({}, small(sub), T(price, 'headline/small', A.acc)), hug(btn(label, 'primary', { w: 'hug', state: off ? 'Disabled' : 'Default' }))));
// Underline tabs: owner comparison note in design/home-services/client/owner-2026-12-29/README.md.
const salonTabs = (on) => tabsLine(['Услуги', 'Мастера', 'Отзывы', 'О салоне'], on);
const be7 = phone('CL-BE-007 · Салон: услуги · concept', { h: 900, gap: 0, p: [0, 0, 0, 0], head: [F({ n: 'gallery', w: 'fill', h: 190, fill: 'skeleton', p: [44, 16, 8, 16], justify: 'SPACE_BETWEEN' }, row2({ justify: 'SPACE_BETWEEN' }, sq('chevron-left'), sq('heart', A.acc)), F({ w: 'fill', align: 'CENTER' }, I('image', DIM, 40)), F({ w: 'fill', align: 'MAX' }, pill('1 / 4')))],
  body: [F({ w: 'fill', p: [12, 16, 0, 16], gap: 8 }, T('Студия «Лаванда-Тест»', 'headline/small'), small('★ 4,8 (41 отзыв) · Открыто до 20:00'), row2({ gap: 6 }, I('map-pin', DIM, 18), small('Алматы, ул. Примерная, 12')), H({}, pill('Маршрут')), salonTabs(0), h2('Выберите услуги'),
    service('Женская стрижка', '60 мин', '8 000 ₸'), service('Укладка волос', '45 мин', '6 000 ₸'), service('Маникюр с покрытием', '60 мин', '5 000 ₸'), service('Окрашивание в тон', '150 мин', 'от 18 000 ₸'))],
  foot: [totalBar('Выберите услуги', 'от 4 000 ₸', 'Выбрать время', true)] });
const master = (ini, name) => card({ d: 'H', align: 'CENTER' }, avatar(ini), T(name, 'label/large', A.ink, { w: 'fill' }), T('Выбрать', 'label/large', A.acc));
const be9 = screen('CL-BE-009 · Салон: мастера · concept', { head: [bhead('Лаванда-Тест', sq('heart', A.acc))], gap: 10,
  body: [centered('★ 4,8 (41 отзыв) · Открыто до 20:00', 'body/small', DIM), salonTabs(1), h2('Мастера'), master('МТ', 'Мастер Тестова А.'), master('МП', 'Мастер Примеров Б.'), master('МО', 'Мастер Образцова В.'), master('МД', 'Мастер Демидова Д.')],
  foot: [totalBar('2 услуги · 120 мин', '13 000 ₸', 'Выбрать время')] });
const who = (ini, name, on) => card({ w: 112, h: 108, align: 'CENTER', justify: 'CENTER', stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card }, avatar(ini, 44), T(name, 'label/badge'));
const day = (w, d, on) => F({ w: 45, h: 56, r: 12, fill: on ? A.acc : A.card, stroke: on ? A.acc : A.line, align: 'CENTER', justify: 'CENTER' }, small(w, on ? A.on : A.ink), T(d, 'title/medium', on ? A.on : A.ink));
const slot = (t, on) => F({ n: 'time slot', w: 'fill', h: 40, r: 10, fill: on ? A.acc : A.card, stroke: on ? A.acc : A.line, align: 'CENTER', justify: 'CENTER' }, T(t, 'body/medium', on ? A.on : A.ink));
const be13 = screen('CL-BE-013 · Дата и время · concept', { head: [bhead('Дата и время')], gap: 10,
  body: [row2({ gap: 8 }, who('?', 'Любой'), who('МТ', 'Тестова А.', true), who('МП', 'Примеров Б.')), h2('Когда вам удобно?'),
    row2({ gap: 7 }, day('пн', '28', true), day('вт', '29'), day('ср', '30'), day('чт', '31'), day('пт', '1'), day('сб', '2'), day('вс', '3')),
    row2({ gap: 8 }, slot('10:00'), slot('11:30'), slot('13:00'), slot('14:30')), row2({ gap: 8 }, slot('16:00', true), slot('16:30'), slot('17:00'), slot('17:30')),
    info('Визит 16:00 – 18:00 · 2 услуги подряд у одного мастера. Время салона (Алматы).', 'clock')],
  foot: [totalBar('Пн, 28 декабря · 16:00', '13 000 ₸', 'Далее')] });
const be15 = screen('CL-BE-015 · Подтверждение записи · concept', { h: 920, head: [bhead('Подтверждение записи')], gap: 10,
  body: [card({ gap: 2 }, row2({ justify: 'SPACE_BETWEEN' }, T('Студия «Лаванда-Тест»', 'label/large'), T('Изменить', 'label/large', A.acc)), kv('Женская стрижка · 60 мин', '8 000 ₸'), hr(), kv('Маникюр с покрытием · 60 мин', '5 000 ₸')),
    h2('Детали записи'), kvCard(kv('Когда', 'Пн, 28 дек · 16:00 – 18:00'), kv('Мастер', 'Тестова А.'), kv('Адрес', 'ул. Примерная, 12'), kv('Длительность', '120 мин')),
    h2('Оплата'), kvCard(kv('Стоимость услуг', '13 000 ₸'), kv('Комиссия ZANGAR', '0 ₸'), kv('Итого салону', '13 000 ₸')),
    info('Платите салону напрямую после визита. Способ оплаты выбирается в записи.', 'shield')],
  foot: [totalBar('После визита', '13 000 ₸', 'Подтвердить запись')] });
const half = (label, color) => soft(label, null, { color: color || A.acc, r: 12 });
const be19 = screen('CL-BE-019 · Детали записи · concept', { h: 920, head: [bhead('Запись BP-10481')], gap: 10,
  body: [row2({ justify: 'SPACE_BETWEEN' }, badge('confirmed', 'Подтверждена'), small('28 дек · 16:00')), hsteps(['Создана', 'Подтверждена', 'Визит', 'Завершена'], 1),
    card({}, row2({}, avatar('МТ'), col1(T('Студия «Лаванда-Тест»', 'label/large'), small('Мастер Тестова А.'))), soft('Маршрут', 'map-pin', { r: 12 })),
    kvCard(kv('Когда', 'Пн, 28 дек · 16:00'), kv('Адрес', 'ул. Примерная, 12'), kv('Женская стрижка', '8 000 ₸'), kv('Маникюр с покрытием', '5 000 ₸'), kv('Итого · 120 мин', '13 000 ₸'), kv('Оплата', 'После визита')),
    row2({}, half('Перенести'), half('Отменить', 'danger'))],
  foot: [tabbar('sa', 3)] });
const way = (t, sub, on) => card({ d: 'H', align: 'CENTER', stroke: on ? A.acc : A.line, fill: on ? A.soft : A.card }, col1(T(t, 'body/strong'), small(sub)), radio(on));
const be28 = screen('CL-BE-028 · Оплата напрямую салону · concept', { head: [bhead('Оплата')], gap: 10,
  body: [row2({ justify: 'SPACE_BETWEEN' }, badge('success', 'Визит завершён'), badge('pending', 'Не оплачено')),
    kvCard(kv('Салон', 'Лаванда-Тест'), kv('Услуги', 'Стрижка, маникюр'), kv('Комиссия ZANGAR', '0 ₸'), kv('К оплате салону', '13 000 ₸')),
    h2('Как вы платите салону?'), way('Перевод', 'На реквизиты салона', true), way('QR салона', 'Отсканируйте QR на месте'), way('Наличные', 'Администратору салона'),
    info('ZANGAR не принимает и не хранит деньги. Реквизиты и QR уточните в салоне.', 'shield')],
  foot: [actions(btn('Я оплатил(а) 13 000 ₸'))] });
return await done([be1, be7, be9, be13, be15, be19, be28]);

// ---- part C: Platform, Super App and account (SECTION_ID 32:1481) ----
const bigDir = (t, sub, from, icon) => F({ w: 'fill', h: 170, p: 12, gap: 6, r: 18, fill: A.soft }, T(t, 'title/medium'), small(sub, DIM, { w: 'fill' }), H({ fill: A.card, r: 99, p: [4, 10] }, T(from, 'label/badge', A.acc)), F({ w: 'fill', h: 'fill', align: 'MAX', justify: 'MAX' }, I(icon, A.acc, 44)));
const pop = (name, price) => F({ w: 'fill', r: 14, p: 6, gap: 6, fill: A.card, stroke: A.line }, photo(161, 90, 10), T(name, 'label/badge'), row2({ justify: 'SPACE_BETWEEN', gap: 4 }, T('★ 4,9 (127)', 'body/small'), T(price, 'label/badge', A.acc)));
const pf1 = screen('CL-PF-001 · Super App: главная', { h: 1000, gap: 12,
  head: [H({ w: 'fill', p: [8, 16], justify: 'SPACE_BETWEEN' }, T('ZANGAR', 'headline/medium'), I('bell', A.ink))],
  body: [row2({ justify: 'SPACE_BETWEEN' }, T('Алматы ⌄', 'body/strong'), pill('0% комиссии')), searchBox('Услуга, мастер или салон…', { icon: 'menu' }),
    h2('Сервисы в Алматы'), row2({}, bigDir('Дом и ремонт', 'Сантехника, электрика, уборка', 'от 3 000 ₸', 'wrench'), bigDir('Красота', 'Волосы, ногти, барбер, SPA', 'от 4 000 ₸', 'star')),
    H({ w: 'fill', p: 16, r: 18, fill: 'client:bannerStart', justify: 'SPACE_BETWEEN' }, F({ gap: 6 }, T('Оплата после\nработы', 'title/large', 'prim:white/0'), T('Напрямую исполнителю · 0% комиссии', 'body/small', 'prim:white/0'), H({ fill: 'prim:white/0', r: 8, p: [8, 12] }, T('Выбрать услугу  →', 'label/badge', 'prim:violet/850'))), photo(70, 80, 12)),
    h2('Быстрый выбор'), H({ w: 'fill', gap: 8, clip: true }, chip('Сантехника'), chip('Электрика'), chip('Маникюр'), chip('Барбер'), chip('Уборка')),
    title2('Популярное рядом', true), row2({}, pop('Установка смесителя', 'от 6 000 ₸'), pop('Мужская стрижка', 'от 4 500 ₸'))],
  foot: [tabbar('sa', 1)] });
const dir = (t, icon) => F({ w: 80, h: 76, r: 14, fill: A.soft, gap: 6, align: 'CENTER', justify: 'CENTER' }, I(icon, A.acc, 28), T(t, 'body/small'));
const bigDir2 = (t, sub, icon) => F({ w: 'fill', h: 150, p: 14, gap: 4, r: 18, fill: A.soft, justify: 'SPACE_BETWEEN' }, F({ w: 'fill', gap: 4 }, T(t, 'title/medium'), small(sub, DIM, { w: 'fill' })), F({ w: 'fill', align: 'MAX' }, I(icon, A.acc, 44)));
const pf2 = screen('CL-PF-002 · Сервисы (направления)', { head: [bhead('Сервисы', pill('Алматы'))], gap: 14,
  body: [searchBox('Услуга, салон или мастер…', { icon: 'menu' }), row2({}, bigDir2('Дом и ремонт', 'Сантехника, электрика, уборка', 'wrench'), bigDir2('Красота', 'Волосы, ногти, барбер, уход', 'star')),
    F({ w: 'fill', p: 16, gap: 4, r: 18, fill: 'client:bannerStart' }, T('Оплата напрямую', 'title/large', 'prim:white/0'), T('Один аккаунт для всех сервисов · 0% комиссии', 'body/small', 'prim:white/0')),
    h2('Популярные направления'), row2({ gap: 12 }, dir('Барбер', 'user'), dir('Стрижки', 'star'), dir('Окрашивание', 'image'), dir('Ногти', 'heart')), row2({ gap: 12 }, dir('Брови', 'check'), dir('Уход', 'inbox'), dir('Макияж', 'star'), dir('Массаж', 'grid'))],
  foot: [tabbar('sa', 2)] });
const tile2 = (t, icon) => F({ w: 'fill', h: 84, r: 14, fill: A.card, stroke: A.line, gap: 8, align: 'CENTER', justify: 'CENTER' }, I(icon, A.acc), T(t, 'body/small'));
const hs8 = screen('CL-HS-008 · Профиль', { gap: 14,
  head: [H({ w: 'fill', p: [8, 16], gap: 14 }, T('Профиль', 'headline/medium', A.ink, { w: 'fill' }), I('bell', A.ink), I('menu', A.ink))],
  body: [row2({ gap: 14 }, avatar('АК', 64), col1(T('Арман К.', 'title/large'), small('+7 700 000 00 00', A.ink)), I('chevron-right', A.ink)),
    row2({ gap: 8 }, tile2('Избранное', 'heart'), tile2('Мои адреса', 'map-pin'), tile2('История оплат', 'wallet')),
    list(item('calendar', 'Мои заказы'), item('star', 'Мои отзывы'), item('chat', 'Поддержка'))],
  foot: [tabbar('hs', 4)] });
const note = (icon, t, text, time, unread) => card({ d: 'H', align: 'MIN', gap: 12 }, circle(icon, { s: 40, r: 99, i: 20 }), col1(T(t, 'label/large'), T(text, 'body/small', A.ink, { w: 'fill' })), F({ align: 'MAX', gap: 8 }, small(time), unread ? F({ w: 8, h: 8, r: 99, fill: A.acc }) : null));
const hs18 = screen('CL-HS-018 · Уведомления', { h: 900, head: [header('Уведомления')], gap: 8,
  body: [tabsPill(['Все', 'Заказы', 'Сообщения', 'Акции']), h2('Сегодня'), note('check', 'Работы выполнены', 'Заказ № Z-000002 завершён. Оцените работу мастера.', '19:42', true), note('chat', 'Новое сообщение', 'Тест М.: Готов приехать завтра в 14:00.', '19:35', true), note('calendar', 'Перенос заказа', 'Заказ № Z-000002 перенесён на 11 дек., 14:00 – 16:00.', '18:20'),
    h2('Вчера'), note('user', 'Мастер назначен', 'По заказу № Z-000002 назначен мастер Тест М.', '16:10'), note('wallet', 'Оплата подтверждена', 'Исполнитель подтвердил оплату 6 000 ₸.', '14:27'), note('star', 'Оставьте отзыв', 'Оцените работу мастера по заказу № Z-000001.', '11:03')],
  foot: [tabbar('hs', 4)] });
const res = await done([pf1, pf2, hs8, hs18]);
// CL-BE-036 guest gate: a copy of CL-BE-015 (run part B first) dimmed behind the sign-in sheet.
const sec = await figma.getNodeByIdAsync(SECTION_ID);
for (const c of sec.children.slice()) if (c.name.startsWith('CL-BE-036 ')) c.remove();
const be15src = page.findOne((n) => n.type === 'FRAME' && n.name.startsWith('CL-BE-015 '));
const gate = be15src.clone(); gate.name = 'CL-BE-036 · Гость: вход перед записью · concept';
const scrim = F({ n: 'scrim', w: 390, h: gate.height, fill: A.ink }); scrim.opacity = 0.45; gate.appendChild(scrim); scrim.layoutPositioning = 'ABSOLUTE'; scrim.x = 0; scrim.y = 0;
const sheet = F({ n: 'sheet', w: 390, p: [20, 20, 28, 20], gap: 12, r: 24, fill: A.card }, T('Войдите, чтобы записаться', 'headline/small'), T('Салоны и услуги можно смотреть без входа. Для записи нужен номер телефона. Ваш выбор сохранится.', 'body/medium', DIM, { w: 'fill' }), btn('Войти по номеру телефона'), soft('Продолжить просмотр', null, { color: A.acc }));
gate.appendChild(sheet); sheet.layoutPositioning = 'ABSOLUTE'; await Promise.all(PEND); sheet.x = 0; sheet.y = gate.height - sheet.height;
await done([gate]);
return res;

// ---- part D: Platform, auth, settings, support (SECTION_ID 32:1481) ----
const back = () => H({ w: 'fill', p: [4, 16] }, I('arrow-left', A.acc));
const hs25 = screen('CL-HS-025 · Приветствие', { gap: 16, head: [H({ w: 'fill', p: [4, 16], justify: 'MAX' }, pill('RU ⌄', A.ink))],
  body: [brand(), centered('Все услуги для\nвашего дома', 'headline/medium'), centered('Проверенные мастера, удобный заказ и контроль выполнения в одном приложении', 'body/medium', DIM), F({ w: 'fill', h: 200, r: 24, fill: A.soft, align: 'CENTER', justify: 'CENTER' }, I('home', A.acc, 96)), H({ w: 'fill', justify: 'CENTER', gap: 8 }, F({ w: 8, h: 8, r: 99, fill: A.acc }), F({ w: 8, h: 8, r: 99, fill: A.line }), F({ w: 8, h: 8, r: 99, fill: A.line }))],
  foot: [actions(btn('Продолжить'), soft('Войти в аккаунт'), H({ w: 'fill', justify: 'CENTER', gap: 6 }, T('Нет аккаунта?', 'body/medium'), T('Зарегистрироваться', 'label/large', A.acc)))] });
const hs26 = screen('CL-HS-026 · Вход по телефону', { gap: 14, head: [back()],
  body: [brand(), centered('Вход по номеру телефона', 'headline/small'), centered('Введите номер телефона, чтобы войти или создать аккаунт', 'body/medium'),
    N('PhoneInput', { State: 'Default' }, { Label: 'Номер телефона', 'Show helper': false }, { w: 'fill' }), btn('Получить код'), H({ w: 'fill', gap: 12 }, F({ w: 'fill', h: 1, fill: A.line }), small('или'), F({ w: 'fill', h: 1, fill: A.line })), soft('Войти с Passkey', 'lock'),
    info('Безопасный вход\nВаш номер защищён и используется только для входа в аккаунт.', 'shield')] });
const cell = (v, on) => F({ n: 'otp cell', w: 'fill', h: 56, r: 12, fill: A.card, stroke: on ? A.acc : A.line, sw: on ? 2 : 1, align: 'CENTER', justify: 'CENTER' }, T(v, 'headline/small'));
const hs27 = screen('CL-HS-027 · Код из SMS', { gap: 14, head: [back()],
  body: [brand(), centered('Введите код из SMS', 'headline/medium'), centered('Мы отправили код на номер\n+7 700 000 00 00', 'body/medium'), row2({ gap: 8, p: [8, 0] }, cell('4'), cell('7'), cell('2'), cell('|', true), cell(' '), cell(' ')), centered('Отправить код ещё раз через 00:52', 'body/medium'), btn('Продолжить'), soft('Изменить номер')] });
const hs34 = screen('CL-HS-034 · Настройки', { head: [header('Настройки', { center: true })], gap: 12,
  body: [list(item('bell', 'Уведомления'), item('shield', 'Безопасность'), item('phone', 'Активные устройства'), item('lock', 'Конфиденциальность')),
    list(item('map-pin', 'Язык', null, { value: 'Русский' }), item('clock', 'Тема оформления', null, { value: 'Светлая' }), item('info', 'О приложении', null, { value: 'v1.0.0' })),
    list(item('arrow-left', 'Выйти из аккаунта', null, { color: 'danger', right: null }), item('close', 'Удалить аккаунт', null, { color: 'danger', right: null }))] });
const hs38 = screen('CL-HS-038 · Безопасность', { head: [header('Безопасность', { center: true })], gap: 10,
  body: [hero('shield'), centered('Управляйте безопасностью\nвашего аккаунта', 'body/medium'),
    list(item('lock', 'Вход и авторизация', 'Телефон, код и способы входа')), list(item('user', 'Passkey', 'Вход без пароля по биометрии')), list(item('grid', 'Активные устройства', 'Где выполнен вход в аккаунт')), list(item('phone', 'Изменить номер телефона', '+7 700 000 00 00')),
    info('Для вашей безопасности рекомендуем использовать Passkey и регулярно проверять активные устройства.')] });
const hs39 = screen('CL-HS-039 · Passkey', { head: [header('Passkey', { center: true })], gap: 12,
  body: [hero('lock'), centered('Вход без пароля — с помощью биометрии вашего устройства', 'body/medium'),
    card({}, row2({ justify: 'SPACE_BETWEEN' }, h2('Мои Passkey'), small('1')), hr(), row2({}, circle('phone', { s: 40, r: 10, i: 20 }), col1(T('Тестовый телефон', 'label/large'), small('Добавлен 6 дек 2026')), pill('Текущее'), I('more', A.ink, 18))),
    btn('Добавить Passkey', 'primary', { icon: 'plus' }), info('Passkey позволяет входить в аккаунт быстро и безопасно по отпечатку пальца, лицу или кодом устройства.')] });
const hs41 = screen('CL-HS-041 · Поддержка', { head: [header('Поддержка', { center: true })], gap: 10,
  body: [hero('chat'), centered('Мы готовы помочь', 'body/medium'), list(item('chat', 'Создать обращение', 'Опишите вашу проблему или вопрос')), list(item('inbox', 'Мои обращения', 'История и статус обращений')), list(item('info', 'Частые вопросы', 'Ответы на популярные вопросы'))] });
return await done([hs25, hs26, hs27, hs34, hs38, hs39, hs41]);

// ---- part E: unimplemented scenarios, labelled outside the phone frames (run last; checked against apps/zangar_client on 2026-12-30) ----
const beauty = 'Не реализовано: в приложении Client нет экранов Beauty, карточка «Красота» никуда не ведёт.';
const NOTES = {
  'CL-BE-001': beauty + ' Главная с ближайшей записью не сделана.', 'CL-BE-007': beauty + ' Страница салона.', 'CL-BE-009': beauty + ' Мастера салона.',
  'CL-BE-013': beauty + ' Выбор даты и времени записи.', 'CL-BE-015': beauty + ' Подтверждение записи.', 'CL-BE-019': beauty + ' Детали записи.',
  'CL-BE-028': beauty + ' Оплата салону.', 'CL-BE-036': beauty + ' Вход гостя перед записью в салон.',
  'CL-HS-052': 'Не реализовано: отдельный экран категории «Дом и ремонт» (плитки, баннер «Нужно сегодня?», фильтры «Фикс. цена», «Срочно», «Рейтинг 4,8+»). Сейчас в приложении каталог услуг.',
  'CL-HS-038': 'Не реализовано: изменение номера телефона (в Identity нет такого метода).',
  'CL-HS-014': 'Не реализовано: причина переноса и подтверждение переноса мастером. Сейчас перенос выполняется сразу.',
  'CL-HS-016': 'Не реализовано: фото при открытии спора. Сейчас фото добавляются в переписке спора.',
  'CL-HS-018': 'Не реализовано: вкладки «Все / Заказы / Сообщения / Акции» и уведомления о сообщениях, оплате и отзывах. Лента строится только по событиям заказа.',
  'CL-PF-001': 'Не реализовано: направление «Красота», чипы «Маникюр» и «Барбер», услуга «Мужская стрижка».',
  'CL-PF-002': 'Не реализовано: направление «Красота» и популярные направления Beauty (барбер, ногти, брови и т. д.).',
};
const sections = page.children.filter((c) => c.type === 'SECTION' && c.name !== 'Local components');
for (const s of sections) for (const f of s.children.filter((c) => NOTES[c.name.split(' · ')[0]])) {
  const id = f.name.split(' · ')[0];
  for (const c of s.children.slice()) if (c.name === 'annotation ' + id) c.remove();
  const a = F({ n: 'annotation ' + id, w: 390, p: 12, r: 12, fill: 'card', stroke: 'danger', sw: 2 }, T(NOTES[id], 'body/strong', 'danger', { w: 'fill' }));
  s.appendChild(a); await Promise.all(PEND); a.x = f.x; a.y = f.y + f.height + 16;
  if (a.y + a.height + 80 > s.height) s.resizeWithoutConstraints(s.width, a.y + a.height + 80);
}
let top = 0;
for (const s of sections.sort((a, b) => a.y - b.y)) { s.y = top; top += s.height + 200; }
return Object.keys(NOTES).length;
