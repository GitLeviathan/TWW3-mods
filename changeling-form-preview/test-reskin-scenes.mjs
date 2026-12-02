import assert from 'node:assert/strict';
import {packIndex, entryBytes} from './game-data.mjs';
import {readScene,writeScene,value,adaptScene} from './scene-format.mjs';
import fs from 'node:fs';
import path from 'node:path';

// Package contract: a valid Belakor asset must use a real scene initializer,
// rather than fall through to the equipment window's character-dependent loader.
const entries = new Map(packIndex(new URL('./00_changeling_formless_model_preview.pack', import.meta.url)).map(e => [e.name.replaceAll('\\', '/'), e]));
const key = 'wh3_main_dae_cha_be_lakor_0';
const scene = `composite_scene/tww3_mask_preview/${key}_00.csc`;
assert(entries.has(scene), 'Belakor needs a private selected-form scene');
const layout = entryBytes(entries.get(`ui/campaign ui/tww3_mask_models/${key}.twui.xml`)).toString('utf8');
assert(layout.includes(scene), 'Belakor layout must initialize its selected-form scene');
assert(!layout.includes('ClanLeaderModelView'), 'Private scenes must not use a campaign-character loader');
const models=JSON.parse(fs.readFileSync(new URL('./model-manifest.json',import.meta.url))).models;
const verification=JSON.parse(fs.readFileSync(new URL('./verification.json',import.meta.url)));
const templateEntry=packIndex(path.join(path.dirname(verification.source),'data.pack')).find(e=>e.name.endsWith('lord_selection\\chaos\\prince_sigvald.csc'));
const template=entryBytes(templateEntry);
assert.deepEqual(writeScene(readScene(template)),template,'The unmodified control must round-trip byte for byte');
const incompatible=Buffer.from(template);incompatible[19]=99; // root record version
assert.throws(()=>adaptScene(incompatible,models[key]),/version/i,'Unknown scene versions must fail closed');
assert.throws(()=>adaptScene(template,models[key],{animationRig:'p_shield01_hu16c'}),/rig mismatch/,'A matching directory cannot override the validated prop-rig header');
const alias=readScene(adaptScene(template,{...models[key],animation:'animations/custom/body_stand.anim'},{animationRig:'humanoid16c'}));
assert.equal(value(alias,alias.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[0]),'animations/custom/body_stand.anim');
const config=JSON.parse(fs.readFileSync(new URL('./reskin-previews.json',import.meta.url)));
const belakor=readScene(entryBytes(entries.get(scene)));
const belakorAnim=belakor.root.children.find(n=>n.name==='ANIMATION_ELEMENT');
assert.equal(value(belakor,belakorAnim.children[0]),'animations/battle/humanoid16c/stand/hu16c_sps_stand_01.anim','Belakor must animate the body, not the 11-bone shield prop');
for (const unit of ['wh3_main_kho_cha_skarbrand_0','wh2_main_hef_cha_tyrion_0','wh_pro01_dwf_cha_grombrindal_0','wh_dlc01_chs_cha_prince_sigvald_the_magnificent','wh_dlc04_vmp_cha_vlad_von_carstein_0',key,'wh3_dlc29_vmp_cha_neferata','wh3_main_sla_cha_nkari_0']) {
  for (let turn=0;turn<12;turn++) {
    assert(entries.has(`composite_scene/tww3_mask_preview/${unit}_${String(turn).padStart(2,'0')}.csc`), `${unit}: missing rotation ${turn}`);
    const bytes=entryBytes(entries.get(`composite_scene/tww3_mask_preview/${unit}_${String(turn).padStart(2,'0')}.csc`));
    const parsed=readScene(bytes),nodes=parsed.root.children;
    assert.deepEqual(writeScene(parsed),bytes,'Scene round-trip changed its contents');
    assert.equal(value(parsed,nodes[3]),'','Preview scene leaks a frontend environment');
    const modelNode=nodes.find(n=>n.name==='VARIANT_MODEL_ELEMENT');
    const animNode=nodes.find(n=>n.name==='ANIMATION_ELEMENT');
    const modelPath=value(parsed,modelNode.children[0]);
    assert.equal(modelPath,config[unit].deduplicateBody?`variantmeshes/variantmeshdefinitions/tww3_mask_preview/${unit}.variantmeshdefinition`:models[unit].asset);
    const animation=value(parsed,animNode.children[0]);
    assert(animation.toLowerCase().replaceAll('\\','/').includes('/'+models[unit].skeleton+'/'),'Incompatible scene animation');
    const transform=nodes[nodes.indexOf(modelNode)-1];
    assert(Math.abs(value(parsed,transform.children[16])-turn*Math.PI/6)<1e-5,'Wrong model rotation');
  }
}
console.log('PASS: eight reskin scenes initialize independently of campaign characters; twelve orientations each');
