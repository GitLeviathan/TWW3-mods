local module=dofile('conversational-envoys.lua')
local state={data={},save=function() end}
local turn,submitted,reports=90,{},{}
local available=true
local deps={state=state,player=function() return 'me' end,now=function() return turn end,
    eligible=function(k) return available and k=='miao' end,
    preview=function(k,from,to) return from=='yuan' and to=='miao', 'invalid parties' end,
    submit=function(k,from,to) submitted[#submitted+1]={k,from,to}; return true end,
    report=function(k,line) reports[#reports+1]=line end,
    encode=function() return 'context' end,roster=function() return {} end}
local api=module.new(deps)
local function reply(stage,from,to,line)
    return {line=line or 'My position',commission={stage=stage,from=from or '',to=to or ''}}
end
local first=api.prepare('miao','Propose confederation to him','me',turn)
assert(first and api.finish(first,reply('clarify','yuan','miao','Should Yuan join me?')))
assert(#submitted==0)
local unanswered=api.prepare('miao','Yes','me',turn)
api=module.new(deps)
local retry=api.prepare('miao','Yes','me',turn)
assert(retry.draft and retry.draft.from=='yuan','Pending/failed clarification answers must preserve understood terms')
assert(api.current(retry) and not api.current(unanswered))
local saved=state.data
api=module.new(deps) -- Re-open after loading the campaign: the short answer must retain terms.
local second=api.prepare('miao','Yes','me',turn)
assert(second.draft.from=='yuan' and second.draft.to=='miao')
assert(api.finish(second,reply('accept','yuan','miao')) and #submitted==1)
api.finish(second,reply('accept','yuan','miao')); assert(#submitted==1)

local third=api.prepare('miao','Ask him again','me',turn)
assert(api.finish(third,reply('decline','yuan','miao','I object')) and #submitted==1)
assert(reports[#reports]=='I object')
local fourth=api.prepare('miao','Would union be wise?','me',turn)
assert(not api.finish(fourth,reply('none')) and #submitted==1)
local invalid=api.prepare('miao','Annex player','me',turn)
assert(api.finish(invalid,reply('accept','me','miao')) and #submitted==1)

local old=api.prepare('miao','Old request','me',turn)
local new=api.prepare('miao','Changed request','me',turn)
assert(api.finish(old,reply('accept','yuan','miao')) and #submitted==1)
turn=turn+1
api.finish(new,reply('accept','yuan','miao')); assert(#submitted==1)
local cross=api.prepare('miao','Cross campaign','me',turn)
state.data={}; api.finish(cross,reply('accept','yuan','miao')); assert(#submitted==1)
state.data=saved
local unavailable=api.prepare('miao','Send','me',turn)
available=false; api.finish(unavailable,reply('accept','yuan','miao')); assert(#submitted==1)
assert(not api.prepare('miao','Unavailable','me',turn))
available=true
deps.preview=function(k,from,to) return (from=='yuan' or from=='alt') and to=='miao', 'invalid parties' end
api=module.new(deps)
local q=api.prepare('miao','Question','me',turn); api.finish(q,reply('clarify','yuan','miao'))
local yes=api.prepare('miao','yes','me',turn)
api.finish(yes,reply('accept','alt','miao'))
assert(#submitted==1,'A short confirmation cannot authorize different parties')
api.cancel('miao')
local topic=api.prepare('miao','Yes','me',turn)
assert(not topic.draft and not api.current(yes),'An explicit different commission must cancel the old clarification')
print('Conversational envoys: clarification, consent, ordinary discussion, validation and stale replies passed')
