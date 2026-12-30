// V2 components, part A (app shell, content). Run: 23-v2-lib.js content + this file, in use_figma.
if (done('V2 Shell')) return 'already built';
const shell = section('V2 Shell');
const iconBtn = (name, o = {}) => F({ n: o.n || 'icon button', w: 48, h: 48, align: 'CENTER', justify: 'CENTER', bp: o.bp }, F({ n: 'bg', w: 40, h: 40, r: 14, fill: 'accentSoft', align: 'CENTER', justify: 'CENTER' }, I(name, 'accent', 20, { sp: o.sp })));
await CS(shell, 'AppBar V2', { Type: ['Brand', 'Page', 'Title'] }, 'Design V2 header. Brand: lockup (swap Brand/Lockup variant), subtitle, notifications. Page: back, title, optional action. Title: root-tab large title.', (c, v) => {
  const base = { d: 'H', gap: 8, p: [8, 12, 8, 16], align: 'CENTER', w: 390, fill: 'page' };
  if (v.Type === 'Brand') { const l = figmaComp('Brand/Lockup', 'App=Client, Surface=Default'); box(c, base, [F({ w: 'fill', gap: 4 }, l, T('Алматы', 'body/small', 'hint', { tp: 'Subtitle' })), iconBtn('bell', { bp: 'Show action', sp: 'Action icon' })]); }
  else if (v.Type === 'Page') box(c, base, [iconBtn('arrow-left', { n: 'back' }), T('Заголовок', 'title/medium', 'ink', { tp: 'Title', w: 'fill' }), iconBtn('more', { bp: 'Show action', sp: 'Action icon' })]);
  else box(c, base, [F({ w: 'fill', gap: 4 }, T('Мои заказы', 'title/large', 'ink', { tp: 'Title', w: 'fill' }), T('Подзаголовок', 'body/small', 'hint', { tp: 'Subtitle', bp: 'Show subtitle', w: 'fill' })), iconBtn('bell', { bp: 'Show action', sp: 'Action icon' })]);
}, { w: 460 });
const nav = await CS(shell, 'NavItem', { Selected: ['false', 'true'] }, 'One bottom navigation destination. Props: Label, Icon, Show badge.', (c, v) => {
  const on = v.Selected === 'true';
  box(c, { gap: 4, align: 'CENTER', justify: 'CENTER', w: 72, h: 56 }, [F({ n: 'indicator', d: 'H', w: 48, h: 30, r: 14, fill: on ? 'accentSoft' : null, align: 'CENTER', justify: 'CENTER' }, I('home', on ? 'accent' : 'hint', 22, { sp: 'Icon' }), F({ n: 'badge', w: 8, h: 8, r: 99, fill: 'badge', abs: [32, 4], bp: 'Show badge', hide: true })), T('Главная', 'body/small', on ? 'accent' : 'hint', { tp: 'Label', align: 'CENTER', w: 'fill' })]);
}, { w: 240 });
const NAV = { Client: [['home', 'Главная'], ['grid', 'Сервисы'], ['clipboard', 'Заказы'], ['user', 'Профиль']], Business: [['home', 'Сегодня'], ['clipboard', 'Заказы'], ['calendar', 'Календарь'], ['team', 'Команда'], ['user', 'Профиль']], Pro: [['home', 'Главная'], ['clipboard', 'Заказы'], ['calendar', 'Календарь'], ['money', 'Доход'], ['user', 'Профиль']], Control: [['home', 'Обзор'], ['clipboard', 'Заказы'], ['eye', 'Проверка'], ['team', 'Клиенты'], ['more', 'Ещё']] };
const navComps = [];
for (const [app, items] of Object.entries(NAV)) items.forEach((_, sel) => {
  const c = figma.createComponent();
  const kids = items.map(([ic, label], k) => { const i = inst(nav, 'Selected=' + (k === sel)); setp(i, { Label: label, Icon: icon(ic).id }); tint(i, k === sel ? 'accent' : 'hint', 'icon'); i.name = 'item ' + (k + 1); SZ.set(i.id, {}); return i; });
  box(c, { d: 'H', p: [8, 4, 12, 4], w: 390, fill: 'card', stroke: 'cardBorder' }, kids); for (const k of kids) k.layoutSizingHorizontal = 'FILL';
  c.strokeBottomWeight = c.strokeLeftWeight = c.strokeRightWeight = 0; c.strokeTopWeight = 1;
  c.name = 'App=' + app + ', Selected=' + (sel + 1); navComps.push(c);
});
combine(shell, 'BottomNavigation V2', navComps, 'Design V2 bottom navigation: Client 4 destinations, Business/Pro/Control 5. Labels and icons are NavItem properties (override for KK/EN).', 1700);
const side = await CS(shell, 'SidebarItem', { Selected: ['false', 'true'] }, 'Control desktop sidebar destination (on the violet gradient).', (c, v) => {
  const on = v.Selected === 'true';
  box(c, { d: 'H', gap: 12, p: [12, 12], align: 'CENTER', w: 208, h: 48, r: 10 }, [I('home', '#ffffff', 20, { sp: 'Icon' }), T('Обзор', 'body/medium', '#ffffff', { tp: 'Label', w: 'fill' })]);
  if (on) c.fills = [{ type: 'SOLID', color: { r: 1, g: 1, b: 1 }, opacity: 0.15 }];
}, { w: 500, fill: '#2f1a72' });
const SIDE = [['home', 'Обзор'], ['clipboard', 'Заказы и записи'], ['eye', 'Проверка'], ['store', 'Филиалы'], ['team', 'Специалисты'], ['grid', 'Услуги и каталог'], ['user', 'Клиенты'], ['money', 'Финансы'], ['chart', 'Аналитика'], ['star', 'Отзывы'], ['chat', 'Поддержка и споры'], ['shield', 'Операторы'], ['flag', 'Флаги'], ['clipboard', 'Аудит'], ['bell', 'Уведомления'], ['settings', 'Настройки'], ['lock', 'Безопасность']];
const items = SIDE.map(([ic, label], k) => { const i = inst(side, 'Selected=' + (k === 0)); setp(i, { Label: label, Icon: icon(ic).id }); tint(i, '#ffffff', 'icon'); i.name = label; return i; });
const sb = await C(shell, 'ControlSidebar V2', 'Control desktop sidebar, 230 px. Select a destination via the nested SidebarItem Selected property; hide items a role cannot see.', { gap: 4, p: [24, 12], w: 232 }, F({ p: [0, 8, 16, 8] }, figmaComp('Brand/Lockup', 'App=Control, Surface=OnBrand')), ...items);
sb.fills = gradient('#2f1a72', '#271853');
await CS(shell, 'WorkspaceSwitcher', { Domain: ['Home', 'Beauty'] }, 'Direction switch «Дом и ремонт / Красота» (Business, Pro, Control). Segments are 48 px high.', (c, v) => {
  const seg = (label, ic, on) => { const s = F({ n: label, d: 'H', gap: 4, h: 48, w: 'fill', r: 12, fill: on ? 'card' : null, align: 'CENTER', justify: 'CENTER' }, I(ic, on ? 'accent' : 'hint', 16), T(label, 'label/badge', on ? 'accent' : 'hint')); return s; };
  box(c, { d: 'H', gap: 4, p: 4, r: 16, fill: 'accentSoft', w: 358 }, [seg('Дом и ремонт', 'wrench', v.Domain === 'Home'), seg('Красота', 'scissors', v.Domain === 'Beauty')]);
}, { w: 800 });
await CS(shell, 'UnderlineTabs', { Count: ['2', '3', '4'], Selected: ['1', '2', '3', '4'] }, 'Content tabs. Rename labels by editing the text layers.', (c, v) => {
  const names = ['Услуги', 'Мастера', 'Отзывы', 'О салоне'].slice(0, +v.Count);
  box(c, { d: 'H', w: 358 }, names.map((n, k) => F({ n: 'tab ' + (k + 1), w: 'fill', h: 48, align: 'CENTER', justify: 'MAX', gap: 8 }, T(n, 'label/badge', k + 1 === +v.Selected ? 'accent' : 'hint'), F({ n: 'indicator', w: 'fill', h: 3, r: 2, fill: k + 1 === +v.Selected ? 'accent' : null }))));
}, { w: 1600, skip: (v) => +v.Selected > +v.Count });
await CS(shell, 'StatusBar', { Platform: ['iOS', 'Android'] }, 'Phone status bar.', (c, v) => {
  box(c, { d: 'H', p: [8, 24], w: 390, h: v.Platform === 'iOS' ? 44 : 32, align: 'CENTER', justify: 'SPACE_BETWEEN', fill: 'page' }, [T('9:41', 'label/badge', 'ink'), T(v.Platform === 'iOS' ? '●●● ▮' : '▾ ▮', 'label/overline', 'ink')]);
}, { w: 840 });

