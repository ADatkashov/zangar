// ZANGAR Control (web, 1440 px) screens for Figma page "04 — Control". Built from design/home-services/control/
// candidates, design/beauty/control/png/desktop and (infrastructure only) docs/control/captures.
// Run with use_figma (file 7kPoFF8gwuCOJSOe2rkZzU): code =
//   `const PAGE_ID = '32:1490', SECTION_ID = '<section>', BATCH = <n>;` + 08-screens-lib.js + this file.
// The whole file is over the 50000 character limit together with the library: send the helpers below plus only the
// wanted `if (BATCH === n)` block. Batch | section: 0,1,2 -> 32:1491 (Home Services), 3 -> 32:1492 (Beauty),
// 4,5,6 -> 32:1493 (Platform). A frame with the same name is replaced.
use('control');
// The sidebar is the local component "Control sidebar" (section "Local components"); it is reused if present.

// ---- desktop helpers ----
const NAV = [['Главная','home'],['Клиенты','user'],['Бизнес','grid'],['Специалисты','user'],['Заказы и записи','list'],['Каталог','inbox'],['Главный экран','grid'],['Финансы','wallet'],['Споры и поддержка','chat'],['Отзывы','star'],['Маркетинг','send'],['Аналитика','list'],['География','map-pin'],['Направления','menu'],['Администраторы','shield'],['Инфраструктура БД','list'],['Настройки','wrench']];
const W = (t, style = 'body/medium', op, o) => { const x = T(t, style, 'prim:white/0', o); if (op != null) x.opacity = op; return x; };
function makeSidebar() {
  return F({ n: 'Control sidebar', w: 252, h: 900, fill: 'prim:violet/750', p: [18, 12, 14, 12], gap: 2, clip: true },
    H({ gap: 12, p: [0, 6, 14, 6] }, F({ n: 'mark', w: 38, h: 38, r: 12, fill: 'prim:violet/600', align: 'CENTER', justify: 'CENTER' }, W('Z', 'title/medium')), F({}, W('ZANGAR', 'body/strong'), W('Control', 'body/small', 0.75))),
    NAV.map(([label, icon]) => H({ n: 'nav:' + label, w: 'fill', h: 40, gap: 12, p: [0, 12], r: 12 }, I(icon, 'prim:white/0', 18), W(label, 'body/medium', 0.82))),
    F({ n: 'spacer', w: 'fill', h: 'fill' }),
    H({ gap: 10, p: [8, 12] }, I('chevron-left', 'prim:white/0', 18), W('Свернуть', 'body/medium', 0.82)));
}
function sidebar(active) {
  const s = localSection();
  let c = s.children.find((x) => x.name === 'Control sidebar');
  if (!c) { c = figma.createComponentFromNode(makeSidebar()); s.appendChild(c); c.x = 40; c.y = 60; }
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
  if (icon) { const ic = i.findOne((n) => n.type === 'INSTANCE'); ic.swapComponent(COMP['Icon/' + icon]); tint(ic, style === 'primary' ? 'onPrimary' : 'primary'); }
  i.layoutSizingHorizontal = 'HUG'; i.resize(i.width, 40); return i;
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
// cols: [[title, width|'fill']]; rows: arrays of strings or nodes.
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
const frow = (label, value, select, lw = 190) => H({ w: 'fill', gap: 12 }, T(label, 'body/medium', 'ink', { w: lw }), H({ h: 36, w: 'fill', p: [0, 12], r: 8, fill: 'card', stroke: 'outline', justify: 'SPACE_BETWEEN' }, T(value, 'body/medium'), select ? I('chevron-down', 'muted', 16) : null));
const swRow = (on, a, b) => H({ w: 'fill', gap: 12 }, sw(on), F({ w: 'fill' }, T(a, 'label/badge'), b ? T(b, 'body/small', 'muted') : null));

// ==== batch 0, section 32:1491 ====
if (BATCH === 0) {
const status = (k, t) => badge(k, t);
const dates = () => H({ gap: 10 }, seg(['Сегодня','Неделя','Месяц'], 1), filt('21.12 – 27.12.2026', { gap: 8 }));
// CT-BE-002
const a = screen('CT-BE-002 Dashboard Home Services', { nav: 'Главная', crumbs: 'Главная', domain: 1 },
  head('Home Services', 'Заказы на дом: показатели направления', dates()),
  kpis(kpi('list','Заказы','435','↑ 8%','successFg'), kpi('grid','Компании','68','61 активная'), kpi('wallet','Средний чек','9 400 ₸','по завершённым'), kpi('chat','Споры','3','открытые')),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 250 }, T('Динамика заказов','title/medium'), barChart([[109,104,118,127,132,112,75]], ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'], ['primary'], 156)),
    card({ w: 374, h: 250, gap: 0 }, T('Статусы заказов','title/medium'), [['success','Завершён','301'],['confirmed','В работе','74'],['pending','Новый','38'],['neutral','Отменён','22']].map(([k,l,v]) => kv(status(k,l), v, { p: 7 })))),
  card({ w: 'fill', gap: 0 }, T('Последние заказы','title/medium'), listRow(avatar('УС'), 'Установка смесителя', '№10482 · Мастерская «Тестовый дом»', status('success','Завершён')), listRow(avatar('ЧК'), 'Чистка кондиционера', '№10481 · Компания «Пример Климат»', status('confirmed','В работе'))));
// CT-HS-009
const clientRows = [['АТ','Алия Тестова','CL-100010','01','12 дек. 2026, 14:27','24','success','Активный'],['ДП','Данияр Примеров','CL-100009','02','12 дек. 2026, 11:03','7','success','Активный'],['АО','Айгерим Образцова','CL-100008','03','11 дек. 2026, 20:41','18','success','Активный'],['ЕД','Ерлан Демов','CL-100007','04','11 дек. 2026, 18:17','3','pending','Ограничен'],['БУ','Бекзат Учебный','CL-100006','05','11 дек. 2026, 16:05','0','neutral','Неактивный'],['МП','Мадина Пробная','CL-100005','06','10 дек. 2026, 21:39','11','success','Активный'],['РМ','Руслан Макетов','CL-100004','07','10 дек. 2026, 19:22','36','success','Активный'],['СТ','Салтанат Тестова','CL-100003','08','10 дек. 2026, 16:09','5','danger','Заблокирован'],['НП','Нурбол Примеров','CL-100002','09','9 дек. 2026, 22:14','2','success','Активный']];
const b = screen('CT-HS-009 Clients list', { nav: 'Клиенты', crumbs: ['Главная','Клиенты'], h: 960 },
  head('Список клиентов', 'Управление пользователями платформы ZANGAR', btnS('Экспорт','secondary','send'), btnS('Добавить клиента','primary','plus')),
  kpis(kpiH('user','Всего клиентов','129 846','+8,4% за 30 дней','successFg'), kpiH('check-circle','Активные','123 512','95,1% от всех','muted','success'), kpiH('block','Заблокированные','1 204','0,9% от всех','muted','pending'), kpiH('plus','Новые за 7 дней','3 928','+12,6% к прошлой неделе','successFg')),
  filters(search('Поиск по имени, телефону или ID…'), filt('Статус: Все', { w: 160 }), filt('Город: Все', { w: 160 }), filt('Дата регистрации', { w: 210 }), H({ h: 40, p: [0, 12] }, T('Сбросить','label/badge','primary'))),
  table([['',48],['Клиент','fill'],['Телефон',150],['Дата регистрации ↓',170],['Заказы',70],['Статус',142],['Действия',70]],
    clientRows.map(([i,n,id,p,d,o,k,s]) => [check(false), who(i,n,'ID: '+id), '+7 700 000 00 '+p, d, o, status(k,s), more()]), { rh: 52, foot: pager('1–10 из 129 846') }));
// CT-HS-018
const role = (icon, t) => H({ h: 26, p: [0, 10], gap: 6, r: 99, fill: 'primaryContainer' }, I(icon,'primary',14), T(t,'label/badge','onPrimaryContainer'));
const staff = [['БА','Бекенов Алдияр','Руководитель компании','shield','Владелец','01','success','Активен','10 дек 2026, 14:20'],['СА','Сарсенова Айгерим','Менеджер по заказам','user','Менеджер','02','success','Активен','10 дек 2026, 14:35'],['ЖЕ','Жолдас Ерлан','Мастер (Сантехника)','wrench','Мастер','03','success','Активен','11 дек 2026, 09:12'],['КД','Кожахметов Данияр','Мастер (Электрика)','wrench','Мастер','04','success','Активен','11 дек 2026, 09:15'],['ИН','Ибраев Нурсултан','Мастер (Отделочные работы)','wrench','Мастер','05','pending','На паузе','9 дек 2026, 18:40'],['АМ','Асанова Мадина','Бухгалтер','wallet','Бухгалтер','06','success','Активен','8 дек 2026, 11:05'],['ТА','Толеуов Азамат','Диспетчер','phone','Диспетчер','07','success','Активен','8 дек 2026, 11:20'],['НА','Нургалиев Арман','Мастер (Кондиционеры)','wrench','Мастер','08','danger','Заблокирован','5 дек 2026, 16:10']];
const c = screen('CT-HS-018 Company card — staff', { nav: 'Бизнес', crumbs: ['Компании','Zangar Service','Сотрудники'], h: 960 },
  card({ d: 'H', w: 'fill', align: 'CENTER', gap: 16 }, ibox('home', 52, 'ink', 'card'), F({ gap: 2 }, H({ gap: 8 }, T('Zangar Service','title/medium'), I('check-circle','primary',18)), T('Услуги для дома и офиса','body/small','muted')), status('success','Активна'), status('neutral','ID: BZ-1024'), F({ w: 'fill', h: 1 }), btnS('Открыть профиль компании','secondary','chevron-right')),
  head('Сотрудники компании', 'Управление сотрудниками компании, ролями и доступом.', btnS('Пригласить сотрудника','primary','plus'), btnS('Роли компании','secondary','shield')),
  utabs(['Все сотрудники (24)','Приглашения (3)','Роли и доступы'], 0),
  filters(search('Поиск по сотруднику…'), filt('Все роли', { w: 260 }), filt('Все статусы', { w: 240 })),
  table([['',48],['Сотрудник','fill'],['Роль',140],['Телефон',150],['Статус',142],['Дата добавления',160],['Действия',70]],
    staff.map(([i,n,d,ri,r,p,k,s,dt]) => [check(false), who(i,n,d), role(ri,r), '+7 700 000 00 '+p, status(k,s), dt, more()]), { rh: 50, foot: pager('Показано 8 из 24 сотрудников') }));
return await section([['CT-BE-002', a], ['CT-HS-009', b], ['CT-HS-018', c]]);
}

