local gifts = dofile("settlement-gifts.lua")
local owner = {north="donor", south="donor", capital="player"}
local moves, notes, recorded, callbacks, reactions = {}, {}, {}, {}, {}
local delayed, rejected
local faction = {}
for _, key in ipairs({"donor", "player", "recipient"}) do
    faction[key] = { name=function() return key end, is_null_interface=function() return false end,
        is_dead=function() return false end, is_human=function() return key=="player" end }
end
local cm = {get_faction=function(_, key) return faction[key] end, get_local_faction_name=function() return "player" end,
    turn_number=function() return 85 end, callback=function(_, fn) callbacks[#callbacks+1]=fn end}
function cm:get_region(key)
    if owner[key] then return {is_null_interface=function() return false end, owning_faction=function() return faction[owner[key]] end} end
end
function cm:transfer_region_to_faction(key, receiver)
    moves[#moves+1] = key
    if key==rejected then return false end
    if key~=delayed then owner[key]=receiver end
end
local ruler = {counterpart="donor", table_action=function() end, ledger_text=function() end,
    settle=function() end, show_conversation=function() end, publish_status=function() end}
local request
function ruler.talk_to(_, _, selection) request=selection end
local service = gifts.install({cm=cm, ruler=ruler, actions={}, state={data={}, remember=function(_, _, line) notes[#notes+1]=line end},
    reactions={install=function() return {confirmed=function(gift) reactions[#reactions+1]=gift end} end},
    world={name_of=function(key) return key end}, influence={install=function() return {} end},
    localise=function(key) return key:match("^regions_onscreen_(.+)$") end, fold=string.lower,
    language=function() return "ru" end, transcript=function() end,
    chronicle={begin_settlement_gift=function(gift) recorded[gift.region]="started" end,
        finish_settlement_gift=function(gift, ok) recorded[gift.region]=ok end}})

assert(not service.prepare("donor", "", "player", 85, {regions={"north", "capital"}, recipient="recipient"}))
ruler.offer_settlement_gift("donor", {"north", "south", "north"}, "recipient")
assert(request and #request.regions == 2)
local batch = assert(service.prepare("donor", "", "player", 85, request))
assert(service.prompt(batch):find("north, south",1,true))
service.finish(batch, {gift_agreed=true})
local transfer = assert(ruler.table_action("donor", 85))
assert(#moves==0 and not ruler.settle("donor", true, {}, "stale"))
owner.south="player"
assert(not ruler.settle("donor", true, {}, transfer.print) and #moves==0)

owner.south="donor"
batch=assert(service.prepare("donor", "", "player", 85, request))
service.finish(batch, {gift_agreed=true})
delayed="south"
assert(ruler.settle("donor", true, {}, ruler.table_action("donor",85).print))
assert(#moves==2 and owner.north=="recipient" and recorded.north==true and recorded.south=="started")
assert(not ruler.table_action("donor",85))
owner.south="recipient"
assert(table.remove(callbacks,1))()
assert(#reactions==1 and #reactions[1].regions==2,'A batch must produce one exchange after verification of its cities')
assert(recorded.south==true and table.concat(notes,"\n"):find("Передано поселений: 2 из 2",1,true))

owner.north, owner.south, delayed, rejected = "donor", "donor", nil, "south"
batch=assert(service.prepare("donor", "", "player", 85, request))
service.finish(batch, {gift_agreed=true})
assert(ruler.settle("donor", true, {}, ruler.table_action("donor",85).print))
assert(recorded.north and recorded.south==false and owner.south=="donor")
assert(#reactions==2 and #reactions[2].regions==1 and reactions[2].regions[1]=='north','A partial batch must mention only the transferred city')
assert(notes[#notes]:find("1 из 2",1,true) and notes[#notes]:find("south",1,true))
print("Gift batch: shared consent, preflight, delayed transfer, partial outcome and chronicle passed")
