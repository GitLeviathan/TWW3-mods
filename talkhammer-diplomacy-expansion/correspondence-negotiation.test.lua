local negotiation=dofile('negotiation.lua')
local turn,requests,reports,mutations=20,{},{},0
local player='player'
local state={data={},save=function() end}
local factions={}
for _,k in ipairs({'player','sender','recipient'}) do
 factions[k]={is_human=function() return k=='player' end,is_vassal_of=function() return k=='sender' end}
end
local deps={state=state,cm={turn_number=function() return turn end,get_local_faction_name=function() return player end},actions={},world={name_of=function(k) return k end},fold=string.lower}
for _,method in ipairs({'force_make_peace','treasury_mod','force_confederation','transfer_region_to_faction','force_declare_war'}) do
 deps.cm[method]=function() mutations=mutations+1 end
end
local api={tr=function(en) return en end,live=function(k) return factions[k] end,direct=function() return true end,
 occupied=function() return false end,report=function(k,text,other) reports[#reports+1]={text=text,other=other} end,
 ask=function(k,prompt,reply,letter) requests[#requests+1]={key=k,prompt=prompt,reply=reply,letter=letter}; return true end}
local ctl=negotiation.install(deps,api)
assert(type(ctl.submit_letter)=='function','Normal dialogue needs direct letter submission')
assert(not ctl.submit_letter('sender','player','Question'))
assert(not ctl.submit_letter('sender','recipient',' '))
assert(ctl.submit_letter('sender','recipient','Would you support peace in return for reparations?'))
assert(#requests==1 and requests[1].key=='recipient' and requests[1].letter,'Consent must contact recipient only')
assert(requests[1].prompt:find('Answer each question',1,true) and requests[1].prompt:find('reparations',1,true))
assert(not ctl.submit_letter('sender','recipient','Duplicate'))
requests[1].reply('I will consider 500 gold, provided you withdraw.',{verdict='counter',gold=0})
assert(#reports==1 and reports[1].other=='recipient')
assert(ctl.correspondence_context('sender','recipient'):find('500 gold',1,true))
local saved=state.data
ctl=negotiation.install(deps,api)
assert(ctl.correspondence_context('sender'):find('reparations',1,true),'History must survive controller reload')
turn=turn+1
assert(ctl.submit_letter('sender','recipient','Would 300 gold suffice instead?'))
assert(requests[2].prompt:find('500 gold',1,true),'Followup must include previous reply across turns/reload')
requests[2].reply('Yes, in principle.',{verdict='accept',gold=0})
assert(not ctl.status('sender').busy and #reports==2)
requests[2].reply('Duplicate',{verdict='accept',gold=0}); assert(#reports==2)
assert(ctl.submit_letter('sender','recipient','One last question?'))
local pending=requests[3]
ctl=negotiation.install(deps,api)
pending.reply('Late after reload',{verdict='accept',gold=0}); assert(#reports==2,'Reload must invalidate outstanding callbacks')
assert(ctl.submit_letter('sender','recipient','New question?'))
turn=turn+1
requests[4].reply('Late turn',{verdict='accept',gold=0}); assert(#reports==3 and not reports[3].other)
assert(not ctl.correspondence_context('sender'):find('Late turn',1,true))
assert(ctl.submit_letter('sender','recipient','Different campaign?'))
state.data={}
requests[5].reply('Late campaign',{verdict='accept',gold=0}); assert(#reports==3)
state.data=saved
assert(ctl.correspondence_context('recipient','sender'):find('300 gold',1,true),'Recipient sees the same exchange')
assert(mutations==0)
print('Direct correspondence: substantive reply, history, followup, duplicate/stale/reload guards passed')
