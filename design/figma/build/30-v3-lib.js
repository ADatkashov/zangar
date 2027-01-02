// ZANGAR Product Design V3 screen helpers. Paste this whole file at the top of a use_figma script
// (file 7kPoFF8gwuCOJSOe2rkZzU), then write the screen code below it. Plain JS, top-level await.
//
//   await figma.setCurrentPageAsync(myScreenPage);            // your page; never the V3 library pages
//   const s = screen('client', 'light', 'Client / Home / Light / RU');   // client | business | pro | control
//   add(s, C('StatusBar'), C('AppBar', {Type: 'Home'}, {Title: 'Алматы'}));
//   const body = add(s, F({n: 'body', p: [8, 20], gap: 16, w: 'fill', h: 'fill', clip: true}));
//   add(body, C('Search', {State: 'Empty'}, {Text: 'Кран, розетка, уборка…'}));
//   add(s, C('NavBar/Client', {Active: '1'}));                 // docked last child, never floating
//   await done();                                             // REQUIRED before return / screenshot
//   await s.screenshot(); return {id: s.id};
//
// Component names, variants and properties: docs/design-system/v3/components.md
const LIB = figma.root.children.find((p) => p.name === 'V3 — Components'); await LIB.loadAsync();
for (const s of ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) await figma.loadFontAsync({ family: 'Golos Text', style: s });
const COLS = await figma.variables.getLocalVariableCollectionsAsync();
const COL = (n) => COLS.find((c) => c.name === n);
const ALLV = await figma.variables.getLocalVariablesAsync();
const VAR = (col, n) => { const v = ALLV.find((x) => x.variableCollectionId === COL(col).id && x.name === n); if (!v) throw new Error('no variable ' + col + ' ' + n); return v; };
const TS = Object.fromEntries((await figma.getLocalTextStylesAsync()).filter((s) => s.name.startsWith('V3/')).map((s) => [s.name.slice(3), s]));
const FX = Object.fromEntries((await figma.getLocalEffectStylesAsync()).filter((s) => s.name.startsWith('V3/')).map((s) => [s.name.split('/').pop(), s]));
const PEND = [];
const done = () => Promise.all(PEND.splice(0));
// Raw asset images (AI-generated placeholders; real apps use catalogue photos).
const IMG = { living: '85c0929f9134444466e588c248011917da80b9c8', faucet: '6767fa4fbcc82753cdd1b0af45937c4d76699fe7', cleaning: 'eb7aaa3c0d86c02523568ed9150aa307e33af7aa', electric: 'b3d5f8571598c0fd6ad6c7f75ee3131228f9289f', aircon: '1b7dcd5b7ee4ee9b469698a4299a2a321faacae3', tools: '7a90e1bc9c7c30e5a18208dd949e9e36063c7ff6' };

