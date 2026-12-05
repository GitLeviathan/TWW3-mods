local groups=dofile('group-chat.lua')
local adapter=dofile('bloc-mediation.lua')
local raw='Намерение начать войну: has come to declare war on; What each of them is pursuing (this is real - it is what they are doing now): Morathi: your old enmity with Crone Hellebron, the old hag of Har Ganeth (since turn103); signs no treaty with them; Morathi has resolved on war; only outcomes'
local state={data={},save=function() end,remember=function() end}
local sent,news={},{}
local chat=groups.new({state=state,player=function() return 'me' end,now=function() return 103 end,
 contacts=function() return {a={},b={}} end,ask=function(room,roster,done) sent[#sent+1]=room;done({});return true end,timeout=function() end,
 agreements={propose=function(room,t) room.agreement={revision=1,status='discussion',terms=t};return true end}})
local f={is_null_interface=function() return false end,is_dead=function() return false end,is_human=function() return false end,
 is_vassal_of=function() return true end,at_war_with=function() return false end}
local ruler={label_for=function(k) return k end,news_add=function(_,s) news[#news+1]=s end,identity=function() return '' end,talk_to=function() end}
local ctl=adapter.install({cm={get_faction=function() return f end,get_local_faction_name=function() return 'me' end,turn_number=function() return 103 end},
 state=state,ruler=ruler,chat=chat,language=function() return 'ru' end,
 labels={name=function(k) return k=='a' and 'Морати' or 'Хеллеброн' end}},dofile('internal-disputes.lua'))
local d=ctl.service.raise('a','b','war',raw,{why=raw,action='war'})
local room=chat.get(d.room_id)
assert(room and not room.messages[1].line:find('What each',1,true),'Raw stored grievance must not become player speech')
assert(not room.messages[1].line:find('Оба правителя:',1,true),'Model directions must remain private')
assert(room.title=='Спор: Морати / Хеллеброн','Room uses localized game labels')
assert(not room.agreement.terms.dispute:find('has come',1,true),'Agreement must use a controlled summary')
assert(not news[1]:find('has come',1,true),'News must use a controlled summary')
assert(d.reason==raw and ctl.context('a'):find(raw,1,true),'Original grievance stays private as unverified AI context')
assert(room.messages[1].model_prompt:find(raw,1,true),'Rulers retain raw allegations privately')
ruler.talk_to('a','/disputes')
assert(not news[#news]:find('INTERNAL BLOC',1,true) and not news[#news]:find(raw,1,true),'Player command cannot expose model context')
local next_post=#room.messages+1
chat.send(room.id,'A player may write English or wh2_main_keys deliberately')
assert(room.messages[next_post].line=='A player may write English or wh2_main_keys deliberately','Do not filter arbitrary player speech')
print('Mediation localization: private raw allegations, localized visible summaries and unchanged player speech passed')
