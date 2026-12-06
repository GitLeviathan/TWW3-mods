-- Real renderer + group controller, matching their packaged installation order.
local parts,rows={},{}
local native_find=string.find
local unicode_find_calls=0
string.find=function(value,pattern,...)
 for _,text in ipairs({value,pattern}) do
  for i=1,#text do if string.byte(text,i)>127 then unicode_find_calls=unicode_find_calls+1;return nil end end
 end
 return native_find(value,pattern,...)
end
local function byte_index(text,needle)
 for i=1,#text-#needle+1 do
  local same=true
  for j=1,#needle do if string.byte(text,i+j-1)~=string.byte(needle,j) then same=false;break end end
  if same then return i end
 end
end
local labels=dofile('player-labels.lua').new({language=function() return 'ru' end,
 world={leader_name=function(k) return k=='a' and 'Эльспет фон Дракен' or 'Верховная царица Халида' end}})
local function component(id)
 local c={id=id,text='',visible=true,w=695,h=24,props={Value='0',maxValue='0',minValue='0',stepSize='10'}}
 function c:Visible() return self.visible end
 function c:SetVisible(v) self.visible=v end
 function c:SetInteractive(v) self.interactive=v end
 function c:SetMoveable(v) self.moveable=v end
 function c:IsDragged() return false end
 function c:IsMouseOverChildren() return false end
 function c:AddScriptEventReporter() end
 function c:SetCanResizeHeight() end
 function c:SetCanResizeWidth() end
 function c:Resize(w,h) self.w,self.h=w,h end
 function c:SetStateText(t) self.text=t end
 function c:GetStateText() return self.text end
 function c:TextDimensions() return self.w,math.ceil(#self.text/70)*20 end
 function c:GetProperty(k) return self.props[k] end
 function c:SetProperty(k,v) self.props[k]=v end
 function c:Layout() end
 function c:Position() return 0,0 end
 function c:Dimensions() return self.w,self.h end
 return c
end
local function part(id) if not parts[id] then parts[id]=component(id) end;return parts[id] end
local slider=part('vslider')
part('list_clip').h=302
local function notify(event)
 if not part('th_history_host').visible then return end
 local value=event=='TalkHammerHistoryLatest' and tonumber(slider.props.maxValue)
  or tonumber(slider.props.Value)+(event=='TalkHammerHistoryUp' and -40 or 40)
 value=math.max(0,math.min(value,tonumber(slider.props.maxValue)))
 slider.props.Value=tostring(value);slider.visual=value
end
local ui={panel=part('root'),frame=part('frame'),label=part('body'),field=part('field'),speak_btn=part('speak'),mode='talk',compose=''}
ui.frame.visible=false
function ui.init() return true end
function ui.deep_find(_,id) return part(id) end
function ui.show(text,title) ui.frame.visible=true;ui.label:SetVisible(true);ui.title=title;if not ui.in_history then ui.lines=nil end;ui.in_history=false;return true end
function ui.show_history(header,lines,title) ui.header,ui.lines,ui.speaker=header,lines,title;return ui.render_history() end
function ui.render_history() ui.in_history=true;return ui.show(table.concat(ui.lines or {},'\n'),ui.speaker) end
function ui.hide() ui.frame.visible=false end
function ui.tick() end
function ui.drag_enabled() return true end
function ui.set_sub(s) ui.subtitle=s end
function ui.set_ledger(s) ui.ledger=s end
function ui.clear_ledger() ui.ledger='' end
function ui.field_text() return ui.field.text end
local ruler={counterpart='a',tick=function() end,show_conversation=function(k) ui.show_history('',{'Personal'},k) end}
local current={data={},save=function() end}
local chat=dofile('group-chat.lua').new({state=current,player=function() return 'me' end,now=function() return 113 end,
 contacts=function() return {a={name='Elspeth'},b={name='Khalida'}} end,ask=function() return false end})
local room=chat.create('Dispute: Elspeth / Khalida',{'a','b'})
room.internal_dispute_id=2;room.internal_dispute_from='a';room.internal_dispute_to='b';room.internal_dispute_due=116
for i=1,20 do room.messages[#room.messages+1]={key=i%2==0 and 'a' or 'b',line=string.rep('Message '..i..' ',20)} end
dofile('conversation-scroll.lua').install({ui=ui,ruler=ruler,notify=notify,create=function(id,path,parent)
 local c=component(id)
 if path:find('entry',1,true) then
  rows[#rows+1]=c
  function c:Position()
   local y=-(slider.visual or 0)
   for _,r in ipairs(rows) do if r==self then return 0,y end;if r.visible then y=y+r.h end end
  end
 else
  function c:Layout() local h=0;for _,r in ipairs(rows) do if r.visible then h=h+r.h end end;slider.props.maxValue=tostring(math.max(0,h-302)) end
 end
 return c
end})
local listener
local panel=dofile('group-panel.lua').install({ui=ui,ruler=ruler,state=current,chat=chat,labels=labels,
 player=function() return 'me' end,language=function() return 'ru' end,fold=string.lower,name_of=function(k) return k end,
 index_of=byte_index,log=function(e) error(e) end,
 core={add_listener=function(_,n,e,condition,fn) listener=fn end}})
local function click(id) listener({string='th_group_'..id});ruler.tick();ui.tick() end
assert(panel.present(room.id),'Automatic mediation presentation must succeed')
assert(part('th_history_host').visible and slider.visual==tonumber(slider.props.maxValue) and slider.visual>0)
click('open');assert(part('th_group_picker').visible and not part('th_history_host').visible and not ui.label.visible)
assert(byte_index(part('th_group_choice_1').text,'Эльспет / Халида · Спор · ход ')==1
 and not byte_index(part('th_group_choice_1').text,'\n'),'Localized participants, type and turn use one compact line')
assert(part('th_group_heading').text=='Активные группы · поиск внизу' and part('th_group_action').text=='Новая группа')
assert(part('th_group_back').text=='Назад' and not part('th_group_choice_2').visible,'Unused choices must stay hidden')
panel.changed(room.id);ui.render_history();ui.tick()
assert(not part('th_history_host').visible and not ui.label.visible,'Late paint/tick must not resurrect the group transcript over the browser')
click('choice_1');assert(part('th_history_host').visible and slider.visual==tonumber(slider.props.maxValue),'Reopened group must show newest messages')
local dialogue_scope=ui.lines
room.agreement={revision=1,status='discussion',affected={},decisions={},terms={payments={},diplomacy={}}}
click('terms')
assert(part('th_group_terms').text=='Диалог' and part('th_history_host').visible,'Terms reuse the native scroll host')
assert(ui.lines~=dialogue_scope and byte_index(table.concat(ui.lines,'\n'),'СОГЛАШЕНИЕ'),'The terms scope renders the card')
assert(not byte_index(table.concat(ui.lines,'\n'),'Message 1 '),'Dialogue rows do not leak into terms')
room.messages[#room.messages+1]={key='a',line='Late reply while reviewing'}
panel.changed(room.id);ui.tick()
assert(part('th_group_terms').text=='Диалог' and not byte_index(table.concat(ui.lines,'\n'),'Late reply while reviewing'),
 'An ordinary reply cannot replace the reviewed card with dialogue')
click('terms')
assert(part('th_group_terms').text=='Условия' and byte_index(table.concat(ui.lines,'\n'),'Late reply while reviewing'),
 'Returning to chat reveals the new reply')
assert(not byte_index(table.concat(ui.lines,'\n'),'СОГЛАШЕНИЕ'),'Technical cards never become conversation rows')
slider.props.Value='40';slider.visual=40;ui.tick()
room.messages[#room.messages+1]={key='a',line='Late reply'};panel.changed(room.id);ui.tick()
assert(slider.visual==tonumber(slider.props.maxValue),'A live reply defaults to the latest message')
click('open');click('choice_1');assert(slider.visual==tonumber(slider.props.maxValue),'Explicit reopen returns to latest even in the same room')
ui.hide();ui.tick();assert(not ui.frame.visible)
string.find=native_find
assert(unicode_find_calls==0,'Opening the localized selector must avoid native Unicode pattern matching')
print('Auto group -> group browser -> asynchronous paint -> reopen latest: actual renderer/controller integration passed')
