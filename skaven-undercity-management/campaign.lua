local prefix='umgr_'
local layout='ui/campaign ui/skaven_undercity_management/'
local saved_key='skaven_undercity_management_preset'
local inbox_key='skaven_undercity_management_new_cities'
local tabs={'gold','food','warp','spread','stealth','other','projects'}
local names={gold='Доход',food='Пища',warp='Варп-камень',spread='Распространение',stealth='Скрытность',other='Прочее',projects='Особые проекты',remove='Снос распространения'}
local descriptions={gold='Чистый доход с учётом содержания · сначала быстрее окупится',food='Чистая прибавка пищи за ход · сопутствующие эффекты видны',warp='Производство варп-камня · только доступные клану постройки',spread='Доступные соседи и местный шанс · сначала больше целей',stealth='Снижение обнаруживаемости · показатель и порог, не вероятность',other='Постоянные вспомогательные и уникальные постройки',projects='Только явный ручной выбор · особые последствия при завершении',remove='Снос зданий распространения без доступных соседей'}
local modes={'off','offer','auto'}
local mode_names={off='Вручную',offer='Предложить для новых городов',auto='Автоматически при основании'}
local filter_values={tier={false,1,2,3,4,5},min_gain={false,1,2,5,20,100},max_cost={false,1000,2000,3000,5000},max_turns={false,1,3,5,10},min_targets={false,1,2,3,5},max_discovery={false,20,40,60,80},max_payback={false,5,10,20,40}}
local filter_labels={tier='Уровень',min_gain='Прирост от',max_cost='Цена до',max_turns='Ходов до',min_targets='Соседей от',max_discovery='Обнаруж. до',max_payback='Окупаемость до'}
-- Resolve only our concrete control IDs. Input must remain usable when the
-- shared string-prefix helpers reject otherwise valid UI components.
local actions,action_filters,action_indices={},{},{}
local function register_action(action) actions[prefix..action]=action end
for action in pairs(names) do register_action(action) end
for _,action in ipairs({'open','close','preset','change_type','spread_mode','sort_direction','filter_reset','previous','next','queue_previous','queue_next','all','clear','mode','preset_save','picker_clear','picker_cancel','picker_previous','picker_next','preset_previous','preset_next','preset_all','review'}) do register_action(action) end
for key in pairs(filter_values) do local action='filter_'..key;register_action(action);action_filters[action]=key end
for kind,count in pairs({pick=5,preset_slot=4,preset_option=16,preset_pick=5}) do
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
  if not plan or #plan>0 then missing[#missing+1]={region=key,site=site,plan=plan,reason=reason} end
 end
 table.sort(missing,function(a,b)return a.site.name<b.site.name end)