// ==== batch 1, section 32:1491 ====
if (BATCH === 1) {
const st = (k,t) => badge(k,t);
const tag = (icon, t) => H({ h: 26, p: [0,10], gap: 6, r: 99, fill: 'primaryContainer' }, icon ? I(icon,'primary',14) : null, T(t,'label/badge','onPrimaryContainer'));
const act = (label, icon, tone) => H({ h: 30, p: [0,10], gap: 6, r: 8, fill: tone ? 'card' : 'primaryContainer', stroke: tone || 'primary' }, I(icon, tone || 'primary', 14), T(label,'label/badge', tone || 'primary'));
// CT-HS-026
const cand = [['АР','Айдарбеков Руслан','01','Сантехник','10 дек 2026, 16:24','pending','Новая'],['СА','Сарсенова Алия','02','Мастер по ремонту','10 дек 2026, 15:50','pending','Новая'],['ЖЕ','Жолдас Ерлан','03','Электрик','10 дек 2026, 14:32','confirmed','На проверке'],['КД','Кожахметов Данияр','04','Кондиционеры','9 дек 2026, 21:08','confirmed','На проверке'],['ИН','Ибраев Нурсултан','05','Установка дверей','9 дек 2026, 18:40','pending','Новая'],['АМ','Асанова Мадина','06','Отделочные работы','9 дек 2026, 17:16','pending','Новая'],['ТА','Толеуов Азамат','07','Сборка мебели','8 дек 2026, 19:27','confirmed','На проверке'],['НА','Нургалиев Арман','08','Плиточник','8 дек 2026, 16:05','pending','Новая']];
const a = screen('CT-HS-026 Specialists — applications', { nav: 'Специалисты', crumbs: ['Специалисты','Заявки на подключение'] },
  head('Заявки на подключение специалистов','Новые заявки от специалистов на работу в ZANGAR.', btnS('Экспорт','secondary','send'), btnS('Пригласить специалиста','primary','plus')),
  utabs(['Новые заявки (24)','На проверке (6)','Одобренные (398)','Отклонённые (57)'],0),
  filters(search('Поиск по имени, телефону или услуге…'), filt('Все специализации',{w:200}), filt('Все города',{w:180}), filt('Все статусы',{w:170})),
  table([['',40],['Кандидат','fill'],['Специализация',170],['Город',76],['Дата заявки',130],['Статус',126],['Действия',256]],
    cand.map(([i,n,p,sp,d,k,s]) => [check(false), who(i,n,'+7 700 000 00 '+p), tag('wrench',sp), itxt('map-pin','Алматы'), d, st(k,s), H({gap:8}, act('Одобрить','check'), act('Отклонить','block','danger'), more())]), { rh: 52, foot: pager('Показано 8 из 24 заявок') }));
// CT-HS-037
const orders = [['#HS-12847','Электрик','Айгерим Н.','ул. Сатпаева, 45','Ерлан Т.','confirmed','В работе','12:30 – 14:30','15 000 ₸'],['#HS-12846','Сантехник','Руслан Д.','ул. Ауэзова, 128','Марат С.','confirmed','Выполняется','12:00 – 13:30','12 000 ₸'],['#HS-12845','Установка кондиционера','Гульнара К.','пр. Абая, 76','Данияр Б.','confirmed','В пути','11:40 – 13:00','45 000 ₸'],['#HS-12844','Ремонт стиральной машины','Алибек Т.','ул. Манаса, 22','Айдос Ж.','neutral','Запланирован','Сегодня, 15:00','18 000 ₸'],['#HS-12843','Сборка мебели','Динара М.','ул. Толе би, 101','Нурлан К.','confirmed','В работе','11:00 – 14:00','20 000 ₸'],['#HS-12842','Покраска стен','Арман Е.','ул. Жандосова, 9','—','pending','Ожидает назначения','Сегодня, 14:00','60 000 ₸'],['#HS-12841','Устранение засора','Мадина С.','ул. Гоголя, 33','Ермек А.','success','Выполнен','Сегодня, 11:20','10 000 ₸'],['#HS-12840','Ремонт холодильника','Серик Б.','пр. Достык, 210','Даулет Р.','danger','Проблемный','Сегодня, 10:50','25 000 ₸']];
const b = screen('CT-HS-037 Orders — monitoring', { nav: 'Заказы и записи', crumbs: ['Главная панель','Мониторинг заказов'] },
  head('Мониторинг заказов','Оперативный контроль всех заказов Home Services в реальном времени', H({gap:8,h:36,p:[0,12],r:12,fill:'successBg'}, dot('successFg'), T('Онлайн-мониторинг','label/badge','successFg'))),
  kpis(kpiH('list','Активные заказы','1 248','+5%','successFg'), kpiH('clock','В работе','532'), kpiH('calendar','Запланированы','421'), kpiH('check','Выполнены сегодня','276','+12%','successFg','success'), kpiH('error','Проблемные','19','−32%','danger','pending')),
  ptabs(['Все заказы (1 248)','В работе (532)','Запланированы (421)','Выполнены (276)','Проблемные (19)'],0),
  filters(search('Поиск по № заказа, клиенту, адресу, специалисту'), filt('Город: Все города',{w:180}), filt('Услуга: Все услуги',{w:180}), filt('Статус: Все статусы',{w:180})),
  table([['',40],['№ заказа',86],['Услуга','fill'],['Клиент',98],['Адрес',150],['Специалист',86],['Статус',188],['Время',108],['Сумма',72]],
    orders.map(([no,sv,cl,ad,sp,k,s,tm,sum]) => [check(false), strong(no), sv, cl, ad, sp, st(k,s), T(tm,'body/small'), strong(sum)]), { rh: 46, foot: pager('Всего: 1 248 заказов') }));
// CT-HS-053
const svc = [['Чистка кондиционера','Климатическая техника','от 10 000 ₸','success','Опубликована','15.01.2025, 12:40'],['Ремонт стиральной машины','Бытовая техника','от 15 000 ₸','success','Опубликована','14.01.2025, 18:20'],['Установка смесителя','Сантехника','от 8 000 ₸','success','Опубликована','14.01.2025, 11:05'],['Замена розетки','Электрика','от 3 500 ₸','success','Опубликована','13.01.2025, 16:30'],['Покраска стен','Ремонт и отделка','от 2 000 ₸/м²','pending','Черновик','12.01.2025, 10:15'],['Настройка телевизора','Электроника','от 5 000 ₸','success','Опубликована','11.01.2025, 14:50'],['Установка люстры','Электрика','от 6 000 ₸','success','Опубликована','11.01.2025, 09:20'],['Сборка мебели','Мебель','от 12 000 ₸','danger','Скрыта','10.01.2025, 17:10']];
const thumb = () => F({ n: 'photo placeholder', w: 36, h: 32, r: 8, fill: 'skeleton', align: 'CENTER', justify: 'CENTER' }, I('image','muted',16));
const c = screen('CT-HS-053 Catalog — services', { nav: 'Каталог', crumbs: ['Главная','Каталог услуг'] },
  head('Каталог услуг', null, btnS('Импорт / Экспорт','secondary','send'), btnS('Добавить услугу','primary','plus')),
  utabs(['Услуги','Категории','Подкатегории','Пакеты услуг'],0),
  filters(search('Поиск по услугам…'), filt('Все категории',{w:270}), filt('Все статусы',{w:250}), H({h:40,p:[0,14],r:12,fill:'card',stroke:'outline'}, T('Сбросить','label/badge'))),
  table([['',48],['Услуга','fill'],['Категория',210],['Цена',130],['Статус',150],['Дата обновления',150],['Действия',70]],
    svc.map(([n,cat,pr,k,s,d]) => [check(false), H({gap:12}, thumb(), T(n,'body/medium')), tag(null,cat), pr, st(k,s), d, more()]), { foot: pager('Найдено: 142 услуги') }));
return await section([['CT-HS-026', a], ['CT-HS-037', b], ['CT-HS-053', c]]);
}

