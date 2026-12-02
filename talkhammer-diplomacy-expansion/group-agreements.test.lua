local groups=dofile('group-chat.lua')

-- A peace/protection-only proposal must reach the same card as a city or gold deal.
do
    local response,proposed,ticks
    ticks=0
    local room
    local service={recover=function() end,tick=function(found) assert(found==room); ticks=ticks+1 end,
        respond=function() end,propose=function(found,terms) proposed=terms; found.agreement={revision=1,status='discussion',terms=terms}; return true end}
    local chat=groups.new({state={data={},save=function() end},player=function() return 'me' end,
        contacts=function() return {a=true,b=true} end,now=function() return 20 end,timeout=function() end,
        agreements=service,ask=function(_,_,done) response=done; return true end})
    room=assert(chat.create('Peace',{'a','b'}))
    assert(chat.send(room.id,'A and B should make peace'))
    local finish=response
    finish({{key='a',line='Let us discuss peace',decision='none'}},
        {payments={},diplomacy={{kind='peace',from='a',to='b',turns=0}}})
    assert(proposed and proposed.diplomacy[1].kind=='peace','A peace-only proposal must create an agreement card')
    chat.list()
    assert(ticks>0,'Reopening groups must check persistent campaign obligations')
end

-- Exercise the real bridge request so schema-only support cannot hide behind parser tests.
do
    local request,body,attack
    local callbacks,listeners={},{}
    local function list(rows)
        return {num_items=function() return #rows end,item_at=function(_,i) return rows[i+1] end}
    end
    local factions={}
    for _,k in ipairs({'me','a','b','enemy'}) do
        factions[k]={name=function() return k end,is_null_interface=function() return false end,is_dead=function() return false end,
            is_human=function() return k=='me' end,is_vassal_of=function() return k~='me' end,allied_with=function() return false end,
            treasury=function() return 10000 end,region_list=function() return list(k=='enemy' and {{name=function() return 'contested_fort' end}} or {}) end,subculture=function() return 'elves' end}
    end
    factions.me.factions_met=function() return list({factions.a,factions.b,factions.enemy}) end
    local chat=groups.install({cm={get_local_faction_name=function() return 'me' end,get_faction=function(_,k) return factions[k] end,
            turn_number=function() return 20 end,real_callback=function() end,callback=function(_,fn) callbacks[#callbacks+1]=fn end},
        core={add_listener=function(_,_,event,_,fn) listeners[event]=fn end},
        agreement_module={install=function() return {recover=function() end,tick=function(_,event) if event then attack=event end end} end},
        state={data={},save=function() end},world={name_of=function(k) return k end},
        ruler={label_for=function(k) return k end,identity=function(k) return k end},cut=function(s) return s end,
        language=function() return 'ru' end,json={encode=function(data) request=data; return 'json' end},
        p2={strict_format=function(_,schema) return schema end,post=function(_,data) body=data; return 'id' end}})
    local room=assert(chat.create('Council',{'a','b'}))
    assert(chat.send(room.id,'После возвращения крепости передайте обещанное поселение'))
    local proposal=body.response_format.properties.proposal.properties
    assert(proposal.condition and proposal.condition.properties.region,'The bridge must be able to describe an observable campaign condition')
    assert(proposal.dispute and proposal.negotiation_until,'Dispute and negotiation deadline must be understood in ordinary group chat')
    assert(proposal.diplomacy and proposal.diplomacy.items.properties.members,'Coalition members must be explicit in the proposal')
    assert(request.current_turn==20,'Deadline extraction needs the actual campaign turn')
    local enemy,fort=false,false
    for _,f in ipairs(request.available_factions or {}) do if f.key=='enemy' then enemy=true end end
    for _,r in ipairs(request.regions or {}) do if r.key=='contested_fort' and r.owner=='enemy' then fort=true end end
    assert(enemy and fort,'The bridge must resolve an outside coalition target and a fort still owned by the enemy')
    assert(not body.messages[1].content:find('No deadlines or contingent services',1,true),'The prompt must permit the supported conditions')
    assert(listeners.FactionLeaderDeclaresWar,'Protection needs a declaration event to distinguish attack from the protected faction\'s own aggression')
    listeners.FactionLeaderDeclaresWar({character=function() return {faction=function() return factions.enemy end} end})
    assert(not attack,'War state must settle before checking a guarantee')
    callbacks[#callbacks]()
    assert(attack and attack.attacker=='enemy','The actual declaring faction must reach the guarantee checker')
end
print('Advanced group agreements: diplomatic proposals, lifecycle and actual bridge schema passed')
