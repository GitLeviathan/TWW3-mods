local groups=dofile('group-chat.lua')
local function fixture()
    local response
    local state={data={},save=function() end}
    local agreement=dofile('agreement.lua').new({player=function() return 'me' end,
        relation=function(k) return k=='me' and 'player' or 'vassal' end,save=state.save})
    local chat=groups.new({state=state,player=function() return 'me' end,contacts=function() return {a=true,b=true} end,
        now=function() return 113 end,timeout=function() end,agreements=agreement,
        changed=function() state.changes=(state.changes or 0)+1 end,
        ask=function(_,_,done) response=done; return true end})
    local room=chat.create('Dispute',{'a','b'})
    room.internal_dispute_id=2; room.internal_dispute_revision=1; room.internal_dispute_due=116
    assert(agreement.propose(room,{payments={},dispute='Actual saved grievance',negotiation_until=0}))
    local function send(proposal)
        assert(chat.formalize(room.id))
        response({{key='a',line='Draft only',decision='accept',decision_revision=room.agreement.revision}},proposal)
    end
    return chat,room,send,state,function() response({}) end
end
local function proposal(dispute,resolves)
    return {payments={},dispute=dispute,resolves_dispute=resolves,
        diplomacy={{kind='trade',from='a',to='b',turns=0},{kind='non_aggression',from='a',to='b',turns=0}}}
end