// ==== batch 2, section 32:1491 ====
if (BATCH === 2) {
const st = (k,t) => badge(k,t);
const link = (t) => T(t,'label/badge','primary');
// CT-HS-061
const tx = [['12.12.2026 14:28','wallet','Оплата заказа','Z-100546','Клиент → Бизнес «Clean Pro»','₸ 24 000','success','Успешно'],['12.12.2026 13:17','list','Комиссия платформы','Z-100545','Бизнес → Платформа','₸ 2 400','success','Успешно'],['12.12.2026 12:03','home','Выплата бизнесу','П-00421','Платформа → Бизнес «Fix Service»','₸ 1 280 000','confirmed','Выплачено'],['12.12.2026 11:40','arrow-left','Возврат средств','Z-100540','Платформа → Клиент','₸ 18 000','danger','Возвращено'],['11.12.2026 19:26','wallet','Оплата заказа','Z-100539','Клиент → Бизнес «Master Kz»','₸ 32 000','success','Успешно'],['11.12.2026 18:05','list','Комиссия платформы','Z-100538','Бизнес → Платформа','₸ 3 200','success','Успешно'],['11.12.2026 17:22','wallet','Оплата заказа','Z-100537','Клиент → Бизнес «Tech House»','₸ 56 000','success','Успешно'],['11.12.2026 16:10','home','Выплата бизнесу','П-00420','Платформа → Бизнес «Clean Pro»','₸ 960 000','confirmed','Выплачено']];
const a = screen('CT-HS-061 Finance — payments and transactions', { nav: 'Финансы', crumbs: ['Финансы','Платежи и транзакции'] },
  head('Платежи и транзакции','Все финансовые операции платформы: оплаты заказов, комиссии, выплаты и возвраты', btnS('Экспорт (CSV, XLSX)','secondary','send'), btnS('Фильтры','primary','list')),
  utabs(['Все транзакции','Оплаты клиентов','Комиссии платформы','Выплаты бизнесу','Возвраты'],0),
  kpis(kpiH('wallet','Всего транзакций','12 846','↑ +14,2%','successFg'), kpiH('list','Сумма операций','₸ 48 275 900','↑ +12,8%','successFg'), kpiH('arrow-left','Поступления','₸ 42 610 300','↑ +13,4%','successFg','success'), kpiH('send','Списания','₸ 5 665 600','↑ +6,1%','danger','pending')),
  filters(search('Поиск по номеру, заказу, клиенту или бизнесу…'), F({w:200,h:1}), filt('12 ноя 2026 – 12 дек 2026',{w:250})),
  table([['',48],['Дата и время',150],['Тип операции',200],['Заказ',90],['Сторона','fill'],['Сумма',110],['Статус',130],['',24]],
    tx.map(([d,ic,ty,o,side,sum,k,s]) => [check(false), d, H({gap:10}, ibox(ic,28), T(ty,'body/medium')), link(o), side, sum, st(k,s), more()]), { rh: 44, foot: pager('Показано 1–8 из 12 846 транзакций') }));
// CT-HS-067
const dis = [['D-001248','Z-100646','Алиев Руслан','CleanHome','₸ 28 000','Качество услуги','12.12.2026','15.12.2026','confirmed','В работе'],['D-001247','Z-100644','Садыкова Диана','Мастер Асыл','₸ 15 000','Не выполнена услуга','12.12.2026','14.12.2026','confirmed','В работе'],['D-001246','Z-100639','Кусаинов Ерлан','HomeFix','₸ 52 000','Повреждение имущества','11.12.2026','13.12.2026','pending','На рассмотрении'],['D-001245','Z-100637','Омарова Айгерим','Мастер Нурлан','₸ 18 000','Возврат средств','11.12.2026','12.12.2026','danger','Просрочен'],['D-001244','Z-100633','Жанибеков Даурен','ElectroPro','₸ 36 000','Задержка исполнения','10.12.2026','13.12.2026','confirmed','В работе'],['D-001243','Z-100629','Тургунова Алина','CleanHome','₸ 24 000','Качество услуги','10.12.2026','12.12.2026','success','Решён'],['D-001242','Z-100624','Ибраев Тимур','СантехСервис','₸ 48 000','Не завершил работу','09.12.2026','11.12.2026','danger','Отклонён'],['D-001241','Z-100621','Касымова Мадина','Мастер Азамат','₸ 12 000','Другое','09.12.2026','11.12.2026','success','Решён']];
const b = screen('CT-HS-067 Disputes — list', { nav: 'Споры и поддержка', crumbs: ['Споры и поддержка','Споры'] },
  head('Список споров','Управление спорами между клиентами, партнёрами и специалистами', btnS('Экспорт','secondary','send'), btnS('Создать спор','primary','plus')),
  kpis(kpiH('inbox','Всего споров','1 248'), kpiH('list','В работе','186'), kpiH('check','Решено','980',null,null,'success'), kpiH('close','Отклонено','82',null,null,'pending'), kpiH('clock','Просрочено','14',null,null,'pending')),
  filters(search('Поиск: № спора, заказ, клиент, партнёр…'), filt('За всё время',{w:170}), filt('Все статусы',{w:150}), filt('Все типы',{w:150}), filt('Все города',{w:150})),
  table([['',32],['№ спора',72],['Заказ',68],['Клиент','fill'],['Партнёр / Специалист',112],['Сумма',66],['Тип спора',164],['Создан',76],['Срок',74],['Статус',154],['',18]],
    dis.map(([n,o,cl,p,sum,ty,d,due,k,s]) => [check(false), strong(n), link(o), itxt('user',cl), p, sum, T(ty,'body/small'), T(d,'body/small'), T(due,'body/small', s==='Просрочен'?'danger':'ink'), st(k,s), more()]), { rh: 44, foot: pager('Показано 8 из 1 248 споров') }));
// CT-HS-072
const tk = [['S-004892','Не получается оплатить заказ','Алия С.','01','Оплата','danger','Высокий','confirmed','В работе','Мадина К.','12 дек, 15:24'],['S-004891','Мастер не приехал','Ерлан Т.','02','Заказ','danger','Высокий','pending','Ожидает ответа','Бекзат А.','12 дек, 14:10'],['S-004890','Как изменить дату заказа?','Динара М.','03','Бронирование','pending','Средний','confirmed','В работе','Асет Н.','12 дек, 13:56'],['S-004889','Возврат средств','Руслан К.','04','Оплата','pending','Средний','confirmed','В работе','Аяжан Т.','12 дек, 12:47'],['S-004888','Проблема с приложением (Android)','Гульназ Е.','05','Приложение','success','Низкий','neutral','Новый','—','12 дек, 11:20'],['S-004887','Как добавить специалиста в компанию?','ТОО «Алматы Сервис»','06','Бизнес','pending','Средний','confirmed','В работе','Данияр С.','12 дек, 10:18'],['S-004886','Ошибка в стоимости услуги','Айгерим Н.','07','Услуги','success','Низкий','success','Решён','Мадина К.','12 дек, 09:05'],['S-004885','Не приходит SMS-код','Санжар Б.','08','Аккаунт','danger','Высокий','confirmed','В работе','Бекзат А.','11 дек, 18:40']];
const c = screen('CT-HS-072 Support — tickets', { nav: 'Споры и поддержка', crumbs: ['Споры и поддержка','Обращения в поддержку'] },
  head('Обращения в поддержку', null, btnS('Создать обращение','primary','plus')),
  ptabs(['Обращения 248','В работе 62','Ожидают ответа 18','Просроченные 7','Закрытые 1 436'],0),
  filters(search('Поиск по номеру, теме или клиенту…'), filt('Все время',{w:130}), filt('Все категории',{w:160}), filt('Все статусы',{w:140}), filt('Приоритет: Все',{w:150}), filt('Все сотрудники',{w:160})),
  table([['',34],['№ обращения',86],['Тема','fill'],['Клиент',160],['Категория',96],['Приоритет',106],['Статус',156],['Ответственный',84],['Последний ответ',88],['',18]],
    tk.map(([n,th,cl,p,cat,pk,pt,k,s,resp,d]) => [check(false), link(n), T(th,'body/small',  'ink', { w: 'fill' }), two(cl,'+7 700 000 00 '+p), cat, st(pk,pt), st(k,s), T(resp,'body/small'), T(d,'body/small'), more()]), { rh: 50, foot: pager('Показано 1–8 из 248') }));
return await section([['CT-HS-061', a], ['CT-HS-067', b], ['CT-HS-072', c]]);
}

