import fs from 'node:fs';
import {fileURLToPath} from 'node:url';
import {packIndex,decode} from '../changeling-form-preview/game-data.mjs';

const labels={money_crafting:'Мастерские',money_thieves:'Доход от поселения',food_kidnappers:'Производство пищи',food_raiding_camp:'Лагерь налётчиков',warpstone_mine:'Шахты распространения',warpstone_refinery:'Переработка варп-камня',warpstone_strip_mine:'Добыча варп-камня',discovery_assassins:'Скрытность · убийцы',discovery_deeper_tunnels:'Глубокие туннели',settlement_stronghold:'Подземная крепость',settlement_warren:'Подземное логово',annexation_doomsday:'Сфера Рока',annexation_war_camp:'Военный лагерь',annexation_plague_cauldron:'Чумной котёл'};
export function createCatalog(gameData='D:/Steam/steamapps/common/Total War WARHAMMER III/data'){
 const index=packIndex(gameData+'/db.pack');
 const tables={};
 for(const t of ['building_levels','building_effects_junction','campaign_building_level_factorial_effect_junctions','building_culture_variants','building_chains','building_chain_sets','building_chain_set_items','slot_template_permitted_building_chains'])tables[t]=index.filter(e=>e.name.startsWith(`db\\${t}_tables\\`)).flatMap(decode);
 return buildCatalog(tables);
}
export function buildCatalog(tables){
 const nameKey=v=>'building_culture_variants_name_'+v.building+v.culture+(v.subculture??'')+(v.faction??'');
 const table=t=>tables[t]??[];
 const effects=table('building_effects_junction'),factors=table('campaign_building_level_factorial_effect_junctions'),variants=table('building_culture_variants');
 const permitted=table('slot_template_permitted_building_chains').filter(r=>['wh2_dlc12_underempire','wh2_dlc12_underempire_laboratory'].includes(r.slot_template)&&!r.remove);
 const sets=new Set(permitted.map(r=>r.chain_set).filter(Boolean));
 let changed=true;while(changed){changed=false;for(const r of table('building_chain_sets'))if(sets.has(r.key)&&r.parent_set&&!sets.has(r.parent_set)){sets.add(r.parent_set);changed=true;}}
 const refs=[...permitted,...table('building_chain_set_items').filter(r=>sets.has(r.set)&&!r.remove)];
 const chains=new Set(refs.map(r=>r.chain).filter(Boolean)),supers=new Set(refs.map(r=>r.super_chain).filter(Boolean));
 for(const r of table('building_chains'))if(supers.has(r.building_superchain))chains.add(r.key);
 const skaven=new Set(variants.filter(v=>v.culture==='wh2_main_skv_skaven'&&!v.disables).map(v=>v.building));
 const builds={};
 for(const r of table('building_levels').filter(r=>chains.has(r.chain)&&skaven.has(r.level_name)&&!r.level_name.includes('endgame_under_empire'))){
  const key=r.level_name,family=r.chain.replace(/^wh2_dlc(12|14)_under_empire_/,'');
  const b={chain:r.chain,tier:r.level+1,flat_gold:0,share:0,upkeep:r.upkeep_cost,food:0,warp:0,spread:0,discovery:0,label:labels[family]??'Лаборатория колдуна',project:family.startsWith('annexation_'),protected:key.includes('special_warlock_lab'),effects:[]};
  for(const e of effects.filter(e=>e.building===key)){
   b.effects.push({key:e.effect,value:e.value,damaged:e.value_damaged,ruined:e.value_ruined});
   if(/^wh_main_effect_economy_gdp_(manufacture|other)$/.test(e.effect))b.flat_gold+=e.value;
   if(e.effect==='wh2_dlc11_effect_percentage_region_income')b.share+=e.value/100;
   if(/pooled_resource_skaven_food_under_empire_(consumed|produced)/.test(e.effect))b.food+=e.value;
   if(e.effect==='wh3_dlc29_pooled_resource_warpstone_buildings')b.warp+=e.value;
   if(e.effect==='wh2_dlc12_effect_under_empire_expansion')b.spread+=e.value;
  }
  for(const f of factors.filter(f=>f.building_level===key&&f.factorial_effect==='skaven_discoverability_buildings'))b.discovery+=f.value;
  const all=variants.filter(v=>v.building===key&&v.culture==='wh2_main_skv_skaven');
  const v=all.find(v=>!v.faction&&!v.disables)??all.find(v=>!v.disables);
  b.generic_variant=all.some(v=>!v.faction&&!v.disables);
  b.label_key=v?.short_description??key;
  b.name_key=v?nameKey(v):null;
  b.variants=Object.fromEntries(all.filter(v=>v.faction).map(v=>[v.faction,{icon:'ui/buildings/icons/'+v.icon+'.png',label_key:v.short_description,name_key:nameKey(v),disabled:v.disables}]));
  b.icon='ui/buildings/icons/'+(v?.icon??'skaven_under_empire_warren')+'.png';
  const sections={settlement_stronghold:'capture',settlement_warren:'capture',discovery_assassins:'stealth',discovery_deeper_tunnels:'stealth',food_kidnappers:'food',food_raiding_camp:'food',money_crafting:'gold',money_thieves:'gold',warpstone_mine:'gold',warpstone_refinery:'warp',warpstone_strip_mine:'warp'};
  b.section=b.project?'projects':sections[family]??'landmark';
  b.categories=[];
  if(!b.project&&!b.protected){
   if(b.flat_gold||b.share)b.categories.push('gold');if(b.food>0)b.categories.push('food');if(b.warp>0)b.categories.push('warp');
   if(b.spread>0)b.categories.push('spread');if(b.discovery<0)b.categories.push('stealth');
  }
  if(!b.categories.length)b.categories.push(b.project?'projects':'other');
  builds[key]=b;
 }
 const starters=Object.keys(builds).filter(k=>builds[k].tier===1&&!builds[k].project&&!builds[k].protected).sort();
 return {builds,starters,food_resource:'skaven_food',warp_resource:'wh3_dlc29_skv_warpstone'};
}
function lua(value){
 if(value===null)return 'nil';if(typeof value==='object')return '{'+(Array.isArray(value)?value.map(lua):Object.entries(value).map(([k,v])=>'['+JSON.stringify(k)+']='+lua(v))).join(',')+'}';
 return JSON.stringify(value);
}
export function writeCatalog(gameData){const catalog=createCatalog(gameData);const output=new URL('./catalog.lua',import.meta.url);fs.writeFileSync(output,'-- Generated from installed campaign DB; rebuild after a game update.\nreturn '+lua(catalog)+'\n');return catalog;}
if(process.argv[1]&&fileURLToPath(import.meta.url)===fs.realpathSync(process.argv[1])){const c=writeCatalog(process.argv[2]);console.log('Catalog levels:',Object.keys(c.builds).length);}
