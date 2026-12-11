local catalog=dofile('../skaven-undercity-common/catalog.lua')
local management=dofile('management.lua')
local key='clan_mors'
local p='wh2_dlc12_under_empire_'
local jobs={
 {region='nuln',slot=1,slot_index=0,level=p..'money_crafting_2',current=p..'money_crafting_1',kind='upgrade',gold=3000,turns=3,resources={}},
 {region='nuln',slot=2,slot_index=1,level=p..'food_kidnappers_2',current=p..'food_kidnappers_1',kind='upgrade',gold=3000,turns=3,resources={}},
 {region='new',slot=3,slot_index=0,level=p..'food_kidnappers_1',kind='build',gold=1000,turns=1,resources={}},
 {region='new',slot=4,slot_index=1,level=p..'annexation_doomsday_1',kind='build',gold=1000,turns=1,resources={}},
}
local sites={nuln={region='nuln',name='Nuln',gdp=1500,targets=2,discovery=20,threshold=100,pending={},slots={[0]={current=jobs[1].current},[1]={current=jobs[2].current},[2]={},[3]={}}},new={region='new',name='New city',gdp=1000,targets=1,discovery=0,threshold=100,pending={},slots={[0]={},[1]={},[2]={},[3]={}}}}
local listeners,scheduled,saved,issued={},{},{},{}
local controls={}
local function element(id)
 if not controls[id] then controls[id]={visible=true,text='',state='active',SetVisible=function(self,v)self.visible=v end,Visible=function(self)return self.visible end,SetState=function(self,v)self.state=v end,SetStateText=function(self,v)self.text=v end,SetInteractive=function(self,v)self.enabled=v end,SetTooltipText=function(self,v)self.tooltip=v end,SetImagePath=function()end,PropagatePriority=function()end,MoveTo=function(self,x,y)self.x,self.y=x,y end,Position=function(self)return self.x or 0,self.y or 0 end,Dimensions=function()return 1280,760 end,SetDockingPoint=function()end,SetMoveable=function()end} end
 return controls[id]
end
local faction={name=function()return key end,is_null_interface=function()return false end,command_queue_index=function()return 10 end}
local valid=true
local fail_slot
local full_scans=0
local first
local env=setmetatable({catalog=catalog,management=management}, {__index=_G})
env.undercity={player=function()return faction end,is_city=function()return true end}
env.native={scan=function()full_scans=full_scans+1;return jobs,sites end,
 scan_manager=function(manager)local result={};for _,job in ipairs(jobs) do if job.region==manager.key then result[#result+1]=job end end;return result,sites[manager.key] end,
 balances=function()return {gold=20000,food_net=10,gold_net=500,resources={},warp_available=true} end,
 validate=function(job)return valid and 'native_slot' or false end,
 issue=function(job)if job.slot==fail_slot then return false,'fixture_rejection' end;issued[#issued+1]=job;return true end,queued=function()return true end}
env.out=function()end
env.common={get_localised_string=function(k)return k end}
env.find_uicomponent=function(_,id)
 if id=='tab_regions' then return {Visible=function()return true end,CurrentState=function()return 'selected' end} end
 return element(id)
end
env.core={get_ui_root=function()return element('root') end,get_or_create_component=function(_,id)return element(id) end,
 add_listener=function(_,name,event,filter,action)listeners[name]={filter=filter,action=action,event=event} end}
env.cm={add_first_tick_callback=function(_,fn)first=fn end,is_multiplayer=function()return false end,is_local_players_turn=function()return true end,
 get_local_faction_name=function()return key end,get_saved_value=function(_,k)return saved[k] end,set_saved_value=function(_,k,v)saved[k]=v end,
 get_region=function(_,key)return {foreign_slot_managers=function()return {num_items=function()return 1 end,item_at=function()return {key=key} end} end} end,
 real_callback=function(_,fn)scheduled[#scheduled+1]=fn end,repeat_real_callback=function()end}
setfenv(assert(loadfile('campaign.lua')),env)()
first()
local function drain() local budget=100;while #scheduled>0 do budget=budget-1;assert(budget>0);table.remove(scheduled,1)() end end
local function click(action)
 local l=assert(listeners.skaven_undercity_management_click)
 local ctx={string='umgr_'..action};assert(l.filter(ctx));l.action(ctx);drain()
end
click('open');assert(controls.umgr_pick1.enabled)
assert(controls.umgr_close.text~='','Close control must have a visible label')
click('pick1');assert(controls.umgr_queue_title.text:find('1',1,true))
click('food');click('pick1');assert(controls.umgr_queue_title.text:find('2',1,true))
click('review');assert(#issued==0,'Review must not issue stock commands')
local before_execute=full_scans
click('review');assert(#issued==2 and issued[1].slot==1 and issued[2].slot==2)
assert(full_scans-before_execute<=2,'Batch submission must not scan every city for every single command')
click('gold');click('pick1');valid=false;click('review');assert(#issued==2,'Stale job must not be sent')
valid=true;click('clear');click('projects');click('all');click('review');click('review');assert(#issued==2,'Special projects excluded from mass selection')
click('pick1');click('review');click('review');assert(#issued==3 and issued[3].level==p..'annexation_doomsday_1')
click('preset');click('preset_slot1')
-- Choose the actual first-level food building through its visible option.
local index;for i,k in ipairs(catalog.starters) do if k==p..'food_kidnappers_1' then index=i end end
assert(index and index<=16);click('preset_option'..index);click('preset_save')
assert(saved.skaven_undercity_management_preset.levels[1]==p..'food_kidnappers_1')
click('preset_all');click('review');click('review');assert(#issued==4 and issued[4].region=='new')
local created=listeners.skaven_undercity_management_created
local ctx={requesting_faction=function()return faction end,region=function()return {name=function()return 'new' end} end}
assert(created.filter(ctx));created.action(ctx);drain();assert(#issued==4,'Default manual preset must never build by itself')
click('mode');click('mode');click('preset_save');assert(#issued==5 and saved.skaven_undercity_management_preset.mode=='auto')
sites.new.discovery=nil;created.action(ctx);drain();assert(#issued==5,'Unknown discovery must block automatic presets')
sites.new.discovery=0
click('gold');click('pick1');click('food');click('pick1');click('review');fail_slot=2;click('review')
assert(#issued==6 and controls.umgr_queue_title.text:find('1',1,true),'Partial acceptance must keep the failed job selected')
fail_slot=nil
for _,event in ipairs({'ForeignSlotBuildingCompleteEvent','ForeignSlotBuildingDismantledEvent','ForeignSlotManagerDiscoveredEvent'}) do
 assert(listeners['skaven_undercity_management_'..event],'Manager must refresh after '..event)
end
print('Skaven campaign: cross-tab queue, review/submit, stale jobs, partial acceptance, explicit projects, fixed presets and safe auto mode passed')
