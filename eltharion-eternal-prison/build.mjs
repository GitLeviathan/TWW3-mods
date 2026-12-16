import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {crc32,deflateSync} from 'node:zlib';
import {modPack,readEntry} from '../mod-tools/pack.mjs';
import {index,decode,encode} from './data.mjs';
import {patrons,readBonuses} from './bonus-data.mjs';
import {writeBonusEffects} from './bonus-effects.mjs';

const here=path.dirname(fileURLToPath(import.meta.url));
const game=process.argv[2]??'D:/Steam/steamapps/common/Total War WARHAMMER III/data';
const cache=path.join(here,'.build-cache');fs.mkdirSync(cache,{recursive:true});
// For structural verification only; vanilla layout is never shipped/replaced.
fs.writeFileSync(path.join(cache,'native-prison.twui.xml'),readEntry(path.join(game,'ui3.pack'),'ui\\campaign ui\\dungeon_of_athel_tamarha.twui.xml'));
fs.writeFileSync(path.join(cache,'native-hud.twui.xml'),readEntry(path.join(game,'ui3.pack'),'ui\\campaign ui\\hud_campaign.twui.xml'));
const assets=new Map();
const asset=(name,data)=>assets.set(name.replaceAll('/','\\'),Buffer.isBuffer(data)?data:Buffer.from(data));
const warnings=[];
const tables=['agent_subtypes','faction_agent_permitted_subtypes','factions','main_units','land_units','campaign_character_art_sets'];
const data=Object.fromEntries(tables.map(t=>[t,new Map()]));
const nativeAgentTypes=new Map();
const log=path.join(process.env.APPDATA??'C:/Users/moroz/AppData/Roaming','The Creative Assembly/Warhammer3/logs/modified.log');
const active=fs.existsSync(log)?[...fs.readFileSync(log,'utf8').matchAll(/^Mod: (.+)$/gm)].map(m=>m[1].trim()):[];
const workshop=process.env.TWW3_WORKSHOP??'D:/Steam/steamapps/workshop/content/1142710';
const lookup=new Map(fs.readdirSync(game).filter(n=>n.endsWith('.pack')).map(n=>[n,path.join(game,n)]));
function walk(folder){
  if(!fs.existsSync(folder))return;
  for(const entry of fs.readdirSync(folder,{withFileTypes:true})){
    const file=path.join(folder,entry.name);
    if(entry.isDirectory())walk(file);
    else if(entry.name.endsWith('.pack')&&!lookup.has(entry.name))lookup.set(entry.name,file);
  }
}
if(active.some(n=>!lookup.has(n)))walk(workshop);
const sources=[path.join(game,'db.pack'),...active.toReversed().map(n=>lookup.get(n)).filter(Boolean)];
for(const file of [...new Set(sources)]){
  for(const entry of index(file)){
    const table=tables.find(t=>entry.name.startsWith(`db\\${t}_tables\\`));
    if(!table)continue;
    try{
      for(const row of decode(entry,table)){
        if(file===sources[0]&&table==='campaign_character_art_sets'&&row.agent_subtype&&row.agent_type){
          if(!nativeAgentTypes.has(row.agent_subtype))nativeAgentTypes.set(row.agent_subtype,new Set());
          nativeAgentTypes.get(row.agent_subtype).add(row.agent_type);
        }
        const key=table==='main_units'?row.unit:table==='faction_agent_permitted_subtypes'?`${row.faction}:${row.agent}:${row.subtype}`:table==='campaign_character_art_sets'?row.art_set_id:row.key;
        data[table].set(key,row);
      }
    }catch(error){
      if(file===sources[0])throw error;
      warnings.push(`${path.basename(file)} ${entry.name}: ${error.message}`);
    }
  }
}
const votes=new Map();
for(const row of data.faction_agent_permitted_subtypes.values()){
  const faction=data.factions.get(row.faction);
  if(row.agent!=='general'||row.mod_disabled||!faction||faction.is_quest_faction||/prologue|_qb\d*$|chaos_invasion_confederation_owner/.test(row.faction))continue;
  if(!votes.has(row.subtype))votes.set(row.subtype,new Map());
  const race=faction.subculture;
  votes.get(row.subtype).set(race,(votes.get(row.subtype).get(race)??0)+1);
}
const iconPaths=new Set();
for(const file of fs.readdirSync(game).filter(n=>/^ui\d*\.pack$/.test(n))){
  for(const entry of index(path.join(game,file)))if(entry.name.startsWith('ui\\portraits\\')||entry.name.startsWith('ui\\units\\icons\\'))iconPaths.add(entry.name.replaceAll('\\','/'));
}
const catalog=[];
const seen=new Set();
const racesByCode=new Map();
for(const row of data.factions.values()){
  const code=row.subculture?.match(/_sc_([a-z]+)_/)?.[1];
  if(code&&!/_pro_|prologue|rogue/.test(row.subculture)){
    const previous=racesByCode.get(code);
    if(!previous||row.subculture.length<previous.length)racesByCode.set(code,row.subculture);
  }
}
const warriors=new Set(['wh3_main_dae_belakor']);
const raceOverrides={...patrons,'wh3_dlc29_chs_glottkin':'wh3_main_sc_nur_nurgle'};
const portraitOverrides={
  wh2_dlc14_def_malus_darkblade:'def_malus_0',
  wh_main_dwf_thorgrim_grudgebearer:'dwf_throne_of_power_0',
  wh_main_emp_karl_franz:'emp_ch_karl_2h_hammer_0',
  wh3_dlc24_cth_yuan_bo:'cth_jade_dragon_human_0',
  wh3_main_cth_miao_ying:'cth_storm_dragon_human_0',
  wh3_main_cth_zhao_ming:'cth_iron_dragon_human_0',
};
const leaders=[...iconPaths].filter(p=>p.startsWith('ui/portraits/faction_leaders/'));
function scoredPortrait(key,suffix){
  const ignored=new Set(['main','dlc','prince','lord','the','von','con','cha','chs','high','dark','great','king','wh']);
  const tokens=[...new Set((key+'_'+suffix).split('_').filter(t=>t.length>=4&&!ignored.has(t)&&!/^dlc\d+$/.test(t)))];
  const ranked=leaders.map(file=>{
    const words=path.posix.basename(file,'.png').split('_');
    const matched=tokens.filter(t=>words.includes(t));
    return {file,score:matched.reduce((n,t)=>n+t.length*t.length,0)-words.length};
  }).filter(r=>r.score>10).sort((a,b)=>b.score-a.score||a.file.localeCompare(b.file));
  return ranked[0]?.file;
}
const artsets=new Map();
const agentTypes=new Map();
for(const row of data.campaign_character_art_sets.values()){
  if(row.agent_subtype&&!row.faction)artsets.set(row.agent_subtype,row.art_set_id);
  if(row.agent_subtype&&row.agent_type){
    if(!agentTypes.has(row.agent_subtype))agentTypes.set(row.agent_subtype,new Set());
    agentTypes.get(row.agent_subtype).add(row.agent_type);
  }
}
for(const subtype of data.agent_subtypes.values()){
  if(subtype.key==='wh2_dlc15_hef_eltharion'||subtype.recruitment_category!=='legendary_lords'||!subtype.show_in_ui)continue;
  const unit=data.main_units.get(subtype.associated_unit_override);
  const races=votes.get(subtype.key);
  // Reskins can replace an art-set row without repeating its subtype. Keep
  // vanilla agent identity as evidence; effective art is only a fallback for
  // new modded characters, not a way to turn a named hero into a lord.
  const types=nativeAgentTypes.get(subtype.key)??agentTypes.get(subtype.key);
  const isGeneral=types?.has('general')||(!types?.size&&races?.size);
  if(!unit||unit.caste!=='lord'||!isGeneral||/_(?:fe|mp|qb\d*|quest_battle)$/.test(subtype.key))continue;
  const isDaniel=/^wh3_main_dae_daemon_prince(?:_(?:khorne|nurgle|slaanesh|tzeentch))?$/.test(subtype.key);
  const sourceKey=subtype.key.replace(/^vco_/,'');
  const key=isDaniel?'wh3_main_dae_daemon_prince':sourceKey;
  if(key==='wh2_dlc15_hef_eltharion')continue;
  if(seen.has(key))continue;seen.add(key);
  const code=sourceKey.match(/^wh\d?_(?:main|dlc\d+|pro\d+)_([a-z]+)_/)?.[1];
  if(!racesByCode.has(code)&&!races?.size&&!isDaniel)continue;
  const race=raceOverrides[sourceKey]??(isDaniel?'wh3_main_sc_dae_daemons':warriors.has(sourceKey)?'wh_main_sc_chs_chaos':
    racesByCode.get(code)??[...races].sort((a,b)=>b[1]-a[1]||a[0].localeCompare(b[0]))[0][0]);
  const unitSuffix=unit.unit.replace(/^wh\d?_(?:main|dlc\d+|pro\d+)_/,'').replace('_cha_','_');
  const artSuffix=(artsets.get(subtype.key)??'').replace(/^.*art_set_/,'');
  const candidates=[`ui/portraits/faction_leaders/${portraitOverrides[sourceKey]}.png`,
    `ui/portraits/faction_leaders/${artSuffix}_0.png`,`ui/portraits/units/no_culture/${artSuffix}_0.png`,
    `ui/portraits/faction_leaders/${unitSuffix}.png`,`ui/portraits/units/no_culture/${unitSuffix}.png`,`ui/units/icons/${unit.unit}.png`];
  const portrait=candidates.find(p=>iconPaths.has(p))??scoredPortrait(sourceKey,artSuffix);
  catalog.push({key,race,unit:unit.unit,category:'legendary_lords',
    name:subtype.key.replace(/^wh\d?_(?:main|dlc\d+|pro\d+)_\w+?_/,'').replaceAll('_',' '),
    name_key:`land_units_onscreen_name_${unit.land_unit}`,
    portrait:portrait??'ui/skins/warhammer2/prisoner_silhouette.png'});
}
catalog.sort((a,b)=>a.key.localeCompare(b.key));
if(catalog.length<50)throw Error(`Incomplete catalog (${catalog.length})`);
function lua(value){
  if(typeof value==='string')return '"'+value.replaceAll('\\','\\\\').replaceAll('"','\\"').replaceAll('\n','\\n').replaceAll('\r','\\r')+'"';
  if(Array.isArray(value))return '{'+value.map(lua).join(',')+'}';
  if(value&&typeof value==='object')return '{'+Object.entries(value).map(([k,v])=>`[${lua(k)}]=${lua(v)}`).join(',')+'}';
  return String(value);
}
const definitions=Object.fromEntries(catalog.map(r=>[r.key,r]));
const {racial:rewardDefinitions,personal:personalDefinitions}=writeBonusEffects(game,asset,readBonuses(),data.main_units,data.land_units);
const modules=['collection','adapter','race_bonuses','bonus_ui','ui'].map(name=>`local ${name}=(function()\n${fs.readFileSync(path.join(here,name.replace('_','-')+'.lua'),'utf8')}\nend)()\n`);
modules.push('local catalog='+lua(definitions)+'\n','local bonus_definitions='+lua(rewardDefinitions)+'\n',
  'local personal_definitions='+lua(personalDefinitions)+'\n','local patrons='+lua(patrons)+'\n',
  fs.readFileSync(path.join(here,'campaign.lua'),'utf8'));
