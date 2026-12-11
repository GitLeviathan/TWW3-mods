local undercity=dofile('undercity.lua')
local function list(t) return {num_items=function() return #t end,item_at=function(_,i)return t[i+1] end} end
local function faction(key,culture) return {name=function()return key end,culture=function()return culture end,is_null_interface=function()return false end} end
local player=faction('clan_mors','wh2_main_skv_skaven')
cm={get_local_faction_name=function()return player:name() end,get_faction=function()return player end}
assert(undercity.player()==player)
player=faction('clan_skryre','wh2_main_skv_skaven');assert(undercity.player()==player)
player=faction('empire','wh_main_emp_empire');assert(undercity.player()==nil)
player=faction('clan_mors','wh2_main_skv_skaven')
local function manager(set,template,owner)
 return {slot_set_key=function()return set end,faction=function()return owner or player end,
 slots=function()return list({{template_key=function()return template end}}) end}
end
assert(undercity.is_city(manager('wh2_dlc12_slot_set_underempire','wh2_dlc12_underempire'),'clan_mors'))
assert(undercity.is_city(manager('wh2_dlc12_slot_set_underempire_unique','wh2_dlc12_underempire_laboratory'),'clan_mors'))
assert(undercity.is_city(manager('wh3_dlc29_slot_set_underempire_scruten_startpos','wh2_dlc12_underempire'),'clan_mors'))
assert(not undercity.is_city(manager('wh2_dlc29_slot_set_underempire_endgame','wh3_main_underempire_endgame'),'clan_mors'))
assert(not undercity.is_city(manager('wh2_dlc12_slot_set_underempire','outpost'),'clan_mors'))
assert(not undercity.is_city(manager('wh2_dlc12_slot_set_underempire','wh2_dlc12_underempire',faction('other','wh2_main_skv_skaven')),'clan_mors'))
local function region(key,owner,ruin,occupied)
return {name=function()return key end,is_abandoned=function()return ruin end,owning_faction=function()return owner end,
foreign_slot_manager_for_faction=function(_,f)assert(f=='clan_mors');return {is_null_interface=function()return not occupied end} end}
end
local other=faction('other','wh2_main_skv_skaven')
local eligible=region('target',other,false,false)
local center={adjacent_region_list=function()return list({eligible,region('own',player,false,false),region('ruin',other,true,false),region('occupied',other,false,true)}) end}
local targets=undercity.targets(center,'clan_mors');assert(#targets==1 and targets[1]:name()=='target')
print('Skaven rules: clans, ownership, normal/laboratory/startpos/endgame and expansion eligibility passed')
