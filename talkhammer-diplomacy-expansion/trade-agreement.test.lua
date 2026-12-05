local module=dofile('agreement.lua')
local function fixture()
 local w={cash={me=1000,a=1000,b=1000},war=false,trade=false,non_aggression=false,calls={},pending={}}
 local d={player=function() return 'me' end,save=function() end,relation=function(k) return k=='me' and 'player' or 'ally' end,
 balance=function(k) return w.cash[k] end,adjust=function(k,n) w.cash[k]=w.cash[k]+n end,
 owner=function() return 'a' end,at_war=function() return w.war end,
 peace=function() w.calls[#w.calls+1]='peace'; w.war=false end,war=function() w.war=true end,
 treaty=function(kind) if w.unavailable then return nil end return w[kind] end,
 trade=function() w.calls[#w.calls+1]='trade'; if not w.delayed then w.trade=true end end,
 non_aggression=function() w.calls[#w.calls+1]='non_aggression'; if not w.reject then w.non_aggression=true end end,
 defer=function(fn) w.pending[#w.pending+1]=fn end}
 local r={members={'a','b'},messages={},internal_dispute_id=1}
 return module.new(d),r,w,d
end
local function accept(api,r) api.respond(r,r.agreement.revision,{{key='a',decision='accept'},{key='b',decision='accept'}}) end
local function treaties() return {payments={},diplomacy={{kind='trade',from='a',to='b'},{kind='non_aggression',from='a',to='b'}}} end
local api,r,w,d=fixture()
assert(api.propose(r,treaties()),'native trade/NAP terms must normalize')
assert(r.agreement.terms.diplomacy[1].turns==0 and r.agreement.terms.resolves_dispute==false and #r.agreement.terms.commitments==0)
assert(not api.execute(r,1,false) and #w.calls==0,'all treaty parties need consent')
accept(api,r); assert(api.execute(r,1,false)); assert(r.agreement.status=='complete' and w.trade and w.non_aggression and #w.calls==2)
module.new(d).recover(r); assert(#w.calls==2)
-- Promises affect consent and remain roleplay only; explicit settlement includes all grievance parties.
api,r,w,d=fixture()
assert(api.propose(r,{payments={},commitments={{from='me',to='a',text='Share magical knowledge'}},dispute='Border claim',resolves_dispute=true}))
assert(r.agreement.affected.b,'resolution must include the other claimant')
api.respond(r,1,{{key='a',decision='accept'}}); assert(not api.execute(r,1,false))
accept(api,r); assert(api.execute(r,1,false) and r.agreement.status=='complete' and w.cash.me==1000 and #w.calls==0)
assert(r.agreement.terms.commitments[1].text=='Share magical knowledge')
for _,t in ipairs({{payments={},commitments={{from='a',to='outside',text='X'}}},{payments={},commitments={{from='a',to='b',text='  '}}},{payments={},resolves_dispute='yes',dispute='X'},{payments={},resolves_dispute=true,dispute=' '},{payments={},diplomacy={{kind='trade',from='a',to='b',turns=3}}}}) do assert(not api.validate(r,t),'invalid formal terms rejected') end
r.internal_dispute_id=nil; assert(not api.validate(r,{payments={},resolves_dispute=true,dispute='X'}))
-- Capability and wartime contradictions are rejected before payments/native changes.
api,r,w,d=fixture(); w.unavailable=true
local t=treaties(); t.payments={{from='a',to='b',amount=10}}
assert(api.propose(r,t)); accept(api,r); assert(not api.execute(r,1,false) and w.cash.a==1000)
api,r,w,d=fixture(); w.war=true
assert(api.propose(r,treaties())); accept(api,r); assert(not api.execute(r,1,false) and #w.calls==0)
t=treaties(); table.insert(t.diplomacy,1,{kind='peace',from='a',to='b'})
assert(api.propose(r,t)); accept(api,r); assert(api.execute(r,2,false) and r.agreement.status=='complete' and w.calls[1]=='peace')
api,r,w,d=fixture(); t=treaties(); t.diplomacy[#t.diplomacy+1]={kind='coalition',target='b',members={'a'},minimum=1}
assert(not api.propose(r,t),'trade and war on the same pair are contradictory')
-- A deferred result can finish once, reload observes but never replays uncertain calls.
api,r,w,d=fixture(); w.delayed=true
assert(api.propose(r,{payments={},diplomacy={{kind='trade',from='a',to='b'}}})); accept(api,r); assert(api.execute(r,1,false))
assert(r.agreement.status=='executing' and #w.pending==1 and #w.calls==1)
w.trade=true; w.pending[1](); assert(r.agreement.status=='complete'); module.new(d).recover(r); assert(#w.calls==1)
api,r,w,d=fixture(); w.delayed=true
assert(api.propose(r,treaties())); accept(api,r); api.execute(r,1,false)
module.new(d).recover(r); assert(r.agreement.status=='manual' and #w.calls==1)
w.trade=true; w.pending[1](); assert(r.agreement.status=='manual' and #w.calls==1,'stale callback cannot resume recovered manual card')
-- Partial native success and paid compensation stay visible; no fictional refund.
api,r,w,d=fixture(); w.reject=true; t=treaties(); t.payments={{from='a',to='b',amount=10}}
assert(api.propose(r,t)); accept(api,r); api.execute(r,1,false)
assert(r.agreement.status=='executing'); w.pending[1]()
assert(r.agreement.status=='manual' and w.trade and w.cash.a==990 and w.cash.b==1010 and #w.calls==2)
module.new(d).recover(r); assert(#w.calls==2)
print('Trade agreement: native verification, consent, commitments, resolution, deferred/reload, partial failure passed')
-- A treaty already active before confirmation still must be active at delayed transfer verification.
api,r,w,d=fixture(); w.trade=true
local owner='a'; d.owner=function() return owner end; d.transfer=function(_,to) owner=to end
assert(api.propose(r,{payments={},settlement={region='city',from='a',to='b'},diplomacy={{kind='trade',from='a',to='b'}}}))
accept(api,r); assert(api.execute(r,1,false)); w.trade=false; w.pending[1]()
assert(r.agreement.status=='manual','preexisting treaty must be rechecked at final verification')
-- Loading between two native treaties must never issue the unattempted second treaty.
api,r,w,d=fixture(); w.delayed=true
assert(api.propose(r,treaties())); accept(api,r); api.execute(r,1,false); w.trade=true
module.new(d).recover(r)
assert(r.agreement.status=='manual' and #w.calls==1 and not w.non_aggression)
w.pending[1](); assert(#w.calls==1)
-- Loading after a single delayed treaty became real can certify it without calling native again.
api,r,w,d=fixture(); w.delayed=true
assert(api.propose(r,{payments={},diplomacy={{kind='trade',from='a',to='b'}}})); accept(api,r); api.execute(r,1,false); w.trade=true
module.new(d).recover(r); assert(r.agreement.status=='complete' and #w.calls==1)
w.pending[1](); assert(#w.calls==1)
-- A reversing list order still executes explicit peace first, then treaties.
api,r,w,d=fixture(); w.war=true; t=treaties(); t.diplomacy[#t.diplomacy+1]={kind='peace',from='b',to='a'}
assert(api.propose(r,t)); accept(api,r); api.execute(r,1,false)
assert(r.agreement.status=='complete' and w.calls[1]=='peace' and w.calls[2]=='trade')
-- Old save terms missing the added fields still complete normally.
api,r,w,d=fixture(); assert(api.propose(r,{payments={{from='a',to='b',amount=5}}})); r.agreement.terms.commitments=nil; r.agreement.terms.resolves_dispute=nil
accept(api,r); assert(api.execute(r,1,false) and r.agreement.status=='complete' and w.cash.a==995)
-- A war starting after preflight must not authorize the native treaty call.
api,r,w,d=fixture(); d.adjust=function(k,n) w.cash[k]=w.cash[k]+n; w.war=true end
assert(api.propose(r,{payments={{from='a',to='b',amount=10}},diplomacy={{kind='trade',from='a',to='b'}}})); accept(api,r); api.execute(r,1,false)
assert(r.agreement.status=='manual' and #w.calls==0,'native treaty must recheck peace immediately before invocation')
-- Legacy interrupted journals have no full operation plan, so a subset cannot certify the package.
api,r,w,d=fixture(); w.delayed=true
assert(api.propose(r,treaties())); accept(api,r); api.execute(r,1,false); w.trade=true; r.agreement.journal.planned_operations=nil
module.new(d).recover(r)
assert(r.agreement.status=='manual' and #w.calls==1,'legacy diplomacy journal without full plan must remain manual')
-- A linked grievance which already escalated cannot be settled by a later card.
api,r,w,d=fixture()
local resolving={payments={},dispute='Border claim',resolves_dispute=true,commitments={{from='a',to='b',text='Respect the border'}}}
assert(api.propose(r,resolving)); accept(api,r); r.internal_dispute_terminal='executed'
local ok,why=api.prepare(r,false)
assert(not ok and why=='dispute_closed','closed grievance must block confirmation')
assert(not api.execute(r,1,false) and #w.calls==0)
api,r,w,d=fixture(); r.internal_dispute_terminal='executed'
ok,why=api.propose(r,resolving)
assert(not ok and why=='dispute_closed','closed grievance must block a new resolving revision')
assert(api.propose(r,treaties()),'a closed grievance does not prevent unrelated diplomacy')
-- A pending native result can be factual without falsely reporting dispute resolution.
api,r,w,d=fixture(); w.delayed=true
local resolving_trade={payments={{from='a',to='b',amount=10}},dispute='Border',resolves_dispute=true,diplomacy={{kind='trade',from='a',to='b'},{kind='non_aggression',from='a',to='b'}}}
assert(api.propose(r,resolving_trade)); accept(api,r); api.execute(r,1,false)
r.internal_dispute_terminal='executed'; w.trade=true; w.pending[1]()
assert(r.agreement.status=='manual' and #w.calls==1 and w.cash.a==990,'terminal change must stop remaining native calls and retain partial facts')
api,r,w,d=fixture(); w.delayed=true
assert(api.propose(r,{payments={},dispute='Border',resolves_dispute=true,diplomacy={{kind='trade',from='a',to='b'}}})); accept(api,r); api.execute(r,1,false)
r.internal_dispute_terminal='executed'; w.trade=true; module.new(d).recover(r)
assert(r.agreement.status=='manual' and #w.calls==1,'reload must not certify settlement after escalation')
-- Even an in-flight promise-only card cannot finish complete if escalation occurs during payment.
api,r,w,d=fixture(); d.adjust=function(k,n) w.cash[k]=w.cash[k]+n; r.internal_dispute_terminal='executed' end
assert(api.propose(r,{payments={{from='a',to='b',amount=10}},dispute='Border',resolves_dispute=true})); accept(api,r); api.execute(r,1,false)
assert(r.agreement.status=='manual' and w.cash.a==990)