asset('script/campaign/mod/codex_eltharion_eternal_prison.lua',modules.join('\n'));

// A private native action only releases the ordinary slot: no execution,
// indoctrination rewards, faction effects or audio from those vanilla actions.
function u32(n){const b=Buffer.alloc(4);b.writeUInt32LE(n);return b;}
function str(s){const data=Buffer.from(s),h=Buffer.alloc(2);h.writeUInt16LE(data.length);return Buffer.concat([h,data]);}
const transferAction='codex_eltharion_eternal_transfer';
asset(`db/campaign_prison_actions_tables/${transferAction}`,Buffer.concat([
  u32(0xfffefdfc),u32(1),Buffer.from([1]),u32(1),str(transferAction),str('RELEASE'),
  Buffer.from([0,0]),u32(9999999),Buffer.from([0]),
]));
// The engine resolves eligible prison actions through a campaign group.
// Match the native indoctrination group's warden criterion for the private RELEASE.
for (const [table,row] of [
  ['campaign_groups',{id:transferAction}],
  ['campaign_group_members',{group:transferAction,id:transferAction,priority:0}],
  ['campaign_group_member_criteria_factions',{faction:'wh2_main_hef_yvresse',member:transferAction,context:'ACTOR'}],
  ['campaign_group_campaign_prison_actions',{campaign_group:transferAction,prison_action:transferAction}],
]) asset(`db/${table}_tables/${transferAction}`,encode(table,[row]));

