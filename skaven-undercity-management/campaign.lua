local prefix='umgr_'
local layout='ui/campaign ui/skaven_undercity_management/'
local saved_key='skaven_undercity_management_preset'
local inbox_key='skaven_undercity_management_new_cities'
local modes={'off','offer','auto'}
local mode_names={off='Вручную',offer='Предложить для новых городов',auto='Автоматически при основании'}
local work_filters={{'work_all','all','Все работы'},{'work_income','income','Доход'},
 {'work_spread','spread','Распространение'},{'work_remove','remove','Снос без целей'}}
local actions,action_indices,work_actions={},{},{}
local function register_action(action) actions[prefix..action]=action end
for _,entry in ipairs(work_filters) do
 register_action(entry[1])
 work_actions[entry[1]]=entry[2]
end
for _,action in ipairs({
 'open','close','view_cities','view_work','hide_completed','overview_previous','overview_next',
 'slot_close','slot_horizon','choice_previous','choice_next','details_close',
 'details_previous','details_next','queue_toggle','queue_previous','queue_next','clear','review',
 'preset','mode','preset_save','picker_clear','picker_cancel','picker_previous',
 'picker_next','preset_previous','preset_next','preset_all',
}) do register_action(action) end
for kind,count in pairs({
 city_slot=16,work_open=4,choice_pick=2,choice_more=2,queue_remove=4,
 preset_slot=4,preset_option=16,preset_pick=5,
}) do
 for index=1,count do
  local action=kind..index
  register_action(action)
  action_indices[action]={kind=kind,index=index}
 end
end
local faction_key,opener,panel
local controls,jobs,sites,balances,selection={},{},{},{},{}
local pending,starter_options={},{}
local preset={mode='off',levels={'','','',''}}
local draft,picker,picker_page,show_preset=nil,nil,1,false
local missing,preset_page,queue_page={ },1,1
local reviewing,busy,refresh_queued,queue_open=false,false,false,false
local feedback=''
local view,work_filter,hide_completed='cities','all',false
local overview_page,horizon,choice_page,detail_page=1,20,1,1
local active_slot,detail_job
local options_by_region={}
local visible_slots,visible_work,visible_choices={},{},{}
local render,refresh,drain_presets,preset_selected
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
local function refresh_options()
 options_by_region=management.overview(jobs,sites,catalog.builds,horizon)
 if active_slot then
  local site=sites[active_slot.region]
  if not site or not site.slots[active_slot.index] then active_slot=nil;detail_job=nil end
 end
end
refresh=function()
 local faction=undercity.player();if not faction or faction:name()~=faction_key then return false end
 local ok,a,b=pcall(native.scan,faction)
 if not ok then feedback='Не удалось прочитать города. Открой окно заново.';log(a);return false end
 jobs,sites=a,b;balances=native.balances(faction)
 for key in pairs(pending) do if not sites[key] then pending[key]=nil end end
 update_missing();refresh_options()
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
local action_names={upgrade='Улучшить',replace='Заменить',build='Построить',remove='Снести',project='Особый проект'}
local function action_name(job)
 return (job.income_conversion and 'Выгодная замена' or action_names[job.mode] or 'Постройка')..' · '..label(job.level)
end

local function money_projection(job)
 local projection=job.projection
 if not projection then return nil end
 local range=signed(projection.low)
 if projection.low~=projection.high then range=range..' … '..signed(projection.high) end
 return 'За '..horizon..' х.: '..range..' зол.'
end

local function detection(site,value)
 if type(value)~='number' then return 'нет данных' end
 return math.floor(value+.5)..' / '..tostring(site.threshold or '?')
end

local function brief_effect(job)
 local delta,site=job.delta,job.site
 if not delta then return 'Эффекты: нет точной оценки' end
 local line='Золото '..signed(delta.gold)..'/ход · пища '..signed(delta.food)..'/ход'
 if balances.warp_available and delta.warp~=0 then line=line..' · варп-камень '..signed(delta.warp) end
 local after=type(site.discovery)=='number' and site.discovery+delta.discovery or nil
 local risk='После работ: '..detection(site,after)
 if site.discovered then risk='Город уже обнаружен · '..risk
 elseif after and type(site.threshold)=='number' and after>=site.threshold then risk=risk..' · у порога или выше' end
 local extra
 if job.mode=='remove' then extra='Освободится ячейка · целей: 0'
 elseif job.building.spread>0 then extra='Целей: '..site.targets..' · шанс '..signed(delta.spread)..' п. п.'
 else extra=money_projection(job) end
 return line..'\n'..risk..(extra and '\n'..extra or '')
