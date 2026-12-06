-- Controlled UI labels only. Model/player prose must never pass through this resolver.
local labels={}
function labels.new(deps)
    local world,ruler=deps.world or {},deps.ruler or {}
    local function ru() return deps.language and deps.language()=='ru' end
    local function usable(value,key)
        if type(value)~='string' or value=='' or value==key then return end
        local cyrillic=false
        for i=1,#value do
            local b=string.byte(value,i)
            if b==95 then return end
            local next_byte=string.byte(value,i+1)
            if (b==208 or b==209) and next_byte and next_byte>=128 and next_byte<=191 then cyrillic=true end
        end
        -- Cached TalkHammer profiles can retain English names in a Russian campaign.
        if ru() and not cyrillic then return end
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
    local function short_name(key)
        local full=read(world.leader_name,key)
        if not full then return faction(key) or (ru() and 'Правитель' or 'Ruler') end
        for _,prefix in ipairs({'Верховная царица ','Высшая королева ','Ведьма ','Королева ','Царица ',
            'Верховный король ','Король ','High Queen ','Crone ','Queen ','King '}) do
            local same=#full>=#prefix
            for i=1,#prefix do if string.byte(full,i)~=string.byte(prefix,i) then same=false;break end end
            if same then
                local rest={};for i=#prefix+1,#full do rest[#rest+1]=string.char(string.byte(full,i)) end
                full=table.concat(rest);break
            end
        end
        local word={}
        for i=1,#full do
            local b=string.byte(full,i)
            if b==32 then break end
            word[#word+1]=string.char(b)
        end
        return #word>0 and table.concat(word) or full
    end
    return {
        short_name=short_name,
        name=function(key) return read(world.leader_name,key) or faction(key) or read(ruler.label_for,key)
            or (ru() and 'Неизвестный правитель' or 'Unknown ruler') end,
        region=function(key) return read(deps.localise,'regions_onscreen_'..tostring(key))
            or (ru() and 'Неизвестное поселение' or 'Unknown settlement') end,
        faction=function(key) return faction(key) or (ru() and 'Неизвестная фракция' or 'Unknown faction') end,
    }
end
return labels
