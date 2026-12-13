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
function component(id,x,y,w,h,{text=true,action=false,interactive=action,art=[],size=14,color='#EEE7CFFF',layer=5,position='',callbacks='',align='Left'}={}){
 const g=guid(id),states=action?['active','selected','inactive']:['active'];
 const images=art.map((a,i)=>`<component_image this="${guid(id+'asset'+i)}" uniqueguid="${guid(id+'asset'+i)}" imagepath="${a[0]}"/>`).join('');
 const statesXml=states.map(state=>{
  const metrics=art.flatMap((a,i)=>{if(a[2]&&a[2]!==state)return [];const [iw,ih,ix=(w-iw)/2,iy=(h-ih)/2]=a[3]??[w,h];return [`<image this="${guid(id+state+'im'+i)}" uniqueguid="${guid(id+state+'im'+i)}" componentimage="${guid(id+'asset'+i)}" width="${iw}" height="${ih}" offset="${ix.toFixed(2)},${iy.toFixed(2)}"${a[1]?` margin="${a[1]}" tile="true"`:''}/>`];}).join('');
  return `<${state} this="${guid(id+state)}" uniqueguid="${guid(id+state)}" name="${state}" width="${w}" height="${h}" interactive="${interactive&&state!=='inactive'}">${metrics?'<imagemetrics>'+metrics+'</imagemetrics>':''}${text?`<component_text texthalign="${action?'Center':align}" textvalign="Center" texthbehaviour="Never split" textxoffset="${action?'8.00,8.00':'0.00,0.00'}" textyoffset="0.00,0.00" font_m_font_name="${size>=18?'brand_header':'body'}" font_m_size="${size}" font_m_colour="${state==='inactive'?'#9AA78AFF':color}" font_m_leading="2" fontcat_name="body_12"/>`:''}</${state}>`;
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

label('emblem',18,12,34,34,{text:false,art:[[skin+'icon_under_empire.png']]});
label('title',62,8,660,30,{size:21});label('faction',62,39,640,20,{size:13,color:'#BAC7A6FF'});label('balance',735,14,470,40,{color:'#D6BD83FF',size:13});iconButton('close',1214,14,48,34,'close');
const tabs=[['capture',85],['landmark',173],['projects',181],['stealth',114],['food',77],['gold',86],['warp',155]];let tx=18;for(const [id,w] of tabs){button(id,tx,77,w,34);tx+=w+7;}button('preset',1130,77,132,34);
button('view_list',18,122,143,34);button('view_city',168,122,153,34);button('income',340,122,106,34);button('spread',453,122,174,34);button('spread_mode',640,122,220,34);
button('sort_direction',872,122,116,34);button('horizon',995,122,121,34);button('filters',1123,122,139,34);
label('sort',228,166,1008,24,{color:'#BAC7A6FF',size:12});
const filters=[['tier',80],['min_gain',90],['max_cost',100],['max_turns',90],['min_targets',105],['max_discovery',126],['max_payback',116]];let fx=220;for(const [id,w] of filters){button('filter_'+id,fx,166,w,34,12);fx+=w+4;}button('filter_reset',fx,166,81,34);button('change_type',fx+85,166,190,34);
label('city_bg',18,166,194,474,{text:false,art:[[palette.queue]],layer:3});button('city_all',24,174,182,34);
for(let i=1;i<=6;i++)button('city'+i,24,213+(i-1)*53,182,34);
iconButton('city_previous',24,600,48,34,'left');label('city_page',76,600,78,34,{align:'Center',size:12});iconButton('city_next',158,600,48,34,'right');
label('head_place',28,194,190,15,{size:11,color:'#BAC7A6FF'});label('head_upgrade',310,194,350,15,{size:11,color:'#BAC7A6FF'});label('head_replace',800,194,350,15,{size:11,color:'#BAC7A6FF'});
for(let i=1;i<=5;i++){
 const y=215+(i-1)*76;
 const rowColor = i%2 ? palette.row : palette.alt;
 // Use fixed artwork bounds in both views. The city sidebar ends at x=212.
 for (const [prefix, left] of [['',18],['city_',220]]) {
  for (const [kind, height] of [['row',75],['income',129]]) {
   label(prefix+kind+'_bg'+i,left,y,1262-left,height,{text:false,art:[[rowColor]],layer:1,position:'visible="false"'});
   label(prefix+kind+'_selection'+i,left,y,1262-left,height,{text:false,art:[[palette.selected]],layer:2,position:'visible="false"'});
  }
 }
 label('place'+i,28,y,190,26,{size:17,color:'#D6BD83FF'});label('building'+i,310,y,300,31,{size:13});
 label('effect'+i,310,y+29,400,44,{size:12,color:'#CEDDB9FF'});label('price'+i,310,y+83,240,41,{size:12,color:'#D6BD83FF'});button('pick'+i,610,y+91,100,34);
 button('project_slot'+i,625,y+2,88,34,12);label('current'+i,28,y+28,190,62,{size:12,color:'#BAC7A6FF'});button('detail'+i,28,y+91,150,34);
 label('alt_building'+i,800,y,320,31,{size:13});label('alt_effect'+i,800,y+31,400,52,{size:12,color:'#CEDDB9FF'});label('alt_price'+i,800,y+83,240,41,{size:12,color:'#D6BD83FF'});button('alt_pick'+i,1138,y+91,106,34);
}
label('empty',230,270,1000,100,{size:16,color:'#BAC7A6FF'});
iconButton('previous',228,600,66,34,'left');label('page',301,600,94,34,{align:'Center',size:12});iconButton('next',402,600,66,34,'right');button('all',475,600,260,34);
label('queue_bg',18,652,1244,85,{text:false,art:[[palette.queue]],layer:1});label('queue_title',30,657,1200,27,{size:16});label('total',30,685,790,45,{size:12,color:'#D6BD83FF'});
button('queue_toggle',836,690,148,34);button('review',992,690,258,34);label('feedback',228,634,1022,18,{size:12,color:'#E7C598FF'});
label('queue_heading',230,181,900,32,{size:19});label('queue_items',230,227,1005,270,{size:14});iconButton('queue_previous',230,570,66,34,'left');label('queue_page',303,570,200,34,{align:'Center'});iconButton('queue_next',510,570,66,34,'right');button('clear',1130,570,110,34);
label('details_heading',230,181,900,36,{size:18});label('details_text',230,228,1000,352,{size:13});button('details_close',230,594,190,34);iconButton('details_previous',988,594,66,34,'left');label('details_page',1061,594,104,34,{align:'Center',size:12});iconButton('details_next',1172,594,66,34,'right');
label('preset_heading',224,169,1000,30,{size:18});
for(let i=1;i<=4;i++){const x=230+(i-1)*102;tile('preset_slot'+i,x,208);label('preset_label'+i,x,285,98,57,{size:12,align:'Center'});}
button('mode',230,359,394,38);button('preset_save',230,410,394,38);label('preset_offer',230,474,394,110,{size:14,color:'#BAC7A6FF'});
for(let i=1;i<=5;i++){const y=205+(i-1)*73;label('preset_city'+i,666,y,350,66,{size:14});button('preset_pick'+i,1040,y+16,106,34);}
iconButton('preset_previous',666,574,66,34,'left');label('preset_page',739,574,200,34,{align:'Center'});iconButton('preset_next',946,574,66,34,'right');button('preset_all',1018,574,218,34);
label('picker_hint',228,300,397,28,{size:15});
for(let i=1;i<=16;i++)tile('preset_option'+i,230+(i-1)%4*100,330+Math.floor((i-1)/4)*64,60);
button('picker_clear',230,610,180,34);button('picker_cancel',416,610,99,34);iconButton('picker_previous',522,610,66,34,'left');iconButton('picker_next',595,610,66,34,'right');
label('disclosure',20,738,1238,18,{size:10,color:'#BAC7A6FF'});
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
