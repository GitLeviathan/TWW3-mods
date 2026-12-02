import assert from 'node:assert/strict';
import {animationHeader,deduplicateBody,previewAssets,bodyRigResolver,rigidSkeleton} from './preview-assets.mjs';

const read=previewAssets('D:/Steam/steamapps/common/Total War WARHAMMER III/data');
assert.deepEqual(animationHeader(read('animations/battle/humanoid16c/shield/stand/hu16c_shield_fly_stand_01.anim')),
  {skeleton:'p_shield01_hu16c',bones:11},'A directory named humanoid16c can contain a prop rig');
assert.deepEqual(animationHeader(read('animations/battle/humanoid16c/stand/hu16c_sps_stand_01.anim')),
  {skeleton:'humanoid16c',bones:114});
assert.deepEqual(animationHeader(read('animations/battle/humanoid01d/2handed_sword/stand/hu1d_2hsw_hoeth_stand_01.anim')),
  {skeleton:'humanoid01d',bones:83},'The active reskin uses a version7 clip with the same header layout');
assert.throws(()=>animationHeader(Buffer.alloc(10)),/Truncated/);
const bad=Buffer.alloc(26);bad.writeUInt32LE(99);
assert.throws(()=>animationHeader(bad),/Unsupported/);
const mesh=rig=>{const b=Buffer.alloc(140);b.write('RMV2');b.write(rig,12);return b;};
const fixtures={
 'body.rigid_model_v2':mesh('humanoid01'), 'prop.rigid_model_v2':mesh('p_sword01'),
 'body.wsmodel':Buffer.from('<model><geometry>body.rigid_model_v2</geometry></model>'),
 'main.variantmeshdefinition':Buffer.from('<VARIANT_MESH><SLOT name="body"><VARIANT_MESH model="body.wsmodel"/></SLOT><SLOT name="weapon" attach_point="be_prop_0"><VARIANT_MESH model="prop.rigid_model_v2"/></SLOT></VARIANT_MESH>'),
 'mixed.variantmeshdefinition':Buffer.from('<VARIANT_MESH><SLOT><VARIANT_MESH model="body.rigid_model_v2"/><VARIANT_MESH model="prop.rigid_model_v2"/></SLOT></VARIANT_MESH>'),
 'cycle.wsmodel':Buffer.from('<model><geometry>cycle.wsmodel</geometry></model>')
};
const resolve=bodyRigResolver(name=>{assert(fixtures[name],`Missing fixture: ${name}`);return fixtures[name];});
assert.equal(resolve('main.variantmeshdefinition'),'humanoid01','Attached weapon must not choose the body animation');
assert.throws(()=>resolve('mixed.variantmeshdefinition'),/Conflicting body rigs/);
assert.throws(()=>resolve('cycle.wsmodel'),/Cyclic/);
assert.throws(()=>resolve('missing.wsmodel'),/Missing/);
assert.throws(()=>rigidSkeleton(Buffer.alloc(139)),/Invalid/);

const definition='<VARIANT_MESH><SLOT name="torso"><VARIANT_MESH model="body.rigid_model_v2"/></SLOT>\n'+
 '<SLOT name="torso"><VARIANT_MESH model="body.wsmodel"/></SLOT>\n'+
 '<SLOT name="weapon"><VARIANT_MESH model="axe.wsmodel"/></SLOT><SLOT name="shield"/></SLOT></VARIANT_MESH>';
const wrappers={
 'body.wsmodel':Buffer.from('<model><geometry>body.rigid_model_v2</geometry></model>'),
 'axe.wsmodel':Buffer.from('<model><geometry>axe.rigid_model_v2</geometry></model>')
};
const cleaned=deduplicateBody(definition,name=>wrappers[name]);
assert.equal((cleaned.match(/name="torso"/g)||[]).length,1);
assert(!cleaned.includes('model="body.rigid_model_v2"'));
assert(cleaned.includes('model="body.wsmodel"')&&cleaned.includes('model="axe.wsmodel"'));
assert(cleaned.includes('<SLOT name="shield"/>'));
assert.equal((cleaned.match(/<\/SLOT>/g)||[]).length,2,'Self-closing slots must not consume an unrelated closing tag');
assert.throws(()=>deduplicateBody('<VARIANT_MESH><SLOT name="body"><VARIANT_MESH model="body.wsmodel"/></SLOT></VARIANT_MESH>',name=>wrappers[name]),/No duplicate/);
console.log('PASS: actual animation rigs v7/v8, prop/body distinction, truncated headers and preview-only geometry deduplication');