const prefix='ui/campaign ui/codex_eltharion_prison/';
const skin='ui/skins/default/';
function pixel(name,color){
  function chunk(type,data){const value=Buffer.concat([Buffer.from(type),data]);return Buffer.concat([u32be(data.length),value,u32be(crc32(value))]);}
  function u32be(n){const b=Buffer.alloc(4);b.writeUInt32BE(n);return b;}
  const header=Buffer.alloc(13);header.writeUInt32BE(1);header.writeUInt32BE(1,4);header[8]=8;header[9]=6;
  const file=prefix+name+'.png';
  asset(file,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',deflateSync(Buffer.from('00'+color+'ff','hex'))),chunk('IEND',Buffer.alloc(0))]));
  return file;
}
const nativeSkin='ui/skins/warhammer2/';
const cave=nativeSkin+'dungeon_of_athel_tamarha_bg.png';
const rune=nativeSkin+'dungeon_outer_ring.png';
const shards=nativeSkin+'athel_tamarha_tooltip_shards_bg.png';
const mask=nativeSkin+'athel_tamarha_portrait_mask.png';
const disc=nativeSkin+'athel_tamarha_building_frame_active.png';
const sign=nativeSkin+'dungeon_header_icon.png';
const silhouette=nativeSkin+'prisoner_silhouette.png';
const wash=pixel('background','07151e');
const paper=pixel('bonus-background','102631');
const hoverPaper=pixel('row-hover','254552');
const selectedPaper=pixel('row-selected','315968');
const edge=pixel('edge','5c8390');
const prisonFrame=state=>nativeSkin+'athel_tamarha_prison_'+state+'.png';
const guid=key=>{const h=crypto.createHash('sha256').update('codex-eltharion-prison:'+key).digest('hex').toUpperCase();return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,32)}`;};
let components=[],links=[];
function component(id,x,y,w,h,options={}){
  const {text=true,button=false,images=[],font=14,align='Left',priority=5,wrap=false,textY='0.00,0.00',masked=false}=options;
  const states=button?['active','hover','selected','inactive']:['active'];
  const artLayers=images.map(image=>typeof image==='string'?{path:image}:image);
  const imageList=artLayers.map((image,i)=>`<component_image this="${guid(id+'image'+i)}" uniqueguid="${guid(id+'image'+i)}" imagepath="${image.path}"/>`).join('');
  const stateList=states.map(state=>{
    const art=artLayers.map((image,i)=>{
      if(image.states&&!image.states.includes(state))return '';
      const {x=0,y=0,width=w,height=h,colour}=image;
      return `<image this="${guid(id+state+'metric'+i)}" uniqueguid="${guid(id+state+'metric'+i)}" componentimage="${guid(id+'image'+i)}" offset="${x}.00,${y}.00" width="${width}" height="${height}"${colour?` colour="${colour}"`:''}/>`;
    }).join('');
    const content=text?`<component_text textvalign="Center" texthalign="${align}" texthbehaviour="${wrap?'Resize':'Never split'}" textxoffset="4.00,4.00" textyoffset="${textY}" font_m_font_name="body" font_m_size="${font}" font_m_colour="${state==='inactive'?'#98B0B6FF':'#F3E9CBFF'}" font_m_leading="2" fontcat_name="body_12"/>`:'';
    const route={active:[[0,'hover']],hover:[[1,'active']]}[state];
    const transitions=button&&route?'<transitionmap>'+route.map(([index,target])=>`<transition index="${index}" transition_m_target_state="${guid(id+target)}"/>`).join('')+'</transitionmap>':'';
    return `<${state} this="${guid(id+state)}" uniqueguid="${guid(id+state)}" name="${state}" width="${w}" height="${h}" interactive="${button&&state!=='inactive'}">${art?'<imagemetrics>'+art+'</imagemetrics>':''}${content}${transitions}</${state}>`;
  }).join('');
  components.push(`<${id} this="${guid(id)}" id="${id}" uniqueguid="${guid(id)}" currentstate="${guid(id+'active')}" defaultstate="${guid(id+'active')}" offset="${x}.00,${y}.00" priority="${priority}" tooltipslocalised="false" allowhorizontalresize="false" allowverticalresize="false"${masked?` maskimage="${guid(id+'image0')}"`:''}>${imageList?'<componentimages>'+imageList+'</componentimages>':''}<states>${stateList}</states></${id}>`);
  links.push(`<${id} this="${guid(id)}"/>`);
}
function layout(owner,w,h,existing=false){
  const root=guid(owner+'root'),rootState=guid(owner+'rootstate');
  const hierarchy=existing?'':links.join('');
  if(!existing)component(owner,0,0,w,h,{text:false,images:owner==='codex_eltharion_prison'?[cave,{path:wash,colour:'#FFFFFFD0'}]:[],priority:50});
  const ownerLink=existing?links.pop():links.pop().replace('/>',`>${hierarchy}</${owner}>`);
  const xml=`<?xml version="1.0"?><layout version="142"><hierarchy><root this="${root}">${ownerLink}</root></hierarchy><components><root this="${root}" id="root" uniqueguid="${root}" currentstate="${rootState}" defaultstate="${rootState}"><states><active this="${rootState}" uniqueguid="${rootState}" name="active" width="${w}" height="${h}"/></states></root>${components.join('')}</components></layout>`;
  components=[];links=[];return owner==='codex_eltharion_prison_entry'?xml:xml.replaceAll('><','>\n<');
}
const label=(id,x,y,w,h,o={})=>component('epr_'+id,x,y,w,h,o);
function button(id,x,y,w,h){
  // The actual face of the 46px source ends at y=32. Its lower area is shadow.
  const height=Math.round(h*46/32);
  const images=[['active',['active']],['hover',['hover']],['selected',['selected']],['inactive',['inactive']]]
    .map(([state,states])=>({path:skin+'button_square_medium_text_'+state+'.png',height,states}));
  label(id,x,y,w,h,{button:true,align:'Center',images});
}
function quietButton(id,x,y,w,h,{align='Center',flat=false,font=14,wrap=false}={}){
  const images=[...(flat?[]:[{path:paper,states:['active','inactive']}]),
    {path:hoverPaper,states:['hover']},{path:selectedPaper,states:['selected']}];
  label(id,x,y,w,h,{button:true,align,font,wrap,images});
}
function portrait(id,x,y,size){
  label(id+'_mask',x,y,size,size,{text:false,images:[mask],masked:true});
  label(id,0,0,size,Math.round(size*115/85),{text:false,images:[silhouette],priority:6});
  const child=links.pop(),parent=links.pop();
  links.push(parent.replace('/>',`>${child}</epr_${id}_mask>`));
}
for(const compact of [false,true]){
  const width=compact?980:1100,height=compact?552:672;
  const gridTop=compact?122:152,navY=compact?63:82,navH=compact?30:34;
  const leftWidth=compact?155:178,gridX=leftWidth+33;
  const right=compact?664:751,rightWidth=width-right-18,footer=compact?450:572;
  const cardW=Math.floor((right-gridX-12-24)/4),cardH=compact?148:191;
  const diamond=Math.min(cardW-4,cardH-49),detailHeight=footer-gridTop-8;
  const detailDiamond=compact?94:131;
  label('rune',width-414,56,394,394,{text:false,priority:1,images:[{path:rune,colour:'#FFFFFF28'}]});
  label('sigil',19,14,30,37,{text:false,images:[sign]});
  label('title',62,compact?6:12,compact?390:472,compact?26:30,{font:compact?18:21});
  quietButton('back',width-240,17,222,34,{flat:true});
  label('capacity',62,compact?34:46,compact?620:720,compact?22:26);
  label('header_line',18,compact?56:75,width-36,1,{text:false,images:[edge]});
  button('all',18,navY,208,navH);button('captured',234,navY,270,navH);button('native',512,navY,214,navH);
  button('bonuses',width-190,navY,172,navH);
  label('race_title',18,gridTop-24,leftWidth,22);
  label('race_side',18,gridTop,leftWidth,detailHeight,{text:false,images:[{path:paper,colour:'#FFFFFFE0'}],priority:2});
  for(let i=1;i<=8;i++)quietButton('race_pick'+i,21,gridTop+3+(i-1)*(compact?33:39),leftWidth-6,compact?31:37,{align:'Left',font:12,wrap:true});
  const raceFooter=gridTop+detailHeight-31;
  const racePageWidth=leftWidth-118;
  quietButton('race_previous',21,raceFooter,51,26,{font:11});
  label('race_page',76,raceFooter,racePageWidth,26,{align:'Center',font:11});
  quietButton('race_next',80+racePageWidth,raceFooter,53,26,{font:11});
  label('race',gridX,gridTop-24,235,22);
  label('progress',gridX+236,gridTop-24,right-gridX-250,22,{align:'Right',font:12});
  label('empty_roster',gridX,gridTop+26,right-gridX-12,44,{align:'Center',wrap:true});
  for(let i=1;i<=8;i++){
    const col=(i-1)%4,row=Math.floor((i-1)/4),x=gridX+col*(cardW+8),y=gridTop+row*(cardH+7);
    const frame={x:Math.floor((cardW-diamond)/2),y:2,width:diamond,height:diamond};
    label('card'+i,x,y,cardW,cardH,{text:false,button:true,priority:3,images:[
      {...frame,path:prisonFrame('empty'),states:['active','inactive']},
      {...frame,path:prisonFrame('hover'),states:['hover']},
      {...frame,path:prisonFrame('selected'),states:['selected']},
    ]});
    const portraitSize=Math.round(diamond*120/181);
    portrait('portrait'+i,x+Math.floor((cardW-portraitSize)/2),y+2+Math.floor((diamond-portraitSize)/2)-2,portraitSize);
    label('name'+i,x+1,y+diamond+4,cardW-2,28,{font:compact?10:12,align:'Center',wrap:true});
    label('status'+i,x+1,y+diamond+32,cardW-2,17,{font:10,align:'Center'});
  }
  label('selected_backdrop',right,gridTop,rightWidth,detailHeight,{text:false,images:[{path:paper,colour:'#FFFFFFD8'},{path:shards,colour:'#FFFFFF99'}],priority:2});
  label('selected_name',right+8,gridTop+6,rightWidth-16,32,{font:compact?14:17,align:'Center'});
  label('selected_race',right+8,gridTop+39,rightWidth-16,20,{align:'Center',font:12});
  const detailY=gridTop+61,detailXPosition=right+Math.floor((rightWidth-detailDiamond)/2);
  label('selected_frame',detailXPosition,detailY,detailDiamond,detailDiamond,{text:false,images:[prisonFrame('selected')],priority:3});
  const detailPortrait=Math.round(detailDiamond*120/181);
  portrait('selected_portrait',right+Math.floor((rightWidth-detailPortrait)/2),detailY+Math.floor((detailDiamond-detailPortrait)/2)-3,detailPortrait);
  label('selected_status',right+8,detailY+detailDiamond,rightWidth-16,23,{font:12,align:'Center'});
  label('selected_reward',right+8,detailY+detailDiamond+23,rightWidth-16,36,{font:compact?10:11,align:'Center',wrap:true});
  const medallionY=detailY+detailDiamond+60,medallionSize=compact?36:52;
  label('selected_race_count',right+24,medallionY,medallionSize,medallionSize,{font:12,align:'Center',images:[disc]});
  label('selected_rule',right+32+medallionSize,medallionY,rightWidth-medallionSize-46,medallionSize,{font:11,wrap:true});
  quietButton('selected_bonus',right+14,footer-77,rightWidth-28,26,{flat:true});
  button('transfer',right+14,footer-47,rightWidth-28,30);
  const pagerX=gridX+Math.floor((right-gridX-290)/2);
  button('previous',pagerX,footer,98,33);label('page',pagerX+106,footer,78,33,{align:'Center'});button('next',pagerX+192,footer,98,33);
  label('feedback',18,footer+36,width-36,24,{font:12});
  button('buy',width-310,footer,292,34);
  button('confirm_buy',width-450,footer,290,34);
  button('cancel_buy',width-150,footer,132,34);
  label('disclosure',18,footer+65,width-36,25,{font:12});
  const detailX=330, detailWidth=width-detailX-18;
  label('bonus_backdrop',detailX,gridTop,detailWidth,compact?320:400,{text:false,images:[paper,{path:shards,colour:'#FFFFFF88'}],priority:2});
  button('bonus_filter',18,gridTop,295,31);
  for(let i=1;i<=7;i++)quietButton('bonus_race'+i,18,gridTop+39+(i-1)*36,295,33,{align:'Left'});
  button('bonus_prev',18,gridTop+297,100,30);
  label('bonus_page',124,gridTop+297,83,30,{align:'Center'});
  button('bonus_next',212,gridTop+297,101,30);
  label('bonus_title',detailX+15,gridTop+10,detailWidth-30,34,{font:20});
  label('bonus_status',detailX+15,gridTop+45,detailWidth-30,25);
  ['current','first','last','reward'].forEach((part,i)=>{
    const y=gridTop+77+i*(compact?58:69);
    label('bonus_'+part+'_label',detailX+15,y,detailWidth-30,20,{font:13});
    label('bonus_'+part,detailX+15,y+20,detailWidth-30,compact?36:43,{font:14,wrap:true});
  });
  asset(prefix+(compact?'panel_compact.twui.xml':'panel.twui.xml'),layout('codex_eltharion_prison',width,height));
}
{
  label('hud_toggle',0,0,38,38,{button:true,text:false,images:[sign]});
  asset(prefix+'bonus_hud.twui.xml',layout('codex_prison_bonus_hud',38,38));
  label('hud_backdrop',0,0,480,351,{text:false,images:[paper],priority:1});
  label('hud_title',14,8,355,26,{font:18});
  button('hud_close',398,6,68,28);
  label('hud_note',14,39,452,25,{font:12});
  for(let i=1;i<=3;i++){
    const y=69+(i-1)*72;
    label('hud_race'+i,14,y,452,19);
    label('hud_effect'+i,14,y+19,452,28,{font:12,wrap:true});
    label('hud_reward'+i,14,y+47,452,23,{font:11,wrap:true});
  }
  button('hud_prev',14,291,80,25);
  label('hud_page',102,291,70,25,{align:'Center'});
  button('hud_next',180,291,84,25);
  button('hud_details',14,320,452,26);
  asset(prefix+'bonus_popup.twui.xml',layout('codex_prison_bonus_popup',480,351));
}
// Match the native room buttons: dark disk, gold prison rune, luminous frame.
// Use native art by reference; no game textures or native callbacks are copied.
{
  const id='epr_section_collection',nativeSkin='ui/skins/warhammer2/';
  const entrySize=120;
  const scaleEntry=value=>Math.round(value*entrySize/109);
  const pictures=['athel_tamarha_prison_bg.png','dungeon_header_icon.png',
    'athel_tamarha_building_frame_active.png','athel_tamarha_building_frame_hover.png',
    'athel_tamarha_building_frame_selected.png'];
  const states=['active','hover','down','down_off','selected'];
  const art=pictures.map((p,i)=>`<component_image this="${guid(id+'image'+i)}" uniqueguid="${guid(id+'image'+i)}" imagepath="${nativeSkin+p}"/>`).join('');
  const metric=(state,i,x,y,w,h,colour='')=>`<image this="${guid(id+state+'metric'+i)}" uniqueguid="${guid(id+state+'metric'+i)}" componentimage="${guid(id+'image'+i)}" offset="${scaleEntry(x)}.00,${scaleEntry(y)}.00" width="${scaleEntry(w)}" height="${scaleEntry(h)}"${colour?` colour="${colour}"`:''}/>`;
  const stateXml=states.map(state=>{
    const frame=state==='hover'?3:state==='selected'?4:2;
    const transitions=state==='active'?[[0,'hover']]:state==='hover'?[[1,'active'],[2,'down']]:state==='down'?[[1,'down_off'],[3,'hover']]:state==='down_off'?[[0,'down']]:[];
    return `<${state} this="${guid(id+state)}" uniqueguid="${guid(id+state)}" name="${state}" width="${entrySize}" height="${entrySize}" interactive="true"><imagemetrics>${metric(state,0,4,4,102,102,'#FFFFFF8C')}${metric(state,1,25,17,59,75,'#FFFFFFB4')}${metric(state,frame,-5,-5,120,120)}</imagemetrics>${transitions.length?'<transitionmap>'+transitions.map(([index,target])=>`<transition index="${index}" transition_m_target_state="${guid(id+target)}"/>`).join('')+'</transitionmap>':''}</${state}>`;
  }).join('');
  components.push(`<${id} this="${guid(id)}" id="${id}" uniqueguid="${guid(id)}" currentstate="${guid(id+'active')}" defaultstate="${guid(id+'active')}" offset="0.00,0.00" priority="60" tooltipslocalised="false" soundcategory="UI_CAM_HUD_DLC15_Athel_Tamarha_Outer_Ring_Select" allowhorizontalresize="false" allowverticalresize="false"><componentimages>${art}</componentimages><states>${stateXml}</states></${id}>`);
  links.push(`<${id} this="${guid(id)}"/>`);
  asset(prefix+'entry.twui.xml',layout('codex_eltharion_prison_entry',entrySize,entrySize));
}

const output=path.join(here,'eltharion_eternal_prison.pack');
const pack=modPack(assets);fs.writeFileSync(output,pack);
for(const [name,data]of assets)if(!readEntry(output,name).equals(data))throw Error('Roundtrip failed: '+name);
const sha256=crypto.createHash('sha256').update(pack).digest('hex');
const manifest={version:'0.1.0-test.15',sha256,catalog,warnings,activeMods:active,entries:[...assets.keys()]};
fs.writeFileSync(path.join(cache,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');
fs.writeFileSync(path.join(cache,'entries.json'),JSON.stringify(Object.fromEntries([...assets].filter(([n])=>/\.(lua|xml)$/.test(n)).map(([n,b])=>[n,b.toString('utf8')]))));
console.log(`Built ${output}\nSHA256 ${sha256}\nCatalog: ${catalog.length} legendary lords, ${new Set(catalog.map(r=>r.race)).size} races; ${warnings.length} warnings`);
for(const warning of warnings)console.log('WARNING',warning);
