local envoys=dofile('conversational-envoys.lua')
local state={data={},save=function() end}
local turn,submitted,reports=10,{},{}
local captured
-- A reconstructed controller must reject callbacks belonging to its predecessor.
local deps={state=state,player=function() return 'player' end,now=function() return turn end,
 eligible=function(k) return k=='sender' end,roster=function() return {} end,
 encode=function(v) captured=v; return 'encoded' end,report=function(k,line) assert(type(line)=='string','Adapter report requires a readable failure'); reports[#reports+1]=line end,
 preview_letter=function(k,to,content) return to=='recipient' and content~='', 'invalid letter' end,
 submit_letter=function(k,to,content) submitted[#submitted+1]={k,to,content}; return true end}
local ctl=envoys.new(deps)
local function decision(stage,to,content) return {line='My consent or question',commission={stage=stage,kind='letter',from='sender',to=to or '',content=content or ''}} end
local token=assert(ctl.prepare('sender','Ask her whether she needs help','player',turn))
assert(ctl.finish(token,decision('clarify','','Do you need reinforcements?')))
ctl=envoys.new(deps)
token=assert(ctl.prepare('sender','recipient','player',turn))
assert(token.draft.kind=='letter' and token.draft.content=='Do you need reinforcements?','Clarification persists exact message and kind')
assert(ctl.finish(token,decision('clarify','recipient','Do you need reinforcements?')))
token=ctl.prepare('sender','yes','player',turn)
assert(ctl.finish(token,decision('accept','recipient','Give me all your cities')))
assert(#submitted==0,'Short assent cannot authorize changed message')
token=ctl.prepare('sender','yes','player',turn)
assert(ctl.finish(token,decision('accept','recipient','Do you need reinforcements?')) and #submitted==1)
ctl.finish(token,decision('accept','recipient','Do you need reinforcements?')); assert(#submitted==1)
token=ctl.prepare('sender','Send another message','player',turn)
ctl.finish(token,decision('decline','recipient','Another message')); assert(#submitted==1)
token=ctl.prepare('sender','Ask him','player',turn); ctl.finish(token,decision('clarify','','Question'))
token=ctl.prepare('sender','Tell me about your kingdom instead','player',turn)
assert(not ctl.finish(token,decision('none')))
assert(not ctl.prepare('sender','yes','player',turn).draft)
ctl.cancel('sender')
local old_ctl=ctl
local in_flight=old_ctl.prepare('sender','Send a late letter','player',turn)
ctl=envoys.new(deps)
assert(old_ctl.finish(in_flight,decision('accept','recipient','Late after reload')))
assert(#submitted==1,'Reload invalidates callbacks from the previous controller')
local invalid=ctl.prepare('sender','Send invalid','player',turn)
assert(ctl.finish(invalid,decision('accept','recipient','')))
assert(#submitted==1)
local schema=ctl.schema({json_schema={schema={properties={},required={}}}}).json_schema.schema.properties.commission
assert(schema.properties.kind and schema.properties.content)
ctl.context('sender'); assert(captured.current_message)
print('Natural correspondence: persisted recipient/content, exact assent, refusal, cancellation and duplicates passed')
