import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {packIndex,entryBytes} from './game-data.mjs';
import {adaptScene,readScene,value} from './scene-format.mjs';
import {previewAssets,animationHeader,deduplicateBody} from './preview-assets.mjs';

export function reskinScenes(data,models) {
  const config=JSON.parse(fs.readFileSync(new URL('./reskin-previews.json',import.meta.url)));
  const templatePath='composite_scene/lord_selection/chaos/prince_sigvald.csc';
  const source=packIndex(path.join(data,'data.pack')).find(e=>e.name.replaceAll('\\','/').toLowerCase()===templatePath);
  assert(source,'Control scene missing');
  const template=entryBytes(source),parsed=readScene(template);
  const originalAnimation=value(parsed,parsed.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[0]);
  const originalSet=value(parsed,parsed.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[5]);
  const result=new Map();
  const assets=new Map(),readAsset=previewAssets(data);
  for(const [unit,settings] of Object.entries(config)) {
    assert(models[unit],`Missing reskin model ${unit}`);
    const model={...models[unit]};
    if(settings.control)model.animation=originalAnimation.replaceAll('\\','/');
    else if(settings.animation)model.animation=settings.animation;
    const header=animationHeader(readAsset(model.animation));
    assert.equal(header.skeleton.toLowerCase(),model.skeleton.toLowerCase(),`${unit}: animation file belongs to a different rig`);
    if(settings.deduplicateBody) {
      const xml=deduplicateBody(readAsset(model.asset).toString('utf8'),readAsset);
      model.asset=`variantmeshes/variantmeshdefinitions/tww3_mask_preview/${unit}.variantmeshdefinition`;
      assets.set(model.asset,Buffer.from(xml));
    }
    result.set(unit,Array.from({length:12},(_,turn)=>({
      path:`composite_scene/tww3_mask_preview/${unit}_${String(turn).padStart(2,'0')}.csc`,
      bytes:adaptScene(template,model,{height:settings.height,yaw:turn*Math.PI/6,animationSet:settings.control?originalSet:''})
    })));
  }
  result.assets=assets;
  return result;
}
