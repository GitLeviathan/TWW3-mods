local main=...
assert(type(main)=='string','Pass the actual packaged main.lua')
local first=assert(main:find('if ui and ui.tick and (',1,true))
local last=assert(main:find('\nend',first,true))
local calls=0
local pending=true
local ui={pending_scroll=0,tick=function() calls=calls+1 end,
    needs_scroll_tick=function() return pending end}
local run=assert(loadstring(main:sub(first,last+3)))
setfenv(run,{ui=ui,pcall=pcall,log=function(e) error(e) end})
run();assert(calls==1,'Native follow must receive real ticker updates without a wheel/move event')
pending=false;run();assert(calls==1,'Settled native history must not keep ticking')
ui.pending_scroll=1;run();assert(calls==2,'Keep the stock wheel ticker path')
ui.pending_scroll=0;ui.pending_moved=true;run();assert(calls==3,'Keep the stock move ticker path')
local body=assert(main:match('notify=function%(event%) ([^\r\n]+) end,'),'Pack must wire the native UI message transport')
local command
local factory=assert(loadstring('return function(event) '..body..' end'))
setfenv(factory,{common={call_context_command=function(expression) command=expression end}})
factory()('TalkHammerHistoryLatest')
assert(command=='UiMsg("TalkHammerHistoryLatest")','Dispatch through the native global UiMsg expression')
print('Packed scroll: actual main ticker services native follow and dispatches native UiMsg')
