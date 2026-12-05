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
 return c
end
local parts={};for _,id in ipairs({'th_history_host','th_drag_left','th_drag_right','list_box','vslider'}) do parts[id]=component(id) end
local root,frame,label=component('root'),component('th_frame'),component('th_body')
local created,rows,fail_create,late_layout,pending_max=0,{},false,false,nil
local function create(id,path,parent)
 if fail_create then error('native list unavailable') end
 if path:find('entry',1,true) then
  created=created+1;local c=component(id);rows[#rows+1]=c;return c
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
ui.tick=function() end
ui.show=function(text,title) ui.last_text=text;ui.title=title;if not ui.in_history then ui.lines=nil end;ui.in_history=false;label:SetVisible(true);return true end
ui.show_history=function(header,lines,title) ui.lines=lines;ui.header=header;ui.speaker=title;return ui.render_history() end
ui.render_history=function() ui.in_history=true;return ui.show(table.concat(ui.lines,'\n'),ui.speaker) end
local listeners={};local ruler={counterpart='morathi'}
module.install({ui=ui,ruler=ruler,core={add_listener=function(_,n,e,condition,fn) listeners[e]={condition,fn} end},
 create=create,blocked=function() return blocked end,clean=function(s) return s end})
ui.init()
local lines={string.rep('Long message ',400),'Second message'}
assert(ui.show_history('Deadline: turn 116',lines,'Morathi'))
assert(ui.lines==lines and rows[2].text==lines[1] and #rows[2].text>2200,'Full single messages and original history must survive')
assert(rows[2].h>302 and not label.visible,'Tall message must be a scrollable native row, not a cropped page')
assert(not ui.up.visible and not ui.handle.visible and not ui.track.visible,'Do not leave a second decorative scrollbar')
assert(not frame.moveable,'The message body must not make the entire frame draggable')
local count=created
parts.vslider.props.Value='40'
lines[3]='New message';ui.show_history('Deadline: turn 116',lines,'Morathi')
assert(parts.vslider.props.Value=='40','An arriving reply must preserve the older text being read')
assert(created==count+1,'Reuse unchanged history rows')
parts.vslider.props.Value=parts.vslider.props.maxValue
lines[4]=string.rep('Newest ',100);ui.show_history('Deadline: turn 116',lines,'Morathi')
assert(parts.vslider.props.Value==parts.vslider.props.maxValue,'Follow new messages when already at the bottom')
lines[4]='Live thinking update';ui.render_history();assert(rows[5].text=='Live thinking update' and ui.lines==lines)
parts.vslider.props.Value='40';ruler.counterpart='hellebron'
ui.show_history('',{'A different conversation'},'Hellebron')
assert(parts.vslider.props.Value==parts.vslider.props.maxValue,'A different ruler must start at their latest message')
assert(not rows[2].visible and rows[1].text=='A different conversation','Do not retain another ruler text as a visible row')

parts.th_drag_left.hover=true;ui.tick();assert(frame.moveable)
parts.th_drag_left.hover=false;frame.dragged=true;ui.tick();assert(frame.moveable,'Continue a border-started drag across the body')
frame.dragged=false;ui.tick();assert(not frame.moveable)
parts.th_drag_right.hover=true;enabled=false;ui.apply_drag();assert(not frame.moveable,'Respect the existing drag-off setting')
enabled=true;ui.apply_drag();assert(frame.moveable)
blocked=true;ui.tick();assert(not parts.th_history_host.visible and not frame.moveable,'Do not scroll or drag under an active picker')
blocked=false;parts.th_drag_right.hover=false;ui.tick();assert(parts.th_history_host.visible)
ui.show(string.rep('Plain text ',400),'Notice');assert(rows[1].text==string.rep('Plain text ',400),'Plain long notices must scroll too')
-- Native callback layout can publish its new maximum on the following UI frame.
late_layout=true
ui.show_history('',{string.rep('New history ',400),string.rep('New reply ',400)},'Delayed layout')
parts.vslider.props.maxValue=pending_max
ui.tick();assert(parts.vslider.props.Value==pending_max,'Follow the bottom after the engine publishes deferred list dimensions')
late_layout=false
fail_create=true;ui.panel=component('rebuilt_root')
assert(ui.show_history('',{'Fallback message'},'Fallback'),'Native failure must use the original renderer without recursion')
ui.tick();assert(label.visible and not parts.th_history_host.visible,'Fallback must not leave an empty native list on top of text')
assert(ui.up.visible and ui.down.visible and ui.track.visible,'Fallback must restore the original history controls')
fail_create=false;rows={};ui.panel=component('partial_root');parts.th_history_host=component('new_host');parts.vslider=nil
assert(ui.show_history('',{'Partial initialization'},'Fallback'))
assert(not parts.th_history_host.visible,'A list with missing native descendants must not cover the fallback body')
rows={};ui.panel=component('working_root');parts.th_history_host=component('working_host');parts.vslider=component('vslider')
assert(ui.show_history('',{'Working'},'Working'))
fail_measure=true;assert(ui.show_history('',{'Changed content'},'Working'));ui.tick()
assert(label.visible and ui.up.visible and not parts.th_history_host.visible,'Late row failure must restore a usable original renderer')
print('Conversation scroll: complete messages, native row sizing, reading position, live updates, context isolation and side-only drag passed')