// ==== batch 3, section 32:1492 ====
if (BATCH === 3) {
const st = (k,t) => badge(k,t);
const dates = () => H({ gap: 10 }, seg(['Сегодня','Неделя','Месяц'], 1), filt('21.12 – 27.12.2026', { gap: 8 }));
const av = (i) => avatar(i);
// CT-BE-003
const a = screen('CT-BE-003 Dashboard Beauty', { nav: 'Главная', crumbs: 'Главная', domain: 2 },
  head('Beauty','Записи в салоны: показатели направления', dates()),
  kpis(kpi('calendar','Записи','372','↑ 17%','successFg'), kpi('grid','Салоны','28','26 активных'), kpi('wallet','Средний чек','8 900 ₸','по завершённым'), kpi('clock','Неявки','2,4%','9 из 372 записей')),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 280 }, T('Динамика записей','title/medium'), barChart([[56,67,63,85,110,133,97]], ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'], ['prim:violet/450'], 190)),
    card({ w: 374, h: 280, gap: 0 }, T('Статусы записей','title/medium'), [['success','Завершена','248'],['confirmed','Подтверждена','81'],['pending','Ожидает салон','19'],['neutral','Отменена','15'],['danger','Неявка','9']].map(([k,l,v]) => kv(st(k,l), v, { p: 7 })))),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 240, gap: 8 }, T('Популярные категории','title/medium'), meter('Стрижки и укладки', 0.88, '128', 100, 340), meter('Ногти', 0.72, '104', 100, 340), meter('Барбершоп', 0.42, '61', 100, 340)),
    card({ w: 'fill', h: 240, gap: 0 }, T('Требует внимания','title/medium'), listRow(ibox('star'), 'Отзывы на модерации', 'новые отзывы клиентов', T('5','title/medium')), listRow(ibox('image'), 'Фото на проверке', 'портфолио и услуги', T('12','title/medium')), listRow(ibox('chat'), 'Жалобы', 'открытые', T('1','title/medium')))));
