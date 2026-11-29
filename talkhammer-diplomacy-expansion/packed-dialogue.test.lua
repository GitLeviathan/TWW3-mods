local source=...
-- Execute the actual packed callback prefix, before stock parsing/error handling has side effects.
local prefix=assert(source:match('p2%.post%("/chat/completions", request, function%(err, res%)(.-)ruler%.awaiting%[speaker_key%] = nil'))
local callback=assert(loadstring('return function(diplomacy_expansion,conversation_request,ruler,speaker_key,state) '
    ..prefix..' ruler.awaiting[speaker_key]=nil; return "processed" end'))()
local state={data={}}
local token={campaign=state.data}
local ruler={awaiting={miao=17},expansion_pending_dialogue={miao={}}}
local stale={current_conversation=function() return false end}
assert(callback(stale,token,ruler,'miao',state)==nil and ruler.awaiting.miao==17,'A stale response must leave the newer waiting guard untouched')
-- After a turn change, clear only this expired request's own waiting marker.
ruler.expansion_pending_dialogue.miao=token
callback(stale,token,ruler,'miao',state); assert(ruler.awaiting.miao==nil)
ruler.awaiting.miao=18
local current={current_conversation=function() return true end}
assert(callback(current,token,ruler,'miao',state)=='processed' and ruler.awaiting.miao==nil)
print('Packed normal dialogue: stale callback rejected before stock side effects')
