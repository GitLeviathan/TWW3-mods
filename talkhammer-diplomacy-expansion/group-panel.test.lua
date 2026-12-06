local panel_module = dofile("group-panel.lua")
local groups = dofile("group-chat.lua")
local replies, listeners, controls = {}, {}, {}
local function component()
    return {visible=true, text="", Visible=function(self) return self.visible end,
        SetVisible=function(self, value) self.visible=value end,
        SetStateText=function(self, value) self.text=value end,
        SetTooltipText=function(self, value) self.tooltip=value end,
        SetInteractive=function(self, value) self.interactive=value end,
        Interactive=function(self) return self.interactive~=false end,
        GetStateText=function(self) return self.text end}
end
local ui = {panel=component(), frame=component(), field=component(), speak_btn=component(), mode="talk", compose="Draft: "}
ui.badges={att=component(),reg=component(),mood=component(),other=component()}
ui.badges.reg.visible=false
local function group_badges_hidden()
    assert(not ui.badges.att.visible and not ui.badges.reg.visible and not ui.badges.mood.visible,
        'Personal diplomacy badges must be hidden in group views')
    assert(ui.badges.other.visible,'Unrelated header components keep their visibility')
end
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
function ui.show_history(header, lines, title,scope) ui.text, ui.title,ui.scope = header..table.concat(lines, "\n"), title,scope;ui.frame.visible=true end
function ui.set_ledger(text) ui.ledger = text end
function ui.set_sub(text) ui.subtitle=text end
ui.message_view=true;ui.latest=0
function ui.set_message_view(value) ui.message_view=value end
function ui.scroll_to_latest() ui.latest=ui.latest+1 end
local ruler = {counterpart="a", tick=function() end, show_conversation=function() ui.mode="talk" end}
local current = {data={}, save=function() end, untag=function(text) return text end}
local panel
local action_logs={}
local chat = groups.new({state=current, player=function() return "me" end, now=function() return 84 end,
    contacts=function() return {a={name="Alarielle", faction="Avelorn", allied=true},
        h={name="Hellebron", faction="Har Ganeth",relation='vassal'}, m={name="Morathi", faction="Cult of Pleasure", allied=true,relation='vassal'}} end,
    ask=function(_, _, done) replies[#replies+1] = done; return true end, timeout=function() end,
    changed=function(id) panel.changed(id) end})
local panel_deps={ui=ui, ruler=ruler, state=current, chat=chat,
    core={add_listener=function(_,_,_,filter,callback) listeners[1], listeners[2]=filter,callback end},
    player=function() return "me" end, language=function() return "ru" end, fold=string.lower,
    faction_colours={h='test_har_ganeth',m='test_cult_of_pleasure',me='test_player'},
    index_of=function(text, filter) return text:find(filter, 1, true) end,
    name_of=function(key) return key end, log=function(message)
        if message:find('GROUP_ACTION|',1,true)==1 then action_logs[#action_logs+1]=message else error(message) end
    end}
panel = panel_module.install(panel_deps)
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
group_badges_hidden()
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
group_badges_hidden()
click('members');group_badges_hidden()
click('back');group_badges_hidden()
ui.badges.att.visible=true
ruler.tick();group_badges_hidden()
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
assert(ui.badges.att.visible and not ui.badges.reg.visible and ui.badges.mood.visible,
    'Leaving groups restores each personal badge visibility')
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
assert(not ui.text:find('СОГЛАШЕНИЕ',1,true) and not ui.text:find('500',1,true),'A room opens on dialogue without its technical card')
assert(controls.th_group_terms.visible and controls.th_group_terms.text=='Условия','The terms card has an explicit view button')
local chat_scope=ui.scope
room.messages[#room.messages+1]={key='me',line='INTERNAL DRAFT REQUEST',system_kind='draft'}
room.messages[#room.messages+1]={key='me',line='INTERNAL CONSENT REQUEST',system_kind='consent'}
room.messages[#room.messages+1]={key='me',line='Обсудите всю текущую редакцию соглашения. Каждый затронутый правитель: согласие, отказ или поправка.'}
room.messages[#room.messages+1]={key='h',line='Живая реплика о границе'}
panel.changed(room.id)
assert(ui.text:find('Живая реплика о границе',1,true) and not ui.text:find('INTERNAL',1,true)
    and not ui.text:find('Каждый затронутый',1,true),'Chat contains real speech and hides known generated control posts')
ui.field.text='saved chat draft'
click('terms')
assert(ui.scope~=chat_scope and controls.th_group_terms.text=='Диалог','The terms view uses its own scroll scope')
assert(not ui.text:find('Живая реплика',1,true) and ui.field.visible and ui.speak_btn.visible,'Terms show the reviewed card while retaining the compose controls')
click('terms')
assert(ui.scope==chat_scope and ui.field.text=='saved chat draft' and ui.speak_btn.visible,'Returning to dialogue preserves its draft and scroll scope')
click('terms')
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
assert(panel.present(room.id) and ui.subtitle:find('90',1,true))
room.internal_dispute_due=95
assert(panel.present(room.id) and ui.subtitle:find('95',1,true),'First presentation of an already open room must refresh the visible deadline')
print('Automatic mediation presentation and draft preservation passed')

-- Spoken cooperation needs a discoverable draft action and a review of actual
-- effects before any execution, including the linked dispute settlement.
room.agreement={revision=4,status='discussion',affected={m=true,h=true},decisions={},terms={payments={},
 dispute='Border grievance',resolves_dispute=true,
 diplomacy={{kind='trade',from='m',to='h',turns=0},{kind='non_aggression',from='m',to='h',turns=0}},
 commitments={{from='m',to='h',text='Обмен посланниками и знаниями'}}}}
click('terms')
panel.changed(room.id)
assert(ui.text:find('Торговое',1,true) and ui.text:find('ненападении',1,true),'Native treaty effects must be stated before confirmation')
assert(ui.text:find('Обмен посланниками',1,true) and ui.text:find('бонус',1,true),'Roleplay promises must not imply automatic bonuses')
assert(ui.text:find('урегулирован',1,true),'Show which grievance the signed package resolves')
assert(controls.th_group_formalize.visible and not controls.th_group_adopt.visible)
assert(controls.th_group_formalize.text=='Оформить','Draft caption is unnumbered')
local drafted
local real_formalize=chat.formalize
chat.formalize=function(id) drafted=id;return true end
click('formalize');assert(drafted==room.id and executed==1,'Drafting is not execution')
room.amendment=room.agreement.terms;panel.changed(room.id)
assert(controls.th_group_adopt.visible and not controls.th_group_formalize.visible,'Draft and adopt must not overlap')
chat.agreements.prepare=function() return nil,'consent' end
click('order');assert(ui.subtitle:find('Поправка',1,true) and not ui.subtitle:find('Согласовать',1,true),
    'Consent feedback points to the visible amendment action before requesting consent')
room.amendment=nil
chat.agreements.prepare=function() return nil,'consent' end
click('order')
assert(ui.subtitle:find('Нужно согласие',1,true) and ui.subtitle:find('Согласовать',1,true),
    'Rejected orders show their reason and remedy in the fixed subtitle')
assert(not controls.th_group_confirm.visible and executed==1,'A rejected order cannot execute or arm confirmation')
assert(action_logs[#action_logs]:find('action=order|result=rejected|reason=consent',1,true),'Log the actual preparation failure')
chat.agreements.prepare=function() return nil,'negotiation' end
room.agreement.terms.negotiation_until=90
click('order');assert(ui.subtitle:find('Срок переговоров',1,true) and ui.subtitle:find('90',1,true),
    'Deadline failures replace the previous subtitle and name the required turn')
panel.changed(room.id)
assert(not ui.subtitle:find('Срок переговоров',1,true),'Updated room data clears stale action feedback')
room.agreement.terms.negotiation_until=nil
chat.agreements.prepare=function() return true end
click('order');assert(controls.th_group_confirm.visible and not controls.th_group_formalize.visible,'Confirmation gets its own step')
assert(ui.subtitle:find('Приказ подготовлен',1,true) and ui.subtitle:find('Исполнить',1,true),
    'Ready order names the exact next button outside scrolling history')
assert(ui.text:find('ещё не исполнен',1,true),'Preparation must not claim execution')
assert(controls.th_group_confirm.tooltip:find('вассал',1,true),'Confirmation tooltip explains the imposed order')
assert(controls.th_group_cancel.text=='Назад','The confirmation screen offers a return to the preserved draft')
local saved_agreement=room.agreement
local old_cancel,cancellations=chat.agreements.cancel,0
chat.agreements.cancel=function(...) cancellations=cancellations+1;return old_cancel(...) end
click('cancel')
assert(cancellations==0 and room.agreement==saved_agreement and room.agreement.status=='discussion',
    'Back cancels preparation without cancelling the agreement')
assert(not controls.th_group_confirm.visible and ui.subtitle:find('Проект сохранён',1,true),'Back explains what was preserved')
assert(controls.th_group_order.tooltip:find('независим',1,true),'Order tooltip explains the independent-party consent rule')
click('order')
listeners[2]({string='th_group_cancel'}) -- Back is queued while the reviewed revision is still visible.
room.agreement={revision=saved_agreement.revision+1,status='discussion',affected=saved_agreement.affected,
    decisions={},terms=saved_agreement.terms}
panel.changed(room.id);ruler.tick()
assert(cancellations==0 and room.agreement.status=='discussion',
    'A queued Back cannot cancel a new revision after asynchronous redraw')
room.agreement=saved_agreement;panel.changed(room.id)
click('order')
assert(action_logs[#action_logs]:find('action=order|result=ready|reason=none',1,true),'Log prepared orders separately from executed actions')
print('Group settlement UI: treaty effects, visible promises, formalize/adopt and separate confirmation passed')

-- Reproduce automatic/open room -> Groups -> room without history over picker.
local reopen_title=ui.title
click('open');assert(not ui.message_view and controls.th_group_picker.visible,'Group browser must suspend message rendering')
local opens=ui.latest
-- The browser sorts by activity; the full journal title is in the tooltip.
for i=1,6 do
    if controls['th_group_choice_'..i].tooltip:find(reopen_title,1,true) then click('choice_'..i);break end
end
assert(ui.message_view and ui.latest==opens+1,'Explicit room opening starts at the latest message')
assert(controls.th_group_terms.text=='Условия' and not ui.text:find('СОГЛАШЕНИЕ',1,true),'Reopening a journal defaults to dialogue')
click('terms')
room.agreement.decisions={};panel.changed(room.id)
assert(controls.th_group_discuss.visible and not controls.th_group_approve.visible,'Consent request precedes accepting')
assert(ui.subtitle:find('Согласовать',1,true),'Current next step must be visible outside scrolling history')
local discussed
chat.discuss=function(id) discussed=id;return true end
click('discuss');assert(discussed==room.id and executed==1)
room.agreement.decisions={m='accept',h='accept'};panel.changed(room.id)
assert(controls.th_group_approve.visible and ui.subtitle:find('Принять',1,true))
room.agreement_error='resolves_dispute';panel.changed(room.id)
assert(not ui.text:find('поселение и суммы',1,true) and ui.text:find('спор',1,true),'Show real rejected-draft reason')
room.agreement_error=nil;click('approve')
assert(controls.th_group_confirm.visible and ui.subtitle:find('Исполнить',1,true))
print('Group navigation/workflow: selector suspension, reopen latest, ordered consent/accept/confirm and precise errors passed')

room.agreement={revision=5,status='discussion',affected={a=true,m=true,h=true},
 decisions={a='accept',h='accept',m='refuse'},terms={payments={},diplomacy={{kind='coalition',target='enemy',members={'a','h','m'},minimum=2}}}}
panel.changed(room.id)
assert(controls.th_group_approve.visible and ui.subtitle:find('Принять',1,true),'A threshold coalition can proceed with its consenting minimum')

-- Confederation displays absorption direction and the actual campaign effect.
room.agreement={revision=6,status='discussion',affected={m=true,h=true},decisions={m='accept',h='refuse'},
    terms={payments={},diplomacy={{kind='confederation',from='h',to='m',turns=0}}}}
panel.changed(room.id)
assert(ui.text:find('Конфедерация: фракция «Har Ganeth» входит в состав фракции «Cult of Pleasure»',1,true),
    'The card names the absorbed faction first and recipient second')
assert(ui.text:find('поселения и армии',1,true) and ui.text:find('теряет самостоятельность',1,true),
    'Confederation describes its actual merge effects')
click('order')
assert(ui.text:find('Приказом будет навязано:',1,true) and ui.text:find('отказ',1,true)
    and ui.text:find('ещё не исполнен',1,true),'Prepared order retains the refusal and describes future coercion truthfully')
click('cancel');click('terms')
local unchanged=room.agreement
ui.field.text='Обсудим границы без нового проекта'
assert(panel.consume_speak())
replies[#replies]({{key='h',line='Продолжим беседу.',decision='accept'}},
    {payments={{from='h',to='m',amount=999}}})
assert(room.agreement==unchanged and room.agreement.decisions.h=='refuse' and not room.amendment,
    'An ordinary Send cannot revise terms or change consent')
assert(controls.th_group_terms.text=='Условия' and not ui.text:find('СОГЛАШЕНИЕ',1,true),
    'Ordinary replies leave the user in dialogue')
chat.formalize=real_formalize
click('formalize')
assert(controls.th_group_terms.text=='Диалог' and chat.pending(room.id) and ui.subtitle:find('Оформляем',1,true),
    'Explicit drafting opens the terms view and shows pending feedback')
assert(ui.field.visible and ui.speak_btn.visible and ui.speak_btn.interactive==false,
    'Drafting keeps the compose area visible and disables submission while pending')
for _,id in ipairs({'formalize','discuss','order','cancel'}) do
    assert(controls['th_group_'..id].visible and controls['th_group_'..id].interactive==false,
        'Pending drafting retains the visible disabled '..id..' button')
end
local pending_calls=#replies
ui.field.text='Черновик следующего сообщения'
click('order');click('formalize');assert(panel.consume_speak())
assert(#replies==pending_calls and chat.pending(room.id) and ui.field.text=='Черновик следующего сообщения'
    and not controls.th_group_confirm.visible,'Pending controls and stale events cannot execute or consume typed drafts')
replies[#replies]({{key='h',line='Пояснение к новому проекту.'}},
    {dispute='Новый согласуемый пакет',payments={{from='m',to='h',amount=500}}})
assert(room.agreement~=unchanged and room.agreement.terms.payments[1].amount==500 and not chat.pending(room.id),
    'Explicit drafting replaces the reviewed card without starting a consent request')
assert(ui.field.visible and ui.speak_btn.visible and ui.speak_btn.interactive==true
    and controls.th_group_order.interactive==true,'Response restores button interaction without hiding controls')
assert(not controls.th_group_formalize.tooltip:find('Дожидаемся',1,true),'Completed requests clear stale waiting tooltips')
click('terms')
assert(not ui.text:find('Пояснение к новому проекту.',1,true) and not ui.text:find('Оформите полные условия',1,true),
    'Draft extraction text and generated commands stay outside dialogue')
click('terms')
assert(ui.text:find('Пояснение к новому проекту.',1,true),'Draft clarifications are inspectable with the card')
local card_before_message=room.agreement
ui.field.text='Сообщение из карточки'
assert(panel.consume_speak() and controls.th_group_terms.text=='Условия','Sending from terms returns to the dialogue')
replies[#replies]({{key='h',line='Отвечаю в беседе.'}},{payments={{from='h',to='m',amount=777}}})
assert(ui.text:find('Отвечаю в беседе.',1,true) and room.agreement==card_before_message,
    'A message typed under the card stays ordinary dialogue and does not change terms')
click('terms')

-- Historical engine output is storage evidence, not a second technical card.
-- Only clarifications belonging to the most recent explicit draft are shown.
local history=room.messages
history[#history+1]={key='me',line='MEDIATION_SYSTEM_MARKER',system_kind='mediation_result'}
history[#history+1]={key='me',line='Оформить прежний проект',system_kind='draft'}
history[#history+1]={key='h',line='Устаревшее пояснение старого проекта',system_kind='draft_reply'}
history[#history+1]={key='me',line='Group agreement: Former title: complete | confederation: H / M = verified',system_kind='agreement_result'}
history[#history+1]={key='me',line='Оформить последний проект',system_kind='draft'}
history[#history+1]={key='h',line='Актуальное пояснение последнего проекта',system_kind='draft_reply'}
history[#history+1]={key='me',line='Соглашение группы «Старое название»: manual | confederation: H / M = unverified'}
history[#history+1]={key='me',line='Group agreement: Older English title: rolled_back | peace: H / M'}
history[#history+1]={key='me',line='Соглашение группы «Совет»: мы продолжим обсуждение.'}
history[#history+1]={key='h',line='Group agreement: Story title: complete | This is a character quotation.'}
local retained_count=#history
panel.changed(room.id)
assert(ui.text:find('Актуальное пояснение последнего проекта',1,true)
    and not ui.text:find('Устаревшее пояснение',1,true) and not ui.text:find('Пояснение к новому проекту.',1,true),
    'Only the latest draft clarification remains in the terms view')
assert(not ui.text:find('confederation:',1,true) and not ui.text:find('rolled_back',1,true)
    and not ui.text:find('unverified',1,true) and not ui.text:find('MEDIATION_SYSTEM_MARKER',1,true),'Raw execution codes are absent from the card')
click('terms')
assert(not ui.text:find('Старое название',1,true) and not ui.text:find('Older English title',1,true)
    and not ui.text:find('Former title',1,true) and not ui.text:find('MEDIATION_SYSTEM_MARKER',1,true),'Marked and narrowly recognized legacy result summaries stay out of chat')
assert(ui.text:find('мы продолжим обсуждение.',1,true) and ui.text:find('This is a character quotation.',1,true),
    'Similar player prose and character quotations remain visible')
assert(room.messages==history and #history==retained_count and history[#history-3].line:find('unverified',1,true),
    'Presentation filtering preserves all original result metadata')
click('terms')

-- Persisted system seed/title/placeholder can predate localization fixes.
local raw_seed='Оба правителя: сначала обратитесь к игроку. has come to declare war on; What each of them is pursuing (this is real - it is what they are doing now): Morathi: your old enmity with Crone Hellebron'
room.title='Спор: Morathi / Crone Hellebron'
room.internal_dispute_from='m';room.internal_dispute_to='h';room.internal_dispute_revision=6
room.messages={{key='me',line=raw_seed},{key='h',line='User/model English is preserved'}}
room.agreement={revision=6,status='discussion',affected={},decisions={},terms={dispute='Morathi seeks war with Crone Hellebron. '..raw_seed..' Escalation deadline: turn 95',payments={},diplomacy={}}}
panel.changed(room.id)
assert(not ui.text:find('What each',1,true) and not ui.text:find('Оба правителя:',1,true),'Legacy system seed and placeholder are presentation-safe')
assert(not ui.text:find('User/model English is preserved',1,true),'Dialogue stays outside the terms card')
click('terms')
assert(ui.text:find('User/model English is preserved',1,true),'Never rewrite arbitrary character dialogue')
click('terms')
assert(ui.title~='Спор: Morathi / Crone Hellebron','Legacy dispute title is rebuilt from current labels')
assert(room.messages[1].line==raw_seed,'Legacy source context remains intact in storage')
assert(not ui.text:find('Спор: Спор:',1,true),'Generated dispute card has only one prefix')
chat.agreements.prepare=function() return nil,'consent' end
click('order');assert(ui.subtitle:find('Оформить',1,true) and not ui.subtitle:find('Согласовать',1,true)
    and controls.th_group_formalize.visible and not controls.th_group_discuss.visible,
    'Placeholder feedback points to drafting instead of a hidden Discuss button')
assert(ui.subtitle:find('«Оформить»',1,true) and not ui.subtitle:find('«1. Оформить»',1,true),
    'Draft hint uses the actual unnumbered caption')
print('Legacy mediation display localization passed')

panel_deps.labels=dofile('player-labels.lua').new({language=function() return 'ru' end,
 world={leader_name=function(k) return ({m='Морати',h='Хеллеброн'})[k] end},
 localise=function(k) return k end})
room.agreement.terms.diplomacy={{kind='coalition',target='wh2_main_def_unknown',members={'m','h'},minimum=2}}
room.agreement.terms.condition={region='wh3_main_combi_region_unknown',owner='wh2_main_def_unknown',by_turn=0}
panel.changed(room.id)
assert(ui.title=='Спор: Морати / Хеллеброн','Stored English room title resolves to localized game identities')
assert(not ui.text:find('wh2_main',1,true) and not ui.text:find('wh3_main',1,true),'Targets and region labels never expose keys')
assert(ui.text:find('Неизвестный правитель',1,true) and ui.text:find('Неизвестное поселение',1,true),'Missing localization has a Russian fallback')

-- A linked original revision must not hide an amendment's actual grievance.
local legacy_description=room.agreement.terms.dispute
room.amendment={dispute='Верните пограничную крепость и возместите ущерб.',payments={},diplomacy={}}
panel.changed(room.id)
assert(ui.text:find('Верните пограничную крепость и возместите ущерб.',1,true),'Player must review the amendment grievance verbatim')
room.amendment.dispute=legacy_description
panel.changed(room.id)
assert(ui.text:find(legacy_description,1,true),'Even a copied legacy description must remain visible in an amendment')
room.amendment=nil
room.agreement.terms.dispute='Новая претензия: нарушение границ требует объяснений.'
panel.changed(room.id)
assert(ui.text:find('Новая претензия: нарушение границ требует объяснений.',1,true),'Arbitrary replacement prose is not a generated placeholder')
room.agreement_error='commitments';panel.changed(room.id)
assert(ui.text:find('«Оформить»',1,true) and ui.text:find('исправленный проект',1,true),
    'Rejected promises direct the player to retry drafting with the visible button')
ui.hide()
for _,name in ipairs({'att','reg','mood'}) do ui.badges[name].visible=false end
ui.frame.visible=true;click('open');group_badges_hidden();click('back')
assert(not ui.badges.att.visible and not ui.badges.reg.visible and not ui.badges.mood.visible,
    'Returning from groups preserves badges hidden by the personal mask view')

-- Native init can rebuild every component before the group wrapper leaves.
click('open')
local stale_badge_touches=0
local old_badges=ui.badges
for _,name in ipairs({'att','reg','mood'}) do
    old_badges[name].SetVisible=function()
        stale_badge_touches=stale_badge_touches+1
        error('destroyed badge')
    end
end
ui.panel,ui.frame,ui.field,ui.speak_btn=component(),component(),component(),component()
ui.badges={att=component(),reg=component(),mood=component(),other=component()}
ui.badges.reg.visible=false
controls={}
local rebuilt,reason=pcall(ui.init)
assert(rebuilt and ui.mode=='talk','Rebuilding the native panel must leave group mode safely: '..tostring(reason))
assert(stale_badge_touches==0,'Never restore a badge from a replaced native panel')
assert(ui.badges.att.visible and not ui.badges.reg.visible and ui.badges.mood.visible,
    'Old group visibility must not overwrite newly built personal badges')
ruler.tick();assert(controls.th_group_open.visible,'Groups opener returns on the new native panel')
click('open');group_badges_hidden()
local failed_restore=0
ui.badges.att.SetVisible=function()
    assert(ui.mode=='talk','Restore mode before touching optional components')
    failed_restore=failed_restore+1;error('destroyed current badge')
end
local closed,close_reason=pcall(ui.hide)
assert(closed and ui.mode=='talk','An expired badge must not prevent leaving groups: '..tostring(close_reason))
assert(failed_restore==1 and not ui.badges.reg.visible and ui.badges.mood.visible,
    'A failed badge restoration must not block other badge restorations')
