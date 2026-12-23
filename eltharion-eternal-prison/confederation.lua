local M={}
local high_elves="wh2_main_sc_hef_high_elves"
local function valid(value) return value and not value:is_null_interface() end

function M.install(cm,core,collection,state,catalog,definitions,adapter,report)
    local yvresse=adapter.faction
    local model=cm:model()
    local history_query='WasConfederatedByFaction(FindContext("CcoCampaignFaction","'..yvresse..'"))'
    local function collect(joined)
        local owner=cm:get_faction(yvresse)
        if not valid(owner) then return end
        local joined_cache={}
        local function was_confederated(key)
            if not key or key==yvresse then return false end
            if key==joined then return true end
            if joined_cache[key]==nil then
                local ok,result=pcall(function()
                    if type(cco)~="function" then return false end
                    local view=cco("CcoCampaignFaction",key)
                    return view and view:Call(history_query)
                end)
                joined_cache[key]=ok and result==true
            end
            return joined_cache[key]
        end
        local count=0
        local function consider(member)
            if not valid(member) then return end
            local details=member:character_details()
            if not valid(details) or not details:character_type("general") or not details:is_unique() then return end
            local key=adapter.canonical(details:character_subtype_key())
            local definition=catalog[key]
            if not definition or definition.race~=high_elves or collection.collected(state,key) then return end
            local current=details:faction()
            if not valid(current) or current:name()~=yvresse then return end
            local previous=member:previous_faction()
            local home=definitions[key]
            local origin=valid(previous) and previous:name()
            if not was_confederated(origin) then
                origin=home and home.faction
                if not was_confederated(origin) then return end
            end
            if collection.add_confederated(state,{
                key=key,race=definition.race,name=definition.name,name_key=definition.name_key,
                portrait=definition.portrait,unit=definition.unit,faction=origin,
                startpos=details:start_pos_key(),fm=member:command_queue_index(),turn=cm:turn_number(),
            }) then count=count+1 end
        end
        local characters=owner:character_list()
        for i=0,characters:num_items()-1 do
            local character=characters:item_at(i)
            if valid(character) then consider(character:family_member()) end
        end
        -- Reassigned characters may be wounded or in the recruitment pool.
        for key,definition in pairs(catalog)do
            local home=definitions[key]
            if home and definition.race==high_elves and not collection.collected(state,key) then
                consider(model:lookup_family_member_by_startpos_id(home.startpos))
            end
        end
        if count>0 then report(count) end
    end
    core:add_listener("codex_ep_confederation","FactionJoinsConfederation",function(ctx)
        return ctx:confederation():name()==yvresse
    end,function(ctx)
        local joined=ctx:faction():name()
        cm:callback(function()collect(joined)end,0.2)
    end,true)
    if type(cco)=="function" then cm:callback(collect,0.2) end
end

return M
