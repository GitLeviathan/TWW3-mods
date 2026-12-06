local module=dofile('agreement.lua')
local function fixture(mode)
    local world={alive={har=true,cult=true,me=true},owners={naggarond='har',har_ganeth='har',pleasure='cult'},
        relations={har='vassal',cult='vassal',me='player'},culture={har='dark',cult='dark',me='dark'},calls=0,saves=0}
    local room={title='Confederation',members={'har','cult'},messages={}}
    local callbacks={}
    local deps={player=function() return 'me' end,save=function() world.saves=world.saves+1 end,
        relation=function(k) return world.relations[k] end,exists=function(k) return world.alive[k]==true end,
        confederation_eligible=function(from,to)
            if from==to or from=='me' or not world.alive[from] or not world.alive[to] then return nil,'confederation' end
            if world.culture[from]~=world.culture[to] then return nil,'culture' end
            if world.war then return nil,'war' end
            return true
        end,
        confederation_snapshot=function(from,to) return {from=from,to=to,regions={'naggarond','har_ganeth'},recipient_regions={'pleasure'}} end,
        confederation_verified=function(proof)
            if not world.alive[proof.to] or world.alive[proof.from] then return false end
            for _,r in ipairs(proof.regions) do if world.owners[r]~=proof.to then return false end end
            return true
        end,
        defer=function(fn) callbacks[#callbacks+1]=fn end}
    deps.confederation=function(from,to)
        world.calls=world.calls+1;assert(from=='har' and to=='cult','Direction must remain absorbed -> recipient')
        local j=room.agreement.journal
        assert(j.phase=='confederation' and j.confederation_proof and j.operations[1].status=='attempting' and world.saves>0,
            'Persist proof and intent before irreversible merge')
        if mode=='failure' then return false end
        world.alive[from]=false;world.owners.naggarond=to
        if mode~='partial' then world.owners.har_ganeth=to end
        if mode=='throw' then error('native result unknown') end
    end
    local terms={payments={},diplomacy={{kind='confederation',from='har',to='cult',turns=0}}}
    return module.new(deps),room,deps,world,callbacks,terms
end
local api,room,deps,world,callbacks,terms=fixture()
assert(api.propose(room,terms),'Confederation must be a real executable agreement')
api.respond(room,1,{{key='har',decision='refuse'},{key='cult',decision='accept'}})
assert(not api.prepare(room,false),'Refusal blocks voluntary confederation')
assert(api.prepare(room,true) and world.calls==0,'Preparing a suzerain decree must not merge')
assert(api.execute(room,1,true));assert(world.calls==1 and room.agreement.status=='executing')
callbacks[1]();assert(room.agreement.status=='complete','Native merge requires factual verification')
assert(room.agreement.journal.decisions.har=='ordered' and room.agreement.journal.decisions.cult=='voluntary')
assert(not api.execute(room,1,true));api.recover(room);assert(world.calls==1,'Confirmed merge never repeats')

api,room,deps,world,callbacks,terms=fixture()
world.relations.cult='ally';assert(api.propose(room,terms))
assert(not api.prepare(room,true) and world.calls==0,'Independent allies cannot be ordered')
api.respond(room,1,{{key='cult',decision='accept'}});assert(api.prepare(room,true))
world.relations.har='ally';assert(not api.execute(room,1,true),'Recheck vassal status at final confirmation')
api.respond(room,1,{{key='har',decision='accept'}});assert(api.execute(room,1,true));callbacks[1]()
assert(room.agreement.status=='complete' and room.agreement.journal.decisions.har=='voluntary')

for _,mode in ipairs({'failure','partial'}) do
    api,room,deps,world,callbacks,terms=fixture(mode);assert(api.propose(room,terms));assert(api.execute(room,1,true))
    callbacks[1]();assert(room.agreement.status=='manual',mode..' cannot be reported as a successful merge')
    module.new(deps).recover(room);assert(not api.execute(room,1,true) and world.calls==1,'Uncertain merge never retries')
end
api,room,deps,world,callbacks,terms=fixture('throw');assert(api.propose(room,terms));assert(api.execute(room,1,true))
module.new(deps).recover(room);assert(room.agreement.status=='complete' and world.calls==1,'Reload verifies actual successful outcome without reissuing')
callbacks[1]();assert(world.calls==1)
api,room,deps,world,callbacks,terms=fixture('failure');assert(api.propose(room,terms));assert(api.execute(room,1,true))
module.new(deps).recover(room);assert(room.agreement.status=='manual' and world.calls==1,'Interrupted failed native operation remains manual')

api,room,deps,world,callbacks,terms=fixture()
local function invalid(reason)
    local ok,why=api.validate(room,terms);assert(not ok and why==reason,tostring(why)..' expected '..reason)
end
terms.diplomacy[1].from='me';invalid('confederation');terms.diplomacy[1].from='har'
terms.diplomacy[1].to='har';invalid('confederation');terms.diplomacy[1].to='cult'
world.culture.cult='human';invalid('culture');world.culture.cult='dark'
world.war=true;invalid('war');world.war=nil
terms.diplomacy[1].turns=3;invalid('confederation');terms.diplomacy[1].turns=0
terms.payments={{from='har',to='cult',amount=100}};invalid('confederation_mixed');terms.payments={}
terms.commitments={{from='har',to='me',text='Follow-up'}};invalid('confederation_mixed')
terms.commitments={{from='har',to='cult',text='Continue priestly duties without automatic campaign bonuses'}}
assert(api.validate(room,terms),'Narrative commitments between merging parties may accompany confederation');terms.commitments=nil
terms.diplomacy[2]={kind='trade',from='har',to='cult'};invalid('confederation_mixed');terms.diplomacy[2]=nil
terms.condition={region='naggarond',owner='har',by_turn=5};invalid('confederation_mixed');terms.condition=nil
terms.settlement={region='naggarond',from='har',to='cult'};deps.owner=function() return 'har' end;invalid('confederation_mixed');terms.settlement=nil
assert(api.propose(room,terms));world.culture.cult='human';assert(not api.execute(room,1,true) and world.calls==0,'Eligibility revalidated before native call')

-- Exercise the installed native adapter rather than trusting mock verification.
do
    local factions,owners,callbacks={}, {har_city='har',cult_city='cult'},{}
    local calls,notifications=0,0
    local active={har=true,cult=true,me=true}
    local broken=false
    local cultures={har='dark',cult='dark',me='dark'}
    for _,key in ipairs({'har','cult','me'}) do
        local name=key
        factions[name]={is_null_interface=function() return not active[name] end,is_dead=function() return not active[name] end,
            is_human=function() return name=='me' end,subculture=function() return cultures[name] end,
            is_vassal_of=function(_,f) return f==factions.me and name~='me' end,allied_with=function() return false end,
            at_war_with=function() return false end,treasury=function() if not active[name] then error('absorbed treasury unavailable') end;return 100 end,
            region_list=function()
                local list={};for region,owner in pairs(owners) do if owner==name then list[#list+1]=region end end
                return {num_items=function() return #list end,item_at=function(_,i) return {name=function() return list[i+1] end} end}
            end}
    end
    local state={data={},save=function() end,remember=function() notifications=notifications+1 end}
    local cm={get_local_faction_name=function() return 'me' end,turn_number=function() return 5 end,
        get_faction=function(_,k) if broken and k=='har' then error('engine unavailable') end;return factions[k] end,
        get_region=function(_,k) return {is_null_interface=function() return owners[k]==nil end,is_abandoned=function() return false end,
            owning_faction=function() return {name=function() return owners[k] end} end} end,
        callback=function(_,fn) callbacks[#callbacks+1]=fn end,
        force_confederation=function(_,recipient,absorbed)
            calls=calls+1;assert(recipient=='cult' and absorbed=='har','Native recipient must be first')
            active.har=false;owners.har_city='cult'
        end}
    local deps={cm=cm,state=state,language=function() return 'ru' end,
        ruler={label_for=function(k) if not active[k] then error('missing faction') end;return k end},world={name_of=function(k) return k end}}
    local engine=module.install(deps,function() return {} end)
    local r={title='Merge',members={'har','cult'},messages={}}
    local t={payments={},diplomacy={{kind='confederation',from='har',to='cult',turns=0}},
        commitments={{from='har',to='cult',text='Serve as a priest; no automatic campaign bonus'}}}
    assert(engine.propose(r,t),'Native adapter must expose confederation eligibility')
    cultures.cult='elf';assert(not engine.prepare(r,true));cultures.cult='dark'
    assert(engine.prepare(r,true) and calls==0)
    assert(engine.execute(r,1,true));callbacks[1]()
    assert(r.agreement.status=='complete' and calls==1 and notifications==2,'Verify absorbed disappearance and actual recipient ownership')
    assert(r.messages[#r.messages].system_kind=='agreement_result','Execution result belongs to agreement evidence')
    engine.recover(r);assert(calls==1)
    -- A failing source interface lookup is unknown evidence, not proof of death.
    r.agreement.status='executing';broken=true;module.install(deps,function() return {} end).recover(r)
    assert(r.agreement.status=='manual' and calls==1,'Unknown source interface cannot falsely verify disappearance')
end
print('Confederation agreement: explicit direction, current consent/order, eligibility, verified journal and no replay passed')
