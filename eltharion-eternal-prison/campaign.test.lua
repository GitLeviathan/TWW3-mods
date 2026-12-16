-- Package-level smoke test: execute the shipped loader, run first tick, then
-- reload its saved state. This catches wiring/scope/save-key mistakes that
-- individual collection and controller suites cannot exercise.
local source=...
assert(type(source)=='string','The runner must provide the actual packaged script')
-- Warhammer III's Lua math library omits this constant.
math.huge=nil
local function list()return {num_items=function()return 0 end}end
local saved,first,created,listeners,applied
local function boot(multiplayer,faction)
    created,listeners,applied=0,{},nil
    local yvresse={has_effect_bundle=function()return false end}
    local object={}
    for _,name in ipairs({'SetStateText','SetTooltipText','PropagatePriority','MoveTo'})do object[name]=function()end end
    object.Dimensions=function()return 1920,1080 end
    common={get_localised_string=function(key)return key end}
    find_uicomponent=function()return nil end
    out=function()end
    cm={
        add_first_tick_callback=function(_,fn)first=fn end,
        is_multiplayer=function()return multiplayer end,
        get_local_faction_name=function()return faction end,
        get_saved_value=function()return saved end,
        set_saved_value=function(_,key,value)assert(key=='codex_eltharion_eternal_prison_v1');saved=value end,
        get_faction=function()return yvresse end,
        get_family_member_by_cqi=function()return {is_null_interface=function()return true end}end,
        create_new_custom_effect_bundle=function()
            return {is_null_interface=function()return false end,set_duration=function()end,
                add_effect=function(self,key,scope,value)self[key]={scope,value}end}
        end,
        apply_custom_effect_bundle_to_faction=function(_,bundle,target)assert(target==yvresse);applied=bundle end,
        model=function()return {world=function()return {faction_list=list}end}end,
        repeat_real_callback=function()end,
        real_callback=function()end,
        add_saving_game_callback=function()end,
    }
    core={add_listener=function(_,name,event)listeners[name]=event end,
        get_or_create_component=function()created=created+1;return object end,
        get_ui_root=function()return object end}
    assert(loadstring(source))();first()
end
boot(false,'wh2_main_hef_yvresse')
assert(saved and saved.version==1 and saved.chambers==1)
assert(created==0 and listeners.codex_ep_capture=='ImprisonmentEvent')
assert(saved.catalog.wh2_main_def_malekith.name_key)
assert(not saved.catalog.wh2_dlc15_hef_eltharion)
assert(applied==nil)
saved.chambers=5
saved.prisoners.wh2_main_def_malekith={key='wh2_main_def_malekith',race='wh2_main_sc_def_dark_elves',fm=17,cqi=42}
local valkia='wh3_dlc20_kho_valkia'
saved.catalog[valkia].race='wh_main_sc_chs_chaos'
saved.prisoners[valkia]={key=valkia,race='wh_main_sc_chs_chaos'}
for key,lord in pairs(saved.catalog)do
    if lord.race=='wh_main_sc_dwf_dwarfs' then saved.prisoners[key]={race=lord.race} end
end
boot(false,'wh2_main_hef_yvresse')
assert(saved.chambers==8 and saved.prisoners.wh2_main_def_malekith)
assert(saved.prisoners.wh2_main_def_malekith.fm==17 and saved.prisoners.wh2_main_def_malekith.cqi==42)
assert(listeners.codex_ep_panel_open=='PanelOpenedCampaign' and listeners.codex_ep_click=='ComponentLClickUp')
assert(saved.catalog.wh2_main_def_malekith.name_key)
assert(saved.catalog[valkia].race=='wh3_main_sc_kho_khorne' and saved.prisoners[valkia].race=='wh3_main_sc_kho_khorne')
assert(applied.wh_main_effect_building_construction_cost_mod[2]==-20)
assert(applied.wh3_main_effect_building_construction_time_add_mod_all[2]==-1)
assert(applied.wh_main_effect_agent_action_success_chance[2]==5)
assert(not applied.wh_main_effect_agent_action_cost_mod)
local wood_elves={}
local wood_elf_race='wh_dlc05_sc_wef_wood_elves'
for key,lord in pairs(saved.catalog)do
    if lord.race==wood_elf_race then wood_elves[#wood_elves+1]=key end
end
assert(#wood_elves>1)
saved.catalog.extra_wood_elf={race=wood_elf_race}
wood_elves[#wood_elves+1]='extra_wood_elf'
saved.prisoners[wood_elves[1]]={race=wood_elf_race}
boot(false,'wh2_main_hef_yvresse')
assert(applied.wh3_main_effect_province_growth_faction[1]=='faction_to_province_own')
assert(applied.wh3_main_effect_province_growth_faction[2]==10 and not applied.codex_epr_archer_stalk)
for _,key in ipairs(wood_elves)do saved.prisoners[key]={race=wood_elf_race} end
boot(false,'wh2_main_hef_yvresse')
assert(applied.wh3_main_effect_province_growth_faction[2]==10*#wood_elves)
assert(applied.codex_epr_archer_stalk[2]==1 and not applied.codex_epr_missile_damage)
boot(true,'wh2_main_hef_yvresse');assert(created==0)
boot(false,'wh2_main_hef_eataine');assert(created==0)
print('campaign: packaged loader, persistent reload and faction/multiplayer scope PASS')