// Colour by token name ('ink', 'primary', 'surface'...). '#RRGGBB' is allowed only for content over photos.
const paint = (c) => c[0] === '#' ? [{ type: 'SOLID', color: figma.util.rgb(c) }] : [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: 0.5, g: 0.5, b: 0.5 } }, 'color', VAR('V3/Color', 'color/' + c))];
const imagePaint = (name) => [{ type: 'IMAGE', scaleMode: 'FILL', imageHash: IMG[name] || name }];
const radius = (n, r) => { const v = VAR('V3/Shape', 'radius/' + r); for (const k of ['topLeftRadius', 'topRightRadius', 'bottomLeftRadius', 'bottomRightRadius']) n.setBoundVariable(k, v); };
const gapv = (n, field, val) => { n[field] = val; if ([2, 4, 8, 10, 12, 16, 20, 24, 32, 40, 48].includes(val)) n.setBoundVariable(field, VAR('V3/Space', 'space/' + val)); };
const SIZE = new Map();
function place(n) { const o = SIZE.get(n.id); if (!o) return; if (o.abs) { n.layoutPositioning = 'ABSOLUTE'; n.x = o.abs[0]; n.y = o.abs[1]; return; } if (o.w === 'fill') n.layoutSizingHorizontal = 'FILL'; if (o.h === 'fill') n.layoutSizingVertical = 'FILL'; }
// Append children (arrays and nulls allowed); applies their w/h 'fill'. Returns the first child.
function add(parent, ...kids) { const k = kids.flat(3).filter(Boolean); for (const n of k) { parent.appendChild(n); place(n); } return k[0]; }
// box(node, o): d 'H'|'V'(default), gap, p (n | [v,h] | [t,r,b,l]), fill, stroke, sw, r (tag|chip|thumb|control|card|media|sheet|full),
// w/h (number|'fill'; default hug), align (counter MIN|CENTER|MAX), justify (MIN|CENTER|MAX|SPACE_BETWEEN), fx (card|overlay|dock), clip, wrap, abs [x,y], img
function box(n, o = {}, kids = []) {
  if (o.n) n.name = o.n;
  n.layoutMode = o.d === 'H' ? 'HORIZONTAL' : 'VERTICAL'; n.primaryAxisSizingMode = 'AUTO'; n.counterAxisSizingMode = 'AUTO';
  if (o.wrap) n.layoutWrap = 'WRAP';
  if (o.gap != null) gapv(n, 'itemSpacing', o.gap);
  if (o.wrap) n.counterAxisSpacing = o.gap || 0;
  if (o.p != null) { const [t, r = t, b = t, l = r] = [].concat(o.p); gapv(n, 'paddingTop', t); gapv(n, 'paddingRight', r); gapv(n, 'paddingBottom', b); gapv(n, 'paddingLeft', l); }
  n.fills = o.img ? imagePaint(o.img) : o.fill ? paint(o.fill) : [];
  if (o.stroke) { n.strokes = paint(o.stroke); n.strokeWeight = o.sw || 1; n.strokesIncludedInLayout = false; }
  if (o.r) radius(n, o.r);
  if (o.align) n.counterAxisAlignItems = o.align;
  if (o.justify) n.primaryAxisAlignItems = o.justify;
  if (o.fx) PEND.push(n.setEffectStyleIdAsync(FX[o.fx].id));
  n.clipsContent = !!o.clip;
  add(n, kids);
  const fw = typeof o.w === 'number', fh = typeof o.h === 'number';
  if (fw || fh) n.resize(fw ? o.w : Math.max(n.width, 1), fh ? o.h : Math.max(n.height, 1));
  if (fw) n.layoutSizingHorizontal = 'FIXED'; if (fh) n.layoutSizingVertical = 'FIXED';
  if (!fw && o.w !== 'fill') n.layoutSizingHorizontal = 'HUG'; if (!fh && o.h !== 'fill') n.layoutSizingVertical = 'HUG';
  SIZE.set(n.id, o);
  return n;
}
const F = (o, ...kids) => box(figma.createFrame(), o, kids);
// Text. style: display-xl display headline title section subtitle body body-strong label-lg label caption caption-strong micro micro-strong
function T(chars, style = 'body', color = 'ink', o = {}) {
  const t = figma.createText(); const st = TS[style];
  t.fontName = st.fontName; t.characters = String(chars); t.name = o.n || 'text';
  PEND.push(t.setTextStyleIdAsync(st.id));
  t.fills = paint(color);
  if (o.align) t.textAlignHorizontal = o.align;
  if (typeof o.w === 'number') { t.resize(o.w, t.height); t.textAutoResize = 'HEIGHT'; }
  if (o.w === 'fill') t.textAutoResize = 'HEIGHT';
  if (o.lines) { t.textTruncation = 'ENDING'; t.maxLines = o.lines; }
  SIZE.set(t.id, o);
  return t;
}
const COMPS = LIB.findAllWithCriteria({ types: ['COMPONENT', 'COMPONENT_SET'] }).filter((c) => c.parent.type !== 'COMPONENT_SET' && c.name.startsWith('V3/'));
function comp(name, variant = {}) {
  const c = COMPS.find((x) => x.name === 'V3/' + name); if (!c) throw new Error('no component V3/' + name);
  if (c.type !== 'COMPONENT_SET') return c;
  const want = Object.entries(variant).map(([k, v]) => k + '=' + v);
  const hit = c.children.find((ch) => { const p = ch.name.split(', '); return want.every((w) => p.includes(w)); });
  if (!hit) throw new Error(name + ': no variant ' + want.join(', '));
  return want.length ? hit : c.defaultVariant;
}
const tint = (node, color) => { for (const n of node.findAll((x) => x.type === 'VECTOR')) { if (n.strokes.length) n.strokes = paint(color); if (n.fills !== figma.mixed && n.fills.length) n.fills = paint(color); } };
function I(name, color = 'ink', size = 24) { const i = comp('Icon/' + name).createInstance(); tint(i, color); if (size !== 24) i.rescale(size / 24); return i; }
// Instance. props keys are property names without '#id'. Icon swaps take an icon name; booleans true/false.
// o: {w, h, abs}. Components are built 350 wide (phone content width); pass w:'fill' to stretch (default for those).
function C(name, variant = {}, props = {}, o = {}) {
  const i = comp(name, variant).createInstance();
  setp(i, props);
  const fill = i.width === 350 || i.width === 390;
  SIZE.set(i.id, { ...(fill && !o.abs ? { w: 'fill' } : {}), ...o });
  if (typeof o.w === 'number' || typeof o.h === 'number') i.resize(typeof o.w === 'number' ? o.w : i.width, typeof o.h === 'number' ? o.h : i.height);
  return i;
}
function setp(i, props) {
  const set = {}, swaps = [];
  for (const [k, v] of Object.entries(props)) {
    const key = Object.keys(i.componentProperties).find((x) => x.split('#')[0] === k);
    if (!key) throw new Error(i.name + ': no property ' + k + ' (has ' + Object.keys(i.componentProperties).map((x) => x.split('#')[0]).join(', ') + ')');
    if (i.componentProperties[key].type === 'INSTANCE_SWAP') {
      const slot = i.findOne((n) => n.type === 'INSTANCE' && n.componentPropertyReferences?.mainComponent === key);
      const vec = slot?.findOne((n) => n.type === 'VECTOR' && (n.strokes.length || n.fills.length));
      const old = vec ? (vec.strokes.length ? vec.strokes : vec.fills)[0] : null;
      set[key] = comp('Icon/' + v).id; swaps.push([key, old]);
    } else set[key] = v;
  }
  if (Object.keys(set).length) i.setProperties(set);
  for (const [key, old] of swaps) { if (!old) continue; const slot = i.findOne((n) => n.type === 'INSTANCE' && n.componentPropertyReferences?.mainComponent === key); if (slot) for (const n of slot.findAll((x) => x.type === 'VECTOR')) { if (n.strokes.length) n.strokes = [old]; if (n.fills !== figma.mixed && n.fills.length) n.fills = [old]; } }
  return i;
}
// Set an image on a named layer of an instance ('photo' in Hero, CategoryCard, ServiceCard, Avatar, rows with Leading=Thumb).
const photo = (node, name, layer = 'photo') => { for (const n of node.findAll((x) => x.name === layer)) n.fills = imagePaint(name); return node; };
// Apply the app + theme variable modes to any frame (screen() does it for you).
function theme(frame, app = 'client', mode = 'light') {
  const col = COL('V3/Color'), shp = COL('V3/Shape'), fam = app === 'client' ? 'Client' : 'Work';
  frame.setExplicitVariableModeForCollection(col, col.modes.find((m) => m.name === fam + (mode === 'dark' ? ' Dark' : ' Light')).modeId);
  frame.setExplicitVariableModeForCollection(shp, shp.modes.find((m) => m.name === fam).modeId);
  return frame;
}
// Top-level screen: 390x844 (control: 1440x900, horizontal). Placed to the right of existing content on the current page.
function screen(app, mode, name, o = {}) {
  const wide = app === 'control' && !o.phone;
  const x = figma.currentPage.children.reduce((m, c) => Math.max(m, c.x + c.width + 80), 0);
  const s = figma.createFrame(); figma.currentPage.appendChild(s); theme(s, app, mode);
  box(s, { n: name, d: wide ? 'H' : 'V', w: o.w || (wide ? 1440 : 390), h: o.h || (wide ? 900 : 844), fill: 'bg', clip: true });
  s.x = o.x ?? x; s.y = o.y ?? 0;
  return s;
}
// Nested parts of an instance are addressed by layer name: sub(card, 'primary'), sub(card, 'tag').
const sub = (node, name) => node.findOne((n) => n.name === name);
// Control sidebar with the active row chosen by its label ('Споры', 'Заказы', ...).
function sidebar(active) {
  const sb = C('Control/Sidebar');
  for (const i of sb.findAll((n) => n.type === 'INSTANCE' && !!n.componentProperties?.State)) {
    const on = i.findOne((n) => n.type === 'TEXT').characters === active;
    setp(i, { State: on ? 'Active' : 'Default' });
    tint(i.findOne((n) => n.type === 'INSTANCE' && !!n.componentPropertyReferences?.mainComponent), on ? 'onPrimarySoft' : 'inkMuted');
  }
  return sb;
}
// Bottom sheet or dialog over a dimmed screen. sheet(s, {title, sub}, ...content) returns the sheet frame.
function scrim(s) { const r = F({ n: 'scrim', w: s.width, h: s.height, abs: [0, 0] }); r.fills = [{ type: 'SOLID', color: { r: 0.05, g: 0.03, b: 0.09 }, opacity: 0.55 }]; add(s, r); r.constraints = { horizontal: 'STRETCH', vertical: 'STRETCH' }; return r; }
function sheet(s, { title, sub = '' } = {}, ...content) {
  scrim(s);
  const sh = F({ n: 'sheet', w: s.width, fill: 'surface', fx: 'overlay', p: [8, 20, 24, 20], gap: 16 },
    C('SheetHeader', {}, { Title: title, Subtitle: sub, 'Show subtitle': !!sub }), content);
  const v = VAR('V3/Shape', 'radius/sheet'); sh.setBoundVariable('topLeftRadius', v); sh.setBoundVariable('topRightRadius', v);
  add(s, sh); sh.layoutPositioning = 'ABSOLUTE'; sh.x = 0; sh.y = s.height - sh.height; sh.constraints = { horizontal: 'STRETCH', vertical: 'MAX' };
  return sh;
}
// Table for Control. cols: [{title, w}] (w number or 'fill'); rows: arrays of cells: 'text' | ['two','lines'] | {status:'Success', label:'…'} | {check:true|false} | {action:'…'}
function table(cols, rows, o = {}) {
  const t = F({ n: 'table', w: o.w || 'fill', stroke: 'divider', r: 'card', fill: 'surface', clip: true });
  const row = (cells, head, sel) => {
    const r = F({ n: head ? 'head' : 'row', d: 'H', w: 'fill', h: head ? 40 : 52, align: 'CENTER', fill: head ? 'surfaceAlt' : sel ? 'primarySoft' : 'surface' });
    cells.forEach((c, i) => {
      const w = cols[i].w; let n;
      if (head) n = C('TableCell', { Type: 'Head' }, { Text: c });
      else if (typeof c === 'string') n = C('TableCell', { Type: 'Text' }, { Text: c });
      else if (Array.isArray(c)) n = C('TableCell', { Type: 'TwoLine' }, { Text: c[0], Sub: c[1] });
      else if ('check' in c) n = C('TableCell', { Type: c.check ? 'Checked' : 'Unchecked' });
      else if (c.action) n = C('TableCell', { Type: 'Action' }, { Text: c.action });
      else { n = C('TableCell', { Type: 'Status' }); const tag = n.findOne((x) => x.type === 'INSTANCE' && x.name === 'tag'); tag.swapComponent(comp('StatusTag', { Tone: c.status })); setp(tag, { Label: c.label }); }
      add(r, n);
      if (w === 'fill') n.layoutSizingHorizontal = 'FILL'; else { n.layoutSizingHorizontal = 'FIXED'; n.resize(w, n.height); }
    });
    return r;
  };
  add(t, row(cols.map((c) => c.title), true));
  rows.forEach((r, i) => add(t, C('Divider'), row(r, false, i === o.selected)));
  return t;
}
