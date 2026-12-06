local paid=0
local api=dofile('agreement.lua').new({player=function() return 'me' end,
    save=function() end,relation=function(k) return k=='me' and 'player' or 'vassal' end,
    balance=function() return 100 end,pay=function() paid=paid+1 end})
local room={members={'b'}}
assert(api.propose(room,{payments={{from='me',to='b',amount=10}}}))
for _,flag in ipairs({'archived','deleted'}) do
    room[flag]=true
    local ok,why=api.prepare(room,true)
    assert(not ok and why==flag,'Read-only group cannot arm execution: '..flag)
    ok,why=api.execute(room,room.agreement.revision,true)
    assert(not ok and why==flag and paid==0,'A stale confirmation cannot bypass group management: '..flag)
    room[flag]=nil
end
assert(api.prepare(room,true),'Restored active group can use the normal confirmation flow')
print('Archived/deleted agreement confirmation guards passed')
