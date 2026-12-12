local management={}
local function number(v) return type(v)=='number' and v==v and v~=1/0 and v~=-1/0 end
function management.starters(catalog,faction_key)
 local result={}
 for _,key in ipairs(catalog.starters) do
  local b=catalog.builds[key];local variant=b.variants and b.variants[faction_key]
  if (b.generic_variant or variant) and not (variant and variant.disabled) then result[#result+1]=key end
 end
 return result
end
function management.delta(site,current,target,damaged)
 current=current or {};target=target or {}
 if current.unknown or target.unknown or damaged then return nil,'Нет точной оценки эффектов здания' end
 local share=(target.share or 0)-(current.share or 0)
 if share~=0 and not number(site.gdp) then return nil,'Нет дохода поселения-хозяина' end
 local d={}
 for _,k in ipairs({'food','warp','upkeep','spread','discovery'}) do d[k]=(target[k] or 0)-(current[k] or 0) end
 d.gold=(target.flat_gold or 0)-(current.flat_gold or 0)+(share~=0 and site.gdp*share or 0)-d.upkeep
 return d
end
function management.rank(jobs,sites,builds,tab,filter,reverse,conversion)
 local result,seen={},{};filter=filter or {}
 for _,job in ipairs(jobs) do
  local target,current,site=builds[job.level],builds[job.current],sites[job.region]
  if target and site then
   local category=false;for _,v in ipairs(target.categories) do if v==tab then category=true end end
   if tab=='capture' or tab=='landmark' then category=target.section==tab end
   local same=current and target.chain==current.chain
   local allowed=tab=='projects' and target.project and job.kind~='remove'
    or tab=='remove' and job.kind=='remove' and current and (current.spread or 0)>0 and site.targets==0
    or job.kind=='upgrade' and current and not target.project and not target.protected and category
     and (conversion and not same and target.tier>=current.tier or not conversion and same and target.tier>current.tier)
   if tab=='spread' and (site.targets==0 or site.spread_pending) then allowed=false end
   if allowed then
    local entry={};for k,v in pairs(job) do entry[k]=v end
    entry.delta,entry.unknown=management.delta(site,current,job.kind~='remove' and target or nil,job.damaged)
    local d=entry.delta
    entry.gain=d and ({gold=d.gold,food=d.food,warp=d.warp,spread=d.spread,stealth=-d.discovery})[tab] or nil
    entry.payback=d and d.gold>0 and job.gold/d.gold or 1/0
    entry.site,entry.building,entry.changing_type=site,target,conversion
    if (not filter.max_cost or job.gold<=filter.max_cost)
     and (not filter.max_turns or job.turns<=filter.max_turns)
     and (not filter.tier or current and current.tier==filter.tier)
     and (not filter.min_gain or entry.gain and entry.gain>=filter.min_gain)
     and (not filter.min_targets or site.targets>=filter.min_targets)
     and (not filter.max_discovery or number(site.discovery) and site.discovery<=filter.max_discovery)
     and (not filter.max_payback or entry.payback<=filter.max_payback)
     and not seen[job.slot..':'..job.level..':'..job.kind] then
     result[#result+1]=entry;seen[job.slot..':'..job.level..':'..job.kind]=true
    end
   end
  end
 end
 local function before(a,b)
  if tab=='gold' and a.payback~=b.payback then return a.payback<b.payback end
  if tab=='spread' and a.site.targets~=b.site.targets then return a.site.targets>b.site.targets end
  if tab~='gold' and a.gain~=b.gain then return (a.gain or -1/0)>(b.gain or -1/0) end
  if a.gold~=b.gold then return a.gold<b.gold end
  if a.site.name~=b.site.name then return a.site.name<b.site.name end
  if a.slot~=b.slot then return a.slot<b.slot end
  return a.level<b.level
 end
 table.sort(result,reverse and function(a,b)return before(b,a) end or before)
 return result
end
function management.preset(jobs,site,levels,builds,reserved)
 local plan,chains={},{};reserved=reserved or {}
 for index=1,4 do
  local key=levels[index] or ''
  if key~='' then
   local goal=builds[key]
   if not goal or goal.project or goal.protected or chains[goal.chain] then return nil,'Недопустимый или повторяющийся тип пресета' end
   chains[goal.chain]=true
   local state=site.slots[index-1]
   if not state then return nil,'Ячейка недоступна' end
   local existing=builds[state.queued or state.current]
   if existing and existing.chain==goal.chain and existing.tier>=goal.tier and not state.dismantling then
    -- This exact position is already satisfied.
   elseif state.current or state.queued or state.dismantling or reserved[index-1] then
    return nil,'Ячейка '..index..' занята'
   else
    local candidate
    for _,job in ipairs(jobs) do if job.region==site.region and job.kind=='build' and job.slot_index==index-1 and job.level==key then candidate=job;break end end
    if not candidate then return nil,'Постройка в ячейке '..index..' недоступна этому клану' end
    plan[#plan+1]=candidate
   end
  end
 end
 return plan
end
function management.forecast(jobs,sites,builds,balances,automatic)
 local f={ok=true,cost=0,gold=0,food=0,warp=0,upkeep=0,pending_food=0,pending_gold=0,cities={},resources={},warnings={},unknown=false}
 local slots={}
 local function warn(text,block) f.warnings[#f.warnings+1]=text;if block then f.ok=false end end
 local function city_for(key)
  if not f.cities[key] then
   local site=sites[key]
   f.cities[key]={before=site and site.discovery,after=site and site.discovery,threshold=site and site.threshold}
  end
  return f.cities[key]
 end
 for _,job in ipairs(jobs) do
  if slots[job.slot] then warn('Несколько работ для одной ячейки',true) end
  slots[job.slot]=true;f.cost=f.cost+(job.gold or 0)
  for k,v in pairs(job.resources or {}) do f.resources[k]=(f.resources[k] or 0)+v end
  local site=sites[job.region]
  if not site or not builds[job.level] or job.current and not builds[job.current] then
   warn('Город или постройка изменились',true);f.unknown=true
  else
   local d=management.delta(site,builds[job.current],job.kind~='remove' and builds[job.level] or nil,job.damaged)
   local city=city_for(job.region)
   if not d then f.unknown=true;city.after=nil;warn(site.name..': оценка эффектов недоступна',automatic)
   else
    for _,k in ipairs({'gold','food','warp','upkeep'}) do f[k]=f[k]+d[k] end
    if number(city.after) then city.after=city.after+d.discovery end
   end
   if builds[job.level].project and automatic then warn('Особый проект требует ручного выбора',true) end
  end
 end
 -- Pending construction affects safety, but is not charged a second time.
 for key,site in pairs(sites) do
  for _,job in ipairs(site.pending or {}) do
   local current,target=builds[job.current],job.kind~='remove' and builds[job.level] or nil
   local d=not job.unknown and management.delta(site,current,target,job.damaged)
   if not d then
    f.unknown=true
    if f.cities[key] then f.cities[key].after=nil end
    warn(site.name..': неизвестные эффекты текущей очереди',automatic)
   else
    f.pending_food=f.pending_food+d.food;f.pending_gold=f.pending_gold+d.gold
    if f.cities[key] and number(f.cities[key].after) then f.cities[key].after=f.cities[key].after+d.discovery end
   end
  end
 end
 for key,city in pairs(f.cities) do
  local name=sites[key].name
  if sites[key].discovered then warn(name..': город уже обнаружен',automatic) end
  if not number(city.after) or not number(city.threshold) or city.threshold<=0 then warn(name..': нет данных об обнаруживаемости',automatic)
  elseif city.after>=city.threshold then warn(name..': достигнут порог обнаруживаемости '..city.after..'/'..city.threshold,automatic) end
 end
 if not number(balances.gold) or f.cost>balances.gold then warn('Недостаточно золота',true) end
 for key,amount in pairs(f.resources) do if amount>0 and (not balances.resources or not number(balances.resources[key]) or balances.resources[key]<amount) then warn('Недостаточно ресурса: '..key,true) end end
 if automatic then
  for _,pair in ipairs({{'food','food_net',f.pending_food},{'gold','gold_net',f.pending_gold}}) do
   local change=f[pair[1]]+pair[3];local base=balances[pair[2]]
   if not number(base) then warn('Нет текущего баланса '..pair[1],true)
   elseif change<0 and base+change<0 then warn('Пресет ухудшит дефицит '..pair[1],true) end
  end
 end
 return f
end
-- Compare only actions the native scanner has already quoted as legal.
-- Interim base income is not exposed: bound it between zero and existing net
-- income. A conversion wins only if its worst estimate beats the upgrade best.
local function projection(job,site,current,target,horizon)
 if not number(horizon) or horizon<=0 or not number(job.gold) or job.gold<0
  or not number(job.turns) or job.turns<0 or job.turns~=math.floor(job.turns) then return nil,'Нет точной цены или срока' end
 for _,amount in pairs(job.resources or {}) do if not number(amount) or amount~=0 then return nil,'Стоимость включает другие ресурсы' end end
 local old,why=management.delta(site,nil,current,job.damaged)
 if not old then return nil,why end
 local new,reason=management.delta(site,nil,target,job.damaged)
 if not new then return nil,reason end
 local during=math.min(horizon,job.turns)
 local base=math.max(0,horizon-job.turns)*new.gold-horizon*old.gold-job.gold
 return {low=base+during*math.min(0,old.gold),high=base+during*math.max(0,old.gold),before=old.gold,after=new.gold}
end
local function income_entry(job,site,builds,horizon)
 local entry={};for k,v in pairs(job) do entry[k]=v end
 entry.site,entry.building=site,builds[job.level]
 entry.delta,entry.unknown=management.delta(site,builds[job.current],entry.building,job.damaged)
 entry.projection,entry.comparison_unknown=projection(job,site,builds[job.current],entry.building,horizon)
 entry.payback=entry.delta and entry.delta.gold>0 and job.gold/entry.delta.gold or 1/0
 return entry
end
local function prefer(a,b)
 if not b then return true end
 local ap,bp=a.projection,b.projection
 if ap and not bp then return true elseif bp and not ap then return false end
 if ap and ap.low~=bp.low then return ap.low>bp.low end
 if a.gold~=b.gold then return a.gold<b.gold end
 if a.turns~=b.turns then return a.turns<b.turns end
 return a.level<b.level
end
local function matches(entry,filter)
 filter=filter or {};local d=entry.delta;local site=entry.site
 return (not filter.max_cost or entry.gold<=filter.max_cost)
  and (not filter.max_turns or entry.turns<=filter.max_turns)
  and (not filter.min_gain or d and d.gold>=filter.min_gain)
  and (not filter.max_discovery or d and number(site.discovery) and site.discovery+d.discovery<=filter.max_discovery)
  and (not filter.max_payback or entry.payback<=filter.max_payback)
end
function management.income_groups(jobs,sites,builds,horizon,region,filter,reverse)
 local groups,by_slot,seen={},{},{}
 for _,job in ipairs(jobs) do
  local current,target,site=builds[job.current],builds[job.level],sites[job.region]
  if job.kind=='upgrade' and site and (not region or region==job.region)
   and current and not current.protected and not current.project and target and not target.protected and not target.project
   and target.section=='gold' and ((target.flat_gold or 0)~=0 or (target.share or 0)~=0)
   and (target.chain==current.chain and target.tier>current.tier or target.chain~=current.chain) then
   local key=job.region..':'..job.slot;local identity=key..':'..job.level
   if not seen[identity] then
    seen[identity]=true
    local group=by_slot[key]
    if not group then group={income_group=true,slot=job.slot,slot_index=job.slot_index,region=job.region,site=site,current=job.current,replacements={}};local value=management.delta(site,nil,current,job.damaged);group.current_income=value and value.gold;by_slot[key]=group;groups[#groups+1]=group end
    local entry=income_entry(job,site,builds,horizon)
    if target.chain==current.chain then
     if entry.projection then group.upgrade_ceiling=math.max(group.upgrade_ceiling or 0,entry.projection.high) else group.upgrade_unknown=entry.comparison_unknown or 'Нет оценки одного из улучшений' end
     if prefer(entry,group.upgrade) then group.upgrade=entry end
    else group.replacements[#group.replacements+1]=entry end
   end
  end
 end
 local filtered={}
 for _,group in ipairs(groups) do
  local upgrade=group.upgrade
  local boundary=math.max(0,group.upgrade_ceiling or 0)
  for _,entry in ipairs(group.replacements) do
   -- If the same-chain alternative cannot be valued, superiority is unknown.
   if entry.projection and not group.upgrade_unknown and entry.projection.low>boundary then
    if prefer(entry,group.replacement) then group.replacement=entry end
   else group.reason=entry.comparison_unknown or group.upgrade_unknown or (upgrade and upgrade.comparison_unknown) or 'Выгодной замены за выбранный срок нет' end
  end
  group.replacements=nil
  if group.replacement then group.replacement.income_horizon=horizon;group.replacement.income_conversion=true end
  if filter and filter.tier and builds[group.current].tier~=filter.tier then group.upgrade,group.replacement=nil,nil end
  if group.upgrade and not matches(group.upgrade,filter) then group.upgrade=nil end
  if group.replacement and not matches(group.replacement,filter) then group.replacement=nil end
  if group.upgrade or group.replacement or (not filter or not next(filter)) then filtered[#filtered+1]=group end
 end
 table.sort(filtered,function(a,b)
  local av=a.replacement or a.upgrade;local bv=b.replacement or b.upgrade
  local ag=av and av.projection and av.projection.low or -1/0;local bg=bv and bv.projection and bv.projection.low or -1/0
  if ag~=bg then return reverse and ag<bg or not reverse and ag>bg end
  if a.site.name~=b.site.name then return a.site.name<b.site.name end
  return a.slot<b.slot
 end)
 return filtered
end
function management.income_valid(selected,jobs,sites,builds)
 if not selected.income_conversion then return true end
 for _,group in ipairs(management.income_groups(jobs,sites,builds,selected.income_horizon,selected.region)) do
  local entry=group.replacement
  if entry and entry.slot==selected.slot and entry.level==selected.level and entry.current==selected.current
   and entry.gold==selected.gold and entry.turns==selected.turns then return true end
 end
 return false
end
return management
