local loaded, module=pcall(dofile,'internal-disputes.lua')
assert(loaded and type(module.new)=='function','internal dispute service must exist')

local function fixture(delay)
    local world={turn=20,war=false,protected=true,alive={a=true,b=true},relation={a='vassal',b='vassal'},calls=0,notices=0,discussions=0,saves=0}
    local state={data={}}
    local deps={state=state,player=function() return 'me' end,turn=function() return world.turn end,delay=delay,
        protected=function(a,b) assert(a~=b); return world.protected end,
        alive=function(k) return world.alive[k]==true end,
        relation=function(k) return world.relation[k] end,
        at_war=function() return world.war end,
        save=function() world.saves=world.saves+1 end,
        notify=function(d) assert(world.saves>0 and d.status=='pending'); world.notices=world.notices+1 end,
        discuss=function(d) assert(world.notices>0 and d.status=='pending'); world.discussions=world.discussions+1; return 7 end,
        execute=function(d)
            assert(d.status=='executing' and world.saves>0,'journal must precede irreversible action')
            world.calls=world.calls+1; world.war=true; return true
        end}
    return module.new(deps),world,state,deps
end

-- Removing the grace guard would start war in the raising turn or early player turns.
local api,w,state,deps=fixture()
local d,created=api.raise('a','b','war','A border complaint')
assert(d and created and d.raised_at==20 and d.due==23 and d.status=='pending')
assert(w.calls==0 and w.notices==1 and w.discussions==1 and d.room_id==7)
for _,t in ipairs({20,21,22}) do w.turn=t; api.tick(); assert(w.calls==0 and d.status=='pending') end
w.turn=23; api.tick(); assert(w.calls==1 and w.war and d.status=='executed')
api.tick(); assert(w.calls==1)

