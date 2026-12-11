-- Match the reduced math library shipped with the campaign Lua runtime.
local standard_huge=math.huge
math.huge=nil
local catalog = dofile('../skaven-undercity-common/catalog.lua')
local function list(items) return {num_items=function() return #items end,item_at=function(_,i)return items[i+1] end} end
local key='wh2_main_skv_clan_skryre'
local current='wh2_dlc12_under_empire_money_crafting_1'
local target='wh2_dlc12_under_empire_money_crafting_2'
local spread='wh2_dlc12_under_empire_warpstone_mine_1'
local lab='wh2_dlc12_special_warlock_lab_1'
local project='wh2_dlc12_under_empire_annexation_doomsday_1'
local states={
 [0]={current=current,direct={target},tree={{current,target}},gold=2500,turns=3,costs={{'skaven_food',4},{'rare_cost',2},{'rare_cost',3}}},
 [1]={current=lab,direct={},tree={},gold=0,turns=0,costs={}},
 [2]={current=nil,build={spread,project,'unknown_real_building'},gold=700,turns=2,costs={}},
 [3]={current='unknown_real_building',queued=spread,direct={target},tree={},gold=0,turns=0,costs={},damaged=true},
}
local slots={}
for i=0,3 do local n=i;slots[i+1]={template_key=function() return 'wh2_dlc12_underempire' end,active=function() return not states[n].inactive end,cqi=function() return 800+n end} end
local player={name=function()return key end,culture=function()return 'wh2_main_skv_skaven' end,is_null_interface=function()return false end,command_queue_index=function()return 22 end,
 treasury=function()return 9000 end,net_income=function()return -100 end}
local owner='host';local set='wh2_dlc12_slot_set_underempire';local manager_owner=player
local region={name=function()return 'city' end,cqi=function()return 514 end,gdp=function()return 2000 end,province_name=function()return 'province' end,
 is_abandoned=function()return false end,is_null_interface=function()return false end,owning_faction=function()return {name=function()return owner end} end,
 adjacent_region_list=function()return list({})end}
local manager={slot_set_key=function()return set end,region=function()return region end,faction=function()return manager_owner end,slots=function()return list(slots)end}
region.foreign_slot_managers=function() return list({manager})end
player.foreign_slot_managers=function()return list({manager})end
local broken,quote_change,blocked,issued=false,false,false,{}
local discovered,unknown_queue,unknown_damage=true,false,false
local unsupported_list=false
local balances={skaven_food=40,rare_cost=9,wh3_dlc29_skv_warpstone=100}
local function cco(context,id,expression)
 if broken then error('CCO unavailable') end
 if context=='CcoCampaignFaction' then
  assert(id==22)
  if expression=='PooledResourceList.Size' then if unsupported_list then return nil end; return 3 end
  local n=tonumber(expression:match('PooledResourceList.At%((%d+)%)'))
  local keys={'skaven_food','rare_cost','wh3_dlc29_skv_warpstone'}
  if n then
   if expression:find('.Key',1,true) then return keys[n+1] end
   if expression:find('.Total',1,true) then return balances[keys[n+1]] end
  end
  if expression:find('PooledResourceContext("skaven_food")',1,true) then
   if expression:find('FactorTotal',1,true) or expression:find('PositiveFactorList',1,true) then return -3 end
  end
  if expression:find('IsContextValid(PooledResourceContext("wh3_dlc29_skv_warpstone"))',1,true) then return balances.wh3_dlc29_skv_warpstone~=nil end
  error('Unexpected faction CCO '..expression)
 end
 assert(context=='CcoCampaignSettlement' and id==514)
 local index=tonumber(expression:match('Index == (%d+)')) or 0
 local s=states[index]
 if expression:find('SkavenDiscoverabilityFactorialList',1,true) then return 72 end
 if expression:find('SkavenDiscoverabilityThreshold',1,true) then return 100 end
 if expression:find('ForeignSlotDiscoveredByFaction',1,true) then return discovered end
 if expression:find('IsContextValid(slot) &&',1,true) then return not s.queued and not s.dismantling and not s.inactive end
 if expression:find('ConstructionItemContext.BuildingLevelRecordContext.Key ==',1,true) then if unknown_queue then return nil end; return expression:find('"'..(s.queued or 'NONE')..'"',1,true)~=nil and not s.dismantling end
 if expression:find('ConstructionItemContext.BuildingLevelRecordContext.Key',1,true) then if unknown_queue then return nil end;return s.queued or '' end
 if expression:find('.IsDismantling',1,true) then return s.dismantling==true end
 if expression:find('.IsEmpty',1,true) then return s.current==nil end
 if expression:find('.BuildingContext.BuildingLevelRecordContext.Key',1,true) then return s.current end
 if expression:find('.BuildingContext.IsDamaged',1,true) then if unknown_damage then return nil end; return s.damaged==true end
 if expression:find('.CanDismantle',1,true) then return s.current~=nil end
 if expression:find('DismantleRefundAmount',1,true) then return 50 end
 if expression:find('CanBuildInCurrentSlot',1,true) then
  local selected=expression:match('Key == "([^"]+)"')
  return not blocked and selected~=s.current
 end
 if expression:find('CreateCost',1,true) then return s.gold+(quote_change and 1 or 0) end
 if expression:find('CreateTime',1,true) then return s.turns end
 if expression:find('PooledResourceTransactionList.Size',1,true) then return #s.costs end
 if expression:find('PooledResourceTransactionList.At(',1,true) then
  local i=tonumber(expression:match('PooledResourceTransactionList.At%((%d+)%)'))+1
  return expression:find('ResourceKey',1,true) and s.costs[i][1] or s.costs[i][2]
 end
 if expression:find('CanAfford',1,true) then return true end
 if expression:find('PossibleUpgradeChainList',1,true) then
  if expression:find('.LevelsList.Size',1,true) then return #(s.tree[tonumber(expression:match('PossibleUpgradeChainList.At%((%d+)%)'))+1] or {}) end
  if expression:find('.LevelsList.At(',1,true) then
   local a,b=expression:match('PossibleUpgradeChainList.At%((%d+)%).LevelsList.At%((%d+)%)')
   return s.tree[tonumber(a)+1][tonumber(b)+1]
  end
  if expression:find('.Size',1,true) then return #s.tree end
 end
 if expression:find('PossibleUpgradeList',1,true) then
  if expression:find('.Size',1,true) then return #(s.direct or {}) end
  return s.direct[tonumber(expression:match('.At%((%d+)%)'))+1]
 end
 if expression:find('PossibleBuildingChainsList',1,true) then
  if expression:find('.Size',1,true) then return #(s.build or {}) end
  return s.build[tonumber(expression:match('.At%((%d+)%)'))+1]
 end
 error('Unexpected settlement CCO '..expression)
end
local env=setmetatable({catalog=catalog,cm={get_local_faction_name=function()return key end,get_faction=function()return player end,get_region=function()return region end},
 common={get_context_value=cco,get_localised_string=function()return 'Город' end,call_context_command=function(_,_,expression) issued[#issued+1]=expression end}},{__index=_G})
env.undercity=setfenv(assert(loadfile('../skaven-undercity-common/undercity.lua')),env)()
local native=setfenv(assert(loadfile('native.lua')),env)()
local jobs,sites=native.scan(player)
assert(#jobs==4,'One deduplicated upgrade, its removal, and two native build candidates, including project')
local site=assert(sites.city)
assert(site.gdp==2000 and site.name=='Город' and site.discovery==72 and site.threshold==100 and site.discovered,'Read real discovery state independently from a risk percent')
assert(site.slots[3].current=='unknown_real_building' and site.slots[3].queued==spread and site.spread_pending,'Read busy slot inventory without offering construction')
assert(#site.pending==1 and site.pending[1].unknown and site.pending[1].damaged,'Unknown/damaged pending effects remain unknown')
local upgrade,removal,project_job
for _,job in ipairs(jobs) do
 if job.kind=='upgrade' then upgrade=job end
 if job.kind=='remove' then removal=job end
 if job.level==project then project_job=job end
 assert(not(job.kind=='remove' and job.current==lab),'Protected laboratory cannot be demolished')
 assert(job.level~='unknown_real_building','Unknown catalog buildings do not get invented quotes/effects')
end
assert(upgrade and project_job)
assert(upgrade.resources.skaven_food==4 and upgrade.resources.rare_cost==5,'Any pooled-resource costs accumulate by exact key')
assert(upgrade.gold==2500 and upgrade.turns==3 and upgrade.slot==800)
states[2].queued='unknown_future_project'
local _,unknown_future=native.scan(player)
assert(unknown_future.city.slots[2].queued=='unknown_future_project','Retain the actual unknown queued building key')
local pending_unknown=false
for _,work in ipairs(unknown_future.city.pending)do if work.level=='unknown_future_project' then pending_unknown=work.unknown end end
assert(pending_unknown and not native.queued(project_job),'Unknown future project blocks forecasting without confirming a different requested construction')
states[2].queued=nil
unknown_queue=true;assert(not native.queued(upgrade),'Unreadable native queue is not proof of acceptance');unknown_queue=false
assert(native.validate(upgrade))
states[0].damaged=true;assert(not native.validate(upgrade),'New damage invalidates the reviewed forecast');states[0].damaged=nil
states[0].costs[1][2]=5;assert(not native.validate(upgrade),'Changed pooled-resource cost invalidates quote');states[0].costs[1][2]=4
states[0].turns=4;assert(not native.validate(upgrade),'Changed construction time invalidates quote');states[0].turns=3
local _,hidden=native.scan(player);discovered=false
_,hidden=native.scan(player);assert(hidden.city.discovered==false,'Undiscovered is a known false state, not missing data');discovered=true
unknown_queue=true;local unsafe,partial=native.scan(player)
assert(#unsafe==0 and partial.city.pending[1].unknown,'Unreadable construction inventory cannot become an empty safe slot');unknown_queue=false
unknown_damage=true
assert(not native.validate(upgrade),'Unreadable damage must not become an undamaged forecast')
local _,uncertain=native.scan(player);assert(uncertain.city.slots[0].unknown and uncertain.city.pending[1].unknown,'Unreadable damage preserves an unknown pending constraint');unknown_damage=false
states[0].direct={};assert(#native.scan(player)==4,'Tree-only upgrades remain available');states[0].direct={target}

quote_change=true;local ok,reason=native.validate(upgrade);assert(not ok and reason=='quote_changed');quote_change=false
owner='new_host';assert(not native.validate(upgrade),'Changing host invalidates old job');owner='host'
states[0].current='changed';assert(not native.validate(upgrade),'Changed building invalidates old job');states[0].current=current
states[0].queued=target;assert(not native.validate(upgrade),'Busy construction rejects old job');assert(native.queued(upgrade),'Read actual accepted queue');states[0].queued=nil
blocked=true;assert(not native.validate(upgrade),'Native availability always rechecked');blocked=false
assert(native.issue(upgrade) and #issued==1 and issued[1]:find('.Construct(',1,true))
assert(not native.queued(upgrade),'Command submission alone is not proof of acceptance')
states[0].dismantling=true;assert(native.queued(removal));states[0].dismantling=nil
local old_slot=slots[1];slots[1]={template_key=old_slot.template_key,active=old_slot.active,cqi=function()return 999 end};assert(not native.validate(upgrade),'Replaced model slot invalidates job');slots[1]=old_slot
local b=native.balances(player)
assert(b.gold==9000 and b.gold_net==-100 and b.food_net==-3 and b.resources.rare_cost==9 and b.warp_available,'Read stock treasury, net income, pooled amounts and food factor total')
unsupported_list=true
player.pooled_resource_manager=function()return {is_null_interface=function()return false end,resource=function(_,resource_key)
 return {is_null_interface=function()return balances[resource_key]==nil end,value=function()return balances[resource_key] end}
end}end
local fallback=native.balances(player)
assert(fallback.resources.skaven_food==40 and fallback.resources.rare_cost==9 and fallback.resources.wh3_dlc29_skv_warpstone==100,'Unavailable CCO resource list falls back to native resource manager for every observed construction cost')
player.pooled_resource_manager=nil;unsupported_list=false
balances.wh3_dlc29_skv_warpstone=nil;assert(not native.balances(player).warp_available,'Only expose a resource available to this clan')
broken=true;b=native.balances(player);assert(b.food_net==nil and b.resources.rare_cost==nil,'Missing CCO is unknown, never zero')
local nojobs,unknown=native.scan(player);assert(#nojobs==0 and unknown.city.discovery==nil,'CCO errors cannot expose unsafe work');broken=false
local single,one=native.scan_manager(manager);assert(#single==4 and one.region=='city')
set='wh2_dlc12_slot_set_underempire_unique'
for _,slot in ipairs(slots)do slot.template_key=function()return 'wh2_dlc12_underempire_laboratory'end end
assert(#native.scan(player)==4,'Special laboratory city included')
set='wh3_dlc29_slot_set_underempire_scruten_startpos'
for _,slot in ipairs(slots)do slot.template_key=function()return 'wh2_dlc12_underempire'end end
assert(#native.scan(player)==4,'Scruten initial city included')
set='wh2_dlc29_slot_set_underempire_endgame';assert(#native.scan(player)==0,'Crisis cities excluded')
set='wh2_dlc12_slot_set_underempire';manager_owner={name=function()return 'other_clan'end};assert(#native.scan(player)==0,'Other clans cities excluded')
manager_owner=player;key='wh2_main_skv_clan_mors';assert(#native.scan(player)==4,'No hardcoded Skryre restriction')
math.huge=standard_huge
print('Skaven native adapter passed: stock availability, identities, quotes, arbitrary resources, inventory, specials and balances')