// CT-BE-004
const salons = [['СЛ','Салон «Лаванда-Тест»','ул. Примерная, 12','Алматы','6','14','★ 4,8 (41)','success','Активен'],['БС','Барбершоп «Север-Демо»','пр. Образцовый, 3','Алматы','4','9','★ 4,7 (28)','success','Активен'],['СП','Студия «Пион-Пример»','ул. Тестовая, 45','Астана','3','11','Нет оценок','pending','Подключение'],['NM','Nail-студия «Мята»','мкр. Демо, 8','Алматы','5','7','★ 4,9 (63)','success','Активен'],['ST','SPA «Тихий сад»','ул. Учебная, 2','Шымкент','2','5','★ 4,2 (6)','danger','Ограничен'],['СЯ','Салон «Янтарь-Тест»','пр. Пробный, 71','Астана','7','18','★ 4,6 (33)','success','Активен'],['BД','Brow-бар «Дуга»','ул. Макетная, 5','Алматы','2','4','★ 5,0 (4)','neutral','Выключен']];
const b = screen('CT-BE-004 Salons', { nav: 'Бизнес', crumbs: 'Бизнес', domain: 2 },
  head('Салоны','Партнёры направления Beauty', btnS('Экспорт','secondary','send'), btnS('Подключить салон','primary','plus')),
  filters(search('Название или адрес'), filt('Город: все',{w:120}), filt('Статус: все',{w:125}), filt('Рейтинг: любой',{w:155})),
  table([['Салон','fill'],['Город',120],['Мастера',90],['Услуги',80],['Рейтинг',130],['Статус',150]],
    salons.map(([i,n,ad,city,m,sv,r,k,s]) => [who(i,n,ad), city, m, sv, r, st(k,s)]), { rh: 48, foot: pager('1–7 из 28') }));
// CT-BE-014
const ap = [['BP-10482','Салон «Лаванда-Тест»','Мастер Тестова А.','Женская стрижка +1','28.12, 16:00','11 000 ₸','Не выбрана','pending','Ожидает салон'],['BP-10481','Nail-студия «Мята»','Мастер Образцова В.','Маникюр с покрытием','28.12, 14:30','7 000 ₸','Не выбрана','confirmed','Подтверждена'],['BP-10477','Барбершоп «Север-Демо»','Мастер Примеров Б.','Стрижка + борода','28.12, 11:00','9 500 ₸','Наличные','confirmed','Идёт визит'],['BP-10460','Салон «Янтарь-Тест»','Мастер Учебный Е.','Укладка волос','27.12, 18:00','6 000 ₸','Подтверждена','success','Завершена'],['BP-10455','Brow-бар «Дуга»','Мастер Демидова Д.','Коррекция бровей','27.12, 12:00','3 500 ₸','—','danger','Неявка'],['BP-10449','SPA «Тихий сад»','Любой мастер','Массаж спины','26.12, 15:00','от 10 000 ₸','—','neutral','Отменена'],['BP-10441','Салон «Лаванда-Тест»','Мастер Тестова А.','Окрашивание в тон','26.12, 10:00','от 18 000 ₸','Спорная','success','Завершена']];
const c = screen('CT-BE-014 Appointments', { nav: 'Заказы и записи', crumbs: 'Заказы и записи', domain: 2 },
  head('Записи','Реестр Beauty. Данные клиента не раскрываются', btnS('Экспорт','secondary','send')),
  filters(search('Номер записи или услуга'), filt('Салон: все',{w:120}), filt('Статус: все',{w:125}), filt('21.12 – 28.12',{w:135})),
  table([['Номер',90],['Салон и мастер','fill'],['Услуги',200],['Визит',100],['Сумма',100],['Оплата',120],['Статус',150]],
    ap.map(([no,sl,m,sv,v,sum,pay,k,s]) => [strong(no), two(sl,m), sv, v, sum, pay, st(k,s)]), { rh: 50, foot: pager('1–7 из 372') }));
return await section([['CT-BE-003', a], ['CT-BE-004', b], ['CT-BE-014', c]]);
}

// ==== batch 4, section 32:1493 ====
if (BATCH === 4) {
const st = (k,t) => badge(k,t);
const dates = () => H({ gap: 10 }, seg(['Сегодня','Неделя','Месяц'], 1), filt('21.12 – 27.12.2026', { gap: 8 }));
const legend = (c, t) => H({ gap: 6 }, dot(c), T(t,'body/small','muted'));
// CT-BE-001
const a = screen('CT-BE-001 Dashboard — platform', { nav: 'Главная', crumbs: 'Главная', domain: 0 },
  head('Обзор платформы','Сводные показатели по всем направлениям', dates()),
  kpis(kpi('list','Заказы и записи','807','↑ 12% к прошлой неделе','successFg'), kpi('user','Клиенты','4 218','уникальные за период'), kpi('grid','Партнёры','96','68 компаний · 28 салонов'), kpi('error','Требуют внимания','11','споры, жалобы, модерация')),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 290 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Динамика по направлениям','title/medium'), H({ gap: 16 }, legend('prim:violet/450','Beauty'), legend('primary','Home Services'))), barChart([[67,80,75,102,132,159,116],[120,114,130,139,145,124,82]], ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'], ['prim:violet/450','primary'], 190)),
    card({ w: 374, h: 290, gap: 0 }, T('По направлениям','title/medium'), kv(H({h:24,p:[0,8],r:8,stroke:'outline'}, T('Home Services','label/badge','muted')), two('435 заказов','2 610 000 ₸ оплачено напрямую')), kv(H({h:24,p:[0,8],r:8,fill:'primaryContainer'}, T('Beauty','label/badge','primary')), two('372 записи','3 148 000 ₸ оплачено напрямую')), kv('Комиссия ZANGAR','0 ₸ (0%)'), kv('Отменено','6,1%'), kv('Неявки (Beauty)','2,4%'))),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 240, gap: 0 }, T('Требует внимания','title/medium'), listRow(ibox('chat'), 'Открытые споры', 'Home Services 3 · Beauty 1', T('4','title/medium')), listRow(ibox('star'), 'Отзывы на модерации', 'только Beauty', T('5','title/medium')), listRow(ibox('user'), 'Специалисты на проверке', 'оба направления', T('2','title/medium'))),
    card({ w: 'fill', h: 240, gap: 8 }, T('Топ городов','title/medium'), meter('Алматы', 0.76, '612', 90, 360), meter('Астана', 0.18, '141', 90, 360), meter('Шымкент', 0.07, '54', 90, 360))));
