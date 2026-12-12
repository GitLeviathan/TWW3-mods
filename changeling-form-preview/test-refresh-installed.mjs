import assert from 'node:assert/strict';
import {refreshInstalled, readPack, writePack} from './refresh-installed.mjs';

const script = 'script\\campaign\\mod\\tww3_mask_direct_asset_preview.lua';
const layout = 'ui\\campaign ui\\dlc24_formless_horror.twui.xml';
const maps = 'local models = {["unit"]="ui/unit"}\nlocal native_scenes = {["unit"]="scene.csc"}\nlocal rotations = {["unit"]={"ui/unit"}}\n';
const entries = new Map([
  [script, Buffer.from(maps + 'local current_key, current_page\n-- previous runtime')],
  [layout, Buffer.from('<layout><label text="Показать 3D-модель"/><rotate text="Повернуть влево"/></layout>')],
  ['composite_scene\\model.csc', Buffer.from([0, 7, 255, 13])],
]);
const original = writePack(entries);
const template = 'local models = __MODEL_MAP__\nlocal native_scenes = __NATIVE_SCENE_MAP__\nlocal rotations = __ROTATION_MAP__\nlocal current_key, current_page\n-- localized runtime';
const result = refreshInstalled(original, template);
const decoded = readPack(result.pack);
assert.equal(decoded.size, entries.size);
assert(decoded.get('composite_scene\\model.csc').equals(entries.get('composite_scene\\model.csc')));
assert(result.lua.startsWith(maps), 'Installed model, scene and rotation maps must stay intact');
assert(result.lua.endsWith('-- localized runtime'));
assert(result.layout.includes('Show 3D model') && result.layout.includes('Rotate left'));
const again = refreshInstalled(result.pack, template);
assert(again.pack.equals(result.pack), 'Installed refresh must be deterministic and repeatable');
assert.throws(() => readPack(original.subarray(0, original.length - 1)), /boundar|Truncated/);
assert.throws(() => refreshInstalled(writePack(new Map([[script, Buffer.from('missing maps')], [layout, Buffer.from('xml')]])), template), /model maps/);
console.log('PASS: installed refresh preserves assets and runtime maps, translates only custom captions, rejects invalid baselines');
