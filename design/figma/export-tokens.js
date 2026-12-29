// use_figma script (read-only): returns {tokenName: {light, dark}} for `python3 scripts/design_tokens.py compare <file>`.
const collections = await figma.variables.getLocalVariableCollectionsAsync();
const variables = await figma.variables.getLocalVariablesAsync();
const byId = Object.fromEntries(variables.map((v) => [v.id, v]));
const layers = { Primitive: 'primitive', Semantic: 'semantic', Theme: 'theme', Component: 'component' };
const hex = (c) => '#' + [c.r, c.g, c.b].concat(c.a !== undefined && c.a < 1 ? [c.a] : []).map((x) => Math.round(x * 255).toString(16).padStart(2, '0')).join('').toUpperCase();
function resolve(v, modeName) {
  const col = collections.find((c) => c.id === v.variableCollectionId);
  const mode = col.modes.find((m) => m.name === modeName) || col.modes[0];
  const value = v.valuesByMode[mode.modeId];
  if (value && value.type === 'VARIABLE_ALIAS') return resolve(byId[value.id], modeName);
  return typeof value === 'object' ? hex(value) : value;
}
const out = {};
for (const v of variables) {
  const col = collections.find((c) => c.id === v.variableCollectionId);
  const [base, split] = col.name.split(' / ');
  if (!layers[base]) continue;
  const name = layers[base] + '.' + v.name.split('/').join('.');
  out[name] = out[name] || {};
  for (const m of col.modes) {
    const mode = m.name === 'Dark' || split === 'Dark' ? 'dark' : 'light';
    out[name][mode] = resolve(v, m.name);
  }
}
return out;
