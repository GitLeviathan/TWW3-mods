local M = {}
local self_key = "wh2_dlc15_hef_eltharion"

local function integer(value, minimum)
    -- Warhammer III's Lua omits math.huge. Subtraction rejects infinities and NaN.
    return type(value)=="number" and value-value==0
        and value==math.floor(value) and value>=minimum
end

local function copy_record(record, key)
    if type(record)~="table" or type(key)~="string" or key=="" or key==self_key
        or type(record.race)~="string" or record.race=="" then return nil end
    local result={key=key, race=record.race}
    for _,field in ipairs({"name","name_key","category","faction","startpos","portrait","unit"}) do
        if type(record[field])=="string" then result[field]=record[field] end
    end
    for _,field in ipairs({"fm","cqi","turn","wound_turn"}) do
        if integer(record[field],0) then result[field]=record[field] end
    end
    for _,field in ipairs({"action_seen","secured"})do
        if type(record[field])=="boolean"then result[field]=record[field]end
    end
    return result
end

local function size(values)
    local count=0
    for _ in pairs(values) do count=count+1 end
    return count
end

function M.count(state) return size(state.prisoners) end
function M.occupied(state) return M.count(state)+size(state.pending)+(state.search and 1 or 0) end

function M.new(saved)
    if type(saved)=="table" and type(saved.version)=="number" and saved.version>1 then
        return nil,"unsupported_version"
    end
    local state={version=1,chambers=1,prisoners={},pending={},catalog={},reward_victories={},reward_winds={},search_pool={}}
    if type(saved)~="table" then return state end
    if integer(saved.chambers,1) then state.chambers=saved.chambers end
    if integer(saved.reward_influence_turn,0) then state.reward_influence_turn=saved.reward_influence_turn end
    for cqi,queued in pairs(type(saved.reward_victories)=="table" and saved.reward_victories or {})do
        if integer(cqi,1) and queued==true then state.reward_victories[cqi]=true end
    end
    for cqi,value in pairs(type(saved.reward_winds)=="table" and saved.reward_winds or {})do
        if integer(cqi,1) and integer(value,1) then state.reward_winds[cqi]=value end
    end
    for _,group in ipairs({"prisoners","pending","catalog"}) do
        if type(saved[group])=="table" then
            for key,record in pairs(saved[group]) do
                local clean=copy_record(record,key)
                if clean and not (group=="pending" and state.prisoners[key]) then state[group][key]=clean end
            end
        end
    end
    for key,cqi in pairs(type(saved.search_pool)=="table" and saved.search_pool or {})do
        if state.catalog[key] and integer(cqi,1) then state.search_pool[key]=cqi end
    end
    local search=saved.search
    if type(search)=="table" and state.catalog[search.key] and not state.prisoners[search.key]
        and not state.pending[search.key] and integer(search.due,0)
        and (search.phase=="tracking" or search.phase=="ready" or search.phase=="retry") then
        state.search={key=search.key,due=search.due,phase=search.phase}
    end
    state.chambers=math.max(state.chambers,M.occupied(state))
    return state
end

function M.next_price(state) return 500*state.chambers end

function M.buy(state,treasury,debit)
    local price=M.next_price(state)
    if type(treasury)~="number" or treasury<price then return false,"funds" end
    local ok,paid=pcall(debit,price)
    if not ok or paid~=true then return false,"debit" end
    state.chambers=state.chambers+1
    return true,price
end

function M.reserve(state,record)
    local clean=copy_record(record,type(record)=="table" and record.key or nil)
    if not clean then return false,"invalid" end
    if state.prisoners[clean.key] or state.pending[clean.key] or state.search and state.search.key==clean.key then
        return false,"duplicate"
    end
    if M.occupied(state)>=state.chambers then return false,"full" end
    state.pending[clean.key]=clean
    return true
end

function M.commit(state,key)
    if not state.pending[key] or state.prisoners[key] then return false end
    state.prisoners[key],state.pending[key]=state.pending[key],nil
    return true
end

function M.abort(state,key) state.pending[key]=nil end

function M.commit_interception(state,record)
    if not state.search or state.search.phase~="ready" or state.search.key~=record.key
        or state.prisoners[record.key] or state.pending[record.key] then return false end
    local clean=copy_record(record,record.key)
    if not clean then return false end
    state.prisoners[clean.key],state.search=clean,nil
    return true
end

function M.progress(state,catalog,race)
    local captured,total=0,0
    for key,record in pairs(catalog) do
        if key~=self_key and record.race==race then
            total=total+1
            if state.prisoners[key] then captured=captured+1 end
        end
    end
    return captured,total,total>0 and captured==total
end

function M.interpolate(k,total,first,last)
    if total<=0 or k<=0 then return 0 end
    if total==1 then return last end
    k=math.min(k,total)
    return first+(last-first)*(k-1)/(total-1)
end

function M.bonus_value(definition,index,count,total)
    if definition.per_lord then return count*definition.starts[index] end
    return M.interpolate(count,total,definition.starts[index],definition.ends[index])
end

return M
