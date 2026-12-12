from pathlib import Path
import sys
import os
if os.environ.get('TWW3_LUPA_PATH'):
    sys.path.insert(0,os.environ['TWW3_LUPA_PATH'])
from lupa.lua51 import LuaRuntime
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute('''
selected='wh2_main_hef_cha_tyrion_0'; shown=true; calls=0; destroyed=0; logs={}; live_context=true
page={Visible=function() return shown end, Address=function() return 'page1' end}
holder={DestroyChildren=function() destroyed=destroyed+1; last_path=nil end,
 Position=function() return 1800,400 end,
 Dimensions=function() return 470,510 end,Id=function() return 'mask_asset_holder' end,
 Visible=function() return true end,ChildCount=function() return last_path and 1 or 0 end,
 CreateComponent=function(self,name,path) calls=calls+1; last_path=path; if fail_create then return nil end; model_x,model_y,model_dock=0,0,5; return 'address' end}
viewport={Position=function() return model_x,model_y end,Dimensions=function() return 470,510 end,
 Visible=function() return true end,Id=function() return 'mask_model_renderer' end,
 ChildCount=function() return 0 end,CurrentState=function() return 'mask_model_view' end,
 SetContextObject=function(self,context) bound_context=context end}
created_ui={Position=function() return model_x,model_y end,Dimensions=function() return 470,510 end,
 Visible=function() return true end,Id=function() return 'mask_current_model' end,
 ChildCount=function() return (missing_viewport or direct_viewport) and 0 or 1 end,
 CurrentState=function() return direct_viewport and 'mask_model_view' or 'default' end,
 SetContextObject=function(self,context) bound_context=context end,
 SetDockingPoint=function(self,point) model_dock=point end,
 MoveTo=function(self,x,y) assert(model_dock==0,'Inherited equipment docking must be disabled before placement'); model_x,model_y=x,y end}
function UIComponent(address) assert(address=='address');return created_ui end
label={SetText=function(self,text) caption=text end}
notice={SetText=function(self,text) message=text end,SetVisible=function(self,v) notice_visible=v end}
name={GetContextObjectId=function(self,t) assert(t=='CcoMainUnitRecord');return 'context' end,
 GetContextObject=function(self,t) assert(t=='CcoMainUnitRecord');return live_context and { key=selected } or nil end}
locale='ru'
common={get_localised_string=function(key) return locale=='ru' and 'Ледяной Двор' or locale=='en' and 'The Ice Court' or nil end, get_context_value=function(t,id,fn) assert(t=='CcoMainUnitRecord' and fn=='Key');return selected end}
rotation_buttons={}
rotation_captions={}
for _,direction in ipairs({'left','right'}) do
 local id='mask_rotate_'..direction
 rotation_captions[id..'_txt']={SetText=function(self,text) self.text=text end}
 rotation_buttons[id]={id=id,Address=function(self) return self.id end,
 Visible=function(self) return self.visible==true end,
 SetVisible=function(self,v) self.visible=v end,SetState=function(self,v) self.state=v; self.state_calls=(self.state_calls or 0)+1 end}
end
listeners={}
core={get_ui_root=function() return {} end,add_listener=function(self,id,event,filter,fn,persistent) listeners[id]={filter=filter,fn=fn} end}
cm={add_first_tick_callback=function(self,fn) fn() end,repeat_real_callback=function(self,fn,ms) assert(ms==200);poll=fn end,real_callback=function(self,fn,ms) assert(ms==50);fn() end}
function out(s) table.insert(logs,s) end
function find_uicomponent(parent,id,child)
 if rotation_captions[id] then return rotation_captions[id] elseif rotation_buttons[id] then return rotation_buttons[id] elseif id=='mask_model_page' then return page elseif id=='button_mask_view' then return label
 elseif id=='mask_model_name' then return name elseif id=='mask_asset_holder' then return holder
 elseif id=='mask_model_renderer' then return not (missing_viewport or direct_viewport) and viewport or nil
 elseif id=='mask_model_unavailable' then return notice end
end
''')
lua.execute(Path(__file__).with_name('preview.generated.lua').read_text(encoding='utf8'))
lua.execute('''
poll(); assert(calls==1 and last_path:find('tyrion') and notice_visible==false)
assert(model_x==1800 and model_y==400, 'Created scene was not aligned to its visible holder')
poll(); assert(calls==1) -- No repeated allocation for unchanged selection.
selected='wh_dlc05_wef_cha_orion_0'; poll(); assert(calls==2 and last_path:find('orion'))
selected='wh2_main_lzd_cha_lord_mazdamundi_0'; poll(); assert(calls==3 and last_path:find('mazdamundi'))
selected='unknown_form'; poll(); assert(calls==3 and last_path==nil and notice_visible==true)
selected=nil; poll(); assert(last_path==nil and notice_visible==true)
selected='wh2_main_hef_cha_tyrion_0'; fail_create=true; poll(); assert(notice_visible==true)
shown=false; poll(); fail_create=false; shown=true; poll(); assert(notice_visible==false)
missing_viewport=true; selected='wh_dlc05_wef_cha_orion_0'; poll(); assert(notice_visible==true)
assert(logs[#logs]:find('Created layout has no model viewport',1,true))
missing_viewport=false; selected='wh2_main_hef_cha_tyrion_0'; poll(); assert(notice_visible==false)
direct_viewport=true; selected='wh3_dlc26_grn_cha_snagla_grobspit'; poll()
assert(last_path:find('snagla') and not notice_visible, 'The engine returned the renderer directly')
assert(model_x==1800 and model_y==400, 'A directly returned viewport must be aligned with the visible holder too')
live_context=true; selected='wh3_dlc29_chs_cha_glottkin'; poll()
assert(not notice_visible and bound_context and bound_context.key==selected, 'Native scene has no selected unit context')
live_context=false; selected='wh_dlc06_dwf_cha_belegar_ironhammer_0'; poll()
assert(notice_visible and logs[#logs]:find('no main-unit context',1,true), 'Requested native scene lost its context')
assert(caption=='Показать характеристики')
-- Runtime localization also works before any selection and without TalkHammer.
locale='en'; poll(); assert(caption=='Show stats', 'English preview caption missing')
assert(rotation_captions.mask_rotate_left_txt.text=='Rotate left' and rotation_captions.mask_rotate_right_txt.text=='Rotate right')
selected='unknown_form'; poll(); assert(message=='3D preview is not available for this form yet')
locale='ru'; poll(); assert(message=='3D-просмотр этой формы пока недоступен', 'Late locale must refresh an unchanged unavailable model')
assert(rotation_captions.mask_rotate_left_txt.text=='Повернуть влево')
locale=nil; common.get_localised_string=nil; poll(); assert(caption=='Show stats', 'Missing localization API must fall back to English')
common.get_localised_string=function() error('not ready') end
poll(); assert(caption=='Show stats', 'Unavailable API must not break preview')
common.get_localised_string=function(key)
 if key=='uied_component_texts_localised_string_tx_total_attitude_NewState_Text_5c0047' then return 'Общий уровень отношения:' end
 return key
end
poll(); assert(caption=='Показать характеристики', 'Secondary Russian fingerprint must work')
TALKHAMMER_LANG={code='ru'}
common.get_localised_string=function() return 'Unknown language' end
poll(); assert(caption=='Show stats', 'Unknown game locale must use English without depending on TalkHammer')
shown=false; poll(); assert(caption=='Show 3D model', 'The switch caption must update before opening the model page')
shown=true
common.get_localised_string=function() return 'Ледяной Двор' end
poll(); assert(caption=='Показать характеристики', 'Load-time fallback must not persist')
-- Scene rotation changes the selected form's view, never its campaign state.
live_context=true; selected='wh_dlc01_chs_cha_prince_sigvald_the_magnificent'; poll()
local rotate=listeners['tww3_mask_preview_rotate']
assert(rotate,'Scene rotation has no input handler')
assert(rotation_buttons.mask_rotate_left.visible and rotation_buttons.mask_rotate_right.visible)
function UIComponent(address)
 if rotation_buttons[address] then return rotation_buttons[address] end
 if address=='old_button' then return {Address=function() return 'old_button' end} end
 assert(address=='address');return created_ui
end
local left={string='mask_rotate_left',component='mask_rotate_left'}
local right={string='mask_rotate_right',component='mask_rotate_right'}
assert(rotate.filter(left) and rotate.filter(right) and not rotate.filter({string='button_shapeshift'}))
rotate.fn(right);assert(last_path:find('_01$'),'Right rotation did not select the next orientation')
local rotated_calls=calls
rotation_buttons.mask_rotate_right.state='hover'
poll();assert(calls==rotated_calls,'Polling reset the chosen orientation')
assert(rotation_buttons.mask_rotate_right.state=='hover','Polling overwrote button hover/pressed state')
rotate.fn(left);assert(not last_path:find('_%d%d$'),'Left rotation did not return to angle zero')
rotate.fn(left);assert(last_path:find('_11$'),'Left rotation did not wrap around')
for i=1,12 do rotate.fn(right) end
assert(last_path:find('_11$'),'A full turn failed to preserve orientation')
local before=calls
rotate.fn({string='mask_rotate_left',component='old_button'});assert(calls==before,'Detached page button rotated current model')
selected='wh2_main_hef_cha_tyrion_0';rotate.fn(right);assert(calls==before,'Stale input crossed a selection change')
poll();assert(not last_path:find('_%d%d$'),'New form inherited the previous rotation')
shown=false;before=calls;rotate.fn(right);assert(calls==before,'Hidden page accepted rotation')
poll();shown=true;poll();assert(not last_path:find('_%d%d$'),'Reopened preview inherited rotation')
selected='wh3_dlc29_chs_cha_glottkin';poll();assert(not rotation_buttons.mask_rotate_left.visible,'Compound scene received a single-body rotation control')
selected='wh3_main_sla_cha_nkari_0';poll();assert(rotation_buttons.mask_rotate_right.visible,'N Kari has no rotation controls')
rotate.fn(right);assert(last_path:find('nkari_0_01$'),'N Kari did not rotate')
selected='wh3_dlc29_vmp_cha_neferata';poll();assert(rotation_buttons.mask_rotate_right.visible and bound_context.key==selected,'Neferata has no scene/context')
rotate.fn(left);assert(last_path:find('neferata_11$'),'Neferata did not rotate')
selected='wh3_main_tze_cha_kairos_fateweaver_0';poll();assert(rotation_buttons.mask_rotate_right.visible and bound_context.key==selected,'Generic form did not get scene/context')
rotate.fn(right);assert(last_path:find('kairos_fateweaver_0_01$'),'Generic form did not rotate')
selected='wh3_main_dae_cha_daemon_prince_0';poll();assert(notice_visible and last_path==nil,'Unresolved body silently fell through to a blank viewport')
''')
print('PASS: real Lua execution: selection changes, unchanged selection, absent campaign characters, unsupported/missing keys, creation failure and reopening')