end

local function move(id,x,y)
 local px,py=panel:Position()
 control(id):MoveTo(px+x,py+y)
end

local function page_count(count,per_page)
 return math.max(1,math.ceil(count/per_page))
end

local function page_controls(stem,page,pages,show,caption)
 show=show and pages>1
 visible(stem..'_previous',show)
 visible(stem..'_page',show)
 visible(stem..'_next',show)
 if show then
  write(stem..'_page',page..' / '..pages)
  icon_button(stem..'_previous','Назад · '..caption,not busy and page>1)
  icon_button(stem..'_next','Далее · '..caption,not busy and page<pages)
 end
end

local function queue_summary()
 local forecast=management.forecast(selection,sites,catalog.builds,balances,false)
 local pages=page_count(#selection,4)
 queue_page=math.min(queue_page,pages)
 local conversions,removals=0,0
 for _,job in ipairs(selection) do
  if job.mode=='replace' or job.income_conversion then conversions=conversions+1 end
  if job.kind=='remove' then removals=removals+1 end
 end
 local title='Выбрано работ: '..#selection..' · '..forecast.cost..' золота'
 if conversions>0 then title=title..' · замен: '..conversions end
 if removals>0 then title=title..' · снос: '..removals end
 write('queue_title',#selection>0 and title or 'Очередь пуста')

 visible('queue_heading',queue_open)
 write('queue_heading',reviewing and 'Проверка выбранных работ' or 'Общая очередь')
 for i=1,4 do
  local job=selection[(queue_page-1)*4+i]
  local shown=queue_open and job~=nil
  visible('queue_item'..i,shown)
  visible('queue_remove'..i,shown)
  if shown then
   local city=sites[job.region] and sites[job.region].name or job.region
   local summary=city..' · ячейка '..(job.slot_index+1)..' · '..action_name(job)
   write('queue_item'..i,summary..'\n'..price_text(job))
   button('queue_remove'..i,'Убрать',not busy)
  end
 end
 page_controls('queue',queue_page,pages,queue_open,'очередь')
 visible('clear',queue_open)
 button('clear','Очистить',not busy and #selection>0)
 local changes
 if forecast.unknown then changes='Эффекты: оценка недоступна'
 else
  changes='Золото '..signed(forecast.gold)..'/ход · пища '..signed(forecast.food)..'/ход'
  if balances.warp_available then changes=changes..' · варп-камень '..signed(forecast.warp)..'/ход' end
 end
 write('total',#selection>0 and changes or '')
 local alerts={}
 for _,job in ipairs(selection) do
  local b=catalog.builds[job.level]
  if b and b.project then alerts[#alerts+1]=project_warning(b) end
 end
 for _,warning in ipairs(forecast.warnings) do alerts[#alerts+1]=warning end
 local cities={}
 for key,city in pairs(forecast.cities) do
  cities[#cities+1]=(sites[key] and sites[key].name or key)..': обнаруж. '..tostring(city.before or '?')..
    ', будет '..tostring(city.after or '?')..' / '..tostring(city.threshold or '?')
 end
 table.sort(cities)
 local summary=changes..'\nСодержание '..signed(forecast.upkeep)..' золота/ход\n'..table.concat(cities,'\n')
 local warnings=table.concat(alerts,'\n')
 control('total'):SetTooltipText(summary..'\n'..warnings,true)
 write('feedback',feedback~='' and feedback or alerts[1] or '')
 control('feedback'):SetTooltipText(feedback..'\n'..warnings,true)
 control('review'):SetTooltipText(summary..'\n'..warnings,true)
 local confirm='Подтвердить работы'
 if conversions>0 and removals>0 then confirm='Подтвердить замены и снос'
 elseif removals>0 then confirm='Подтвердить работы и снос'
 elseif conversions>0 then confirm='Подтвердить работы и замены' end
 button('review',busy and 'Отправка…' or reviewing and confirm or 'Проверить очередь',not busy and #selection>0 and player_turn())
 button('queue_toggle',queue_open and 'Свернуть очередь' or 'Открыть очередь',not busy and #selection>0,queue_open)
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
local function details_text(job)
 local lines={action_name(job),price_text(job),brief_effect(job)}
 if job.delta then
  lines[#lines+1]='Содержание '..signed(job.delta.upkeep)..' золота/ход'
 end
 if job.projection then
  lines[#lines+1]='Сравнение с сохранением постройки при неизменном доходе хозяина.'..
    '\nДиапазон учитывает доход во время работ от нуля до текущего дохода здания.'
 end
 local effects=other_effects(job)
 if effects~='' then lines[#lines+1]='Изменения эффектов здания:\n'..effects end
 if job.building.project then lines[#lines+1]=project_warning(job.building) end
 return table.concat(lines,'\n\n')
end

local function choices_for(region,index)
 return (options_by_region[region] or {})[index] or {}
end

local function is_open(region,index)
 return active_slot and active_slot.region==region and active_slot.index==index
end

local function slot_text(site,state,choices)
 if not state or state.active==false then return 'Ячейка недоступна','' end
 if state.unknown then return 'Данные недоступны','' end
 local current=state.current and catalog.builds[state.current]
 local name=state.current and label(state.current) or 'Свободная ячейка'
 local status
 if state.slot and find_selected(state.slot) then status='Выбрана работа'
 elseif state.dismantling then status='Сносится'
 elseif state.queued then
  if not state.current then name=label(state.queued) end
  status=state.current and 'В очереди строительство' or 'Строится'
 elseif current and current.protected then status='Защищённая постройка'
 elseif current and current.spread>0 then
  status='Целей: '..site.targets
  if site.targets==0 and #choices>0 then status=status..' · возможен снос' end
 elseif #choices>0 then
  status=state.current and ('Вариантов: '..#choices) or 'Строительство'
 end
 return name,status or ''
end

local function render_overview(show)
 visible_slots,visible_work={},{}
 local city_view=view=='cities'
 local list={}
 local show_filter=show and city_view
 visible('hide_completed',show_filter)
 if show_filter then
  button('hide_completed',hide_completed and 'Показать все города' or 'Скрыть завершённые',not busy,hide_completed)
  control('hide_completed'):SetTooltipText('Скрывает города с четырьмя готовыми постройками максимального уровня.',true)
 end
 if show then
  local tiers=show_filter and hide_completed and management.max_tiers(catalog.builds,faction_key)
  for _,site in pairs(sites) do
   if not tiers or not management.city_complete(site,catalog.builds,tiers) then list[#list+1]=site end
  end
  table.sort(list,function(a,b)
   if a.name~=b.name then return a.name<b.name end
   return a.region<b.region
  end)
 end
 local work={}
 if show and not city_view then
  for _,site in ipairs(list) do
   for index=0,3 do
    local options={}
    for _,job in ipairs(choices_for(site.region,index)) do
     if management.work_matches(job,work_filter) then options[#options+1]=job end
    end
    if #options>0 then
     work[#work+1]={site=site,index=index,options=options}
    end
   end
  end
 end
 for _,filter in ipairs(work_filters) do
  visible(filter[1],show and not city_view)
  if show and not city_view then button(filter[1],filter[3],not busy,work_filter==filter[2]) end
 end
 local entries=city_view and list or work
 local pages=page_count(#entries,4)
 if show then overview_page=math.min(overview_page,pages) end
 local expansion_y,expanded_choices,slot_site,slot_state
 for row=1,4 do
  local entry=show and entries[(overview_page-1)*4+row]
  local city_shown=not not (city_view and entry)
  local work_shown=not not (not city_view and entry)
  local y=(city_view and 114 or 154)+(row-1)*(city_view and 62 or 54)
  if expansion_y then y=y+204 end
  visible('city_name'..row,city_shown)
  visible('city_status'..row,city_shown)
  for col=0,3 do
   local idx=(row-1)*4+col+1
   local id='city_slot'..idx
   local upgrade_id='city_upgrade'..idx
   local has_upgrade=false
   visible(id,city_shown)
   if city_shown then
    local slot=entry.slots[col]
    local options=choices_for(entry.region,col)
    local name,status=slot_text(entry,slot,options)
    local opened=is_open(entry.region,col)
    local slot_exists=slot and slot.active~=false
    local x=208+col*225
    move(id,x,y)
    button(id,name..(status~='' and '\n'..status or ''),not busy and slot_exists,opened)
    local tooltip=entry.name..' · ячейка '..(col+1)..'\n'..name..'\n'..status
    if slot and slot.queued then tooltip=tooltip..'\nСтроится: '..label(slot.queued) end
    for _,job in ipairs(options) do
     if job.mode=='upgrade' then
      has_upgrade=true
      tooltip=tooltip..'\nУлучшение: '..label(job.level)
      if job.affordable==false then tooltip=tooltip..' · не хватает ресурсов' end
     end
    end
    if has_upgrade then move(upgrade_id,x+200,y+4) end
    control(id):SetTooltipText(tooltip,true)
    if slot_exists then visible_slots[idx]={region=entry.region,index=col} end
    if opened and slot_exists then
     expansion_y=y+62
     expanded_choices,slot_site,slot_state=options,entry,slot
    end
   end
   visible(upgrade_id,has_upgrade)
  end
  if city_shown then
   move('city_name'..row,24,y+4);move('city_status'..row,24,y+31)
   write('city_name'..row,entry.name)
   local status=entry.discovered and 'Обнаружен' or 'Обнаруж. '..detection(entry,entry.discovery)
   write('city_status'..row,status)
  end
  for _,id in ipairs({'work_bg','work_title','work_status','work_open'}) do visible(id..row,work_shown) end
  if work_shown then
   local site,index,options=entry.site,entry.index,entry.options
   local opened=is_open(site.region,index)
   local label_text=site.name..' · '..(site.slots[index].current and label(site.slots[index].current) or 'Свободная ячейка')
   local blurb=#options==1 and action_name(options[1]) or ('Вариантов: '..#options)
   if work_filter=='remove' then blurb='Целей: 0 · освободится ячейка' end
   write('work_title'..row,label_text)
   write('work_status'..row,'Ячейка '..(index+1)..' · '..blurb)
   move('work_bg'..row,18,y);move('work_title'..row,28,y)
   move('work_status'..row,28,y+25);move('work_open'..row,944,y+7)
   button('work_open'..row,opened and 'Свернуть' or 'Варианты',not busy,opened)
   visible_work[row]={region=site.region,index=index}
   if opened then
    expansion_y=y+54
    expanded_choices,slot_site,slot_state=options,site,site.slots[index]
   end
  end
 end
 local empty=show and #entries==0
 visible('overview_empty',empty)
 if empty then
  local message='Подходящих работ нет.'
  if city_view then
   message=hide_completed and next(sites) and 'Все города завершены. Можно снова показать их кнопкой сверху.' or 'Подземных городов пока нет.'
  end
  write('overview_empty',message)
 end
 page_controls('overview',overview_page,pages,show,city_view and 'города' or 'работы')
 return expansion_y,expanded_choices,slot_site,slot_state
end

local function render_slot(y,choices,site,state)
 visible_choices={}
 local shown=y~=nil
 local pages=page_count(choices and #choices or 0,2)
 local placements={{'slot_panel',18,0},{'slot_heading',30,4},
  {'slot_close',959,4},{'slot_notice',30,41},{'slot_horizon',823,4},
  {'choice_previous',924,160},{'choice_page',978,160},{'choice_next',1038,160}}
 local money=false
 if choices then
  for _,job in ipairs(choices) do
   if job.income_conversion or job.projection then money=true;break end
  end
  if not money and state.current then
   local building=catalog.builds[state.current]
   money=building and building.section=='gold' and building.spread==0
    and not state.unknown and not state.dismantling and not state.queued
  end
 end
 for _,item in ipairs(placements) do
  local id=item[1]
  local show=shown
  if id=='slot_notice' then show=shown and #choices==0 end
  if id=='slot_horizon' then show=shown and money end
  if id=='choice_previous' or id=='choice_page' or id=='choice_next' then show=shown and pages>1 end
  if show then move(id,item[2],y+item[3]) end
  visible(id,show)
 end
 if shown then
  local name,status=slot_text(site,state,choices)
  write('slot_heading',site.name..' · ячейка '..(active_slot.index+1)..' · '..name)
  if #choices==0 then write('slot_notice',status~='' and status or 'Доступных работ в этой ячейке сейчас нет.') end
  button('slot_close','Свернуть',not busy)
  if money then
   button('slot_horizon',horizon..' ходов',not busy)
   control('slot_horizon'):SetTooltipText('Срок сравнения доходных работ: 10, 20 или 40 ходов',true)
  end
  choice_page=math.min(choice_page,pages)
 end
 page_controls('choice',choice_page,pages,shown,'варианты')
 for i=1,2 do
  local job=shown and choices[(choice_page-1)*2+i]
  visible_choices[i]=job
  local x=i==1 and 30 or 568
  local elements={{'choice_title',0,42},{'choice_effect',0,69},{'choice_price',0,134},
   {'choice_more',0,160},{'choice_pick',153,160}}
  for _,item in ipairs(elements) do
   local id=item[1]..i
   if job then move(id,x+item[2],y+item[3]) end
   visible(id,job~=nil and job~=false)
  end
  if job then
   local details=details_text(job)
   write('choice_title'..i,action_name(job))
   local effects=job.building.project and project_warning(job.building) or brief_effect(job)
   write('choice_effect'..i,effects)
   local price=job.kind=='remove' and 'Штатный снос' or (job.gold..' золота · '..job.turns..' х.')
   if job.kind=='remove' and type(job.refund_gold)=='number' then price=price..' · возврат: '..job.refund_gold end
   if next(job.resources or {}) then price=price..' · есть стоимость в ресурсах' end
   write('choice_price'..i,price)
   button('choice_more'..i,'Подробности',not busy)
   button('choice_pick'..i,selected(job) and 'Убрать из очереди' or 'Добавить в очередь',not busy,selected(job))
   control('choice_pick'..i):SetTooltipText(details,true)
  end
 end
end

local function render_preset(show)
 for _,id in ipairs({'preset_heading','mode','preset_save','preset_offer','preset_previous','preset_next','preset_page','preset_all'}) do visible(id,show and not picker) end
 local mpages=math.max(1,math.ceil(#missing/5));preset_page=math.min(preset_page,mpages)
 for i=1,5 do
  local entry=missing[(preset_page-1)*5+i]
  visible('preset_city'..i,show and not picker and entry~=nil);visible('preset_pick'..i,show and not picker and entry~=nil)
  if show and not picker and entry then local chosen=preset_selected(entry)
   write('preset_city'..i,entry.site.name..'\n'..(entry.plan and #entry.plan..' недостающих построек' or entry.reason));button('preset_pick'..i,chosen and 'Убрать' or 'Выбрать',not busy and entry.plan~=nil,chosen)
  end
 end
 if show then
  write('preset_heading','Пресет новых городов · четыре фиксированные ячейки');button('mode',mode_names[draft.mode],not busy);button('preset_save','Сохранить пресет',not busy)
  local n=0;for _ in pairs(pending) do n=n+1 end;write('preset_offer','Новых городов: '..n..'\nНеполный пресет: '..#missing..'\nАвтоматика проверяет пищу, содержание и обнаруживаемость.')
  icon_button('preset_previous','Предыдущая страница городов',not busy and preset_page>1);icon_button('preset_next','Следующая страница городов',not busy and preset_page<mpages);write('preset_page',preset_page..' / '..mpages);button('preset_all','Выбрать страницу',not busy and #missing>0)
 end
 for i=1,4 do
  visible('preset_slot'..i,show);visible('preset_label'..i,show and not picker)
  if show then local key=draft.levels[i];local b=catalog.builds[key];local v=b and b.variants and b.variants[faction_key]
   button('preset_slot'..i,nil,not busy,picker==i);trace_render('slot'..i..'_image_begin');control('preset_slot'..i):SetImagePath(b and (v and v.icon or b.icon) or 'ui/skins/default/build_slot_empty.png',1);trace_render('slot'..i..'_image_ready')
   write('preset_label'..i,i..' · '..(b and label(key) or 'Пусто'));control('preset_slot'..i):SetTooltipText(b and label(key) or 'Пропустить эту ячейку',true)
  end
 end
 trace_render('slots_ready')
 for _,id in ipairs({'picker_hint','picker_clear','picker_cancel','picker_previous','picker_next'}) do visible(id,show and picker~=nil) end
 if show and picker then write('picker_hint','Выбери первое здание · ячейка '..picker);button('picker_clear','Оставить пустой',true);button('picker_cancel','Назад',true);icon_button('picker_previous','Предыдущая страница построек',picker_page>1);icon_button('picker_next','Следующая страница построек',picker_page*16<#starter_options) end
 for i=1,16 do local key=starter_options[(picker_page-1)*16+i];visible('preset_option'..i,show and picker~=nil and key~=nil)
  if show and picker and key then local b=catalog.builds[key];local v=b.variants and b.variants[faction_key];control('preset_option'..i):SetImagePath(v and v.icon or b.icon,1);control('preset_option'..i):SetTooltipText(label(key)..'\nДоступность будет проверена для выбранного клана и ячейки.',true) end
 end
end

local function render_details()
 local show=detail_job~=nil and not queue_open
 for _,id in ipairs({'details_heading','details_text','details_close'}) do visible(id,show) end
 local pages=1
 if show then
  local full=details_text(detail_job)
  local lines={}
  for line in (full..'\n'):gmatch('(.-)\n') do lines[#lines+1]=line end
  pages=page_count(#lines,16)
  detail_page=math.min(detail_page,pages)
  local shown={}
  for i=(detail_page-1)*16+1,math.min(detail_page*16,#lines) do shown[#shown+1]=lines[i] end
  write('details_heading','Подробности работы')
  write('details_text',table.concat(shown,'\n'))
  control('details_text'):SetTooltipText(full,true)
  button('details_close','Назад к ячейке',not busy)
 end
 page_controls('details',detail_page,pages,show,'эффекты')
end

render=function()
 if not panel then return end
 local current,reason=acquire_panel(false)
 if not current then error(reason) end
 if not current:Visible() then return end
 if #selection==0 then queue_open=false end
 trace_render('begin')
 icon_button('close','Закрыть',true)
 local count=0
 for _ in pairs(sites) do count=count+1 end
 write('title','Подземные города')
 write('faction',text('factions_screen_name_'..faction_key,'Скавены')..' · городов: '..count)
 write('balance','Казна '..tostring(balances.gold or '?')..' · пища '..signed(balances.food_net)..'/ход')
 button('view_cities','Обзор городов',not busy,view=='cities' and not show_preset)
 button('view_work','Список работ',not busy,view=='work' and not show_preset)
 button('preset','Пресет',not busy,show_preset)
 local y,choices,site,slot=render_overview(not show_preset and not queue_open and not detail_job)
 render_slot(y,choices,site,slot)
 render_preset(show_preset and not queue_open)
 render_details()
 queue_summary()
 trace_render('end')
end
local function schedule_refresh()
 if refresh_queued then return end;refresh_queued=true
 cm:real_callback(function()
  refresh_queued=false;if busy or not panel then return end;reviewing=false;detail_job=nil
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
local function toggle_slot(slot)
 if not slot then return end
 if is_open(slot.region,slot.index) then active_slot=nil
 else active_slot=slot end
 choice_page=1
end

local function change_horizon()
 horizon=horizon==10 and 20 or horizon==20 and 40 or 10
 reviewing=false
 for i=#selection,1,-1 do
  local job=selection[i]
  if job.income_conversion then
   job.income_horizon=horizon
   if not management.income_valid(job,jobs,sites,catalog.builds) then
    table.remove(selection,i)
    feedback='Срок изменён: невыгодная замена снята с выбора.'
   end
  end
 end
 choice_page=1
 refresh_options()
end

preset_selected=function(entry)
 if not entry.plan or #entry.plan==0 then return false end
 for _,job in ipairs(entry.plan) do if not selected(job) then return false end end
 return true
end

local function choose_preset(entry,toggle)
 if not entry or not entry.plan then return end
 if preset_selected(entry) then
  if toggle then for _,job in ipairs(entry.plan) do choose(job,false) end end
  return
 end
 for _,job in ipairs(entry.plan) do
  local _,prior=find_selected(job.slot)
  if prior and not selected(job) then
   feedback='В ячейке уже выбрана другая работа.'
   return
  end
 end
 for _,job in ipairs(entry.plan) do choose(job,true) end
end

local function handle_indexed(action)
 local item=action_indices[action]
 if not item then return end
 local kind,index=item.kind,item.index
 if kind=='city_slot' then toggle_slot(visible_slots[index])
 elseif kind=='work_open' then toggle_slot(visible_work[index])
 elseif kind=='choice_pick' then
  local job=visible_choices[index]
  if job then
   if job.building.project and not selected(job) then
    -- A project can be shown at each legal slot, but queue one instance.
    for i=#selection,1,-1 do
     local other=selection[i]
     if other.region==job.region and other.level==job.level then table.remove(selection,i) end
    end
   end
   choose(job,not selected(job))
  end
 elseif kind=='choice_more' then
  detail_job=visible_choices[index] or nil
  detail_page=1
 elseif kind=='queue_remove' and queue_open then
  local job=selection[(queue_page-1)*4+index]
  if job then choose(job,false) end
 elseif kind=='preset_slot' and show_preset and not queue_open then
  picker,picker_page=index,1
 elseif kind=='preset_option' and picker and not queue_open then
  local key=starter_options[(picker_page-1)*16+index]
  if key then draft.levels[picker]=key;picker=nil;update_missing() end
 elseif kind=='preset_pick' and show_preset and not picker and not queue_open then
  choose_preset(missing[(preset_page-1)*5+index],true)
 end
end

local function click(action)
 if action=='open' then
  if undercity.ui_valid(panel) and panel:Visible() then panel:SetVisible(false)
  else open_management() end
  return
 end
 if not panel then return end
 local current,reason=acquire_panel(false)
 if not current then error(reason) end
 if not current:Visible() then return end
 if action=='close' then panel:SetVisible(false);return end
 if busy or not control(action):Visible() then return end

 feedback=''
 if action=='view_cities' or action=='view_work' then
  view=action=='view_cities' and 'cities' or 'work'
  show_preset,picker,queue_open,reviewing=false,nil,false,false
  active_slot,detail_job,overview_page=nil,nil,1
 elseif action=='hide_completed' then
  hide_completed=not hide_completed
  active_slot,overview_page=nil,1
 elseif work_actions[action] then
  work_filter=work_actions[action]
  active_slot,overview_page=nil,1
 elseif action=='overview_previous' or action=='overview_next' then
  overview_page=math.max(1,overview_page+(action=='overview_next' and 1 or -1))
  active_slot=nil
 elseif action=='slot_close' then active_slot=nil
 elseif action=='slot_horizon' then change_horizon()
 elseif action=='choice_previous' then choice_page=math.max(1,choice_page-1)
 elseif action=='choice_next' then choice_page=choice_page+1
 elseif action=='details_close' then detail_job=nil
 elseif action=='details_previous' then detail_page=math.max(1,detail_page-1)
 elseif action=='details_next' then detail_page=detail_page+1
 elseif action=='queue_toggle' then
  queue_open,reviewing,detail_job=not queue_open,false,nil
 elseif action=='queue_previous' then queue_page=math.max(1,queue_page-1)
 elseif action=='queue_next' then queue_page=queue_page+1
 elseif action=='clear' then selection={};reviewing=false;queue_open=false
 elseif action=='preset' then
  show_preset,picker=not show_preset,nil
  queue_open,reviewing,detail_job=false,false,nil
  update_missing()
 elseif action=='mode' then
  for i,mode in ipairs(modes) do
   if mode==draft.mode then draft.mode=modes[i%#modes+1];break end
  end
 elseif action=='preset_save' then
  preset={mode=draft.mode,levels={unpack(draft.levels)}}
  cm:set_saved_value(saved_key,preset)
  feedback='Пресет сохранён'
  if preset.mode=='auto' then cm:real_callback(drain_presets,250) end
 elseif action=='picker_clear' and picker then
  draft.levels[picker]='';picker=nil;update_missing()
 elseif action=='picker_cancel' then picker=nil
 elseif action=='picker_previous' then picker_page=math.max(1,picker_page-1)
 elseif action=='picker_next' then picker_page=math.min(picker_page+1,page_count(#starter_options,16))
 elseif action=='preset_previous' then preset_page=math.max(1,preset_page-1)
 elseif action=='preset_next' then preset_page=preset_page+1
 elseif action=='preset_all' then
  for i=(preset_page-1)*5+1,math.min(#missing,preset_page*5) do choose_preset(missing[i],false) end
 elseif action=='review' and #selection>0 and player_turn() then
  if reviewing then execute({unpack(selection)},false);return end
  if refresh() then
   local invalid=false
   for _,job in ipairs(selection) do if not valid_selection(job) then invalid=true end end
   local forecast=management.forecast(selection,sites,catalog.builds,balances,false)
   reviewing,queue_open,detail_job=not invalid and forecast.ok,true,nil
   if not reviewing then
    feedback=invalid and 'Условия изменились. Убери устаревшие работы и выбери их заново.' or table.concat(forecast.warnings,'\n')
   end
  end
 else handle_indexed(action) end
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
  render_probe=(action=='preset' or indexed and indexed.kind=='preset_slot') and action or nil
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
 log('ready|test.12|'..faction_key)
end)
