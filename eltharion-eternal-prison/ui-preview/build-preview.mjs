import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';

const here=path.dirname(fileURLToPath(import.meta.url));
const mod=path.resolve(here,'..');
const {index,bytes}=await import(pathToFileURL(path.join(mod,'data.mjs')));
const manifest=JSON.parse(fs.readFileSync(path.join(mod,'.build-cache/manifest.json')));
const game=process.argv[2]??'D:/Steam/steamapps/common/Total War WARHAMMER III/data';
const loc=new Map();
for(const language of ['en','ru']){
 const pack=path.join(game,`local_${language}.pack`);
 for(const entry of index(pack).filter(e=>e.name.endsWith('.loc'))){
  const b=bytes(entry);let p=14;
  for(let n=0;n<b.readUInt32LE(10);n++){
   let len=b.readUInt16LE(p);p+=2;const key=b.toString('utf16le',p,p+len*2);p+=len*2;
   len=b.readUInt16LE(p);p+=2;const text=b.toString('utf16le',p,p+len*2);p+=len*2+1;
   if(text&&!text.includes('{{tr:'))loc.set(key,text);
  }
 }
}
const images=new Map();
for(const pack of fs.readdirSync(game).filter(n=>/^ui\d*\.pack$/.test(n)).sort()){
 for(const entry of index(path.join(game,pack)))images.set(entry.name.replaceAll('\\','/'),entry);
}
const assets=path.join(here,'assets');fs.mkdirSync(assets,{recursive:true});
function extract(key,file){
 const entry=images.get(key);if(!entry)return null;
 fs.writeFileSync(path.join(assets,file),bytes(entry));return 'assets/'+file;
}
const art={};
for(const state of ['active','selected','inactive','hover']){
 const name='button_square_medium_text_'+state+'.png';
 art[state]=extract('ui/skins/wh3_main_theme_caledor_sky/'+name,'button-'+state+'.png')
   ??extract('ui/skins/default/'+name,'button-'+state+'.png');
}
art.prison=extract('ui/skins/warhammer2/dungeon_header_icon.png','prison.png');
const athelArt={cellEmpty:'athel_tamarha_prison_empty.png',cellHover:'athel_tamarha_prison_hover.png',
 cellSelected:'athel_tamarha_prison_selected.png',circle:'athel_tamarha_building_frame_active.png',
 circleSelected:'athel_tamarha_building_frame_selected.png',panel:'athel_tamarha_tooltip_shards_bg.png',
 shards:'athel_tamarha_top_shards.png',ring:'dungeon_outer_ring.png',background:'dungeon_of_athel_tamarha_bg.png'};
for(const [key,name]of Object.entries(athelArt)){
 art[key]=extract('ui/skins/warhammer2/'+name,'athel-'+key+'.png');
 if(!art[key])throw Error('Missing native prison art: '+name);
}
let count=0;
const rows=manifest.catalog.map((row,i)=>{
 // The catalog's matching unit icon for Malus is a shipped placeholder.
 const portraitPath=row.key==='wh2_dlc14_def_malus_darkblade'
   ?'ui/portraits/faction_leaders/def_malus_0.png':row.portrait;
 const portrait=extract(portraitPath,'portrait-'+i+'.png');if(portrait)count++;
 const raceName=loc.get('cultures_subcultures_name_'+row.race)||loc.get('cultures_name_'+row.race.replace('_sc_','_'))||'Другая раса';
 return {key:row.key,name:loc.get(row.name_key)||row.name,race:row.race,raceName,portrait,searchName:row.name};
}).sort((a,b)=>a.name.localeCompare(b.name,'ru'));
const patrons={
 wh3_dlc20_kho_valkia:'wh3_main_sc_kho_khorne',wh3_dlc20_nur_festus:'wh3_main_sc_nur_nurgle',
 wh3_dlc20_tze_vilitch:'wh3_main_sc_tze_tzeentch',wh3_dlc20_sla_azazel:'wh3_main_sc_sla_slaanesh',
};
const normalizeRace=name=>name.toLowerCase().replaceAll('ё','е').replace(/^хорн$/,'кхорн');
const raceKeys=new Map(rows.map(row=>[normalizeRace(row.raceName),row.race]));
const bonuses={};
const table=fs.readFileSync(path.join(mod,'BONUS-OPTIONS.md'),'utf8');
for(const line of table.split(/\r?\n/).filter(line=>line.startsWith('| ')).slice(1)){
 const [label,first,last,reward]=line.split('|').slice(1,-1).map(cell=>cell.trim());
 const name=label.replaceAll('**','').replace(' ✓','');
 const race=raceKeys.get(normalizeRace(name));
 if(!race||bonuses[race]||!first||!last||!reward)throw Error('Invalid bonus row: '+label);
 bonuses[race]={name,first,last,reward,approved:label.includes('✓')};
}
if(Object.keys(bonuses).length!==new Set(rows.map(row=>row.race)).size)throw Error('Incomplete collection bonus table');
fs.writeFileSync(path.join(here,'data.js'),'window.PRISON_PREVIEW_DATA='+JSON.stringify({rows,art,bonuses,patrons,baseline:manifest.version})+';\n');
fs.writeFileSync(path.join(here,'.runtime-node.txt'),process.execPath+'\n');
console.log(`Preview: ${rows.length} lords, ${new Set(rows.map(r=>r.race)).size} races, ${count} portraits. No game files changed.`);
