// Shared helpers. Compose a script for use_figma: const PAGE = '00 — Components'; + lib.js + 03..06 file.
// ---- lib ----
await figma.setCurrentPageAsync(figma.root.children.find((p) => p.name === PAGE));
for (const [family, style] of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family, style });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const FX = Object.fromEntries((await figma.getLocalEffectStylesAsync()).map((s) => [s.name, s]));
const PEND = [], REF = new Map(), SZ = new Map(), OUT = [];
const V = (name, col = 'Semantic') => { const c = COLS.find((x) => x.name === col); const v = VARS.find((x) => x.variableCollectionId === c.id && x.name === name); if (!v) throw new Error('no var ' + col + ' ' + name); return v; };
const CV = (t) => t[0] === '$' ? V(t.slice(1), 'Component') : V('color/' + t);
const paint = (t) => [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: 0.5, g: 0.5, b: 0.5 } }, 'color', CV(t))];
const SPACE = { 4: ['spacing/xs'], 8: ['spacing/sm'], 12: ['space/12','Primitive'], 16: ['spacing/md'], 20: ['space/20','Primitive'], 24: ['spacing/lg'], 32: ['spacing/xl'], 48: ['space/48','Primitive'] };
const sp = (n, field, val) => { n[field] = val; if (SPACE[val]) n.setBoundVariable(field, V(...SPACE[val])); };
const place = (k) => { const s = SZ.get(k.id); if (!s) return; if (s.w === 'fill') k.layoutSizingHorizontal = 'FILL'; if (s.h === 'fill') k.layoutSizingVertical = 'FILL'; };
const round = (n, r) => { for (const k of ['topLeftRadius','topRightRadius','bottomLeftRadius','bottomRightRadius']) n.setBoundVariable(k, V('radius/' + r)); };
function box(n, o = {}, kids = []) {
  if (o.n) n.name = o.n;
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL';
  n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO';
  if (o.gap != null) sp(n, 'itemSpacing', o.gap);
  if (o.p != null) { const [t, r = t, b = t, l = r] = [].concat(o.p); sp(n, 'paddingTop', t); sp(n, 'paddingRight', r); sp(n, 'paddingBottom', b); sp(n, 'paddingLeft', l); }
  n.fills = o.fill ? paint(o.fill) : [];
  if (o.stroke) { n.strokes = paint(o.stroke); n.strokeWeight = o.sw || 1; }
  if (o.r) round(n, o.r);
  if (o.align) n.counterAxisAlignItems = o.align;
  if (o.justify) n.primaryAxisAlignItems = o.justify;
  if (o.fx) PEND.push(n.setEffectStyleIdAsync(FX[o.fx].id));
  for (const k of kids.flat(3)) if (k) { n.appendChild(k); place(k); }
  const fw = typeof o.w === 'number', fh = typeof o.h === 'number';
  if (fw || fh) { n.resize(fw ? o.w : Math.max(n.width, 1), fh ? o.h : Math.max(n.height, 1)); n.layoutSizingHorizontal = fw ? 'FIXED' : 'HUG'; n.layoutSizingVertical = fh ? 'FIXED' : 'HUG'; }
  if (o.minH) n.minHeight = o.minH;
  if (o.hide) n.visible = false;
  if (o.bp) REF.set(n.id, { visible: o.bp });
  SZ.set(n.id, o);
  return n;
}
const F = (o, ...kids) => box(figma.createFrame(), o, kids);
const KK = /[әғқңөұүһіӘҒҚҢӨҰҮҺІ₸]/g;
function T(chars, style = 'body/medium', color = 'ink', o = {}) {
  const t = figma.createText();
  t.fontName = TS[style].fontName; t.characters = String(chars); t.name = o.n || o.tp || 'text';
  t.fontSize = TS[style].fontSize; t.lineHeight = TS[style].lineHeight;
  PEND.push(t.setTextStyleIdAsync(TS[style].id).then(() => { if (TS[style].fontName.family === 'Manrope') for (const m of t.characters.matchAll(KK)) t.setRangeFontName(m.index, m.index + 1, { family: 'Inter', style: 'Bold' }); }));
  t.fills = paint(color);
  if (o.align) t.textAlignHorizontal = o.align;
  if (typeof o.w === 'number') { t.resize(o.w, t.height); t.textAutoResize = 'HEIGHT'; }
  if (o.w === 'fill') t.textAutoResize = 'HEIGHT';
  SZ.set(t.id, o);
  const refs = {}; if (o.tp) refs.characters = o.tp; if (o.bp) refs.visible = o.bp; if (o.tp || o.bp) REF.set(t.id, refs);
  if (o.hide) t.visible = false;
  return t;
}
const ALL = () => figma.currentPage.findAllWithCriteria({ types: ['COMPONENT', 'COMPONENT_SET'] });
function N(name, variant = {}, props = {}, o = {}) {
  const c = ALL().find((x) => x.name === name && x.parent.type !== 'COMPONENT_SET');
  if (!c) throw new Error('no component ' + name);
  const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => Object.entries(variant).every(([k, v]) => ch.name.split(', ').includes(k + '=' + v))) || c.defaultVariant : c;
  const i = base.createInstance();
  const set = {};
  for (const [k, v] of Object.entries(props)) { const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k); if (!key) throw new Error(name + ' has no property ' + k); set[key] = v; }
  if (Object.keys(set).length) i.setProperties(set);
  SZ.set(i.id, o);
  if (o.bp) REF.set(i.id, { visible: o.bp });
  return i;
}
function I(name, color = 'ink', size = 24, o = {}) {
  const i = N('Icon/' + name);
  for (const n of i.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); }
  if (size !== 24) i.rescale(size / 24);
  i.name = 'icon';
  const refs = {}; if (o.sp) refs.mainComponent = o.sp; if (o.bp) refs.visible = o.bp; if (o.sp || o.bp) REF.set(i.id, refs);
  if (o.hide) i.visible = false;
  return i;
}
function layer(c, token, opacity) { const r = figma.createRectangle(); r.name = 'state layer'; c.appendChild(r); r.layoutPositioning = 'ABSOLUTE'; r.x = 0; r.y = 0; r.resize(c.width, c.height); r.constraints = { horizontal: 'STRETCH', vertical: 'STRETCH' }; r.fills = paint(token); r.opacity = opacity; c.clipsContent = true; }
async function addProps(owner, variants) {
  const keys = {};
  for (const v of variants) for (const n of v.findAll(() => true)) {
    const refs = REF.get(n.id); if (!refs) continue;
    const out = {};
    for (const [field, prop] of Object.entries(refs)) {
      if (!keys[prop]) {
        const type = field === 'characters' ? 'TEXT' : field === 'visible' ? 'BOOLEAN' : 'INSTANCE_SWAP';
        const def = field === 'characters' ? n.characters : field === 'visible' ? n.visible : (await n.getMainComponentAsync()).id;
        keys[prop] = owner.addComponentProperty(prop, type, def);
      }
      out[field] = keys[prop];
    }
    n.componentPropertyReferences = out;
  }
}
async function CS(sec, name, axes, desc, make, o = {}) {
  let combos = [{}];
  for (const [k, vals] of Object.entries(axes)) combos = combos.flatMap((c) => vals.map((v) => ({ ...c, [k]: v })));
  const comps = combos.map((v) => { const c = figma.createComponent(); make(c, v); c.name = Object.entries(v).map(([k, x]) => k + '=' + x).join(', '); return c; });
  const set = figma.combineAsVariants(comps, figma.currentPage);
  set.name = name; set.description = desc;
  sec.appendChild(set);
  set.layoutMode = 'HORIZONTAL'; set.layoutWrap = 'WRAP';
  sp(set, 'itemSpacing', 24); sp(set, 'counterAxisSpacing', 24); for (const s of ['Top','Right','Bottom','Left']) sp(set, 'padding' + s, 24);
  set.fills = paint('background'); set.strokes = paint('outline'); round(set, 'md');
  set.resize(o.w || 1120, Math.max(set.height, 1)); set.layoutSizingHorizontal = 'FIXED'; set.layoutSizingVertical = 'HUG';
  await addProps(set, comps);
  OUT.push({ name, id: set.id, variants: comps.length });
  return set;
}
async function C(sec, name, desc, o, ...kids) {
  const c = figma.createComponent(); box(c, o, kids); c.name = name; c.description = desc; sec.appendChild(c); place(c);
  await addProps(c, [c]);
  OUT.push({ name, id: c.id, variants: 1 });
  return c;
}
function S(title) {
  const x = figma.currentPage.children.reduce((m, c) => Math.max(m, c.x + c.width + 120), 0);
  const s = F({ n: 'Section / ' + title, gap: 32, p: 32, fill: 'card', r: 'lg', stroke: 'outline' }, T(title, 'headline/medium'));
  s.x = x; s.y = 0; return s;
}
const done = (title) => figma.currentPage.children.some((c) => c.name === 'Section / ' + title);
async function finish(...secs) { await Promise.all(PEND); let x = secs[0].x; for (const s of secs) { s.x = x; x += s.width + 120; } for (const s of secs) await s.screenshot({ scale: 0.55 }); return { sections: secs.map((s) => [s.name, s.id]), OUT }; }
