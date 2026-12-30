// use_figma script: idempotent sync of ZANGAR tokens into Figma variables.
// Do not paste by hand: `python3 scripts/design_tokens.py figma-script` fills PAYLOAD.
// Figma plans limit modes per collection (Starter: 1). When a Dark mode cannot be added, dark values go to a parallel
// "... / Dark" collection with identical variable names, so a plan upgrade only needs a re-run.
const PAYLOAD = /*PAYLOAD*/null;

// Expand the compact rows into {name, layer, type, values}.
const types = {};
const PAY = { version: PAYLOAD.version, variables: PAYLOAD.rows.map(([name, light, dark]) => {
  const unpack = (x) => typeof x === 'string' && x[0] === '~' ? { alias: 'primitive.color.' + x.slice(1) }
    : typeof x === 'string' && x[0] === '@' ? { alias: x.slice(1) } : x;
  const values = {};
  if (light !== null) values.light = unpack(light);
  // Overlay themes without a dark value inherit the core dark colour (same rule as theme_colors() in design_tokens.py).
  const inherited = dark === undefined && /^theme\.(pro|business)\.color\./.test(name) && 'semantic.color.' + name.split('.').pop();
  const d = dark !== undefined ? unpack(dark) : inherited && types[inherited] ? { alias: inherited } : values.light;
  if (d !== undefined) values.dark = d;
  const first = values.light !== undefined ? values.light : values.dark;
  types[name] = first && first.alias ? types[first.alias] : typeof first === 'string' ? 'COLOR' : 'FLOAT';
  return { name, layer: name.split('.')[0], type: types[name], values };
}) };

const collections = await figma.variables.getLocalVariableCollectionsAsync();
const existing = await figma.variables.getLocalVariablesAsync();
function collection(name, firstMode) {
  let c = collections.find((x) => x.name === name);
  if (!c) {
    c = figma.variables.createVariableCollection(name);
    c.renameMode(c.modes[0].modeId, firstMode);
    collections.push(c);
  }
  return c;
}
function modes(name) {
  const c = collection(name, 'Light');
  let dark = c.modes.find((m) => m.name === 'Dark');
  if (!dark) {
    try { dark = { modeId: c.addMode('Dark') }; } catch (e) { dark = null; }
  }
  if (dark) return { light: [c, c.modes[0].modeId], dark: [c, dark.modeId], split: false };
  const d = collection(name + ' / Dark', 'Dark');
  return { light: [c, c.modes[0].modeId], dark: [d, d.modes[0].modeId], split: true };
}
function variable(col, figmaName, type) {
  let v = existing.find((x) => x.variableCollectionId === col.id && x.name === figmaName);
  if (!v) {
    v = figma.variables.createVariable(figmaName, col, type);
    existing.push(v);
  }
  return v;
}
const rgb = (hex) => ({
  r: parseInt(hex.slice(1, 3), 16) / 255,
  g: parseInt(hex.slice(3, 5), 16) / 255,
  b: parseInt(hex.slice(5, 7), 16) / 255,
  a: hex.length === 9 ? parseInt(hex.slice(7, 9), 16) / 255 : 1,
});
function scopes(token) {
  if (token.layer === 'primitive') return [];
  const n = token.name;
  if (token.type === 'COLOR') {
    if (/(\.|^)(ink|muted|hint|foreground|placeholder|price|logoText|navIdle|on[A-Z]\w*|\w+Fg)$/.test(n)) return ['TEXT_FILL', 'SHAPE_FILL'];
    if (/(outline|cardBorder|border|focusBorder|errorBorder)$/.test(n)) return ['STROKE_COLOR'];
    return ['FRAME_FILL', 'SHAPE_FILL', 'STROKE_COLOR', 'TEXT_FILL'];
  }
  if (/radius/.test(n)) return ['CORNER_RADIUS'];
  if (/(spacing|padding)/.test(n)) return ['GAP'];
  if (/(height|size|minTarget)/i.test(n)) return ['WIDTH_HEIGHT'];
  return [];
}

const groups = { primitive: 'Primitive', semantic: 'Semantic', theme: 'Theme', component: 'Component' };
const byName = {}; // token name -> {light: Variable, dark: Variable}
const report = { created: 0, total: 0, split: [] };
const before = existing.length;
for (const layer of ['primitive', 'semantic', 'theme', 'component']) {
  const list = PAY.variables.filter((t) => t.layer === layer);
  const themed = layer === 'semantic' || layer === 'theme' || layer === 'component';
  const colName = groups[layer];
  const m = themed ? modes(colName) : null;
  const flat = themed ? null : collection(colName, 'Value');
  if (m && m.split) report.split.push(colName);
  for (const token of list) {
    // "semantic.color.card" -> "color/card" (the layer is already the collection).
    const figmaName = token.name.split('.').slice(1).join('/');
    const sameInBothModes = token.type !== 'COLOR' && layer !== 'component';
    const targets = !themed ? [[flat, flat.modes[0].modeId, 'light']]
      : sameInBothModes ? [[m.light[0], m.light[1], 'light']]
      : [[m.light[0], m.light[1], 'light'], [m.dark[0], m.dark[1], 'dark']];
    byName[token.name] = byName[token.name] || {};
    for (const [col, modeId, mode] of targets) {
      const raw = token.values[mode] !== undefined ? token.values[mode] : token.values.light;
      if (raw === undefined) continue;
      const v = variable(col, figmaName, token.type);
      let value;
      if (raw && raw.alias) {
        const target = byName[raw.alias];
        if (!target) throw new Error('alias target not created: ' + raw.alias);
        value = figma.variables.createVariableAlias(target[mode] || target.light);
      } else {
        value = token.type === 'COLOR' ? rgb(raw) : raw;
      }
      v.setValueForMode(modeId, value);
      v.scopes = scopes(token);
      v.setVariableCodeSyntax('ANDROID', token.name);
      byName[token.name][mode] = v;
    }
  }
}
report.created = existing.length - before;
report.total = existing.length;
report.version = PAY.version;
report.collections = (await figma.variables.getLocalVariableCollectionsAsync()).map((c) => ({ name: c.name, variables: c.variableIds.length, modes: c.modes.map((x) => x.name) }));
return report;
