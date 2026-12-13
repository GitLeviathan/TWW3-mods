import {createHash} from 'node:crypto';
import {readFile,writeFile} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import {crc32,deflateSync} from 'node:zlib';
import {modPack,readEntry} from '../mod-tools/pack.mjs';
import {writeCatalog} from '../skaven-undercity-common/catalog.mjs';

const folder=new URL('./',import.meta.url),base='ui/campaign ui/skaven_undercity_management',skin='ui/skins/default/';
const assets=new Map(),entry=s=>s.replaceAll('/','\\');
writeCatalog(process.argv[2]);
function texture(name,width,height,pixels){
 const chunk=(type,data)=>{const bytes=Buffer.concat([Buffer.from(type),data]),out=Buffer.alloc(bytes.length+8);out.writeUInt32BE(data.length);bytes.copy(out,4);out.writeUInt32BE(crc32(bytes),out.length-4);return out;};
 const h=Buffer.alloc(13);h.writeUInt32BE(width);h.writeUInt32BE(height,4);h[8]=8;h[9]=6;
 const path=base+'/'+name+'.png';assets.set(entry(path),Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',h),chunk('IDAT',deflateSync(pixels)),chunk('IEND',Buffer.alloc(0))]));return path;
}
const pixel=(name,color)=>texture(name,1,1,Buffer.from('00'+color+'ff','hex'));
function symbolTexture(symbol,inactive){
 const width=symbol==='close'?12:26,height=symbol==='close'?12:14,stride=1+width*4;
 const pixels=Buffer.alloc(stride*height),ink=inactive?[154,167,138,255]:[238,231,207,255];
 for(let y=0;y<height;y++)for(let x=0;x<width;x++){
  const fromCenter=Math.abs(y-(height-1)/2),fromTip=symbol==='left'?x:width-1-x;
  const filled=symbol==='close'?Math.abs(x-y)<=1||Math.abs(x+y-(width-1))<=1:
   (fromTip<8&&fromCenter<=fromTip+0.5)||(fromTip>=6&&fromCenter<=1.5);
  if(filled)pixels.set(ink,y*stride+1+x*4);
 }
 return texture('button_'+symbol+(inactive?'_inactive':''),width,height,pixels);
}
const symbols=Object.fromEntries(['left','right','close'].map(symbol=>[symbol,[symbolTexture(symbol,false),symbolTexture(symbol,true)]]));
function upgradeTexture() {
 const width=13,height=12,stride=1+width*4;
 const pixels=Buffer.alloc(stride*height);
 for(let y=0;y<height;y++)for(let x=0;x<width;x++){
  const distance=Math.abs(x-6);
  if(distance<=(y<=6?y:1)) pixels.set([188,221,136,255],y*stride+1+x*4);
 }
 return texture('upgrade',width,height,pixels);
}
const upgradeIcon=upgradeTexture();
const palette={
 window:pixel('window','261812'),
 row:pixel('row','273121'),
 alt:pixel('alt','242c1e'),
 selected:pixel('selected','40522b'),
 line:pixel('line','66734d'),
 queue:pixel('queue','1b2217'),
};
const guid=key=>{const h=createHash('sha256').update('skaven-undercity-management:'+key).digest('hex').slice(0,32).toUpperCase();return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16)}`;};
let links=[],components=[];
function component(id,x,y,w,h,{text=true,action=false,interactive=action,art=[],size=14,color='#EEE7CFFF',layer=5,position='',callbacks='',align='Left',textInset=8}={}){
 const g=guid(id),states=action?['active','selected','inactive']:['active'];
 const images=art.map((a,i)=>`<component_image this="${guid(id+'asset'+i)}" uniqueguid="${guid(id+'asset'+i)}" imagepath="${a[0]}"/>`).join('');
 const statesXml=states.map(state=>{
  const metrics=art.flatMap((a,i)=>{if(a[2]&&a[2]!==state)return [];const [iw,ih,ix=(w-iw)/2,iy=(h-ih)/2]=a[3]??[w,h];return [`<image this="${guid(id+state+'im'+i)}" uniqueguid="${guid(id+state+'im'+i)}" componentimage="${guid(id+'asset'+i)}" width="${iw}" height="${ih}" offset="${ix.toFixed(2)},${iy.toFixed(2)}"${a[1]?` margin="${a[1]}" tile="true"`:''}/>`];}).join('');
  return `<${state} this="${guid(id+state)}" uniqueguid="${guid(id+state)}" name="${state}" width="${w}" height="${h}" interactive="${interactive&&state!=='inactive'}">${metrics?'<imagemetrics>'+metrics+'</imagemetrics>':''}${text?`<component_text texthalign="${action?'Center':align}" textvalign="Center" texthbehaviour="Never split" textxoffset="${action?`${textInset}.00,${textInset}.00`:'0.00,0.00'}" textyoffset="0.00,0.00" font_m_font_name="${size>=18?'brand_header':'body'}" font_m_size="${size}" font_m_colour="${state==='inactive'?'#9AA78AFF':color}" font_m_leading="2" fontcat_name="body_12"/>`:''}</${state}>`;
 }).join('');
 components.push(`<${id} this="${g}" id="${id}" uniqueguid="${g}" currentstate="${guid(id+'active')}" defaultstate="${guid(id+'active')}" offset="${x}.00,${y}.00" priority="${layer}" tooltipslocalised="false" allowhorizontalresize="false" allowverticalresize="false" ${position}>${callbacks}${images?'<componentimages>'+images+'</componentimages>':''}<states>${statesXml}</states></${id}>`);
 links.push(`<${id} this="${g}"/>`);
}
const buttonStates = ['active', 'selected', 'inactive'];

function buttonFrameArt(width, height) {
 // Same correction as mask-layout.mjs. The stock 46 px image is painted
 // on rows 2 through 32, so stretching the canvas alone puts the frame high.
 const verticalInset = Math.round(height * (23 - 17.5) / 46);
 const cap = Math.min(25, Math.floor(width / 3));
 const margin = `0.00,${cap}.00,0.00,${cap}.00`;
 return buttonStates.map(state => [
  skin + `button_square_medium_text_${state}.png`, margin, state,
  [width, height, 0, verticalInset],
 ]);
}

const label=(id,x,y,w,h,opts={})=>component('umgr_'+id,x,y,w,h,opts);
const button=(id,x,y,w,h,size=14)=>label(id,x,y,w,h,{action:true,size,art:buttonFrameArt(w,h)});
const iconButton=(id,x,y,w,h,symbol)=>label(id,x,y,w,h,{
 action:true,text:false,
 art:[
  ...buttonFrameArt(w,h),
  ...buttonStates.map(state=>[symbols[symbol][state==='inactive'?1:0],'',state,symbol==='close'?[12,12]:[26,14]]),
 ],
});
const tile=(id,x,y,side=72)=>label(id,x,y,side,side,{text:false,action:true,art:[[skin+'building_frame.png'],[skin+'build_slot_empty.png','','',[side-12,side-12,6,6]],[skin+'building_frame_selected.png','','selected']]});
function layout(owner){const group=links.pop(),r=guid(owner+'root'),s=guid(owner+'rootstate');return `<?xml version="1.0"?><layout version="142"><hierarchy><root this="${r}">${group.replace('/>',`>${links.join('')}</${owner}>`)}</root></hierarchy><components><root this="${r}" id="root" uniqueguid="${r}" currentstate="${s}" defaultstate="${s}"><states><default this="${s}" uniqueguid="${s}" name="default" width="1600" height="900"/></states></root>${components.join('\n')}</components></layout>`;}

const muted = '#CABA9AFF';
const gold = '#E5C78AFF';
const warning = '#F2BE87FF';

label('emblem',18,12,34,34,{text:false,art:[[skin+'icon_under_empire.png']]});
label('title',62,8,510,30,{size:21});
label('faction',62,39,510,20,{size:13,color:muted});
label('balance',610,15,440,40,{color:gold,size:13});
iconButton('close',1054,14,48,34,'close');
button('view_cities',18,70,176,34);
button('view_work',202,70,158,34);
button('hide_completed',368,70,234,34,13);
button('preset',970,70,132,34);

const workFilters = [['work_all',126],['work_income',110],['work_spread',163],['work_remove',167]];
let filterX = 18;
for (const [id,width] of workFilters) {
 button(id,filterX,112,width,34,13);
 filterX += width+8;
}
for (let row=1; row<=4; row++) {
 const y=114+(row-1)*62;
 label('city_name'+row,24,y+4,176,26,{size:17,color:gold});
 label('city_status'+row,24,y+31,176,18,{size:12,color:muted});
 for (let column=0; column<4; column++) {
  const idx=(row-1)*4+column+1, x=208+column*225;
  label('city_slot'+idx,x,y,218,54,{
   action:true,size:12,textInset:19,
   art:[[palette.row,'','active'],[palette.selected,'','selected'],[palette.queue,'','inactive']],
  });
  label('city_upgrade'+idx,x+200,y+4,13,12,{
   text:false,layer:6,position:'visible="false"',art:[[upgradeIcon]],
  });
 }
 label('work_bg'+row,18,y,1084,48,{text:false,art:[[row%2?palette.row:palette.alt]],layer:1});
 label('work_title'+row,28,y,890,25,{size:15,color:gold});
 label('work_status'+row,28,y+25,890,20,{size:12,color:muted});
 button('work_open'+row,944,y+7,146,34);
}
label('overview_empty',28,190,1030,70,{size:16,color:muted});
iconButton('overview_previous',18,570,66,34,'left');
label('overview_page',91,570,104,34,{align:'Center',size:12});
iconButton('overview_next',202,570,66,34,'right');

label('slot_panel',18,176,1084,196,{text:false,art:[[palette.queue]],layer:1});
label('slot_heading',30,180,750,28,{size:18});
button('slot_horizon',823,180,128,34,13);
button('slot_close',959,180,130,34);
label('slot_notice',30,217,1047,55,{size:13,color:muted});
for (const [index,x] of [[1,30],[2,568]]) {
 label('choice_title'+index,x,218,520,27,{size:14,color:gold});
 label('choice_effect'+index,x,245,520,64,{size:12});
 label('choice_price'+index,x,310,520,21,{size:12,color:gold});
 button('choice_more'+index,x,336,145,34,13);
 button('choice_pick'+index,x+153,336,196,34);
}
iconButton('choice_previous',924,336,48,34,'left');
label('choice_page',978,336,54,34,{align:'Center',size:12});
iconButton('choice_next',1038,336,48,34,'right');

label('queue_bg',18,608,1084,57,{text:false,art:[[palette.queue]],layer:1});
label('queue_title',30,610,645,27,{size:15});
label('total',30,637,645,22,{size:12,color:gold});
button('queue_toggle',682,619,155,34,13);
button('review',845,619,245,34,13);
label('feedback',24,665,1070,18,{size:12,color:warning});
label('queue_heading',28,122,1030,35,{size:20});
for (let i=1;i<=4;i++) {
 const y=170+(i-1)*65;
 label('queue_item'+i,30,y,860,58,{size:14});
 button('queue_remove'+i,947,y+12,143,34);
}
iconButton('queue_previous',18,570,66,34,'left');
label('queue_page',91,570,104,34,{align:'Center',size:12});
iconButton('queue_next',202,570,66,34,'right');
button('clear',937,570,153,34);

label('details_heading',28,122,1030,35,{size:20});
label('details_text',30,167,1050,382,{size:13});
button('details_close',18,570,190,34);
iconButton('details_previous',825,570,66,34,'left');
label('details_page',898,570,100,34,{align:'Center',size:12});
iconButton('details_next',1005,570,66,34,'right');

label('preset_heading',24,119,1070,30,{size:18});
for(let i=1;i<=4;i++){
 const x=28+(i-1)*102;
 tile('preset_slot'+i,x,158);
 label('preset_label'+i,x,235,98,57,{size:12,align:'Center'});
}
button('mode',28,309,394,38);
button('preset_save',28,360,394,38);
label('preset_offer',28,421,394,105,{size:14,color:muted});
for(let i=1;i<=5;i++){
 const y=155+(i-1)*73;
 label('preset_city'+i,488,y,420,66,{size:14});
 button('preset_pick'+i,948,y+16,142,34);
}
iconButton('preset_previous',488,570,66,34,'left');
label('preset_page',561,570,108,34,{align:'Center',size:12});
iconButton('preset_next',676,570,66,34,'right');
button('preset_all',750,570,340,34);
label('picker_hint',26,244,397,28,{size:15});
for(let i=1;i<=16;i++) tile('preset_option'+i,28+(i-1)%4*100,279+Math.floor((i-1)/4)*64,60);
button('picker_clear',28,570,180,34);
button('picker_cancel',216,570,99,34);
iconButton('picker_previous',322,570,66,34,'left');
iconButton('picker_next',395,570,66,34,'right');
component('skaven_undercity_management',0,0,1120,684,{text:false,interactive:true,layer:250,position:'moveable="Movable XP" clipchildren="true"',art:[[palette.window],[skin+'tooltip_frame.png','16.00,20.00,16.00,20.00']],callbacks:`<callbackwithcontextlist><callback_with_context callback_id="StoredPositionCallback"><child_m_user_properties><property name="unique_id" value="skaven_undercity_management"/></child_m_user_properties></callback_with_context><callback_with_context callback_id="TopmostWhenDraggingCallback"/></callbackwithcontextlist>`});
assets.set(entry(base+'/panel.twui.xml'),Buffer.from(layout('skaven_undercity_management')));
links=[];components=[];
component('umgr_open_glyph',10,10,26,26,{text:false,layer:6,art:[[skin+'icon_under_empire.png']]});
component('umgr_open_hammer',23,23,18,18,{text:false,layer:7,art:[[skin+'icon_build.png']]});
component('umgr_open',0,0,44,44,{text:false,action:true,position:'visible="false"',art:['active','selected','inactive'].map(s=>[skin+'button_round_medium_'+s+'.png','',s])});
assets.set(entry(base+'/open.twui.xml'),Buffer.from(layout('umgr_open')));
const files=[['undercity','../skaven-undercity-common/undercity.lua'],['catalog','../skaven-undercity-common/catalog.lua'],['management','management.lua'],['native','native.lua']];
const parts=[];for(const [name,path] of files)parts.push(`local ${name}=(function()\n${await readFile(new URL(path,folder),'utf8')}\nend)()\n`);
parts.push(await readFile(new URL('campaign.lua',folder),'utf8'));
assets.set('script\\campaign\\mod\\skaven_undercity_management.lua',Buffer.from(parts.join('\n').replaceAll('\r\n','\n')));
const output=new URL('skaven_undercity_management.pack',folder),pack=modPack(assets);await writeFile(output,pack);
for(const [name,content] of assets)if(!readEntry(fileURLToPath(output),name).equals(content))throw Error('Pack readback differs: '+name);
console.log(fileURLToPath(output));console.log('SHA256',createHash('sha256').update(pack).digest('hex'));
