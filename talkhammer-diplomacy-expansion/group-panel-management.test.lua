-- Regressions for the native panel's management state transitions. The real
-- group store is used so visible actions must change the persisted room.
local module=dofile('group-panel.lua')
local controls,listeners={},{}
local function component()
    return {visible=true,text='',Visible=function(s) return s.visible end,
        SetVisible=function(s,v) s.visible=v end,SetStateText=function(s,v) s.text=v end,
        GetStateText=function(s) return s.text end,SetInteractive=function(s,v) s.interactive=v end,
        SetTooltipText=function(s,v,source,all_states)
            assert(source=='' and all_states==true,'Native tooltip uses the literal source and all button states')
            s.tooltip=v
        end}
end
local ui={panel=component(),frame=component(),field=component(),speak_btn=component(),mode='talk',compose='personal '}
ui.field.text='draft';ui.speak_btn.text='Say'
function ui.init() return true end
function ui.hide() ui.frame.visible=false end
function ui.deep_find(_,id) controls[id]=controls[id] or component();return controls[id] end
function ui.field_text() return ui.field.text end
function ui.compose_take() local s=ui.compose..ui.field.text;ui.compose='';ui.field.text='';return s end
function ui.show(text,title) ui.text,ui.title=text,title end
function ui.show_history(header,lines,title) ui.text,ui.title=header..table.concat(lines,'\n'),title end
function ui.set_message_view(v) ui.message_view=v end
function ui.set_sub(v) ui.subtitle=v end
local ruler={counterpart='a',tick=function() end,show_conversation=function() ui.mode='talk' end}
local state={data={},save=function() end}
local contacts={a={name='Алиса',faction='Север',allied=true},b={name='Борис',faction='Юг',allied=true}}
local chat=dofile('group-chat.lua').new({state=state,player=function() return 'me' end,now=function() return 7 end,
    contacts=function() return contacts end,ask=function() return true end,timeout=function() end})
local room=assert(chat.create('Council',{'a','b'}))
room.messages={{key='a',line='Граница остаётся мирной.',turn=7}}
local labels={name=function(k) return contacts[k] and contacts[k].name or k end}
local panel=module.install({ui=ui,ruler=ruler,state=state,chat=chat,player=function() return 'me' end,
    labels=labels,
    language=function() return 'ru' end,fold=function(s) return string.lower(s) end,
    index_of=function(s,q) return string.find(s,q,1,true) end,name_of=function(k) return k end,
    core={add_listener=function(_,_,_,filter,callback) listeners={filter,callback} end},
    log=function(s) error(s) end})
local function click(id)
    local event={string='th_group_'..id};assert(listeners[1](event));listeners[2](event);ruler.tick()
end
local function choice(text)
    for i=1,6 do local c=controls['th_group_choice_'..i]
        if c.visible and (string.find(c.text,text,1,true) or string.find(c.tooltip or '',text,1,true)) then click('choice_'..i);return end
    end
    error('No visible choice: '..text)
end
-- The native game string layer can reject UTF-8 text with class patterns.
-- Preview cleaning must retain Cyrillic while reducing control bytes to spaces.
local native_gsub=string.gsub
string.gsub=function(text,pattern,...)
    for i=1,#text do
        if string.byte(text,i)>=128 then
            assert(not string.find(pattern,'[',1,true),'Native class patterns are unsafe on UTF-8 preview text')
            break
        end
    end
    return native_gsub(text,pattern,...)
end
room.messages[1].line='Граница\nмир\tда\r'..string.char(127)..' конец'
ui.init();click('open')
string.gsub=native_gsub
local breaks=0
for i=1,#controls.th_group_choice_1.text do
    local b=string.byte(controls.th_group_choice_1.text,i)
    if b==10 then breaks=breaks+1 else assert(b>=32 and b~=127,'Preview contains a control byte') end
