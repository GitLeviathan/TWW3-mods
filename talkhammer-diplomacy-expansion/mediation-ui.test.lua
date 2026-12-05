local module=dofile('mediation-ui.lua')
local frame={visible=false,Visible=function(self) return self.visible end}
local field={text='hidden draft',GetStateText=function(self) return self.text end}
local ui={frame=frame,field=field,mode='talk',compose='saved prefix',init=function() return true end,
 hide=function() frame.visible=false end}
ui.set_sub=function(s) ui.subtitle=s end
local ruler={counterpart='old',awaiting={},show_conversation=function(k) frame.visible=true;ui.shown=k end}
local groups={present=function(id) ui.group=id;frame.visible=true;return true end}
local picker,mask=false,false
local present=module.new({ui=ui,ruler=ruler,player=function() return 'me' end,
 groups=function() return groups end,busy=function() return picker or mask end})
local requests=0
local function request() requests=requests+1;ruler.pending_field_clear=true;ruler.counterpart='vassal';return true end
assert(not present({from='vassal',to='me',id=1,due=20},request) and requests==0,'A pending hidden draft must not be sent to a different ruler')
assert(field.text=='hidden draft' and ui.compose=='saved prefix' and ruler.counterpart=='old')
field.text='';ui.compose=''
assert(present({from='vassal',to='me',id=1,due=20},request))
assert(ui.shown=='vassal' and ruler.counterpart=='vassal' and requests==1 and not ruler.pending_field_clear,'Native audience field-clear must not erase a later draft')
assert(ui.subtitle and ui.subtitle:find('20',1,true),'Personal petition must show the current deadline after delayed presentation')
assert(not present({from='second',to='me',id=2,due=20},request) and requests==1,'A second audience must wait for dismissal')
assert(not present({from='vassal',to='other',room_id=3}),'A group must also wait for an active personal petition')
ui.hide();field.text='personal text';ui.compose='Draft: '
ui.shown=nil
frame.visible=true
assert(not present({from='other',to='me',id=2,due=20},request) and ui.shown==nil and requests==1,'Visible personal draft must be preserved')
frame.visible=false;picker=true
assert(not present({from='vassal',to='other',room_id=3}))
picker=false;mask=true;assert(not present({from='vassal',to='other',room_id=3}))
mask=false;ruler.accept_shown=true;assert(not present({from='vassal',to='other',room_id=3}))
ruler.accept_shown=nil;ruler.awaiting.vassal=12
assert(not present({from='vassal',to='other',room_id=3}),'Do not interrupt an outstanding ruler response')
ruler.awaiting={};assert(present({from='vassal',to='other',room_id=3}) and ui.group==3)
ui.hide()
groups=nil;assert(not present({from='vassal',to='other',room_id=3}),'No group UI is not a delivered audience')
print('Mediation UI bridge: personal audience, preserved draft, busy/awaiting checks and named group routing passed')
