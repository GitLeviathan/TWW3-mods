local adapter=dofile('bloc-mediation.lua')
local turn,own,blocked,shown=110,false,true,{}
local wars,callbacks,listeners,calls={},{},{},0
local state={data={},save=function() end,remember=function() end}
local factions={}
for _,key in ipairs({'me','morathi','hellebron'}) do
 factions[key]={is_null_interface=function() return false end,is_dead=function() return false end,
  is_human=function() return key=='me' end,is_vassal_of=function(_,other) return key~='me' and other==factions.me end,
  allied_with=function() return false end,at_war_with=function(_,other) return wars[key] and wars[key][other] or false end}
end
local cm={turn_number=function() return turn end,get_local_faction_name=function() return 'me' end,
 get_faction=function(_,k) return factions[k] end,is_local_players_turn=function() return own end,
 get_campaign_ui_manager=function() return {get_open_panel=function() return blocked and 'ally_attacked' or false end} end,
 callback=function(_,fn) callbacks[#callbacks+1]=fn end}
local core={add_listener=function(_,name,event,condition,fn,persistent) listeners[event]={condition=condition,fn=fn} end}
local chat=dofile('group-chat.lua').new({state=state,player=function() return 'me' end,now=function() return turn end,
 contacts=function() return {morathi={name='Morathi'},hellebron={name='Hellebron'}} end,
 ask=function(_,_,done) done({{key='morathi',line='My grievance'},{key='hellebron',line='My reply'}});return true end})
chat.agreements=dofile('agreement.lua').new({player=function() return 'me' end,turn=function() return turn end,
 relation=function(k) return k=='me' and 'player' or 'vassal' end,save=function() end,balance=function() return 0 end})
local ruler={tick=function() end,label_for=function(k) return k end,news_add=function() end,
 subject_for=function() return 'unrelated business' end,request_audience=function() return true end}
local actions={handlers={declare_war={run=function() calls=calls+1;return true end}}}
local vassals={rebel=function() return true end}
local ctl=adapter.install({cm=cm,core=core,state=state,ruler=ruler,chat=chat,actions=actions,vassals=vassals,
 present=function(d,request) if not d.room_id and request then assert(request()) end;shown[#shown+1]={id=d.id,due=d.due,room=d.room_id};return true end},dofile('internal-disputes.lua'))
assert(not actions.handlers.declare_war.run('morathi','hellebron'))
local d=ctl.pending()[1]
assert(d and d.due==113 and #chat.list()==1 and calls==0)
local subject,meta=ruler.subject_for('morathi')
assert(meta and meta.kind=='internal_dispute' and subject:find('hellebron',1,true),'A vassal must bring its actual grievance to the suzerain')
turn=113;ctl.tick();ruler.tick();assert(calls==0 and #shown==0,'AI turns and a modal must not consume unseen grace')
own=true;ruler.tick();assert(#shown==0,'Do not cover native diplomacy with an audience')
blocked=false;ruler.tick();assert(#shown==1 and shown[1].room==d.room_id and shown[1].due==116)
assert(d.presented_at==113 and d.due==116)
assert(chat.get(d.room_id).internal_dispute_due==116)
ruler.tick();assert(#shown==1 and #chat.list()==1)
turn=115;ctl.tick();assert(calls==0)
turn=116;ctl.tick();assert(calls==1 and d.status=='executing')
callbacks[1]();assert(d.status=='executing' and not d.outcome_reported,'No false failure behind a war confirmation modal')
ruler.tick();assert(calls==1 and d.status=='executing')
wars.morathi={[factions.hellebron]=true};wars.hellebron={[factions.morathi]=true}
assert(listeners.FactionLeaderDeclaresWar,'Observe the native declaration event')
listeners.FactionLeaderDeclaresWar.fn({});ruler.tick()
assert(d.status=='executed' and d.outcome_reported and calls==1)
assert(chat.get(d.room_id).agreement.status=='cancelled')
assert(chat.get(d.room_id).messages[#chat.get(d.room_id).messages].line:find('verified',1,true))

-- A genuine completed settlement at the deadline wins over a queued escalation.
wars={};turn=120
assert(not actions.handlers.declare_war.run('morathi','hellebron'))
local settled=ctl.pending()[1];ruler.tick();chat.get(settled.room_id).agreement.status='complete'
ruler.tick();assert(settled.status=='resolved' and calls==1,'A confirmed resolving card must close its grievance immediately')
turn=123;ctl.tick();assert(settled.status=='resolved' and calls==1)
-- A ruler with two grievances must not ask about the older AI-AI dispute when
-- the adapter explicitly summons their new personal rebellion petition.
assert(not actions.handlers.declare_war.run('morathi','hellebron'))
local requested
ruler.request_audience=function(t,k) local subject,meta=ruler.subject_for(k);requested=meta and meta.dispute_id;return k end
assert(not vassals.rebel('morathi','me',turn))
local pending=ctl.pending();assert(#pending==2 and requested==nil,'Raising a personal complaint must not invoke native UI/model effects')
ruler.tick();ruler.tick();assert(requested==pending[2].id,'Forced audience must concern the petition that requested it')
local unrelated=pending[1];local other_card=chat.get(unrelated.room_id).agreement
other_card.status='complete';other_card.revision=other_card.revision+1
other_card.terms={payments={},dispute='Unrelated cooperation',diplomacy={{kind='trade',from='morathi',to='hellebron'}},resolves_dispute=false}
ctl.tick();assert(unrelated.status=='pending','Completing an unrelated replacement card must not erase the grievance')
other_card.terms.resolves_dispute=true;ruler.tick();assert(unrelated.status=='resolved')
-- A newer resolving proposal cannot remain actionable after actual escalation.
assert(not actions.handlers.declare_war.run('morathi','hellebron'))
local expired
for _,p in ipairs(ctl.pending()) do if p.kind=='war' then expired=p;break end end
assert(expired)
local expired_room=chat.get(expired.room_id)
expired_room.agreement={revision=expired_room.internal_dispute_revision+1,status='discussion',
 terms={payments={},diplomacy={{kind='trade',from='morathi',to='hellebron'}},dispute='Settle',resolves_dispute=true}}
ruler.tick();turn=expired.due;ctl.tick();callbacks[#callbacks]();turn=turn+1;ctl.tick()
assert(expired.status~='pending' and expired_room.agreement.status~='discussion','Escalated resolving revision must not remain executable')
print('Mediation audience integration: own-turn/modal presentation, visible grace, native event confirmation and settlement passed')
