local groups = dofile("group-chat.lua")
do
    local calls, state = {}, {data={},save=function() end}
    local agreement=dofile('agreement.lua').new({player=function() return 'me' end,
        relation=function(k) return k=='me' and 'player' or 'vassal' end,
        balance=function() return 10000 end, owner=function() return 'a' end,save=state.save})
    local chat=groups.new({state=state,player=function() return 'me' end,contacts=function() return {a=true,b=true} end,
        now=function() return 1 end,timeout=function() end,agreements=agreement,
        ask=function(_,_,done) calls[#calls+1]=done; return true end})
    local room=chat.create('Deal',{'a','b'})
    chat.formalize(room.id)
    calls[1]({{key='a',line='Yes',decision='accept'}},{payments={{from='a',to='b',amount=500}}})
    assert(room.agreement and room.agreement.revision==1 and not next(room.agreement.decisions))
    assert(#calls==1,'Drafting must not start another discussion automatically')
    assert(chat.discuss(room.id))
    calls[2]({{key='a',line='Yes',decision='accept'},{key='b',line='No',decision='refuse'}},nil)
    assert(room.agreement.decisions.a=='accept' and room.agreement.decisions.b=='refuse')
    chat.formalize(room.id)
    calls[3]({{key='a',line='600 instead',decision='amend'}},{payments={{from='a',to='b',amount=600}}})
    assert(room.agreement.terms.payments[1].amount==600 and not room.amendment and room.agreement.revision==2)
    room.amendment={payments={{from='a',to='b',amount=650}}}
    assert(chat.adopt(room.id)); assert(room.agreement.revision==3 and not next(room.agreement.decisions))
    assert(#calls==3,'Adoption must not start another discussion automatically')
    assert(chat.discuss(room.id))
    agreement.propose(room,{payments={{from='b',to='a',amount=100}}})
    calls[4]({{key='a',line='Stale yes',decision='accept'}})
    assert(not next(room.agreement.decisions))
    chat.discuss(room.id)
    calls[5]({{key='a',line='',decision='accept'}})
    assert(not room.agreement.decisions.a,'An absent reply cannot grant consent')
    chat.discuss(room.id)
    agreement.cancel(room)
    calls[6]({{key='a',line='Late',decision='accept'}},{payments={{from='a',to='b',amount=700}}})
    assert(room.agreement.status=='cancelled','A stale reply must not resurrect a cancelled deal')
    local recovered=0
    room.agreement.status='executing'
    local loaded=groups.new({state=state,player=function() return 'me' end,
        agreements={recover=function(found) assert(found==room); recovered=recovered+1 end}})
    loaded.list(); loaded.list(); assert(recovered==1,'Loaded agreements must reconcile without opening the room')
end
local session = { data = {}, save = function() end }
local alive = {a=true, b=true, c=true}
local sent, failures = {}, {}
local deps = {
    state=session,
    contacts=function() return alive end,
    now=function() return 83 end,
    player=function() return "player" end,
    ask=function(room, roster, finish)
        sent[#sent+1] = { room=room, roster=roster, finish=finish }
        return true
    end,
    timeout=function(fn) failures[#failures+1] = fn end,
}
local service = groups.new(deps)
assert(not service.create("Single", {"a", "a"}))
assert(not service.create("Unmet", {"a", "foreign"}))
local one = assert(service.create("Border", {"b", "a", "a"}))
local two = assert(service.create("Trade", {"b", "c"}))
assert(one.id ~= two.id and #one.members == 2 and #service.list() == 2)
assert(service.send(one.id, "First question"))
assert(service.pending(one.id) and not service.pending(two.id))
assert(not service.send(one.id, "Already waiting"))
assert(service.send(two.id, "Second question"))
sent[1].finish({{key="a", line="Reply A"}, {key="foreign", line="Uninvited"},
    {key="a", line="Duplicate"}, {key="b", line="Reply B"}})
assert(#one.messages == 3 and one.messages[2].key == "a" and one.messages[3].key == "b")
assert(#two.messages == 1)
sent[2].finish(nil)
assert(not service.pending(two.id) and #two.messages == 2)
assert(two.messages[2].notice == "unanswered" and two.messages[2].count == 2)
local reopened = groups.new(deps)
assert(reopened.get(one.id).messages[2].line == "Reply A")
assert(service.send(one.id, "Reply only from remaining contacts"))
alive.b = nil
sent[3].finish({{key="b", line="Left the campaign"}, {key="a", line="Still here"}})
assert(one.messages[#one.messages].key == "a")
assert(service.send(two.id, "New campaign follows"))
local old = two.messages[#two.messages]
session.data = {}
sent[4].finish({{key="c", line="Old campaign"}})
failures[4]()
assert(#service.list() == 0 and two.messages[#two.messages] == old)

local request, response, outgoing
local player
local function faction(key, allied, human, dead)
    return {name=function() return key end, is_null_interface=function() return false end,
        is_dead=function() return dead end, is_human=function() return human end,
        is_vassal_of=function() return false end, allied_with=function() return allied end,
        at_war_with=function() return not allied end}
end
player = faction("me")
local encountered = {faction("ally",true),faction("enemy"),faction("human",true,true),faction("dead",false,false,true)}
function player:factions_met()
    return {num_items=function() return #encountered end,item_at=function(_, i) return encountered[i+1] end}
end
local built = groups.install({
    cm={get_local_faction_name=function() return "me" end, get_faction=function() return player end,
        turn_number=function() return 84 end, real_callback=function() end},
    state={data={}, save=function() end}, ruler={label_for=function(k) return "Ruler " .. k end, identity=function(k) return k end},
    world={name_of=function(k) return k end}, cut=function(s) return s end, language=function() return "ru" end,
    json={encode=function(doc) request=doc; return "json" end, decode=function() return {replies={{key="enemy",line="Reply"}}} end},
    p2={strict_format=function(name, schema)
            assert(name=="group_chat_reply" and schema.properties.replies.items.properties.key.enum[2]=="enemy")
            return schema
        end,
        post=function(path, body, cb) assert(path=="/chat/completions" and body.messages[2].content=="json"); outgoing=body; response=cb; return "id" end},
})
assert(built.contacts().ally.allied and built.contacts().enemy.relation=="at war" and not built.contacts().human and not built.contacts().dead)
local named = assert(built.create("Border group", {"ally","enemy"}))
assert(built.send(named.id,"Arrange a meeting") and request.group=="Border group")
assert(request.current_message and request.current_message.text=='Arrange a meeting' and #request.posts==0,
    'The latest player question must be separate from background history')
assert(outgoing.messages[#outgoing.messages].role=='user' and outgoing.messages[#outgoing.messages].content=='Arrange a meeting')
response(nil,{choices={{message={content="json"}}}})
assert(named.messages[2].key=="enemy" and named.messages[3].count==1)
assert(built.send(named.id,'Now tell me which settlement you want'))
assert(request.current_message.text=='Now tell me which settlement you want' and request.posts[1].text=='Arrange a meeting')
assert(outgoing.messages[#outgoing.messages].content=='Now tell me which settlement you want')
for _,post in ipairs(request.posts) do assert(post.text~='Now tell me which settlement you want') end
response(nil,{choices={{message={content='json'}}}})
named.internal_dispute_id=7;named.internal_dispute_due=116;named.internal_dispute_revision=1
named.messages[#named.messages+1]={key='ally',line='Trade, magical knowledge and border respect',turn=84}
assert(type(built.formalize)=='function','Formalize must work for an existing saved room')
named.agreement_error='commitments'
named.agreement_rejection={reason='commitments',commitments={{from='Translated name',to='ally'}}}
assert(built.formalize(named.id))
assert(request.request_mode=='draft','Only the explicit button chooses draft mode')
assert(request.previous_draft_rejection.reason=='commitments' and not request.previous_draft_rejection.commitments,
    'A new draft receives the reason, without resending possibly malformed legacy diagnostics')
assert(request.current_message.text==outgoing.messages[#outgoing.messages].content)
assert(request.posts[#request.posts].text=='Trade, magical knowledge and border respect','Formalize sends latest ruler discussion as history')
assert(request.internal_dispute and request.internal_dispute.id==7 and request.internal_dispute.due==116)
assert(request.internal_dispute.from=='ally' and request.internal_dispute.to=='enemy','Legacy rooms fall back to their actual participants')
local schema=outgoing.response_format
local proposal=schema.properties.proposal
assert(proposal.properties.commitments and proposal.properties.resolves_dispute,'Strict proposal schema must expose promises and dispute intent')
local allowed={};for _,key in ipairs(proposal.properties.commitments.items.properties.from.enum) do allowed[key]=true end
assert(allowed.me and allowed.ally and allowed.enemy and not allowed['Ruler ally'],'Promise parties must be exact current participant keys')
local kinds={};for _,kind in ipairs(proposal.properties.diplomacy.items.properties.kind.enum) do kinds[kind]=true end
assert(kinds.trade and kinds.non_aggression and kinds.confederation,'Native treaty and confederation operations must be expressible')
assert(schema.properties.replies.items.properties.decision_revision,'Decisions must identify the active revision')
local function strict(node)
    if node.type=='object' then
        local required={};for _,name in ipairs(node.required) do required[name]=true end
        assert(node.additionalProperties==false)
        for name,property in pairs(node.properties) do assert(required[name],name..' must be required');strict(property) end
    elseif node.type=='array' then strict(node.items) end
end
strict(schema)
local system=outgoing.messages[1].content
assert(system:find('In chat mode',1,true) and system:find('gameplay bonuses',1,true)
    and system:find('Never copy internal_dispute.due',1,true),
    'Mode isolation, factual promises and separate escalation/arbitration deadlines must reach the actual prompt')
print("Group chat: durable rooms, membership, attribution and callback isolation passed")
