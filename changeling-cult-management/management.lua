local management = {}

function management.missing_economy(sites)
    local result={}
    for region,site in pairs(sites) do
        if not site.has_income or not site.has_books then
            result[#result+1]={region=region,site=site,missing_gold=not site.has_income,missing_books=not site.has_books}
        end
    end
    table.sort(result,function(a,b)
        if a.site.name~=b.site.name then return a.site.name<b.site.name end
        return a.region<b.region
    end)
    return result
end

local function before(a, b)
    if a.group == "books" or a.group == "supplies" then
        if a.gain ~= b.gain then return a.gain > b.gain end
        if (a.supplies_gain or 0) ~= (b.supplies_gain or 0) then return (a.supplies_gain or 0) > (b.supplies_gain or 0) end
    end
    if a.group == "spread" or a.group == "spread_parasitic" then
        if a.new_spread ~= b.new_spread then return a.new_spread end
        if a.site.targets ~= b.site.targets then return a.site.targets > b.site.targets end
        if a.gain ~= b.gain then return a.gain > b.gain end
    end
    if (a.group == "gold" or a.group == "gold_parasitic") and a.payback ~= b.payback then return a.payback < b.payback end
    if a.gold ~= b.gold then return a.gold < b.gold end
    if a.supplies ~= b.supplies then return a.supplies < b.supplies end
    if a.site.name ~= b.site.name then return a.site.name < b.site.name end
    if a.slot ~= b.slot then return a.slot < b.slot end
    return a.level < b.level
end

function management.income(site, current, level)
    local new_gdp = site.gdp * (1 + (level.host_bonus or 0)) / (1 + (current.host_bonus or 0))
    return site.gdp * (current.share or 0) + (current.flat_gold or 0),
        new_gdp * (level.share or 0) + (level.flat_gold or 0)
end

local function matches(entry, level, current, filter)
    if not filter then return true end
    local present = entry.current ~= nil
    if entry.group == "spread" or entry.group == "spread_parasitic" then present = not entry.new_spread end
    return (filter.present == nil or filter.present == present)
        and (not filter.current_tier or current.tier == filter.current_tier)
        and (not filter.tier or level.tier == filter.tier)
        and (not filter.targets or entry.site.targets >= filter.targets)
        and (not filter.gain or entry.gain >= filter.gain)
        and (not filter.books_gain or (entry.books_gain or 0) >= filter.books_gain)
        and (not filter.supplies_gain or (entry.supplies_gain or 0) >= filter.supplies_gain)
        and (not filter.payback or entry.payback <= filter.payback)
        and (not filter.gold or entry.gold <= filter.gold)
        and (not filter.supplies or entry.supplies <= filter.supplies)
        and (not filter.turns or entry.turns <= filter.turns)
        and (not filter.category or level.category==filter.category)
end

function management.rank(jobs, sites, buildings, filters, reverse, change_type)
    filters = filters or {}
    local result = {gold={}, gold_parasitic={}, books={}, supplies={}, spread={}, spread_parasitic={}, remove={}, other={}}
    local best = {gold={}, gold_parasitic={}, books={}, supplies={}, spread={}, spread_parasitic={}}
    local has_spread = {}
    for key, site in pairs(sites) do has_spread[key] = site.has_spread end
    for _, job in ipairs(jobs) do
        local current = buildings[job.current]
        if current and current.group == "spread" then has_spread[job.region] = true end
    end
    for _, job in ipairs(jobs) do
        local level, site = buildings[job.level], sites[job.region]
        if level and site then
            local entry = {}
            for field, value in pairs(job) do entry[field] = value end
            local current = buildings[job.current] or {}
            entry.group, entry.site = level.group, site
            local cross = current.branch and level.branch and current.branch ~= level.branch
            if level.other then
                if job.kind=="upgrade" and current.other and current.group==level.group
                    and (change_type and cross and level.tier>=current.tier
                        or not change_type and not cross and level.tier>current.tier) then
                    entry.group,entry.changing_type="other",not not change_type
                    if matches(entry,level,current,filters.other) then result.other[#result.other+1]=entry end
                end
            elseif job.kind == "remove" and not change_type then
                if level.group == "spread" and site.targets == 0 then
                    entry.group = "remove"
                    if matches(entry, level, current, filters.remove) then result.remove[#result.remove + 1] = entry end
                end
            elseif job.kind == "upgrade" and current.group
                and (not (current.tier and level.tier) or change_type and level.tier>=current.tier
                    or not change_type and level.tier>current.tier)
                and (not current.group or current.group == level.group)
                and ((change_type and cross and job.kind == "upgrade" and current.group == level.group)
                    or (not change_type and not cross)) then
                entry.changing_type = not not change_type
                local branch = change_type and current.branch or level.branch
                if branch == "parasitic" then
                    entry.group = ({gold="gold_parasitic",books="supplies",spread="spread_parasitic"})[level.group] or level.group
                end
                if level.group == "gold" and (level.share or level.flat_gold) then
                    local old_income, new_income = management.income(site, current, level)
                    entry.gain = change_type and new_income - old_income or math.floor(new_income - old_income + .5)
                    entry.income_before, entry.income_after = old_income, new_income
                    entry.payback = entry.gain > 0 and entry.gold / entry.gain or (1/0)
                elseif level.group == "books" then
                    entry.books_gain = (level.books or 0) - (current.books or 0)
                    entry.supplies_gain = (level.supplies_output or 0) - (current.supplies_output or 0)
                    entry.gain = entry.books_gain
                elseif level.group == "spread" and (change_type or site.targets > 0 and not site.spread_pending
                    and (not has_spread[job.region] or current.group == "spread")) then
                    entry.new_spread = not has_spread[job.region]
                    entry.gain = level.spread - (current.spread or 0)
                end
                local improves = entry.gain and entry.gain > 0
                if level.group=="gold" and entry.gain==0 then improves=true end
                if entry.books_gain then improves = entry.books_gain > 0 or entry.supplies_gain > 0 end
                local filter = filters[level.group]
                if (improves or change_type and entry.gain ~= nil) and matches(entry, level, current, filter) then
                    if change_type then
                        result[entry.group][#result[entry.group] + 1] = entry
                    else
                        local group = best[entry.group]
                        local other = group[job.region]
                        if not other or before(entry, other) then group[job.region] = entry end
                    end
                end
            end
        end
    end
    for group, entries in pairs(best) do
        for _, entry in pairs(entries) do result[group][#result[group] + 1] = entry end
    end
    for group, entries in pairs(result) do
        table.sort(entries, reverse and reverse[group] and function(a, b) return before(b, a) end or before)
    end
    return result
end

function management.preset_positions(levels,buildings)
    local positions={}
    for index,key in ipairs(levels) do
        local building=buildings[key]
        if building then positions[building.group]=index-1 end
    end
    return positions
end

function management.preset(jobs, buildings, region, levels, positions)
    local groups, choices = {}, {}
    for i, level in ipairs(levels) do
        local building = buildings[level]
        if not building or groups[building.group] then return nil end
        groups[building.group], choices[i] = true, {}
        for _, job in ipairs(jobs) do
            if job.region == region and job.kind == "build" and job.level == level
                and (not positions or positions[building.group]==nil or job.slot_index==positions[building.group]) then
                choices[i][#choices[i] + 1] = job
            end
        end
    end
    local used, plan = {}, {}
    local function assign(i)
        if i > #choices then return true end
        for _, job in ipairs(choices[i]) do
            if not used[job.slot] then
                used[job.slot], plan[i] = true, job
                if assign(i + 1) then return true end
                used[job.slot], plan[i] = nil, nil
            end
        end
        return false
    end
    if #choices > 0 and assign(1) then return plan end
end

function management.same(a, b)
    return a.region == b.region and a.slot == b.slot and a.level == b.level and a.current == b.current
        and a.kind == b.kind and a.gold == b.gold and a.supplies == b.supplies
end

function management.total(jobs)
    local gold, supplies = 0, 0
    for _, job in ipairs(jobs) do
        gold, supplies = gold + job.gold, supplies + job.supplies
    end
    return gold, supplies
end

return management
