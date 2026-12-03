local module=dofile('agreement.lua')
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
