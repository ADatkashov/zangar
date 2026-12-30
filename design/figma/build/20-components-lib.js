// Instancing helpers for the Design V2 components (file 7kPoFF8gwuCOJSOe2rkZzU, built 2026-12-30).
// Paste AFTER 08-screens-lib.js in the same use_figma call (needs its COMP and SZ).
// - These components are bound to Theme client/color/* (the V2 palette shared by all four apps): no theme() rebinding.
//   Dark: setMode(screenFrame, 'Dark').
// - Never detach, never copy a shared component into "Local components"; override properties instead.
// - Append to an auto-layout parent through F()/phone(); pass { w: 'fill' } for full width.
const brandPg = figma.root.children.find((p) => p.name === '05 — Brand & Assets'); await brandPg.loadAsync();
for (const c of brandPg.findAllWithCriteria({ types: ['COMPONENT', 'COMPONENT_SET'] })) if (c.parent.type !== 'COMPONENT_SET') COMP[c.name] = c;
// props: names without the #id suffix. Icon properties take an icon name ('bell'), Image/Content take a component name.
function setp(i, props) {
  const set = {};
  for (const [k, v] of Object.entries(props)) {
    const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k);
    if (!key) throw new Error(i.name + ' has no property ' + k);
    if (i.componentProperties[key].type === 'INSTANCE_SWAP') { const c = COMP[/icon/i.test(k) ? 'Icon/' + v : v]; if (!c) throw new Error('no component ' + v); set[key] = c.id; } else set[key] = v;
  }
  if (Object.keys(set).length) i.setProperties(set);
  return i;
}
function DS(name, variant = {}, props = {}, o = {}) {
  const c = COMP[name]; if (!c) throw new Error('no component ' + name);
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) : c;
  if (!base) throw new Error(name + ' has no variant ' + JSON.stringify(variant));
  const i = base.createInstance(); setp(i, props); SZ.set(i.id, o);
  return i;
}
// Nested instance inside a DS instance, e.g. sub(card, 'Pill'), sub(bar, 'Button', 1).
const sub = (node, name, n = 0) => { const hit = node.findAll((x) => x.type === 'INSTANCE' && x.name === name)[n]; if (!hit) throw new Error(node.name + ' has no nested ' + name); return hit; };
// Text layer without a property (UnderlineTabs labels, chip rows).
const label = (node, current, value) => { const t = node.findOne((x) => x.type === 'TEXT' && x.characters === current); if (!t) throw new Error(node.name + ' no text ' + current); t.characters = value; return node; };
// Bottom navigation: app 'Client' | 'Business' | 'Pro' | 'Control', sel 1-based; labels override for KK/EN.
function navV2(app, sel, labels) {
  const n = DS('BottomNavigation V2', { App: app, Selected: String(sel) }, {}, { w: 'fill' });
  if (labels) labels.forEach((l, k) => setp(sub(n, 'item ' + (k + 1)), { Label: l }));
  return n;
}
const appBar = (type, props = {}) => DS('AppBar V2', { Type: type }, props, { w: 'fill' });
// Header lockup inside a Brand app bar: brandBar('Pro') or brandBar('Business', 'OnBrand').
function brandBar(app, surface = 'Default', props = {}) {
  const bar = appBar('Brand', props);
  const lock = sub(bar, 'Brand/Lockup');
  const want = COMP['Brand/Lockup'].children.find((c) => c.name === 'App=' + app + ', Surface=' + surface);
  lock.swapComponent(want);
  return bar;
}
const stateView = (kind, props = {}) => DS('StateView', { Kind: kind }, props, { w: 'fill' });
// Image slot: swapImage(card, 'Illustration/storefront') or 'Mockup photo/faucet' (mock-up only, keep its tag).
const swapImage = (node, name) => setp(node, { Image: name });
