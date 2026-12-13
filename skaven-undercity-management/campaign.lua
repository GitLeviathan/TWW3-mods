local prefix='umgr_'
local layout='ui/campaign ui/skaven_undercity_management/'
local saved_key='skaven_undercity_management_preset'
local inbox_key='skaven_undercity_management_new_cities'
local tabs={'capture','landmark','projects','stealth','food','gold','warp'}
local names={capture='Захват',landmark='Достопримечательности',gold='Деньги',food='Пища',warp='Добыча минералов',spread='Распространение',stealth='Маскировка',other='Достопримечательности',projects='Захват и разрушение',remove='Снос распространения'}
local descriptions={gold='Чистый доход с учётом содержания · сначала быстрее окупится',food='Чистая прибавка пищи за ход · сопутствующие эффекты видны',warp='Производство варп-камня · только доступные клану постройки',spread='Доступные соседи и местный шанс · сначала больше целей',stealth='Снижение обнаруживаемости · показатель и порог, не вероятность',other='Постоянные вспомогательные и уникальные постройки',projects='Только явный ручной выбор · особые последствия при завершении',remove='Снос зданий распространения без доступных соседей'}
local modes={'off','offer','auto'}
local mode_names={off='Вручную',offer='Предложить для новых городов',auto='Автоматически при основании'}
local filter_values={tier={false,1,2,3,4,5},min_gain={false,1,2,5,20,100},max_cost={false,1000,2000,3000,5000},max_turns={false,1,3,5,10},min_targets={false,1,2,3,5},max_discovery={false,20,40,60,80},max_payback={false,5,10,20,40}}
local filter_labels={tier='Уровень',min_gain='Прирост от',max_cost='Цена до',max_turns='Ходов до',min_targets='Соседей от',max_discovery='Обнаруж. до',max_payback='Окуп. до'}
-- Resolve only our concrete control IDs. Input must remain usable when the
-- shared string-prefix helpers reject otherwise valid UI components.
local actions,action_filters,action_indices={},{},{}
local function register_action(action) actions[prefix..action]=action end
for action in pairs(names) do register_action(action) end
for _,action in ipairs({'open','close','preset','view_list','view_city','city_all','city_previous','city_next','filters','horizon','income','queue_toggle','details_close','details_previous','details_next','change_type','spread_mode','sort_direction','filter_reset','previous','next','queue_previous','queue_next','all','clear','mode','preset_save','picker_clear','picker_cancel','picker_previous','picker_next','preset_previous','preset_next','preset_all','review'}) do register_action(action) end
for key in pairs(filter_values) do local action='filter_'..key;register_action(action);action_filters[action]=key end
for kind,count in pairs({pick=5,alt_pick=5,detail=5,project_slot=5,city=6,preset_slot=4,preset_option=16,preset_pick=5}) do
 for index=1,count do local action=kind..index;register_action(action);action_indices[action]={kind=kind,index=index} end
end
local faction_key,opener,panel
local controls,jobs,sites,balances,rows,selection={},{},{},{},{},{}
local filters,reverse,pending={},{},{}
local starter_options={}
local tab,page,queue_page='gold',1,1
local preset={mode='off',levels={'','','',''}}
local draft,picker,picker_page,show_preset=nil,nil,1,false
local missing,preset_page,visible_rows={ },1,{}
local reviewing,busy,refresh_queued=false,false,false
local feedback=''
local view,city_scope,city_page='list',nil,1
local city_visible,visible_alternatives,visible_groups={},{},{}
local filters_open,queue_open,detail_job=false,false,nil
local horizon=20
local project_slots,detail_page={},1
local render,refresh,drain_presets
local function log(text) out('UNDERCITY_MANAGEMENT|'..tostring(text)) end
local render_probe,render_probe_budget=nil,0
local function trace_render(stage,detail)
 if not render_probe or render_probe_budget<=0 then return end
 render_probe_budget=render_probe_budget-1
 log('ui_render|'..render_probe..'|'..stage..(detail and '|'..detail or ''))
end
local function text(key,fallback)
 local value=common.get_localised_string(key)
 return value and value~='' and value~=key and value or fallback
end
local function label(key)
 local b=catalog.builds[key]
 if not b then return key or 'Пусто' end
 local variant=b.variants and b.variants[faction_key]
 local fallback=text('building_levels_onscreen_name_'..key,b.label)
 local name=b.name_key and text(b.name_key,fallback) or fallback
 if variant and variant.name_key then name=text(variant.name_key,name) end
 return name..' '..(({'I','II','III','IV','V'})[b.tier] or tostring(b.tier))
end
local function signed(n)
 if type(n)~='number' then return 'нет данных' end
 local rounded=math.floor(n+.5)
 return (rounded>0 and '+' or '')..rounded
end
local function acquire_panel(create)
 if undercity.ui_valid(panel) then return panel end
 panel=nil;controls={}
 local root=core:get_ui_root()
 local recovered,reason=undercity.find_ui(root,'skaven_undercity_management')
 if not recovered and create then
  local ok,value=pcall(core.get_or_create_component,core,'skaven_undercity_management',layout..'panel.twui.xml')
  if ok and undercity.ui_valid(value) then recovered=value else reason=ok and 'invalid_created_panel' or tostring(value) end
 end
 if recovered then panel=recovered;return panel end
 return nil,'Панель подземных городов недоступна: '..tostring(reason)..'. Закрой и открой окно заново.'
end
local function control(id)
 local current,reason=acquire_panel(false)
 if not current then error(reason) end
 if not undercity.ui_valid(controls[id]) then
  local found,why=undercity.find_ui(current,prefix..id)
  if not found then error('Элемент '..prefix..id..' недоступен: '..tostring(why)) end
  controls[id]=found
 end
 return controls[id]
end
local function visible(id,value) local c=control(id);if c then c:SetVisible(not not value) end end
local function write(id,value) local c=control(id);if c then c:SetStateText(value or '') end end
local function button(id,value,enabled,selected)
 local c=control(id);if not c then return end
 c:SetState(enabled and (selected and 'selected' or 'active') or 'inactive');c:SetInteractive(not not enabled)
 if value then c:SetStateText(value) end
end
local function icon_button(id,tooltip,enabled)
 button(id,nil,enabled)
 control(id):SetTooltipText(tooltip,true)