-- Repeated and opposite-direction complaints cannot restart the grace clock or create more rooms.
api,w,state,deps=fixture(1); d=api.raise('a','b','war','first')
w.turn=21; local duplicate,again=api.raise('b','a','war','new phrasing')
assert(duplicate.id==d.id and not again and d.from=='a' and d.reason=='first' and d.due==23)
assert(w.notices==1 and w.discussions==1 and #api.pending()==1)
local restored=module.new(deps); assert(restored.pending()[1].id==d.id)
w.turn=23; restored.tick(); assert(w.calls==1)

-- Explicit resolution cancels the queued hostile action; free text itself never resolves it.
api,w,state,deps=fixture(); d=api.raise('a','b','war','Please mediate')
assert(api.settle(d.id,'agreement complete') and d.status=='resolved')
assert(not api.settle(d.id,'repeat'))
w.turn=40; api.tick(); assert(w.calls==0 and #api.pending()==0)
assert(api.list()[1].resolution=='agreement complete')

-- Eligibility is current at the deadline, rather than a stale membership snapshot.
for _,change in ipairs({'protection','alive','relationship','war','eligibility'}) do
    api,w,state,deps=fixture(); d=api.raise('a','b','war','complaint')
    if change=='protection' then w.protected=false
    elseif change=='alive' then w.alive.b=false
    elseif change=='relationship' then w.relation.a='ally'
    elseif change=='war' then w.war=true
    else deps.eligible=function() return false,'changed_owner' end end
    w.turn=23; api.tick()
    assert(w.calls==0 and d.status==(change=='war' and 'already_war' or 'cancelled'),change)
end

-- An interrupted native call is never repeated after loading; failed calls are terminal too.
api,w,state,deps=fixture(); d=api.raise('a','b','war','complaint')
d.status='executing'; d.execution_started_at=23; w.turn=23
restored=module.new(deps); restored.tick()
assert(d.status=='manual' and w.calls==0)
restored.tick(); assert(w.calls==0 and not restored.settle(d.id,'unsafe'))
local held=restored.raise('a','b','war','duplicate'); assert(held.id==d.id)
for _,mode in ipairs({'error','rejected','unverified'}) do
    api,w,state,deps=fixture(); d=api.raise('a','b','war','complaint')
    deps.execute=function()
        w.calls=w.calls+1
        if mode=='error' then error('native failure') end
        return mode=='unverified'
    end
    w.turn=23; api.tick(); assert(d.status=='failed' and w.calls==1,mode)
    module.new(deps).tick(); assert(w.calls==1,mode..' must not retry')
end

-- Invalid parties do not notify anybody or persist a hostile promise.
api,w,state,deps=fixture()
assert(not api.raise('a','a','war','bad'))
assert(not api.raise('a','b','','bad'))
w.protected=false; assert(not api.raise('a','b','war','outside bloc'))
assert(w.calls==0 and w.notices==0 and #api.list()==0)

-- Records belong to the current player campaign, not an earlier loaded save or another player.
api,w,state,deps=fixture(); d=api.raise('a','b','war','complaint')
local old_data=state.data; state.data={}; assert(#api.pending()==0)
w.turn=23; api.tick(); assert(w.calls==0)
state.data=old_data; deps.player=function() return 'other' end
assert(#api.pending()==0); api.tick(); assert(w.calls==0)
deps.player=function() return 'me' end; api.tick(); assert(w.calls==1)
-- Native war can take effect after the request returns. Keep its saved journal until verification.
for _,mode in ipairs({'success','failure','reload','campaign','schedule_error','schedule_rejected','verify_error'}) do
    api,w,state,deps=fixture(); d=api.raise('a','b','war','complaint')
    local callback
    deps.execute=function() w.calls=w.calls+1 end
    deps.defer=function(fn)
        if mode=='schedule_error' then error('scheduler unavailable') end
        if mode=='schedule_rejected' then return false end
        callback=fn
    end
    if mode=='verify_error' then deps.verify=function() error('interface unavailable') end end
    w.turn=23; api.tick(); assert(w.calls==1)
    if mode=='schedule_error' or mode=='schedule_rejected' then assert(d.status=='manual')
    else
        assert(d.status=='executing')
        api.tick(); assert(d.status=='executing' and w.calls==1,'in-flight call must not be treated as a reload')
        if mode=='reload' then module.new(deps).tick(); assert(d.status=='manual')
        elseif mode=='campaign' then state.data={} end
        if mode=='success' or mode=='reload' or mode=='campaign' then w.war=true end
        local callback_ok=pcall(callback)
        assert(callback_ok,'verification errors must become review states instead of escaping callback')
        if mode=='success' then assert(d.status=='executed')
        elseif mode=='failure' then assert(d.status=='failed')
        elseif mode=='verify_error' then assert(d.status=='manual')
        elseif mode=='reload' then assert(d.status=='manual')
        else assert(d.status=='executing' and #api.list()==0) end
        callback(); assert(w.calls==1)
    end
end

-- Save-safe copies preserve the exact original action descriptor without storing runtime objects.
api,w,state,deps=fixture()
local facts={action='declare_war',arguments={'a','b',false,false},source={name='parley'}}
d=api.raise('a','b','war','complaint',facts)
facts.arguments[1]='someone_else'; facts.source.name='changed'
assert(d.facts.arguments[1]=='a' and d.facts.arguments[3]==false and d.facts.source.name=='parley')
api,w,state,deps=fixture(); local cycle={}; cycle.self=cycle
assert(not api.raise('a','b','war','bad',cycle))
assert(not api.raise('a','b','war','bad',{callback=function() end}))
assert(w.notices==0)
-- Notification/discussion failure must not silently permit an unannounced war.
for _,stage in ipairs({'notify','discuss'}) do
    api,w,state,deps=fixture(); deps[stage]=function() error('delivery failed') end
    d=api.raise('a','b','war','complaint'); assert(d.status=='manual')
    w.turn=24; api.tick(); assert(w.calls==0)
end
-- A saved pending record is not proof that its notification or discussion actually completed.
for _,stage in ipairs({'notify','discuss'}) do
    for _,marker in ipairs({'attempting','absent'}) do
        api,w,state,deps=fixture(); d=api.raise('a','b','war','complaint')
        local field=stage=='notify' and 'notification' or 'discussion'
        d[field]=marker=='attempting' and 'attempting' or nil
        local notices,discussions=w.notices,w.discussions
        w.turn=23; module.new(deps).tick()
        assert(d.status=='manual' and w.calls==0,'interrupted '..stage..' must require review')
        module.new(deps).tick()
        assert(w.notices==notices and w.discussions==discussions and w.calls==0,'reload must not resend or restart mediation')
    end
end
-- Configurations without delivery callbacks have no corresponding delivery markers to require.
api,w,state,deps=fixture(); deps.notify=nil; deps.discuss=nil
d=api.raise('a','b','war','complaint'); w.turn=23; module.new(deps).tick()
assert(d.status=='executed' and w.calls==1)
-- Non-war actions use an adapter outcome verifier, never pretend that ending vassalage is necessarily war.
api,w,state,deps=fixture()
deps.verify=function(record) return record.kind=='rebellion' and w.relation.a=='independent' end
deps.execute=function() w.calls=w.calls+1; w.relation.a='independent' end
d=api.raise('a','b','rebellion','independence complaint',{action='rebel'})
w.turn=23; api.tick(); assert(d.status=='executed' and not w.war and w.calls==1)
print('Internal disputes: three player turns, mediation, deduplication, current eligibility, deferred verification and no replay passed')

-- A room/news entry is not a visible audience. Block escalation until presentation,
-- then grant three full player turns once, including a loaded test.23 complaint.
api,w,state,deps=fixture();local free=false;local shown=0
deps.present=function(record) if not free then return false end;shown=shown+1;return true end
d=api.raise('a','b','war','complaint')
w.turn=24;api.tick();assert(w.calls==0 and d.status=='pending','Unseen complaint must not escalate')
assert(api.present()==false and d.due==23)
free=true;assert(api.present() and d.presented_at==24 and d.due==27 and shown==1)
w.turn=25;module.new(deps).present();api.raise('b','a','war','again')
assert(d.due==27 and shown==1,'Presentation/load/nomination must not renew an already shown clock')
w.turn=26;api.tick();assert(w.calls==0)
w.turn=27;api.tick();assert(w.calls==1)

-- False while a native modal is pending is neither rejection nor completion.
api,w,state,deps=fixture();local finish
deps.await_result=true;deps.defer=function(fn) finish=fn end
deps.execute=function() w.calls=w.calls+1;return true end
d=api.raise('a','b','war','complaint');w.turn=23;api.tick();finish()
assert(d.status=='executing' and d.outcome=='awaiting_native_result')
api.observe();api.tick();assert(d.status=='executing' and w.calls==1)
w.war=true;api.observe();assert(d.status=='executed' and d.outcome=='verified' and w.calls==1)
finish();api.tick();assert(w.calls==1)

-- A reload only observes an issued action; it never declares again.
api,w,state,deps=fixture();deps.await_result=true;deps.defer=function(fn) finish=fn end
deps.execute=function() w.calls=w.calls+1;return true end
d=api.raise('a','b','war','complaint');w.turn=23;api.tick();finish()
restored=module.new(deps);w.war=true;restored.tick()
assert(d.status=='executed' and w.calls==1)

-- Correct test.23's false failure with native evidence, but never resurrect a settlement.
for _,status in ipairs({'failed','manual','resolved','cancelled'}) do
 api,w,state,deps=fixture();d=api.raise('a','b','war','complaint')
 d.status=status;d.outcome=status=='failed' and 'unverified' or 'interrupted_execution'
 d.execution_started_at=23;d.execution_returned=true;d.outcome_reported=true;w.war=true
 api.observe()
 assert(d.status==((status=='failed' or status=='manual') and 'executed' or status),status)
 assert(w.calls==0,'Observation must never execute native actions')
 if status=='failed' or status=='manual' then assert(not d.outcome_reported and d.corrected_outcome) end
end
-- A later turn with no positive result becomes explicit manual review, never a retry.
api,w,state,deps=fixture();deps.await_result=true;deps.defer=function(fn) finish=fn end
deps.execute=function() w.calls=w.calls+1;return true end
d=api.raise('a','b','war','complaint');w.turn=23;api.tick();finish();w.turn=24;api.tick()
assert(d.status=='manual' and d.outcome=='native_result_unconfirmed' and w.calls==1)
w.war=true;api.observe();assert(d.status=='executed' and w.calls==1)
print('Visible mediation grace and asynchronous/reloaded/native result correction passed')

api,w,state,deps=fixture();local signing=true
deps.hold=function() return signing end
d=api.raise('a','b','war','complaint');w.turn=23;api.tick()
assert(d.status=='pending' and w.calls==0,'Do not escalate while a player-confirmed settlement is being verified')
signing=false;api.tick();assert(w.calls==1,'A hold is not a permanent approval requirement')