const cont = section('V2 Content');
await CS(cont, 'Pill', { Tone: ['Accent', 'Good', 'Warn', 'Bad', 'Neutral'] }, 'V2 status / tag pill.', (c, v) => {
  const [bg, fg] = { Accent: ['accentSoft', 'accent'], Good: ['s:successBg', 's:successFg'], Warn: ['s:pendingBg', 's:pendingFg'], Bad: ['s:pendingBg', 's:danger'], Neutral: ['s:neutralBg', 's:neutralFg'] }[v.Tone];
  box(c, { d: 'H', gap: 4, p: [4, 8], r: 8, fill: bg, align: 'CENTER' }, [T('Подтверждён', 'label/badge', fg, { tp: 'Label' })]);
}, { w: 700 });
await C(cont, 'SectionHeader', 'Section title with optional link (48 px target).', { d: 'H', gap: 8, w: 358, h: 48, align: 'CENTER' }, T('Популярные услуги', 'title/medium', 'ink', { tp: 'Title', w: 'fill' }), T('Все ›', 'label/badge', 'accent', { tp: 'Link', bp: 'Show link' }));
await CS(cont, 'Row', { Leading: ['Icon', 'Avatar', 'None'] }, 'V2 list item (.item): leading icon tile or avatar, title, subtitle, value, pill, switch, chevron.', (c, v) => {
  const lead = v.Leading === 'Icon' ? F({ n: 'icon tile', w: 44, h: 44, r: 14, fill: 'accentSoft', align: 'CENTER', justify: 'CENTER' }, I('wrench', 'accent', 22, { sp: 'Icon' })) : v.Leading === 'Avatar' ? F({ n: 'avatar', w: 44, h: 44, r: 99, fill: 'accentSoft', align: 'CENTER', justify: 'CENTER' }, T('АС', 'label/badge', 'accent', { tp: 'Initials' })) : null;
  const sw = inst(comp('Switch'), 'On=true, State=Default'); setp(sw, { 'Show label': false }); REF.set(sw.id, { visible: 'Show switch' }); sw.visible = false;
  box(c, { d: 'H', gap: 12, p: [12, 12], align: 'CENTER', w: 358, minH: 64, r: 16, fill: 'card', stroke: 'cardBorder' }, [lead, F({ w: 'fill', gap: 4 }, T('Название', 'body/strong', 'ink', { tp: 'Title', w: 'fill' }), T('Описание строки', 'body/small', 'hint', { tp: 'Subtitle', bp: 'Show subtitle', w: 'fill' })), T('6 000 ₸', 'body/strong', 'accent', { tp: 'Value', bp: 'Show value', hide: true }), sw, I('chevron-right', 'hint', 20, { bp: 'Show chevron' })]);
}, { w: 1200 });
await CS(cont, 'KpiTile', { Tone: ['Card', 'Soft'] }, 'Dashboard metric (.metric). Value must come from the backend; show «—» when absent.', (c, v) => {
  box(c, { gap: 4, p: 12, w: 174, r: 16, fill: v.Tone === 'Soft' ? 'accentSoft' : 'card', stroke: 'cardBorder' }, [I('chart', 'accent', 18, { sp: 'Icon' }), T('12', 'headline/small', 'ink', { tp: 'Value', w: 'fill' }), T('Заказы сегодня', 'body/small', 'hint', { tp: 'Label', w: 'fill' }), T('+2 ко вчера', 'label/overline', 's:successFg', { tp: 'Trend', bp: 'Show trend', hide: true })]);
}, { w: 440 });
await CS(cont, 'QuickTile', { Selected: ['false', 'true'] }, 'Category / quick action tile (.quick).', (c, v) => {
  box(c, { gap: 8, p: [12, 4], w: 112, h: 84, r: 16, fill: 'accentSoft', align: 'CENTER', justify: 'CENTER', stroke: v.Selected === 'true' ? 'accent' : null, sw: 2 }, [I('wrench', 'accent', 24, { sp: 'Icon' }), T('Сантехника', 'body/small', 'ink', { tp: 'Label', align: 'CENTER', w: 'fill' })]);
}, { w: 320 });
await CS(cont, 'Hero', { Kind: ['Primary', 'Beauty', 'Online'] }, 'Gradient banner (.hero). Primary = client banner gradient variables; Beauty and Online gradients are Design V2 literals (no tokens).', (c, v) => {
  const btn = F({ n: 'button', d: 'H', h: 48, p: [0, 16], r: 12, align: 'CENTER', bp: 'Show button' }, T('Подобрать →', 'label/badge', '#362478', { tp: 'Button label' })); btn.fills = solid('#ffffff');
  box(c, { d: 'H', gap: 12, p: 16, w: 358, r: 20, align: 'CENTER' }, [F({ w: 'fill', gap: 8 }, T('Нужно сегодня?', 'title/medium', '#ffffff', { tp: 'Title', w: 'fill' }), T('Свободные мастера с выездом', 'body/small', '#f0eaff', { tp: 'Subtitle', w: 'fill' }), btn), I('wrench', '#ffffff', 48, { sp: 'Icon', bp: 'Show icon' })]);
  c.fills = v.Kind === 'Primary' ? gradient('client/color/bannerStart', 'client/color/bannerMiddle', 'client/color/bannerEnd') : v.Kind === 'Beauty' ? gradient('#6e2e60', '#9b4e82', '#bc749b') : gradient('#115b46', '#19865e', '#38a47f');
}, { w: 1220 });
const ph = await C(cont, 'Image/Placeholder', 'Neutral image slot. Swap for Mockup photo/* (mock-up only) or a backend image.', { w: 171, h: 104, r: 12, fill: 'accentSoft', align: 'CENTER', justify: 'CENTER' }, I('image', 'hint', 28));
const photoSlot = (w, h, main = ph) => { const i = main.createInstance(); i.name = 'image'; i.resize(w, h); REF.set(i.id, { mainComponent: 'Image' }); return i; };
await C(cont, 'ServiceTile V2', 'Two-column service card. Image is swappable; price and rating only from backend data.', { w: 171, r: 16, fill: 'card', stroke: 'cardBorder', clip: true }, photoSlot(171, 104), F({ w: 'fill', p: 12, gap: 8 }, inst(comp('Pill'), 'Tone=Good'), T('Установка смесителя', 'label/badge', 'ink', { tp: 'Title', w: 'fill' }), F({ d: 'H', w: 'fill', justify: 'SPACE_BETWEEN', align: 'CENTER' }, T('★ 4,9', 'body/small', 'ink', { tp: 'Rating', bp: 'Show rating' }), T('6 000 ₸', 'label/badge', 'accent', { tp: 'Price' }))));
await C(cont, 'VenueCard V2', 'Salon / company card with wide image and free time slots.', { w: 358, r: 16, fill: 'card', stroke: 'cardBorder', clip: true }, photoSlot(358, 120), F({ w: 'fill', p: 12, gap: 8 }, F({ d: 'H', w: 'fill', gap: 8, align: 'CENTER' }, T('Студия «Aura Beauty»', 'body/strong', 'ink', { tp: 'Title', w: 'fill' }), T('★ 4,9', 'body/small', 'ink', { tp: 'Rating', bp: 'Show rating' })), T('Медеуский район · от 5 000 ₸', 'body/small', 'hint', { tp: 'Meta', w: 'fill' }), F({ d: 'H', gap: 8, bp: 'Show slots' }, ...['16:00', '17:30', '19:00'].map((t) => F({ d: 'H', h: 48, p: [0, 16], r: 12, fill: 'accentSoft', align: 'CENTER' }, T(t, 'label/badge', 'accent'))))));
await C(cont, 'OrderCard V2', 'Order / booking card: status pill (nested Pill), title, meta, price, optional actions.', { gap: 8, p: 12, w: 358, r: 16, fill: 'card', stroke: 'cardBorder' }, F({ d: 'H', w: 'fill', justify: 'SPACE_BETWEEN', align: 'CENTER' }, T('Заказ № 0000', 'body/small', 'hint', { tp: 'Number' }), inst(comp('Pill'), 'Tone=Accent')), T('Замена смесителя', 'body/strong', 'ink', { tp: 'Title', w: 'fill' }), T('Сегодня, 14:00 · ул. Примерная, 1', 'body/small', 'hint', { tp: 'Meta', w: 'fill' }), T('6 000 ₸', 'title/medium', 'accent', { tp: 'Price', bp: 'Show price' }), F({ n: 'actions', d: 'H', gap: 8, w: 'fill', bp: 'Show actions' }, button('Отклонить', 'secondary'), button('Принять', 'primary')));
await C(cont, 'Note', 'Informational note (.note).', { d: 'H', gap: 8, p: 12, w: 358, r: 12, fill: 'accentSoft' }, I('info', 'accent', 18, { sp: 'Icon' }), T('Оплата после работы · 0% комиссии', 'body/small', 'ink', { tp: 'Text', w: 'fill' }));
await C(cont, 'SearchBar V2', 'Search with optional filter button.', { d: 'H', gap: 8, w: 358, align: 'CENTER' }, F({ n: 'field', d: 'H', gap: 8, p: [0, 12], w: 'fill', h: 48, r: 14, fill: 'card', stroke: 'cardBorder', align: 'CENTER' }, I('search', 'hint', 20), T('Услуга, мастер или салон…', 'body/medium', 'hint', { tp: 'Placeholder', w: 'fill' })), iconBtn('filter', { bp: 'Show filter' }));
return finish(shell, cont);
