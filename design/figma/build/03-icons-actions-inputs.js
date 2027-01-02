// Compose: const PAGE = '00 — Components'; + lib.js + this file.
// ---- build: 03-icons-actions-inputs ----
if (done('Icons')) return 'already built';
const icons = S('Icons');
const P = {
  check: 'M5 12l5 5L19 7', 'check-circle': 'M12 3a9 9 0 100 18 9 9 0 000-18zM8 12l3 3 5-6', 'task-alt': 'M21 12a9 9 0 11-5-8M8 11l4 4 9-10', clock: 'M12 3a9 9 0 100 18 9 9 0 000-18zM12 7v5l4 2',
  'remove-circle': 'M12 3a9 9 0 100 18 9 9 0 000-18zM8 12h8', block: 'M12 3a9 9 0 100 18 9 9 0 000-18zM6 6l12 12', error: 'M12 3a9 9 0 100 18 9 9 0 000-18zM12 7v6M12 16v1', info: 'M12 3a9 9 0 100 18 9 9 0 000-18zM12 11v6M12 7v1',
  close: 'M6 6l12 12M18 6L6 18', 'chevron-right': 'M9 5l7 7-7 7', 'chevron-left': 'M15 5l-7 7 7 7', 'chevron-down': 'M5 9l7 7 7-7', 'arrow-left': 'M20 12H4M10 6l-6 6 6 6',
  search: 'M11 4a7 7 0 100 14 7 7 0 000-14zM16 16l5 5', plus: 'M12 5v14M5 12h14', minus: 'M5 12h14', more: 'M5 12h1M12 12h1M18 12h1', menu: 'M4 7h16M4 12h16M4 17h16',
  home: 'M4 11l8-7 8 7v9h-5v-6H9v6H4z', grid: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z', list: 'M7 4h10v16H7zM10 9h4M10 13h4', user: 'M12 4a4 4 0 100 8 4 4 0 000-8zM4 21c1-5 15-5 16 0',
  bell: 'M6 17v-6a6 6 0 0112 0v6l2 2H4zM10 21h4', 'map-pin': 'M12 21s-7-6-7-11a7 7 0 0114 0c0 5-7 11-7 11zM12 8a2 2 0 100 4 2 2 0 000-4z', star: 'M12 3l2.7 5.8 6.3.8-4.6 4.3 1.2 6.1L12 17l-5.6 3 1.2-6.1L3 9.6l6.3-.8z',
  heart: 'M12 20s-8-5-8-11a4.5 4.5 0 018-2.5A4.5 4.5 0 0120 9c0 6-8 11-8 11z', phone: 'M5 4h4l2 5-3 2c2 3 3 4 6 6l2-3 4 2v4C11 21 3 12 5 4z', calendar: 'M4 6h16v15H4zM4 10h16M8 3v5M16 3v5',
  camera: 'M4 8h4l2-3h4l2 3h4v11H4zM12 10a3.5 3.5 0 100 7 3.5 3.5 0 000-7z', send: 'M4 4l17 8-17 8 3-8zM7 12h14', 'wifi-off': 'M3 3l18 18M5 10c2-2 4-3 7-3M9 14c2-1 4-1 6 0M16 8c1 .5 2 1 3 2M12 18v1',
  lock: 'M6 11h12v10H6zM8 11V8a4 4 0 018 0v3', wrench: 'M15 4a5 5 0 00-5 7l-7 7 3 3 7-7a5 5 0 007-6l-3 3-3-3 3-3z', inbox: 'M4 13l3-9h10l3 9v7H4zM4 13h5l1 3h4l1-3h5', shield: 'M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6zM8 12l3 3 5-6',
  chat: 'M4 5h16v12H9l-5 4z', wallet: 'M4 7h16v13H4zM4 7l12-3v3M15 13h2', image: 'M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4',
};
const grid = F({ n: 'Icon set', d: 'H', gap: 16, p: 16, w: 560 }); grid.layoutWrap = 'WRAP'; grid.counterAxisSpacing = 16; icons.appendChild(grid);
for (const [name, d] of Object.entries(P)) {
  const f = figma.createNodeFromSvg('<svg width="24" height="24" viewBox="0 0 24 24" fill="none"><path d="' + d + '" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>');
  const c = figma.createComponent(); c.resize(24, 24); c.name = 'Icon/' + name; c.fills = [];
  for (const k of [...f.children]) { const x = k.x, y = k.y; c.appendChild(k); k.x = x; k.y = y; k.strokes = paint('ink'); k.constraints = { horizontal: 'SCALE', vertical: 'SCALE' }; }
  f.remove(); grid.appendChild(c);
}
const act = S('Actions');
await CS(act, 'Button', { Style: ['primary','secondary','text','destructive'], State: ['Default','Hover','Pressed','Focused','Disabled','Loading'] }, 'FilledButton / OutlinedButton / TextButton from zangar_design theme.dart. Height component/button/height, radius md.', (c, v) => {
  const off = v.State === 'Disabled';
  const bg = { primary: '$button/primary/background', destructive: '$button/destructive/background' }[v.Style];
  const fg = off ? 'neutralFg' : { primary: '$button/primary/foreground', secondary: '$button/secondary/foreground', text: '$button/text/foreground', destructive: '$button/destructive/foreground' }[v.Style];
  box(c, { d: 'H', gap: 8, p: [12, 24], align: 'CENTER', justify: 'CENTER', r: 'md', fill: off && v.Style !== 'text' ? 'neutralBg' : bg, stroke: v.State === 'Focused' ? 'ink' : v.Style === 'secondary' ? '$button/secondary/border' : null, sw: v.State === 'Focused' ? 2 : 1, w: 240 },
    [v.State === 'Loading' ? I('clock', fg, 20, { bp: 'Loading icon' }) : I('plus', fg, 20, { bp: 'Show icon', sp: 'Icon', hide: true }), T(v.State === 'Loading' ? 'Отправка…' : 'Продолжить', 'label/large', fg, v.State === 'Loading' ? {} : { tp: 'Label' })]);
  c.setBoundVariable('minHeight', V('button/height', 'Component'));
  if (v.State === 'Hover') layer(c, 'ink', 0.08);
  if (v.State === 'Pressed') layer(c, 'ink', 0.16);
});
await CS(act, 'IconButton', { Style: ['standard','filled','tonal'], State: ['Default','Hover','Pressed','Focused','Disabled'] }, '48×48 touch target (size/minTarget).', (c, v) => {
  const off = v.State === 'Disabled';
  const [bg, fg] = { standard: [null, 'ink'], filled: ['primary', 'onPrimary'], tonal: ['primaryContainer', 'onPrimaryContainer'] }[v.Style];
  box(c, { d: 'H', align: 'CENTER', justify: 'CENTER', r: 'pill', fill: off && bg ? 'neutralBg' : bg, stroke: v.State === 'Focused' ? 'ink' : null, sw: 2, w: 48, h: 48 }, [I('bell', off ? 'neutralFg' : fg, 24, { sp: 'Icon' })]);
  if (v.State === 'Hover') layer(c, 'ink', 0.08);
  if (v.State === 'Pressed') layer(c, 'ink', 0.16);
}, { w: 440 });
await CS(act, 'BackButton', { State: ['Default','Pressed','Focused'] }, 'Back navigation, as in ZCheckoutHeader / ZServiceDetailsHeader.', (c, v) => {
  box(c, { d: 'H', align: 'CENTER', justify: 'CENTER', r: 'pill', fill: v.State === 'Pressed' ? 'neutralBg' : null, stroke: v.State === 'Focused' ? 'primary' : null, sw: 2, w: 48, h: 48 }, [I('arrow-left')]);
}, { w: 264 });
await CS(act, 'Chip', { Selected: ['false','true'], State: ['Default','Hover','Focused','Disabled'] }, 'ChoiceChip / FilterChip.', (c, v) => {
  const sel = v.Selected === 'true', off = v.State === 'Disabled';
  const fg = off ? 'neutralFg' : sel ? 'onPrimaryContainer' : 'ink';
  box(c, { d: 'H', gap: 8, p: [8, 16], align: 'CENTER', r: 'pill', fill: off ? 'neutralBg' : sel ? 'primaryContainer' : 'card', stroke: v.State === 'Focused' || sel ? 'primary' : 'outline', sw: v.State === 'Focused' ? 2 : 1, minH: 40 }, [sel ? I('check', fg, 16) : null, T('Сантехника', 'label/badge', fg, { tp: 'Label' })]);
  if (v.State === 'Hover') layer(c, 'ink', 0.08);
}, { w: 660 });
const inp = S('Inputs');
const fieldFrame = (state, kids, h = 52) => F({ n: 'field', d: 'H', gap: 8, p: [12, 16], align: 'CENTER', r: 'md', w: 'fill', minH: h,
  fill: state === 'Disabled' || state === 'Read-only' ? 'neutralBg' : '$input/background',
  stroke: state === 'Focused' || state === 'Open' ? '$input/focusBorder' : state === 'Error' ? '$input/errorBorder' : state === 'Success' ? 'successFg' : state === 'Hover' ? 'muted' : '$input/border',
  sw: ['Focused','Open','Error'].includes(state) ? 2 : 1 }, ...kids);
