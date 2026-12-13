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
for _,job in ipairs(jobs) do sites[job.region].slots[job.slot_index].slot=job.slot end
sites.nuln.slots[2]={slot=7,current='wh2_dlc12_special_warlock_lab_1'}
sites.nuln.slots[3]={slot=8,queued=p..'food_kidnappers_1'}
local listeners,scheduled,saved,issued={},{},{},{}
local controls={}
local icon_controls={}
for _,name in ipairs({'close','overview_previous','overview_next','choice_previous','choice_next',
 'details_previous','details_next','queue_previous','queue_next','preset_previous','preset_next',
 'picker_previous','picker_next'}) do icon_controls['umgr_'..name]=true end
local function element(id)
 if not controls[id] or controls[id].stale then controls[id]={visible=true,text='',state='active',SetVisible=function(self,v)assert(type(v)=="boolean","SetVisible requires a boolean for "..id);self.visible=v end,Visible=function(self)assert(not self.stale,"stale native Visible");return self.visible end,SetState=function(self,v)self.state=v end,SetStateText=function(self,v)assert(not icon_controls[id],"Icon-only control has no text state: "..id);self.text=v end,SetInteractive=function(self,v)assert(type(v)=="boolean","SetInteractive requires a boolean for "..id);self.enabled=v end,SetTooltipText=function(self,v)self.tooltip=v end,SetImagePath=function()end,PropagatePriority=function()end,MoveTo=function(self,x,y)self.x,self.y=x,y end,Position=function(self)return self.x or 0,self.y or 0 end,Dimensions=function()return 1280,760 end,SetDockingPoint=function()end,SetMoveable=function()end,IsValid=function(self)return not self.stale end,CurrentState=function(self)return id=='tab_regions' and 'selected' or self.state end,Find=function(self,name,recursive)assert(recursive==false);assert(not self.stale,'stale native parent');if self.find_failure then error('native Find unavailable') end;return {component=element(name)} end} end
 return controls[id]
