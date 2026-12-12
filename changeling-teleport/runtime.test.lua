local faction_key="wh3_dlc24_tze_the_deceivers"
local listeners,callbacks={},{}
local start,refresh
local language=TEST_LANGUAGE or "ru"
local ready=not TEST_DELAYED
local function localize(key)
    if not ready then return key end
    if key=="factions_screen_name_wh3_main_ksl_the_ice_court" and language~="secondary" then
        return language=="ru" and "Ледяной Двор" or language=="en" and "The Ice Court" or key
    end
    if key=="uied_component_texts_localised_string_tx_total_attitude_NewState_Text_5c0047" and language=="secondary" then return "Общий уровень отношения:" end
    if key=="regions_onscreen_altdorf" then return "Altdorf" end
    return key
end
common=language~="absent" and {get_localised_string=localize} or nil
local expected_ru=(language=="ru" or language=="secondary")
local function expect(value,ru,en)
    local expected=expected_ru and ru or en
    assert(value:find(expected,1,true),value.." expected "..expected)
end
local button={SetState=function() end,SetTooltipText=function(self,text)self.tooltip=text end,
 SetVisible=function()end,PropagatePriority=function()end,Height=function()return 38 end,MoveTo=function()end}
local body={SetStateText=function(self,text)self.text=text end}
local dialog={PropagatePriority=function()end,LockPriority=function()end,UnLockPriority=function()end,Destroy=function()end}
local root={Position=function()return 0,0 end,Dimensions=function()return 1920,1080 end}
local free,afford,valid,accepted,eligible=false,true,true,true,true
local force={is_army=function()return true end,has_general=function()return true end,
 active_stance=function()return "MILITARY_FORCE_ACTIVE_STANCE_TYPE_TUNNELING" end,
 general_character=function()return {command_queue_index=function()return 10 end}end,
 pooled_resource_manager=function()return {is_null_interface=function()return false end,can_afford_resource_cost=function()return afford end}end}
local lord={is_null_interface=function()return false end,faction=function()return {name=function()return faction_key end}end,
 has_military_force=function()return eligible end,action_points_remaining_percent=function()return 100 end,
 is_besieging=function()return false end,is_blockading=function()return false end,in_settlement=function()return false end,
 military_force=function()return force end,logical_position_x=function()return 1 end,logical_position_y=function()return 1 end}
local charged,moved=0,0
cm={add_first_tick_callback=function(_,fn)start=fn end,is_multiplayer=function()return false end,
 get_local_faction_name=function()return faction_key end,is_local_players_turn=function()return true end,
 get_campaign_ui_manager=function()return {get_char_selected_cqi=function()return 10 end}end,
 get_character_by_cqi=function()return lord end,get_faction=function()return {has_technology=function()return free end}end,
 repeat_callback=function(_,fn)refresh=fn end,callback=function(_,fn)callbacks[#callbacks+1]=fn end,
 find_valid_spawn_location_for_character_from_settlement=function()return valid and 5 or -1,5 end,
 char_lookup_str=function()return "character_cqi:10" end,teleport_military_force_to=function()return accepted end,
 pooled_resource_transaction=function()charged=charged+1 end,zero_action_points=function()moved=moved+1 end}
core={get_ui_root=function()return root end,get_or_create_component=function(_,id)return id=="changeling_long_jump_button" and button or dialog end,
 add_listener=function(_,id,_,predicate,action)listeners[id]={predicate,action}end}
function find_uicomponent(parent,id)if parent==dialog and id=="DY_text" then return body end end
function out()end
assert(loadfile("pack/script/campaign/mod/changeling_long_jump.lua"))();start()
if TEST_DELAYED then
    assert(button.tooltip:find("Long jump",1,true),"Unavailable localisation starts with English")
    ready=true;refresh()
end
expect(button.tooltip,"Дальний прыжок.","Long jump.")
local function arm()
 callbacks={}
 listeners.changeling_long_jump_button[2]()
 expect(button.tooltip,"Выбери поселение.","Choose a settlement.")
 listeners.changeling_long_jump_destination[2]({garrison_residence=function()return {region=function()return {name=function()return "altdorf" end}end}end})
 expect(body.text,"Телепортировать армию к ","Teleport the army to ")
 expect(body.text,"Армия потратит оставшиеся очки хода.","The army will spend its remaining movement points.")
 if not free then expect(body.text,"Прыжок также расходует Ветра Магии.","The jump also costs Winds of Magic.") end
 if common then assert(body.text:find("Altdorf",1,true),"Keep native region name")
 else assert(body.text:find("the selected settlement",1,true),"Absent API gives readable destination") end
end
local function accept()listeners.changeling_long_jump_dialog[2]({string="button_tick"})end
arm();eligible=false;accept();expect(button.tooltip,"Армия больше не готова к прыжку","The army is no longer ready to jump");eligible=true
arm();afford=false;accept();expect(button.tooltip,"Недостаточно Ветров Магии","Not enough Winds of Magic");afford=true
arm();valid=false;accept();expect(button.tooltip,"Нет доступной точки рядом с поселением","No available position near the settlement");valid=true
arm();accepted=false;accept();expect(button.tooltip,"Игра отклонила телепортацию","The game rejected the teleport");accepted=true
arm();accept();expect(button.tooltip,"Армия телепортирована","Army teleported");assert(charged==1 and moved==1)
free=true;arm();assert(not body.text:find(expected_ru and "Прыжок также" or "The jump also",1,true));accept();assert(charged==1 and moved==2)
print("Teleport runtime "..language..(TEST_DELAYED and " delayed" or "").." passed")
