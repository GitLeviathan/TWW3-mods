local panel_module = dofile("group-panel.lua")
local groups = dofile("group-chat.lua")
local replies, listeners, controls = {}, {}, {}
local function component()
    return {visible=true, text="", Visible=function(self) return self.visible end,
        SetVisible=function(self, value) self.visible=value end,
        SetStateText=function(self, value) self.text=value end,
        SetInteractive=function(self, value) self.interactive=value end,
        GetStateText=function(self) return self.text end}
end
local ui = {panel=component(), frame=component(), field=component(), speak_btn=component(), mode="talk", compose="Draft: "}
ui.field.text = "personal text"
ui.speak_btn.text = "Сказать"
function ui.init() return true end
function ui.hide() ui.frame.visible=false end
function ui.deep_find(_, id) controls[id] = controls[id] or component(); return controls[id] end
function ui.field_text() return ui.field.text end
function ui.compose_take()
    local text = ui.compose .. ui.field.text
    ui.field.text, ui.compose = "", ""
    return text
end
function ui.clear_ledger() end
function ui.show(text, title) ui.text, ui.title = text, title;ui.frame.visible=true end
function ui.show_history(header, lines, title) ui.text, ui.title = header..table.concat(lines, "\n"), title;ui.frame.visible=true end
function ui.set_ledger(text) ui.ledger = text end
function ui.set_sub(text) ui.subtitle=text end
ui.message_view=true;ui.latest=0
function ui.set_message_view(value) ui.message_view=value end
function ui.scroll_to_latest() ui.latest=ui.latest+1 end
local ruler = {counterpart="a", tick=function() end, show_conversation=function() ui.mode="talk" end}
local current = {data={}, save=function() end, untag=function(text) return text end}
local panel
local chat = groups.new({state=current, player=function() return "me" end, now=function() return 84 end,
    contacts=function() return {a={name="Alarielle", faction="Avelorn", allied=true},
        h={name="Hellebron", faction="Har Ganeth"}, m={name="Morathi", faction="Cult of Pleasure", allied=true}} end,
    ask=function(_, _, done) replies[#replies+1] = done; return true end, timeout=function() end,
    changed=function(id) panel.changed(id) end})
panel = panel_module.install({ui=ui, ruler=ruler, state=current, chat=chat,
    core={add_listener=function(_,_,_,filter,callback) listeners[1], listeners[2]=filter,callback end},
    player=function() return "me" end, language=function() return "ru" end, fold=string.lower,
    faction_colours={h='test_har_ganeth',m='test_cult_of_pleasure',me='test_player'},
    index_of=function(text, filter) return text:find(filter, 1, true) end,
    name_of=function(key) return key end, log=function(message) error(message) end})
local function click(id)
    local event = {string="th_group_" .. id}
    assert(listeners[1](event))
    listeners[2](event)
    ruler.tick()
end
ui.init()
ruler.tick()
assert(controls.th_group_open.visible)
click("open")
click("action")
ui.field.text = "Border talks"
assert(panel.consume_speak())
ui.field.text = "hellebron"
ruler.tick()
assert(controls.th_group_choice_1.text:find("Hellebron",1,true))
click("choice_1")
click("quick")
click("action")
assert(chat.list()[1].title=="Border talks" and #chat.list()[1].members==3)
ui.field.text = "Plan"
assert(panel.consume_speak())
click("open")
replies[1]({{key="h",line="Reply"}})
click("choice_1")
assert(ui.text:find("Reply",1,true) and ui.title=="Border talks")
assert(ui.text:find('[[col:test_har_ganeth]]Hellebron[[/col]] — Reply',1,true), 'Speaker colour must end before the reply')
current.colours_on=function() return false end
panel.changed(chat.list()[1].id)
assert(not ui.text:find('[[col:',1,true), 'The existing plain-text setting must still work')
current.colours_on=nil
ui.hide()
assert(ui.mode=="talk" and ui.field.text=="personal text" and ui.compose=="Draft: ")
assert(not panel.consume_speak(), "Normal diplomacy receives input after closing groups")
print("Group panel: list, creation, filter, send, reopen and draft restoration passed")
-- Confirmation is a separate click and a changed revision invalidates the armed action.
local executed=0
chat.agreements=dofile('agreement.lua').new({player=function() return 'me' end,
    relation=function(k) return k=='me' and 'player' or 'vassal' end,
    balance=function() return 10000 end,owner=function() return 'm' end,turn=function() return 84 end,save=function() end})
local room=chat.list()[1]
assert(chat.agreements.propose(room,{payments={{from='m',to='h',amount=500}}}))
ui.frame.visible=true; ui.mode='talk'; click('open'); click('choice_1')
assert(ui.text:find('500',1,true))
chat.agreements.execute=function() executed=executed+1; return true end
click('order'); assert(executed==0 and ui.text:find('500',1,true))
chat.agreements.propose(room,{payments={{from='m',to='h',amount=600}}})
click('confirm'); assert(executed==0)
click('order'); click('confirm'); assert(executed==1)

-- Players must see the exact condition and diplomatic obligations before confirming.
room.agreement={revision=3,status='waiting_condition',affected={m=true,h=true},decisions={},terms={payments={},
    dispute='Возврат спорной крепости',negotiation_until=90,
    condition={region='fort',owner='h',by_turn=93},
    diplomacy={{kind='peace',from='m',to='h',turns=5},
        {kind='protection',from='m',to='h',turns=10},
        {kind='coalition',target='enemy',members={'m','h'},minimum=2}}}}
panel.changed(room.id)
assert(ui.text:find('Возврат спорной крепости',1,true) and ui.text:find('93',1,true), 'The dispute and condition deadline must be visible')
assert(ui.text:find('fort',1,true) and ui.text:find('Мир',1,true) and ui.text:find('Защита',1,true) and ui.text:find('Коалиция',1,true), 'The entire diplomatic package must be shown')
assert(ui.text:find('Ожидаем выполнения условия',1,true))
assert(not controls.th_group_order.visible and not controls.th_group_approve.visible,'Pending conditions cannot be executed from the card')
room.agreement.status='discussion'; room.agreement.condition_fulfilled=true
panel.changed(room.id)
assert(ui.text:find('Условие выполнено',1,true) and controls.th_group_discuss.visible,'A fulfilled condition requires consent review before confirmation')
room.agreement.status='expired'
panel.changed(room.id)
assert(ui.text:find('Срок истёк',1,true) and not controls.th_group_approve.visible)

-- Automatic mediation must open a saved room, preserve personal drafts and avoid
-- interrupting another group or a visible message being composed.
ui.hide();ui.frame.visible=false
assert(panel.present(room.id),'A hidden panel must open directly on the requested dispute')
assert(ui.mode=='group' and ui.title=='Border talks' and ui.frame.visible)
assert(panel.present(room.id),'Showing the same audience again must be harmless')
ui.hide();assert(ui.field.text=='personal text' and ui.compose=='Draft: ')
ui.frame.visible=true;ui.mode='talk'
assert(not panel.present(room.id) and ui.field.text=='personal text','Do not steal a visible personal draft')
ui.field.text='';ui.compose='';ruler.accept_shown=true
assert(not panel.present(room.id),'Do not interrupt an acceptance card')
ruler.accept_shown=nil
assert(panel.present(room.id))
local another=chat.create('Other dispute',{'m','h'})
assert(not panel.present(another.id) and ui.title=='Border talks','An active group is not displaced by another audience')
room.internal_dispute_id=4;room.internal_dispute_due=90
assert(panel.present(room.id) and ui.text:find('90',1,true))
room.internal_dispute_due=95
assert(panel.present(room.id) and ui.text:find('95',1,true),'First presentation of an already open room must refresh the visible deadline')
print('Automatic mediation presentation and draft preservation passed')

-- Spoken cooperation needs a discoverable draft action and a review of actual
-- effects before any execution, including the linked dispute settlement.
room.agreement={revision=4,status='discussion',affected={m=true,h=true},decisions={},terms={payments={},
 dispute='Border grievance',resolves_dispute=true,
 diplomacy={{kind='trade',from='m',to='h',turns=0},{kind='non_aggression',from='m',to='h',turns=0}},
 commitments={{from='m',to='h',text='Обмен посланниками и знаниями'}}}}
panel.changed(room.id)
assert(ui.text:find('Торговое',1,true) and ui.text:find('ненападении',1,true),'Native treaty effects must be stated before confirmation')
assert(ui.text:find('Обмен посланниками',1,true) and ui.text:find('бонус',1,true),'Roleplay promises must not imply automatic bonuses')
assert(ui.text:find('урегулирован',1,true),'Show which grievance the signed package resolves')
assert(controls.th_group_formalize.visible and not controls.th_group_adopt.visible)
local drafted
chat.formalize=function(id) drafted=id;return true end
click('formalize');assert(drafted==room.id and executed==1,'Drafting is not execution')
room.amendment=room.agreement.terms;panel.changed(room.id)
assert(controls.th_group_adopt.visible and not controls.th_group_formalize.visible,'Draft and adopt must not overlap')
room.amendment=nil
chat.agreements.prepare=function() return true end
click('order');assert(controls.th_group_confirm.visible and not controls.th_group_formalize.visible,'Confirmation gets its own step')
print('Group settlement UI: treaty effects, visible promises, formalize/adopt and separate confirmation passed')

-- Reproduce automatic/open room -> Groups -> room without history over picker.
click('open');assert(not ui.message_view and controls.th_group_picker.visible,'Group browser must suspend message rendering')
local opens=ui.latest
click('choice_1');assert(ui.message_view and ui.latest==opens+1,'Explicit room opening starts at the latest message')
room.agreement.decisions={};panel.changed(room.id)
assert(controls.th_group_discuss.visible and not controls.th_group_approve.visible,'Consent request precedes accepting')
assert(ui.subtitle:find('2',1,true),'Current next step must be visible outside scrolling history')
local discussed
chat.discuss=function(id) discussed=id;return true end
click('discuss');assert(discussed==room.id and executed==1)
room.agreement.decisions={m='accept',h='accept'};panel.changed(room.id)
assert(controls.th_group_approve.visible and ui.subtitle:find('3',1,true))
room.agreement_error='resolves_dispute';panel.changed(room.id)
assert(not ui.text:find('поселение и суммы',1,true) and ui.text:find('спор',1,true),'Show real rejected-draft reason')
room.agreement_error=nil;click('approve')
assert(controls.th_group_confirm.visible and ui.subtitle:find('4',1,true))
print('Group navigation/workflow: selector suspension, reopen latest, ordered consent/accept/confirm and precise errors passed')

room.agreement={revision=5,status='discussion',affected={a=true,m=true,h=true},
 decisions={a='accept',h='accept',m='refuse'},terms={payments={},diplomacy={{kind='coalition',target='enemy',members={'a','h','m'},minimum=2}}}}
panel.changed(room.id)
assert(controls.th_group_approve.visible and ui.subtitle:find('3',1,true),'A threshold coalition can proceed with its consenting minimum')
