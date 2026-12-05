import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {giftListLayouts} from './gift-layout.mjs';
function guid(seed) {
  const h=createHash('sha256').update(seed).digest('hex').slice(0,32).toUpperCase();
  return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16)}`;
}
function component(id,x,y,w,h,interactive=false) {
  const g=guid(id),s=guid(id+':state');
  return {id,g,xml:`<${id} this="${g}" id="${id}" uniqueguid="${g}" currentstate="${s}" defaultstate="${s}" offset="${x}.00,${y}.00"><states><default this="${s}" uniqueguid="${s}" name="default" width="${w}" height="${h}" interactive="${interactive}"/></states></${id}>`};
}
export function addConversationScroll(layout) {
  const controls=[component('th_history_host',20,70,730,302)];
  assert(!layout.includes('id="th_history_host"'),'Scroll UI already installed');
  return layout.replace('</th_frame>',controls.map(c=>`<${c.id} this="${c.g}"/>`).join('\n')+'</th_frame>')
    .replace('</components>',controls.map(c=>c.xml).join('\n')+'</components>');
}
export function conversationLayouts(native) {
  const list=giftListLayouts(native).list
    .replace('width="722"','width="730"').replaceAll('height="217"','height="302"')
    .replace('width="689"','width="698"').replace('<column width="686"','<column width="695"')
    .replace('dimensions="20.00,165.00"','dimensions="20.00,250.00"')
    .replace('<callback_with_context callback_id="Listview"/>', `$&
      ${[['Latest','self.ScrollToValue(999999,true)'],['Up','self.ScrollByValue(-40,true)'],['Down','self.ScrollByValue(40,true)']].map(([event,command])=>
        `<callback_with_context callback_id="ContextCommandEvent" context_function_id="${command}"><child_m_user_properties><property name="event0" value="TalkHammerHistory${event}"/></child_m_user_properties></callback_with_context>`).join('\n      ')}`);
  const id='th_history_entry',g=guid(id),s=guid(id+':state'),r=guid(id+':root'),rs=guid(id+':rootstate');
  const row=`<?xml version="1.0"?><layout version="142"><hierarchy><root this="${r}"><${id} this="${g}"/></root></hierarchy><components>
  <root this="${r}" id="root" uniqueguid="${r}" currentstate="${rs}" defaultstate="${rs}"><states><default this="${rs}" uniqueguid="${rs}" name="default" width="695" height="24"/></states></root>
  <${id} this="${g}" id="${id}" uniqueguid="${g}" currentstate="${s}" defaultstate="${s}"><states><default this="${s}" uniqueguid="${s}" name="default" width="695" height="24" interactive="false"><component_text textvalign="Top" texthalign="Left" textxoffset="12.00,12.00" textyoffset="6.00,6.00" font_m_font_name="body" font_m_size="16" font_m_leading="3" font_m_colour="#F5F5DCFF" fontcat_name="body_16"/></default></states></${id}>
  </components></layout>`;
  return {list,row};
}
