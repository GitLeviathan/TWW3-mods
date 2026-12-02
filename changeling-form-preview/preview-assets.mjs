import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import {packIndex,entryBytes} from './game-data.mjs';

const normalise=s=>s.toLowerCase().replaceAll('\\','/').replace(/\/{2,}/g,'/');

export function animationHeader(bytes) {
  assert(bytes.length>=26,'Truncated animation header');
  assert([7,8].includes(bytes.readUInt32LE(0)),'Unsupported animation version');
  const length=bytes.readUInt16LE(12);
  assert(26+length<=bytes.length,'Truncated animation rig');
  return {skeleton:bytes.toString('ascii',14,14+length),bones:bytes.readUInt32LE(22+length)};
}

export function previewAssets(data) {
  const manifest=JSON.parse(fs.readFileSync(new URL('./model-manifest.json',import.meta.url)));
  const log='C:/Users/moroz/AppData/Roaming/The Creative Assembly/Warhammer3/logs/modified.log';
  const active=fs.existsSync(log)?[...fs.readFileSync(log,'utf8').matchAll(/^Mod: (.+)$/gm)].map(m=>m[1].trim()):manifest.activeMods;
  const workshop=path.resolve(data,'../../../workshop/content/1142710');
  const workshopPacks=[];
  const walk=dir=>{if(!fs.existsSync(dir))return;for(const e of fs.readdirSync(dir,{withFileTypes:true})){
    const p=path.join(dir,e.name);if(e.isDirectory())walk(p);else if(e.name.endsWith('.pack'))workshopPacks.push(p);
  }};
  walk(workshop);
  const mods=active.toReversed().map(name=>fs.existsSync(path.join(data,name))?path.join(data,name):workshopPacks.find(p=>path.basename(p)===name)).filter(Boolean);
  const entries=new Map();
  const nativeVariants=fs.readdirSync(data).filter(name=>/^(?:variants(?:\d+)?|models(?:\d+)?|models_other)\.pack$/.test(name)).map(name=>path.join(data,name));
  for(const file of [path.join(data,'anim2.pack'),...nativeVariants,...mods])for(const entry of packIndex(file)) {
    const name=normalise(entry.name);
    if(/\.(anim|wsmodel|variantmeshdefinition|rigid_model_v2)$/.test(name))entries.set(name,entry);
  }
  const read=name=>{const entry=entries.get(normalise(name));assert(entry,`Missing effective preview asset: ${name}`);return entryBytes(entry);};
  read.animationPaths=[...entries.keys()].filter(name=>name.endsWith('.anim'));
  read.meshRig=name=>{
    const entry=entries.get(normalise(name));assert(entry,`Missing effective mesh: ${name}`);
    if(entry.compressed)return rigidSkeleton(entryBytes(entry));
    const fd=fs.openSync(entry.file,'r'),bytes=Buffer.alloc(Math.min(entry.size,140));
    try {fs.readSync(fd,bytes,0,bytes.length,entry.offset);}finally {fs.closeSync(fd);}
    return rigidSkeleton(bytes);
  };
  return read;
}

export function rigidSkeleton(bytes) {
  assert(bytes.length>=140&&bytes.toString('ascii',0,4)==='RMV2','Invalid rigid model header');
  return bytes.toString('ascii',12,140).split('\0')[0].trim().toLowerCase();
}

// Resolve the effective geometry, rather than a DB animation key which can
// describe a mount or platform. Attached weapons have their own prop rigs.
export function bodyRigResolver(readAsset) {
  const cache=new Map(),visiting=new Set();
  const resolve=asset=>{
    asset=normalise(asset);
    if(cache.has(asset))return cache.get(asset);
    assert(!visiting.has(asset),`Cyclic model definition: ${asset}`);
    visiting.add(asset);
    try {
      let rigs;
      if(asset.endsWith('.rigid_model_v2'))rigs=[readAsset.meshRig?readAsset.meshRig(asset):rigidSkeleton(readAsset(asset))];
      else {
        const xml=readAsset(asset).toString('utf8');
        if(asset.endsWith('.wsmodel')) {
          const geometry=xml.match(/<geometry>\s*([^<]+?)\s*<\/geometry>/i)?.[1];
          assert(geometry,`Missing wrapper geometry: ${asset}`);rigs=[resolve(geometry)];
        } else {
          const slots=[...xml.matchAll(/<SLOT\b[^>]*\/>|<SLOT\b[^>]*>[\s\S]*?<\/SLOT>/g)].map(m=>m[0]);
          const body=slots.filter(s=>!/<SLOT\b[^>]*\battach_point="[^"]+"/.test(s));
          rigs=body.flatMap(s=>[...s.matchAll(/\bmodel="([^"]+)"/g)].map(m=>resolve(m[1])));
        }
      }
      const unique=[...new Set(rigs.filter(Boolean))];
      assert(unique.length<=1,`Conflicting body rigs: ${asset}: ${unique.join(', ')}`);
      const rig=unique[0]??'';cache.set(asset,rig);return rig;
    } finally {visiting.delete(asset);}
  };
  return resolve;
}

// Some reskins attach the same body twice: its embedded RMV materials and a
// WSModel overriding those materials. Keep the explicit material wrapper once.
// This only creates a private preview definition; the original mod is untouched.
export function deduplicateBody(xml,readAsset) {
  const slots=[...xml.matchAll(/<SLOT\b[^>]*\/>|<SLOT\b[^>]*>[\s\S]*?<\/SLOT>/g)].map(m=>m[0]);
  assert(slots.length,'No model slots found');
  const wrapped=new Set();
  for(const slot of slots)for(const m of slot.matchAll(/\bmodel="([^"]+\.wsmodel)"/gi)) {
    const wrapper=readAsset(m[1]).toString('utf8');
    const geometry=wrapper.match(/<geometry>([^<]+)<\/geometry>/)?.[1];
    assert(geometry,'WSModel missing geometry');wrapped.add(normalise(geometry));
  }
  const retained=slots.filter(slot=>{
    const refs=[...slot.matchAll(/\bmodel="([^"]+)"/g)].map(m=>normalise(m[1]));
    return !(refs.length===1&&refs[0].endsWith('.rigid_model_v2')&&wrapped.has(refs[0]));
  });
  assert(retained.length<slots.length,'No duplicate body geometry found');
  return '<VARIANT_MESH>\n'+retained.join('\n')+'\n</VARIANT_MESH>\n';
}
