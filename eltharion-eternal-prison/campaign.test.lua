-- Package-level smoke test: execute the shipped loader, run first tick, then
-- reload its saved state. This catches wiring/scope/save-key mistakes that
-- individual collection and controller suites cannot exercise.
local source=...
assert(type(source)=='string','The runner must provide the actual packaged script')
-- Warhammer III's Lua math library omits this constant.
math.huge=nil
local function list()return {num_items=function()return 0 end}end
local saved,first,created,listeners
local function boot(multiplayer,faction)
    created,listeners=0,{}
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
        get_faction=function()return {is_null_interface=function()return false end}end,
        get_family_member_by_cqi=function()return {is_null_interface=function()return true end}end,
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
saved.chambers=5
saved.prisoners.wh2_main_def_malekith={key='wh2_main_def_malekith',race='wh2_main_sc_def_dark_elves',fm=17,cqi=42}
local valkia='wh3_dlc20_kho_valkia'
saved.catalog[valkia].race='wh_main_sc_chs_chaos'
saved.prisoners[valkia]={key=valkia,race='wh_main_sc_chs_chaos'}
boot(false,'wh2_main_hef_yvresse')
assert(saved.chambers==5 and saved.prisoners.wh2_main_def_malekith)
assert(saved.prisoners.wh2_main_def_malekith.fm==17 and saved.prisoners.wh2_main_def_malekith.cqi==42)
assert(listeners.codex_ep_panel_open=='PanelOpenedCampaign' and listeners.codex_ep_click=='ComponentLClickUp')
assert(saved.catalog.wh2_main_def_malekith.name_key)
assert(saved.catalog[valkia].race=='wh3_main_sc_kho_khorne' and saved.prisoners[valkia].race=='wh3_main_sc_kho_khorne')
boot(true,'wh2_main_hef_yvresse');assert(created==0)
boot(false,'wh2_main_hef_eataine');assert(created==0)
print('campaign: packaged loader, persistent reload and faction/multiplayer scope PASS')
