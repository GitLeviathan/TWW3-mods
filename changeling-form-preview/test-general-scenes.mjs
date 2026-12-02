import assert from 'node:assert/strict';
import fs from 'node:fs';
import {packIndex,entryBytes} from './game-data.mjs';
import {readScene,value} from './scene-format.mjs';
import {previewAssets,animationHeader,bodyRigResolver} from './preview-assets.mjs';

const entries=new Map(packIndex(new URL('./00_changeling_formless_model_preview.pack',import.meta.url)).map(e=>[e.name.replaceAll('\\','/'),e]));
const pack=fs.readFileSync(new URL('./00_changeling_formless_model_preview.pack',import.meta.url));
const bytes=e=>{assert(!e.compressed);return pack.subarray(e.offset,e.offset+e.size);};
const observed=['wh3_main_tze_cha_kairos_fateweaver_0','wh3_dlc24_cth_cha_yuan_bo_human','wh2_dlc12_lzd_cha_tehenhauin_0','wh3_dlc27_hef_cha_sea_lord_aislinn','wh_dlc05_wef_cha_durthu_0','wh3_main_ogr_cha_greasus_goldtooth_0'];
for(const unit of observed) {
 const name=`ui/campaign ui/tww3_mask_models/${unit}.twui.xml`;
 const xml=bytes(entries.get(name)).toString('utf8');
 assert(xml.includes(`composite_scene/tww3_mask_preview/${unit}_00.csc`),`${unit} still has no independent form scene`);
}
const report=JSON.parse(fs.readFileSync(new URL('./verification.json',import.meta.url)));
assert(report.reskinScenes>1300,'The scene route must apply to the complete resolved roster');
const models=JSON.parse(fs.readFileSync(new URL('./model-manifest.json',import.meta.url))).models;
const readAsset=previewAssets('D:/Steam/steamapps/common/Total War WARHAMMER III/data');
const bodyRig=bodyRigResolver(readAsset);
// Literal expectations come from the effective body RMV headers, not DB mount keys.
for(const [unit,rig] of [['wh3_dlc29_vmp_cha_nagash','humanoid01p'],['wh2_dlc11_cst_cha_gunnery_wight_1','humanoid01'],['wh2_dlc11_cst_cha_vampire_fleet_admiral_1','humanoid01']]) {
 const scene=readScene(bytes(entries.get(`composite_scene/tww3_mask_preview/${unit}_00.csc`)));
 const clip=value(scene,scene.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[0]);
 assert.equal(animationHeader(readAsset(clip)).skeleton,rig,`${unit}: mount/dummy rig was used for the displayed body`);
}
const headers=new Map();let sceneCount=0;
for(const [name,e] of entries)if(name.startsWith('ui/campaign ui/tww3_mask_models/')) {
 const xml=bytes(e).toString('utf8');
 assert(!xml.includes('ClanLeaderModelView'),`${name}: character-dependent blank fallback retained`);
 assert(xml.includes('ContextComponentModelSetter'),`${name}: no form scene initializer`);
}
for(const [name,e] of entries)if(name.startsWith('composite_scene/tww3_mask_preview/')&&name.endsWith('_00.csc')) {
 const unit=name.split('/').at(-1).slice(0,-7),scene=readScene(bytes(e));
 const anim=scene.root.children.find(n=>n.name==='ANIMATION_ELEMENT');
 const clip=value(scene,anim.children[0]);
 if(!headers.has(clip))headers.set(clip,animationHeader(readAsset(clip)));
 assert.equal(headers.get(clip).skeleton.toLowerCase(),bodyRig(models[unit].asset),`${unit}: animation header differs from the effective body mesh`);
 sceneCount++;
}
assert.equal(sceneCount,report.reskinScenes);
assert(entries.has('ui/campaign ui/tww3_mask_models/wh3_dlc29_chs_cha_glottkin.twui.xml'),'Compound form was dropped');
for(const unit of Object.keys(report.unsupportedModels))assert(!entries.has(`ui/campaign ui/tww3_mask_models/${unit}.twui.xml`),'Unresolved body must not use a blank fallback');
console.log('PASS: observed blank/clipped forms and complete generated roster use selected-unit scenes');
