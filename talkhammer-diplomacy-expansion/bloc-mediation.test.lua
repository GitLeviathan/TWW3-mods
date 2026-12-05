local adapter=dofile('bloc-mediation.lua')
local turn=10
local state={data={},save=function() end,remember=function(k,t,line) state_log[#state_log+1]={k,line} end}
state_log={}
local vassal={a=true,b=true};local allied={c=true};local dead={};local wars={}
local factions={}
for _,k in ipairs({'me','a','b','c','outside'}) do factions[k]={is_null_interface=function() return false end,is_dead=function() return dead[k] or false end,is_human=function() return k=='me' end,is_vassal_of=function(_,f) return f==factions.me and vassal[k] or false end,allied_with=function(_,f) return f==factions.me and allied[k] or false end,at_war_with=function(_,f) for x,g in pairs(factions) do if f==g then return wars[k..':'..x] or false end end end} end
local calls,news,audiences,generated,after,rooms={}, {},{},0,0,{}
local cm={get_faction=function(_,k) return factions[k] end,get_local_faction_name=function() return 'me' end,turn_number=function() return turn end,callback=function(_,f) f() end}
local actions={handlers={declare_war={run=function(a,b) calls[#calls+1]={'war',a,b};if not unconfirmed then wars[a..':'..b]=true end;return true,'war' end}},CONCLUDE={['break alliance']=function(a,b) calls[#calls+1]={'break',a,b};return true end}}
local parley={run=function() generated=generated+1;return 'normal' end,apply=function(out,a,b) calls[#calls+1]={out,a,b};return true end}
local vassals={rebel=function(k,me,t) calls[#calls+1]={'rebel',k,me,t};vassal[k]=nil;actions.handlers.declare_war.run(k,me);return true end}
local ruler={handle_command=function() return 'normal command' end,talk_to=function(k,text) generated=generated+1;return 'normal talk' end,label_for=function(k) return k end,news_add=function(t,s,k,who) news[#news+1]=s end,subject_for=function() return nil end,request_audience=function(t,k) local subject=ruler.subject_for(k);if subject then audiences[#audiences+1]=subject;return k end end,identity=function(k) return k end}
-- Lua local initializer closures must resolve fixture tables after declaration.
ruler.request_audience=function(t,k) local subject=ruler.subject_for(k);if subject then audiences[#audiences+1]=subject;return k end end
local chat={create=function(title,keys) local r={id=#rooms+1,title=title,members=keys,messages={}};rooms[#rooms+1]=r;return r end,get=function(id) return rooms[id] end,send=function(id,text,internal) rooms[id].prompt=internal and internal.prompt or text;return true end,agreements={propose=function(room,terms) room.agreement={status='discussion',terms=terms};return true end}}
local native={war=actions.handlers.declare_war.run,run=parley.run,apply=parley.apply,rebel=vassals.rebel,subject=ruler.subject_for}
local coredeps
local engine={new=function(d)
 coredeps=d;local items={};local api={}
 function api.pending() local out={};for _,x in ipairs(items) do if x.status=='pending' then out[#out+1]=x end end;return out end
 function api.list() return items end
 function api.settle(id) items[id].status='resolved';return true end
 function api.raise(a,b,k,reason,facts)
  for _,x in ipairs(items) do if x.from==a and x.to==b and x.kind==k then return x,false end end
  local x={id=#items+1,from=a,to=b,kind=k,reason=reason,facts=facts,raised_at=turn,due=turn+3,status='pending'};items[#items+1]=x
  if d.notify then d.notify(x) end;if d.discuss then x.room_id=d.discuss(x) end;return x,true
 end
 function api.tick() for _,x in ipairs(items) do if x.status=='pending' and turn>=x.due and d.protected(x.from,x.to) then x.status='executing';d.execute(x);x.status='complete' end end end
 return api
end}
local ctl=adapter.install({cm=cm,state=state,world={},ruler=ruler,actions=actions,parley=parley,vassals=vassals,chat=chat},engine)
local pair={a='a',b='b',kind='war',why='seeks war',stakes='known borders',after=function() after=after+1 end}
parley.run(pair,turn)
assert(generated==0 and after==1 and #calls==0,'Intercept nomination before generation/action')
assert(rooms[1] and rooms[1].title:find('a / b',1,true),'Mediation room title must name both parties')
assert(#rooms==1 and rooms[1].prompt:find('not been declared',1,true) and rooms[1].agreement.terms.dispute)
assert(rooms[1].prompt:find('known borders',1,true),'Known nominated stakes must be available to rulers as allegations, not lost')
assert(#news==1 and #state_log==2)
local agreements=dofile('agreement.lua').new({player=function() return 'me' end,relation=function(k) return vassal[k] and 'vassal' or 'ally' end,
 turn=function() return turn end,save=function() end,balance=function() return 0 end})
local real_room={members={'a','b'},internal_dispute_id=rooms[1].internal_dispute_id}
assert(agreements.propose(real_room,rooms[1].agreement.terms))
assert(agreements.prepare(real_room,true),'Suzerain must be able to arbitrate immediately during the grace period')
parley.run(pair,turn);assert(#rooms==1 and #news==1 and after==2,'Repeated nominations must not reset grace or duplicate groups')
assert(actions.handlers.declare_war.run('a','b')==false and #calls==0)
assert(parley.apply('war','a','b')==false and #calls==0)
turn=12;ctl.tick();assert(#calls==0)
turn=13;ctl.tick();assert(#calls==1 and calls[1][1]=='war','Due action is executed through exact original once')
ctl.tick();assert(#calls==1)
parley.run({a='a',b='outside',kind='war'},turn);assert(generated==1,'External autonomy unchanged')
parley.run({a='a',b='c',kind='shared_enemy'},turn);assert(generated==2,'Benign dialogue must not create grievances')
actions.handlers.declare_war.run('a','outside');assert(#calls==2)
parley.apply('cool','a','c');assert(#calls==2 and #rooms==2)
rooms[2].agreement.status='cancelled';turn=16;ctl.tick();assert(#calls==3 and calls[3][1]=='cool','Cancelling card is not settlement')
assert(vassals.rebel('b','me',turn)==false and vassal.b and #audiences==0,'Raising a petition must defer native UI/model effects')
local petition_subject=ruler.subject_for('b')
assert(petition_subject:find('rebell',1,true) and not petition_subject:find('already rebelled',1,true))
turn=18;ctl.tick();assert(vassal.b)
turn=19;ctl.tick();assert(not vassal.b and calls[#calls-1][1]=='rebel' and calls[#calls][1]=='war')
actions.CONCLUDE['break alliance']('a','c');assert(#rooms==3)
rooms[3].agreement.status='complete';turn=22;ctl.tick();assert(calls[#calls][1]~='break','Completed settlement prevents hostile replay')
assert(coredeps.protected('me','a') and coredeps.protected('a','c') and not coredeps.protected('a','outside'))
allied.c=nil;assert(not coredeps.protected('a','c'),'Recheck live bloc membership')
dead.a=true;assert(not coredeps.protected('a','me'))
print('Bloc mediation adapter: pre-generation/war/rebellion/treaty guards, grace, factual petitions, mediation and live scope passed')

-- Integrate with the persisted core, not only the wrapper fixture.
state.data={};state_log={};vassal.a=true;vassal.b=true;allied.c=true;dead={};wars={};rooms={};calls={};news={};audiences={};turn=40
parley.run=native.run;parley.apply=native.apply;vassals.rebel=native.rebel;actions.handlers.declare_war.run=native.war;ruler.subject_for=native.subject
local listener
local integration=adapter.install({cm=cm,state=state,world={},ruler=ruler,actions=actions,parley=parley,vassals=vassals,chat=chat,
 core={add_listener=function(_,name,event,condition,callback,persistent) if event=='FactionTurnStart' then listener={condition=condition,callback=callback} end;assert(persistent) end}},dofile('internal-disputes.lua'))
assert(not actions.handlers.declare_war.run('a','c'))
local complaint=integration.pending()[1]
assert(complaint and complaint.facts.action=='war' and complaint.due==43)
assert(integration.context('a'):find('No hostile action',1,true))
assert(not listener.condition({faction=function() return {name=function() return 'outside' end} end}))
assert(listener.condition({faction=function() return {name=function() return 'me' end} end}))
turn=42;listener.callback();assert(#calls==0)
-- Cancelling discussion is not a signed peace and does not erase the request.
rooms[complaint.room_id].agreement.status='cancelled'
turn=43;listener.callback();assert(#calls==1 and wars['a:c'])
assert(complaint.status=='executed')
listener.callback();assert(#calls==1)
-- Rebellion must keep vassalage intact during all three full player-turns.
assert(not vassals.rebel('b','me',turn));local rebellion=integration.pending()[1]
assert(rebellion and rebellion.kind=='rebellion' and #audiences==0 and vassal.b)
turn=45;integration.tick();assert(vassal.b)
turn=46;integration.tick();assert(not vassal.b and rebellion.status=='executed')
assert(calls[#calls-1][1]=='rebel' and calls[#calls][1]=='war')
print('Bloc mediation real-core integration: persisted facts, own-turn listener, exact 3-turn grace, cancellation and verified native rebellion/war passed')

turn=47
assert(not vassals.rebel('a','me',turn))
local petition=integration.pending()[1]
assert(petition and petition.kind=='rebellion')
assert(ruler.handle_command({cmd='unrelated',text='value'})=='normal command')
local requests_before=generated
assert(ruler.talk_to('a','/disputes')==true and generated==requests_before,'List command must not request model dialogue')
assert(news[#news]:find(tostring(petition.id),1,true))
assert(ruler.identity('a'):find('INTERNAL BLOC GRIEVANCES',1,true),'Current ruler identity must provide actual pending context')
assert(ruler.talk_to('c','/dispute resolve '..petition.id)==true and petition.status=='pending','An unrelated counterpart cannot resolve the dispute')
ruler.counterpart='a'
assert(ruler.handle_command({cmd='dispute',text='resolve '..petition.id})==true and petition.status=='resolved','Explicit suzerain arbitration settles a player-edge petition')
turn=50;integration.tick();assert(vassal.a and petition.status=='resolved')
ruler.counterpart='a'
assert(ruler.handle_command({cmd='dispute',text='resolve '..petition.id})==true and petition.status=='resolved','Repeated commands cannot resurrect a closed grievance')
assert(ruler.talk_to('a','ordinary question')=='normal talk' and generated==requests_before+1)
print('Bloc mediation commands: visible grievance context, scoped explicit arbitration, normal input pass-through and no replay passed')

-- Final outcomes must become visible after delayed verification, once only.
local deferred={};cm.callback=function(_,f) deferred[#deferred+1]=f end
turn=51;unconfirmed=true
assert(not actions.handlers.declare_war.run('c','a'))
local failed=integration.pending()[1]
ruler.counterpart='c'
assert(ruler.handle_command({cmd='dispute',text='resolve '..failed.id})==true and failed.status=='pending','Independent allies require voluntary agreement, not a suzerain command')
local before_outcome=#news
turn=54;integration.tick();assert(failed.status=='executing')
assert(#deferred==1)
deferred[1]();assert(failed.status=='executing' and #news==before_outcome,'A pending native decision is not a failure')
turn=55;integration.tick();assert(failed.status=='manual' and #news==before_outcome+1,'Unconfirmed native result needs explicit review without replay')
assert(failed.outcome_reported and rooms[failed.room_id].messages[#rooms[failed.room_id].messages].line:find('not confirmed',1,true))
assert(rooms[failed.room_id].agreement.status=='cancelled','Expired original card must not remain actionable after escalation')
local terminal_news=#news
integration.tick();deferred[1]();assert(#news==terminal_news,'Final outcome must not duplicate or replay')
print('Bloc mediation outcomes: deferred verification failure visible once, original card closed and native action not replayed')
