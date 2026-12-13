local native = {}
-- Cost keys discovered by the native browser; no hardcoded clan/resource whitelist.
local resource_keys = {}

-- undercity and catalog are local closures supplied by the standalone package builder.
local function query(region_cqi, expression)
    local ok, value = pcall(common.get_context_value, "CcoCampaignSettlement", region_cqi, expression)
    if ok then return value end
end
local function number(value)
    return type(value)=="number" and value==value and value~=1/0 and value~=-1/0
end
local function integer(value)
    return number(value) and value>=0 and value%1==0
end
local function safe(method, object)
    local ok,value=pcall(function() return object[method](object) end)
    if ok then return value end
end

local function slot_list(slot_set)
    return "HostileForeignSlotList(PlayersFaction, CcoSlotSetRecord(" .. string.format("%q", slot_set) .. "))"
end

local function slot_expression(job)
    return slot_list(job.slot_set) .. ".FirstContext(Index == " .. job.slot_index .. ")"
end

local function candidates(slot, occupied)
    if occupied then
        return "Join(" .. slot .. ".PossibleUpgradeList, " .. slot .. ".PossibleUpgradeOnlyConversionsList).Distinct"
    end
    return slot .. ".PossibleBuildingChainsList"
end

local function level_expression(slot, job)
    local matches = "Key == " .. string.format("%q", job.level)
    if job.kind == "upgrade" then
        local direct = candidates(slot, true) .. ".FirstContext(" .. matches .. ")"
        -- The construction popup uses PossibleUpgradeChainList / LevelsList.
        -- Some native tree levels are absent from the short upgrade lists.
        local tree = slot .. ".PossibleUpgradeChainList.FirstContext(LevelsList.Any(" .. matches
            .. ")).LevelsList.FirstContext(" .. matches .. ")"
        return "GetIfElse(IsContextValid(" .. direct .. "), " .. direct .. ", " .. tree .. ")"
    end
    return candidates(slot, false) .. ".FirstContext(LevelsList.FirstContext." .. matches .. ").LevelsList.FirstContext"
end

local function building_query(job, slot, expression)
    return query(job.region_cqi, "(slot = " .. slot .. ", level = " .. level_expression(slot, job)
        .. ") => { " .. expression .. " }")
end

local function slot_ready(job, slot)
    return query(job.region_cqi, "(slot = " .. slot .. ") => { IsContextValid(slot)"
        .. " && slot.IsForeignSlot && slot.IsPlayerFaction && slot.IsActive"
        .. " && slot.ForeignSlotSetKey == " .. string.format("%q", job.slot_set)
        .. " && slot.SlotTemplateKey == " .. string.format("%q", undercity.sets[job.slot_set])
        .. " && !IsContextValid(slot.ConstructionItemContext) && !slot.IsDismantling }") == true
end

local function current_building(job, slot)
    local empty=query(job.region_cqi, slot .. ".IsEmpty")
    if empty==true then return nil,true end
    if empty~=false then return nil,false end
    local current=query(job.region_cqi, slot .. ".BuildingContext.BuildingLevelRecordContext.Key")
    if type(current)=="string" and current~="" then return current,true end
    return nil,false
end

local function construction_quote(job, slot)
    local gold = building_query(job, slot, "level.CreateCost(slot.SettlementContext, PlayersFaction)")
    local turns = building_query(job, slot, "level.CreateTime(slot)")
    if not number(gold) or gold<0 or not integer(turns) then return end

    local transaction = "level.ResourceCostContext(slot)"
    local pooled = transaction .. ".PooledResourceTransactionList"
    local count = building_query(job, slot, "GetIfElse(IsContextValid(" .. transaction .. "), " .. pooled .. ".Size, 0)")
    if not integer(count) then return end

    local resources = {}
    for i = 0, count - 1 do
        local entry = pooled .. ".At(" .. i .. ")"
        local key = building_query(job, slot, entry .. ".ResourceKey")
        local amount = building_query(job, slot, entry .. ".AbsoluteValue")
        if type(key) ~= "string" or key=="" or not number(amount) or amount<0 then return end
        resources[key] = (resources[key] or 0) + amount
        resource_keys[key]=true
    end

    local can_pay = "level.CanAfford(slot.SettlementContext, PlayersFaction)"
    if count > 0 then can_pay = can_pay .. " && level.CanAffordResourceCostForSlot(slot)" end
    local affordable = building_query(job, slot, can_pay)
    if type(affordable) ~= "boolean" then return end
    return gold, turns, affordable, resources