-- The model explicitly resolves the linked complaint but omits its duplicate text.
for _,empty in ipairs({'','   '}) do
    local chat,room,send=fixture()
    local raw=proposal(empty,true)
    send(raw)
    assert(room.agreement.revision==2,'A linked original complaint supplies its existing description to an explicit resolution draft')
    assert(room.agreement.terms.dispute=='Actual saved grievance' and room.agreement.terms.resolves_dispute)
    assert(#room.agreement.terms.diplomacy==2 and not next(room.agreement.decisions),'A fresh draft grants no consent')
    assert(room.internal_dispute_revision==1 and raw.dispute==empty,'Do not mutate saved linkage or the model response')
end
do
    local _,room,send=fixture()
    send(proposal(nil,true))
    assert(room.agreement.revision==2 and room.agreement.terms.dispute=='Actual saved grievance')
end

-- Outside that exact placeholder case, retain the rejection and its raw evidence.
for _,case in ipairs({'wrong_type','unlinked','terminal','later_revision','no_description','concrete','conditional'}) do
    local chat,room,send,state=fixture()
    if case=='unlinked' then room.internal_dispute_id=nil end
    if case=='terminal' then room.internal_dispute_terminal='executed' end
    if case=='later_revision' then room.agreement.revision=2 end
    if case=='no_description' then room.agreement.terms.dispute='' end
    if case=='concrete' then room.agreement.terms.diplomacy={{kind='trade',from='a',to='b',turns=0}} end
    if case=='conditional' then room.agreement.terms.condition={region='fort',owner='a',by_turn=0} end
    local original=room.agreement
    local raw=proposal('',case=='wrong_type' and 'true' or true)
    send(raw)
    assert(room.agreement==original and not room.amendment,'An invalid draft must leave the active card intact')
    local d=room.agreement_rejection
    assert(d,'A rejected proposal must retain bounded diagnostic evidence')
    assert(d.reason==room.agreement_error and d.turn==113 and d.revision==original.revision)
    assert(d.dispute_type=='string' and d.dispute=='' and d.resolves_dispute_type==type(raw.resolves_dispute))
    assert(d.resolves_dispute==raw.resolves_dispute and d.diplomacy_count==2)
    assert(d.diplomacy[1].kind=='trade' and d.diplomacy[2].from=='a' and d.diplomacy[2].to=='b')
    raw.diplomacy[1].from='changed'
    assert(d.diplomacy[1].from=='a','Diagnostic evidence must not alias mutable model output')
    local reopened=groups.new({state=state,player=function() return 'me' end})
    assert(reopened.get(room.id).agreement_rejection==d,'Evidence must live in persistent room state')
end
do
    local _,room,send=fixture()
    local raw=proposal('',true)
    for i=3,40 do raw.diplomacy[i]={kind='trade',from='a',to='b',turns=0} end
    raw.resolves_dispute=function() end
    send(raw)
    local d=room.agreement_rejection
    assert(d and #d.diplomacy==8 and d.diplomacy_count==40)
    assert(d.resolves_dispute_type=='function' and d.resolves_dispute==nil)
    local function save_safe(value)
        for k,v in pairs(value) do
            assert(type(k)=='number' or type(k)=='string' and k:match('^[%a_][%w_]*$'),'Save serializer needs safe keys')
            if type(v)=='table' then save_safe(v)
            else assert(type(v)=='string' or type(v)=='boolean' or type(v)=='number') end
        end
    end
    save_safe(d)
end
do
    local _,room,send,_,finish=fixture()
    send(proposal(string.rep('x',1000),'true'))
    assert(#room.agreement_rejection.dispute<=256,'Diagnostic prose must remain bounded')
    send(proposal('Actual saved grievance',true))
    assert(not room.agreement_error and not room.agreement_rejection,'A valid draft clears stale rejection evidence')
    finish()
    send(proposal('',true)) -- revision 2 is concrete, so this is not the original placeholder
    assert(room.agreement_error=='resolves_dispute' and room.agreement_rejection)
    send(proposal('Actual saved grievance',true))
    assert(room.agreement.revision==3 and not room.amendment and not room.agreement_error and not room.agreement_rejection)
end
-- The game's restricted math table omits huge. A rejected draft with numeric
-- diplomacy fields must still notify the view and leave another send possible.
do
    local old_huge=math.huge
    math.huge=nil
    local ok,err=pcall(function()
        local chat,room,send,state=fixture()
        local raw=proposal('', 'true')
        raw.diplomacy[1].minimum=1/0
        raw.diplomacy[2].minimum=0/0
        send(raw)
        assert(not chat.pending(room.id) and state.changes==1,'A rejected response must refresh the waiting view')
        assert(room.agreement_rejection.diplomacy[1].turns==0,'Finite numeric diagnostics survive restricted math')
        assert(room.agreement_rejection.diplomacy[1].minimum==nil and room.agreement_rejection.diplomacy[2].minimum==nil,
            'Infinite and NaN diagnostics must not enter saved state')
        send(proposal('', 'true'))
        assert(not chat.pending(room.id) and state.changes==2,'The player can retry after rejection')
    end)
    math.huge=old_huge
    assert(ok,err)
end
print('Group drafts: linked complaint normalization and bounded rejected-draft evidence passed')
do
    local _,room,send=fixture()
    local raw=proposal('Actual saved grievance',true)
    raw.commitments={{from='Translated name',to='b',text='x'..string.rep('Ж',200)}}
    send(raw)
    assert(room.agreement_rejection.commitments[1].text=='x'..string.rep('Ж',127),
        'Bounded feedback must never cut a Russian UTF-8 character in half')
end
do
    local chat,room=fixture()
    local native_find=string.find
    string.find=function(value,pattern,...)
        if pattern=='%S' then return nil end
        return native_find(value,pattern,...)
    end
    local ok,why=pcall(function()
        local terms={payments={},dispute='Стороны обязуются уважать границы',resolves_dispute=true,
            commitments={{from='a',to='b',text='Уважать границы и обмениваться знаниями'}}}
        assert(chat.agreements.validate(room,terms),'Nonempty Russian promises and grievance must not depend on native pattern matching')
        terms.commitments[1].text=' \t\r\n'
        local value,err=chat.agreements.validate(room,terms)
        assert(not value and err=='commitments','Whitespace promises must still be rejected')
    end)
    string.find=native_find
    assert(ok,why)
end
