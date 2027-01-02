// Compose: const PAGE = '00 — Components'; + lib.js + this file.
// ---- build: 05-data-scheduling ----
if (done('Data display')) return 'already built';
// Fix: the sheet close button must show a close icon; second radio gets its own label.
for (const sheet of ALL().find((a) => a.name === 'BottomSheet').children) {
  for (const b of sheet.findAll((n) => n.type === 'INSTANCE' && n.name === 'IconButton')) b.setProperties({ [Object.keys(b.componentProperties).find((x) => x.startsWith('Icon#'))]: ALL().find((a) => a.name === 'Icon/close').id });
  const radios = sheet.findAll((n) => n.type === 'INSTANCE' && n.name === 'Radio');
  if (radios[1]) radios[1].setProperties({ [Object.keys(radios[1].componentProperties).find((x) => x.startsWith('Label#'))]: 'Выбрать время' });
}
const card = (extra = {}) => ({ gap: 8, p: '16', r: 'md', fill: '$card/background', stroke: '$card/border', ...extra, p: 16 });
const data = S('Data display');
await CS(data, 'Card', { State: ['Default','Pressed','Selected','Loading'] }, 'ZCard: bordered card, no heavy shadow.', (c, v) => {
  box(c, card({ w: 343, stroke: v.State === 'Selected' ? 'primary' : '$card/border', sw: v.State === 'Selected' ? 2 : 1 }), v.State === 'Loading' ? [N('Skeleton', { Shape: 'line' }), N('Skeleton', { Shape: 'block' })] : [T('Заголовок карточки', 'title/medium', 'ink', { tp: 'Title', w: 'fill' }), T('Содержимое карточки: краткое описание.', 'body/medium', 'muted', { tp: 'Body', w: 'fill' })]);
  if (v.State === 'Pressed') layer(c, 'ink', 0.08);
});
await CS(data, 'ListItem', { State: ['Default','Pressed','Selected','Disabled'] }, 'ListTile with leading icon and chevron.', (c, v) => {
  const off = v.State === 'Disabled';
  box(c, { d: 'H', gap: 16, p: [12, 16], align: 'CENTER', fill: v.State === 'Selected' ? 'primaryContainer' : 'card', w: 343, minH: 64 }, [I('user', off ? 'muted' : 'primary', 24, { sp: 'Icon', bp: 'Show icon' }), F({ gap: 0, w: 'fill' }, T('Личные данные', 'body/strong', off ? 'muted' : 'ink', { tp: 'Title', w: 'fill' }), T('Имя и телефон', 'body/small', 'muted', { tp: 'Subtitle', bp: 'Show subtitle', w: 'fill' })), I('chevron-right', 'muted', 20, { bp: 'Show chevron' })]);
  if (v.State === 'Pressed') layer(c, 'ink', 0.08);
});
await CS(data, 'TableRow', { Type: ['header','row','selected'] }, 'Row of DataTable.', (c, v) => {
  const h = v.Type === 'header';
  box(c, { d: 'H', gap: 16, p: [12, 16], align: 'CENTER', w: 640, minH: 48, fill: h ? 'neutralBg' : v.Type === 'selected' ? 'primaryContainer' : 'card' }, [['Номер','0001',80],['Услуга','Замена смесителя','fill'],['Мастер','Мастер А.',140],['Сумма','0 000 ₸',100]].map(([head, val, w], i) => T(h ? head : val, h ? 'label/overline' : 'body/medium', h ? 'muted' : 'ink', { tp: (h ? 'Head ' : 'Cell ') + (i + 1), w })));
}, { w: 2040 });
await CS(data, 'DataTable', { State: ['Default','Loading','Empty','Error'] }, 'Web/Control table composed of TableRow.', (c, v) => {
  const msg = (icon, color, text) => F({ gap: 8, p: 32, align: 'CENTER', w: 'fill' }, I(icon, color, 32), T(text, 'body/medium', 'muted'));
  box(c, { r: 'md', fill: 'card', stroke: 'outline', w: 640 }, [N('TableRow', { Type: 'header' }), v.State === 'Default' ? [N('TableRow', { Type: 'row' }), N('Divider'), N('TableRow', { Type: 'selected' }), N('Divider'), N('TableRow', { Type: 'row' })] : v.State === 'Loading' ? F({ gap: 12, p: 16, w: 'fill' }, N('Skeleton', {}, {}, { w: 'fill' }), N('Skeleton', {}, {}, { w: 'fill' }), N('Skeleton', {}, {}, { w: 'fill' })) : v.State === 'Empty' ? msg('inbox', 'muted', 'Записей нет') : msg('error', 'danger', 'Не удалось загрузить таблицу')]);
}, { w: 1360 });
await CS(data, 'StatusIndicator', { Status: ['online','busy','offline','error'] }, 'Presence / service status dot with label.', (c, v) => {
  const [color, label] = { online: ['successFg','На связи'], busy: ['pendingFg','Занят'], offline: ['neutralFg','Не в сети'], error: ['danger','Сбой'] }[v.Status];
  box(c, { d: 'H', gap: 8, align: 'CENTER' }, [F({ w: 10, h: 10, r: 'pill', fill: color }), T(label, 'body/medium')]);
}, { w: 600 });
await CS(data, 'Chart', { Type: ['bar','progress'] }, 'Simple chart. Values are fictional.', (c, v) => {
  const days = ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'];
  box(c, card({ w: 343 }), [T('Заказы за неделю (пример)', 'body/strong', 'ink', { tp: 'Title' }), v.Type === 'bar' ? F({ d: 'H', gap: 8, align: 'MAX', w: 'fill' }, [40,64,32,80,96,56,24].map((h, i) => F({ gap: 4, align: 'CENTER', w: 'fill' }, F({ w: 'fill', h, r: 'sm', fill: i === 4 ? 'primary' : 'primaryContainer' }), T(days[i], 'body/small', 'muted')))) : [['Выполнены', 220],['В работе', 120],['Отменены', 40]].map(([l, w]) => F({ gap: 4 }, T(l, 'body/small', 'muted'), F({ w, h: 12, r: 'pill', fill: 'primary' })))]);
}, { w: 760 });
await CS(data, 'StatCard', { Trend: ['up','down','loading'] }, 'KPI tile.', (c, v) => {
  box(c, card({ w: 164, gap: 4 }), v.Trend === 'loading' ? [N('Skeleton', {}, {}, { w: 'fill' }), N('Skeleton', { Shape: 'block' }, {}, { w: 'fill' })] : [T('Заказы', 'body/small', 'muted', { tp: 'Label' }), T('128', 'headline/medium', 'ink', { tp: 'Value' }), T(v.Trend === 'up' ? '↑ 12% за неделю' : '↓ 8% за неделю', 'body/small', v.Trend === 'up' ? 'successFg' : 'danger')]);
}, { w: 600 });
const sched = S('Scheduling');
await CS(sched, 'TimeSlot', { State: ['Default','Selected','Busy','Focused'] }, 'Time-slot chip.', (c, v) => {
  box(c, { d: 'H', align: 'CENTER', justify: 'CENTER', r: 'sm', fill: v.State === 'Selected' ? 'primary' : v.State === 'Busy' ? 'neutralBg' : 'card', stroke: v.State === 'Focused' ? 'primary' : 'outline', sw: v.State === 'Focused' ? 2 : 1, w: 80, h: 48 }, [T('10:00', 'body/strong', v.State === 'Selected' ? 'onPrimary' : v.State === 'Busy' ? 'muted' : 'ink', { tp: 'Time' })]);
  if (v.State === 'Busy') c.findOne((n) => n.type === 'TEXT').textDecoration = 'STRIKETHROUGH';
}, { w: 480 });
await CS(sched, 'DayCell', { State: ['Default','Selected','Today','Disabled'] }, 'Calendar day.', (c, v) => {
  box(c, { d: 'H', align: 'CENTER', justify: 'CENTER', r: 'pill', fill: v.State === 'Selected' ? 'primary' : null, stroke: v.State === 'Today' ? 'primary' : null, w: 40, h: 40 }, [T('15', 'body/medium', v.State === 'Selected' ? 'onPrimary' : v.State === 'Disabled' ? 'muted' : 'ink', { tp: 'Day' })]);
}, { w: 320 });
const month = (selected) => {
  const cells = ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'].map((d) => F({ align: 'CENTER', w: 40 }, T(d, 'body/small', 'muted')));
  for (let d = 1; d <= 28; d++) cells.push(N('DayCell', { State: d === selected ? 'Selected' : d === 3 ? 'Today' : d < 3 ? 'Disabled' : 'Default' }, { Day: String(d) }));
  const g = F({ d: 'H', gap: 4, w: 304 }); g.layoutWrap = 'WRAP'; g.counterAxisSpacing = 4; for (const x of cells) g.appendChild(x); return g;
};
await C(sched, 'Calendar', 'Month view (sample month).', card({ w: 336 }), F({ d: 'H', align: 'CENTER', w: 'fill' }, I('chevron-left'), T('Месяц', 'title/medium', 'ink', { tp: 'Month', w: 'fill', align: 'CENTER' }), I('chevron-right')), month(0));
await CS(sched, 'DatePicker', { State: ['Default','Selected'] }, 'showDatePicker dialog.', (c, v) => {
  box(c, { gap: 12, p: 16, r: 'lg', fill: 'card', fx: 'elevation/2', w: 336 }, [T('Выберите дату', 'title/medium'), month(v.State === 'Selected' ? 15 : 0), N('Button', { Style: 'primary', State: v.State === 'Selected' ? 'Default' : 'Disabled' }, { Label: 'Выбрать' }, { w: 'fill' })]);
}, { w: 760 });
await CS(sched, 'TimePicker', { State: ['Default','Loading','Empty'] }, 'Grid of TimeSlot.', (c, v) => {
  box(c, { gap: 8, w: 343 }, v.State === 'Loading' ? [N('Skeleton', { Shape: 'block' }), N('Skeleton', { Shape: 'block' })] : v.State === 'Empty' ? [T('На этот день нет свободного времени', 'body/medium', 'muted', { w: 'fill' })] : [[['09:00','Default'],['10:00','Selected'],['11:00','Busy'],['12:00','Default']], [['13:00','Default'],['14:00','Default'],['15:00','Busy'],['16:00','Default']]].map((r) => F({ d: 'H', gap: 8 }, r.map(([t, s]) => N('TimeSlot', { State: s }, { Time: t })))));
}, { w: 1140 });
await C(sched, 'ScheduleGrid', 'Master schedule: hours by day (Pro / Business).', card({ w: 560, gap: 4 }), ['', 'Пн 1','Вт 2','Ср 3'].length ? [['','Пн','Вт','Ср'], ['09:00','busy','','free'], ['11:00','','busy',''], ['13:00','free','busy','busy']].map((r, i) => F({ d: 'H', gap: 4, w: 'fill', align: 'CENTER' }, r.map((x, j) => i === 0 || j === 0 ? F({ d: 'H', w: j === 0 ? 56 : 'fill', p: [8, 4] }, T(x || ' ', 'body/small', 'muted')) : F({ d: 'H', w: 'fill', h: 48, p: 8, r: 'sm', fill: x === 'busy' ? 'confirmedBg' : x === 'free' ? 'successBg' : 'neutralBg' }, T(x === 'busy' ? 'Заказ' : x === 'free' ? 'Свободно' : ' ', 'body/small', x === 'busy' ? 'confirmedFg' : 'successFg'))))) : []);
await CS(sched, 'TimelineStep', { State: ['done','current','upcoming','failed'] }, 'One step of Timeline.', (c, v) => {
  const [fill, icon, ic] = { done: ['primary','check','onPrimary'], current: ['primaryContainer','clock','onPrimaryContainer'], upcoming: ['neutralBg',null,'neutralFg'], failed: ['danger','close','onDanger'] }[v.State];
  box(c, { d: 'H', gap: 12, p: [8, 0], w: 320 }, [F({ d: 'H', align: 'CENTER', justify: 'CENTER', w: 24, h: 24, r: 'pill', fill }, icon ? I(icon, ic, 16) : null), F({ gap: 0, w: 'fill' }, T('Заявка отправлена', v.State === 'upcoming' ? 'body/medium' : 'body/strong', v.State === 'upcoming' ? 'muted' : 'ink', { tp: 'Title', w: 'fill' }), T('12:00', 'body/small', 'muted', { tp: 'Time', bp: 'Show time' }))]);
}, { w: 1420 });
await C(sched, 'Timeline', 'Vertical steps, composed of TimelineStep.', { gap: 0 }, N('TimelineStep', { State: 'done' }, { Title: 'Заявка отправлена', Time: '12:00' }), N('TimelineStep', { State: 'current' }, { Title: 'Подбираем мастера', Time: '12:05' }), N('TimelineStep', { State: 'upcoming' }, { Title: 'Мастер в пути', 'Show time': false }));
return await finish(data, sched);