end
assert(breaks==0,'Group list rows use one compact line')
assert(controls.th_group_choice_1.text=='Алиса / Борис · Группа · ход 7','Rows show only participants, type and activity turn')
assert(controls.th_group_choice_1.tooltip:find('Council',1,true),'Full title is available on hover')
assert(controls.th_group_choice_1.tooltip:find('Участники: Алиса / Борис',1,true),'Tooltip names all participants')
assert(controls.th_group_choice_1.tooltip:find('Обсуждение',1,true),'Tooltip includes status')
assert(ui.field.visible and not ui.speak_btn.visible,'Group search uses the compose field without Send')
assert(controls.th_group_quick.visible,'Archive navigation must be discoverable')
assert(not controls.th_group_choice_1.text:find('Граница',1,true),'Recent activity does not crowd the label')
assert(controls.th_group_choice_1.tooltip:find('Граница мир да',1,true),'Recent activity is readable on hover')
ui.field.text='missing';ruler.tick()
assert(not controls.th_group_choice_1.visible,'Search must hide unmatched groups')
assert(controls.th_group_choice_1.tooltip=='','Hidden rows clear their tooltip')
ui.field.text='Борис';ruler.tick()
assert(controls.th_group_choice_1.visible,'Search includes participants')
ui.field.text='Север';ruler.tick()
assert(controls.th_group_choice_1.visible,'Search includes the participant faction supplied by contacts')
labels.faction=function(k) return k=='a' and 'Локализованный союз' or 'Другая сторона' end
ui.field.text='Локализованный союз';ruler.tick()
assert(controls.th_group_choice_1.visible,'Search includes the actual localized faction label')
ui.field.text='';ruler.tick();choice('Council')
assert(controls.th_group_manage.visible and not controls.th_group_picker.visible)
ui.field.text='room draft';ui.compose='prefix '
click('manage')
assert(controls.th_group_choice_1.tooltip=='','Management actions clear the reused room tooltip')
assert(not ui.message_view and not ui.field.visible and not ui.speak_btn.visible,'Management suspends history and compose')
choice('Переименовать')
assert(ui.field.visible and ui.speak_btn.visible,'Rename reuses field and Send button')
ui.field.text='Совет';ui.compose='';assert(panel.consume_speak())
assert(room.custom_title=='Совет' and ui.title=='Совет','Rename persists and returns to the room')
assert(ui.field.text=='room draft' and ui.compose=='prefix ','Rename preserves the room draft')
click('manage');choice('Закрепить')
assert(room.pinned and ui.field.text=='room draft','Pinning preserves the draft')
click('open');assert(controls.th_group_choice_1.text:find('★',1,true),'Pinned rooms have a visible marker')
choice('Совет');click('manage');choice('В архив')
assert(room.archived and not ui.field.visible and not ui.speak_btn.visible,'Archived journal is read-only')
assert(ui.subtitle:find('архив',1,true),'Archived room explains restoration')
local sent=0;local old_send=chat.send
chat.send=function(...) sent=sent+1;return old_send(...) end
panel.consume_speak();click('formalize');click('approve');click('confirm')
assert(sent==0,'Stale Send cannot write to an archived journal')
for _,id in ipairs({'order','approve','confirm','adopt','formalize','discuss','cancel'}) do
    assert(not controls['th_group_'..id].visible,'Archived room hides '..id)
end
click('open');assert(not controls.th_group_choice_1.visible,'Archive is absent from active view')
click('quick');assert(controls.th_group_choice_1.visible,'Archive toggle reveals archived rooms')
choice('Совет');click('manage');choice('Восстановить')
assert(not room.archived and ui.field.visible and ui.field.text=='room draft','Restore returns to editable room and preserves draft')
click('manage');choice('Удалить')
assert(chat.get(room.id) and controls.th_group_picker.visible,'Delete first opens a separate confirmation')
click('back');assert(chat.get(room.id),'Back from confirmation does not delete')
choice('Удалить');choice('Подтвердить удаление')
assert(room.deleted and #chat.view({archived=false})==0 and #chat.view({archived=true})==0,
    'Confirmed deletion removes the visible journal while retaining its internal reference')
