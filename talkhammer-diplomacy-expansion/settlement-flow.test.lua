-- Integrates real group lifecycle, agreement engine and delayed-hostility adapter.
local turn,hostile=113,0
local state={data={},save=function() end,remember=function() end}
local factions={}
for _,k in ipairs({'me','elspeth','khalida'}) do
 factions[k]={is_null_interface=function() return false end,is_dead=function() return false end,
 is_human=function() return k=='me' end,is_vassal_of=function(_,f) return k~='me' and f==factions.me end,
 allied_with=function() return false end,at_war_with=function() return false end}
end
local cm={turn_number=function() return turn end,get_local_faction_name=function() return 'me' end,
 get_faction=function(_,k) return factions[k] end,is_local_players_turn=function() return true end,
 get_campaign_ui_manager=function() return {get_open_panel=function() return false end} end}
local ruler={tick=function() end,news_add=function() end,label_for=function(k) return k end}
local requests,callbacks={},{}
local native={trade=false,non_aggression=false,trade_calls=0,nap_calls=0,delayed=false}
local agreement=dofile('agreement.lua').new({player=function() return 'me' end,turn=function() return turn end,
 relation=function(k) return k=='me' and 'player' or 'vassal' end,save=state.save,balance=function() return 1000 end,
 at_war=function() return false end,treaty=function(kind) return native[kind] end,
 trade=function() native.trade_calls=native.trade_calls+1;if not native.delayed then native.trade=true end end,
 non_aggression=function() native.nap_calls=native.nap_calls+1;native.non_aggression=true end,
 defer=function(fn) callbacks[#callbacks+1]=fn end})
local chat=dofile('group-chat.lua').new({state=state,player=function() return 'me' end,now=function() return turn end,
 contacts=function() return {elspeth={name='Elspeth'},khalida={name='Khalida'}} end,agreements=agreement,
 language=function() return 'ru' end,ask=function(_,_,done) requests[#requests+1]=done;return true end,timeout=function() end})
local parley={apply=function() hostile=hostile+1;return true end}
local ctl=dofile('bloc-mediation.lua').install({cm=cm,state=state,ruler=ruler,chat=chat,parley=parley,
 present=function() return true end},dofile('internal-disputes.lua'))
local function package()
 return {payments={},dispute='Elspeth and Khalida settle their border grievance',resolves_dispute=true,
 diplomacy={{kind='trade',from='elspeth',to='khalida'},{kind='non_aggression',from='elspeth',to='khalida'}},
 commitments={{from='elspeth',to='khalida',text='Share knowledge without a gameplay bonus'},
 {from='khalida',to='elspeth',text='Exchange envoys for future disputes'}}}
end
local function replies(revision)
 return {{key='elspeth',line='I accept these complete terms',decision='accept',decision_revision=revision},
 {key='khalida',line='I accept the same complete terms',decision='accept',decision_revision=revision}}
end
assert(not parley.apply('cool','elspeth','khalida'))
local d=ctl.pending()[1];local room=chat.get(d.room_id);ruler.tick()
requests[1]({{key='elspeth',line='Let us trade and respect our borders',decision='none'},
 {key='khalida',line='I support cooperation and envoys',decision='none'}})
assert(room.agreement.revision==1 and not next(room.agreement.decisions) and hostile==0)
assert(chat.formalize(room.id));requests[2](replies(1),package())
assert(room.agreement.revision==2 and room.agreement.terms.resolves_dispute)
assert(not next(room.agreement.decisions),'Positive draft replies must not sign a newly created revision')
assert(not agreement.prepare(room,false) and native.trade_calls==0)
assert(chat.discuss(room.id),'Reviewing the new card requires an explicit consent request')
requests[3](replies(2))
assert(agreement.prepare(room,false) and not native.trade,'Preparing/accepting cannot create the treaty')
assert(agreement.execute(room,2,false))
assert(native.trade and native.non_aggression and room.agreement.status=='complete')
ruler.tick();assert(d.status=='resolved' and d.outcome_reported and room.internal_dispute_terminal=='resolved')
turn=d.due;ctl.tick();chat.list();assert(hostile==0 and native.trade_calls==1 and native.nap_calls==1)
assert(not agreement.execute(room,2,false),'Confirmed settlement must not execute twice')

-- The deadline cannot race a player-confirmed settlement awaiting native state.
assert(not parley.apply('cool','elspeth','khalida'))
local waiting=ctl.pending()[1];local second=chat.get(waiting.room_id);ruler.tick()
requests[4]({{key='elspeth',line='Please mediate',decision='none'},{key='khalida',line='Let us settle',decision='none'}})
assert(chat.formalize(second.id));requests[5](replies(1),package());assert(chat.discuss(second.id));requests[6](replies(2))
native.trade=false;native.non_aggression=false;native.delayed=true
assert(agreement.execute(second,2,false) and second.agreement.status=='executing')
turn=waiting.due;ctl.tick();assert(waiting.status=='pending' and hostile==0,'Confirmed native settlement verification holds escalation')
native.trade=true;callbacks[1]();ruler.tick()
assert(second.agreement.status=='complete' and waiting.status=='resolved' and hostile==0)
assert(native.trade_calls==2 and native.nap_calls==2)
print('Elspeth/Khalida flow: stored dialogue -> formal terms -> fresh consent -> confirmed native treaties -> grievance cancelled, including deadline race passed')
