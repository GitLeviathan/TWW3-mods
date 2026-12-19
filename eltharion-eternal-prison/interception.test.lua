local collection=dofile("collection.lua")
local interception=dofile("interception.lua")
local adapter=dofile("adapter.lua")
local key="wh3_main_sla_nkari"
local second="wh2_main_def_malekith"
local mission="codex_epr_intercept_720077559"
local catalog={[key]={race="slaanesh"},[second]={race="dark_elves"}}
local definitions={
    [key]={faction="seducers",startpos="720077559",mission=mission},
    [second]={faction="naggarond",startpos="2",mission="second_intercept"},
}
local function list(items)
    return {num_items=function()return #items end,item_at=function(_,i)return items[i+1] end}
end
local function faction(name)
    local f={dead=false,characters={},missions={}}
    function f:is_null_interface()return false end
    function f:is_dead()return self.dead end
    function f:is_quest_battle_faction()return self.quest==true end
    function f:is_factions_turn()return true end
    function f:character_list()return list(self.characters)end
    function f:active_missions()return list(self.missions)end
    function f:original_faction_leader_family_member()return self.original end
    function f:name()return name end
    return f
end
local function mission_interface(name) return {mission_record_key=function()return name end} end
local warden,home,other,talons,quest=faction(adapter.faction),faction("seducers"),faction("other"),faction("naggarond"),faction("dummy")
local owners={[adapter.faction]=warden,seducers=home,naggarond=talons}
local turn,stock,issues,locks=10,8,0,0
local paid,issue_ok,cache_attacker=true,true,true
local existing_pool={}
function cco(class,name)
    assert(class=="CcoCampaignFaction")
    return {Call=function(_,query)
        assert(query:find("CharacterRecruitmentPoolEntriesForAgentSubtype",1,true))
        local lord=query:match('CcoAgentSubtypeRecord","([^"]+)')
        return existing_pool[name]==lord and 1 or 0
    end}
end
local raw,by_cqi,events,queued={},{},{},{}
local native={}
local pending
local controller={reconcile=function()locks=locks+1 end,native_prisoners=function()return native end}
local stock_interface={is_null_interface=function()return false end,value=function()return stock end}
function warden:pooled_resource_manager()return {resource=function(_,res)assert(res=="wardens_supply");return stock_interface end} end
local model={
    world=function()return {faction_list=function()return list({warden,home,other,talons,quest})end}end,
    lookup_family_member_by_startpos_id=function(_,id)return raw[id]end,
    pending_battle=function()return pending end,
    campaign_name_key=function()return "wh3_main_combi" end,
}
local cm={
    model=function()return model end,get_faction=function(_,name)return owners[name]end,
    turn_number=function()return turn end,get_family_member_by_cqi=function(_,id)return by_cqi[id]end,
    pending_battle_cache_faction_is_attacker=function()return cache_attacker end,
    callback=function(_,fn)queued[#queued+1]=fn end,
    faction_add_pooled_resource=function(_,owner,res,factor,change)
        assert(owner==adapter.faction and res=="wardens_supply" and factor=="codex_epr_interception")
        if not paid then return false end
        stock=stock+change
        return true
    end,
    trigger_mission=function(_,owner,name,immediate)
        assert(owner==adapter.faction and immediate)
        if not issue_ok then return false end
        assert(#warden.missions==0,"duplicated mission")
        warden.missions[1]=mission_interface(name)
        issues=issues+1
        return true
    end,
    set_active_mission_status_for_faction=function(_,owner,name,status)
        assert(owner==adapter.faction and warden.missions[1]:mission_record_key()==name)
        assert(status=="SUCCEEDED" or status=="CANCELLED")
        warden.missions={}
    end,
}
local core={add_listener=function(_,id,event,check,action)events[event]={check,action}end}
local function fire(event,context)
    local e=assert(events[event],event)
    if e[1]==true or e[1](context) then e[2](context) end
end
local function tick()
    local current=queued
    queued={}
    for _,fn in ipairs(current) do fn() end
end
local function boot(saved)
    local new=assert(collection.new(saved))
    new.catalog=catalog
    local search=interception.new(cm,core,collection,new,catalog,definitions,adapter,controller,function()end)
    search.install()
    tick()
    return new,search
end
local function context(name,f)
    return {faction=function()return f or warden end,mission=function()return mission_interface(name)end}
end
local function family(owner,subtype,cqi)
    local member={is_null_interface=function()return false end,command_queue_index=function()return cqi end}
    local details={is_null_interface=function()return false end, is_unique=function()return true end,
        character_type=function(_,type)return type=="general"end, character_subtype_key=function()return subtype end,
        faction=function()return owner end,family_member=function()return member end}
    member.character_details=function()return details end
    return member,details
end
local state,search=boot()
assert(not search.can_search(key))
assert(not search.start(key) and stock==8)
home.dead,talons.dead=true,true
stock=4
assert(search.can_search(key) and search.status(key)=="supplies")
stock=8
native[key]=true
assert(not search.start(key) and stock==8)
native[key]=nil
paid=false
assert(not search.start(key) and collection.occupied(state)==0 and stock==8)
paid=true
assert(search.start(key) and stock==3 and collection.occupied(state)==1)
assert(search.status(key)=="tracking" and state.search.due==12)
assert(search.status(second)=="busy" and not search.start(second))
assert(search.can_search(second),"An active search must not hide other eligible lords")
assert(not collection.reserve(state,{key=second,race="dark_elves"}))
turn=11
fire("FactionTurnStart",context(mission));tick()
assert(issues==0 and search.status(key)=="tracking")
state,search=boot(state)
assert(collection.occupied(state)==1 and state.search.due==12)
turn=12
fire("FactionTurnStart",context(mission));tick()
assert(issues==1 and search.status(key)=="ready")
state,search=boot(state)
assert(issues==1 and search.status(key)=="ready" and stock==3)
fire("MissionSucceeded",context("unrelated"))
fire("MissionSucceeded",context(mission,other))
assert(collection.count(state)==0)
pending={is_null_interface=function()return false end,quest_mission_key=function()return mission end,
    has_been_fought=function()return true end,ended_with_withdraw=function()return false end,attacker_won=function()return false end}
cache_attacker=false
fire("BattleCompleted");tick()
assert(search.status(key)=="ready")
cache_attacker=true
fire("BattleCompleted");tick()
assert(search.status(key)=="retry" and #warden.missions==0 and state.search.due==13)
search.update()
assert(issues==1 and stock==3)
turn=13
search.update()
assert(issues==2 and search.status(key)=="ready")
warden.missions={}
fire("MissionSucceeded",context(mission))
fire("MissionSucceeded",context(mission))
assert(collection.count(state)==1 and collection.occupied(state)==1 and locks==1 and stock==3)
assert(state.prisoners[key].faction=="seducers" and state.prisoners[key].startpos==definitions[key].startpos)
assert(not search.can_search(key))

state,search=boot()
stock=8
raw[definitions[key].startpos]=family(other,key,77)
assert(not search.start(key),"a lord available after confederation must not be searchable")
raw={}
existing_pool.other=key
assert(not search.start(key),"an existing recruitment pool can contain a recreated lord with a new startpos")
existing_pool={}
assert(search.start(key))
turn=15
search.update()
assert(search.status(key)=="ready" and #warden.missions==1)
local pooled,details=family(other,key,99)
by_cqi[99]=pooled
fire("ScriptEventNewCharacterEnteredRecruitmentPool",{character_details=function()return details end})
tick()
assert(not state.search and collection.occupied(state)==0 and stock==8 and #warden.missions==0)
state,search=boot(state)
assert(not search.start(key) and state.search_pool[key]==99)
other.dead=true
assert(search.start(key))
issue_ok=false
turn=17
search.update()
assert(not state.search and stock==8 and collection.occupied(state)==0)
issue_ok=true
assert(search.start(key))
home.dead=false
fire("FactionAwokenFromDeath");tick()
assert(not state.search and stock==8 and collection.occupied(state)==0)
print("interception: campaign gating, persistent reservation, losses, victory and refunds PASS")