click('back')
assert(ui.mode=='talk' and ui.field.text=='draft' and ui.compose=='personal ','Closing manager restores personal draft')

-- Activity ordering and pagination must not accidentally route a click to a
-- different room after an asynchronous list refresh.
for i=1,10 do chat.create('Council '..i,{'a','b'}) end
ui.frame.visible=true;click('open');click('quick')
assert(controls.th_group_next.visible,'More than eight groups are paginated')
click('next');assert(controls.th_group_previous.visible)
click('previous')
local stale={string='th_group_choice_1'}
listeners[2](stale)
chat.create('Newest',{'a','b'})
panel.changed()
ruler.tick()
assert(controls.th_group_picker.visible and not ui.message_view,'An obsolete queued row cannot select its replacement')

-- A finalized linked dispute may have a custom title without losing its
-- factual source identities. Localized labels remain searchable.
local renamed=chat.create('Old source title',{'a','b'})
renamed.internal_dispute_id=91;renamed.internal_dispute_terminal='resolved';renamed.pinned=true
renamed.custom_title='Совет границы'
panel.changed()
ui.field.text='Совет';ruler.tick();choice('Совет границы')
assert(ui.title=='Совет границы' and renamed.internal_dispute_id==91,'Custom dispute title keeps factual linkage')
click('manage');choice('Переименовать');ui.field.text='';assert(panel.consume_speak())
assert(ui.field.visible and ui.speak_btn.visible and renamed.custom_title=='Совет границы','Blank rename stays editable')
click('back');click('manage');click('back')
renamed.messages={{key='me',line='Оба правителя: internal generated instructions',model_prompt='private source prompt'}}
click('open')
assert(not controls.th_group_choice_1.text:find('Оба правителя:',1,true),'List preview summarizes the controlled mediation seed')
assert(controls.th_group_choice_1.text:find(' · Спор · ход ',1,true),'Disputes have an explicit compact type')
assert(not controls.th_group_choice_1.tooltip:find('internal generated',1,true)
    and not controls.th_group_choice_1.tooltip:find('private source',1,true),'Hover never exposes mediation instructions or model prompts')
choice('Совет границы')

-- Large councils retain a short label and reveal every member on hover.
contacts.c={name='Длинное имя третьего правителя',faction='Восток',allied=true}
contacts.d={name='Четвёртый правитель',faction='Запад',allied=true}
local council=assert(chat.create('Очень длинное пользовательское название совета',{'a','b','c','d'}))
council.messages={{key='a',line='Открытая реплика',model_prompt='NEVER SHOW THIS',turn=9}}
click('open');ui.field.text='Очень длинное';ruler.tick()
assert(controls.th_group_choice_1.text=='Алиса / Борис +2 · Группа · ход 9','Large group label retains count without expanding')
assert(controls.th_group_choice_1.tooltip:find(contacts.c.name,1,true)
    and controls.th_group_choice_1.tooltip:find(contacts.d.name,1,true),'Tooltip includes members omitted from the label')
assert(not controls.th_group_choice_1.tooltip:find('NEVER SHOW',1,true),'Only visible posts enter tooltips')
ui.field.text='Совет границы';ruler.tick();choice('Совет границы')

-- Preserve a legacy archived card but prohibit all stale agreement actions.
local attempts=0
chat.agreements={recover=function() end,tick=function() end,prepare=function() attempts=attempts+1;return true end,
    execute=function() attempts=attempts+1;return true end,cancel=function() attempts=attempts+1;return true end}
renamed.archived=true
renamed.agreement={revision=1,status='discussion',affected={},decisions={},terms={payments={},diplomacy={}}}
panel.changed(renamed.id)
click('order');click('approve');click('confirm');click('cancel')
assert(attempts==0 and not ui.speak_btn.visible,'Archived journal guards callbacks before prepare or execute')
print('Group management UI: search, rename, pin, archive, read-only, restore, delete confirmation and drafts passed')