// CT-BE-023
const dtabs = (k) => utabs(['Активация','Города','Компании','Функции','Правила','Уведомления'], k);
const dom = (icon, name, sub, on, rows) => card({ w: 'fill', gap: 4 }, H({ w: 'fill', gap: 10 }, ibox(icon, 32), F({ w: 'fill' }, T(name,'title/medium'), T(sub,'body/small','muted')), sw(on)), rows.map(([k,v]) => kv(k,v)));
const b = screen('CT-BE-023 Domains — activation', { nav: 'Направления', crumbs: 'Направления' },
  head('Направления бизнеса','Home Services и Beauty управляются независимо'), dtabs(0),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    dom('home','Home Services','Услуги на дому', true, [['Окружение','DEV · включено'],['Городов','3'],['Компаний','68'],['Отдельная база данных','home_services'],['Комиссия','0%']]),
    dom('heart','Beauty','Салоны и мастера красоты', false, [['Окружение','DEV · выключено'],['Городов','2 настроено'],['Салонов','28'],['Отдельная база данных','beauty'],['Комиссия','0%']])),
  H({ w: 'fill', gap: 10, p: [10,14], r: 12, fill: 'pendingBg' }, I('error','pendingFg',18), T('Включение Beauty в Production требует отдельного решения владельца. Выключенное направление не видно клиентам.','body/small','pendingFg')));
// CT-BE-026
const flags = [['beauty.catalog','Каталог салонов для клиентов и гостей',true],['beauty.booking','Онлайн-запись',true],['beauty.direct_payment','Отметки о прямой оплате',true],['beauty.reviews','Отзывы после визита',true],['beauty.push','Push-уведомления',false],['beauty.chat','Чат клиента с салоном',false],['beauty.online_payment','Онлайн-оплата (не реализована)',false]];
const c = screen('CT-BE-026 Domains — feature flags', { nav: 'Направления', crumbs: ['Направления','Функции'] },
  head('Направления бизнеса','Функции Beauty в окружении DEV'), dtabs(3),
  card({ w: 'fill', gap: 0 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Feature flags','title/medium'), st('neutral','DEV')), flags.map(([k,d,on]) => bottomLine(H({ w: 'fill', p: [4,0], justify: 'SPACE_BETWEEN' }, F({}, T(k,'label/badge'), T(d,'body/small','muted')), sw(on))))));
// CT-HS-088
const d = screen('CT-HS-088 Analytics — overview', { nav: 'Аналитика', crumbs: ['Аналитика','Общая аналитика'], h: 1000 },
  head('Общая аналитика платформы', null, filt('15 ноя 2026 — 15 дек 2026',{gap:8}), filt('Все города',{w:170})),
  ptabs(['Обзор','Заказы','Пользователи','Бизнес и специалисты','Услуги','География'],0),
  kpis(kpi('user','Пользователи','248 317','↑ +12,4% · Активных: 86 204','successFg'), kpi('calendar','Заказы','37 892','↑ +18,7% · Выполнено: 85,5%','successFg'), kpi('wallet','Выручка платформы','₸ 149 560 000','↑ +21,3% · Комиссия: ₸ 22 434 000','successFg'), kpi('grid','Партнёры и специалисты','12 860','↑ +9,8% · Компаний: 3 217','successFg')),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 280 }, H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Динамика заказов','title/medium'), seg(['Заказы','Выручка'],0)), lineChart([850,1000,950,1180,1180,1330,1180,1330,1150,1300,1340,1550,1620,1450,1480,1380,1620,1780,1580,1620,1500,1650,1900,1650,1780,1700,2100,1950], 700, 170, ['15 ноя','21 ноя','27 ноя','3 дек','9 дек','15 дек'], [0,500,1000,1500,2000,2500])),
    card({ w: 374, h: 280 }, T('Заказы по категориям','title/medium'), H({ w: 'fill', gap: 14 }, donut([[34.6,'prim:violet/450'],[22.1,'primary'],[17.9,'successFg'],[10.8,'pendingFg'],[7.6,'danger'],[7,'outline']], 150, '37 892', 'заказа'), F({ w: 'fill', gap: 8 }, [['prim:violet/450','Бытовой ремонт','34,6%'],['primary','Сантехника','22,1%'],['successFg','Электрика','17,9%'],['pendingFg','Клининг','10,8%'],['danger','Сборка мебели','7,6%'],['outline','Прочие','7,0%']].map(([col,n,v]) => H({ w: 'fill', gap: 6, justify: 'SPACE_BETWEEN' }, legend(col,n), T(v,'body/small'))))))),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill', h: 260, gap: 4 }, T('География заказов','title/medium'), H({ w: 'fill', gap: 16 }, F({ n: 'map placeholder', w: 260, h: 190, r: 12, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 6 }, I('map-pin','muted',28), T('Карта','body/small','muted')), F({ w: 'fill' }, [['Алматы',0.62,'62,4%'],['Астана',0.13,'12,8%'],['Шымкент',0.06,'6,1%'],['Караганда',0.05,'4,9%'],['Другие города',0.14,'13,8%']].map(([n,r,v]) => meter(n,r,v,110,200))))),
    card({ w: 374, h: 260, gap: 4 }, T('Рост ключевых метрик','title/medium'), [['user','Пользователи','+12,4%'],['calendar','Заказы','+18,7%'],['wallet','Выручка','+21,3%'],['grid','Партнёры','+9,8%']].map(([ic,n,v]) => listRow(ibox(ic,28), n, 'к прошлому периоду', T('↑ '+v,'label/badge','successFg'))))));
return await section([['CT-BE-001', a], ['CT-BE-023', b], ['CT-BE-026', c], ['CT-HS-088', d]]);
}

