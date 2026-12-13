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
local icon_controls={umgr_close=true,umgr_previous=true,umgr_next=true,umgr_queue_previous=true,umgr_queue_next=true,umgr_preset_previous=true,umgr_preset_next=true,umgr_picker_previous=true,umgr_picker_next=true}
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
local click_listener=listeners.skaven_undercity_management_click
assert(not click_listener.filter({string='cmgr_preset'}) and not click_listener.filter({string='umgr_unknown'}) and not click_listener.filter({string='umgr_row_bg1'}),'Only registered interactive controls belong to the manager dispatcher')
click('open');assert(controls.umgr_pick1.enabled)
assert(controls.umgr_view_city and controls.umgr_queue_toggle,'Redesign must provide city view and compact queue controls')
assert(not controls.umgr_filter_tier.visible,'Secondary filters start collapsed')
assert(controls.umgr_view_list.text=='Все города' and controls.umgr_view_city.text=='По городам','View names must have no prototype letters')
assert(controls.umgr_previous.y==controls.umgr_next.y and controls.umgr_next.y==controls.umgr_all.y,'Paging controls must share a row')
assert(controls.umgr_feedback.y>=controls.umgr_all.y+34,'Feedback must sit below the button row')
assert(stock_errors==0,'Manager must not invoke fragile global lookup helpers')
assert(controls.umgr_place1.text=='Nuln' and controls.umgr_price1.text~='' and controls.umgr_queue_items.text~='','Opening must render rows, prices and queue completely')
assert(controls.umgr_row_selection1.visible==false,'An unselected row requires an explicit false boolean')
assert(not controls.umgr_preset_heading.visible and not controls.umgr_preset_slot1.visible and not controls.umgr_picker_hint.visible,'Preset controls stay hidden on normal tabs')
assert(controls.umgr_close.text=='' and controls.umgr_close.tooltip=='Закрыть','Graphical close button keeps its tooltip without text baseline')
click('pick1');assert(controls.umgr_queue_title.text:find('1',1,true))
click('food')
assert(controls.umgr_detail1.y==controls.umgr_pick1.y,'Ordinary actions must share a row')
click('pick1');assert(controls.umgr_queue_title.text:find('2',1,true))
click('review');assert(#issued==0,'Review must not issue stock commands')
local before_execute=full_scans
click('review');assert(#issued==2 and issued[1].slot==1 and issued[2].slot==2)
assert(full_scans-before_execute<=2,'Batch submission must not scan every city for every single command')
click('gold');click('pick1');valid=false;click('review');assert(#issued==2,'Stale job must not be sent')
valid=true;click('clear');click('projects');click('all');click('review');click('review');assert(#issued==2,'Special projects excluded from mass selection')
click('pick1');click('review');click('review');assert(#issued==3 and issued[3].level==p..'annexation_doomsday_1')
-- Reproduce the input failure when prefix/pattern helpers stop recognizing IDs.
-- Live UI type-check rejection motivates this fault injection; its origin is unknown.
local raw_sub,raw_match=string.sub,string.match
string.sub=function(value,first,last)if first==1 then return '' end;return raw_sub(value,first,last)end
string.match=function(value,pattern)if pattern=='^filter_' or pattern:find('^preset_',1,true) or pattern=='^pick(%d+)$' then return nil end;return raw_match(value,pattern)end
local switched,switch_error=pcall(function()
 click('preset');assert(controls.umgr_preset_heading.visible and not controls.umgr_place1.visible,'Preset hides ordinary rows')
 click('preset_slot1');assert(controls.umgr_picker_hint.visible and not controls.umgr_preset_heading.visible,'Picker hides preset list controls')
 click('picker_cancel');click('projects');assert(controls.umgr_place1.visible,'Normal tabs must remain responsive after leaving preset')
 click('preset');click('preset_slot1')
end)
string.sub,string.match=raw_sub,raw_match
assert(switched,switch_error)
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
local stale_panel=controls.skaven_undercity_management;stale_panel.stale=true
click('open')
assert(controls.skaven_undercity_management~=stale_panel and controls.skaven_undercity_management.visible and controls.umgr_queue_items.text~='','Reopen safely reacquires a native panel after invalidation')
local stale_control=controls.umgr_pick1;stale_control.stale=true;click('gold')
assert(controls.umgr_pick1~=stale_control and controls.umgr_pick1.enabled,'Invalidated controls are looked up again instead of reused')
local stale_refresh_panel=controls.skaven_undercity_management;stale_refresh_panel.stale=true
listeners.skaven_undercity_management_ForeignSlotBuildingCompleteEvent.action();drain()
assert(controls.skaven_undercity_management~=stale_refresh_panel and controls.umgr_queue_items.text~='','Deferred refresh reacquires the panel before calling native Visible')
local stale_opener=controls.umgr_open;stale_opener.stale=true
placement_callback();assert(controls.umgr_open~=stale_opener and controls.umgr_open.visible,'Timer reacquires an invalidated native launcher')
controls.root.find_failure=true;factory_unavailable=true;controls.umgr_open.stale=true
expected_ui_error=true;local error_count=#ui_errors
placement_callback();placement_callback()
assert(#ui_errors==error_count+1 and ui_errors[#ui_errors]:find('launcher_unavailable',1,true),'Unavailable launcher logs once instead of flooding each timer tick')
controls.skaven_undercity_management.stale=true;click('open')
assert(ui_errors[#ui_errors]:find('Панель подземных городов недоступна',1,true),'An unrecoverable native panel produces an actionable error instead of successful partial render')
expected_ui_error=false;factory_unavailable=false;controls.root.find_failure=false;click('open')
assert(controls.umgr_queue_items.text~='','A later valid root can recover the panel')
local raw_find=string.find
string.find=function(value,needle,...)
 if needle=='doomsday' or needle=='war_camp' then error('Live project warning string search did not return') end
 return raw_find(value,needle,...)
end
local project_job
for _,job in ipairs(jobs) do if job.slot==4 then project_job=job end end
assert(project_job,'Project fixture is located by stable slot identity after inventory refresh')
project_job.level=p..'annexation_war_camp_1'
localized['building_culture_variants_name_'..project_job.level..'wh2_main_skv_skavenwh2_main_sc_skv_skaven']='Крысиный король'
render_logs={};click('projects')
assert(controls.umgr_building1.text=='Крысиный король I','Use the native level title rather than the generic chain label')
assert(controls.umgr_all.text=='Только ручной выбор','Actual war-camp project must finish rendering its navigation/footer')
local stages=table.concat(render_logs,'\n')
local warning=assert(stages:find('|row1_warning_ready|',1,true))
local tooltip=assert(stages:find('|row1_tooltip_ready',1,true))
assert(warning<tooltip and stages:find('|all_ready',1,true) and stages:find('|end',1,true),'Diagnostic stages distinguish warning computation, native tooltip and footer completion')
assert(#render_logs<=64,'Rendering diagnostics have a fixed per-click budget')
assert(controls.umgr_pick1.tooltip:find('Военный лагерь:',1,true),'War-camp warning is preserved without substring searches: '..tostring(controls.umgr_pick1.tooltip))
local warcamp=catalog.builds[project_job.level]
warcamp.variants[key]={name_key='fixture_clan_building_title'};localized.fixture_clan_building_title='Клановый лагерь'
click('projects');assert(controls.umgr_building1.text=='Клановый лагерь I','Clan-specific localized title has priority over the generic cultural name')
warcamp.variants[key]=nil
project_job.level=p..'annexation_doomsday_1';click('projects')
assert(controls.umgr_pick1.tooltip:find('Сфера Рока:',1,true),'Doomsday warning is preserved without substring searches')
string.find=raw_find
click('preset');assert(controls.umgr_preset_heading.visible,'Direct preset transition remains available after actual war-camp rendering')
print('Skaven campaign: cross-tab queue, review/submit, stale jobs, partial acceptance, explicit projects, fixed presets and safe auto mode passed')

click('clear');click('gold');click('view_city')
assert(controls.umgr_city_all.visible and controls.umgr_city_all.text=='Все города' and controls.umgr_city_all.state=='selected','All cities is first and default in city view')
local nuln_button,new_button
for i=1,6 do if controls['umgr_city'..i].text=='Nuln' then nuln_button='city'..i elseif controls['umgr_city'..i].text=='New city' then new_button='city'..i end end
assert(nuln_button and new_button)
click(new_button);assert(not controls.umgr_place1.visible,'Individual city scope filters money rows')
click('city_all');assert(controls.umgr_place1.visible,'All cities restores the network list')
assert(controls.umgr_city_income_bg1.visible and not controls.umgr_income_bg1.visible,'All cities in the sidebar uses the right-column background')
click('pick1')
assert(controls.umgr_city_income_selection1.visible and not controls.umgr_income_selection1.visible,'Selection stays inside the right column')
click('view_list');assert(not controls.umgr_city_all.visible,'Full-width view hides sidebar')
assert(controls.umgr_income_bg1.visible and controls.umgr_income_selection1.visible and not controls.umgr_city_income_bg1.visible and not controls.umgr_city_income_selection1.visible,'Switching views restores full-width backgrounds with selection intact')
click('clear');click('food');click('view_city')
assert(controls.umgr_city_row_bg1.visible and not controls.umgr_row_bg1.visible,'Ordinary rows also leave the sidebar uncovered')
click('pick1')
assert(controls.umgr_city_row_selection1.visible and not controls.umgr_row_selection1.visible,'Ordinary row highlight stays inside the right column')
click('clear');click('gold');click('view_list')
click('filters');assert(controls.umgr_filter_tier.visible);click('filters');assert(not controls.umgr_filter_tier.visible)
assert(controls.umgr_gold.text=='Деньги' and controls.umgr_stealth.text=='Маскировка' and controls.umgr_warp.text=='Добыча минералов')
local conversion={region='nuln',slot=1,slot_index=0,level=p..'money_thieves_2',current=p..'money_crafting_1',kind='upgrade',gold=3000,turns=3,resources={}}
jobs[#jobs+1]=conversion;sites.nuln.gdp=3000
click('close');click('open');click('gold')
assert(controls.umgr_alt_pick1.visible and controls.umgr_alt_pick1.enabled,'Profitable native conversion appears beside the same-slot upgrade')
assert(controls.umgr_detail1.y==controls.umgr_pick1.y and controls.umgr_pick1.y==controls.umgr_alt_pick1.y,'Both money options and details must share a row')
click('alt_pick1');assert(controls.umgr_queue_title.text:find('1',1,true))
click('pick1');assert(controls.umgr_queue_title.text:find('1',1,true) and not controls.umgr_queue_title.text:find('2',1,true),'Selecting upgrade replaces conversion for the same slot')
click('alt_pick1');click('view_city');click(new_button)
assert(controls.umgr_queue_title.text:find('1',1,true),'Selection survives city/view changes')
click('city_all');sites.nuln.gdp=100;click('review')
assert(controls.umgr_review.text=='Проверить очередь','A stale monetary recommendation cannot pass review')
click('clear');sites.nuln.gdp=3000
for i=1,9 do sites['extra'..i]={region='extra'..i,name='A city '..i,gdp=0,targets=0,discovery=0,threshold=100,pending={},slots={}} end
click('close');click('open');click('view_city') -- already city view: idempotent
assert(controls.umgr_city_next.enabled,'Large networks paginate city scope independently')
click('city_next');assert(controls.umgr_city_previous.enabled and controls.umgr_city_all.visible)
print('Redesign campaign: all/city scopes, queue persistence, exclusive alternatives, collapsed filters, stale recommendations and city pagination passed')

-- Equivalent projects are one row with an explicit native slot selector.
click('city_all');click('projects');click('clear')
local base_project
for _,j in ipairs(jobs) do if j.slot==4 then base_project=j end end
for i=5,6 do local copy={};for k,v in pairs(base_project) do copy[k]=v end;copy.slot=i;copy.slot_index=i-3;jobs[#jobs+1]=copy end
click('close');click('open');click('projects')
assert(controls.umgr_project_slot1 and controls.umgr_project_slot1.visible,'Grouped projects need an explicit native slot selector')
assert(not controls.umgr_place2.visible,'Equivalent project choices must not appear as repeated rows')
click('project_slot1');click('pick1');assert(controls.umgr_queue_title.text:find('1',1,true))
click('project_slot1');assert(controls.umgr_queue_title.text:find('1',1,true),'Changing a selected project slot moves its one selection')
print('Project presentation: duplicate native slots grouped without duplicate work orders passed')

click('clear');click('city_all')
local removal={region='new',slot=9,slot_index=3,current=p..'warpstone_mine_2',level=p..'warpstone_mine_2',kind='remove',gold=0,turns=0,resources={}}
jobs[#jobs+1]=removal;sites.new.targets=0
click('close');click('open');click('spread');click('spread_mode');click('pick1');click('review')
local accepted_before_demolition=#issued;sites.new.targets=1;click('review')
assert(#issued==accepted_before_demolition and controls.umgr_queue_title.text:find('1',1,true),'New expansion target blocks already-reviewed demolition and retains selection')
click('clear');click('gold');click('view_city');click('city_next')
local destroyed
for i=1,6 do if controls['umgr_city'..i].text=='Nuln' and controls['umgr_city'..i].visible then destroyed='city'..i end end
assert(destroyed);click(destroyed);sites.nuln=nil
listeners.skaven_undercity_management_ForeignSlotBuildingCompleteEvent.action();drain()
assert(controls.umgr_city_all.state=='selected','A vanished selected city falls back to All cities')
print('Refresh regressions: newly available expansion targets and destroyed city scope passed')
