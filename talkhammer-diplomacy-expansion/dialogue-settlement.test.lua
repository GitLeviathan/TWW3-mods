local groups=dofile('group-chat.lua')
local function fixture()
    local calls={}
    local state={data={},save=function() end}
    local agreement=dofile('agreement.lua').new({player=function() return 'me' end,
        relation=function(k) return k=='me' and 'player' or 'vassal' end,
        balance=function() return 10000 end,owner=function() return 'a' end,save=state.save})
    local chat=groups.new({state=state,player=function() return 'me' end,contacts=function() return {a=true,b=true} end,
        now=function() return 113 end,timeout=function() end,agreements=agreement,
        ask=function(room,_,done) calls[#calls+1]={done=done,current=room.messages[#room.messages].line};return true end})
    local room=chat.create('Dispute',{'a','b'})
    room.internal_dispute_id=7;room.internal_dispute_due=116
    assert(agreement.propose(room,{dispute='Border grievance',payments={},diplomacy={}}))
    room.internal_dispute_revision=1
    return chat,room,calls,agreement,state
end
-- A button-triggered draft replaces the placeholder; speech alone never does.
do
    local chat,room,calls,agreement=fixture()
    agreement.respond(room,1,{{key='a',decision='accept'}})
    chat.formalize(room.id)
    calls[1].done({{key='a',line='I offer 500',decision='accept'},{key='b',line='Cooperation is welcome',decision='accept'}},
        {dispute='Border grievance',resolves_dispute=true,payments={{from='a',to='b',amount=500}}})
    assert(room.agreement.revision==2,'The first concrete terms must replace the linked original dispute placeholder')
    assert(not room.amendment and not next(room.agreement.decisions),'Neither old nor proposal-round consents carry forward')
    assert(#calls==1 and not chat.pending(room.id),'A fresh package waits for an explicit consent request')
    assert(room.agreement_archive[1].decisions.b==nil,'Proposal replies must not sign even the archived placeholder')
    assert(chat.discuss(room.id))
    calls[2].done({{key='a',line='I accept this package',decision='accept',decision_revision=1},
        {key='b',line='I accept revision 2',decision='accept',decision_revision=2}})
    assert(not room.agreement.decisions.a and room.agreement.decisions.b=='accept','A decision for another revision is ignored')
    chat.send(room.id,'How is the weather?')
    calls[3].done({{key='a',line='Pleasant',decision='none'},{key='b',line='Agreed, pleasant weather',decision='none'}},{payments={},diplomacy={},commitments={}})
    assert(room.agreement.revision==2 and room.agreement.decisions.b=='accept' and not room.amendment,'Unrelated chatter must preserve package and consent')
    chat.send(room.id,'Change compensation')
    calls[4].done({{key='a',line='600 instead',decision='amend'}},{payments={{from='a',to='b',amount=600}}})
    assert(room.agreement.revision==2 and not room.amendment,'Substantive spoken proposals wait for the explicit draft button')
    assert(chat.formalize(room.id))
    calls[5].done({},{payments={{from='a',to='b',amount=600}}})
    assert(room.agreement.revision==3 and not next(room.agreement.decisions))
    assert(chat.discuss(room.id))
    agreement.propose(room,{payments={{from='b',to='a',amount=100}}})
    calls[6].done({{key='a',line='Late acceptance',decision='accept',decision_revision=3}})
    assert(room.agreement.revision==4 and not next(room.agreement.decisions),'Delayed response cannot sign a replacement revision')
end
do
    local chat,room,calls=fixture()
    room.messages={{key='me',line='You may develop together',turn=113},
        {key='a',line='Trade, magical knowledge and border respect',turn=113},
        {key='b',line='Cooperation and envoys',turn=113}}
    assert(type(chat.formalize)=='function','Saved conversations need an explicit formalize action')
    assert(chat.formalize(room.id));assert(#room.messages==4 and calls[1].current==room.messages[4].line)
    assert(not chat.formalize(room.id),'Cannot formalize while a request is pending')
    assert(room.agreement.revision==1 and not next(room.agreement.decisions),'Request alone must never sign or execute')
    calls[1].done({{key='a',line='I propose trade and exchanging knowledge',decision='none'}},
        {payments={},diplomacy={{kind='trade',from='a',to='b',turns=0}},
            commitments={{from='a',to='b',text='Exchange magical knowledge through envoys'}},dispute='Border grievance',resolves_dispute=true})
    assert(room.agreement.revision==2 and room.agreement.terms.diplomacy[1].kind=='trade')
    assert(room.agreement.terms.commitments[1].text=='Exchange magical knowledge through envoys')
    assert(room.agreement.terms.resolves_dispute==true and not next(room.agreement.decisions))
end
do
    local chat,room,calls=fixture();room.internal_dispute_id=nil
    chat.formalize(room.id)
    calls[1].done({{key='a',line='500',decision='amend'}},{payments={{from='a',to='b',amount=500}}})
    assert(room.agreement.revision==2 and not room.amendment,'Explicit drafting works for an ordinary saved room too')
end
do
    local chat,room,calls=fixture()
    chat.discuss(room.id)
    calls[1].done({{key='a',line='This is an old reply',decision='accept',decision_revision=99},
        {key='a',line='Hidden duplicate accepts',decision='accept',decision_revision=1}})
    assert(not room.agreement.decisions.a,'A discarded duplicate reply must not silently grant consent')
end
do
    local chat,room,calls=fixture()
    for _,status in ipairs({'manual','executing','waiting_condition'}) do
        room.agreement.status=status
        if status=='waiting_condition' then room.agreement.terms.condition={region='r',owner='b',by_turn=999} end
        local ok,why=chat.formalize(room.id)
        assert(not ok and why=='busy' and #calls==0,'Formalize must not interrupt unsafe execution state '..status)
    end
    room.agreement.status='cancelled'
    assert(chat.formalize(room.id),'A cancelled card may be replaced by a newly reviewed proposal')
end
print('Dialogue settlement: explicit drafting, exact revision consent, saved formalization and chatter isolation passed')
