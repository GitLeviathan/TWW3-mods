import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {packIndex,entryBytes} from './game-data.mjs';
import {adaptScene,readScene,value} from './scene-format.mjs';

export function reskinScenes(data,models) {
  const config=JSON.parse(fs.readFileSync(new URL('./reskin-previews.json',import.meta.url)));
  const templatePath='composite_scene/lord_selection/chaos/prince_sigvald.csc';
  const source=packIndex(path.join(data,'data.pack')).find(e=>e.name.replaceAll('\\','/').toLowerCase()===templatePath);
  assert(source,'Control scene missing');
  const template=entryBytes(source),parsed=readScene(template);
  const originalAnimation=value(parsed,parsed.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[0]);
  const originalSet=value(parsed,parsed.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[5]);
  const result=new Map();
  for(const [unit,settings] of Object.entries(config)) {
    assert(models[unit],`Missing reskin model ${unit}`);
    const model={...models[unit]};
    if(settings.control)model.animation=originalAnimation.replaceAll('\\','/');
    result.set(unit,Array.from({length:12},(_,turn)=>({
      path:`composite_scene/tww3_mask_preview/${unit}_${String(turn).padStart(2,'0')}.csc`,
      bytes:adaptScene(template,model,{height:settings.height,yaw:turn*Math.PI/6,animationSet:settings.control?originalSet:''})
    })));
  }
  return result;
}