// ==== batch 5, section 32:1493 ====
if (BATCH === 5) {
const st = (k,t) => badge(k,t);
const footBtns = (...b) => H({ w: 'fill', gap: 10, justify: 'MAX' }, b);
// CT-HS-097
const inp = (l, v, sel) => F({ n: 'field', w: 'fill', gap: 4 }, T(l,'body/small','muted'), H({ w: 'fill', h: 36, p: [0,12], r: 8, fill: 'card', stroke: 'outline', justify: 'SPACE_BETWEEN' }, T(v,'body/medium'), sel ? I('chevron-down','muted',16) : null));
const row2 = (...k) => H({ w: 'fill', gap: 12, align: 'MIN' }, k);
const svcRow = (on, n, t, k) => H({ w: 'fill', gap: 12 }, sw(on), F({ w: 'fill' }, T(n,'body/medium')), st(k,t));
const a = screen('CT-HS-097 Geography — city settings', { nav: 'География', crumbs: ['География','Города','Алматы'], h: 960 },
  head('Настройки города: Алматы', null, st('success','Активен'), btnS('Открыть на карте','secondary','map-pin')),
  ptabs(['Основные','Услуги и категории','Зоны обслуживания','Тарифы','Ограничения','Дополнительно'],0),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 'fill' }, T('Общая информация','title/medium'), row2(inp('Название города *','Алматы'), inp('Страна *','Казахстан',true)), row2(inp('Код города','ALA'), inp('Часовой пояс *','(GMT+5) Алматы, Астана',true)), row2(inp('Широта','43.238949'), inp('Долгота','76.889709'), inp('Площадь (км²)','682'))),
    F({ w: 364, gap: 16 }, F({ n: 'photo placeholder', w: 364, h: 130, r: 12, fill: 'skeleton', align: 'CENTER', justify: 'CENTER', gap: 6 }, I('image','muted',28), T('Алматы, Казахстан','body/small','muted')),
      card({ w: 'fill' }, T('Статус и видимость','title/medium'), swRow(true,'Город активен','Доступен для клиентов, бизнеса и специалистов'), swRow(false,'Скрыть в приложениях','Временно не отображается в списках')))),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 430, gap: 8 }, T('Доступность сервисов','title/medium'), T('Выберите, какие сервисы доступны в этом городе','body/small','muted'), svcRow(true,'Услуги для дома (Home Services)','Активно','success'), svcRow(false,'Такси и мобильность','Отключено','neutral'), svcRow(false,'Доставка еды','Отключено','neutral'), svcRow(false,'Покупки и маркетплейс','Отключено','neutral')),
    card({ w: 'fill', gap: 8 }, T('Режим работы и операционные настройки','title/medium'), frow('Рабочие часы платформы','Круглосуточно (24/7)',true,290), frow('Максимальное расстояние заказа','50 км',true,290), frow('Лимит параллельных заказов на специалиста','10',false,290), frow('Валюта и расчёты','KZT (₸) — Казахстанский тенге',true,290))),
  H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Последнее изменение: 15 дек 2026, 14:27 · Иванов А.','body/small','muted'), H({ gap: 10 }, btnS('Отмена','secondary'), btnS('Сохранить изменения','primary','check'))));
// CT-HS-105 (delivery roles in the reference are adapted to Home Services)
const roles = [['shield','Супер-администратор','Полный доступ'],['shield','Администратор','Управление операциями'],['chat','Оператор поддержки','Работа с заказами и клиентами'],['list','Менеджер операций','Управление заказами'],['wallet','Аналитик','Просмотр отчётов']];
const M = [['Клиенты',null,[1,1,1,0,0]],['Просмотр клиентов',1,[1,1,1,1,0]],['Создание и редактирование клиентов',1,[1,1,0,0,0]],['Блокировка / разблокировка клиентов',1,[1,1,0,0,0]],['Компании',null,[1,1,0,0,0]],['Просмотр компаний',1,[1,1,1,1,1]],['Создание и редактирование компаний',1,[1,1,0,0,0]],['Управление тарифами компаний',1,[1,1,0,0,0]],['Специалисты',null,[1,1,0,0,0]],['Просмотр специалистов',1,[1,1,1,0,0]],['Добавление и редактирование специалистов',1,[1,1,0,1,0]],['Назначение на заказы',1,[1,1,0,1,0]]];
const mx = table([['Раздел / Разрешение','fill'],['Супер-админ',92],['Администратор',106],['Оператор',80],['Менеджер',80],['Аналитик',72]],
  M.map(([n,sub,v]) => [sub ? T(n,'body/small') : H({gap:6}, I('chevron-down','primary',14), T(n,'label/badge')), ...v.map((x) => check(!!x))]), { rh: 40, hh: 48 });
const b = screen('CT-HS-105 Administrators — roles and permissions', { nav: 'Администраторы', crumbs: ['Администраторы','Роли и разрешения','Матрица прав доступа'], h: 1000 },
  head('Матрица прав доступа','Настройте, к каким разделам и действиям имеет доступ каждая роль.', btnS('Импорт','secondary'), btnS('Экспорт','secondary','send'), btnS('Добавить роль','primary','plus')),
  utabs(['Роли','Матрица прав','Наборы разрешений'],1),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    card({ w: 296, gap: 4 }, T('Роли (5)','title/medium'), roles.map(([ic,n,d],k) => H({ w: 'fill', gap: 10, p: 10, r: 12, fill: k === 0 ? 'primaryContainer' : null }, ibox(ic,36), F({ w: 'fill' }, T(n,'label/badge'), T(d,'body/small','muted'))))),
    F({ w: 'fill', gap: 10 }, filters(search('Поиск по разрешениям'), filt('Все разделы',{w:200})), mx)),
  H({ w: 'fill', justify: 'SPACE_BETWEEN' }, T('Всего разрешений: 48','body/small','muted'), H({ gap: 10 }, btnS('Сбросить изменения','secondary'), btnS('Сохранить изменения','primary','check'))));
// CT-HS-107
const lab = (l, ctl) => F({ w: 'fill', gap: 4 }, T(l,'body/small','muted'), ctl);
const au = [['14.12.2026 18:42:17','А','Администратор','confirmed','Изменение','Пользователи','Обновлены данные пользователя ID 24567'],['14.12.2026 17:30:05','МА','Мейр Абдрахманов','success','Создание','Администраторы','Создан новый администратор ID 1024'],['14.12.2026 16:11:48','А','Администратор','danger','Удаление','Промокоды','Удалён промокод ZANGAR100'],['14.12.2026 15:27:09','ДН','Диас Нурланов','confirmed','Изменение','Настройки','Изменены параметры уведомлений'],['14.12.2026 14:05:33','А','Администратор','confirmed','Вход в систему','Аутентификация','Успешный вход'],['14.12.2026 12:48:21','СЕ','Салтанат Ермекова','neutral','Просмотр','Заказы','Просмотр заказа Z-100345'],['14.12.2026 11:20:17','А','Администратор','success','Создание','Баннеры','Создан новый баннер «Зимняя акция»'],['14.12.2026 10:03:56','МА','Мейр Абдрахманов','confirmed','Изменение','Роли и права','Изменены права роли «Оператор поддержки»']];
const c = screen('CT-HS-107 Administrators — audit log', { nav: 'Администраторы', crumbs: ['Администраторы','Журнал действий'], h: 960 },
  head('Журнал действий и аудита','Все действия администраторов в системе, включая изменения данных и настроек'),
  kpis(kpiH('shield','Всего событий','12 846'), kpiH('user','Администраторы','18'), kpiH('list','Изменения данных','4 239'), kpiH('wrench','Настройки системы','267')),
  H({ w: 'fill', gap: 8 }, lab('Период', filt('01.12.2026 – 14.12.2026',{w:'fill'})), lab('Пользователь', filt('Все',{w:'fill'})), lab('Действие', filt('Все действия',{w:'fill'})), lab('Ресурс', filt('Все ресурсы',{w:'fill'}))),
  H({ w: 'fill', gap: 8 }, search('Поиск по описанию, пользователю или ID', { w: 460 }), F({ w: 'fill', h: 1 }), btnS('Сбросить','secondary'), btnS('Экспорт','primary','send')),
  table([['Дата и время ↓',150],['Пользователь',180],['Действие',150],['Ресурс',130],['Описание','fill'],['',20]],
    au.map(([d,i,n,k,act,res,desc]) => [T(d,'body/small'), who(i,n), st(k,act), res, T(desc,'body/small'), more()]), { rh: 44, foot: pager('Показано 1–8 из 12 846') }));
