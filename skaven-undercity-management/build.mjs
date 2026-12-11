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
 const width=symbol==='close'?20:26,height=symbol==='close'?20:14,stride=1+width*4;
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
const palette={window:pixel('window','1b2419'),row:pixel('row','24301f'),alt:pixel('alt','202a1c'),selected:pixel('selected','40522b'),line:pixel('line','66734d'),queue:pixel('queue','151e12')};
const guid=key=>{const h=createHash('sha256').update('skaven-undercity-management:'+key).digest('hex').slice(0,32).toUpperCase();return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16)}`;};
let links=[],components=[];
function component(id,x,y,w,h,{text=true,action=false,interactive=action,art=[],size=14,color='#EEE7CFFF',layer=5,position='',callbacks='',align='Left'}={}){
 const g=guid(id),states=action?['active','selected','inactive']:['active'];
 const images=art.map((a,i)=>`<component_image this="${guid(id+'asset'+i)}" uniqueguid="${guid(id+'asset'+i)}" imagepath="${a[0]}"/>`).join('');
 const statesXml=states.map(state=>{
  const metrics=art.flatMap((a,i)=>{if(a[2]&&a[2]!==state)return [];const [iw,ih,ix=(w-iw)/2,iy=(h-ih)/2]=a[3]??[w,h];return [`<image this="${guid(id+state+'im'+i)}" uniqueguid="${guid(id+state+'im'+i)}" componentimage="${guid(id+'asset'+i)}" width="${iw}" height="${ih}" offset="${ix.toFixed(2)},${iy.toFixed(2)}"${a[1]?` margin="${a[1]}" tile="true"`:''}/>`];}).join('');
  return `<${state} this="${guid(id+state)}" uniqueguid="${guid(id+state)}" name="${state}" width="${w}" height="${h}" interactive="${interactive&&state!=='inactive'}">${metrics?'<imagemetrics>'+metrics+'</imagemetrics>':''}${text?`<component_text texthalign="${action?'Center':align}" textvalign="Center" texthbehaviour="Never split" textxoffset="${action?'6.00,6.00':'0.00,0.00'}" textyoffset="0.00,0.00" font_m_font_name="${size>=18?'brand_header':'body'}" font_m_size="${size}" font_m_colour="${state==='inactive'?'#9AA78AFF':color}" font_m_leading="2" fontcat_name="body_12"/>`:''}</${state}>`;
 }).join('');
 components.push(`<${id} this="${g}" id="${id}" uniqueguid="${g}" currentstate="${guid(id+'active')}" defaultstate="${guid(id+'active')}" offset="${x}.00,${y}.00" priority="${layer}" tooltipslocalised="false" allowhorizontalresize="false" allowverticalresize="false" ${position}>${callbacks}${images?'<componentimages>'+images+'</componentimages>':''}<states>${statesXml}</states></${id}>`);
 links.push(`<${id} this="${g}"/>`);
}
const frames=['active','selected','inactive'].map(s=>[skin+'button_square_medium_text_'+s+'.png','0.00,25.00,0.00,25.00',s]);
const label=(id,x,y,w,h,opts={})=>component('umgr_'+id,x,y,w,h,opts);
const button=(id,x,y,w,h)=>label(id,x,y,w,h,{action:true,art:frames});
const iconButton=(id,x,y,w,h,symbol)=>label(id,x,y,w,h,{action:true,text:false,art:[...frames,...['active','selected','inactive'].map(state=>[symbols[symbol][state==='inactive'?1:0],'',state,symbol==='close'?[20,20]:[26,14]])]});
const tile=(id,x,y)=>label(id,x,y,72,72,{text:false,action:true,art:[[skin+'building_frame.png'],[skin+'build_slot_empty.png','','',[60,60,6,6]],[skin+'building_frame_selected.png','','selected']]});
function layout(owner){const group=links.pop(),r=guid(owner+'root'),s=guid(owner+'rootstate');return `<?xml version="1.0"?><layout version="142"><hierarchy><root this="${r}">${group.replace('/>',`>${links.join('')}</${owner}>`)}</root></hierarchy><components><root this="${r}" id="root" uniqueguid="${r}" currentstate="${s}" defaultstate="${s}"><states><default this="${s}" uniqueguid="${s}" name="default" width="1600" height="900"/></states></root>${components.join('\n')}</components></layout>`;}

label('emblem',18,12,34,34,{text:false,art:[[skin+'icon_under_empire.png']]});
label('title',62,8,660,30,{size:21});label('faction',62,39,640,20,{size:13,color:'#BAC7A6FF'});label('balance',735,14,470,40,{color:'#D6BD83FF',size:13});iconButton('close',1214,14,48,34,'close');
const tabs=[['gold',106],['food',96],['warp',140],['spread',166],['stealth',125],['other',110],['projects',158],['preset',132]];let tx=18;for(const [id,w] of tabs){button(id,tx,69,w,32);tx+=w+5;}
label('sort',20,105,830,26,{color:'#BAC7A6FF',size:13});
button('change_type',18,137,219,30);button('spread_mode',243,137,207,30);button('sort_direction',456,137,146,30);button('filter_reset',608,137,246,30);
const filters=[['tier',100],['min_gain',130],['max_cost',122],['max_turns',105],['min_targets',110],['max_discovery',139],['max_payback',100]];let fx=18;for(const [id,w] of filters){button('filter_'+id,fx,174,w,29);fx+=w+4;}
for(let i=1;i<=5;i++){
 const y=212+(i-1)*83;
 label('row_bg'+i,18,y,836,82,{text:false,art:[[i%2?palette.row:palette.alt]],layer:1});
 label('row_selection'+i,18,y,836,82,{text:false,art:[[palette.selected]],layer:2});
 label('place'+i,28,y,340,26,{size:17,color:'#D6BD83FF'});label('building'+i,28,y+27,340,53,{size:13});
 label('effect'+i,378,y+1,245,80,{size:12,color:'#CEDDB9FF'});label('price'+i,632,y+1,116,80,{size:12,color:'#D6BD83FF'});button('pick'+i,752,y+25,94,34);
}
iconButton('previous',18,640,72,34,'left');label('page',99,640,96,34,{align:'Center'});iconButton('next',202,640,72,34,'right');button('all',285,640,286,34);
label('queue_bg',870,110,392,574,{text:false,art:[[palette.queue]],layer:1});label('queue_title',883,117,366,32,{size:19});label('queue_items',883,160,366,245,{size:13});
iconButton('queue_previous',883,414,60,32,'left');label('queue_page',953,414,218,32,{align:'Center'});iconButton('queue_next',1189,414,60,32,'right');
label('total',883,456,366,96,{size:14,color:'#D6BD83FF'});label('feedback',883,558,366,82,{size:12,color:'#E7C598FF'});button('clear',883,648,100,34);button('review',990,648,259,34);
label('preset_heading',22,107,820,34,{size:18});
for(let i=1;i<=4;i++){const x=28+(i-1)*102;tile('preset_slot'+i,x,155);label('preset_label'+i,x,234,98,57,{size:12,align:'Center'});}
button('mode',28,316,394,38);button('preset_save',28,367,394,38);label('preset_offer',28,434,394,126,{size:14,color:'#BAC7A6FF'});
for(let i=1;i<=5;i++){const y=157+(i-1)*86;label('preset_city'+i,451,y,284,80,{size:14});button('preset_pick'+i,744,y+20,106,36);}
iconButton('preset_previous',454,614,72,34,'left');label('preset_page',535,614,225,34,{align:'Center'});iconButton('preset_next',778,614,72,34,'right');
button('preset_all',454,655,396,34);
label('picker_hint',25,303,397,28,{size:15});
for(let i=1;i<=16;i++)tile('preset_option'+i,30+(i-1)%4*100,338+Math.floor((i-1)/4)*75);
button('picker_clear',25,650,180,34);button('picker_cancel',211,650,99,34);iconButton('picker_previous',316,650,48,34,'left');iconButton('picker_next',370,650,48,34,'right');
label('disclosure',20,709,1238,35,{size:13,color:'#BAC7A6FF'});
component('skaven_undercity_management',0,0,1280,760,{text:false,interactive:true,layer:250,position:'moveable="Movable XP" clipchildren="true"',art:[[palette.window],[skin+'tooltip_frame.png','16.00,20.00,16.00,20.00']],callbacks:`<callbackwithcontextlist><callback_with_context callback_id="StoredPositionCallback"><child_m_user_properties><property name="unique_id" value="skaven_undercity_management"/></child_m_user_properties></callback_with_context><callback_with_context callback_id="TopmostWhenDraggingCallback"/></callbackwithcontextlist>`});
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
