local module=dofile('agreement.lua')
-- Journal text is shipped as UTF-8; mixed source encodings corrupt Russian history.
local source_file=assert(io.open('agreement.lua','rb'))
local source=source_file:read('*a'); source_file:close()
local i=1
while i<=#source do
 local b=source:byte(i)
 local n=b<128 and 1 or b>=194 and b<=223 and 2 or b>=224 and b<=239 and 3 or b>=240 and b<=244 and 4
 assert(n and i+n-1<=#source,'agreement source must be strict UTF-8')
 for j=1,n-1 do local c=source:byte(i+j); assert(c>=128 and c<=191,'agreement source must be strict UTF-8') end
 local second=source:byte(i+1)
 assert(not (b==224 and second<160 or b==237 and second>159 or b==240 and second<144 or b==244 and second>143),'agreement source must be strict UTF-8')
 i=i+n
end
local city,callbacks,notes,events,tracked='a',{},{},{},nil
local cash={me=10000,a=10000,b=10000}
local state={data={},save=function() end,remember=function(k,_,text) notes[k]=text end}
local reject=true
local cm={get_local_faction_name=function() return 'me' end,turn_number=function() return 80 end,
    get_faction=function(_,k) return {is_null_interface=function() return false end,is_dead=function() return false end,
        treasury=function() return cash[k] end} end,
    get_region=function() return {is_null_interface=function() return false end,is_abandoned=function() return false end,
        owning_faction=function() return {name=function() return city end} end} end,
    treasury_mod=function(_,k,n) cash[k]=cash[k]+n end,
    transfer_region_to_faction=function(_,_,to) if not reject then city=to end end,
    callback=function(_,fn) callbacks[#callbacks+1]=fn end}
local chronicle={begin_settlement_gift=function(s) tracked=s end,
    finish_settlement_gift=function(s,ok) assert(s==tracked and not ok); tracked=nil end,
    add=function(kind,from,to,region) events[#events+1]={kind,from,to,region} end}
local api=module.install({cm=cm,state=state,chronicle=chronicle,language=function() return 'en' end,
    ruler={label_for=function(k) return k end},world={name_of=function(k) return k end}},
    function() return {a={relation='vassal'},b={relation='vassal'}} end)
local room={title='Test',id=1,members={'a','b'},messages={}}
local terms={settlement={region='grond',from='a',to='b'},payments={{from='b',to='a',amount=500}}}
assert(api.propose(room,terms)); assert(api.execute(room,1,true)); callbacks[1]()
assert(room.agreement.status=='rolled_back' and cash.a==10000 and cash.b==10000)
assert(not tracked,'A rejected transfer must release chronicle suppression')
reject=false
assert(api.propose(room,terms)); assert(api.execute(room,2,true)); callbacks[2]()
assert(room.agreement.status=='complete' and city=='b' and cash.a==10500 and cash.b==9500)
assert(#events==1 and events[1][1]=='settlement_agreement' and notes.a:find('ordered',1,true) and notes.b)
-- A callback from a previous loaded campaign cannot mutate its replacement.
city='a'; assert(api.propose(room,terms)); assert(api.execute(room,3,true))
local old=state.data; state.data={}; callbacks[3]()
assert(room.agreement.status=='executing'); state.data=old
api.recover(room); assert(room.agreement.status=='complete' and cash.b==9000)
print('Agreement campaign adapter: refunds, chronicle, memories and campaign isolation passed')
-- Native treaty adapter must observe the real war result and current suzerain relationship.
local war=true
cm.force_make_peace=function(_,from,to) assert(from=='a' and to=='b'); war=false end
cm.force_declare_war=function(_,from,to,invite,chain) assert(from=='a' and to=='b' and invite==false and chain==false); war=true end
local old_faction=cm.get_faction
cm.get_faction=function(self,k)
 local f=old_faction(self,k)
 f.at_war_with=function(_,other) return war end
 f.is_vassal_of=function() return k~='me' end
 f.allied_with=function() return false end
 f.name=function() return k end
 f.factions_at_war_with=function() return {num_items=function() return 0 end} end
 return f
end
assert(api.propose(room,{payments={},diplomacy={{kind='peace',from='a',to='b'}}}))
assert(api.execute(room,4,true)); assert(room.agreement.status=='complete' and not war,'native peace must be called and verified')
assert(api.propose(room,{payments={},diplomacy={{kind='coalition',target='b',members={'a'},minimum=1}}}))
assert(api.execute(room,5,true)); assert(room.agreement.status=='complete' and war)
local current_turn=80; cm.turn_number=function() return current_turn end
assert(api.propose(room,{payments={{from='a',to='b',amount=1}},condition={region='grond',owner='a',by_turn=81}}))
assert(api.execute(room,6,true)); current_turn=82; api.tick(room); assert(room.agreement.status=='expired')
print('Native diplomacy adapter passed')
-- Missing native diplomacy must be rejected before reparations leave the treasury.
cm.force_make_peace=nil
local cash_before=cash.a
assert(api.propose(room,{payments={{from='a',to='b',amount=10}},diplomacy={{kind='peace',from='a',to='b'}}}))
assert(not api.execute(room,7,true) and cash.a==cash_before,'missing native method must not spend reparations')
cm.force_make_peace=function() war=false end; cm.force_declare_war=nil
assert(api.propose(room,{payments={{from='a',to='b',amount=10}},diplomacy={{kind='coalition',target='b',members={'a'},minimum=1}}}))
assert(not api.execute(room,8,true) and cash.a==cash_before,'missing war method must not pass through peace capability')
-- A free gift ordered through the group must notify both courts only after native verification.
local gift_reactions={}
local grouped=module.install({cm=cm,state=state,chronicle=chronicle,language=function() return 'en' end,
    ruler={label_for=function(k) return k end,notify_settlement_gift=function(gift) gift_reactions[#gift_reactions+1]=gift end},
    world={name_of=function(k) return k end}},function() return {a={relation='vassal'},b={relation='vassal'}} end)
local free={id=2,title='Free gift',members={'a','b'},messages={}}
city='a'; assert(grouped.propose(free,{settlement={region='grond',from='a',to='b'},payments={}}))
assert(grouped.execute(free,1,true) and #gift_reactions==0)
callbacks[#callbacks]()
assert(#gift_reactions==1 and gift_reactions[1].forced and gift_reactions[1].from=='a','Confirmed free group gift must trigger a reaction with the ordered context')
grouped.recover(free); assert(#gift_reactions==1)
-- Installed game script APIs use faction interfaces for bilateral readers and faction keys for force calls.
local trade,nap=false,false
local trade_calls,nap_calls=0,0
local native_faction=cm.get_faction
cm.get_faction=function(self,k)
 local f=native_faction(self,k)
 f.trade_agreement_with=function(_,other) assert(other.name()=='b'); return trade end
 f.non_aggression_pact_with=function(_,other) assert(other.name()=='b'); return nap end
 return f
end
cm.force_make_trade_agreement=function(_,from,to) assert(from=='a' and to=='b'); trade_calls=trade_calls+1; trade=true end
cm.force_non_aggression_pact=function(_,from,to) assert(from=='a' and to=='b'); nap_calls=nap_calls+1; nap=true end
war=false
local treaty_terms={payments={},diplomacy={{kind='trade',from='a',to='b'},{kind='non_aggression',from='a',to='b'}},commitments={{from='a',to='b',text='Exchange magical lore'}}}
assert(api.propose(room,treaty_terms)); assert(api.execute(room,room.agreement.revision,true))
assert(room.agreement.status=='complete' and trade and nap and trade_calls==1 and nap_calls==1)
assert(notes.a:find('Exchange magical lore',1,true),'completed roleplay commitments must enter memory without synthetic bonuses')
api.recover(room); assert(trade_calls==1 and nap_calls==1)
-- Unavailable native capability must fail before compensation; reader failure must not imply absence.
cm.force_make_trade_agreement=nil
local payable={payments={{from='a',to='b',amount=10}},diplomacy={{kind='trade',from='a',to='b'}}}
cash_before=cash.a
assert(api.propose(room,payable)); assert(not api.execute(room,room.agreement.revision,true) and cash.a==cash_before)
cm.force_make_trade_agreement=function() trade_calls=trade_calls+1 end
cm.get_faction=function(self,k) local f=native_faction(self,k); f.trade_agreement_with=function() error('reader unavailable') end; return f end
assert(api.propose(room,payable)); assert(not api.execute(room,room.agreement.revision,true) and trade_calls==1 and cash.a==cash_before)
-- Native completion can arrive on the next campaign tick; neither callback nor reload repeats the force call.
cm.get_faction=function(self,k) local f=native_faction(self,k); f.trade_agreement_with=function() return trade end; return f end
trade=false
assert(api.propose(room,payable)); assert(api.execute(room,room.agreement.revision,true))
assert(room.agreement.status=='executing' and trade_calls==2)
trade=true; callbacks[#callbacks](); assert(room.agreement.status=='complete')
api.recover(room); assert(trade_calls==2 and cash.a==cash_before-10)
print('Native trade/NAP adapter: bilateral state, capabilities, promises, deferred verification passed')
local russian=module.install({cm=cm,state=state,language=function() return 'ru' end,
 ruler={label_for=function(k) return k end},world={name_of=function(k) return k end}},
 function() return {a={relation='vassal'},b={relation='vassal'}} end)
room.internal_dispute_id=1
assert(russian.propose(room,{payments={},commitments={{from='a',to='b',text='Lore exchange'}},dispute='Border',resolves_dispute=true}))
assert(russian.execute(room,room.agreement.revision,true))
assert(notes.a:find('Обещание: ',1,true) and notes.a:find('Урегулирование спора: ',1,true),'Russian journal labels must remain readable UTF-8')
