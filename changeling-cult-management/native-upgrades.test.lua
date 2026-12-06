-- The native construction popup enumerates PossibleUpgradeChainList / LevelsList.
-- Its available levels need not all be present in the short PossibleUpgradeList.
local catalog=dofile("catalog.lua")
local management=dofile("management.lua")
local prefix="wh3_dlc24_tze_the_changeling_"
local current,target=prefix.."monster_barracks_1",prefix.."monster_barracks_2"
local caster,caster_target=prefix.."caster_1",prefix.."caster_2"
local slots={}
for i=1,2 do
    slots[i]={template_key=function() return catalog.slot_template end,active=function() return true end,
        cqi=function() return 190+i end}
end
local region={name=function() return "wh3_main_combi_region_waldenhof" end,cqi=function() return 514 end,
    is_null_interface=function() return false end,
    is_abandoned=function() return false end,province_name=function() return "sylvania" end,
    owning_faction=function() return {name=function() return "wh3_dlc29_nag_host_of_nagash" end} end}
local manager={slot_set_key=function() return catalog.slot_set end,region=function() return region end,
    faction=function() return {name=function() return catalog.faction end} end,
    slots=function() return {num_items=function() return #slots end,item_at=function(_,i) return slots[i+1] end} end}
region.foreign_slot_managers=function() return {num_items=function() return 1 end,item_at=function() return manager end} end
local blocked,changed,direct_enabled,issued=false,false,false,{}
local env=setmetatable({},{__index=_G})
env.cm={get_local_faction_name=function() return catalog.faction end,get_region=function() return region end}
env.common={get_context_value=function(_,_,expression)
    local index=tonumber(expression:match("Index == (%d+)")) or 0
    local built=index==0 and current or caster
    local next_level=index==0 and target or caster_target
    if expression:find("IsContextValid(slot) &&",1,true) then return true end
    if expression:find(".IsEmpty",1,true) then return false end
    if expression:find(".BuildingContext.BuildingLevelRecordContext.Key",1,true) then return changed and "changed" or built end
    if expression:find(".BuildingContext.IsDamaged",1,true) then return false end
    if expression:find(".CanDismantle",1,true) then return false end
    if expression:find("PossibleUpgradeChainList",1,true) then
        if expression:find("CanBuildInCurrentSlot",1,true) then
            local selected=expression:match('Key == "([^"]+)"')
            return not blocked and selected~=built
        end
        if expression:find("CreateCost",1,true) then return 2500 end
        if expression:find("CreateTime",1,true) then return 3 end
        if expression:find("PooledResourceTransactionList.Size",1,true) then return 0 end
        if expression:find("CanAfford",1,true) then return true end
        if expression:find(".LevelsList.Size",1,true) then return 2 end
        if expression:find(".LevelsList.At(0).Key",1,true) then return built end
        if expression:find(".LevelsList.At(1).Key",1,true) then return next_level end
        if expression:find(".Size",1,true) then return 1 end
    end
    if expression:find("PossibleUpgradeList",1,true) then
        -- No upgrade is exposed by the legacy short list in this regression case.
        if expression:find(".Size",1,true) then return direct_enabled and 1 or 0 end
        if expression:find(".At(0).Key",1,true) then return next_level end
        if expression:find("CanBuildInCurrentSlot",1,true) then return false end
    end
    error("Unexpected CCO query: "..expression)
end,call_context_command=function(_,_,expression) issued[#issued+1]=expression end}
local native=setfenv(assert(loadfile("native.lua")),env)()
local jobs={}
native.scan_manager(manager,catalog.builds,jobs)
local rows=management.rank(jobs,{[region:name()]={name="Waldenhof",gdp=0,targets=0}},catalog.builds).other
assert(#rows==2,"Both Waldenhof military upgrades from the native construction tree must reach Other upgrades")
assert(#jobs==2,"The built tree level cannot itself become a construction offer")
direct_enabled=true
local duplicate_jobs={};native.scan_manager(manager,catalog.builds,duplicate_jobs)
assert(#duplicate_jobs==2,"A level shared by the short list and construction tree appears only once per slot")
direct_enabled=false
local job=rows[1]
assert(native.validate(job),"Tree-discovered jobs must use the same level resolver during validation")
assert(native.issue(job) and #issued==1 and issued[1]:find(".Construct(",1,true),"Issue the selected native level in its existing slot")
blocked=true
assert(not native.validate(job),"A tree entry never bypasses CanBuildInCurrentSlot")
jobs={};native.scan_manager(manager,catalog.builds,jobs)
assert(#jobs==0,"Blocked tree levels cannot become offers")
blocked,changed=false,true
assert(not native.validate(job),"A changed current building invalidates the previously selected upgrade")
print("Cult native upgrade trees: military discovery, ranking, validation, issue and blocked/stale slots passed")
