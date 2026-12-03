local module=dofile('gift-reactions.lua')
local turn,player=30,'player'
local state={data={},saves=0};state.save=function() state.saves=state.saves+1 end
local requests,reports,events,mutations={},{},{},0
local owners={a='recipient',b='recipient',wrong='donor'}
local dead,human={}, {player=true}
local factions={}
for _,key in ipairs({'player','donor','recipient'}) do
 factions[key]={is_human=function() return human[key] or false end,
  at_war_with=function() return true end,allied_with=function() return false end,
  diplomatic_attitude_towards=function(_,other) assert(type(other)=='string');return key=='donor' and other=='recipient' and -100 or key=='recipient' and other=='donor' and 80 or 0 end,
  is_vassal_of=function() return false end,non_aggression_pact_with=function() return false end}
end
local deps={state=state,cm={turn_number=function() return turn end,get_local_faction_name=function() return player end}}
for _,method in ipairs({'transfer_region_to_faction','treasury_mod','force_make_peace'}) do deps.cm[method]=function() mutations=mutations+1 end end
local api={live=function(k) return not dead[k] and factions[k] end,tr=function(en) return en end,
 owner_of=function(r) return owners[r] end,place_name=function(r) return 'City '..r end,label_ruler=function(k) return 'Ruler '..k end,
 report=function(k,text,other) reports[#reports+1]={key=k,text=text,other=other} end,
 on_event=function(e) events[#events+1]=e end,
 ask=function(k,prompt,cb,letter) requests[#requests+1]={key=k,prompt=prompt,cb=cb,letter=letter}; return true end}
local normal_ask=api.ask
local ctl=module.install(deps,api)
assert(not ctl.confirmed({from='donor',to='recipient',region='wrong'}),'Unconfirmed ownership cannot start reactions')
assert(not ctl.confirmed({from='player',to='recipient',region='a'}),'Human edges are outside AI correspondence')
assert(#requests==0)
local gift={id='gift1',from='donor',to='recipient',regions={'a','b'},campaign=state.data,forced=true}
assert(ctl.confirmed(gift) and gift.reaction_id and #requests==1 and requests[1].key=='donor')
assert(requests[1].letter and requests[1].prompt:find('City a',1,true) and requests[1].prompt:find('City b',1,true))
assert(requests[1].prompt:find('at_war=true',1,true) and requests[1].prompt:find('forced',1,true))
assert(requests[1].prompt:find('donor toward recipient: attitude=-100',1,true) and requests[1].prompt:find('recipient toward donor: attitude=80',1,true),'Both courts need their own factual directional attitude using faction key strings')
assert(not ctl.confirmed(gift) and #requests==1)
requests[1].cb('I have surrendered these cities under orders. Do not mistake this for affection.',{verdict='decline',gold=0})
assert(#reports==1 and reports[1].key=='donor' and reports[1].other=='recipient','Announcement must be visible before recipient answers')
assert(#requests==2 and requests[2].key=='recipient')
assert(requests[2].prompt:find('Do not mistake this for affection.',1,true) and requests[2].prompt:find('sarcasm',1,true))
requests[1].cb('Duplicate donor',{});assert(#requests==2 and #reports==1)
requests[2].cb('Your generosity is as reluctant as ever. I accept the cities.',{verdict='counter',gold=999})
assert(#reports==2 and events[1].stage=='announcement' and events[2].stage=='reply')
assert(events[2].speaker=='recipient' and events[2].regions[2]=='b')
requests[2].cb('Duplicate recipient',{});assert(#reports==2)
ctl=module.install(deps,api)
assert(not ctl.confirmed(gift) and #requests==2,'Completed exchanges cannot replay after reload')
assert(not ctl.confirmed({reaction_id=gift.reaction_id,from='donor',to='recipient',regions={'a','b'},campaign=state.data}),'Persisted reaction marker cannot replay via reconstructed payload')
local interrupted={id='gift2',from='donor',to='recipient',region='a'}
assert(ctl.confirmed(interrupted))
local old=requests[3]
ctl=module.install(deps,api)
old.cb('Old after reload',{});assert(#reports==2 and #requests==3)
assert(not ctl.confirmed(interrupted))
assert(ctl.confirmed({id='gift3',from='donor',to='recipient',region='a'}))
turn=turn+1
requests[4].cb('Late turn',{});assert(#reports==2 and #requests==4)
assert(ctl.confirmed({id='gift4',from='donor',to='recipient',region='a'}))
requests[5].cb('Delivered announcement',nil)
dead.recipient=true
requests[6].cb('Dead recipient',nil);assert(#reports==3)
dead.recipient=nil
assert(ctl.confirmed({id='gift5',from='donor',to='recipient',region='a'}))
local saved=state.data
state.data={}
requests[7].cb('Different campaign',nil);assert(#reports==3)
state.data=saved
-- Missing relations are explicit unknown facts, never an invented rivalry.
for _,f in pairs(factions) do f.at_war_with=nil;f.allied_with=nil;f.non_aggression_pact_with=nil;f.is_vassal_of=nil;f.diplomatic_attitude_towards=nil end
assert(ctl.confirmed({id='gift6',from='donor',to='recipient',region='a'}))
assert(requests[8].prompt:find('at_war=unknown',1,true) and requests[8].prompt:find('attitude=unknown',1,true))
requests[8].cb(' ',nil);assert(#reports==3 and #requests==8,'An empty sender response must not start a fabricated recipient exchange')
api.ask=function() error('Bridge offline') end
assert(ctl.confirmed({id='gift7',from='donor',to='recipient',region='a'}))
api.ask=normal_ask
-- Numeric transfer ids may be reused after reload; only the assigned reaction marker deduplicates.
local reused={id='gift1',from='donor',to='recipient',region='a'}
assert(ctl.confirmed(reused))
local latest=requests[#requests]
api.report=function() error('UI unavailable') end
latest.cb('The city is yours.',nil)
requests[#requests].cb('I see.',nil)
assert(state.data.gift_reactions.player.events[reused.reaction_id].status=='completed','Report failure cannot undo or interrupt delivered correspondence')
local changed={from='donor',to='recipient',region='a'}
assert(ctl.confirmed(changed))
latest=requests[#requests];owners.a='donor'
local count=#requests
latest.cb('Old ownership',nil);assert(#requests==count)
assert(state.data.gift_reactions.player.events[changed.reaction_id].status=='unavailable')
owners.a='recipient'
local failure={from='donor',to='recipient',region='a'}
assert(ctl.confirmed(failure))
latest=requests[#requests]
local normal_save=state.save
state.save=function() error('Save service failed') end
assert(pcall(latest.cb,'Delivered despite storage failure',nil),'Async callback failure must not escape into game gift handling')
state.save=normal_save
assert(not ctl.confirmed(failure))
assert(mutations==0 and state.saves>0)
print('Gift reactions: confirmed facts, forced/bilateral tone, sequential publication, duplicates, reload/stale/failure guards and no mutations passed')
