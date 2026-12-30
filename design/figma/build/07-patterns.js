// Standalone use_figma script.
// ---- build: 07-patterns ----
for (const f of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family: f[0], style: f[1] });
const page = figma.root.children.find((p) => p.name === '00 — Patterns');
await figma.setCurrentPageAsync(page);
if (page.children.length) return 'already built';
const library = figma.root.children.find((p) => p.name === '00 — Components');
await library.loadAsync();
const byName = Object.fromEntries(library.findAllWithCriteria({ types: ['COMPONENT', 'COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET').map((c) => [c.name, c]));
const cols = await figma.variables.getLocalVariableCollectionsAsync();
const vars = await figma.variables.getLocalVariablesAsync();
const V = (name) => { const c = cols.find((x) => x.name === 'Semantic'); return vars.find((v) => v.variableCollectionId === c.id && v.name === name); };
const paint = (t) => [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: 0.5, g: 0.5, b: 0.5 } }, 'color', V('color/' + t))];
async function N(name, variant = {}, props = {}) {
  const c = byName[name];
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) || c.defaultVariant : c;
  const i = base.createInstance();
  const set = {};
  for (const [k, v] of Object.entries(props)) set[Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k)] = v;
  if (Object.keys(set).length) i.setProperties(set);
  return i;
}
function frame(name, dir, w, h, o = {}) {
  const f = figma.createAutoLayout(dir, { name });
  f.fills = paint(o.fill || 'background'); f.itemSpacing = o.gap ?? 12; f.paddingLeft = f.paddingRight = f.paddingTop = f.paddingBottom = o.p ?? 0;
  if (w) { f.resize(w, h || 10); f.layoutSizingHorizontal = 'FIXED'; f.layoutSizingVertical = h ? 'FIXED' : 'HUG'; }
  return f;
}
const add = (parent, node, fill) => { parent.appendChild(node); if (fill) node.layoutSizingHorizontal = 'FILL'; return node; };
const phone = async (name, title, nav, children) => {
  const s = frame(name, 'VERTICAL', 375, 812, { gap: 0 }); s.clipsContent = true;
  add(s, await N('AppBar', { Type: 'root' }, { Title: title }), true);
  const body = add(s, frame('content', 'VERTICAL', null, null, { p: 16 }), true); body.layoutSizingVertical = 'FILL';
  for (const c of children) add(body, c, true);
  add(s, await N('BottomNavigation', { Selected: nav }), true);
  return s;
};
const client = await phone('Client · orders (sample)', 'Мои заказы', '3', [await N('Tabs', { Selected: '1' }), await N('OrderCard', { State: 'Default' }), await N('OrderCard', { State: 'Default' }, { Number: 'Заказ № 0001' }), await N('OrderTimeline')]);
const pro = await phone('Pro · work day (sample)', 'Смена', '1', [await N('AvailabilityCard', { State: 'available' }), await N('OrderCard', { State: 'Default' }), await N('PhotoEvidence', { State: 'Default' })]);
const beauty = await phone('Client · Beauty booking (sample)', 'Мои записи', '3', [await N('BookingCard', { State: 'Default' }), await N('TimePicker', { State: 'Default' }), await N('Button', { Style: 'primary', State: 'Default' }, { Label: 'Записаться' })]);
const control = frame('Control · operations (sample, web)', 'HORIZONTAL', 1040, 640, { gap: 0 }); control.clipsContent = true;
const side = add(control, await N('Sidebar', { Selected: '1' })); side.layoutSizingVertical = 'FILL';
const main = add(control, frame('main', 'VERTICAL', null, null, { p: 24, gap: 16 }), true);
add(main, await N('Breadcrumbs'));
const stats = add(main, frame('stats', 'HORIZONTAL', null, null, { gap: 16 }), true);
for (const l of ['Заказы', 'Мастера', 'Споры']) add(stats, await N('StatCard', { Trend: 'up' }, { Label: l }));
add(main, await N('DataTable', { State: 'Default' }), true);
let x = 0;
for (const s of [client, beauty, pro, control]) { page.appendChild(s); s.x = x; s.y = 0; x += s.width + 80; }
await client.screenshot(); await beauty.screenshot(); await pro.screenshot(); await control.screenshot();
return [client, beauty, pro, control].map((s) => [s.name, s.id]);