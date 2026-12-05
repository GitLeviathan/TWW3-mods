-- Controlled UI labels only. Model/player prose must never pass through this resolver.
local labels={}
function labels.new(deps)
    local world,ruler=deps.world or {},deps.ruler or {}
    local function ru() return deps.language and deps.language()=='ru' end
    local function usable(value,key)
        if type(value)~='string' or value=='' or value==key or value:find('_',1,true) then return end
        -- Cached TalkHammer profiles can retain English names in a Russian campaign.
        if ru() and not value:find('[\208\209][\128-\191]') then return end
        return value
    end
    local function read(fn,key)
        if type(fn)~='function' then return end
        local ok,value=pcall(fn,key)
        if ok then return usable(value,key) end
    end
    local function faction(key)
        return read(deps.localise,'factions_screen_name_'..tostring(key)) or read(world.name_of,key)
    end
    return {
        name=function(key) return read(world.leader_name,key) or faction(key) or read(ruler.label_for,key)
            or (ru() and 'Неизвестный правитель' or 'Unknown ruler') end,
        region=function(key) return read(deps.localise,'regions_onscreen_'..tostring(key))
            or (ru() and 'Неизвестное поселение' or 'Unknown settlement') end,
        faction=function(key) return faction(key) or (ru() and 'Неизвестная фракция' or 'Unknown faction') end,
    }
end
return labels
