// Compose: const PAGE = '00 — Components'; + lib.js + this file.
// ---- build: 04-feedback-navigation ----
if (done('Feedback')) return 'already built';
const fb = S('Feedback');
await CS(fb, 'StatusBadge', { Kind: ['pending','confirmed','success','neutral','declined','danger'] }, 'ZStatusBadge: icon + text, never colour alone.', (c, v) => {
  const [fg, bg, icon, label] = { pending: ['pendingFg','pendingBg','clock','Ожидает'], confirmed: ['confirmedFg','confirmedBg','check-circle','Подтверждён'], success: ['successFg','successBg','task-alt','Выполнен'], neutral: ['neutralFg','neutralBg','remove-circle','Отменён'], declined: ['pendingFg','pendingBg','block','Отклонён'], danger: ['danger','card','error','Ошибка'] }[v.Kind];
  box(c, { d: 'H', gap: 4, p: [4, 12], align: 'CENTER', r: 'pill', fill: bg, stroke: fg }, [I(icon, fg, 16), T(label, 'label/badge', fg)]);
  c.strokes = [{ ...c.strokes[0], opacity: 0.25 }];
}, { w: 900 });
await CS(fb, 'Badge', { Type: ['dot','count'] }, 'Unread indicator.', (c, v) => {
  if (v.Type === 'dot') box(c, { r: 'pill', fill: 'danger', w: 8, h: 8 });
  else box(c, { d: 'H', p: [0, 4], align: 'CENTER', justify: 'CENTER', r: 'pill', fill: 'danger', h: 20 }, [T('3', 'label/badge', 'onDanger', { tp: 'Count' })]);
  if (v.Type === 'count') c.minWidth = 20;
}, { w: 200 });
await CS(fb, 'Avatar', { Size: ['32','48','64'], Content: ['initials','icon'] }, 'Person or company avatar. No real photos in the library.', (c, v) => {
  const s = Number(v.Size);
  box(c, { d: 'H', align: 'CENTER', justify: 'CENTER', r: 'pill', fill: 'primaryContainer', w: s, h: s }, [v.Content === 'icon' ? I('user', 'onPrimaryContainer', s === 32 ? 16 : 24) : T('АТ', s === 32 ? 'label/badge' : s === 48 ? 'body/strong' : 'title/large', 'onPrimaryContainer', { tp: 'Initials' })]);
}, { w: 320 });
await CS(fb, 'Divider', { Orientation: ['horizontal','vertical'] }, 'dividerTheme: 1 px outline.', (c, v) => { const h = v.Orientation === 'horizontal'; box(c, { fill: 'outline', w: h ? 320 : 1, h: h ? 1 : 48 }); }, { w: 400 });
await C(fb, 'Tooltip', 'Short hint on long press / hover.', { p: [8, 12], r: 'sm', fill: 'ink' }, T('Подсказка', 'body/small', 'background', { tp: 'Label' }));
await CS(fb, 'Progress', { Value: ['0','50','100'], State: ['Default','Error'] }, 'Linear progress.', (c, v) => {
  box(c, { d: 'H', w: 240, h: 8, r: 'pill', fill: 'outline' }, [v.Value === '0' ? null : F({ n: 'bar', w: 240 * Number(v.Value) / 100, h: 8, r: 'pill', fill: v.State === 'Error' ? 'danger' : v.Value === '100' ? 'successFg' : 'primary' })]);
}, { w: 840 });
await CS(fb, 'ProgressStepper', { Current: ['1','2','3'] }, 'ZCheckoutStepper: checkout steps.', (c, v) => {
  const cur = Number(v.Current);
  box(c, { d: 'H', gap: 8, w: 343 }, ['Детали','Время','Проверка'].map((label, i) => F({ gap: 4, align: 'CENTER', w: 'fill' }, F({ n: 'dot', d: 'H', align: 'CENTER', justify: 'CENTER', w: 24, h: 24, r: 'pill', fill: i + 1 < cur ? 'primary' : 'card', stroke: i + 1 <= cur ? 'primary' : 'outline', sw: 2 }, i + 1 < cur ? I('check', 'onPrimary', 16) : T(String(i + 1), 'label/badge', i + 1 === cur ? 'primary' : 'muted')), T(label, 'body/small', i + 1 === cur ? 'ink' : 'muted'))));
}, { w: 1120 });
await CS(fb, 'Skeleton', { Shape: ['line','block','circle'] }, 'ZSkeleton: static (no shimmer).', (c, v) => {
  const [w, h, r] = { line: [240, 16, 'sm'], block: [320, 72, 'sm'], circle: [48, 48, 'pill'] }[v.Shape];
  box(c, { fill: 'skeleton', w, h, r });
}, { w: 720 });
await CS(fb, 'Spinner', { Size: ['16','24','48'] }, 'CircularProgressIndicator.', (c, v) => {
  const s = Number(v.Size); box(c, { w: s, h: s });
  for (const [token, end] of [['outline', Math.PI * 2], ['primary', Math.PI * 1.4]]) { const e = figma.createEllipse(); c.appendChild(e); e.layoutPositioning = 'ABSOLUTE'; e.x = 0; e.y = 0; e.resize(s, s); e.fills = paint(token); e.arcData = { startingAngle: 0, endingAngle: end, innerRadius: 0.8 }; }
}, { w: 240 });
const nav = S('Navigation');
await CS(nav, 'AppBar', { Type: ['root','back','back-action'] }, 'AppBarTheme: left-aligned title, no elevation.', (c, v) => {
  box(c, { d: 'H', gap: 8, p: [8, 8], align: 'CENTER', fill: 'background', w: 375, h: 64 }, [v.Type !== 'root' ? N('BackButton') : null, T('Мои заказы', 'title/large', 'ink', { tp: 'Title', w: 'fill' }), v.Type !== 'back' ? N('IconButton', { Style: 'standard', State: 'Default' }) : null]);
}, { w: 1220 });
const tabs4 = [['home','Главная'],['grid','Каталог'],['list','Заказы'],['user','Профиль']];
await CS(nav, 'BottomNavigation', { Selected: ['1','2','3','4'] }, 'NavigationBar theme / ZHomeNavBar. Height component/navigationBar/height (68).', (c, v) => {
  box(c, { d: 'H', p: [8, 0], align: 'CENTER', fill: '$navigationBar/background', stroke: 'outline', w: 375, h: 68 }, tabs4.map(([icon, label], i) => { const on = i + 1 === Number(v.Selected); return F({ n: 'item ' + (i + 1), gap: 4, align: 'CENTER', w: 'fill' }, F({ d: 'H', p: [4, 16], r: 'pill', fill: on ? '$navigationBar/indicator' : null }, I(icon, on ? 'primary' : 'muted', 24)), T(label, 'label/badge', on ? 'primary' : 'muted', { tp: 'Label ' + (i + 1) })); }));
  c.setBoundVariable('height', V('navigationBar/height', 'Component'));
}, { w: 840 });
const item = (on, icon, label, wide) => F({ d: wide ? 'H' : 'VERTICAL', gap: wide ? 12 : 4, p: wide ? [12, 16] : [8, 4], align: 'CENTER', w: 'fill', r: 'md', fill: on ? 'primaryContainer' : null }, I(icon, on ? 'onPrimaryContainer' : 'muted'), T(label, wide ? 'body/strong' : 'label/badge', on ? 'onPrimaryContainer' : 'muted'));
const menu = [['grid','Обзор'],['list','Заказы'],['user','Мастера'],['wallet','Финансы']];
await CS(nav, 'NavigationRail', { Selected: ['1','2','3','4'] }, 'Medium width (600–839).', (c, v) => { box(c, { gap: 8, p: [16, 8], fill: 'card', stroke: 'outline', w: 88, h: 360 }, menu.map(([i, l], k) => item(k + 1 === Number(v.Selected), i, l, false))); }, { w: 520 });
await CS(nav, 'Sidebar', { Selected: ['1','2','3','4'] }, 'Expanded width; ZANGAR Control and Business web.', (c, v) => { box(c, { gap: 4, p: 16, fill: 'card', stroke: 'outline', w: 256, h: 360 }, [T('ZANGAR Control', 'title/medium', 'ink', { tp: 'Title' }), menu.map(([i, l], k) => item(k + 1 === Number(v.Selected), i, l, true))]); }, { w: 1120 });
await CS(nav, 'Tabs', { Selected: ['1','2','3'] }, 'TabBar.', (c, v) => { box(c, { d: 'H', w: 343 }, ['Активные','История','Черновики'].map((l, i) => { const on = i + 1 === Number(v.Selected); return F({ gap: 8, align: 'CENTER', justify: 'MAX', w: 'fill', h: 48 }, T(l, 'body/strong', on ? 'primary' : 'muted', { tp: 'Tab ' + (i + 1) }), F({ w: 'fill', h: on ? 3 : 1, fill: on ? 'primary' : 'outline' })); })); }, { w: 1120 });
await C(nav, 'Breadcrumbs', 'Web (Control) hierarchy.', { d: 'H', gap: 8, align: 'CENTER', minH: 48 }, T('Операции', 'body/medium', 'primary', { tp: 'Level 1' }), I('chevron-right', 'muted', 16), T('Заказы', 'body/medium', 'primary', { tp: 'Level 2' }), I('chevron-right', 'muted', 16), T('Заказ № 0000', 'body/strong', 'ink', { tp: 'Current' }));
await C(nav, 'Drawer', 'Modal side navigation on compact widths.', { gap: 4, p: 16, fill: 'card', fx: 'elevation/2', w: 304, h: 480 }, T('ZANGAR Business', 'title/large', 'ink', { tp: 'Title' }), menu.map(([i, l], k) => item(k === 0, i, l, true)));
const overlays = S('Overlays');
await CS(overlays, 'BottomSheet', { State: ['Default','Loading'] }, 'bottomSheetTheme: top radius sheet (24), handle, title, close, sticky action.', (c, v) => {
  box(c, { gap: 16, p: [12, 16, 24, 16], align: 'CENTER', fill: '$sheet/background', fx: 'elevation/2', w: 375 }, [F({ w: 40, h: 4, r: 'pill', fill: 'outline' }), F({ d: 'H', align: 'CENTER', w: 'fill' }, T('Фильтры', 'title/large', 'ink', { tp: 'Title', w: 'fill' }), N('IconButton', { Style: 'standard', State: 'Default' })),
    v.State === 'Loading' ? [N('Skeleton', { Shape: 'block' }), N('Skeleton', { Shape: 'block' })] : [N('Radio', { Selected: 'true', State: 'Default' }, {}, { w: 'fill' }), N('Radio', { Selected: 'false', State: 'Default' }, {}, { w: 'fill' })],
    N('Button', { Style: 'primary', State: v.State === 'Loading' ? 'Disabled' : 'Default' }, { Label: 'Показать' }, { w: 'fill' })]);
  for (const k of ['topLeftRadius','topRightRadius']) c.setBoundVariable(k, V('sheet/radius', 'Component'));
}, { w: 840 });
await CS(overlays, 'Modal', { Type: ['default','destructive','loading'] }, 'AlertDialog.', (c, v) => {
  const d = v.Type === 'destructive';
  box(c, { gap: 16, p: 24, r: 'lg', fill: 'card', fx: 'elevation/2', w: 320 }, [T(d ? 'Отменить заказ?' : v.Type === 'loading' ? 'Сохраняем…' : 'Подтвердите действие', 'title/medium', 'ink', { w: 'fill' }),
    v.Type === 'loading' ? N('Spinner', { Size: '48' }) : T(d ? 'Это действие нельзя отменить.' : 'Изменения вступят в силу сразу.', 'body/medium', 'muted', { w: 'fill' }),
    v.Type === 'loading' ? null : [N('Button', { Style: d ? 'destructive' : 'primary', State: 'Default' }, { Label: d ? 'Отменить заказ' : 'Подтвердить' }, { w: 'fill' }), N('Button', { Style: 'text', State: 'Default' }, { Label: 'Назад' }, { w: 'fill' })]]);
}, { w: 1120 });
await CS(overlays, 'Pagination', { Page: ['first','middle','last'] }, 'Table pagination (web).', (c, v) => {
  const sel = { first: 0, middle: 1, last: 2 }[v.Page];
  box(c, { d: 'H', gap: 8, align: 'CENTER' }, [N('IconButton', { Style: 'standard', State: v.Page === 'first' ? 'Disabled' : 'Default' }), ['1','2','3'].map((p, i) => F({ d: 'H', align: 'CENTER', justify: 'CENTER', w: 40, h: 40, r: 'sm', fill: i === sel ? 'primary' : null, stroke: i === sel ? null : 'outline' }, T(p, 'body/strong', i === sel ? 'onPrimary' : 'ink'))), N('IconButton', { Style: 'standard', State: v.Page === 'last' ? 'Disabled' : 'Default' })]);
  const icons = c.children.filter((k) => k.type === 'INSTANCE');
  for (const [k, name] of [[icons[0], 'chevron-left'], [icons[1], 'chevron-right']]) { const key = Object.keys(k.componentProperties).find((x) => x.startsWith('Icon#')); k.setProperties({ [key]: ALL().find((a) => a.name === 'Icon/' + name).id }); }
}, { w: 960 });
return await finish(fb, nav, overlays);