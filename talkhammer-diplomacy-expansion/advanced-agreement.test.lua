local module=dofile('agreement.lua')
local function fixture()
 local w={turn=10,cash={me=1000,a=1000,b=1000,c=1000},owner='enemy',wars={},calls=0,relations={me='player',a='vassal',b='vassal',c='ally'}}
 local function pair(a,b) return a<b and a..':'..b or b..':'..a end
 local d={player=function() return 'me' end,save=function() end,turn=function() return w.turn end,
 relation=function(k) return w.relations[k] end,exists=function(k) return k=='enemy' or w.relations[k]~=nil end,
 balance=function(k) return w.cash[k] end,owner=function() return w.owner end,
 adjust=function(k,n) w.cash[k]=w.cash[k]+n end,transfer=function(_,to) w.owner=to end,defer=function(fn) fn() end,
 at_war=function(a,b) return w.wars[pair(a,b)]==true end,
 peace=function(a,b) w.calls=w.calls+1; if not w.reject then w.wars[pair(a,b)]=false end end,
 war=function(a,b) w.calls=w.calls+1; if not w.reject then w.wars[pair(a,b)]=true end end,
 enemies=function(k) local out={} for _,enemy in ipairs({'me','a','b','c','enemy'}) do if w.wars[pair(k,enemy)] then out[#out+1]=enemy end end return out end}
 local r={members={'a','b','c'},messages={}}
 return module.new(d),r,w,d,pair
end
-- Ignoring condition must never pay a promised service before the event and second confirmation.
local api,r,w,d,pair=fixture()
local terms={payments={{from='me',to='a',amount=100}},condition={region='city',owner='a',by_turn=12}}
assert(api.propose(r,terms)); api.respond(r,1,{{key='a',decision='accept'}})
assert(api.execute(r,1,false)); assert(r.agreement.status=='waiting_condition' and w.cash.me==1000,'condition must arm without paying')
assert(not api.propose(r,terms),'pending conditional promise cannot be silently replaced')
module.new(d).tick(r); assert(r.agreement.status=='waiting_condition')
w.owner='a'; api.tick(r); assert(r.agreement.status=='discussion' and r.agreement.condition_fulfilled and w.cash.me==1000)
assert(api.execute(r,1,false)); assert(r.agreement.status=='complete' and w.cash.me==900)
api.tick(r); module.new(d).recover(r); assert(w.cash.me==900)
api,r,w,d,pair=fixture(); assert(api.propose(r,terms)); api.respond(r,1,{{key='a',decision='accept'}}); api.execute(r,1,false)
w.turn=13; w.owner='a'; api.tick(r); assert(r.agreement.status=='expired' and w.cash.me==1000)
-- Arbitration waits for deadline and cannot replace ally consent.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={{from='a',to='c',amount=50}},dispute='tribute',negotiation_until=12}))
api.respond(r,1,{{key='c',decision='accept'}}); local ok,why=api.prepare(r,true); assert(not ok and why=='negotiation')
w.turn=12; assert(api.prepare(r,true)); w.relations.a='ally'; assert(not api.prepare(r,true))
-- A refusing coalition member is excluded, never forced when independent.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={},diplomacy={{kind='coalition',target='enemy',members={'a','b','c'},minimum=2}}}))
api.respond(r,1,{{key='a',decision='accept'},{key='c',decision='refuse'}})
assert(not api.execute(r,1,false)); assert(w.calls==0)
assert(api.execute(r,1,true)); assert(r.agreement.status=='complete' and w.wars[pair('a','enemy')] and w.wars[pair('b','enemy')] and not w.wars[pair('c','enemy')])
module.new(d).recover(r); assert(w.calls==2)
-- Peace/reparations verify native outcome. Failure after money is terminal manual, never replayed.
api,r,w,d,pair=fixture(); w.wars[pair('a','b')]=true; w.reject=true
assert(api.propose(r,{payments={{from='a',to='b',amount=100}},diplomacy={{kind='peace',from='a',to='b'}}}))
assert(api.execute(r,1,true)); assert(r.agreement.status=='manual' and w.cash.a==900 and w.cash.b==1100)
module.new(d).recover(r); assert(w.calls==1 and w.cash.a==900)
api,r,w,d,pair=fixture(); w.wars[pair('a','b')]=true
assert(api.propose(r,{payments={},diplomacy={{kind='peace',from='a',to='b'}}})); assert(api.execute(r,1,true)); assert(r.agreement.status=='complete' and not w.wars[pair('a','b')])
-- Protection survives replacement and only an explicit response confirmation starts war.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={},diplomacy={{kind='protection',from='a',to='c',turns=3}}}))
api.respond(r,1,{{key='c',decision='accept'}}); assert(api.execute(r,1,true)); assert(#r.protections==1 and w.calls==0)
w.wars[pair('c','enemy')]=true; api.tick(r,{attacker='c'}); assert(r.agreement.status=='complete','own aggression cannot trigger a guarantee')
w.wars[pair('c','enemy')]=false; api.tick(r); w.wars[pair('c','enemy')]=true
api.tick(r,{attacker='enemy'}); assert(r.agreement.status=='discussion' and r.agreement.protection_response and w.calls==0)
assert(api.execute(r,r.agreement.revision,true)); assert(w.wars[pair('a','enemy')] and w.calls==1)
api.tick(r); assert(r.agreement.status=='complete' and w.calls==1)
-- Malformed diplomacy and impossible targets cannot reach player confirmation.
api,r,w,d,pair=fixture()
assert(not api.propose(r,{payments={},diplomacy={{kind='coalition',target='a',members={'a'},minimum=1}}}))
assert(not api.propose(r,{payments={},diplomacy={{kind='protection',from='a',to='c',turns=0}}}))
assert(not api.propose(r,{payments={},condition={region='city',owner='a',by_turn=0/0}}))
print('Advanced agreements passed: condition, deadline, arbitration, coalition, peace/reparations, protection, reload')
-- A pure dispute can open negotiations, but resolution still needs claimant consent or lawful arbitration.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={},dispute='The border claim',negotiation_until=12}),'a dispute need not already contain compensation')
assert(not api.execute(r,1,false)); w.turn=12
assert(not api.execute(r,1,true),'an ally claimant remains voluntary')
api.respond(r,1,{{key='c',decision='accept'}})
assert(api.execute(r,1,true) and r.agreement.status=='complete')
-- A changed diplomatic outcome while a transfer is pending must never be reported complete.
api,r,w,d,pair=fixture(); w.owner='a'; w.wars[pair('a','b')]=true
local pending; d.defer=function(fn) pending=fn end
assert(api.propose(r,{settlement={region='city',from='a',to='b'},payments={},diplomacy={{kind='peace',from='a',to='b'}}}))
assert(api.execute(r,1,true)); w.wars[pair('a','b')]=true; pending()
assert(r.agreement.status=='manual','completion rechecks the diplomatic result')
-- A protection response loses authority when its guarantee expires or the threat ends.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={},diplomacy={{kind='protection',from='a',to='c',turns=3}}}))
api.respond(r,1,{{key='c',decision='accept'}}); api.execute(r,1,true)
w.wars[pair('c','enemy')]=true; api.tick(r,{attacker='enemy'})
w.wars[pair('c','enemy')]=false
assert(not api.execute(r,r.agreement.revision,true),'resolved threat must not start a fresh war')
w.wars[pair('c','enemy')]=true; w.turn=13; api.tick(r)
assert(r.agreement.status=='expired' and not api.execute(r,r.agreement.revision,true))
-- A future capture may promise that same settlement, but cash and current consent are checked after capture.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={{from='c',to='a',amount=100}},settlement={region='city',from='a',to='b'},condition={region='city',owner='a',by_turn=12}}))
api.respond(r,1,{{key='c',decision='accept'}}); assert(api.execute(r,1,true))
w.owner='a'; api.tick(r); w.cash.c=0; assert(not api.execute(r,1,true) and w.owner=='a')
w.cash.c=1000; w.relations.a='ally'; assert(not api.execute(r,1,true) and w.cash.c==1000)
-- The event deadline does not erase an earned reward while the player reviews it.
api,r,w,d,pair=fixture()
assert(api.propose(r,terms)); api.respond(r,1,{{key='a',decision='accept'}}); api.execute(r,1,false)
w.turn=12; w.owner='a'; api.tick(r)
w.turn=13; api.tick(r)
assert(r.agreement.status=='discussion' and api.execute(r,1,false) and w.cash.me==900,
    'A condition fulfilled on time must remain confirmable after its event deadline')
-- Protected aggression must not turn a later unrelated declaration into a defensive obligation.
api,r,w,d,pair=fixture()
assert(api.propose(r,{payments={},diplomacy={{kind='protection',from='a',to='c',turns=10}}}))
api.respond(r,1,{{key='c',decision='accept'}}); api.execute(r,1,true)
w.wars[pair('c','enemy')]=true; api.tick(r,{attacker='c'})
api.tick(r,{attacker='enemy'})
assert(r.agreement.status=='complete','An unrelated enemy declaration must not convert protected aggression into an attack')
-- Peace clears the old-war baseline so a fresh later attack can trigger the still-active guarantee.
w.wars[pair('c','enemy')]=false; api.tick(r)
w.wars[pair('c','enemy')]=true; api.tick(r,{attacker='enemy'})
assert(r.agreement.protection_response and r.agreement.status=='discussion','A fresh attack after peace must trigger protection')
