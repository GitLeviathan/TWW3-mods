local state={current=nil,pending="wh3_dlc24_tze_the_changeling_expansion_symbiotic_1"}
local catalog=dofile("catalog.lua").builds
local slot={template_key=function() return "wh3_dlc24_tze_cult_changeling" end,active=function() return true end}
local region={cqi=function() return 7 end,is_abandoned=function() return false end}
local manager={slot_set_key=function() return "wh3_dlc24_slot_set_tze_changeling" end,
    region=function() return region end,slots=function() return {num_items=function() return 1 end,item_at=function() return slot end} end}
local env=setmetatable({common={get_context_value=function(_,_,expression)
    if expression:find("ConstructionItemContext.BuildingLevelRecordContext.Key",1,true) then return state.pending end
    if expression:find(".IsEmpty",1,true) then return state.current==nil end
    if expression:find(".BuildingContext.BuildingLevelRecordContext.Key",1,true) then return state.current end
    error(expression)
end}}, {__index=_G})
local native=setfenv(assert(loadfile("native.lua")),env)()
local present,pending=native.spread_state(manager,catalog)
assert(present and pending, "Pending spread must reserve the region before a building exists")
state.current,state.pending=state.pending,nil
present,pending=native.spread_state(manager,catalog)
assert(present and not pending, "A built or dismantling spread building counts until actually removed")
state.current=nil
present,pending=native.spread_state(manager,catalog)
assert(not present and not pending, "After demolition there is no built or pending spread")
state.current="wh3_dlc24_tze_the_changeling_income_symbiotic_2"
state.pending="wh3_dlc24_tze_the_changeling_growth_parasitic_1"
local economy=native.building_state(manager,catalog)
assert(economy.present.gold and economy.present.books and economy.pending.books and not economy.pending.gold,
    "A built income and queued grimoire count as both categories, across either cult branch")
state.current=nil
economy=native.building_state(manager,catalog)
assert(not economy.present.gold and economy.present.books, "An empty slot does not imply a built income category")
state.pending=nil
economy=native.building_state(manager,catalog)
assert(not next(economy.present), "A fully empty cult has no economic buildings")
region.is_abandoned=function() return true end
slot.active=function() return false end
state.pending="wh3_dlc24_tze_the_changeling_income_parasitic_1"
economy=native.building_state(manager,catalog)
assert(economy.present.gold and economy.pending.gold,
    "Read-only inventory must still count queued buildings when the host becomes abandoned or the slot inactive")
local full_catalog=dofile("catalog.lua")
assert(full_catalog.preset_group("wh3_dlc24_tze_the_changeling_diplomacy_parasitic_3")=="diplomacy")
state.current="wh3_dlc24_tze_the_changeling_diplomacy_symbiotic_3"
state.pending="wh3_dlc24_tze_the_changeling_horror_barracks_2"
economy=native.building_state(manager,catalog,full_catalog.preset_group)
assert(economy.present.diplomacy and economy.present.horrors and economy.pending.horrors,
    "Preset presence recognises higher tiers of every preset family")
print("Cult native spread occupancy: pending, built/dismantling and removed passed")
