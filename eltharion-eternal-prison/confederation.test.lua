local collection=dofile("collection.lua")
local confederation=dofile("confederation.lua")
local adapter=dofile("adapter.lua")
local high_elves="wh2_main_sc_hef_high_elves"
local catalogue={
    tyrion={key="tyrion",race=high_elves}, alastar={key="alastar",race=high_elves},
    alarielle={key="alarielle",race=high_elves}, teclis={key="teclis",race=high_elves},
    malekith={key="malekith",race="dark_elves"},
}
local homes={
    tyrion={startpos="1",faction="eataine"}, alastar={startpos="2",faction="eataine"},
    alarielle={startpos="3",faction="avelorn"}, teclis={startpos="4",faction="loremasters"},
    malekith={startpos="5",faction="naggarond"},
}
local function list(items)
    return {num_items=function()return #items end,item_at=function(_,i)return items[i+1] end}
end
local function faction(name)
    return {name=function()return name end,is_null_interface=function()return false end}
end
local yvresse,eataine,avelorn,loremasters=faction(adapter.faction),faction("eataine"),faction("avelorn"),faction("loremasters")
local characters={}
function yvresse:character_list() return list(characters) end
local by_startpos={}
local function member(key,owner,previous,id,on_map)
    local details={is_null_interface=function()return false end,is_unique=function()return true end,
        character_type=function(_,type)return type=="general"end,character_subtype_key=function()return key end,
        faction=function()return owner end,start_pos_key=function()return id end}
    local fm={is_null_interface=function()return false end,character_details=function()return details end,
        previous_faction=function()return previous end,command_queue_index=function()return tonumber(id) end}
    by_startpos[id]=fm
    if on_map then characters[#characters+1]={
        is_null_interface=function()return false end,family_member=function()return fm end,
    }end
end
member("tyrion",yvresse,eataine,"1",true)
member("alastar",yvresse,nil,"2",false) -- inherited in the recruitment pool
member("alarielle",yvresse,avelorn,"3",false) -- earlier confederation
member("teclis",yvresse,loremasters,"4",true) -- joined via a different mechanic
member("malekith",yvresse,eataine,"5",true)
local queued,check,action,reports={},nil,nil,{}
local cm={get_faction=function()return yvresse end,turn_number=function()return 34 end,
    callback=function(_,fn)queued[#queued+1]=fn end,
    model=function()return {lookup_family_member_by_startpos_id=function(_,id)return by_startpos[id]end}end}
local core={add_listener=function(_,_,event,condition,callback)
    assert(event=="FactionJoinsConfederation")
    check,action=condition,callback
end}
local function tick()
    local batch=queued
    queued={}
    for _,fn in ipairs(batch) do fn() end
end
local function join(incoming,recipient)
    local ctx={faction=function()return incoming end,confederation=function()return recipient end}
    if check(ctx) then action(ctx) end
    tick()
end
local function boot(state)
    confederation.install(cm,core,collection,state,catalogue,homes,adapter,function(count)reports[#reports+1]=count end)
    tick()
end
local confederated={avelorn=true}
function cco(type,key)
    assert(type=="CcoCampaignFaction")
    return {Call=function(_,query)
        assert(query:find(adapter.faction,1,true))
        return confederated[key] or false
    end}
end
local state=collection.new()
boot(state)
assert(state.serving.alarielle and reports[1]==1 and state.chambers==2)
assert(not state.serving.teclis and not state.serving.malekith)
join(eataine,loremasters)
assert(not state.serving.tyrion)
join(eataine,yvresse)
assert(state.serving.tyrion and state.serving.alastar and reports[2]==2)
assert(collection.count(state)==3 and collection.occupied(state)==0 and state.chambers==4)
assert(collection.next_price(state)==500)
assert(not collection.reserve(state,catalogue.tyrion))
assert(collection.buy(state,500,function(cost)return cost==500 end))
assert(state.chambers==5 and collection.next_price(state)==1000)
confederated.eataine=true
state=collection.new(state)
boot(state);join(eataine,yvresse)
local count,total=collection.progress(state,catalogue,high_elves)
assert(count==3 and total==4 and #reports==2)
assert(state.chambers==5 and state.free_chambers==3 and collection.next_price(state)==1000)
print("confederation: first accession, inherited recruitment pool, old campaigns and idempotent expansion PASS")
