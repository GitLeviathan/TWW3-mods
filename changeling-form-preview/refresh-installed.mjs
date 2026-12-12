import assert from 'node:assert/strict';

const scriptPath = 'script\\campaign\\mod\\tww3_mask_direct_asset_preview.lua';
const layoutPath = 'ui\\campaign ui\\dlc24_formless_horror.twui.xml';

export function readPack(bytes) {
  assert(bytes.length >= 28 && bytes.toString('ascii', 0, 4) === 'PFH5' && bytes.readUInt32LE(4) === 3,
    'Expected an unflagged PFH5 Mod pack');
  let index = 28 + bytes.readUInt32LE(12);
  const dataStart = index + bytes.readUInt32LE(20);
  let offset = dataStart;
  const entries = new Map();
  for (let i = 0; i < bytes.readUInt32LE(16); i++) {
    assert(index + 5 < dataStart, 'Truncated pack index');
    const size = bytes.readUInt32LE(index), end = bytes.indexOf(0, index + 5);
    assert(end >= 0 && end < dataStart && offset + size <= bytes.length, 'Invalid pack boundaries');
    assert.equal(bytes[index + 4], 0, 'Installed preview must contain uncompressed entries');
    const name = bytes.toString('utf8', index + 5, end);
    assert(!entries.has(name), 'Duplicate pack entry: ' + name);
    entries.set(name, bytes.subarray(offset, offset + size));
    index = end + 1; offset += size;
  }
  assert(index === dataStart && offset === bytes.length, 'Invalid pack boundaries');
  return entries;
}

export function writePack(entries) {
  const header = Buffer.alloc(28);
  header.write('PFH5'); header.writeUInt32LE(3, 4); header.writeUInt32LE(entries.size, 16);
  const index = Buffer.concat([...entries].map(([name, content]) => {
    const meta = Buffer.alloc(5); meta.writeUInt32LE(content.length);
    return Buffer.concat([meta, Buffer.from(name + '\0')]);
  }));
  header.writeUInt32LE(index.length, 20);
  return Buffer.concat([header, index, ...entries.values()]);
}

export function refreshInstalled(baseline, template) {
  const entries = readPack(baseline);
  assert(entries.has(scriptPath) && entries.has(layoutPath), 'Missing installed preview runtime or layout');
  const previous = entries.get(scriptPath).toString('utf8');
  // Retain every generated lookup table, including private scene orientations.
  // Rebuilding these against newer game assets can alter the rendering behavior.
  const maps = previous.match(/^local models = ([\s\S]*?)\r?\nlocal native_scenes = ([\s\S]*?)\r?\nlocal rotations = ([\s\S]*?)\r?\nlocal current_key, current_page/m);
  assert(maps, 'Installed model maps are missing or incompatible');
  const lua = template.replace('__MODEL_MAP__', () => maps[1])
    .replace('__NATIVE_SCENE_MAP__', () => maps[2]).replace('__ROTATION_MAP__', () => maps[3]);
  assert(!/__MODEL_MAP__|__NATIVE_SCENE_MAP__|__ROTATION_MAP__/.test(lua), 'Unexpanded runtime map');
  let layout = entries.get(layoutPath).toString('utf8');
  for (const [ru, en] of [
    ['Показать 3D-модель', 'Show 3D model'], ['Загрузка модели формы…', 'Loading form model…'],
    ['Повернуть влево', 'Rotate left'], ['Повернуть вправо', 'Rotate right'],
  ]) layout = layout.replaceAll(`text="${ru}"`, `text="${en}"`);
  entries.set(scriptPath, Buffer.from(lua)); entries.set(layoutPath, Buffer.from(layout));
  const pack = writePack(entries);
  const decoded = readPack(pack);
  for (const [name, content] of entries) assert(decoded.get(name)?.equals(content), 'Pack round-trip failed: ' + name);
  return {pack, lua, layout, entries};
}