// CT-HS-109
const d = screen('CT-HS-109 Settings — system', { nav: 'Настройки', crumbs: ['Настройки','Системные настройки'] },
  head('Системные настройки','Основные конфигурации платформы и административной панели'),
  ptabs(['Общие','Интерфейс','Безопасность','Уведомления','Интеграции','Логи','Резервное копирование'],0),
  H({ w: 'fill', gap: 16, align: 'MIN' },
    F({ w: 'fill', gap: 16 },
      card({ w: 'fill', gap: 8 }, T('Основные параметры','title/medium'), frow('Название платформы *','ZANGAR'), frow('URL административной панели *','https://control.zangar.kz'), frow('Часовой пояс *','(GMT+5) Алматы, Астана',true), frow('Язык по умолчанию','Русский',true)),
      card({ w: 'fill', gap: 10 }, T('Сеанс и доступ','title/medium'), frow('Время жизни сессии','8 часов',true,230), frow('Автоматический выход при бездействии','30 минут',true,230), swRow(true,'Запоминать вход','Сохранять сессию на этом устройстве'), swRow(true,'Многофакторная аутентификация (MFA)','Обязательна для администраторов'))),
    F({ w: 'fill', gap: 16 },
      card({ w: 'fill', gap: 10 }, T('Функциональность панели','title/medium'), swRow(false,'Режим обслуживания','Временно ограничить доступ к панели'), swRow(true,'Показывать аналитику на главной'), swRow(true,'Быстрые действия','Отображать блок быстрых действий'), swRow(true,'Подсказки и обучение','Показывать подсказки новым администраторам')),
      card({ w: 'fill', gap: 8 }, T('Региональные настройки','title/medium'), frow('Формат даты','dd.MM.yyyy (31.12.2026)',true,150), frow('Формат времени','24 часа (14:30)',true,150), frow('Формат чисел','1 234,56',true,150), frow('Валюта','₸ Казахстанский тенге (KZT)',true,150)))),
  footBtns(btnS('Отмена','secondary'), btnS('Сохранить','primary','check')));
// CT-HS-116
const sv = [['grid','API Gateway','48 мс','99,99 %'],['list','Сервис заказов','96 мс','99,98 %'],['user','Сервис специалистов','87 мс','99,99 %'],['home','Сервис бизнеса','103 мс','99,98 %'],['wallet','Сервис платежей','142 мс','99,97 %'],['bell','Сервис уведомлений','118 мс','99,98 %'],['image','Хранение файлов (S3)','76 мс','99,99 %'],['inbox','База данных (PostgreSQL)','27 мс','99,99 %'],['grid','Кэш (Redis)','4 мс','99,99 %'],['lock','Keycloak (Identity)','156 мс','99,98 %'],['search','Поиск (OpenSearch)','93 мс','99,98 %'],['inbox','Объектное хранилище (R2)','120 мс','99,98 %']];
const e = screen('CT-HS-116 Settings — service status', { nav: 'Настройки', crumbs: ['Настройки','Системные сервисы'], h: 960 },
  head('Состояние системных сервисов','Мониторинг работоспособности ключевых компонентов платформы Home Services', H({gap:8,h:36,p:[0,12],r:99,fill:'successBg'}, dot('successFg'), T('Автообновление: 30 сек','label/badge','successFg')), btnS('Обновить','secondary')),
  utabs(['Обзор','Сервисы','Метрики','Инциденты','История проверок'],0),
  kpis(kpiH('check-circle','Работает','12 / 12 сервисов',null,null,'success'), kpiH('clock','Среднее время отклика','112 мс'), kpiH('task-alt','Общий uptime','99,98 %'), kpiH('calendar','Инцидентов сегодня','0')),
  card({ w: 'fill' }, T('Сервисы платформы','title/medium'), table([['Сервис','fill'],['Статус',150],['Время отклика',150],['Uptime (30 дней)',160],['Последняя проверка',180],['Действия',60]],
    sv.map(([ic,n,ms,up]) => [H({gap:12}, I(ic,'prim:violet/450',18), T(n,'body/medium')), st('success','Работает'), ms, up, '14 дек 2026, 19:23', more()]), { rh: 36, hh: 36 })));
return await section([['CT-HS-097', a], ['CT-HS-105', b], ['CT-HS-107', c], ['CT-HS-109', d], ['CT-HS-116', e]]);
}

// ==== batch 6, section 32:1493 ====
if (BATCH === 6) {
const st = (k,t) => badge(k,t);
const block = (title, sub, t) => F({ w: 'fill', gap: 6 }, T(title,'title/medium'), sub ? T(sub,'body/small','muted') : null, t);
const a = screen('CTRL-DB Infrastructure — shard registry (implemented UI, no owner reference)', { nav: 'Инфраструктура БД', crumbs: 'Инфраструктура БД', h: 1100 },
  head('Инфраструктура баз данных','Реестр шардов платформы. Только просмотр. Версия реестра: 7'),
  block('Шарды', null, table([['Шард','fill'],['Домен',300],['Статус',300],['Пул соединений, макс.',220]], [['home-1','home',st('success','Активен'),'5'],['beauty-1','beauty',st('pending','Выводится'),'5']], { rh: 40 })),
  block('Маршруты городов', null, table([['Город','fill'],['Домен',130],['Логический / физический шард',240],['Статус',150],['Версия',90],['Обновлён',160]], [[two('almaty','11111111-2222-3333-8444-555555555555'),'home',two('home-l1','home-1'),st('success','Активен'),'2','28.12.2026 15:15']], { rh: 56 })),
  block('История миграций городов','Показаны последние записи, не более 50.', table([['Город','fill'],['Домен',130],['Откуда → куда',240],['Статус',150],['Начата',160],['Завершена',130]], [['almaty','home','home-l1 → home-l2',st('neutral','Откат'),'27.12.2026 13:00','—']], { rh: 40 })),
  block('Изменения реестра','Показаны последние записи, не более 50.', table([['Время',220],['Объект','fill'],['Операция',220],['Роль базы данных',220]], [['28.12.2026 14:00',two('physical_shard','beauty-1'),'UPDATE','registry_owner']], { rh: 56 })));
return await section([['CTRL-DB', a]]);
}
