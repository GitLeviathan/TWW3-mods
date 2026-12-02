-- Reuse the campaign adapter fixture, keeping its locals available to the additional cases.
local f=assert(io.open('gifts.test.lua','r'))
local fixture=f:read('*a'); f:close()
assert(loadstring(fixture..[=[
local requests={}
deps.ask_envoy=function(who,prompt,receive)
    requests[#requests+1]={who=who,prompt=prompt,receive=receive}; return true
end
local correspondence=gifts.install(deps)
local message='Would you accept peace in exchange for 500 gold?'
local letter=assert(correspondence.prepare_conversation('sisters','Ask Malus about peace and reparations','player',current_turn))
assert(correspondence.finish_conversation(letter,{line='I will ask him, though I distrust his promises.',
    commission={stage='accept',kind='letter',from='sisters',to='malus',content=message}}))
assert(#requests==1 and requests[1].who=='malus','Normal sender consent must directly contact the recipient')
assert(requests[1].prompt:find(message,1,true) and requests[1].prompt:find('Answer each question',1,true))
local reply='I require 800 gold and safe passage.'
requests[1].receive(reply,{verdict='counter',gold=0})
for _,key in ipairs({'sisters','malus'}) do
    local transcript=table.concat(history[key],'\n')
    assert(transcript:find(message,1,true) and transcript:find(reply,1,true))
end
assert(news[#news].keys[1]=='sisters' and news[#news].keys[2]=='malus')
local duplicate_news=#news
requests[1].receive('Duplicate',{verdict='accept',gold=0}); assert(#news==duplicate_news)
local next_letter=assert(correspondence.prepare_conversation('sisters','Offer him 700 instead','player',current_turn))
assert(correspondence.finish_conversation(next_letter,{line='I will put it to him.',
    commission={stage='accept',kind='letter',from='sisters',to='malus',content='Would 700 suffice?'}}))
assert(#requests==2 and requests[2].prompt:find(reply,1,true))
requests[2].receive('Agreed in principle.',{verdict='accept',gold=0})
assert(moves==original_moves+1 and not ruler.table_action('sisters',current_turn),'Letters must not create campaign actions or treaty cards')
local refusal=assert(correspondence.prepare_conversation('sisters','Ask again','player',current_turn))
assert(correspondence.finish_conversation(refusal,{line='I will not bother him again.',
    commission={stage='decline',kind='letter',from='sisters',to='malus',content='Again?'}}))
assert(#requests==2)
print('Normal correspondence integration: consent, actual recipient prompt, both histories/news, followup and no mutations passed')
]=],'correspondence-integration'))()
