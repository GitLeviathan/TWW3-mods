local M={cost=5,turns=2}
local resource="wardens_supply"
local factor="codex_epr_interception"
local function valid(value) return value and not value:is_null_interface() end
local function alive(faction) return valid(faction) and not faction:is_dead() and not faction:is_quest_battle_faction() end

function M.new(cm,core,collection,state,catalog,definitions,adapter,controller,changed)
    local self={}
    local faction=adapter.faction
    local model=cm:model()
    local supported=model:campaign_name_key()=="wh3_main_combi"
    local live,pool_cache={},{}
    local refresh_queued=false
    local function warden() return cm:get_faction(faction) end
    local function is_warden(ctx) return ctx:faction():name()==faction end
    local function notify(message)
        if message then controller.status=message end
        changed()
    end
    local function key_of(details)
        if valid(details) and details:is_unique() and details:character_type("general") then
            return adapter.canonical(details:character_subtype_key())
        end
    end
    local function refresh_live()
        live,pool_cache={},{}
        local factions=model:world():faction_list()
        for i=0,factions:num_items()-1 do
            local owner=factions:item_at(i)
            if alive(owner) then
                local characters=owner:character_list()
                for j=0,characters:num_items()-1 do
                    local c=characters:item_at(j)
                    local key=valid(c) and key_of(c:character_details())
                    if key and definitions[key] then live[key]=true end
                end
            end
        end
    end
    local function held_by_living_faction(member,key)
        local details=valid(member) and member:character_details()
        return key_of(details)==key and alive(details:faction())
    end
    local function in_recruitment_pool(key)
        if pool_cache[key]~=nil then return pool_cache[key] end
        if type(cco)~="function" then return false end
        local queries={}
        for _,subtype in ipairs(definitions[key].subtypes or {key}) do
            queries[#queries+1]='CharacterRecruitmentPoolEntriesForAgentSubtype(FindContext("CcoAgentSubtypeRecord","'
                ..subtype..'")).Count(CanRecruitCharacter)'
        end
        local factions=model:world():faction_list()
        for i=0,factions:num_items()-1 do
            local owner=factions:item_at(i)
            if alive(owner) then
                local view=cco("CcoCampaignFaction",owner:name())
                for _,query in ipairs(queries) do
                    local ok,count=pcall(function()return view and view:Call(query)end)
                    if ok and type(count)=="number" and count>0 then
                        pool_cache[key]=true
                        return true
                    end
                    if not ok then break end
                end
            end
        end
        pool_cache[key]=false
        return false
    end
    local function unavailable(key)
        local definition=definitions[key]
        if not supported or not definition or not catalog[key] then return "unsupported" end
        local home=cm:get_faction(definition.faction)
        if not valid(home) or alive(home) or live[key] then return "alive" end
        if held_by_living_faction(model:lookup_family_member_by_startpos_id(definition.startpos),key)
            or held_by_living_faction(home:original_faction_leader_family_member(),key) then return "alive" end
        local fm=state.search_pool[key]
        if (fm and held_by_living_faction(cm:get_family_member_by_cqi(fm),key))
            or in_recruitment_pool(key) then return "alive" end
    end
    local function supplies()
        local stock=warden():pooled_resource_manager():resource(resource)
        return valid(stock) and stock:value() or 0
    end
    function self.can_search(key)
        return not collection.collected(state,key) and not state.pending[key] and not unavailable(key)
    end
    function self.status(key)
        if state.search and state.search.key==key then
            return state.search.phase,math.max(0,state.search.due-cm:turn_number())
        end
        if not self.can_search(key) then return end
        if state.search then return "busy" end
        if collection.occupied(state)>=state.chambers then return "full" end
        if supplies()<M.cost then return "supplies" end
        return "available"
    end
    local function active_mission(key)
        local missions=warden():active_missions()
        for i=0,missions:num_items()-1 do
            if missions:item_at(i):mission_record_key()==key then return true end
        end
        return false
    end
    local function cancel_mission(key)
        if key and active_mission(key) then cm:set_active_mission_status_for_faction(faction,key,"CANCELLED") end
    end
    local function cancel(message)
        local search=state.search
        if not search then return end
        local definition=definitions[search.key]
        state.search=nil
        if definition then cancel_mission(definition.mission) end
        cm:faction_add_pooled_resource(faction,resource,factor,M.cost)
        notify(message)
    end
    local function target_available()
        local search=state.search
        return search and self.can_search(search.key) and not controller.native_prisoners()[search.key]
    end
    function self.start(key)
        if not warden():is_factions_turn() then return false end
        refresh_live()
        if self.status(key)~="available" or controller.native_prisoners()[key] then return false end
        local search={key=key,due=cm:turn_number()+M.turns,phase="tracking"}
        state.search=search
        local ok,result=pcall(function()
            return cm:faction_add_pooled_resource(faction,resource,factor,-M.cost)
        end)
        if not ok or result==false then
            state.search=nil
            notify("Не удалось списать припасы за розыск.")
            return false
        end
        notify("Розыск начат. Камера зарезервирована.")
        return true
    end
    function self.update()
        if not supported then return end
        refresh_live()
        local search=state.search
        if not search then return end
        if not target_available() then
            cancel("Розыск закрыт. Камера освобождена, припасы возвращены.")
            return
        end
        if not warden():is_factions_turn() or cm:turn_number()<search.due then return end
        local key=definitions[search.key].mission
        if not active_mission(key) and cm:trigger_mission(faction,key,true)==false then
            cancel("Задание «Перехват» не открывается. Припасы возвращены.")
            return
        end
        if search.phase~="ready" then
            search.phase="ready"
            notify("Перехват доступен в журнале заданий.")
        end
    end
    local function won()
        local search=state.search
        if not search or search.phase~="ready" then return end
        refresh_live()
        if not target_available() then
            cancel("Лорд вернулся в кампанию. Припасы возвращены.")
            return
        end
        local row,definition=catalog[search.key],definitions[search.key]
        if collection.commit_interception(state,{
            key=search.key,race=row.race,name=row.name,name_key=row.name_key,
            unit=row.unit,portrait=row.portrait,faction=definition.faction,startpos=definition.startpos,
            turn=cm:turn_number(),
        }) then
            controller.reconcile()
            notify("Лорд перехвачен и заключён в постоянную камеру.")
        end
    end
    local function retry()
        local search=state.search
        if not search or search.phase~="ready" then return end
        search.phase,search.due="retry",cm:turn_number()+1
        cancel_mission(definitions[search.key].mission)
        notify("Перехват можно повторить на следующем ходу.")
    end
    local function matching_mission(ctx)
        local search=state.search
        return search and search.phase=="ready" and is_warden(ctx)
            and ctx:mission():mission_record_key()==definitions[search.key].mission
    end
    local function queue_update()
        if refresh_queued then return end
        refresh_queued=true
        cm:callback(function()
            refresh_queued=false
            self.update()
        end,0.2)
    end
    function self.install()
        if not supported then return end
        core:add_listener("codex_epr_search_turn","FactionTurnStart",is_warden,queue_update,true)
        core:add_listener("codex_epr_search_victory","MissionSucceeded",matching_mission,won,true)
        core:add_listener("codex_epr_search_failure","MissionFailed",matching_mission,retry,true)
        core:add_listener("codex_epr_interception_battle","BattleCompleted",function()
            local search=state.search
            local pb=model:pending_battle()
            return search and search.phase=="ready" and valid(pb)
                and pb:quest_mission_key()==definitions[search.key].mission
                and cm:pending_battle_cache_faction_is_attacker(faction)
        end,function()
            local search,pb=state.search,model:pending_battle()
            if not pb:has_been_fought() and not pb:ended_with_withdraw() then return end
            local victory=pb:has_been_fought() and pb:attacker_won() and not pb:ended_with_withdraw()
            -- Let the native mission report its result first, then recover if
            -- the engine has left the mission active, e.g. after a defeat.
            cm:callback(function()
                if state.search~=search or search.phase~="ready" then return end
                if victory then
                    cm:set_active_mission_status_for_faction(faction,definitions[search.key].mission,"SUCCEEDED")
                    won()
                else retry() end
            end,0.2)
        end,true)
        core:add_listener("codex_epr_search_pool","ScriptEventNewCharacterEnteredRecruitmentPool",function(ctx)
            local key=key_of(ctx:character_details())
            return key and definitions[key]~=nil
        end,function(ctx)
            local details=ctx:character_details()
            local key,member=key_of(details),details:family_member()
            if valid(member) and alive(details:faction()) then
                local cqi=member:command_queue_index()
                if state.search_pool[key]~=cqi then state.search_pool[key]=cqi;notify() end
            end
            queue_update()
        end,true)
        for _,event in ipairs({"FactionDeath","FactionAwokenFromDeath","FactionJoinsConfederation","ImprisonmentEvent"}) do
            core:add_listener("codex_epr_search_"..event,event,true,queue_update,true)
        end
        for _,event in ipairs({"CharacterCreated","CharacterFactionChangeEvent"}) do
            core:add_listener("codex_epr_search_"..event,event,function(ctx)
                local character=ctx:character()
                local key=valid(character) and key_of(character:character_details())
                return key and definitions[key]~=nil
            end,queue_update,true)
        end
        queue_update()
    end
    return self
end

return M
