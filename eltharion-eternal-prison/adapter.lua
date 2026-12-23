-- The native prison UI assumes the stock action list. Use its RELEASE action.
local M={faction="wh2_main_hef_yvresse",action="wh2_dlc15_prison_action_indoctrinate",turns=1000000}
-- Once a target passes the campaign checks, the supplemental roll always passes.
local autoresolve_retry_chance=100
local transfer_timeout=2
local available_cage="wh2_dlc15_bundle_wardens_cage"
local autoresolve_listener="codex_ep_autoresolve_complete"
local lost_prisoner_factor="codex_epr_lost_prisoner"
local function valid(value) return value and not value:is_null_interface() end
local function canonical(key)
    if key then key=key:gsub("^vco_","")end
    if key and key:match("^wh3_main_dae_daemon_prince_[a-z]+$") and not key:match("_fe$")then
        return "wh3_main_dae_daemon_prince"
    end
    return key
end
M.canonical=canonical

function M.new(cm,core,collection,state,catalog,changed)
    local self={state=state,catalog=catalog,status="",busy={}}
    local tracked_battle
    local lock_turn,locked_characters
    changed=changed or function()end
    local function log(message)
        if out then out("ELTHARION_PRISON|"..message) end
    end
    local function notify(message)
        if message then self.status=message;log(message) end
        changed()
    end
    local function warden()return cm:get_faction(M.faction)end
    local function lock_recruitment(startpos,faction_key)
        if not startpos or startpos=="" or not faction_key or faction_key=="" then return end
        local turn=cm:turn_number()
        if lock_turn~=turn then
            lock_turn=turn
            locked_characters={}
        end
        local key=faction_key..":"..startpos
        if locked_characters[key] then return end
        locked_characters[key]=true
        cm:lock_starting_character_recruitment(startpos,faction_key)
    end
    local function native_contains(fm_cqi)
        local faction=warden()
        if not valid(faction) then return nil end
        local list=cm:model():prison_system():get_faction_prisoners(faction)
        for i=0,list:num_items()-1 do
            local fm=list:item_at(i)
            if valid(fm) and fm:command_queue_index()==fm_cqi then return true end
        end
        return false
    end
    local function remember_capture(member)
        local details=member:character_details()
        local owner=valid(details) and details:faction()
        local id=member:command_queue_index()
        local owner_key=valid(owner) and owner:name()
        if not owner_key and tracked_battle then
            for _,target in ipairs(tracked_battle.targets)do
                if target.fm==id then owner_key=target.faction;break end
            end
        end
        if owner_key and owner_key~=M.faction then state.prison_captures[id]=owner_key end
    end
    local function prison_captures()
        if not state.prison_captures then
            -- In older saves the native prison is the record of confirmed captures.
            state.prison_captures={}
            local faction=warden()
            if valid(faction) then
                local list=cm:model():prison_system():get_faction_prisoners(faction)
                for i=0,list:num_items()-1 do
                    local member=list:item_at(i)
                    if valid(member) then remember_capture(member) end
                end
            end
        end
        return state.prison_captures
    end
    local function collect_lost_prisoner_supplies(dead_faction, prune)
        local captures=prison_captures()
        local lost={}
        for id,faction_key in pairs(captures)do
            local owner=cm:get_faction(faction_key)
            if faction_key==dead_faction or (valid(owner) and owner:is_dead()) then
                lost[#lost+1]=id
            elseif prune and native_contains(id)==false then
                captures[id]=nil
            end
        end
        if #lost==0 then return end
        if cm:faction_add_pooled_resource(M.faction,"wardens_supply",lost_prisoner_factor,#lost)==false then
            log("lost_prisoner_supplies_failed")
            return
        end
        for _,id in ipairs(lost)do captures[id]=nil end
        notify("Узники потеряны из-за гибели фракции · Припасы Атель Тамары +"..#lost)
    end
    local function key_of(character)
        if valid(character) then return canonical(character:character_details():character_subtype_key()) end
    end
    local function general_key(character)
        if not valid(character) then return end
        local details=character:character_details()
        if details:character_type("general") then return canonical(details:character_subtype_key()) end
    end
    function self.native_prisoners()
        local result={}
        local faction=warden()
        if not valid(faction) then return result end
        local list=cm:model():prison_system():get_faction_prisoners(faction)
        for i=0,list:num_items()-1 do
            local fm=list:item_at(i)
            if valid(fm) then
                local character=fm:character()
                local key=key_of(character)
                if key then result[key]={fm=fm,character=character} end
            end
        end
        return result
    end
    function self.eligible(character)
        if not valid(character) then return false end
        local details=character:character_details()
        local key=canonical(details:character_subtype_key())
        return key~="wh2_dlc15_hef_eltharion" and catalog[key]~=nil
            and details:character_type("general") and details:is_unique()
    end
    local function snapshot(character,fm)
        local details=character:character_details()
        local key=canonical(details:character_subtype_key())
        local definition=catalog[key]
        return {key=key,race=definition.race,name=definition.name,unit=definition.unit,
            portrait=definition.portrait,faction=character:faction():name(),
            fm=fm:command_queue_index(),cqi=character:command_queue_index(),
            startpos=details:start_pos_key(),turn=cm:turn_number()}
    end
    function self.protect(character)
        local key=key_of(character)
        local record=key and state.prisoners[key]
        if not record then return end
        local details=character:character_details()
        local faction=character:faction()
        local fm=character:family_member()
        if valid(fm) then record.fm=fm:command_queue_index() end
        record.cqi=character:command_queue_index()

        if valid(faction) then lock_recruitment(details:start_pos_key(),faction:name()) end
        local turn=cm:turn_number()
        if record.wound_turn==turn or (record.secured and character:is_wounded()) then return end

        -- A wound can recreate the character after the scripted callback has
        -- completed. Remember the attempt by prisoner and turn, independent of CQI.
        record.wound_turn=turn
        local cqi=record.cqi
        local ok,problem=pcall(function()cm:wound_character("character_cqi:"..cqi,M.turns)end)
        if not ok then
            record.secured=false
            log("wound_error|"..key.."|"..tostring(problem))
        else
            record.secured=true
            log("protected|"..key.."|cqi="..cqi)
        end
        cm:callback(function()
            local current_fm=record.fm and cm:get_family_member_by_cqi(record.fm)
            if valid(current_fm) then
                local current=current_fm:character()
                if key_of(current)==key then record.cqi=current:command_queue_index() end
            end
            notify()
        end,0.2)
    end
    local function find_record_character(record)
        if not record.fm then return nil end
        local fm=cm:get_family_member_by_cqi(record.fm)
        if valid(fm) then
            local character=fm:character()
            if valid(character) and key_of(character)==record.key then return character end
        end
    end
    local function protect_record(record)
        -- Reapply the known starting-character lock even if the original
        -- character/faction has disappeared. Never delete its collection record.
        lock_recruitment(record.startpos,record.faction)
        local character=find_record_character(record)
        if character then self.protect(character) end
    end
    local function finish(key,expired)
        local record=state.pending[key]
        if not record then return end
        local held=native_contains(record.fm)
        if record.action_seen and held==false then
            self.busy[key]=nil
            collection.commit(state,key)
            protect_record(record)
            notify("Лорд переведён в постоянную камеру.")
        elseif expired or (held==false and not self.busy[key]) then
            self.busy[key]=nil
            collection.abort(state,key)
            log("transfer_unconfirmed|"..key.."|fm="..tostring(record.fm)
                .."|held="..tostring(held).."|action_seen="..tostring(record.action_seen))
            notify(held and "Игра не подтвердила перевод. Лорд остался в обычной тюрьме."
                or "Перевод не подтверждён. Постоянная камера снова свободна.")
        end
    end
    function self.transfer(key)
        if self.busy[key] or collection.collected(state,key) then return false,"duplicate" end
        local target=self.native_prisoners()[key]
        if not target or not self.eligible(target.character) then
            notify("Этот лорд недоступен для перевода из обычной тюрьмы.")
            return false,"ineligible"
        end
        local existing=state.pending[key]
        local id=target.fm:command_queue_index()
        if existing and existing.fm~=id then
            finish(key)
            if state.prisoners[key] then return true end
            existing=state.pending[key]
            if existing then
                notify("В обычной тюрьме ещё числится узник из предыдущего перевода.")
                return false,"identity"
            end
        end
        local ok,reason=true
        if not existing then ok,reason=collection.reserve(state,snapshot(target.character,target.fm))end
        if not ok then notify(reason=="full" and "Нет свободной постоянной камеры." or "Перевод недоступен.");return false,reason end
        self.busy[key]=true
        -- Persist a reservation before asking the engine to release the native
        -- slot. Its progress is earned only after the actual list changes.
        local record=state.pending[key]
        log("transfer_requested|"..key.."|fm="..id)
        notify("Переводим лорда в постоянную камеру…")
        local released,problem=pcall(function()
            cm:faction_perform_action_on_prisoner(warden(),target.fm,M.action)
        end)
        if not released then
            log("transfer_error|"..tostring(problem))
            finish(key,true)
            return false,"release"
        end
        cm:callback(function()if state.pending[key]==record then finish(key)end end,0.1)
        cm:callback(function()if state.pending[key]==record then finish(key,true)end end,transfer_timeout)
        return true
    end
    function self.scan_catalog()
        -- The generated DB catalog is authoritative: is_unique alone would
        -- mistakenly admit unique heroes and scripted quest characters.
        for key,definition in pairs(catalog) do
            if not state.catalog[key] then state.catalog[key]=definition end
        end
    end
    function self.reconcile(faction)
        collect_lost_prisoner_supplies(nil,faction~=nil)
        local pending={}
        for key in pairs(state.pending) do pending[#pending+1]=key end
        for _,key in ipairs(pending) do if not self.busy[key] then finish(key) end end
        for _,record in pairs(state.prisoners) do protect_record(record) end
        local function scan(owner)
            if not valid(owner) then return end
            local characters=owner:character_list()
            -- Wounding can replace character objects and mutate the source
            -- list: collect identities first, then resolve each FM afresh.
            local members={}
            for i=0,characters:num_items()-1 do
                local character=characters:item_at(i)
                if state.prisoners[key_of(character)] then
                    local fm=character:family_member()
                    if valid(fm) then members[#members+1]=fm:command_queue_index() end
                end
            end
            for _,id in ipairs(members) do
                local fm=cm:get_family_member_by_cqi(id)
                if valid(fm) then self.protect(fm:character()) end
            end
        end
        if faction then scan(faction)
        else
            local factions=cm:model():world():faction_list()
            for i=0,factions:num_items()-1 do scan(factions:item_at(i)) end
        end
        notify()
    end
    function self.install_listeners()
        local function safe(fn)
            return function(context)
                local ok,problem=pcall(fn,context)
                if not ok then log("error|"..tostring(problem)) end
            end
        end
        local function report(reason,message)
            log("autoresolve|"..reason)
            if message then self.status="Автобой · "..message end
        end
        local function complete_autoresolve(battle)
            if tracked_battle~=battle or battle.finished then return end
            battle.finished=true
            local result=cm:model():pending_battle()
            if not valid(result) or not result:is_auto_resolved() or not result:has_been_fought()
                or result:ended_with_withdraw() or not result:attacker_won()
                or not cm:pending_battle_cache_faction_is_attacker(M.faction) then return end
            if battle.captured then report("native_capture");return end
            local night=result:night_battle()
            local seen,fallen_faction,searchable=false,false,false
            local faction=warden()
            if not valid(faction) then return end
            for _,target in ipairs(battle.targets)do
                if not night or target.index==1 then
                    seen=true
                    local historical_owner=cm:get_faction(target.faction)
                    if valid(historical_owner) and historical_owner:is_dead() then
                        fallen_faction=true
                        searchable=searchable or target.legendary
                    end
                    local enemy=cm:get_character_by_fm_cqi(target.fm)
                    local is_target=general_key(enemy)==target.key
                    local owner=is_target and enemy:faction()
                    if valid(owner) and owner:name()~=M.faction and not owner:is_dead()
                        and not collection.collected(state,target.key) and not state.pending[target.key]
                        and not native_contains(target.fm) then
                        local prisoners=cm:model():prison_system():get_faction_prisoners(faction)
                        -- An empty native prison always has its first cell. For
                        -- upgraded prisons the stock cage effect tracks spare slots.
                        if prisoners:num_items()>0 and not faction:has_effect_bundle(available_cage) then
                            report("no_free_native_cell","В обычной тюрьме нет свободной камеры.")
                            return
                        end
                        local roll=cm:random_number(100)
                        log("autoresolve|roll|"..target.key.."|"..roll.."/"..autoresolve_retry_chance)
                        if roll>autoresolve_retry_chance then
                            report("roll_failed","Бросок захвата не прошёл.")
                            return
                        end
                        battle.request=target
                        cm:faction_imprison_character(faction,enemy)
                        cm:callback(safe(function()
                            if tracked_battle==battle and not battle.captured and not battle.rejected
                                and not native_contains(target.fm) then
                                report("capture_unconfirmed|"..target.key,"Игра не подтвердила захват лорда.")
                            end
                        end),0.25)
                        return
                    end
                end
            end
            if fallen_faction then
                report("faction_destroyed",searchable and "Фракция лорда погибла. Проверьте вкладку «Розыск»."
                    or "Фракция лорда погибла до пленения.")
            elseif seen then
                report("target_unavailable","Лорд недоступен для пленения после боя.")
            end
        end
        core:add_listener("codex_ep_autoresolve_battle","ScriptEventPendingBattle",true,safe(function()
            core:remove_listener(autoresolve_listener)
            tracked_battle=nil
            if not cm:pending_battle_cache_faction_is_attacker(M.faction) then return end
            local battle={targets={}}
            for i=1,cm:pending_battle_cache_num_defenders() do
                local fm=cm:pending_battle_cache_get_defender_fm_cqi(i)
                if type(fm)=="number" and fm>0 then
                    local enemy=cm:get_character_by_fm_cqi(fm)
                    local key=general_key(enemy)
                    if key and not collection.collected(state,key) and not state.pending[key] then
                        local owner=enemy:faction()
                        if valid(owner) and owner:name()~=M.faction then
                            battle.targets[#battle.targets+1]={
                                index=i,fm=fm,key=key,faction=owner:name(),legendary=self.eligible(enemy),
                            }
                        end
                    end
                end
            end
            if #battle.targets==0 then return end
            table.sort(battle.targets,function(a,b)
                if a.legendary~=b.legendary then return a.legendary end
                return a.index<b.index
            end)
            tracked_battle=battle
            -- Register after the native listener, and use the same event while
            -- the beaten general can still be resolved by family member.
            core:add_listener(autoresolve_listener,"BattleCompleted",true,safe(function()
                complete_autoresolve(battle)
            end),false)
        end),true)
        core:add_listener("codex_ep_autoresolve_timing","CharacterCompletedBattle",true,safe(function(ctx)
            local battle=tracked_battle
            if not battle or battle.finished or battle.checked_early then return end
            local result=ctx:pending_battle()
            local commander=ctx:character()
            if not valid(result) or not result:is_auto_resolved() or not valid(commander)
                or not commander:won_battle() or commander:faction():name()~=M.faction then return end
            battle.checked_early=true
            -- Observe the first confirmed win while the engine is applying
            -- battle results. Actual imprisonment still runs at BattleCompleted.
            for _,target in ipairs(battle.targets)do
                local enemy=cm:get_character_by_fm_cqi(target.fm)
                local presence=not valid(enemy) and "missing" or enemy:is_wounded() and "wounded" or "present"
                log("autoresolve|early_target|"..target.key.."|fm="..target.fm.."|"..presence)
            end
        end),true)
        core:add_listener("codex_ep_autoresolve_rejected","ImprisonmentRejectionEvent",function(ctx)
            return tracked_battle and tracked_battle.request and ctx:faction():name()==M.faction
        end,safe(function(ctx)
            local member=ctx:prisoner_family_member()
            local target=tracked_battle.request
            if not valid(member) or member:command_queue_index()~=target.fm then return end
            tracked_battle.rejected=true
            local reasons=ctx:rejection_reasons()
            if valid(reasons) and reasons:is_from_dead_faction() then
                report("faction_destroyed|"..target.key,"Игра отклонила пленение после гибели фракции лорда.")
            else
                report("capture_rejected|"..target.key,"Игра отклонила пленение лорда.")
            end
        end),true)
        core:add_listener("codex_ep_transfer_action","PrisonActionTakenEvent",function(ctx)
            return ctx:faction():name()==M.faction
        end,safe(function(ctx)
            local fm=ctx:prisoner_family_member()
            if not valid(fm)then return end
            local id=fm:command_queue_index()
            local action=ctx:action_key()
            local cleared=false
            if action==M.action or action=="wh2_dlc15_prison_action_execute" then
                local captures=prison_captures()
                cleared=captures[id]~=nil
                captures[id]=nil
            end
            if action==M.action then
                for key,record in pairs(state.pending)do
                    if self.busy[key] and record.fm==id then
                        record.action_seen=true
                        log("transfer_acknowledged|"..key.."|fm="..id)
                        notify()
                        cm:callback(function()if state.pending[key]==record then finish(key)end end,0.1)
                        return
                    end
                end
            end
            if cleared then notify() end
        end),true)
        core:add_listener("codex_ep_capture","ImprisonmentEvent",function(ctx)
            return ctx:faction():name()==M.faction
        end,safe(function(ctx)
            local member=ctx:prisoner_family_member()
            if not valid(member) then return end
            prison_captures()
            remember_capture(member)
            if tracked_battle then
                local target=tracked_battle.request
                if target and target.fm==member:command_queue_index() then
                    report("captured|"..target.key,"Лорд пленён.")
                end
                tracked_battle.captured=true
            end
            local character=member:character()
            if self.eligible(character) then
                local key=key_of(character)
                cm:callback(safe(function()
                    -- Let the native capture action finish before requesting RELEASE.
                    if not collection.collected(state,key) then self.transfer(key) end
                end),0.1)
            end
            notify()
        end),true)
        core:add_listener("codex_ep_lost_prisoners","FactionDeath",true,safe(function(ctx)
            local faction=ctx:faction()
            if not valid(faction) then return end
            local key=faction:name()
            -- A prison action may finish during the same event cascade.
            cm:callback(safe(function()collect_lost_prisoner_supplies(key)end),0.5)
        end),true)
        core:add_listener("codex_ep_lost_prisoners_occupation","GarrisonOccupiedEvent",function(ctx)
            return ctx:character():faction():name()==M.faction
        end,safe(function()
            cm:callback(safe(function()collect_lost_prisoner_supplies()end),0.5)
        end),true)
        for _,event in ipairs({"CharacterCreated","CharacterRecruited","CharacterFactionChangeEvent","CharacterTurnStart","CharacterConvalescedOrKilled"}) do
            core:add_listener("codex_ep_"..event,event,true,safe(function(ctx)
                local character=ctx:character()
                local key=key_of(character)
                if key and state.prisoners[key] then
                    -- The event may occur while the engine is still creating
                    -- the character. Resolve its stable FM after the event.
                    local member=character:family_member()
                    if not valid(member) then return end
                    local id=member:command_queue_index()
                    cm:callback(function()
                        local fm=cm:get_family_member_by_cqi(id)
                        if valid(fm) then self.protect(fm:character()) end
                    end,0.1)
                end
            end),true)
        end
        core:add_listener("codex_ep_pool","ScriptEventNewCharacterEnteredRecruitmentPool",true,safe(function(ctx)
            local details=ctx:character_details()
            local record=state.prisoners[canonical(details:character_subtype_key())]
            if record then
                local faction=details:faction()
                if valid(faction) then lock_recruitment(details:start_pos_key(),faction:name()) end
            end
        end),true)
        core:add_listener("codex_ep_turn","FactionTurnStart",true,safe(function(ctx)
            self.reconcile(ctx:faction())
        end),true)
        core:add_listener("codex_ep_battle","BattleCompleted",true,safe(function()
            cm:callback(function()self.reconcile()end,0.5)
        end),true)
    end
    return self
end
return M