end
local faction={name=function()return key end,is_null_interface=function()return false end,command_queue_index=function()return 10 end}
local valid=true
local fail_slot
local full_scans=0
local first,placement_callback
local factory_unavailable=false
local env=setmetatable({catalog=catalog,management=management}, {__index=_G})
env.undercity={player=function()return faction end,is_city=function()return true end}
env.native={scan=function()full_scans=full_scans+1;return jobs,sites end,
 scan_manager=function(manager)local result={};for _,job in ipairs(jobs) do if job.region==manager.key then result[#result+1]=job end end;return result,sites[manager.key] end,
 balances=function()return {gold=20000,food_net=10,gold_net=500,resources={},warp_available=true} end,
 validate=function(job)return valid and 'native_slot' or false end,
 issue=function(job)if job.slot==fail_slot then return false,'fixture_rejection' end;issued[#issued+1]=job;return true end,queued=function()return true end}
local expected_ui_error,ui_errors=false,{}
local render_logs={}
env.out=function(message)
 if message:find('|ui_render|',1,true) then render_logs[#render_logs+1]=message;return end
 if message:find('|ui_click|',1,true) or message:find('|ui_probe|',1,true) then return end
 if expected_ui_error then ui_errors[#ui_errors+1]=message;return end
 if not message:find("ready|",1,true) then error("Unexpected campaign error: "..message) end
end
local localized={}
env.common={get_localised_string=function(k)return localized[k] or k end}
env.UIComponent=function(pointer) assert(pointer.component,'Expected Pointer<Component>');return pointer.component end
env.is_uicomponent=function(value)return false end -- Reproduce the reported global predicate failure.
local stock_errors=0
env.find_single_uicomponent=function(parent,name)
 if not env.is_uicomponent(parent) then stock_errors=stock_errors+1;return false end
 local pointer=parent:Find(name,false);return pointer and env.UIComponent(pointer) or false
end
env.find_uicomponent=function(parent,...)
 if not env.is_uicomponent(parent) then return env.find_single_uicomponent(env.core:get_ui_root(),parent) end
 for _,name in ipairs({...})do parent=env.find_single_uicomponent(parent,name);if not parent then return false end end;return parent
end
local real_undercity=setfenv(assert(loadfile('../skaven-undercity-common/undercity.lua')),env)()
env.undercity.find_ui,env.undercity.ui_valid=real_undercity.find_ui,real_undercity.ui_valid
env.core={get_ui_root=function()return element('root') end,get_or_create_component=function(_,id)if factory_unavailable then return false end;return element(id) end,
 add_listener=function(_,name,event,filter,action)listeners[name]={filter=filter,action=action,event=event} end}
env.cm={add_first_tick_callback=function(_,fn)first=fn end,is_multiplayer=function()return false end,is_local_players_turn=function()return true end,
 get_local_faction_name=function()return key end,get_saved_value=function(_,k)return saved[k] end,set_saved_value=function(_,k,v)saved[k]=v end,
 get_region=function(_,key)return {foreign_slot_managers=function()return {num_items=function()return 1 end,item_at=function()return {key=key} end} end} end,
 real_callback=function(_,fn)scheduled[#scheduled+1]=fn end,repeat_real_callback=function(_,fn)placement_callback=fn end}
setfenv(assert(loadfile('campaign.lua')),env)()
first()
local function drain() local budget=100;while #scheduled>0 do budget=budget-1;assert(budget>0);table.remove(scheduled,1)() end end
local function click(action)
 local l=assert(listeners.skaven_undercity_management_click)
 local ctx={string='umgr_'..action};assert(l.filter(ctx));l.action(ctx);drain()
end
local function control(name) return assert(controls['umgr_'..name],name) end
local function slot_action(name,index)
 for row=1,4 do
  local c=control('city_name'..row)
  if c.visible and c.text==name then return 'city_slot'..((row-1)*4+index+1) end
 end
 error('City not visible: '..name)
end
local click_listener=listeners.skaven_undercity_management_click
assert(not click_listener.filter({string='cmgr_preset'}) and not click_listener.filter({string='umgr_city_name1'}))
click('open')
assert(stock_errors==0,'Manager must not invoke fragile global lookup helpers')
assert(control('view_cities').state=='selected' and control('city_name1').visible and control('city_name2').visible)
assert(not control('work_all').visible and not control('slot_panel').visible and not control('preset_heading').visible)
assert(control('close').text=='' and control('close').tooltip=='Закрыть')
assert(control(slot_action('Nuln',2)).text:find('Защищённая',1,true))
assert(control(slot_action('Nuln',3)).text:find('Строится',1,true))
local function upgrade_marker(name,index)
 local action=slot_action(name,index):gsub('city_slot','city_upgrade')
 return control(action)
end
assert(upgrade_marker('Nuln',0).visible and upgrade_marker('Nuln',1).visible)
assert(not upgrade_marker('New city',0).visible)
assert(not upgrade_marker('Nuln',2).visible and not upgrade_marker('Nuln',3).visible)
assert(control(slot_action('Nuln',0)).tooltip:find('Улучшение:',1,true))
local row_two_y=control('city_name2').y
click(slot_action('New city',0))
assert(control('slot_panel').visible and control('choice_title1').text:find('Построить',1,true))
assert(control('city_name2').y>row_two_y+190,'Inline expansion pushes later city rows down')
assert(upgrade_marker('Nuln',0).y==control(slot_action('Nuln',0)).y+4)
click('slot_close');assert(control('city_name2').y==row_two_y)
click(slot_action('Nuln',0));click('choice_pick1')
click('view_work');click('work_income');click('work_open1')
assert(control('work_title1').text:find('Nuln',1,true) and control('choice_pick1').state=='selected')
assert(not control('hide_completed').visible and not control('city_upgrade5').visible)
click('view_cities');click(slot_action('Nuln',1));click('choice_pick1')
assert(control('queue_title').text:find('Выбрано работ: 2',1,true))
click('review');assert(#issued==0,'Review must not issue stock commands')
local before_execute=full_scans
click('review');assert(#issued==2 and issued[1].slot==1 and issued[2].slot==2)
assert(full_scans-before_execute<=2,'Batch submission must not scan every city for every single command')

click(slot_action('Nuln',0));click('choice_pick1')
valid=false;click('review');assert(#issued==2 and control('review').text=='Проверить очередь')
click('queue_remove1');valid=true
assert(control('queue_title').text=='Очередь пуста')

-- Same-slot replacement is exclusive, and its quote must still win at review.
local conversion={region='nuln',slot=1,slot_index=0,level=p..'money_thieves_2',current=p..'money_crafting_1',kind='upgrade',gold=3000,turns=3,resources={}}
jobs[#jobs+1]=conversion;sites.nuln.gdp=3000
click('close');click('open');click('view_cities');click(slot_action('Nuln',0))
assert(control('choice_pick2').visible and control('choice_title2').text:find('Выгодная замена',1,true))
click('choice_pick2');assert(control('queue_title').text:find('замен: 1',1,true))
click('choice_pick1');assert(control('queue_title').text:find('Выбрано работ: 1',1,true) and not control('queue_title').text:find('замен',1,true))
click('choice_pick2');sites.nuln.gdp=100
click('review');assert(#issued==2 and control('review').text=='Проверить очередь')
click('clear');sites.nuln.gdp=3000

-- Special projects keep localised names, warnings and one job across native slots.
local project
for _,job in ipairs(jobs) do if job.slot==4 then project=job;break end end
assert(project)
project.level=p..'annexation_war_camp_1'
local another={};for k,v in pairs(project) do another[k]=v end
another.slot=10;another.slot_index=2
jobs[#jobs+1]=another;sites.new.slots[2].slot=another.slot
local level=catalog.builds[project.level]
localized[level.name_key]='Крысиный король'
level.variants[key]={name_key='fixture_clan_building_title'}
localized.fixture_clan_building_title='Клановый лагерь'
local raw_find=string.find
string.find=function(value,needle,...)
 if needle=='doomsday' or needle=='war_camp' then error('Unsafe project warning search') end
 return raw_find(value,needle,...)
end
click('close');click('open');click(slot_action('New city',1))
assert(control('choice_title1').text:find('Клановый лагерь I',1,true) and control('choice_effect1').text:find('Военный лагерь:',1,true))
click('choice_pick1');click(slot_action('New city',2));click('choice_pick1')
assert(control('queue_title').text:find('Выбрано работ: 1',1,true))
click('review');assert(#issued==2)
click('review');assert(#issued==3 and issued[3].slot==10)
string.find=raw_find
level.variants[key]=nil

-- Exercise retained preset flow while the fragile shared string helpers fail.
local raw_sub,raw_match=string.sub,string.match
string.sub=function(value,first,last)if first==1 then return '' end;return raw_sub(value,first,last)end
string.match=function(value,pattern)if pattern=='^filter_' or pattern:find('^preset_',1,true) then return nil end;return raw_match(value,pattern)end
local switched,switch_error=pcall(function()
 click('preset');assert(control('preset_heading').visible and not control('city_name1').visible)
 click('preset_slot1');assert(control('picker_hint').visible and not control('preset_heading').visible)
 click('picker_cancel');click('view_cities');assert(control('city_name1').visible)
 click('preset');click('preset_slot1')
end)
string.sub,string.match=raw_sub,raw_match
assert(switched,switch_error)
local index
for i,k in ipairs(catalog.starters) do if k==p..'food_kidnappers_1' then index=i end end
assert(index and index<=16);click('preset_option'..index);click('preset_save')
assert(saved.skaven_undercity_management_preset.levels[1]==p..'food_kidnappers_1')
click('preset_all');click('review');click('review');assert(#issued==4 and issued[4].slot==3)
local created=listeners.skaven_undercity_management_created
local ctx={requesting_faction=function()return faction end,region=function()return {name=function()return 'new' end} end}
assert(created.filter(ctx));created.action(ctx);drain();assert(#issued==4,'Manual preset must never build by itself')
click('mode');click('mode');click('preset_save')
assert(#issued==5 and saved.skaven_undercity_management_preset.mode=='auto')
sites.new.discovery=nil;created.action(ctx);drain();assert(#issued==5,'Unknown discovery blocks automatic presets')
sites.new.discovery=0

click('view_cities');click(slot_action('Nuln',0));click('choice_pick1')
click(slot_action('Nuln',1));click('choice_pick1');click('review')
fail_slot=2;click('review');fail_slot=nil
assert(#issued==6 and control('queue_title').text:find('Выбрано работ: 1',1,true),'Partial acceptance keeps the failed job')
click('clear')
local removal={region='new',slot=9,slot_index=3,current=p..'warpstone_mine_2',level=p..'warpstone_mine_2',kind='remove',gold=0,turns=0,resources={}}
jobs[#jobs+1]=removal;sites.new.slots[3]={slot=9,current=removal.current}
sites.new.targets=0;click('close');click('open');click('view_work');click('work_remove')
assert(control('work_open1').visible and not control('work_open2').visible)
click('work_open1');click('choice_pick1');click('review')
assert(control('review').text=='Подтвердить работы и снос')
local before_removal=#issued;sites.new.targets=1;click('review')
assert(#issued==before_removal and control('queue_title').text:find('Выбрано работ: 1',1,true),'New targets block reviewed dismantling')
click('clear');assert(control('overview_empty').visible and not control('work_open1').visible)

-- Four cities fit with one expanded choice; page only larger networks.
for i=1,4 do
 sites['extra'..i]={region='extra'..i,name='Z city '..i,gdp=0,targets=0,discovery=0,threshold=100,pending={},slots={[0]={slot=20+i}}}
end
click('close');click('open');click('view_cities')
assert(control('city_name4').visible and control('overview_next').enabled)
click('overview_next');assert(control('city_name2').visible and not control('city_name3').visible)
click('overview_previous');click(slot_action('Z city 2',0))
assert(control('slot_panel').visible and control('slot_panel').y+196<570,'Expanded fourth city fits above navigation')
sites.extra2=nil
listeners.skaven_undercity_management_ForeignSlotBuildingCompleteEvent.action();drain()
assert(not control('slot_panel').visible,'A removed city cannot leave stale options')

local stale_panel=controls.skaven_undercity_management;stale_panel.stale=true
click('open')
assert(controls.skaven_undercity_management~=stale_panel and control('city_name1').visible)
local stale_control=control('city_slot1');stale_control.stale=true
click('view_cities')
assert(control('city_slot1')~=stale_control,'Invalidated controls are looked up again')
local stale_opener=control('open');stale_opener.stale=true
placement_callback();assert(control('open')~=stale_opener and control('open').visible)
controls.root.find_failure=true;factory_unavailable=true;control('open').stale=true
expected_ui_error=true;local error_count=#ui_errors
placement_callback();placement_callback()
assert(#ui_errors==error_count+1 and ui_errors[#ui_errors]:find('launcher_unavailable',1,true))
controls.skaven_undercity_management.stale=true;click('open')
assert(ui_errors[#ui_errors]:find('Панель подземных городов недоступна',1,true))
expected_ui_error=false;factory_unavailable=false;controls.root.find_failure=false;click('open')
assert(control('city_name1').visible)

-- A complete city needs four finished, known buildings at their own chain limits.
local complete={region='complete',name='A complete city',gdp=0,targets=0,discovery=0,threshold=100,pending={},slots={
 [0]={slot=101,current=p..'money_crafting_2'},[1]={slot=102,current=p..'food_kidnappers_2'},
 [2]={slot=103,current=p..'discovery_deeper_tunnels_1'},[3]={slot=104,current='wh2_dlc12_special_warlock_lab_1'},
}}
sites.complete=complete
click('close');click('open');click('view_cities')
assert(control('city_name1').text==complete.name and not upgrade_marker(complete.name,0).visible)
click('hide_completed')
assert(control('hide_completed').state=='selected' and control('city_name1').text~=complete.name)
local refresh_event=listeners.skaven_undercity_management_ForeignSlotBuildingCompleteEvent
local function rescan() refresh_event.action();drain() end
local slot=complete.slots[0]
slot.current=p..'money_crafting_1'
rescan()
assert(control('city_name1').text==complete.name and not upgrade_marker(complete.name,0).visible,
 'A blocked higher tier keeps the city in view without an available-upgrade marker')
slot.current=p..'money_crafting_2'
for _,state in ipairs({'queued','dismantling','unknown','damaged'}) do
 slot[state]=state=='queued' and p..'money_thieves_2' or true
 rescan()
 assert(control('city_name1').text==complete.name)
 slot[state]=nil
end
local all_sites=sites
sites={complete=complete};rescan()
assert(control('overview_empty').visible and control('overview_empty').text:find('Все города завершены',1,true))
click('hide_completed')
assert(control('city_name1').visible and control('city_name1').text==complete.name)
sites=all_sites
print('Skaven compact campaign: inventory, inline choices, shared review, protected slots, projects, presets and refresh passed')