const helper = (state, ok, bad) => F({ d: 'H', gap: 4, align: 'CENTER', w: 'fill', bp: 'Show helper' }, state === 'Error' ? I('error', 'danger', 16) : state === 'Success' ? I('check-circle', 'successFg', 16) : null,
  T(state === 'Error' ? bad : ok, 'body/small', state === 'Error' ? 'danger' : state === 'Success' ? 'successFg' : 'muted', { w: 'fill' }));
await CS(inp, 'TextField', { State: ['Default','Hover','Focused','Filled','Disabled','Read-only','Error','Success'] }, 'TextFormField with InputDecorationTheme.', (c, v) => {
  const empty = ['Default','Hover','Focused'].includes(v.State);
  box(c, { gap: 4, w: 343 }, [T('Адрес', 'body/small', 'muted', { tp: 'Label' }), fieldFrame(v.State, [T(empty ? 'Улица, дом, квартира' : 'ул. Примерная, 1', 'body/large', empty || v.State === 'Disabled' ? '$input/placeholder' : 'ink', { w: 'fill', n: 'value' })]), helper(v.State, 'Пример: ул. Примерная, 1', 'Укажите номер дома')]);
});
await CS(inp, 'SearchField', { State: ['Default','Focused','Filled','Disabled'] }, 'Search input; mirrors ZHomeSearchBar.', (c, v) => {
  box(c, { w: 343 }, [fieldFrame(v.State, [I('search', 'muted', 20), T(v.State === 'Filled' ? 'смеситель' : 'Найти услугу', 'body/large', v.State === 'Filled' ? 'ink' : '$input/placeholder', { w: 'fill', n: 'value' }), v.State === 'Filled' ? I('close', 'muted', 20) : null])]);
});
await CS(inp, 'PhoneInput', { State: ['Default','Focused','Filled','Error','Disabled'] }, 'Kazakhstan phone number for consumer sign-in.', (c, v) => {
  const filled = v.State === 'Filled' || v.State === 'Error';
  box(c, { gap: 4, w: 343 }, [T('Номер телефона', 'body/small', 'muted', { tp: 'Label' }), fieldFrame(v.State, [T('+7', 'body/strong'), T(filled ? '700 000 00 00' : '___ ___ __ __', 'body/large', filled ? 'ink' : '$input/placeholder', { w: 'fill', n: 'value' })]), helper(v.State, 'Мы отправим код по SMS', 'Проверьте номер')]);
});
await CS(inp, 'OTPInput', { State: ['Default','Focused','Filled','Error','Success','Loading','Disabled'] }, 'Strictly 6 digits (AGENTS.md). Cell width adapts; paste and SMS autofill in app.', (c, v) => {
  const n = ['Filled','Error','Success','Loading'].includes(v.State) ? 6 : v.State === 'Focused' ? 2 : 0;
  const cells = [0,1,2,3,4,5].map((i) => F({ n: 'cell ' + (i + 1), d: 'H', align: 'CENTER', justify: 'CENTER', r: 'md', w: 48, h: 56, fill: v.State === 'Disabled' ? 'neutralBg' : '$input/background',
    stroke: v.State === 'Error' ? '$input/errorBorder' : v.State === 'Success' ? 'successFg' : v.State === 'Focused' && i === 2 ? '$input/focusBorder' : '$input/border', sw: v.State === 'Error' || (v.State === 'Focused' && i === 2) ? 2 : 1 }, T(i < n ? String(i + 1) : ' ', 'title/large', v.State === 'Loading' ? 'muted' : 'ink')));
  box(c, { gap: 8 }, [F({ d: 'H', gap: 8 }, ...cells), helper(v.State, v.State === 'Loading' ? 'Проверяем код…' : v.State === 'Success' ? 'Код подтверждён' : 'Введите 6 цифр из SMS', 'Неверный код, осталось 2 попытки')]);
}, { w: 1100 });
await CS(inp, 'Select', { State: ['Default','Focused','Open','Disabled','Error'] }, 'Dropdown / select.', (c, v) => {
  const menu = v.State === 'Open' ? F({ r: 'md', stroke: 'outline', fill: 'card', w: 'fill', p: 8, fx: 'elevation/2' }, ...['Алматы','Астана','Шымкент'].map((x, i) => F({ d: 'H', p: [12, 8], w: 'fill', r: 'sm', fill: i === 0 ? 'primaryContainer' : null }, T(x, 'body/large', i === 0 ? 'onPrimaryContainer' : 'ink')))) : null;
  box(c, { gap: 4, w: 343 }, [T('Город', 'body/small', 'muted', { tp: 'Label' }), fieldFrame(v.State, [T('Алматы', 'body/large', v.State === 'Disabled' ? 'muted' : 'ink', { w: 'fill', n: 'value' }), I('chevron-down', 'muted', 20)]), menu, v.State === 'Error' ? helper('Error', '', 'Выберите город') : null]);
});
const sel = S('Selection controls');
const row = (c, control, label, off) => box(c, { d: 'H', gap: 12, align: 'CENTER', minH: 48 }, [control, T(label, 'body/large', off ? 'muted' : 'ink', { tp: 'Label', bp: 'Show label' })]);
await CS(sel, 'Checkbox', { Checked: ['false','true','mixed'], State: ['Default','Focused','Disabled','Error'] }, 'Checkbox with label.', (c, v) => {
  const on = v.Checked !== 'false', off = v.State === 'Disabled';
  row(c, F({ n: 'box', d: 'H', align: 'CENTER', justify: 'CENTER', w: 24, h: 24, r: 'sm', fill: on ? (off ? 'neutralFg' : v.State === 'Error' ? 'danger' : 'primary') : 'card', stroke: v.State === 'Error' ? 'danger' : on || v.State === 'Focused' ? 'primary' : 'muted', sw: v.State === 'Focused' ? 3 : 2 }, on ? I(v.Checked === 'true' ? 'check' : 'minus', 'onPrimary', 18) : null), 'Согласен с условиями', off);
}, { w: 1120 });
await CS(sel, 'Radio', { Selected: ['false','true'], State: ['Default','Focused','Disabled'] }, 'RadioListTile.', (c, v) => {
  const on = v.Selected === 'true', off = v.State === 'Disabled';
  row(c, F({ n: 'outer', d: 'H', align: 'CENTER', justify: 'CENTER', w: 24, h: 24, r: 'pill', fill: 'card', stroke: off ? 'neutralFg' : on || v.State === 'Focused' ? 'primary' : 'muted', sw: v.State === 'Focused' ? 3 : 2 }, on ? F({ n: 'dot', w: 12, h: 12, r: 'pill', fill: off ? 'neutralFg' : 'primary' }) : null), 'Как можно скорее', off);
}, { w: 900 });
await CS(sel, 'Switch', { On: ['false','true'], State: ['Default','Focused','Disabled'] }, 'ZBrandSwitch / Switch.', (c, v) => {
  const on = v.On === 'true', off = v.State === 'Disabled';
  row(c, F({ n: 'track', d: 'H', p: 4, align: 'CENTER', justify: on ? 'MAX' : 'MIN', w: 52, h: 32, r: 'pill', fill: off ? 'neutralBg' : on ? 'primary' : 'outline', stroke: v.State === 'Focused' ? 'ink' : null, sw: 2 }, F({ n: 'thumb', w: 24, h: 24, r: 'pill', fill: off ? 'neutralFg' : on ? 'onPrimary' : 'card' })), 'Уведомления', off);
}, { w: 900 });
await CS(sel, 'Slider', { State: ['Default','Focused','Disabled'] }, 'Single-thumb slider.', (c, v) => {
  const color = v.State === 'Disabled' ? 'neutralFg' : 'primary';
  box(c, { d: 'H', align: 'CENTER', w: 280, h: 48 }, [F({ n: 'active', w: 160, h: 4, r: 'pill', fill: color }), F({ n: 'thumb', w: 24, h: 24, r: 'pill', fill: color, stroke: v.State === 'Focused' ? 'primaryContainer' : null, sw: 6 }), F({ n: 'rest', w: 'fill', h: 4, r: 'pill', fill: 'outline' })]);
}, { w: 960 });
for (const t of sel.findAll((n) => n.name === 'thumb' && n.width === 24 && n.parent.name === 'State=Focused')) t.strokeAlign = 'OUTSIDE';
await Promise.all(PEND);
// stack sections
let x = 0; for (const s of [icons, act, inp, sel]) { s.x = x; x += s.width + 120; }
await act.screenshot({ scale: 0.6 }); await inp.screenshot({ scale: 0.5 }); await sel.screenshot({ scale: 0.6 }); await icons.screenshot();
return { sections: [icons, act, inp, sel].map((s) => [s.name, s.id]), OUT };