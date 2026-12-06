local groups=dofile('group-chat.lua')
local state={data={},save=function() end}
local calls={}
local engine=dofile('agreement.lua').new({player=function() return 'me' end,
    relation=function(k) return k=='me' and 'player' or 'vassal' end,
    balance=function() return 10000 end,owner=function() return 'a' end,save=state.save})
local chat=groups.new({state=state,player=function() return 'me' end,contacts=function() return {a=true,b=true} end,
    now=function() return 115 end,timeout=function() end,agreements=engine,
    ask=function(room,_,finish)
        calls[#calls+1]={finish=finish,post=room.messages[#room.messages]};return true
    end})
local room=assert(chat.create('Council',{'a','b'}))
local function package(n) return {payments={{from='a',to='b',amount=n}}} end
local function answers(rev)
    return {{key='a',line='Я согласна.',decision='accept',decision_revision=rev},
        {key='b',line='Мне это невыгодно.',decision='refuse',decision_revision=rev}}
end

assert(chat.send(room.id,'Обсудим объединение.'))
calls[1].finish(answers(0),package(100))
assert(not room.agreement and not room.amendment,'Ordinary dialogue never creates a card from an unsolicited model proposal')
assert(#calls==1 and #room.messages==3,'Dialogue remains a single conversational round')
assert(engine.propose(room,package(100)))
local original=room.agreement
assert(chat.send(room.id,'Да, обсудим другие условия.'))
calls[2].finish(answers(1),package(500))
assert(room.agreement==original and not next(original.decisions) and not room.amendment,
    'Ordinary speech cannot alter the saved package or register consent')

assert(chat.discuss(room.id));assert(calls[3].post.system_kind=='consent')
calls[3].finish(answers(1),package(600))
assert(original.decisions.a=='accept' and original.decisions.b=='refuse','Only explicit consent requests record revision-bound decisions')
assert(original.terms.payments[1].amount==100 and not room.amendment,'Consent requests cannot rewrite conditions')
assert(#calls==3,'Consent requests never recurse into another request')

assert(chat.formalize(room.id));assert(calls[4].post.system_kind=='draft')
calls[4].finish(answers(1),package(200))
assert(room.agreement~=original and room.agreement.revision==2 and room.agreement.terms.payments[1].amount==200,
    'Explicit Draft terms replaces the reviewed package with one new revision')
assert(not next(room.agreement.decisions) and not room.amendment,'Drafting resets consent and never treats drafting replies as signatures')
assert(#calls==4 and not chat.pending(room.id),'Drafting does not automatically request consent')

local valid=room.agreement
valid.decisions.a='accept'
assert(chat.formalize(room.id));calls[5].finish(answers(2),package(-1))
assert(room.agreement==valid and valid.decisions.a=='accept' and room.agreement_error,
    'Invalid drafts preserve the prior valid card and its consent')
assert(chat.formalize(room.id));calls[6].finish({},nil)
assert(room.agreement==valid and room.agreement_error,'An empty draft cannot silently clear the current package')

room.amendment=package(300)
assert(chat.adopt(room.id))
assert(room.agreement.revision==3 and room.agreement.terms.payments[1].amount==300 and #calls==6,
    'Legacy amendment adoption remains explicit and does not start automatic discussion')
assert(chat.discuss(room.id))
assert(engine.propose(room,package(400)))
local changed=room.agreement
calls[7].finish(answers(3),package(800))
assert(room.agreement==changed and not next(changed.decisions),'Stale consent cannot affect a replacement revision')
print('Group modes: dialogue isolation, explicit draft/consent, invalid preservation and no automatic request chains passed')
