// Compact helpers for the V2 component builds (22). Paste before the build script in one use_figma call.
const pg = figma.root.children.find((p) => p.name === '00 — Components'); await figma.setCurrentPageAsync(pg);
const brandPage = figma.root.children.find((p) => p.name === '05 — Brand & Assets'); await brandPage.loadAsync();
for (const [family, style] of [['Manrope','Bold'],['Manrope','ExtraBold'],['Inter','Regular'],['Inter','Semi Bold'],['Inter','Bold']]) await figma.loadFontAsync({ family, style });
const COLS = await figma.variables.getLocalVariableCollectionsAsync(), VARS = await figma.variables.getLocalVariablesAsync();
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).map((s) => [s.name, s]));
const PEND = [], REF = new Map(), SZ = new Map(), OUT = [];
const va = (c, n) => VARS.find((v) => v.variableCollectionId === COLS.find((x) => x.name === c).id && v.name === n);
// 'ink' = Theme client/color/ink (Design V2 palette); 's:successFg' = Semantic; 'client/color/x' full theme name; '#hex' literal.
const tok = (t) => t.startsWith('s:') ? va('Semantic', 'color/' + t.slice(2)) : va('Theme', t.includes('/') ? t : 'client/color/' + t);
const solid = (h) => [{ type: 'SOLID', color: figma.util.rgb(h) }];
const paint = (t) => { if (t[0] === '#') return solid(t); const v = tok(t); if (!v) throw new Error('no var ' + t); const c = v.resolveForConsumer(pg).value; return [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: c.r, g: c.g, b: c.b } }, 'color', v)]; };
const gradient = (...stops) => [{ type: 'GRADIENT_LINEAR', gradientTransform: [[0.85, 0.5, -0.1], [-0.5, 0.85, 0.35]], gradientStops: stops.map((t, k) => { const v = t[0] === '#' ? null : tok(t); const c = v ? v.resolveForConsumer(pg).value : figma.util.rgb(t); return { position: k / (stops.length - 1), color: { r: c.r, g: c.g, b: c.b, a: 1 }, ...(v ? { boundVariables: { color: { type: 'VARIABLE_ALIAS', id: v.id } } } : {}) }; }) }];
const place = (k) => { const s = SZ.get(k.id); if (!s) return; if (s.abs) { k.layoutPositioning = 'ABSOLUTE'; k.x = s.abs[0]; k.y = s.abs[1]; return; } if (s.w === 'fill') k.layoutSizingHorizontal = 'FILL'; if (s.h === 'fill') k.layoutSizingVertical = 'FILL'; };
function box(n, o = {}, kids = []) {
  if (o.n) n.name = o.n;
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL'; n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO';
  n.itemSpacing = o.gap || 0;
  const [t, r = t, b = t, l = r] = [].concat(o.p || 0); n.paddingTop = t; n.paddingRight = r; n.paddingBottom = b; n.paddingLeft = l;
  n.fills = o.fill ? paint(o.fill) : [];
  if (o.stroke) { n.strokes = paint(o.stroke); n.strokeWeight = o.sw || 1; }
  if (o.r) n.cornerRadius = o.r;
  if (o.align) n.counterAxisAlignItems = o.align;
  if (o.justify) n.primaryAxisAlignItems = o.justify;
  n.clipsContent = !!o.clip;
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
function T(chars, style, color, o = {}) {
  const t = figma.createText(); const st = TS[style];
  t.fontName = st.fontName; t.characters = String(chars); t.name = o.tp || 'text';
  t.fontSize = st.fontSize; t.lineHeight = st.lineHeight;
  PEND.push(t.setTextStyleIdAsync(st.id).then(() => { if (st.fontName.family === 'Manrope') for (const m of t.characters.matchAll(KK)) t.setRangeFontName(m.index, m.index + 1, { family: 'Inter', style: 'Bold' }); }));
  t.fills = paint(color);
  if (o.align) t.textAlignHorizontal = o.align;
  if (o.w) t.textAutoResize = 'HEIGHT';
  SZ.set(t.id, o);
  const refs = {}; if (o.tp) refs.characters = o.tp; if (o.bp) refs.visible = o.bp; if (o.tp || o.bp) REF.set(t.id, refs);
  if (o.hide) t.visible = false;
  return t;
}
const LOCAL = () => [...pg.findAllWithCriteria({ types: ['COMPONENT', 'COMPONENT_SET'] }), ...brandPage.findAllWithCriteria({ types: ['COMPONENT', 'COMPONENT_SET'] })].filter((c) => c.parent.type !== 'COMPONENT_SET');
const comp = (name) => { const c = LOCAL().find((x) => x.name === name); if (!c) throw new Error('no component ' + name); return c; };
const inst = (c, variant) => { const base = c.type === 'COMPONENT_SET' ? c.children.find((ch) => ch.name === variant) || c.children.find((ch) => variant && variant.split(', ').every((p) => ch.name.split(', ').includes(p))) || c.defaultVariant : c; return base.createInstance(); };
const figmaComp = (name, variant) => inst(comp(name), variant);
const icon = (name) => comp('Icon/' + name);
const setp = (i, props) => { const set = {}; for (const [k, v] of Object.entries(props)) { const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k); if (!key) throw new Error(i.name + ' no property ' + k); set[key] = v; } i.setProperties(set); };
const tintNode = (node, color) => { for (const n of node.findAll(() => true)) { if ('strokes' in n && n.strokes.length) n.strokes = paint(color); if (n.type === 'VECTOR' && n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } };
const tint = (i, color, layer) => { const t = i.findOne((n) => n.type === 'INSTANCE' && n.name === layer); if (t) tintNode(t, color); };
function I(name, color, size = 24, o = {}) {
  const i = icon(name).createInstance(); tintNode(i, color);
  if (size !== 24) i.rescale(size / 24);
  i.name = 'icon';
  const refs = {}; if (o.sp) refs.mainComponent = o.sp; if (o.bp) refs.visible = o.bp; if (o.sp || o.bp) REF.set(i.id, refs);
  if (o.hide) i.visible = false;
  return i;
}
const button = (label, style) => { const i = figmaComp('Button', 'Style=' + style + ', State=Default'); setp(i, { Label: label }); SZ.set(i.id, { w: 'fill' }); return i; };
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
function combine(sec, name, comps, desc, width, fill) {
  const set = figma.combineAsVariants(comps, pg); set.name = name; set.description = desc; sec.appendChild(set);
  set.layoutMode = 'HORIZONTAL'; set.layoutWrap = 'WRAP'; set.itemSpacing = 24; set.counterAxisSpacing = 24;
  set.paddingTop = set.paddingBottom = set.paddingLeft = set.paddingRight = 24;
  set.fills = paint(fill || 'page'); set.strokes = paint('cardBorder'); set.cornerRadius = 12;
  set.resize(width, Math.max(set.height, 1)); set.layoutSizingHorizontal = 'FIXED'; set.layoutSizingVertical = 'HUG';
  OUT.push({ name, id: set.id, variants: comps.length });
  return set;
}
async function CS(sec, name, axes, desc, make, o = {}) {
  let combos = [{}];
  for (const [k, vals] of Object.entries(axes)) combos = combos.flatMap((c) => vals.map((v) => ({ ...c, [k]: v })));
  if (o.skip) combos = combos.filter((v) => !o.skip(v));
  const comps = combos.map((v) => { const c = figma.createComponent(); make(c, v); c.name = Object.entries(v).map(([k, x]) => k + '=' + x).join(', '); return c; });
  const set = combine(sec, name, comps, desc, o.w || 1120, o.fill);
  await addProps(set, comps);
  return set;
}
async function C(sec, name, desc, o, ...kids) {
  const c = figma.createComponent(); box(c, o, kids); c.name = name; c.description = desc; sec.appendChild(c);
  await addProps(c, [c]);
  OUT.push({ name, id: c.id, variants: 1 });
  return c;
}
const done = (title) => pg.children.some((c) => c.name === 'Section / ' + title);
function section(title) {
  const x = pg.children.reduce((m, c) => Math.max(m, c.x + c.width + 120), 0);
  const s = F({ n: 'Section / ' + title, gap: 32, p: 32, r: 16, fill: 'card', stroke: 'cardBorder' }, T(title, 'headline/medium', 'ink'));
  s.x = x; s.y = 0; return s;
}
async function finish(...secs) { await Promise.all(PEND); let x = secs[0].x; for (const s of secs) { s.x = x; x += s.width + 120; } for (const s of secs) await s.screenshot({ scale: 0.4 }); return { sections: secs.map((s) => [s.name, s.id]), OUT }; }