end
local function save_inbox() cm:set_saved_value(inbox_key,pending) end
local function player_turn()
 local faction=undercity.player()
 return faction and faction:name()==faction_key and cm:is_local_players_turn()
end
local launcher_failure=false
local function place_opener_native()
 local root=core:get_ui_root()
 if not undercity.ui_valid(root) then return false,'invalid_root' end
 if not undercity.ui_valid(opener) then
  opener=undercity.find_ui(root,'umgr_open')
  if not opener then
   local ok,value=pcall(core.get_or_create_component,core,'umgr_open',layout..'open.twui.xml')
   if ok and undercity.ui_valid(value) then opener=value end
  end
  if not opener then return false,'invalid_launcher' end
  opener:PropagatePriority(80);opener:SetInteractive(true);opener:SetTooltipText('Управление своими подземными городами',true)
 end
 local provinces=undercity.find_ui(root,'tab_regions')
 local drop=undercity.find_ui(root,'dropdown_regions')
 local header=drop and undercity.find_ui(drop,'panel','panel_clip','header')
 if not (provinces and provinces:Visible() and provinces:CurrentState():match('^selected') and drop and drop:Visible() and header and header:Visible()) then opener:SetVisible(false);return true end
 local x,y=header:Position();local w,h=header:Dimensions();local ow,oh=opener:Dimensions()
 opener:MoveTo(x+w-ow-8,math.floor(y+(h-oh)/2));opener:SetVisible(true)
 return true
end
local function place_opener()
 local ok,placed,reason=pcall(place_opener_native)
 if not ok or not placed then
  if not launcher_failure then log('launcher_unavailable|'..tostring(ok and reason or placed)) end
  launcher_failure=true
 else launcher_failure=false end