end

local function can_construct(job, slot)
    return building_query(job, slot, "IsContextValid(level) && level.CanBuildInCurrentSlot(slot)") == true
end

local function can_remove(job, slot)
    return job.current ~= nil and job.level == job.current and query(job.region_cqi, slot .. ".CanDismantle") == true
end

local function add_construction(jobs, base, slot, level, catalog)
    if type(level) ~= "string" or not catalog[level] then return end
    local job = {}
    for key, value in pairs(base) do job[key] = value end
    job.level = level
    job.kind = job.current and "upgrade" or "build"
    if not can_construct(job, slot) then return end
    job.gold, job.turns, job.affordable, job.resources = construction_quote(job, slot)
    if job.gold ~= nil then jobs[#jobs + 1] = job end
end

local function scan_slot(jobs, region, slot_set, model_slot, index, catalog, site)
    local job = {
        region = region:name(),
        region_cqi = region:cqi(),
        province = region:province_name(),
        owner = region:owning_faction():name(),
        slot = model_slot:cqi(),
        slot_index = index,
        slot_set = slot_set,
    }
    local slot = slot_expression(job)
    local known
    job.current,known = current_building(job, slot)
    local queued = query(job.region_cqi,"GetIfElse(IsContextValid("..slot..".ConstructionItemContext), "
        ..slot..".ConstructionItemContext.BuildingLevelRecordContext.Key, \"\")")
    local queue_known=type(queued)=="string"
    if queued=="" or not queue_known then queued=nil end
    local dismantling=query(job.region_cqi,slot..".IsDismantling")
    local damaged=false
    if job.current~=nil then damaged=query(job.region_cqi,slot..".BuildingContext.IsDamaged") end
    local inventory_known=known and queue_known and type(dismantling)=="boolean" and type(damaged)=="boolean"
    site.slots[index]={
        slot=job.slot, active=model_slot:active(), current=job.current,
        queued=queued, dismantling=dismantling, damaged=damaged, unknown=not inventory_known,
    }
    if queued or dismantling or not inventory_known then
        site.pending[#site.pending+1]={region=job.region,current=job.current,level=queued or job.current,
            kind=dismantling and "remove" or job.current and "upgrade" or "build",
            unknown=not inventory_known or not catalog[queued or job.current] or job.current~=nil and not catalog[job.current],damaged=damaged}
    end
    if queued and catalog[queued] and catalog[queued].spread>0 then site.spread_pending=true end
    if not inventory_known or not slot_ready(job, slot) then return end
    job.damaged = damaged

    local possible = candidates(slot, job.current ~= nil)
    local count = query(job.region_cqi, possible .. ".Size"); if not integer(count) then count=0 end
    local seen = {}
    local function add_candidate(level)
        if type(level) ~= "string" or seen[level] then return end
        seen[level] = true
        add_construction(jobs, job, slot, level, catalog)
    end
    for candidate = 0, count - 1 do
        local entry = possible .. ".At(" .. candidate .. ")"
        if not job.current then entry = entry .. ".LevelsList.FirstContext" end
        add_candidate(query(job.region_cqi, entry .. ".Key"))
    end

    if job.current then
        local chains = slot .. ".PossibleUpgradeChainList"
        local chain_count = query(job.region_cqi, chains .. ".Size"); if not integer(chain_count) then chain_count=0 end
        for chain = 0, chain_count - 1 do
            local levels = chains .. ".At(" .. chain .. ").LevelsList"
            local level_count = query(job.region_cqi, levels .. ".Size"); if not integer(level_count) then level_count=0 end
            for level = 0, level_count - 1 do
                add_candidate(query(job.region_cqi, levels .. ".At(" .. level .. ").Key"))
            end
        end
    end

    if job.current and catalog[job.current] and not catalog[job.current].protected then
        job.level = job.current
        job.kind = "remove"
        if can_remove(job, slot) then
            job.gold, job.turns, job.affordable, job.resources = 0, 0, true, {}
            job.refund_gold = query(job.region_cqi, slot .. ".BuildingContext.DismantleRefundAmount")
            jobs[#jobs + 1] = job
        end
    end
end

local function settlement_name(region)
    local key="regions_onscreen_"..region:name()
    local ok,name=pcall(common.get_localised_string,key)
    if ok and type(name)=="string" and name~="" and name~=key and name~=region:name() then return name end
    return "Подземный город"
end

function native.scan_manager(manager)
    local jobs={}
    local player=undercity.player()
    if not player or not undercity.is_city(manager,player:name()) then return jobs end
    local region,set=manager:region(),manager:slot_set_key()
    local site={region=region:name(),region_cqi=region:cqi(),name=settlement_name(region),province=region:province_name(),
        gdp=safe("gdp",region),targets=#undercity.targets(region,player:name()),slots={},pending={},spread_pending=false}
    local slots=manager:slots()
    for i=0,slots:num_items()-1 do
        local model_slot=slots:item_at(i)
        if model_slot:template_key()==undercity.sets[set] then
            local job={region_cqi=region:cqi(),slot_set=set,slot_index=i}
            local slot=slot_expression(job)
            if site.discovery==nil then
                local value=query(region:cqi(),slot..".SkavenDiscoverabilityFactorialList(PlayersFaction).Sum(IntValue)")
                local threshold=query(region:cqi(),slot..".SkavenDiscoverabilityThreshold")
                local discovered=query(region:cqi(),"(slot = "..slot..") => { slot.ForeignSlotDiscoveredByFaction(slot.SettlementContext.FactionContext) }")
                site.discovery=number(value) and value or nil
                site.threshold=number(threshold) and threshold or nil
                if type(discovered)=="boolean" then site.discovered=discovered end
            end
            local actions={}
            scan_slot(actions,region,set,model_slot,i,catalog.builds,site)
            if not region:is_abandoned() and model_slot:active() then
                for _,job in ipairs(actions)do jobs[#jobs+1]=job end
            end
        end
    end
    return jobs,site
end

function native.scan(faction)
    local jobs,sites={},{}
    local player=undercity.player()
    if not player or not faction or faction:is_null_interface() or faction:name()~=player:name() then return jobs,sites end
    local managers=faction:foreign_slot_managers()
    for i=0,managers:num_items()-1 do
        local rows,site=native.scan_manager(managers:item_at(i))
        if site then sites[site.region]=site end
        for _,job in ipairs(rows) do jobs[#jobs+1]=job end
    end
    return jobs,sites
end

local function resolve(job)
    local player=undercity.player()
    if not player or not undercity.sets[job.slot_set] or not integer(job.slot_index) then return end
    local faction_key=player:name()
    local region = cm:get_region(job.region)
    if not region or region:is_null_interface() or region:is_abandoned() or region:cqi() ~= job.region_cqi
        or region:owning_faction():name()~=job.owner then return end

    local managers = region:foreign_slot_managers()
    for i = 0, managers:num_items() - 1 do
        local manager = managers:item_at(i)
        if manager:slot_set_key() == job.slot_set and undercity.is_city(manager,faction_key) then
            local slots = manager:slots()
            if job.slot_index < slots:num_items() then
                local slot = slots:item_at(job.slot_index)
                if slot:cqi() == job.slot and slot:template_key() == undercity.sets[job.slot_set] and slot:active() then
                    return slot_expression(job)
                end
            end
        end
    end
end

local function same_resource_cost(latest, shown)
    for key, amount in pairs(latest) do
        if amount ~= (shown[key] or 0) then return false end
    end
    for key, amount in pairs(shown) do
        if amount ~= (latest[key] or 0) then return false end
    end
    return true
end

function native.validate(job)
    local slot = resolve(job)
    if not slot or not slot_ready(job, slot) then return false,"slot_changed" end
    local current,known=current_building(job,slot)
    local damaged=false
    if current~=nil then damaged=query(job.region_cqi,slot..".BuildingContext.IsDamaged") end
    if not known or current~=job.current or type(damaged)~="boolean" or damaged~=job.damaged then
        return false, "slot_changed"
    end

    if job.kind == "remove" then
        if not catalog.builds[job.current] or catalog.builds[job.current].protected or not can_remove(job, slot) then return false, "unavailable" end
        return slot
    end

    local expected_kind = job.current and "upgrade" or "build"
    if not catalog.builds[job.level] or job.kind ~= expected_kind or not can_construct(job, slot) then return false, "unavailable" end
    local gold, turns, affordable, resources = construction_quote(job, slot)
    if gold==nil then return false,"quote_unavailable" end
    if not affordable then return false, "unaffordable" end
    if gold ~= job.gold or turns ~= job.turns
        or not same_resource_cost(resources, job.resources or {}) then return false, "quote_changed" end

    return slot
end

function native.issue(job)
    local slot, reason = native.validate(job)
    if not slot then return false, reason end
    local command = job.kind == "remove" and ".Dismantle" or (".Construct(" .. level_expression(slot, job) .. ")")
    local ok,result=pcall(common.call_context_command,"CcoCampaignSettlement", job.region_cqi, slot .. command)
    if not ok or result==false then return false,"command_failed" end
    return true
end

function native.queued(job)
    local slot = resolve(job)
    if not slot then return false end
    if job.kind == "remove" then
        return query(job.region_cqi, slot .. ".IsDismantling") == true
    end
    return query(job.region_cqi, "(slot = " .. slot .. ") => { IsContextValid(slot.ConstructionItemContext)"
        .. " && !slot.IsDismantling && slot.ConstructionItemContext.BuildingLevelRecordContext.Key == "
        .. string.format("%q", job.level) .. " }") == true
end

-- Stock scripts debug_economy_logging.lua and wh3_narrative_query_templates.lua
-- read faction:net_income(). Do not infer the balance from treasury or this mod's jobs.
function native.balances(faction)
    local b={gold=safe("treasury",faction),gold_net=safe("net_income",faction),resources={},warp_available=false}
    if not number(b.gold) then b.gold=nil end
    if not number(b.gold_net) then b.gold_net=nil end
    local cqi=safe("command_queue_index",faction)
    if not cqi then return b end
    local function read(expression)
        local ok,value=pcall(common.get_context_value,"CcoCampaignFaction",cqi,expression)
        if ok then return value end
    end
    local count=read("PooledResourceList.Size")
    if integer(count) then
        for i=0,count-1 do
            local entry="PooledResourceList.At("..i..")"
            local key,amount=read(entry..".Key"),read(entry..".Total")
            if type(key)=="string" and number(amount) then b.resources[key]=amount end
        end
    end
    local food="PooledResourceContext("..string.format("%q",catalog.food_resource)..")"
    local net=read(food..".FactorTotal")
    if not number(net) then net=read(food..".PositiveFactorList.Sum(IntValue) + "..food..".NegativeFactorList.Sum(IntValue)") end
    b.food_net=number(net) and net or nil
    b.warp_available=read("IsContextValid(PooledResourceContext("..string.format("%q",catalog.warp_resource).."))")==true
    -- Some campaign builds do not expose PooledResourceList through CCO.
    -- The script interface used by the stock campaign manager remains authoritative.
    resource_keys[catalog.food_resource],resource_keys[catalog.warp_resource]=true,true
    local manager=safe("pooled_resource_manager",faction)
    if manager and safe("is_null_interface",manager)==false then
        for key in pairs(resource_keys) do
            local ok,resource=pcall(function() return manager:resource(key) end)
            if ok and resource and safe("is_null_interface",resource)==false then
                local amount=safe("value",resource)
                if number(amount) and b.resources[key]==nil then b.resources[key]=amount end
                if key==catalog.warp_resource then b.warp_available=true end
            end
        end
    end
    return b
end

return native
