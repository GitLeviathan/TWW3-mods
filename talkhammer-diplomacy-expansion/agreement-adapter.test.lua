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
