-- Catches releasing the wrong FM, granting progress on failed RELEASE,
-- protecting by stale CQI, and admitting unique heroes/generic lords.
local c=dofile('collection.lua')
local A=dofile('adapter.lua')
local release_action='wh2_dlc15_prison_action_indoctrinate'
local function eq(a,b) assert(a==b,tostring(a)..' ~= '..tostring(b)) end
local function list(items)
    return {num_items=function() return #items end,item_at=function(_,i) return items[i+1] end}
end
local function fixture(mode)
    local world,held,callbacks,events,locks,wounds={},{},{},{},{},{}
    local now=0
    local turn=9
    local inside_creation=false
    local current_cqi=41
    local battle={auto=true,fought=true,withdrawn=false,attacker=true,won=true,free=true,roll=50,rolls=0,captures=0,
        target_exists=true,owner_dead=false,supplies=0}
    local faction={name=function()return 'enemy'end,is_null_interface=function()return false end,
        is_dead=function()return battle.owner_dead end,
        character_list=function()return list(world)end,subculture=function()return 'dark_elves'end}
    local warden={name=function()return 'wh2_main_hef_yvresse'end,is_null_interface=function()return false end,
        is_human=function()return true end,treasury=function()return 10000 end,
        has_effect_bundle=function(_,key)eq(key,'wh2_dlc15_bundle_wardens_cage');return battle.free end}
    local char,fm,details
    details={character_type=function(_,t)return t=='general'end,is_unique=function()return true end,
        character_subtype_key=function()return 'malekith'end,start_pos_key=function()return '100'end,
        get_forename=function()return 'Malekith'end,get_surname=function()return ''end,
        is_null_interface=function()return false end,faction=function()return faction end}
    local wounded=mode=='wounded'
    char={is_null_interface=function()return false end,character_details=function()return details end,
        command_queue_index=function()return current_cqi end,faction=function()return faction end,
        family_member=function()return fm end,is_wounded=function()return wounded end}
    fm={is_null_interface=function()return false end,character=function()return char end,
        command_queue_index=function()return 17 end,character_details=function()return details end}
    world[1],held[1]=char,fm
    local cm={get_faction=function(_,key) return key=='wh2_main_hef_yvresse' and warden or faction end,
        turn_number=function()return turn end,callback=function(_,f,delay)
            if (delay or 0)<=0 then f()else callbacks[#callbacks+1]={fn=f,at=now+delay}end
        end,
        get_family_member_by_cqi=function(_,id)if id==17 then return fm end end,
        get_character_by_fm_cqi=function(_,id)if id==17 and battle.target_exists then return char end end,
        pending_battle_cache_faction_is_attacker=function()return battle.attacker end,
        pending_battle_cache_num_defenders=function()return 1 end,
        pending_battle_cache_get_defender_fm_cqi=function(_,i)eq(i,1);return 17 end,
        random_number=function(_,max)eq(max,100);battle.rolls=battle.rolls+1;return battle.roll end,
        faction_add_pooled_resource=function(_,owner,resource,factor,count)
            eq(owner,A.faction);eq(resource,'wardens_supply');eq(factor,'codex_epr_lost_prisoner')
            battle.supplies=battle.supplies+count
            return true
        end,
        faction_imprison_character=function(_,f,target)
            eq(f,warden);eq(target,char);eq(#held,0)
            if battle.reject then
                events.ImprisonmentRejectionEvent[2]({
                    faction=function()return warden end,prisoner_family_member=function()return fm end,
                    rejection_reasons=function()return {
                        is_null_interface=function()return false end,is_from_dead_faction=function()return battle.reject=="dead" end,
                    }end,
                })
                return
            end
            battle.captures=battle.captures+1
            held[1]=fm
            events.ImprisonmentEvent[2]({faction=function()return warden end,prisoner_family_member=function()return fm end})
        end,
        faction_perform_action_on_prisoner=function(_,f,p,action)
            eq(f,warden);eq(p,fm);eq(action,release_action)
            if mode=='error' then error('engine failure') end
            local function release()
                table.remove(held,1)
                local event=events.PrisonActionTakenEvent
                if event then event[2]({faction=function()return warden end,action_key=function()return action end,prisoner_family_member=function()return fm end})end
            end
            if mode=='delayed' then callbacks[#callbacks+1]={fn=release,at=now+0.5}
            elseif mode~='refuse' then release()end
        end,
        lock_starting_character_recruitment=function(_,id,key)locks[#locks+1]={id,key}end,
        wound_character=function(_,lookup,turns)
            assert(not inside_creation,'Wounding inside creation event');wounds[#wounds+1]={lookup,turns};wounded=true
            if mode=='recreate_on_wound' then
                current_cqi=current_cqi+1
                events.CharacterCreated[2]({character=function()return char end})
            elseif mode=='delayed_recreation' then
                callbacks[#callbacks+1]={at=now+0.3,fn=function()
                    current_cqi=current_cqi+1
                    wounded=false
                    events.CharacterCreated[2]({character=function()return char end})
                end}
            end
        end,
        model=function()return {pending_battle=function()return {
            is_null_interface=function()return false end,
            is_auto_resolved=function()return battle.auto end,has_been_fought=function()return battle.fought end,
            ended_with_withdraw=function()return battle.withdrawn end,attacker_won=function()return battle.won end,
            night_battle=function()return false end,
        }end,prison_system=function()return {get_faction_prisoners=function()return list(held)end}end,
            world=function()return {faction_list=function()return list({faction})end}end}end}
    local core={
        add_listener=function(_,name,event,cond,fn)
            if name=="codex_ep_autoresolve_complete" then event=name end
            events[event]={cond,fn}
        end,
        remove_listener=function(_,name)events[name]=nil end,
    }
    local state=c.new()
    local catalog={malekith={key='malekith',race='dark_elves',name='Malekith'}}
    local controller=A.new(cm,core,c,state,catalog,function()end)
    controller.install_listeners()
    local function flush()local n=0;while #callbacks>0 do
        table.sort(callbacks,function(a,b)return a.at<b.at end)
        local call=table.remove(callbacks,1);now=call.at;call.fn();n=n+1;assert(n<100,'Unbounded callback loop')
    end end
    return {control=controller,state=state,char=char,fm=fm,details=details,held=held,
        world=world,flush=flush,locks=locks,wounds=wounds,events=events,faction=faction,battle=battle,
        imprison=function()cm:faction_imprison_character(warden,char)end,
        early_autoresolve=function()
            events.CharacterCompletedBattle[2]({
                pending_battle=function()return cm:model():pending_battle()end,
                character=function()return {
                    is_null_interface=function()return false end,
                    won_battle=function()return battle.won end,
                    faction=function()return warden end,
                }end,
            })
        end,
        next_turn=function()turn=turn+1 end,
        fire_creation=function()inside_creation=true;events.CharacterCreated[2]({character=function()return char end});inside_creation=false end}
end
local f=fixture()
local looping=fixture('delayed_recreation')
eq(looping.control.transfer('malekith'),true);looping.flush()
eq(c.count(looping.state),1);eq(#looping.wounds,1);eq(#looping.locks,1)
eq(looping.state.prisoners.malekith.cqi,42)
eq(c.new(looping.state).prisoners.malekith.wound_turn,9)
looping.next_turn();looping.control.reconcile();looping.flush()
eq(#looping.wounds,2);eq(#looping.locks,2)

eq(f.control.transfer('malekith'),true);f.flush()
eq(c.count(f.state),1);eq(#f.held,0)
eq(f.state.prisoners.malekith.fm,17)
eq(f.state.prisoners.malekith.race,'dark_elves')
eq(f.locks[1][1],'100');eq(f.locks[1][2],'enemy')
eq(f.wounds[1][1],'character_cqi:41');assert(f.wounds[1][2]>=100000)
eq(f.control.transfer('malekith'),false)
-- Destruction does not clear custody, even if the FM now vanishes.
f.fm.is_null_interface=function()return true end
f.world[1]=nil
f.control.reconcile();eq(c.count(f.state),1)
-- A re-created character has a new CQI and FM, but the same subtype.
f.fm.is_null_interface=function()return false end
f.char.command_queue_index=function()return 99 end
f.char.is_wounded=function()return false end
f.world[1]=f.char
f.next_turn()
f.control.protect(f.char)
eq(f.wounds[#f.wounds][1],'character_cqi:99')
f=fixture('wounded');f.control.transfer('malekith');f.flush()
eq(#f.wounds,1) -- Native RELEASE may already leave the lord briefly wounded.
for _,mode in ipairs({'refuse','error'}) do
    f=fixture(mode);f.control.transfer('malekith');f.flush()
    eq(c.count(f.state),0);eq(#f.held,1);eq(#f.wounds,0)
    eq(c.occupied(f.state),0)
    assert(f.control.status:find('обычной тюрьме',1,true))
end
f=fixture('delayed');f.control.transfer('malekith');f.flush();eq(c.count(f.state),1)
-- A reservation from an older build can retry without buying another cell.
f=fixture();eq(c.reserve(f.state,{key='malekith',race='dark_elves',fm=17}),true)
eq(f.control.transfer('malekith'),true);f.flush();eq(c.count(f.state),1);eq(#f.held,0)
-- The ordinary prison can still use the same action independently.
f=fixture();eq(c.reserve(f.state,{key='malekith',race='dark_elves',fm=17}),true)
local releaseEvent=f.events.PrisonActionTakenEvent
local releaseContext={faction=function()return {name=function()return A.faction end}end,
    action_key=function()return release_action end,prisoner_family_member=function()return f.fm end}
table.remove(f.held,1)
if releaseEvent[1](releaseContext) then releaseEvent[2](releaseContext) end
f.flush();f.control.reconcile();eq(c.count(f.state),0);eq(c.occupied(f.state),0)
-- If the previous prisoner disappeared and the same lord was captured again,
-- reuse the occupied reservation with the actual prisoner now held.
f=fixture();eq(c.reserve(f.state,{key='malekith',race='dark_elves',fm=16}),true)
eq(f.control.transfer('malekith'),true);f.flush();eq(f.state.prisoners.malekith.fm,17)
-- Disappearance of a character is not confirmation of our RELEASE action.
f=fixture('refuse');f.control.transfer('malekith');f.fm.character=function()return {is_null_interface=function()return true end}end
f.flush();eq(c.count(f.state),0);eq(#f.held,1)
f=fixture('refuse');f.control.transfer('malekith');table.remove(f.held,1);f.flush()
eq(c.count(f.state),0);eq(c.occupied(f.state),0)
f=fixture();f.details.character_type=function()return false end
eq(f.control.transfer('malekith'),false);eq(c.count(f.state),0)
f=fixture();f.details.is_unique=function()return false end
eq(f.control.transfer('malekith'),false)
f=fixture();f.state.chambers=1
eq(c.reserve(f.state,{key='morathi',race='dark_elves'}),true)
eq(c.commit(f.state,'morathi'),true)
eq(f.control.transfer('malekith'),false);eq(#f.held,1)
-- Recover a save interrupted after successful native RELEASE but before commit.
f=fixture();eq(c.reserve(f.state,{key='malekith',race='dark_elves',fm=17}),true)
f.state.pending.malekith.action_seen=true
table.remove(f.held,1);f.control.reconcile();eq(c.count(f.state),1)
-- Exercise real registered event handlers, including the automatic capture
-- path and loss of the original character before native confirmation.
f=fixture();f.control.install_listeners()
local capture=f.events.ImprisonmentEvent
local context={faction=function()return {name=function()return 'wh2_main_hef_yvresse'end}end,
    prisoner_family_member=function()return f.fm end}
eq(capture[1](context),true);capture[2](context)
eq(#f.held,1) -- The release must run after the ImprisonmentEvent has returned.
f.flush();eq(c.count(f.state),1)
f=fixture();f.control.install_listeners();f.control.transfer('malekith');f.flush()
f.char.command_queue_index=function()return 123 end;f.char.is_wounded=function()return false end
f.next_turn()
f.fire_creation();f.flush()
eq(f.wounds[#f.wounds][1],'character_cqi:123')
f=fixture();f.control.transfer('malekith');f.flush()
f.char.command_queue_index=function()return 199 end;f.char.is_wounded=function()return true end
f.next_turn()
f.control.protect(f.char);f.flush();eq(#f.wounds,1);eq(f.state.prisoners.malekith.cqi,199)
f=fixture('recreate_on_wound');f.control.transfer('malekith');f.flush();eq(#f.wounds,1)
print('adapter: transfer confirmation, custody, respawn, capacity and exclusions PASS')

local function autoresolve(configure)
    local setup=fixture()
    setup.held[1]=nil
    if configure then configure(setup) end
    setup.events.ScriptEventPendingBattle[2]()
    return setup
end
local function complete(fixture)
    fixture.events.BattleCompleted[2]()
    local attempt=fixture.events.codex_ep_autoresolve_complete
    if attempt then attempt[2]()end
end
f=autoresolve()
f.battle.roll=100
complete(f);complete(f)
eq(f.battle.captures,1) -- The engine can remove the character before campaign timers fire.
f.battle.target_exists=false
f.flush()
eq(f.battle.rolls,1);eq(f.battle.captures,1);eq(c.count(f.state),1)
f=autoresolve()
local previous_out=out
local early_logs={}
out=function(message)early_logs[#early_logs+1]=message end
f.early_autoresolve();f.early_autoresolve()
eq(#early_logs,1);assert(early_logs[1]:find("early_target|malekith|fm=17|present",1,true))
eq(f.battle.rolls,0);eq(f.battle.captures,0)
out=previous_out
f.battle.target_exists=false
complete(f);f.flush()
eq(f.battle.rolls,0);eq(f.battle.captures,0)
assert(f.control.status:find('Лорд недоступен',1,true))
for _,field in ipairs({'auto','fought','attacker','won','withdrawn'})do
    f=autoresolve(function(setup)setup.battle[field]=field=='withdrawn'end)
    complete(f);f.flush()
    eq(f.battle.rolls,0);eq(f.battle.captures,0)
end
f=autoresolve(function(setup)
    setup.battle.free=false
    setup.held[1]={
        is_null_interface=function()return false end,
        command_queue_index=function()return 55 end,
        character_details=function()return nil end,
    }
end)
complete(f);f.flush()
eq(f.battle.rolls,0);eq(f.battle.captures,0)
assert(f.control.status:find('нет свободной камеры',1,true))
f=autoresolve()
f.imprison()
complete(f)
f.flush()
eq(f.battle.rolls,0);eq(f.battle.captures,1);eq(c.count(f.state),1)
local function ordinary_commander(setup)
    setup.details.is_unique=function()return false end
    setup.details.character_subtype_key=function()return 'wh_main_vmp_master_necromancer'end
end
f=autoresolve(ordinary_commander)
f.battle.roll=100
complete(f);f.flush()
eq(f.battle.rolls,1);eq(f.battle.captures,1);eq(#f.held,1);eq(c.count(f.state),0)
assert(f.control.status:find('Лорд пленён',1,true))
f=autoresolve(function(setup)
    setup.details.character_type=function()return false end
end)
complete(f);f.flush()
eq(f.battle.rolls,0);eq(f.battle.captures,0)
f=autoresolve(ordinary_commander)
f.battle.target_exists=false;f.battle.owner_dead=true
complete(f);f.flush()
eq(f.battle.rolls,0);eq(f.battle.captures,0)
eq(f.battle.supplies,0)
assert(f.control.status:find('Фракция лорда погибла до пленения',1,true))
assert(not f.control.status:find('Розыск',1,true))
f=autoresolve()
f.battle.target_exists=false
complete(f);f.flush()
eq(f.battle.rolls,0);eq(f.battle.captures,0)
assert(f.control.status:find('Лорд недоступен',1,true))
f=autoresolve()
f.battle.reject="dead"
complete(f);f.flush()
eq(f.battle.rolls,1);eq(f.battle.captures,0)
assert(f.control.status:find('после гибели фракции',1,true))
f.battle.owner_dead=true
f.events.FactionDeath[2]({faction=function()return f.faction end})
f.flush();eq(f.battle.supplies,0)
f=autoresolve(function(setup)setup.battle.free=false end)
complete(f);f.flush()
eq(f.battle.rolls,1);eq(f.battle.captures,1)
print('adapter: autoresolve timing, capture eligibility, capacity, failures and native deduplication PASS')

local function defeat_faction(setup)
    setup.battle.owner_dead=true
    setup.events.FactionDeath[2]({faction=function()return setup.faction end})
end
f=autoresolve(ordinary_commander)
complete(f)
eq(c.new(f.state).prison_captures[17],'enemy')
defeat_faction(f);defeat_faction(f)
f.held[1]=nil
f.flush();f.control.reconcile()
eq(f.battle.supplies,1);eq(f.state.prison_captures[17],nil)

-- A manual capture uses the same native confirmation, with no pending autoresolve.
f=fixture();ordinary_commander(f)
f.held[1]=nil;f.imprison()
f.battle.owner_dead=true;f.held[1]=nil
f.events.BattleCompleted[2]()
f.flush();eq(f.battle.supplies,1)

-- A prisoner held when upgrading an existing save is a confirmed capture.
f=fixture();ordinary_commander(f)
f.control.reconcile()
eq(f.state.prison_captures[17],'enemy')
defeat_faction(f);f.held[1]=nil
f.flush();eq(f.battle.supplies,1)

-- A terminal prison action can occur during the death event cascade.
f=fixture();ordinary_commander(f)
f.held[1]=nil;f.imprison()
defeat_faction(f)
f.held[1]=nil
f.events.PrisonActionTakenEvent[2]({
    faction=function()return {name=function()return A.faction end}end,
    action_key=function()return 'wh2_dlc15_prison_action_execute'end,
    prisoner_family_member=function()return f.fm end,
})
f.flush();eq(f.battle.supplies,0)

f=fixture();f.held[1]=nil;f.imprison();f.flush()
eq(c.count(f.state),1)
defeat_faction(f);f.flush()
eq(f.battle.supplies,0);eq(c.count(f.state),1)
print('adapter: lost confirmed prisoners, manual/autoresolve capture and no duplicate supplies PASS')