end
local change_type=false
local function apply_filters() rows=management.rank(jobs,sites,catalog.builds,tab,filters[tab],reverse[tab],change_type) end
refresh=function()
 local faction=undercity.player();if not faction or faction:name()~=faction_key then return false end
 local ok,a,b=pcall(native.scan,faction)
 if not ok then feedback='Не удалось прочитать города. Открой окно заново.';log(a);return false end
 jobs,sites=a,b;balances=native.balances(faction)
 for key in pairs(pending) do if not sites[key] then pending[key]=nil end end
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
local function queue_summary()
 local f=management.forecast(selection,sites,catalog.builds,balances,false)
 local list={};local pages=math.max(1,math.ceil(#selection/4));queue_page=math.min(queue_page,pages)
 for i=(queue_page-1)*4+1,math.min(#selection,queue_page*4) do
  local job=selection[i];list[#list+1]=(sites[job.region] and sites[job.region].name or job.region)..' · '..label(job.level)..'\n'..price_text(job)
 end
 write('queue_title','Общая очередь · '..#selection)
 write('queue_items',#list>0 and table.concat(list,'\n\n') or 'Выбери работы в списке слева.\nВыбор сохраняется между вкладками.')
 write('queue_page',queue_page..' / '..pages);icon_button('queue_previous','Предыдущая страница очереди',not busy and queue_page>1);icon_button('queue_next','Следующая страница очереди',not busy and queue_page<pages)
 local changes=f.unknown and 'Эффекты: оценка недоступна' or 'Золото '..signed(f.gold)..' · пища '..signed(f.food)..'\nВарп-камень '..(balances.warp_available and signed(f.warp) or 'недоступен клану')..'\nСодержание '..signed(f.upkeep)..' золота/ход'
 local discovery_lines={};for key,city in pairs(f.cities) do discovery_lines[#discovery_lines+1]=sites[key].name..': обнаруж. '..tostring(city.before or '?')..'; будет '..tostring(city.after or '?')..' / '..tostring(city.threshold or '?') end
 table.sort(discovery_lines)
 if #discovery_lines>0 then changes=changes..'\n'..discovery_lines[1]..(#discovery_lines>1 and ' · ещё '..(#discovery_lines-1) or '') end
 control('total'):SetTooltipText(changes..'\n'..table.concat(discovery_lines,'\n'),true)
 write('total',f.cost..' золота · '..#selection..' работ\n'..changes)
 local alerts={}
 for _,job in ipairs(selection) do local b=catalog.builds[job.level];if b and b.project then alerts[#alerts+1]=project_warning(b) end end
 for _,v in ipairs(f.warnings) do alerts[#alerts+1]=v end
 write('feedback',feedback~='' and feedback or table.concat(alerts,'\n'))
 local tooltip=table.concat(alerts,'\n');control('review'):SetTooltipText(tooltip~='' and tooltip or 'Повторно проверить условия всех выбранных работ',true)
 button('review',busy and 'Отправка…' or reviewing and 'Поставить в очередь' or 'Проверить очередь',not busy and #selection>0 and player_turn())
 button('clear','Очистить',not busy and #selection>0)
end
render=function()
 if not panel then return end
 local current,reason=acquire_panel(false);if not current then error(reason) end
 if not current:Visible() then return end
 trace_render('begin','tab='..tab..'|preset='..tostring(show_preset))
 icon_button('close','Закрыть',true)
 for _,key in ipairs(tabs) do button(key,names[key],not busy and (key~='warp' or balances.warp_available),not show_preset and (tab==key or key=='spread' and tab=='remove')) end
 button('preset','Пресет',not busy,show_preset)
 write('title','Управление подземными городами');write('faction',text('factions_screen_name_'..faction_key,'Скавены')..' · '..(function()local n=0;for _ in pairs(sites) do n=n+1 end;return n end)()..' городов')
 write('balance','Казна '..tostring(balances.gold or '?')..' · пища/ход '..signed(balances.food_net)..' · золото/ход '..signed(balances.gold_net))
 write('sort',tab=='warp' and not balances.warp_available and 'Варп-камень недоступен этому клану' or descriptions[tab] or '')
 button('change_type','Смена типа: '..(change_type and 'ВКЛ' or 'ВЫКЛ'),not busy and tab~='remove' and tab~='projects',change_type)
 button('sort_direction',reverse[tab] and 'Порядок ↑' or 'Порядок ↓',not busy)
 button('spread_mode',tab=='remove' and 'Режим: снос' or 'Режим: улучшение',not busy)
 visible('spread_mode',not show_preset and (tab=='spread' or tab=='remove'))
 for key,values in pairs(filter_values) do
  visible('filter_'..key,not show_preset)
  local v=(filters[tab] or {})[key];button('filter_'..key,filter_labels[key]..': '..(v and tostring(v) or 'все'),not busy)
 end
 visible('filter_reset',not show_preset);button('filter_reset','Сброс фильтров',not busy)
 for _,id in ipairs({'change_type','sort_direction','sort','previous','next','page','all'}) do visible(id,not show_preset) end
 for _,id in ipairs({'preset_heading','mode','preset_save','preset_offer','preset_previous','preset_next','preset_page','preset_all'}) do visible(id,show_preset and not picker) end
 local pages=math.max(1,math.ceil(#rows/5));page=math.min(page,pages);visible_rows={}
 for i=1,5 do
  local job=rows[(page-1)*5+i];visible_rows[i]=job
  for _,id in ipairs({'row_bg','row_selection','place','building','effect','price','pick'}) do visible(id..i,not show_preset and job~=nil and (id~='row_selection' or selected(job))) end
  if job then
   write('place'..i,job.site.name);write('building'..i,(job.kind=='remove' and 'Снос · ' or '')..label(job.level))
   write('effect'..i,effect_text(job));write('price'..i,price_text(job));button('pick'..i,selected(job) and 'Убрать' or 'Выбрать',not busy,selected(job))
   trace_render('row'..i..'_warning_begin','chain_type='..type(job.building.chain)..'|chain='..tostring(job.building.chain))
   local tooltip=job.building.project and project_warning(job.building) or effect_text(job)
   trace_render('row'..i..'_warning_ready','length='..tostring(type(tooltip)=='string' and #tooltip or '?'))
   local pick_control=control('pick'..i)
   trace_render('row'..i..'_tooltip_begin')
   pick_control:SetTooltipText(tooltip,true)
   trace_render('row'..i..'_tooltip_ready')
  end
 end
 trace_render('rows_ready')
 icon_button('previous','Предыдущая страница',not busy and page>1);icon_button('next','Следующая страница',not busy and page<pages);write('page',page..' / '..pages)
 trace_render('navigation_ready')
 button('all',tab=='projects' and 'Только ручной выбор' or 'Выбрать страницу',not busy and tab~='projects' and #rows>0)
 trace_render('all_ready')
 local mpages=math.max(1,math.ceil(#missing/5));preset_page=math.min(preset_page,mpages)
 for i=1,5 do
  local entry=missing[(preset_page-1)*5+i]
  visible('preset_city'..i,show_preset and not picker and entry~=nil);visible('preset_pick'..i,show_preset and not picker and entry~=nil)
  if entry then
   local chosen=false;for _,job in ipairs(selection) do if job.region==entry.region then chosen=true end end
   write('preset_city'..i,entry.site.name..'\n'..(entry.plan and #entry.plan..' недостающих построек' or entry.reason))
   button('preset_pick'..i,chosen and 'Убрать' or 'Выбрать',not busy and entry.plan~=nil,chosen)
  end
 end
 if show_preset then
  write('preset_heading','Четыре фиксированные ячейки')
  button('mode',mode_names[draft.mode],not busy);button('preset_save','Сохранить пресет',not busy)
  local n=0;for _ in pairs(pending) do n=n+1 end
  write('preset_offer','Новых городов: '..n..'\nНеполный пресет: '..#missing..'\nАвтоматика проверяет пищу, содержание и обнаруживаемость.')
  icon_button('preset_previous','Предыдущая страница городов',not busy and preset_page>1);icon_button('preset_next','Следующая страница городов',not busy and preset_page<mpages);write('preset_page',preset_page..' / '..mpages)
  button('preset_all','Выбрать страницу',not busy and #missing>0)
 end
 for i=1,4 do
  visible('preset_slot'..i,show_preset);visible('preset_label'..i,show_preset)
  if show_preset then
   local key=draft.levels[i];local b=catalog.builds[key];local v=b and b.variants and b.variants[faction_key]
   button('preset_slot'..i,nil,not busy,picker==i)
   trace_render('slot'..i..'_image_begin');control('preset_slot'..i):SetImagePath(b and (v and v.icon or b.icon) or 'ui/skins/default/build_slot_empty.png',1);trace_render('slot'..i..'_image_ready')
   write('preset_label'..i,i..' · '..(b and label(key) or 'Пусто'));control('preset_slot'..i):SetTooltipText(b and label(key) or 'Пропустить эту ячейку',true)
  end
 end
 trace_render('slots_ready')
 for _,id in ipairs({'picker_hint','picker_clear','picker_cancel','picker_previous','picker_next'}) do visible(id,show_preset and picker~=nil) end
 if picker then write('picker_hint','Выбери первое здание · ячейка '..picker);button('picker_clear','Оставить пустой',true);button('picker_cancel','Назад',true)
  icon_button('picker_previous','Предыдущая страница построек',picker_page>1);icon_button('picker_next','Следующая страница построек',picker_page*16<#starter_options)
 end
 for i=1,16 do
  local key=starter_options[(picker_page-1)*16+i];visible('preset_option'..i,show_preset and picker~=nil and key~=nil)
  if key then local b=catalog.builds[key];local v=b.variants and b.variants[faction_key];control('preset_option'..i):SetImagePath(v and v.icon or b.icon,1);control('preset_option'..i):SetTooltipText(label(key)..'\nДоступность будет проверена для выбранного клана и ячейки.',true) end
 end
 write('disclosure','Прогноз постоянных эффектов. Недоступные данные отмечены явно. Особые проекты выбираются вручную; правила игры сохраняются.')
 queue_summary()
 trace_render('end')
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
 if names[action] then if action=='warp' and not balances.warp_available then return end;tab,page,show_preset,picker=action,1,false,nil;apply_filters()
 elseif action=='change_type' then change_type=not change_type;reviewing=false;page=1;apply_filters()
 elseif action=='spread_mode' then tab=tab=='remove' and 'spread' or 'remove';page=1;apply_filters()
 elseif action=='sort_direction' then reverse[tab]=not reverse[tab];page=1;apply_filters()
 elseif action=='filter_reset' then filters[tab]={};page=1;apply_filters()
 elseif action_filters[action] then
  local key=action_filters[action];local options=filter_values[key]
  if options then filters[tab]=filters[tab] or {};local old=filters[tab][key] or false;for i,v in ipairs(options) do if v==old then filters[tab][key]=options[i%#options+1];break end end;page=1;apply_filters() end
 elseif action=='previous' then page=math.max(1,page-1)
 elseif action=='next' then page=page+1
 elseif action=='queue_previous' then queue_page=math.max(1,queue_page-1)
 elseif action=='queue_next' then queue_page=queue_page+1
 elseif action=='all' and tab~='projects' then for _,job in ipairs(visible_rows) do choose(job,true) end
 elseif action=='clear' then selection={};reviewing=false
 elseif action=='preset' then show_preset,picker=not show_preset,nil;update_missing()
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
   reviewing=not invalid and forecast.ok
   if not reviewing then feedback=invalid and 'Условия изменились. Убери устаревшие работы и выбери их заново.' or table.concat(forecast.warnings,'\n') end
  end
 else
  local indexed=action_indices[action]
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
 log('ready|test.6|'..faction_key)
end)
