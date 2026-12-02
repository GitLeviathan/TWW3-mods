import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {packIndex,entryBytes} from './game-data.mjs';
import {adaptScene,readScene,value} from './scene-format.mjs';
import {previewAssets,animationHeader,deduplicateBody,bodyRigResolver} from './preview-assets.mjs';

export function reskinScenes(data,models,nativeScenes={}) {
  const config=JSON.parse(fs.readFileSync(new URL('./reskin-previews.json',import.meta.url)));
  const templatePath='composite_scene/lord_selection/chaos/prince_sigvald.csc';
  const source=packIndex(path.join(data,'data.pack')).find(e=>e.name.replaceAll('\\','/').toLowerCase()===templatePath);
  assert(source,'Control scene missing');
  const template=entryBytes(source),parsed=readScene(template);
  const originalAnimation=value(parsed,parsed.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[0]);
  const originalSet=value(parsed,parsed.root.children.find(n=>n.name==='ANIMATION_ELEMENT').children[5]);
  const result=new Map();
  const assets=new Map(),unsupported=new Map(),readAsset=previewAssets(data),headers=new Map();
  const bodyRig=bodyRigResolver(readAsset);
  const header=clip=>{
    if(!headers.has(clip)) {try {headers.set(clip,animationHeader(readAsset(clip)));}catch {headers.set(clip,null);}}
    return headers.get(clip);
  };
  let alternatives;
  const compatibleClip=model=>{
    if(model.animation&&header(model.animation)?.skeleton.toLowerCase()===model.skeleton.toLowerCase())return model.animation;
    if(!alternatives) {
      alternatives=new Map();
      for(const clip of readAsset.animationPaths.filter(p=>/\/(?:stand|stands|idle)\//.test(p)&&!/porthole|affirmative/.test(p))) {
        const rig=header(clip)?.skeleton.toLowerCase();if(!rig)continue;
        if(!alternatives.has(rig))alternatives.set(rig,[]);alternatives.get(rig).push(clip);
      }
    }
    const candidates=[...(alternatives.get(model.skeleton.toLowerCase())??[])];
    const words=(model.animation??'').split(/[\/_]/).filter(s=>s.length>3);
    const score=p=>words.reduce((sum,w)=>sum+(p.includes(w)?2:0),0)+(p.endsWith('_stand_01.anim')?20:0)-(p.includes('/rider/')?50:0)-(p.includes('fly')?10:0)-(p.includes('idle')?5:0);
    candidates.sort((a,b)=>score(b)-score(a)||(a<b?-1:a>b?1:0));
    return candidates[0];
  };
  for(const [unit,sourceModel] of Object.entries(models)) {
    const settings=config[unit]??{};
    // Keep compound full-body scenes intact (e.g. all three Glottkin bodies).
    if(!config[unit]&&nativeScenes[unit]?.endsWith('_fullbody.csc'))continue;
    const model={...sourceModel};
    try {
      model.skeleton=bodyRig(model.asset);
      assert(model.skeleton,'No skinned body rig in effective geometry');
    } catch(error) {unsupported.set(unit,error.message);continue;}
    if(settings.control)model.animation=originalAnimation.replaceAll('\\','/');
    else if(settings.animation)model.animation=settings.animation;
    model.animation=compatibleClip(model);
    if(!model.animation) {unsupported.set(unit,'No body animation with a matching file-header rig');continue;}
    assert.equal(header(model.animation).skeleton.toLowerCase(),model.skeleton.toLowerCase(),`${unit}: animation file belongs to a different rig`);
    if(settings.deduplicateBody) {
      const xml=deduplicateBody(readAsset(model.asset).toString('utf8'),readAsset);
      model.asset=`variantmeshes/variantmeshdefinitions/tww3_mask_preview/${unit}.variantmeshdefinition`;
      assets.set(model.asset,Buffer.from(xml));
    }
    result.set(unit,Array.from({length:12},(_,turn)=>({
      path:`composite_scene/tww3_mask_preview/${unit}_${String(turn).padStart(2,'0')}.csc`,
      bytes:adaptScene(template,model,{height:settings.height??model.height,yaw:turn*Math.PI/6,animationSet:settings.control?originalSet:'',animationRig:header(model.animation).skeleton})
    })));
  }
  result.assets=assets;
  result.unsupported=unsupported;
  return result;
}
