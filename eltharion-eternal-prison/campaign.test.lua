-- Package-level smoke test: execute the shipped loader, run first tick, then
-- reload its saved state. This catches wiring/scope/save-key mistakes that
-- individual collection and controller suites cannot exercise.
local source=...
assert(type(source)=='string','The runner must provide the actual packaged script')
-- Warhammer III's Lua math library omits this constant.
math.huge=nil
local function list(items)
    return {num_items=function()return #(items or {})end,item_at=function(_,i)return items[i+1]end}
end
local saved,first,created,listeners,applied,summary,applied_force
local callbacks,armies,held={},{},{}
local grimgor_victory=false
local function force(id,subtype)
    local army={subtype=subtype}
    function army:has_general()return self.subtype~=nil end
    function army:general_character()
        return {is_null_interface=function()return false end,character_details=function()
            return {character_subtype_key=function()return self.subtype end}
        end}
    end
    function army:is_army()return true end
    function army:is_armed_citizenry()return false end
    function army:pooled_resource_manager()return nil end
    function army:command_queue_index()return id end
    function army:has_effect_bundle(key)return key=='codex_epr_eltharion_vanguard' and self.vanguard end
    return army
end
local function boot(multiplayer,faction)
    created,listeners,applied,summary=0,{},nil,nil
    callbacks,applied_force={},0
    local yvresse={has_effect_bundle=function()return false end,military_force_list=function()return list(armies)end,
        is_null_interface=function()return false end}
    local object={}
    for _,name in ipairs({'SetStateText','SetTooltipText','PropagatePriority','MoveTo'})do object[name]=function()end end
    object.Dimensions=function()return 1920,1080 end
    common={get_localised_string=function(key)return key end}
    find_uicomponent=function()return nil end
    out=function(message)
        assert(not string.find(message,"|reward_error|",1,true),message)
    end
    cm={
        add_first_tick_callback=function(_,fn)first=fn end,
        is_multiplayer=function()return multiplayer end,
        get_local_faction_name=function()return faction end,
        get_saved_value=function()return saved end,
        set_saved_value=function(_,key,value)assert(key=='codex_eltharion_eternal_prison_v1');saved=value end,
        get_faction=function()return yvresse end,
        pending_battle_cache_faction_won_battle_against_unit=function(_,key,unit)
            assert(key=='wh2_main_hef_yvresse' and unit=='wh_main_grn_cha_grimgor_ironhide')
            return grimgor_victory
        end,
        get_family_member_by_cqi=function()return {is_null_interface=function()return true end}end,
        create_new_custom_effect_bundle=function(_,key)
            return {key=key,is_null_interface=function()return false end,set_duration=function()end,
                add_effect=function(self,key,scope,value)self[key]={scope,value}end}
        end,
        apply_custom_effect_bundle_to_faction=function(_,bundle,target)
            assert(target==yvresse)
            if bundle.key=='codex_epr_reward_summary' then summary=bundle else applied=bundle end
        end,
        apply_effect_bundle_to_force=function(_,key,id,duration)
            assert(key=='codex_epr_eltharion_vanguard' and duration==0)
            for _,army in ipairs(armies) do
                if army:command_queue_index()==id then army.vanguard=true end
            end
            applied_force=applied_force+1
        end,
        remove_effect_bundle_from_force=function(_,key,id)
            assert(key=='codex_epr_eltharion_vanguard')
            for _,army in ipairs(armies) do
                if army:command_queue_index()==id then army.vanguard=nil end
            end
        end,
        callback=function(_,fn)fn()end,
        model=function()return {campaign_name_key=function()return 'wh3_main_combi'end,
            world=function()return {faction_list=list}end,
            prison_system=function()return {get_faction_prisoners=function()return list(held)end}end}end,
        repeat_real_callback=function()end,
        real_callback=function()end,
        add_saving_game_callback=function()end,
    }
    core={add_listener=function(_,name,event,condition,callback)
            listeners[name]=event
            callbacks[name]=function(context)
                if condition==true or condition(context) then callback(context) end
            end
        end,
        get_or_create_component=function()created=created+1;return object end,
        get_ui_root=function()return object end}
    assert(loadstring(source))();first()
end
boot(false,'wh2_main_hef_yvresse')
assert(saved and saved.version==1 and saved.chambers==1)
assert(created==0 and listeners.codex_ep_capture=='ImprisonmentEvent')
assert(listeners.codex_epr_search_victory=='MissionSucceeded' and listeners.codex_epr_search_turn=='FactionTurnStart')
assert(listeners.codex_ep_confederation=='FactionJoinsConfederation')
assert(saved.catalog.wh2_main_def_malekith.name_key)
assert(not saved.catalog.wh2_dlc15_hef_eltharion)
assert(applied==nil and summary==nil)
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
assert(summary.codex_epr_tooltip_wh_main_sc_dwf_dwarfs_0[2]==-20)
assert(summary.codex_epr_tooltip_wh_main_sc_dwf_dwarfs_full[2]==1)
assert(not applied.codex_epr_tooltip_wh_main_sc_dwf_dwarfs_0)
assert(applied.wh3_main_effect_building_construction_time_add_mod_all[2]==-1)
assert(applied.wh_main_effect_agent_action_success_chance[2]==5)
assert(not applied.wh_main_effect_agent_action_cost_mod)
assert(applied.codex_epr_mw_all_armour[1]=='faction_to_force_own')
assert(applied.codex_epr_mw_all_armour[2]==8, 'Malekith and Thorgrim grant +3 and +5 armour to all Mistwalkers')
local ghorst='wh_dlc04_vmp_helman_ghorst'
local nagash='wh3_dlc29_nag_nagash'
saved.prisoners[ghorst]={race=saved.catalog[ghorst].race}
saved.prisoners[nagash]={race=saved.catalog[nagash].race}
boot(false,'wh2_main_hef_yvresse')
assert(applied.codex_epr_mw_all_ward[1]=='faction_to_force_own')
assert(applied.codex_epr_mw_all_ward[2]==5)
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
local changeling='wh3_dlc24_tze_the_changeling'
local eltharion='wh2_dlc15_hef_eltharion'
armies={force(12,eltharion),force(13,'another_lord')}
held[1]={is_null_interface=function()return false end,command_queue_index=function()return 44 end}
saved.pending[changeling]={key=changeling,race=saved.catalog[changeling].race,fm=44}
boot(false,'wh2_main_hef_yvresse')
assert(not armies[1].vanguard and not applied.codex_epr_mw_faith_stalk)
saved.prisoners[changeling]=saved.pending[changeling]
saved.pending[changeling]=nil
held[1]=nil
boot(false,'wh2_main_hef_yvresse')
assert(armies[1].vanguard and not armies[2].vanguard and applied_force==1)
assert(applied.codex_epr_mw_faith_stalk[1]=='faction_to_force_own')
assert(applied.codex_epr_mw_faith_stalk[2]==1)
assert(applied.codex_epr_mw_wh2_main_item_passive_supreme_spellshield[2]==1)
callbacks.codex_epr_vanguard_before_battle()
assert(applied_force==1, 'Do not reissue the army bonus when its commander has not changed')
armies[1].subtype,armies[2].subtype=armies[2].subtype,armies[1].subtype
callbacks.codex_epr_vanguard_CharacterReplacingGeneral()
assert(not armies[1].vanguard and armies[2].vanguard and applied_force==2)
boot(false,'wh2_main_hef_yvresse')
assert(not armies[1].vanguard and armies[2].vanguard and applied_force==0)
local zhatan='wh3_dlc23_chd_zhatan'
saved.prisoners[zhatan]={race=saved.catalog[zhatan].race}
boot(false,'wh2_main_hef_yvresse')
assert(applied.codex_epr_mw_spire_recruit[2]==-8)
local grimgor='wh_main_grn_grimgor_ironhide'
local reflection='codex_epr_mw_faith_charge_reflection'
local defence='codex_epr_mw_faith_charge_defense'
local function battle(fought)
    callbacks.codex_epr_grimgor_victory({model=function()
        return {pending_battle=function()return {has_been_fought=function()return fought end}end}
    end})
end
assert(listeners.codex_epr_grimgor_victory=='BattleCompleted')
battle(true)
grimgor_victory=true
battle(false)
assert(not saved.grimgor_defeated and not applied[reflection] and not applied[defence])
battle(true)
assert(saved.grimgor_defeated and not saved.prisoners[grimgor])
assert(applied[reflection][1]=='faction_to_force_own' and applied[reflection][2]==1)
assert(applied[defence][1]=='faction_to_force_own' and applied[defence][2]==1)
local attack_before_capture=applied.codex_epr_mw_faith_attack and applied.codex_epr_mw_faith_attack[2] or 0
boot(false,'wh2_main_hef_yvresse')
assert(saved.grimgor_defeated and applied[reflection][2]==1 and applied[defence][2]==1)
saved.grimgor_defeated=nil
saved.prisoners[grimgor]={race=saved.catalog[grimgor].race}
boot(false,'wh2_main_hef_yvresse')
assert(saved.grimgor_defeated and applied[reflection][2]==1 and applied[defence][2]==1)
assert(applied.codex_epr_mw_faith_attack[2]==attack_before_capture+5)
assert(not applied.codex_epr_mw_wh2_dlc15_lord_passive_best_of_da_best)
boot(true,'wh2_main_hef_yvresse');assert(created==0)
boot(false,'wh2_main_hef_eataine');assert(created==0)
print('campaign: packaged loader, persistent reload and faction/multiplayer scope PASS')
