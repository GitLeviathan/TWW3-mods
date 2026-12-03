local f=assert(io.open('gifts.test.lua','r')); local fixture=f:read('*a'); f:close()
assert(loadstring(fixture..[=[
local reactions={}
deps.reactions={install=function(_,api)
    assert(api.ask and api.report and api.owner_of)
    return {confirmed=function(gift)
        assert(city_owners[gift.region]==gift.to,'Never announce an unconfirmed gift')
        reactions[#reactions+1]=gift
    end}
end}
dead.sisters=nil; dead.kislev=nil; player_vassal=true; async_transfer=false
local service=gifts.install(deps)
local function make()
    city_owners.faraway='sisters'
    local gift=assert(service.prepare('sisters','', 'player',current_turn,{region='faraway',recipient='kislev'}))
    service.finish(gift,{gift_agreed=true})
    return assert(ruler.table_action('sisters',current_turn))
end
local card=make()
assert(#reactions==0,'Proposing a gift cannot start the exchange')
assert(ruler.settle('sisters',true,{},card.print))
assert(#reactions==1 and reactions[1].from=='sisters' and reactions[1].to=='kislev','Confirmed gift must start donor/recipient exchange')
assert(not ruler.settle('sisters',true,{},card.print) and #reactions==1)
async_transfer=true; card=make()
assert(ruler.settle('sisters',true,{},card.print) and #reactions==1)
city_owners.faraway='kislev'; scheduled()
assert(#reactions==2,'Deferred verification must start the same exchange')
card=make(); assert(ruler.settle('sisters',true,{},card.print)); scheduled()
assert(#reactions==2,'An unconfirmed transfer must not start a reaction')
print('Gift reaction adapter: confirmed single/deferred gifts only, no proposal/failure/duplicate reactions')
]=],'gift-reaction-adapter'))()
