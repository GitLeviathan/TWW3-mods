-- Reproduce the saved Morathi/Hellebron conversation through the real request,
-- agreement and delayed-hostility services, without touching a game save.
local turn,merges,wars=115,0,0
local state={data={},save=function() end,remember=function() end}
local alive={me=true,har=true,cult=true}
local owners={har_city='har',cult_city='cult'}
local factions={}
for _,key in ipairs({'me','har','cult'}) do
    local k=key
    factions[k]={is_null_interface=function() return false end,is_dead=function() return not alive[k] end,
        is_human=function() return k=='me' end,is_vassal_of=function(_,f) return k~='me' and f==factions.me end,
        allied_with=function() return false end,at_war_with=function() return false end}
end
local cm={turn_number=function() return turn end,get_local_faction_name=function() return 'me' end,
    get_faction=function(_,k) return factions[k] end,is_local_players_turn=function() return true end,
    get_campaign_ui_manager=function() return {get_open_panel=function() return false end} end}
local callbacks,requests={},{}
local engine=dofile('agreement.lua').new({player=function() return 'me' end,turn=function() return turn end,
    relation=function(k) return k=='me' and 'player' or alive[k] and 'vassal' end,save=state.save,
    exists=function(k) return alive[k]==true end,
    confederation_eligible=function(from,to) return alive[from] and alive[to] end,
    confederation_snapshot=function(from,to) return {from=from,to=to,regions={'har_city'},recipient_regions={'cult_city'}} end,
    confederation=function(from,to)
        assert(from=='har' and to=='cult');merges=merges+1;alive.har=false;owners.har_city='cult'
    end,
    confederation_verified=function(p) return not alive[p.from] and alive[p.to] and owners.har_city==p.to end,
    defer=function(fn) callbacks[#callbacks+1]=fn end})
local chat=dofile('group-chat.lua').new({state=state,player=function() return 'me' end,now=function() return turn end,
    contacts=function() local c={cult={name='Морати'}};if alive.har then c.har={name='Хеллеброн'} end;return c end,
    agreements=engine,language=function() return 'ru' end,timeout=function() end,
    ask=function(_,_,done) requests[#requests+1]=done;return true end})
local ruler={tick=function() end,news_add=function() end,label_for=function(k) return k end}
local parley={apply=function() wars=wars+1;return true end}
local mediation=dofile('bloc-mediation.lua').install({cm=cm,state=state,ruler=ruler,chat=chat,parley=parley,
    present=function() return true end},dofile('internal-disputes.lua'))
assert(not parley.apply('war','cult','har'))
local d=mediation.pending()[1]
local room=chat.get(d.room_id);ruler.tick()
requests[1]({{key='cult',line='Объединение меня устраивает.',decision='accept'},
    {key='har',line='Пусть сюзерен объявит приказ, добровольного согласия нет.',decision='refuse'}},
    {payments={},dispute='Старая вражда',negotiation_until=118})
assert(room.agreement.revision==1 and room.agreement.terms.negotiation_until==0,
    'Ordinary disagreement cannot copy an escalation deadline into executable conditions')
-- Represent the old saved card: refusing signatures and an arbitration delay.
room.agreement.terms.negotiation_until=118
room.agreement.decisions={cult='refuse',har='refuse'}
room.amendment={payments={},dispute='Старая вражда',negotiation_until=118}
assert(chat.formalize(room.id))
requests[2]({}, {payments={},dispute='Объединение урегулирует вражду',resolves_dispute=true,negotiation_until=0,
    diplomacy={{kind='confederation',from='har',to='cult',turns=0}},
    commitments={{from='cult',to='har',text='Сохранить религиозный сан как политическое обещание'}}})
assert(room.agreement.revision==2 and not room.amendment and not next(room.agreement.decisions))
assert(turn<d.due and engine.prepare(room,true) and merges==0,'A concrete decree can be prepared before the hostile escalation deadline')
assert(engine.execute(room,2,true) and merges==1)
callbacks[1]();ruler.tick()
assert(room.agreement.status=='complete' and room.agreement.journal.decisions.har=='ordered'
    and d.status=='resolved' and room.internal_dispute_terminal=='resolved','Verified forced confederation settles the linked grievance')
turn=d.due;mediation.tick();chat.list()
assert(wars==0 and merges==1 and not engine.execute(room,2,true),'Settled dispute cannot launch its old war or replay confederation')
assert(room.messages[#room.messages].system_kind=='mediation_result','Resolution publication is metadata, not player speech')
print('Morathi/Hellebron flow: dialogue -> explicit replacement -> prepared decree before escalation -> verified absorption -> no delayed war passed')
