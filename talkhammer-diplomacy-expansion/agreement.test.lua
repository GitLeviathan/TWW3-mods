local module = dofile('agreement.lua')
local function fixture()
    local cash, relations, city, callbacks = {a=10000,b=10000,c=10000,me=10000}, {a='vassal',b='vassal',c='ally',me='player'}, 'a', {}
    local room, saves, transfers = {members={'a','b','c'},messages={}}, 0, 0
    local deps = {player=function() return 'me' end, relation=function(k) return relations[k] end,
        balance=function(k) return cash[k] end, owner=function() return city end,
        adjust=function(k,n) cash[k]=cash[k]+n end, transfer=function(_,k) transfers=transfers+1; city=k end,
        save=function() saves=saves+1 end, defer=function(fn) callbacks[#callbacks+1]=fn end}
    local api = module.new(deps)
    local terms = {settlement={region='grond',from='a',to='b'},payments={{from='c',to='a',amount=3000},{from='b',to='a',amount=2000}}}
    return api, room, deps, terms, cash, relations, callbacks, function() return city, transfers end
end
local api,r,d,t,cash,rel,cb,world = fixture()
assert(not api.validate(r,{payments={{from='a',amount=100}}}), 'malformed bridge amendments must not reach UI')
assert(api.propose(r,t)); local rev=r.agreement.revision
api.respond(r,rev,{{key='a',decision='refuse'},{key='b',decision='accept'}})
assert(not api.prepare(r,true), 'independent ally must consent even under an order')
api.respond(r,rev,{{key='c',decision='accept'}})
assert(api.prepare(r,true)); assert(not api.prepare(r,false))
rel.a='ally'; assert(not api.prepare(r,true)); rel.a='neutral'; assert(not api.prepare(r,true)); rel.a='vassal'
assert(api.propose(r,t)); assert(r.agreement.revision==rev+1 and not next(r.agreement.decisions))
api.respond(r,rev,{{key='c',decision='accept'}}); assert(not next(r.agreement.decisions))
api.respond(r,rev+1,{{key='a',decision='accept'},{key='b',decision='accept'},{key='c',decision='accept'}})
assert(api.execute(r,rev+1,false)); assert(not api.execute(r,rev+1,false))
assert(cash.c==7000 and cash.b==8000 and cash.a==15000)
cb[1](); assert(r.agreement.status=='complete'); local _,count=world(); assert(count==1)
api.recover(r); assert(not api.execute(r,rev+1,false)); _,count=world(); assert(count==1)

api,r,d,t,cash,rel,cb=fixture()
t.payments={{from='c',to='a',amount=6000},{from='c',to='b',amount=6000}}
assert(api.propose(r,t)); api.respond(r,1,{{key='c',decision='accept'}})
assert(not api.execute(r,1,true)); assert(cash.c==10000)
assert(not api.propose(r,{payments={{from='stranger',to='a',amount=1}}}))
assert(not api.propose(r,{payments={{from='c',to='a',amount=0/0}}}))

api,r,d,t,cash,rel,cb=fixture(); assert(api.propose(r,t)); api.respond(r,1,{{key='c',decision='accept'}})
d.transfer=function() return false end
assert(api.execute(r,1,true)); cb[1](); assert(r.agreement.status=='rolled_back')
assert(cash.a==10000 and cash.b==10000 and cash.c==10000)
assert(not api.execute(r,1,true))

api,r,d,t,cash,rel,cb=fixture(); assert(api.propose(r,t)); api.respond(r,1,{{key='c',decision='accept'}})
d.adjust=function(k,n) if n<0 then cash[k]=cash[k]+n end end
assert(api.execute(r,1,true)); assert(r.agreement.status=='manual')
assert(cash.c==7000 and cash.a==10000)
assert(not api.execute(r,1,true))

api,r,d,t,cash,rel,cb=fixture(); assert(api.propose(r,t)); api.respond(r,1,{{key='c',decision='accept'}})
assert(api.execute(r,1,true)); local restored=module.new(d); restored.recover(r)
assert(r.agreement.status=='complete' and cash.c==7000 and cash.a==15000)
cb[1](); assert(cash.c==7000)

api,r,d,t,cash,rel,cb=fixture(); assert(api.propose(r,t)); api.respond(r,1,{{key='c',decision='accept'}})
-- A save captured between debit and credit must compensate, never issue another payment.
r.agreement.status='executing'; r.agreement.journal={before={a=10000,b=10000,c=10000},expected={a=15000,b=8000,c=7000},phase='payments'}
cash.c=7000; module.new(d).recover(r)
assert(cash.c==10000 and r.agreement.status=='rolled_back')
print('agreement tests passed')