end
local function find_selected(slot) for i,job in ipairs(selection) do if job.slot==slot then return i,job end end end
local function choose(job,enabled)
 local i=find_selected(job.slot);if i then table.remove(selection,i) end
 if enabled then selection[#selection+1]=job end
 reviewing=false;queue_page=1
end
local function selected(job)
 local _,old=find_selected(job.slot)
 return not not (old and old.level==job.level and old.kind==job.kind)
end
local function update_missing()
 missing={}
 local levels=(draft or preset).levels
 if table.concat(levels)=='' then return end
 for key,site in pairs(sites) do
  local plan,reason=management.preset(jobs,site,levels,catalog.builds)
  if (not city_scope or city_scope==key) and (not plan or #plan>0) then missing[#missing+1]={region=key,site=site,plan=plan,reason=reason} end
 end
 table.sort(missing,function(a,b)return a.site.name<b.site.name end)
end
local change_type=false
local function apply_filters()
 if city_scope and not sites[city_scope] then city_scope=nil end
 if tab=='gold' then rows=management.income_groups(jobs,sites,catalog.builds,horizon,city_scope,filters[tab],reverse[tab]);return end
 local allowed={}
 for _,job in ipairs(jobs) do
  local b=catalog.builds[job.level]
  if b and (not city_scope or job.region==city_scope) and (tab=='spread' or tab=='remove' or b.section==tab) then allowed[#allowed+1]=job end
 end
 rows=management.rank(allowed,sites,catalog.builds,tab,filters[tab],reverse[tab],change_type)
 if tab=='projects' then
  local grouped,keys={},{}
  for _,job in ipairs(rows) do
   local key=job.region..':'..job.level..':'..job.kind
   local group=keys[key];if not group then group={key=key,options={}};keys[key]=group;grouped[#grouped+1]=group end
   group.options[#group.options+1]=job
  end
  rows={}
  for _,group in ipairs(grouped) do
   local chosen=1
   for i,job in ipairs(group.options) do if job.slot==project_slots[group.key] or selected(job) then chosen=i end end
   local job=group.options[chosen];job.project_options=group.options;job.project_key=group.key;job.project_index=chosen;rows[#rows+1]=job
  end
 end
end
refresh=function()
 local faction=undercity.player();if not faction or faction:name()~=faction_key then return false end
 local ok,a,b=pcall(native.scan,faction)
 if not ok then feedback='Не удалось прочитать города. Открой окно заново.';log(a);return false end
 jobs,sites=a,b;balances=native.balances(faction)
 for key in pairs(pending) do if not sites[key] then pending[key]=nil end end
 if city_scope and not sites[city_scope] then city_scope=nil end
 update_missing();apply_filters()
 return true
end
local function refresh_region(key)
 local faction=undercity.player();if not faction or faction:name()~=faction_key then return false end
 local ok,region=pcall(function()return cm:get_region(key)end)
 if not ok or not region then return false end
 local rows,site={},nil
 local read_ok,err=pcall(function()
  local managers=region:foreign_slot_managers()
  for i=0,managers:num_items()-1 do
   local manager=managers:item_at(i)
   if undercity.is_city(manager,faction_key) then rows,site=native.scan_manager(manager);break end
  end
 end)
 if not read_ok then log(err);return false end
 for i=#jobs,1,-1 do if jobs[i].region==key then table.remove(jobs,i) end end
 for _,job in ipairs(rows) do jobs[#jobs+1]=job end
 sites[key]=site;balances=native.balances(faction)
 return true
end
local function effect_text(job)
 local d=job.delta
 if not d then return 'Оценка недоступна\nПроверь штатную подсказку' end
 local lines={'Золото '..signed(d.gold)..' · пища '..signed(d.food),'Варп-камень '..signed(d.warp)..' · содерж. '..signed(d.upkeep)}
 if tab=='spread' or tab=='remove' then lines[#lines+1]='Соседей '..job.site.targets..' · шанс '..signed(d.spread)..' п. п.' end
 local s=job.site
 if s.discovered then lines[#lines+1]='ГОРОД УЖЕ ОБНАРУЖЕН' end
 lines[#lines+1]='Обнаруж.: '..(type(s.discovery)=='number' and s.discovery..'; будет '..(s.discovery+d.discovery)..' / '..tostring(s.threshold or '?') or 'нет данных')
 if tab=='gold' then lines[#lines+1]=job.payback<1/0 and 'Окупится за '..math.ceil(job.payback)..' х.' or 'Сейчас не окупается' end
 return table.concat(lines,'\n')
end
local function price_text(job)
 local lines={job.gold..' золота',job.kind=='remove' and 'Штатный снос' or job.turns..' х.'}
 if job.kind=='remove' and type(job.refund_gold)=='number' then lines[#lines+1]='Возврат '..job.refund_gold end
 for key,amount in pairs(job.resources or {}) do lines[#lines+1]=amount..' '..text('pooled_resources_display_name_'..key,key) end
 return table.concat(lines,'\n')
end
local project_warnings={
 wh2_dlc12_under_empire_annexation_doomsday='Сфера Рока: завершение уничтожает поселение и подземный город.',
 wh2_dlc12_under_empire_annexation_war_camp='Военный лагерь: завершение создаёт армию, уничтожает город и может объявить войну.',
}
local function project_warning(b)
 return project_warnings[b.chain] or 'Особый проект запускает штатное действие клана при завершении. Проверь описание здания.'
end
local function money_projection(job)
 local p=job and job.projection
 if not p then return 'Оценка: нет данных' end
 return 'За '..horizon..' х.: '..signed(p.low)..(p.low~=p.high and ' … '..signed(p.high) or '')..' зол.'
end
local function brief_effect(job)
 if not job or not job.delta then return 'Эффекты: нет точной оценки' end
 local d,s=job.delta,job.site
 local first=tab=='gold' and signed(d.gold)..' золота/ход' or tab=='food' and signed(d.food)..' пищи/ход' or tab=='warp' and signed(d.warp)..' варп-камня/ход' or tab=='stealth' and signed(-d.discovery)..' скрытности' or tab=='spread' and 'Соседей: '..s.targets..' · шанс '..signed(d.spread)..' п. п.' or tab=='remove' and 'Освободится ячейка '..(job.slot_index+1) or 'Изменение золота/ход: '..signed(d.gold)
 local after=type(s.discovery)=='number' and tostring(s.discovery+d.discovery)..' / '..tostring(s.threshold or '?') or 'нет данных'
 return first..'\nПища '..signed(d.food)..' · обнаруж. после: '..after
end
local function move(id,x,y)
 local px,py=panel:Position();control(id):MoveTo(px+x,py+y)
end
local function render_cities()
 local list={};for key,site in pairs(sites) do list[#list+1]={key=key,site=site} end
 table.sort(list,function(a,b)if a.site.name~=b.site.name then return a.site.name<b.site.name end;return a.key<b.key end)
 local pages=math.max(1,math.ceil(#list/6));city_page=math.min(city_page,pages);city_visible={}
 local show=view=='city'
 for _,id in ipairs({'city_bg','city_all','city_previous','city_next','city_page'}) do visible(id,show) end
 button('city_all','Все города',not busy,not city_scope)
 for i=1,6 do
  local entry=list[(city_page-1)*6+i];city_visible[i]=entry and entry.key
  visible('city'..i,show and entry~=nil)
  if entry then button('city'..i,entry.site.name,not busy,city_scope==entry.key);control('city'..i):SetTooltipText(entry.site.name..'\nДоход хозяина: '..tostring(entry.site.gdp or 'нет данных'),true) end
 end
 icon_button('city_previous','Предыдущие города',not busy and city_page>1);icon_button('city_next','Следующие города',not busy and city_page<pages);write('city_page',city_page..' / '..pages)
end
local function queue_summary()
 local f=management.forecast(selection,sites,catalog.builds,balances,false)
 local list={};local pages=math.max(1,math.ceil(#selection/4));queue_page=math.min(queue_page,pages)
 local conversions,removals=0,0
 for _,job in ipairs(selection) do if job.income_conversion then conversions=conversions+1 end;if job.kind=='remove' then removals=removals+1 end end
 for i=(queue_page-1)*4+1,math.min(#selection,queue_page*4) do
  local job=selection[i];list[#list+1]=(sites[job.region] and sites[job.region].name or job.region)..' · '..(job.kind=='remove' and 'Снести: ' or job.income_conversion and 'Заменить на: ' or '')..label(job.level)..' · ячейка '..(job.slot_index+1)..'\n'..price_text(job)
 end
 write('queue_title','Выбрано работ: '..#selection..' · '..f.cost..' золота'..(conversions>0 and ' · замен: '..conversions or '')..(removals>0 and ' · снос: '..removals or ''))
 write('queue_heading',reviewing and 'Проверка выбранных работ' or 'Общая очередь')
 write('queue_items',#list>0 and table.concat(list,'\n\n') or 'Выбери работы в списке. Выбор сохраняется между видами, городами и разделами.')
 write('queue_page',queue_page..' / '..pages);icon_button('queue_previous','Предыдущая страница очереди',not busy and queue_page>1);icon_button('queue_next','Следующая страница очереди',not busy and queue_page<pages)
 local changes=f.unknown and 'Эффекты: оценка недоступна' or 'После завершения: золото '..signed(f.gold)..'/ход · пища '..signed(f.food)..'/ход · варп-камень '..(balances.warp_available and signed(f.warp) or 'недоступен')
 local discovery_lines={};for key,city in pairs(f.cities) do discovery_lines[#discovery_lines+1]=(sites[key] and sites[key].name or key)..': обнаруж. '..tostring(city.before or '?')..'; будет '..tostring(city.after or '?')..' / '..tostring(city.threshold or '?') end
 table.sort(discovery_lines)
 local alerts={};for _,job in ipairs(selection) do local b=catalog.builds[job.level];if b and b.project then alerts[#alerts+1]=project_warning(b) end end
 for _,v in ipairs(f.warnings) do alerts[#alerts+1]=v end
 control('total'):SetTooltipText(changes..'\nСодержание '..signed(f.upkeep)..' золота/ход\n'..table.concat(discovery_lines,'\n')..'\n'..table.concat(alerts,'\n'),true)
 write('total',changes..(#discovery_lines>0 and '\n'..discovery_lines[1]..(#discovery_lines>1 and ' · ещё '..(#discovery_lines-1) or '') or ''))
 local message=feedback~='' and feedback or alerts[1] or ''
 write('feedback',message);control('feedback'):SetTooltipText(feedback..'\n'..table.concat(alerts,'\n'),true)
 control('review'):SetTooltipText('Повторная проверка цены, ресурсов, ячейки, обнаруживаемости и условий замены/сноса.\n'..table.concat(alerts,'\n'),true)
 local confirm=removals>0 and 'Подтвердить работы и снос' or conversions>0 and 'Подтвердить работы и замены' or 'Подтвердить работы'
 button('review',busy and 'Отправка…' or reviewing and confirm or 'Проверить очередь',not busy and #selection>0 and player_turn())
 button('clear','Очистить',not busy and #selection>0);button('queue_toggle',queue_open and 'Свернуть очередь' or 'Открыть очередь',not busy and #selection>0,queue_open)
 for _,id in ipairs({'queue_heading','queue_items','queue_previous','queue_page','queue_next','clear'}) do visible(id,queue_open) end
end
local function other_effects(job)
 local values={}
 for _,effect in ipairs((catalog.builds[job.current] or {}).effects or {}) do values[effect.key]=(values[effect.key] or 0)-effect.value end
 if job.kind~='remove' then for _,effect in ipairs((catalog.builds[job.level] or {}).effects or {}) do values[effect.key]=(values[effect.key] or 0)+effect.value end end
 local keys={};for key,value in pairs(values) do if value~=0 then keys[#keys+1]=key end end;table.sort(keys)
 local list={}
 for _,key in ipairs(keys) do
  local value=values[key];local formatted=value>0 and '+'..tostring(value) or tostring(value)
  local description=text('effects_description_'..key,'Дополнительный эффект')
  description=description:gsub('%%[+%-]?n',formatted)
  list[#list+1]=description..' ('..formatted..')'
 end
 return table.concat(list,'\n')
end
local function details_text(entry)
 if not entry then return '' end
 local group=entry.income_group
 local list={};local options=group and {entry.upgrade or false,entry.replacement or false} or {entry}
 for _,job in ipairs(options) do if job then
  list[#list+1]=(job.income_conversion and 'ЗАМЕНА: ' or 'ПОСТРОЙКА: ')..label(job.level)..' · ячейка '..(job.slot_index+1)
  list[#list+1]=price_text(job)..'\n'..effect_text(job)
  if job.projection then list[#list+1]=money_projection(job) end
  local effects=other_effects(job);if effects~='' then list[#list+1]='Изменения эффектов здания:\n'..effects end
  if job.building.project then list[#list+1]=project_warning(job.building) end
 end end
 if group then list[#list+1]='Сравнение с сохранением текущей постройки за '..horizon..' ходов.\nДоход хозяина принят неизменным. Диапазон: доход во время работ от нуля до текущего дохода здания. Цена и срок — штатные. Учитываются базовые эффекты, без прогноза модификаторов.\n'..(entry.reason or '') end
 return table.concat(list,'\n\n')
end
render=function()
 if not panel then return end
 local current,reason=acquire_panel(false);if not current then error(reason) end
 if not current:Visible() then return end
 if #selection==0 then queue_open=false end
 trace_render('begin','tab='..tab..'|preset='..tostring(show_preset))
 icon_button('close','Закрыть',true);render_cities()
 for _,key in ipairs(tabs) do button(key,names[key],not busy,not show_preset and (tab==key or key=='gold' and (tab=='spread' or tab=='remove'))) end
 button('preset','Пресет',not busy,show_preset)
 write('title','Подземные города');write('faction',text('factions_screen_name_'..faction_key,'Скавены')..' · '..(function()local n=0;for _ in pairs(sites) do n=n+1 end;return n end)()..' городов')
 write('balance','Казна '..tostring(balances.gold or '?')..' · пища/ход '..signed(balances.food_net)..' · золото/ход '..signed(balances.gold_net))
 button('view_list','Все города',not busy,view=='list');button('view_city','По городам',not busy,view=='city')
 local money=tab=='gold';local network=tab=='spread' or tab=='remove';local ordinary=not show_preset and not queue_open and not detail_job
 button('income','Доход',not busy,money);button('spread','Распространение',not busy,network)
 visible('income',not show_preset and (money or network));visible('spread',not show_preset and (money or network))
 button('horizon',horizon..' ходов',not busy);visible('horizon',money and ordinary)
 button('filters',filters_open and 'Скрыть фильтры' or 'Фильтры',not busy,filters_open);visible('filters',ordinary)
 button('change_type','Смена типа: '..(change_type and 'ВКЛ' or 'ВЫКЛ'),not busy,change_type)
 button('sort_direction',reverse[tab] and 'Порядок ↑' or 'Порядок ↓',not busy);visible('sort_direction',ordinary)
 button('spread_mode',tab=='remove' and 'Снести без целей' or 'Развивать сеть',not busy);visible('spread_mode',ordinary and network)
 local base=view=='city' and 228 or 28
 local fx=base
 local widths={tier=80,min_gain=90,max_cost=100,max_turns=90,min_targets=105,max_discovery=126,max_payback=116}
 for _,key in ipairs({'tier','min_gain','max_cost','max_turns','min_targets','max_discovery','max_payback'}) do
  visible('filter_'..key,ordinary and filters_open);move('filter_'..key,fx,166);fx=fx+widths[key]+4
  local v=(filters[tab] or {})[key];button('filter_'..key,filter_labels[key]..': '..(v and tostring(v) or 'все'),not busy)
 end
 move('filter_reset',fx,166);visible('filter_reset',ordinary and filters_open);button('filter_reset','Сброс',not busy)
 move('change_type',fx+85,166);visible('change_type',ordinary and filters_open and not money and not network and tab~='projects')
 write('sort',network and descriptions[tab] or money and 'Сравнение с сохранением постройки · цена и сроки игры · доход хозяина неизменен' or descriptions[tab] or 'Только разрешённые игрой постройки')
 visible('sort',ordinary and not filters_open);move('sort',base,166)
 for _,id in ipairs({'previous','next','page','all'}) do visible(id,ordinary) end
 move('previous',base,600)
 move('page',base+73,600)
 move('next',base+174,600)
 move('all',base+247,600)
 move('feedback',base,634)
 local page_size=money and (filters_open and 2 or 3) or (filters_open and 4 or 5)
 local pages=math.max(1,math.ceil(#rows/page_size));page=math.min(page,pages);visible_rows,visible_alternatives,visible_groups={},{},{}
 local top=filters_open and 216 or 205
 local first=view=='city' and 438 or 310;local second=view=='city' and 850 or 800
 local option_width=view=='city' and 402 or 454
 for _,id in ipairs({'head_place','head_upgrade','head_replace'}) do visible(id,ordinary and money and not filters_open) end
 move('head_place',base,190);move('head_upgrade',first,190);move('head_replace',second,190)
 write('head_place','Поселение и ячейка');write('head_upgrade','Улучшить');write('head_replace','Выгодная замена')
 for i=1,5 do
  local row=i<=page_size and rows[(page-1)*page_size+i] or nil
  local group=money and row or nil;local job=group and group.upgrade or not money and row or nil
  local alt=group and group.replacement
  visible_rows[i]=job;visible_alternatives[i]=alt;visible_groups[i]=row
  local y=top+(i-1)*(money and 130 or 76)
  local shown=ordinary and row~=nil
  for _,id in ipairs({'place','building','effect','price','pick','detail'}) do visible(id..i,shown and (id~='pick' or job~=nil)) end
  local row_selected=(job and selected(job)) or (alt and selected(alt))
  for _,id in ipairs({'row','income'}) do
   local category_shown=shown and ((id=='income')==money)
   for _,prefix in ipairs({'','city_'}) do
    local within_city_view=prefix=='city_'
    local use_background=category_shown and (within_city_view==(view=='city'))
    local background=prefix..id..'_bg'..i
    local highlight=prefix..id..'_selection'..i
    local x=within_city_view and 220 or 18
    if use_background then move(background,x,y) end
    if use_background and row_selected then move(highlight,x,y) end
    visible(background,use_background)
    visible(highlight,use_background and row_selected)
   end
  end
  visible('current'..i,shown and money)
  visible('project_slot'..i,shown and tab=='projects' and job and job.project_options and #job.project_options>1)
  for _,id in ipairs({'alt_building','alt_effect','alt_price','alt_pick'}) do visible(id..i,shown and money and (id~='alt_pick' or alt~=nil)) end
  local action_y=y+(money and 91 or 36)
  move('place'..i,base,y)
  move('detail'..i,base,action_y)
  move('current'..i,base,y+28);move('project_slot'..i,first+307,y+2)
  move('building'..i,first,y);move('effect'..i,first,y+29);move('price'..i,money and first or second,y+(money and 83 or 3));move('pick'..i,money and first+option_width-116 or 1138,action_y)
  move('alt_building'..i,second,y);move('alt_effect'..i,second,y+31);move('alt_price'..i,second,y+83);move('alt_pick'..i,1138,action_y)
  if row then
   local site=group and group.site or job.site
   write('place'..i,site.name)
   button('detail'..i,'Подробности',not busy)
   if group then
    local current_label=label(group.current)
    write('current'..i,'Ячейка '..(group.slot_index+1)..' · сейчас\n'..current_label..'\n'..signed(group.current_income)..' золота/ход')
   end
   if job then
    if tab=='projects' then button('project_slot'..i,'Ячейка '..(job.slot_index+1),not busy);control('project_slot'..i):SetTooltipText('Выбрать следующую доступную ячейку. В очереди останется один проект.',true) end
    write('building'..i,(job.kind=='remove' and 'Снести · ' or '')..label(job.level))
    write('effect'..i,brief_effect(job));write('price'..i,money and (job.gold..' зол. · '..job.turns..' х.\n'..money_projection(job)) or price_text(job));button('pick'..i,selected(job) and 'Убрать' or 'Выбрать',not busy,selected(job))
    trace_render('row'..i..'_warning_begin','chain_type='..type(job.building.chain)..'|chain='..tostring(job.building.chain))
    local tooltip=job.building.project and project_warning(job.building) or effect_text(job)
    trace_render('row'..i..'_warning_ready','length='..tostring(type(tooltip)=='string' and #tooltip or '?'))
    trace_render('row'..i..'_tooltip_begin');control('pick'..i):SetTooltipText(tooltip,true);trace_render('row'..i..'_tooltip_ready')
   else write('building'..i,'Нет доступного улучшения');write('effect'..i,'');write('price'..i,'') end
   if money then
    if alt then write('alt_building'..i,label(alt.level));write('alt_effect'..i,brief_effect(alt));write('alt_price'..i,alt.gold..' зол. · '..alt.turns..' х.\n'..money_projection(alt));button('alt_pick'..i,selected(alt) and 'Убрать' or 'Заменить',not busy,selected(alt));control('alt_pick'..i):SetTooltipText(effect_text(alt)..'\n'..money_projection(alt)..'\nТолько штатный переход. Оценка по базовым эффектам.',true)
    else write('alt_building'..i,group.reason or 'Выгодной замены нет');write('alt_effect'..i,'');write('alt_price'..i,'') end
   end
  end
 end
 visible('empty',ordinary and #rows==0);write('empty','Подходящих работ нет. Выбери другой город, раздел или сбрось фильтры.')
 trace_render('rows_ready')
 icon_button('previous','Предыдущая страница',not busy and page>1);icon_button('next','Следующая страница',not busy and page<pages);write('page',page..' / '..pages)
 trace_render('navigation_ready')
 button('all',tab=='projects' and 'Только ручной выбор' or money and 'Выбрать улучшения страницы' or 'Выбрать страницу',not busy and tab~='projects' and #rows>0);trace_render('all_ready')
 for _,id in ipairs({'preset_heading','mode','preset_save','preset_offer','preset_previous','preset_next','preset_page','preset_all'}) do visible(id,show_preset and not picker and not queue_open) end
 local mpages=math.max(1,math.ceil(#missing/5));preset_page=math.min(preset_page,mpages)
 for i=1,5 do
  local entry=missing[(preset_page-1)*5+i]
  visible('preset_city'..i,show_preset and not picker and not queue_open and entry~=nil);visible('preset_pick'..i,show_preset and not picker and not queue_open and entry~=nil)
  if entry then local chosen=false;for _,job in ipairs(selection) do if job.region==entry.region then chosen=true end end
   write('preset_city'..i,entry.site.name..'\n'..(entry.plan and #entry.plan..' недостающих построек' or entry.reason));button('preset_pick'..i,chosen and 'Убрать' or 'Выбрать',not busy and entry.plan~=nil,chosen)
  end
 end
 if show_preset then
  write('preset_heading','Пресет новых городов · четыре фиксированные ячейки');button('mode',mode_names[draft.mode],not busy);button('preset_save','Сохранить пресет',not busy)
  local n=0;for _ in pairs(pending) do n=n+1 end;write('preset_offer','Новых городов: '..n..'\nНеполный пресет: '..#missing..'\nАвтоматика проверяет пищу, содержание и обнаруживаемость.')
  icon_button('preset_previous','Предыдущая страница городов',not busy and preset_page>1);icon_button('preset_next','Следующая страница городов',not busy and preset_page<mpages);write('preset_page',preset_page..' / '..mpages);button('preset_all','Выбрать страницу',not busy and #missing>0)
 end
 for i=1,4 do
  visible('preset_slot'..i,show_preset and not queue_open);visible('preset_label'..i,show_preset and not picker and not queue_open)
  if show_preset then local key=draft.levels[i];local b=catalog.builds[key];local v=b and b.variants and b.variants[faction_key]
   button('preset_slot'..i,nil,not busy,picker==i);trace_render('slot'..i..'_image_begin');control('preset_slot'..i):SetImagePath(b and (v and v.icon or b.icon) or 'ui/skins/default/build_slot_empty.png',1);trace_render('slot'..i..'_image_ready')
   write('preset_label'..i,i..' · '..(b and label(key) or 'Пусто'));control('preset_slot'..i):SetTooltipText(b and label(key) or 'Пропустить эту ячейку',true)
  end
 end
 trace_render('slots_ready')
 for _,id in ipairs({'picker_hint','picker_clear','picker_cancel','picker_previous','picker_next'}) do visible(id,show_preset and picker~=nil and not queue_open) end
 if picker then write('picker_hint','Выбери первое здание · ячейка '..picker);button('picker_clear','Оставить пустой',true);button('picker_cancel','Назад',true);icon_button('picker_previous','Предыдущая страница построек',picker_page>1);icon_button('picker_next','Следующая страница построек',picker_page*16<#starter_options) end
 for i=1,16 do local key=starter_options[(picker_page-1)*16+i];visible('preset_option'..i,show_preset and picker~=nil and not queue_open and key~=nil)
  if key then local b=catalog.builds[key];local v=b.variants and b.variants[faction_key];control('preset_option'..i):SetImagePath(v and v.icon or b.icon,1);control('preset_option'..i):SetTooltipText(label(key)..'\nДоступность будет проверена для выбранного клана и ячейки.',true) end
 end
 for _,id in ipairs({'details_heading','details_text','details_close','details_previous','details_next','details_page'}) do visible(id,detail_job~=nil and not queue_open) end
 if detail_job then
  local full=details_text(detail_job);local lines={};for line in (full..'\n'):gmatch('(.-)\n') do lines[#lines+1]=line end
  local pages=math.max(1,math.ceil(#lines/20));detail_page=math.min(detail_page,pages);local shown={};for i=(detail_page-1)*20+1,math.min(detail_page*20,#lines) do shown[#shown+1]=lines[i] end
  write('details_heading','Подробности работы');write('details_text',table.concat(shown,'\n'));control('details_text'):SetTooltipText(full,true);button('details_close','Назад к списку',true)
  icon_button('details_previous','Предыдущие эффекты',detail_page>1);icon_button('details_next','Следующие эффекты',detail_page<pages);write('details_page',detail_page..' / '..pages)
 end
 write('disclosure','Оценка базовых эффектов. Неизвестные данные отмечены явно. Особые проекты — только вручную.');queue_summary();trace_render('end')
end
local function schedule_refresh()
 if refresh_queued then return end;refresh_queued=true
 cm:real_callback(function()
  refresh_queued=false;if busy or not panel then return end;reviewing=false
  local current,reason=acquire_panel(false)
  if not current then feedback=reason;log('ui_error|'..reason);return end
  if current:Visible() then refresh();render() end
 end,200)
end
local function valid_selection(job)
 local site=sites[job.region];local b=catalog.builds[job.level]
 if not site or not b then return false end
 if job.kind=='remove' and b.spread>0 and site.targets~=0 then return false end
 if job.kind~='remove' and b.spread>0 and site.targets==0 then return false end
 if not management.income_valid(job,jobs,sites,catalog.builds) then return false end
 return native.validate(job)
end
local function execute(plan,automatic,done)
 if busy or not player_turn() or not refresh() then if done then done(false) end;return end
 local f=management.forecast(plan,sites,catalog.builds,balances,automatic)
 if not f.ok then feedback=table.concat(f.warnings,'\n');render();if done then done(false) end;return end
 busy,reviewing=true,false;local index,accepted=1,0
 local function finish(reason)
  busy=false;refresh();feedback='Принято работ: '..accepted..' / '..#plan..(reason and '\n'..reason or '');render();if done then done(accepted==#plan) end
 end
 local step
 step=function()
  if index>#plan then finish();return end
  if not player_turn() then finish('Ход игрока завершён');return end
  local job=plan[index]
  -- Refresh identity, neighbours and combined forecasts between accepted commands.
  if not refresh_region(job.region) or not valid_selection(job) then finish('Условия изменились; оставшиеся работы сохранены');return end
  local remaining={};for i=index,#plan do remaining[#remaining+1]=plan[i] end
  local forecast=management.forecast(remaining,sites,catalog.builds,native.balances(undercity.player()),automatic)
  if not forecast.ok then finish(table.concat(forecast.warnings,'\n'));return end
  local ok,reason=native.issue(job);if not ok then finish('Команда не принята: '..tostring(reason));return end
  local attempts=0
  local function confirm()
   attempts=attempts+1
   if native.queued(job) then
    accepted=accepted+1;local i=find_selected(job.slot);if i then table.remove(selection,i) end
    if not refresh_region(job.region) then finish('Заказ принят; данные города изменились. Оставшиеся работы сохранены.');return end
    index=index+1;cm:real_callback(step,100)
   elseif attempts<5 then cm:real_callback(confirm,150)
   else finish('Игра не подтвердила постановку работы. Повторно открой список перед отправкой.') end
  end
  cm:real_callback(confirm,100)
 end
 render();step()
end
drain_presets=function()
 if busy or preset.mode~='auto' or not player_turn() or not refresh() then return end
 local keys={};for key in pairs(pending) do keys[#keys+1]=key end;table.sort(keys)
 local function next_city(i)
  local key=keys[i];if not key then render();return end
  local site=sites[key];if not site then pending[key]=nil;save_inbox();next_city(i+1);return end
  local reserved={};for _,job in ipairs(selection) do if job.region==key then reserved[job.slot_index]=true end end
  local plan,reason=management.preset(jobs,site,preset.levels,catalog.builds,reserved)
  if not plan then feedback=site.name..': '..tostring(reason);log('preset skipped|'..key..'|'..tostring(reason));next_city(i+1)
  elseif #plan==0 then pending[key]=nil;save_inbox();next_city(i+1)
  else execute(plan,true,function(complete) if complete then pending[key]=nil;save_inbox() end;cm:real_callback(function()next_city(i+1)end,150) end) end
 end
 next_city(1)
end
local function open_management()
 local was_valid=undercity.ui_valid(panel)
 local current,reason=acquire_panel(true)
 if not current then error(reason) end
 if not was_valid then
  local root=core:get_ui_root();local x,y=root:Position();local w,h=root:Dimensions();local pw,ph=current:Dimensions()
  current:SetDockingPoint(0);current:SetMoveable(true);current:SetInteractive(true);current:MoveTo(x+math.max(0,math.floor((w-pw)/2)),y+math.max(0,math.floor((h-ph)/2)))
 end
 current:SetVisible(true);refresh();render()
end
local function click(action)
 if action=='open' then if undercity.ui_valid(panel) and panel:Visible() then panel:SetVisible(false) else open_management() end;return end
 if not panel then return end
 local current,reason=acquire_panel(false);if not current then error(reason) end
 if not current:Visible() then return end
 if action=='close' then panel:SetVisible(false);return end
 if busy then return end
 feedback=''
 if action=='view_list' then view='list';city_scope=nil;page=1;detail_job=nil;update_missing();apply_filters()
 elseif action=='view_city' then view='city';page=1;detail_job=nil;apply_filters()
 elseif action=='city_all' then city_scope=nil;page=1;detail_job=nil;update_missing();apply_filters()
 elseif action=='city_previous' then city_page=math.max(1,city_page-1)
 elseif action=='city_next' then city_page=city_page+1
 elseif action=='filters' then filters_open=not filters_open;page=1
 elseif action=='queue_toggle' then queue_open=not queue_open;detail_job=nil
 elseif action=='details_close' then detail_job=nil
 elseif action=='details_previous' then detail_page=math.max(1,detail_page-1)
 elseif action=='details_next' then detail_page=detail_page+1
 elseif action=='income' then tab,page,show_preset,detail_job='gold',1,false,nil;apply_filters()
 elseif action=='horizon' then horizon=horizon==10 and 20 or horizon==20 and 40 or 10;reviewing=false;page=1;apply_filters();for i=#selection,1,-1 do local job=selection[i];if job.income_conversion then job.income_horizon=horizon;if not management.income_valid(job,jobs,sites,catalog.builds) then table.remove(selection,i);feedback='Срок изменён: невыгодная замена снята с выбора.' end end end
 elseif names[action] then tab,page,show_preset,picker=action,1,false,nil;queue_open=false;detail_job=nil;apply_filters()
 elseif action=='change_type' then change_type=not change_type;reviewing=false;page=1;apply_filters()
 elseif action=='spread_mode' then tab=tab=='remove' and 'spread' or 'remove';page=1;detail_job=nil;apply_filters()
 elseif action=='sort_direction' then reverse[tab]=not reverse[tab];page=1;apply_filters()
 elseif action=='filter_reset' then filters[tab]={};page=1;apply_filters()
 elseif action_filters[action] then
  local key=action_filters[action];local options=filter_values[key]
  if options then filters[tab]=filters[tab] or {};local old=filters[tab][key] or false;for i,v in ipairs(options) do if v==old then filters[tab][key]=options[i%#options+1];break end end;page=1;apply_filters() end
 elseif action=='previous' then page=math.max(1,page-1)
 elseif action=='next' then page=page+1
 elseif action=='queue_previous' then queue_page=math.max(1,queue_page-1)
 elseif action=='queue_next' then queue_page=queue_page+1
 elseif action=='all' and tab~='projects' then for i=1,5 do local job=visible_rows[i];if job then choose(job,true) end end
 elseif action=='clear' then selection={};reviewing=false;queue_open=false
 elseif action=='preset' then show_preset,picker=not show_preset,nil;queue_open=false;detail_job=nil;update_missing()
 elseif action=='mode' then for i,v in ipairs(modes) do if v==draft.mode then draft.mode=modes[i%#modes+1];break end end
 elseif action=='preset_save' then preset={mode=draft.mode,levels={unpack(draft.levels)}};cm:set_saved_value(saved_key,preset);feedback='Пресет сохранён';if preset.mode=='auto' then cm:real_callback(drain_presets,250) end
 elseif action=='picker_clear' and picker then draft.levels[picker]='';picker=nil;update_missing()
 elseif action=='picker_cancel' then picker=nil
 elseif action=='picker_previous' then picker_page=math.max(1,picker_page-1)
 elseif action=='picker_next' then picker_page=picker_page+1
 elseif action=='preset_previous' then preset_page=math.max(1,preset_page-1)
 elseif action=='preset_next' then preset_page=preset_page+1
 elseif action=='preset_all' then
  for i=(preset_page-1)*5+1,math.min(#missing,preset_page*5) do
   local entry=missing[i];local reserved={}
   for _,job in ipairs(selection) do if job.region==entry.region then reserved[job.slot_index]=true end end
   local plan=management.preset(jobs,entry.site,draft.levels,catalog.builds,reserved)
   if plan then for _,job in ipairs(plan) do choose(job,true) end end
  end
 elseif action=='review' and #selection>0 and player_turn() then
  if reviewing then local plan={unpack(selection)};execute(plan,false);return end
  if refresh() then
   local invalid=false;for _,job in ipairs(selection) do if not valid_selection(job) then invalid=true end end
   local forecast=management.forecast(selection,sites,catalog.builds,balances,false)
   reviewing=not invalid and forecast.ok;queue_open=reviewing;detail_job=nil
   if not reviewing then feedback=invalid and 'Условия изменились. Убери устаревшие работы и выбери их заново.' or table.concat(forecast.warnings,'\n') end
  end
 else
  local indexed=action_indices[action]
  local city=indexed and indexed.kind=='city' and indexed.index
  if city and city_visible[city] then city_scope=city_visible[city];page=1;detail_job=nil;update_missing();apply_filters() end
  local alternate=indexed and indexed.kind=='alt_pick' and indexed.index
  if alternate and visible_alternatives[alternate] then local job=visible_alternatives[alternate];choose(job,not selected(job)) end
  local project=indexed and indexed.kind=='project_slot' and indexed.index
  if project then local old=visible_rows[project];if old and old.project_options then local was_selected=selected(old);if was_selected then choose(old,false) end;local next_job=old.project_options[old.project_index%#old.project_options+1];project_slots[old.project_key]=next_job.slot;if was_selected then choose(next_job,true) end;apply_filters() end end
  local detail=indexed and indexed.kind=='detail' and indexed.index
  if detail and visible_groups[detail] then detail_job=visible_groups[detail];detail_page=1;queue_open=false end
  local index=indexed and indexed.kind=='pick' and indexed.index
  if index and visible_rows[index] and not show_preset then local job=visible_rows[index];choose(job,not selected(job)) end
  local slot=indexed and indexed.kind=='preset_slot' and indexed.index
  if slot and slot<=4 then picker,picker_page=slot,1 end
  local option=indexed and indexed.kind=='preset_option' and indexed.index
  if option and picker then local key=starter_options[(picker_page-1)*16+option];if key then draft.levels[picker]=key;picker=nil;update_missing() end end
  local pick=indexed and indexed.kind=='preset_pick' and indexed.index
  if pick then
   local entry=missing[(preset_page-1)*5+pick]
   if entry then
    local any=false;for _,job in ipairs(selection) do if job.region==entry.region then any=true end end
    if any then for i=#selection,1,-1 do if selection[i].region==entry.region then table.remove(selection,i) end end;reviewing=false
    else
     local reserved={};for _,job in ipairs(selection) do if job.region==entry.region then reserved[job.slot_index]=true end end
     local plan,reason=management.preset(jobs,entry.site,draft.levels,catalog.builds,reserved)
     if plan then for _,job in ipairs(plan) do choose(job,true) end else feedback=tostring(reason) end
    end
   end
  end
 end
 render()
end
cm:add_first_tick_callback(function()
 local faction=undercity.player();if not faction or cm:is_multiplayer() then return end
 faction_key=faction:name()
 starter_options=management.starters(catalog,faction_key)
 local saved=cm:get_saved_value(saved_key)
 if type(saved)=='table' and mode_names[saved.mode] and type(saved.levels)=='table' then
  preset.mode=saved.mode
  for i=1,4 do local b=catalog.builds[saved.levels[i]];if b and not b.project and not b.protected and b.tier==1 then preset.levels[i]=saved.levels[i] end end
 end
 draft={mode=preset.mode,levels={unpack(preset.levels)}}
 local stored=cm:get_saved_value(inbox_key);if type(stored)=='table' then for key,value in pairs(stored) do if type(key)=='string' and value==true then pending[key]=true end end end
 opener=core:get_or_create_component('umgr_open',layout..'open.twui.xml');if not opener then log('launcher failed');return end
 opener:PropagatePriority(80);opener:SetInteractive(true);opener:SetTooltipText('Управление своими подземными городами',true);place_opener()
 cm:repeat_real_callback(place_opener,150,'skaven_undercity_management_launcher')
 core:add_listener('skaven_undercity_management_click','ComponentLClickUp',function(ctx)return actions[ctx.string]~=nil end,function(ctx)
  local action=actions[ctx.string];if not action then return end
  log('ui_click|'..action..'|begin')
  local indexed=action_indices[action]
  render_probe=(action=='projects' or action=='preset' or indexed and indexed.kind=='preset_slot') and action or nil
  render_probe_budget=64
  local probe=action=='preset' or indexed and indexed.kind=='preset_slot'
  if probe then
   local ok,detail=pcall(function()
    local root=core:get_ui_root()
    return 'prefix='..tostring(string.sub('umgr_preset',1,5))..'|stock_ui='..tostring(is_uicomponent(root))..'|native_ui='..tostring(undercity.ui_valid(root))..'|preset='..tostring(show_preset)
   end)
   log('ui_probe|'..action..'|'..(ok and detail or tostring(detail)))
  end
  local ok,err=pcall(click,action);render_probe=nil;render_probe_budget=0;if not ok then
   feedback='Ошибка интерфейса. Закрой и открой окно заново; подробности в журнале.';log('ui_error|'..tostring(err))
   local notice=undercity.find_ui(panel,prefix..'feedback');if notice then notice:SetStateText(feedback) end
  else log('ui_click|'..action..'|end|preset='..tostring(show_preset)..'|picker='..tostring(picker)) end
 end,true)
 core:add_listener('skaven_undercity_management_created','ForeignSlotManagerCreatedEvent',function(ctx)return ctx:requesting_faction():name()==faction_key end,function(ctx)
  pending[ctx:region():name()]=true;save_inbox();schedule_refresh();if preset.mode=='auto' then cm:real_callback(drain_presets,350) end
 end,true)
 core:add_listener('skaven_undercity_management_turn','FactionTurnStart',function(ctx)return ctx:faction():name()==faction_key end,function()
  selection={};reviewing=false;refresh();render();if preset.mode=='auto' then cm:real_callback(drain_presets,500) end
 end,true)
 for _,event in ipairs({'ForeignSlotManagerRemovedEvent','ForeignSlotBuildingCompleteEvent','ForeignSlotBuildingDismantledEvent','ForeignSlotManagerDiscoveredEvent','BuildingCompleted','BuildingDemolished','BuildingConstructionIssuedByPlayer','GarrisonOccupiedEvent','RegionFactionChangeEvent'}) do
  core:add_listener('skaven_undercity_management_'..event,event,true,schedule_refresh,true)
 end
 if preset.mode=='auto' then cm:real_callback(drain_presets,500) end
 log('ready|test.10|'..faction_key)
end)
