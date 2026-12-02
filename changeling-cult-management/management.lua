local management = {}

local function before(a, b)
    if (a.group == "books" or a.group == "supplies") and a.gain ~= b.gain then return a.gain > b.gain end
    if a.group == "spread" then
        if a.new_spread ~= b.new_spread then return a.new_spread end
        if a.site.targets ~= b.site.targets then return a.site.targets > b.site.targets end
        if a.gain ~= b.gain then return a.gain > b.gain end
    end
    if (a.group == "gold" or a.group == "conversion") and a.payback ~= b.payback then return a.payback < b.payback end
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
    if entry.group == "spread" then present = not entry.new_spread end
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
end

function management.rank(jobs, sites, buildings, filters, reverse)
    filters = filters or {}
    local result = {gold={}, books={}, supplies={}, spread={}, remove={}, conversion={}}
    local best = {gold={}, books={}, supplies={}, spread={}}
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
            if job.kind == "remove" then
                if level.group == "spread" and site.targets == 0 then
                    entry.group = "remove"
                    if matches(entry, level, current, filters.remove) then result.remove[#result.remove + 1] = entry end
                end
            elseif not (current.tier and level.tier and level.tier < current.tier) then
                local conversion = job.kind == "upgrade" and current.group == "gold" and level.group == "gold"
                    and current.branch == "symbiotic" and level.branch == "parasitic" and level.tier >= current.tier
                if level.group == "gold" and (level.share or level.flat_gold) then
                    local old_income, new_income = management.income(site, current, level)
                    entry.gain = math.floor(new_income - old_income + .5)
                    if conversion then
                        entry.group = "conversion"
                        entry.income_before, entry.income_after = old_income, new_income
                        entry.gain = new_income - old_income
                    end
                    if entry.gain > 0 then entry.payback = entry.gold / entry.gain end
                elseif level.group == "books" then
                    entry.books_gain = (level.books or 0) - (current.books or 0)
                    entry.supplies_gain = (level.supplies_output or 0) - (current.supplies_output or 0)
                    entry.gain = entry.books_gain
                    if entry.supplies_gain > 0 then
                        local supply = {}
                        for k, v in pairs(entry) do supply[k] = v end
                        supply.group, supply.gain = "supplies", entry.supplies_gain
                        if matches(supply, level, current, filters.supplies or filters.books) then
                            local other = best.supplies[job.region]
                            if not other or before(supply, other) then best.supplies[job.region] = supply end
                        end
                    end
                elseif level.group == "spread" and site.targets > 0
                    and (not has_spread[job.region] or current.group == "spread") then
                    entry.new_spread = not has_spread[job.region]
                    entry.gain = level.spread - (current.spread or 0)
                end
                if entry.gain and entry.gain > 0 and matches(entry, level, current, filters[entry.group]) then
                    if entry.group == "conversion" then
                        result.conversion[#result.conversion + 1] = entry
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

function management.preset(jobs, buildings, region, levels)
    local groups, choices = {}, {}
    for i, level in ipairs(levels) do
        local building = buildings[level]
        if not building or groups[building.group] then return nil end
        groups[building.group], choices[i] = true, {}
        for _, job in ipairs(jobs) do
            if job.region == region and job.kind == "build" and job.level == level then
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
