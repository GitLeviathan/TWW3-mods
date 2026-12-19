local bonuses = dofile("race-bonuses.lua")
local collection = dofile("collection.lua")
local faction = {has_effect_bundle = function() return false end}
local applied
local cm = {
    get_faction = function() return faction end,
    create_new_custom_effect_bundle = function()
        return {
            is_null_interface = function() return false end,
            set_duration = function(_, turns) assert(turns == 0) end,
            add_effect = function(self, key, scope, value) self[key] = {scope, value} end,
        }
    end,
    apply_custom_effect_bundle_to_faction = function(_, bundle, target)
        assert(target == faction)
        applied = bundle
    end,
}
local catalog = {}
for i = 1, 6 do
    local key = "dwarf" .. i
    catalog[key] = {key = key, race = "dwarf"}
end
local definitions = {
    dwarf = {
        starts = {-3}, ends = {-20},
        base = {{key = "building_cost", scope = "region"}},
        full = {{key = "build_time", scope = "region", value = -1}},
    },
}
local state = collection.new()
local controller = bonuses.new(cm, {}, collection, state, catalog, definitions, "yvresse")
controller.refresh()
assert(not applied, "An empty collection grants no effects")
state.pending.dwarf2 = catalog.dwarf2
state.prisoners.dwarf1 = catalog.dwarf1
controller.refresh()
assert(applied.building_cost[2] == -3 and not applied.build_time)
state.prisoners.dwarf2 = catalog.dwarf2
controller.refresh()
assert(applied.building_cost[2] == -6.4 and not applied.build_time)
local previous = applied
controller.refresh()
assert(applied == previous, "Refreshing unchanged progress must not reissue the bundle")
for key, lord in pairs(catalog) do state.prisoners[key] = lord end
controller.refresh()
assert(applied.building_cost[2] == -20 and applied.build_time[2] == -1)
print("race bonuses: permanent prisoners, interpolation, full collection and idempotent refresh PASS")

local function list(items)
    return {num_items=function()return #items end,item_at=function(_,i)return items[i+1] end}
end
local function named(name, methods)
    methods = methods or {}
    methods.is_null_interface = function()return false end
    methods.name = function()return name end
    return methods
end
local effects, turns, listeners = {}, 3, {}
local cap, influence, movement, discovered = 120, 0, 0, {}
local resource = named("winds",{maximum_value=function()return cap+effects.winds end})
effects.winds = 0
local army = named("army",{
    command_queue_index=function()return 70 end,
    faction=function()return faction end,
    has_effect_bundle=function()return effects.winds>0 end,
    pooled_resource_manager=function()return named("pool",{resource=function()return resource end}) end,
})
local partner = named("cathay",{is_dead=function()return false end})
local non_partner = named("chaos",{is_dead=function()return false end})
local skaven = named("skaven",{culture=function()return "wh2_main_skv_skaven" end})
local slots = list({named("undercity",{faction=function()return skaven end}),
    named("cult",{faction=function()return named("cultists",{culture=function()return "wh3_main_tze_tzeentch" end})end})})
faction.name = function()return "yvresse" end
faction.military_force_list = function()return list({army})end
faction.trade_agreement_with = function(_,other)return other==partner end
faction.region_list = function()return list({{foreign_slot_managers=function()return slots end}})end
cm.model = function()return {world=function()return {faction_list=function()return list({faction,partner,non_partner})end}end}end
cm.turn_number = function()return turns end
cm.change_influence = function(_,name,value)assert(name=="yvresse");influence=influence+value end
cm.foreign_slot_set_reveal_to_faction = function(_,target,slot)assert(target==faction);discovered[slot:name()]=true end
cm.get_military_force_by_cqi = function(_,cqi)if cqi==70 then return army end end
cm.apply_effect_bundle_to_force = function(_,key,cqi,turns)
    assert(key=="codex_epr_victory_movement" and cqi==70 and turns==1)
    movement=movement+1
end
cm.apply_custom_effect_bundle_to_force = function(_,bundle,target)
    assert(target==army)
    effects.winds=bundle.wh3_main_effect_winds_of_magic_pool_cap[2]
end
cm.char_is_general_with_army = function()return true end
local core = {add_listener=function(_,_,event,condition,callback)
    local previous=listeners[event]
    listeners[event]=function(context)
        if previous then previous(context) end
        if condition(context) then callback(context) end
    end
end}
local turn_context = {faction=function()return faction end}
local character = {faction=function()return faction end,won_battle=function()return true end,
    military_force=function()return army end}
local battle_context = {character=function()return character end}
state = collection.new()
catalog = {}
definitions = {magic={base={{dynamic="winds_cap"}},starts={10},ends={10}}}
for key,scripted in pairs({merchant="trade_influence",fighter="victory_movement",spy="undercity_detection"})do
    catalog[key]={race=key}
    definitions[key]={base={},scripted=scripted}
    state.prisoners[key]={race=key}
end
catalog.magic={race="magic"}
state.prisoners.magic={race="magic"}
local refresh
refresh = bonuses.new(cm,core,collection,state,catalog,definitions,"yvresse",function()refresh.refresh()end)
refresh.install()
refresh.refresh()
assert(effects.winds==12 and discovered.undercity and not discovered.cult)
listeners.CharacterCompletedBattle(battle_context)
listeners.CharacterCompletedBattle(battle_context)
assert(movement==0 and state.reward_victories[70])
turns = 4
listeners.FactionTurnStart(turn_context)
listeners.FactionTurnStart(turn_context)
assert(influence==1 and movement==1 and not next(state.reward_victories))
cap = 150
refresh.refresh()
assert(effects.winds==15, "Winds bonus must scale with the unmodified capacity and never grow on its own")
local restored = collection.new(state)
assert(restored.reward_influence_turn==4 and restored.reward_winds[70]==15)
print("race bonuses: trade, victory queue, selective detection, reserve percentages and save data PASS")

local deferred
cm.callback=function(_,callback) assert(not deferred);deferred=callback end
local function settle()
    if deferred then
        local callback=deferred
        deferred=nil
        callback()
    end
end
local function recruit(id, skill)
    listeners.CharacterRecruited({character=function()
        return {faction=function()return faction end,command_queue_index=function()return id end,
            background_skill=function()return skill end}
    end})
end
local function spend(amount)
    assert(listeners.InfluenceChangedEvent,"The full collection must observe the influence debit")
    listeners.InfluenceChangedEvent({faction=function()return faction end,amount=function()return -amount end})
end
state=collection.new()
catalog={lord={race="elves"}}
definitions={wh2_main_sc_hef_high_elves={base={},scripted="recruitment_refund",recruitment_costs={affinity=15,standard=60}}}
catalog.lord.race="wh2_main_sc_hef_high_elves"
listeners={}
influence=0
refresh=bonuses.new(cm,core,collection,state,catalog,definitions,"yvresse",function()end)
refresh.install()
refresh.refresh()
spend(60);recruit(1,"standard");settle()
assert(influence==0)
state.prisoners.lord=catalog.lord
refresh.refresh()
spend(15);recruit(2,"affinity");recruit(2,"affinity");settle()
assert(influence==8)
recruit(3,"standard");spend(60);settle()
assert(influence==38)
spend(60);settle();recruit(4,"standard");settle()
assert(influence==38)
recruit(5,"affinity");spend(40);settle()
assert(influence==38)
spend(60);spend(15);recruit(6,"standard");recruit(7,"affinity");settle()
assert(influence==76)
spend(60);spend(60);recruit(8,"standard");settle()
assert(influence==76)
print("race bonuses: recruitment refunds match confirmed influence costs exactly once PASS")
