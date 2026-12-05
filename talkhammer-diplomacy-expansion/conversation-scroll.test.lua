local module=dofile('conversation-scroll.lua')
local fail_measure=false
local function component(id)
 local c={id=id,visible=true,text='',w=695,h=24,props={Value='0',maxValue='0',minValue='0'}}
 function c:Visible() return self.visible end
 function c:SetVisible(v) self.visible=v end
 function c:SetInteractive(v) self.interactive=v end
 function c:SetMoveable(v) self.moveable=v end
 function c:IsDragged() return self.dragged or false end
 function c:IsMouseOverChildren() return self.hover or false end
 function c:AddScriptEventReporter() end
 function c:SetCanResizeHeight(v) end
 function c:SetCanResizeWidth(v) end
 function c:Resize(w,h) self.w,self.h=w,h end
 function c:SetStateText(t) self.text=t end
 function c:TextDimensions() if fail_measure then return nil end;return self.w,math.ceil(#self.text/80)*18 end
 function c:GetProperty(k) return self.props[k] end
 function c:SetProperty(k,v) self.props[k]=v end
 function c:Layout() end
 function c:Position() return 0,0 end
 function c:Dimensions() return self.w,self.h end
 return c
end
local parts={};for _,id in ipairs({'th_history_host','list_clip','list_box','vslider','bottom','top','handle'}) do parts[id]=component(id) end
parts.list_clip.h=302
local viewport,clicks=0,0
local fail_notify,ignore_scroll=false,false
local function native_buttons()
 for _,id in ipairs({'bottom','top'}) do
  parts[id].props.stepSize='10'
  -- The old simulated-click transport silently did nothing in the game.
  parts[id].SimulateLClick=function() end
 end
end
native_buttons()
local function notify(event)
 if fail_notify then error('UI command unavailable') end
 if not parts.th_history_host.visible then return end
 clicks=clicks+1
 local bar=parts.vslider
 local value=event=='TalkHammerHistoryLatest' and tonumber(bar.props.maxValue)
  or tonumber(bar.props.Value)+(event=='TalkHammerHistoryUp' and -40 or 40)
 value=math.max(tonumber(bar.props.minValue),math.min(tonumber(bar.props.maxValue),value))
 bar.props.Value=tostring(value);if not ignore_scroll then viewport=value end
end
local root,frame,label=component('root'),component('th_frame'),component('th_body')
local created,rows,fail_create,late_layout,pending_max=0,{},false,false,nil
local function create(id,path,parent)
 if fail_create then error('native list unavailable') end
 if path:find('entry',1,true) then
  created=created+1;local c=component(id);rows[#rows+1]=c
  function c:Position()
   local y=-viewport
   for _,r in ipairs(rows) do if r==self then return 0,y end;if r.visible then y=y+r.h end end
  end
  return c
 end
 local c=component(id)
 function c:Layout()
  local total=0;for _,r in ipairs(rows) do if r.visible then total=total+r.h end end
  local maximum=tostring(math.max(0,total-302))
  if late_layout then pending_max=maximum else parts.vslider.props.maxValue=maximum end
 end
 return c
end
local ui={panel=root,frame=frame,label=label,mode='talk',up=component('old_up'),down=component('old_down'),track=component('old_track'),handle=component('old_handle')}
local enabled,blocked=true,false
ui.init=function() return true end
ui.deep_find=function(_,id) return parts[id] end
ui.drag_enabled=function() return enabled end
ui.apply_drag=function() frame:SetMoveable(enabled) end
local original_drag=ui.apply_drag
ui.tick=function() end
ui.show=function(text,title) ui.last_text=text;ui.title=title;if not ui.in_history then ui.lines=nil end;ui.in_history=false;label:SetVisible(true);return true end
ui.show_history=function(header,lines,title) ui.lines=lines;ui.header=header;ui.speaker=title;return ui.render_history() end
ui.render_history=function() ui.in_history=true;return ui.show(table.concat(ui.lines,'\n'),ui.speaker) end
local listeners={};local ruler={counterpart='morathi'}
local personal_lines={string.rep('Personal history ',400)}
function ruler.show_conversation(key,fallback)
 ruler.counterpart=key;ui.mode='talk';frame:SetVisible(true)
 return ui.show_history('',personal_lines,key)
end
module.install({ui=ui,ruler=ruler,core={add_listener=function(_,n,e,condition,fn) listeners[e]={condition,fn} end},
 create=create,notify=notify,blocked=function() return blocked end,clean=function(s) return s end})
ui.init()
assert(ui.apply_drag==original_drag,'The expansion must leave the stock TalkHammer drag handler untouched')
ui.apply_drag()
local lines={string.rep('Long message ',400),'Second message'}
assert(ui.show_history('Deadline: turn 116',lines,'Morathi'))
assert(ui.lines==lines and rows[2].text==lines[1] and #rows[2].text>2200,'Full single messages and original history must survive')
assert(viewport==tonumber(parts.vslider.props.maxValue) and viewport>0,'Opening must move the native viewport, not only its slider properties')
assert(parts.bottom.props.stepSize=='10','Native arrow properties must remain untouched')
local latest=viewport
ui.scroll(-1);assert(viewport==latest-40 and not ui.needs_scroll_tick(),'Stock scroll input dispatches Up without keeping latest pinned')
ui.scroll(1);assert(viewport==latest,'Stock scroll input dispatches Down')
assert(rows[2].h>302 and not label.visible,'Tall message must be a scrollable native row, not a cropped page')
assert(not ui.up.visible and not ui.handle.visible and not ui.track.visible,'Do not leave a second decorative scrollbar')
assert(frame.moveable,'Stock TalkHammer dragging remains enabled')
local count=created
parts.vslider.props.Value='40';viewport=40
lines[3]='New message';ui.show_history('Deadline: turn 116',lines,'Morathi')
assert(parts.vslider.props.Value==parts.vslider.props.maxValue,'An arriving reply must default to the latest message')
assert(viewport==tonumber(parts.vslider.props.maxValue),'An arriving reply must move the actual native viewport to latest')
assert(created==count+1,'Reuse unchanged history rows')
parts.vslider.props.Value=parts.vslider.props.maxValue
lines[4]=string.rep('Newest ',100);ui.show_history('Deadline: turn 116',lines,'Morathi')
assert(parts.vslider.props.Value==parts.vslider.props.maxValue,'Follow new messages when already at the bottom')
lines[4]='Live thinking update';ui.render_history();assert(rows[5].text=='Live thinking update' and ui.lines==lines)
parts.vslider.props.Value='40';ruler.counterpart='hellebron'
ui.show_history('',{'A different conversation'},'Hellebron')
assert(parts.vslider.props.Value==parts.vslider.props.maxValue,'A different ruler must start at their latest message')
assert(not rows[2].visible and rows[1].text=='A different conversation','Do not retain another ruler text as a visible row')

enabled=false;ui.apply_drag();assert(not frame.moveable,'Respect the existing stock drag-off setting')
enabled=true;ui.apply_drag();assert(frame.moveable)
blocked=true;ui.tick();assert(not parts.th_history_host.visible and frame.moveable,'A picker hides history without overriding stock drag behavior')
blocked=false;ui.tick();assert(parts.th_history_host.visible)
ui.show(string.rep('Plain text ',400),'Notice');assert(rows[1].text==string.rep('Plain text ',400),'Plain long notices must scroll too')
-- Reopening the same room requests latest explicitly; live redraws do not.
parts.vslider.props.Value='40';viewport=40
ui.scroll_to_latest();ui.show_history('',lines,'Notice')
assert(viewport==tonumber(parts.vslider.props.maxValue) and viewport>40,'Explicit reopen must scroll the existing room to latest')
ui.set_message_view(false)
local saved_lines=ui.lines
ui.tick();ui.show_history('',lines,'Notice');ui.tick()
assert(not parts.th_history_host.visible and not label.visible and not ui.up.visible and not ui.down.visible and not ui.track.visible,'Menus must hide both native and legacy history through paint and tick')
assert(ui.lines==saved_lines,'Suspension must retain conversation data')
-- A picker owns an independent visibility hold, never the base room/menu state.
ui.set_message_overlay('gift_picker',true);ui.set_message_overlay('gift_picker',false)
assert(not parts.th_history_host.visible and not label.visible,'Releasing a gift picker must not expose history on a group selector')
ui.set_message_view(true);ui.scroll_to_latest();ui.show_history('',lines,'Notice')
ui.set_message_overlay('gift_picker',true)
local held_clicks=clicks
parts.vslider.props.maxValue=tostring(tonumber(parts.vslider.props.maxValue)+100)
ui.show_history('',lines,'Notice');ui.tick()
assert(clicks==held_clicks and not parts.th_history_host.visible and not label.visible and not ui.up.visible,'A gift picker must hold native and fallback history hidden through paint and tick')
ui.set_message_overlay('second_picker',true);ui.set_message_overlay('gift_picker',false)
assert(not parts.th_history_host.visible,'Releasing one overlay must retain another named hold')
ui.set_message_overlay('second_picker',false)
assert(parts.th_history_host.visible,'Releasing the final overlay must restore an open room')
local released_clicks=clicks;ui.tick()
assert(clicks==released_clicks,'Overlay release must not revive cancelled deferred follow')
ui.set_message_view(true);ui.scroll_to_latest();ui.show_history('',lines,'Notice')
assert(parts.th_history_host.visible and viewport==tonumber(parts.vslider.props.maxValue),'Returning to a room must restore its latest messages')
-- Native callback layout can publish its new maximum on the following UI frame.
late_layout=true
ui.show_history('',{string.rep('New history ',400),string.rep('New reply ',400)},'Delayed layout')
parts.vslider.props.maxValue=pending_max
ui.tick();assert(parts.vslider.props.Value==pending_max,'Follow the bottom after the engine publishes deferred list dimensions')
assert(viewport==tonumber(pending_max),'Deferred layout retry must update actual viewport')
parts.vslider.props.Value='0';viewport=0
ui.tick();assert(viewport==tonumber(pending_max),'A deferred engine reset to zero must not be mistaken for deliberate reading')
-- A reader movement cancels pending follow, even if a thumb drag has not changed Value yet.
parts.handle.dragged=true;viewport=40
ui.tick();assert(viewport==40,'A dragged thumb must cancel automatic follow')
parts.handle.dragged=false
-- More than one deferred engine layout frame is allowed, but work is bounded.
ui.scroll_to_latest();ui.show_history('',lines,'Notice')
local last_row
for _,row in ipairs(rows) do if row.visible then last_row=row end end
last_row.h=last_row.h+200
parts.vslider.props.maxValue=tostring(tonumber(pending_max)+200)
ui.tick();assert(viewport==tonumber(parts.vslider.props.maxValue),'Follow the first deferred content-height change')
last_row.h=last_row.h+200;parts.vslider.props.maxValue=tostring(tonumber(parts.vslider.props.maxValue)+200)
ui.tick();assert(viewport==tonumber(parts.vslider.props.maxValue),'Follow must survive a second deferred layout frame')
for i=1,8 do ui.tick() end
local settled_clicks=clicks
for i=1,8 do ui.tick() end
assert(clicks==settled_clicks,'Deferred follow must settle without an endless callback loop')
ui.scroll_to_latest();ui.show_history('',lines,'Notice');ui.set_message_view(false)
local hidden_clicks=clicks
parts.vslider.props.maxValue=tostring(tonumber(parts.vslider.props.maxValue)+100)
ui.tick();ui.tick()
assert(clicks==hidden_clicks and not parts.th_history_host.visible,'Cancelled deferred follow cannot dispatch or resurrect history on a menu')
ui.set_message_view(true)
late_layout=false
ruler.show_conversation('morathi','Type below');parts.vslider.props.Value='40';viewport=40
personal_lines[2]='Live personal reply'
ruler.show_conversation('morathi',nil)
assert(viewport==tonumber(parts.vslider.props.maxValue),'A same-ruler live reply must default to the newest message')
ruler.show_conversation('morathi','Type below')
assert(viewport>40 and viewport==tonumber(parts.vslider.props.maxValue),'Explicit same-ruler selection must request latest')
parts.vslider.props.Value='40';viewport=40;frame:SetVisible(false)
ruler.show_conversation('morathi',nil)
assert(viewport>40 and viewport==tonumber(parts.vslider.props.maxValue),'A hidden personal frame must reopen at latest')
parts.vslider.props.Value='40';viewport=40
ruler.show_conversation('hellebron',nil)
assert(viewport>40 and viewport==tonumber(parts.vslider.props.maxValue),'A different personal context must open at latest')
-- A failing native UI command leaves a usable original renderer.
fail_notify=true
assert(ui.show_history('',{string.rep('Callback failure ',400)},'Failed callback'))
assert(label.visible,'Command failure must show fallback')
fail_notify=false
local old_host_visibility=parts.th_history_host.SetVisible
parts.th_history_host.SetVisible=function() error('destroyed frame') end
ui.panel=component('between_frames');ui.tick()
parts.th_history_host.SetVisible=old_host_visibility
fail_create=true;ui.panel=component('rebuilt_root')
assert(ui.show_history('',{'Fallback message'},'Fallback'),'Native failure must use the original renderer without recursion')
ui.tick();assert(label.visible and not parts.th_history_host.visible,'Fallback must not leave an empty native list on top of text')
assert(ui.up.visible and ui.down.visible and ui.track.visible,'Fallback must restore the original history controls')
local fallback_lines={'Older','Middle','Latest'}
ui.show_history('',fallback_lines,'Fallback');ui.view_end=1
fallback_lines[4]='New reply';ui.show_history('',fallback_lines,'Fallback')
assert(ui.view_end==4,'A live reply in legacy fallback must default to the final page')
ui.scroll_to_latest();ui.show_history('',fallback_lines,'Fallback')
assert(ui.view_end==4,'An explicit latest request must select the final legacy page')
ui.set_message_overlay('gift_picker',true);ui.show_history('',fallback_lines,'Fallback');ui.tick()
assert(not label.visible and not ui.up.visible and not ui.down.visible and not ui.track.visible,'A named overlay must hide the legacy fallback too')
ui.set_message_overlay('gift_picker',false)
assert(label.visible and ui.up.visible,'Releasing the final overlay must restore the legacy fallback room')
ui.set_message_view(false);ui.show_history('',{'Menu update'},'Fallback');ui.tick()
assert(not label.visible and not ui.up.visible and not ui.down.visible and not ui.track.visible,'Legacy fallback must remain hidden on menus')
ui.set_message_view(true)
fail_create=false;rows={};ui.panel=component('partial_root');parts.th_history_host=component('new_host');parts.vslider=nil
assert(ui.show_history('',{'Partial initialization'},'Fallback'))
assert(not parts.th_history_host.visible,'A list with missing native descendants must not cover the fallback body')
rows={};ui.panel=component('working_root');parts.th_history_host=component('working_host');parts.vslider=component('vslider')
assert(ui.show_history('',{'Working'},'Working'))
fail_measure=true;assert(ui.show_history('',{'Changed content'},'Working'));ui.tick()
assert(label.visible and ui.up.visible and not parts.th_history_host.visible,'Late row failure must restore a usable original renderer')
-- A successful transport/slider property change must not masquerade as an
-- actual scroll. Detect a stationary tail and show the final legacy page.
fail_measure=false;ignore_scroll=true;viewport=0;rows={}
ui.panel=component('silent_root');parts.th_history_host=component('silent_host')
local silent_lines={string.rep('Silent native command ',400),'Actual last message'}
assert(ui.show_history('',silent_lines,'Silent command'))
assert(not label.visible,'Allow the native command to settle before fallback')
for i=1,7 do ui.tick() end
assert(label.visible and not parts.th_history_host.visible and ui.view_end==#silent_lines,
 'A silent native no-op must be detected from row geometry and retain the latest message')
assert(not ui.needs_scroll_tick(),'Native verification must stop after failure')
print('Conversation scroll: complete messages, native row sizing, latest on updates, context isolation and stock drag passed')
