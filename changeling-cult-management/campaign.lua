local tr = localization.text
local layout_root = "ui/campaign ui/changeling_cult_management/"
local empty_slot_icon = "ui/skins/default/build_slot_empty.png"
local building_image_index = 1 -- The tile's first image is the parchment behind the icon.
local saved_key = "changeling_cult_management_preset"
local inbox_key = "changeling_cult_management_new_cults"
local per_page = 6
local tabs = {"gold", "books", "spread", "other"}
local tab_names = {gold="Доход", books="Гримуары", spread="Распространение", other="Прочее"}
local spread_mode = "spread"
local change_type = false
local lane_groups = {gold={"gold","gold_parasitic"}, books={"books","supplies"}, spread={"spread","spread_parasitic"}}
local criteria = {
    gold = "Сначала быстрее окупится · симбиотические и паразитические постройки",
    books = "Слева симбиоз · справа паразитизм · прирост обоих ресурсов за ход",
    spread = "Сначала без постройки, затем по числу доступных регионов",
    remove = "Постройки распространения в культах без доступных соседних поселений",
    other = "Дипломатические и военные улучшения · сначала дешевле",
    conversion = "Выгодные замены симбиоза паразитизмом · сначала быстрее окупится",
}
local tiers = {{1,"I"}, {2,"II"}, {3,"III"}}
local current_tier = {"current_tier", "Текущий уровень", tiers}
local building_fields = {current_tier}
local remove_fields = {current_tier}
local other_fields = {{"current_tier","Текущий уровень",{{1,"I"},{2,"II"},{3,"III"},{4,"IV"}}}}
local effect_fields = {
    gold = {{"gain", "Золото за ход", {{100,"от 100"}, {250,"от 250"}, {500,"от 500"}}},
        {"payback", "Окупаемость", {{1,"до 1 х."}, {3,"до 3 х."}, {5,"до 5 х."}}}},
    books = {{"books_gain", "Гримуары за ход", {{4,"от 4"}, {8,"от 8"}, {12,"от 12"}}},
        {"supplies_gain", "Ресурсы за ход", {{1,"от 1"}, {2,"от 2"}, {3,"от 3"}, {4,"от 4"}}}},
    spread = {{"targets", "Доступные регионы", {{1,"от 1"}, {2,"от 2"}, {3,"от 3"}, {5,"от 5"}}}},
    other = {{"category","Тип постройки",{{"diplomacy","Дипломатия"},{"military","Военные"}}}},
}
effect_fields.conversion = effect_fields.gold
local cost_fields = {
    {"gold", "Золото", {{1000,"до 1 000"}, {2000,"до 2 000"}, {5000,"до 5 000"}}},
    {"supplies", "Ресурсы культа", {{10,"до 10"}, {20,"до 20"}, {40,"до 40"}}},
    {"turns", "Срок", {{1,"до 1 х."}, {3,"до 3 х."}, {5,"до 5 х."}}},
}
local modes = {"off", "offer", "auto"}
local mode_name = {off="Вручную", offer="Предложить пресет", auto="Автоматически при основании"}
local preset = {mode="off", levels={}}
for i = 1, catalog.preset_slots do preset.levels[i] = "" end
local draft

local opener, panel
local controls, pending, selections, selected_slots, recent = {}, {}, {}, {}, {}
local scan_jobs, scan_sites = {}, {}
local missing_sites, missing_page = {}, 1
local preset_jobs, inventory_ready = {}, false
local missing_actions={}
for i=1,per_page do missing_actions["preset_missing_pick"..i]=i end
local rows, tab, page = {gold={}, books={}, spread={}, remove={}, other={}, conversion={}}, "gold", 1
local filters = {gold={}, books={}, spread={}, remove={}, other={}, conversion={}}
local reverse_sort = {}
local book_pages = {books=1, supplies=1}
local book_page_jobs = {books={}, supplies={}}
local book_per_page = 4
local lane_actions = {}
for _, lane in ipairs({"books", "supplies"}) do
    for _, command in ipairs({"heading", "previous", "next", "all"}) do
        lane_actions[lane .. "_lane_" .. command] = {lane=lane, command=command}
    end
    for index=1,book_per_page do
        lane_actions[lane .. "_lane_pick" .. index] = {lane=lane, command="pick", index=index}
    end
end
local filter_column
local queue_page = 1
local reviewing, scanning, busy = nil, false, false
local scan_id = 0
local feedback = ""
local show_preset, picker_slot = false, nil
local page_jobs = {}
local render, refresh, drain_presets, prepare_preset

local function log(value)
    out("CULT_MANAGEMENT|" .. tostring(value))
end

local initial_sub, initial_find, initial_match, initial_check = string.sub, string.find, string.match, is_uicomponent
local function page_ui_probe(stage)
    local ok, detail = pcall(function()
        local root = core:get_ui_root()
        local name = tostring(root)
        return "root=" .. name .. "|valid=" .. tostring(is_uicomponent and is_uicomponent(root))
            .. "|prefix=" .. tostring(string.sub(name,1,12))
            .. "|sub_same=" .. tostring(string.sub==initial_sub)
            .. "|find_same=" .. tostring(string.find==initial_find)
            .. "|match_same=" .. tostring(string.match==initial_match)
            .. "|check_same=" .. tostring(is_uicomponent==initial_check)
            .. "|probe=" .. tostring(is_uicomponent and is_uicomponent("UIComponent probe"))
    end)
    log("page_ui|" .. stage .. "|" .. (ok and detail or "probe_failed"))
end

local function localise(key, fallback)
    if not common or type(common.get_localised_string) ~= "function" then return fallback end
    local ok, value = pcall(common.get_localised_string, key)
    return ok and type(value) == "string" and value ~= "" and value ~= key and value or fallback
end

local function settlement_name(key)
    return localise("regions_onscreen_" .. key, key)
end

local function building_name(key)
    if key == "" then return tr("Пропустить") end
    local level = catalog.builds[key] or catalog.preset_builds[key]
    local generic = level.label and tr(level.label) or tr(tab_names[level.group]) .. (level.branch == "symbiotic" and tr(" · симбиоз") or tr(" · паразитизм"))
    local name = localise("building_culture_variants_name_" .. key .. catalog.faction,
        localise("building_levels_onscreen_name_" .. key, generic))
    return name .. " " .. (({"I", "II", "III", "IV", "V"})[level.tier] or tostring(level.tier))
end

local function player()
    return cm:get_faction(catalog.faction)
end

local function player_turn()
    return cm:get_local_faction_name(true) == catalog.faction and cm:is_local_players_turn()
end

local function balances()
    local faction = player()
    local resource = faction:pooled_resource_manager():resource(catalog.resource)
    return faction:treasury(), resource:is_null_interface() and 0 or resource:value()
end

local function target_count(region)
    local count = 0
    local neighbors = region:adjacent_region_list()
    for i = 0, neighbors:num_items() - 1 do
        local neighbor = neighbors:item_at(i)
        local owner = neighbor:owning_faction()
        if not neighbor:is_abandoned() and not owner:is_null_interface() and owner:name() ~= catalog.faction
            and neighbor:foreign_slot_manager_for_faction(catalog.faction):is_null_interface() then
            count = count + 1
        end
    end
    return count
end

local function site_of(region, manager)
    local key = region:name()
    local targets = target_count(region)
    local present = {}
    local slots = manager:slots()
    for i = 0, slots:num_items() - 1 do
        local slot = slots:item_at(i)
        if slot:has_building() then
            local key=slot:building()
            local level = catalog.builds[key]
            local group=level and level.group or catalog.preset_group(key)
            if group then present[group] = true end
        end
    end
    local spread_pending = false
    if native.building_state then
        local state=native.building_state(manager,catalog.builds,catalog.preset_group)
        if not state then return end
        for group,value in pairs(state.present) do if value then present[group]=true end end
        spread_pending=not not state.pending.spread
    elseif native.spread_state then
        present.spread,spread_pending=native.spread_state(manager,catalog.builds)
    end
    local province = region:province_name()
    return {name=settlement_name(key), province=localise("provinces_onscreen_" .. province, nil),
        gdp=region:gdp(), targets=targets, has_spread=not not present.spread, spread_pending=spread_pending,
        has_income=not not present.gold, has_books=not not present.books,groups=present}
end

local function control(id)
    local element = controls[id]
    if not element then
        element = find_uicomponent(panel, "cmgr_" .. id)
        controls[id] = element
    end
    return element
end

local function visible(id, value)
    local child = control(id)
    if child then child:SetVisible(value) end
end

local function write(id, value)
    local child = control(id)
    if child then child:SetStateText(value or "") end
end

local function button(id, value, enabled, active)
    local child = control(id)
    if child then
        child:SetState(enabled and (active and "selected" or "active") or "inactive")
        if value ~= nil then child:SetStateText(value) end
        child:SetInteractive(enabled)
    end
end

local function update_opener()
    if opener then
        opener:SetTooltipText(inventory_ready and (tr("Без дохода / гримуаров: ")..#missing_sites) or tr("Управление культами"), true)
    end
end

local function place_opener()
    local root = core:get_ui_root()
    local provinces = find_uicomponent(root, "tab_regions")
    if not (provinces and provinces:Visible() and provinces:CurrentState():match("^selected")) then
        opener:SetVisible(false)
        return
    end
    local dropdown = find_uicomponent(root, "dropdown_regions")
    local header = dropdown and dropdown:Visible() and find_uicomponent(dropdown, "panel", "panel_clip", "header")
    if not (header and header:Visible()) then opener:SetVisible(false); return end
    local width, height = opener:Dimensions()
    local x, y = header:Position()
    local header_width, header_height = header:Dimensions()
    opener:MoveTo(x + header_width - width - 8, math.floor(y + (header_height - height) / 2))
    opener:SetVisible(true)
end

local function reset_selection()
    selections, selected_slots, reviewing = {}, {}, nil
    preset_jobs={}
    queue_page = 1
end

local function choose(job, enabled)
    local current = selected_slots[job.slot]
    if current then
        selected_slots[job.slot] = nil
        for index, value in ipairs(selections) do
            if value == current then table.remove(selections, index); break end
        end
    end
    if enabled then
        selections[#selections + 1] = job
        selected_slots[job.slot] = job
    end
    reviewing = nil
    queue_page = 1
end

local function is_selected(job)
    local selected = selected_slots[job.slot]
    return selected and management.same(selected, job)
end

local function preset_selected(region)
    for _,job in ipairs(preset_jobs[region] or {}) do if is_selected(job) then return true end end
    return false
end

local function preset_page_entries()
    local entries={}
    for i=1,per_page do
        local entry=missing_sites[(missing_page-1)*per_page+i]
        if entry then entries[#entries+1]=entry end
    end
    return entries
end

local function preset_page_selected()
    local entries=preset_page_entries()
    for _,entry in ipairs(entries) do if not preset_selected(entry.region) then return false end end
    return #entries>0
end

local function page_selected(jobs)
    jobs = jobs or page_jobs
    for _, job in ipairs(jobs) do if not selected_slots[job.slot] then return false end end
    return #jobs > 0
end

local function choose_page(jobs)
    local all_selected, visited = page_selected(jobs), {}
    for _, job in ipairs(jobs) do
        if not visited[job.slot] then
            visited[job.slot] = true
            if all_selected then choose(job, false)
            elseif not selected_slots[job.slot] then choose(job, true) end
        end
    end
end

local function conversion_name(job)
    local numerals = {"I", "II", "III"}
    local current, target = catalog.builds[job.current], catalog.builds[job.level]
    return (current.branch == "symbiotic" and tr("Симбионт ") or tr("Паразит ")) .. numerals[current.tier]
        .. " > " .. (target.branch == "symbiotic" and tr("Симбионт ") or tr("Паразит ")) .. numerals[target.tier]
end

local function effect(job)
    if job.group=="other" then
        local current,level=catalog.builds[job.current],catalog.builds[job.level]
        local numerals={"I","II","III","IV","V"}
        local branch=level.branch=="symbiotic" and tr("Симбионт") or level.branch=="parasitic" and tr("Паразит") or tr("Военная постройка")
        return job.changing_type and conversion_name(job) or (branch.."\n"..numerals[current.tier].." > "..numerals[level.tier])
    elseif job.group == "conversion" then
        local function amount(value)
            return (string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", ""))
        end
        return string.format(tr("%s > %s зол. / ход\n+%s · окупаемость: %.1f х."), amount(job.income_before), amount(job.income_after), amount(job.gain), job.payback)
    elseif job.group == "gold" then
        return string.format(tr("+%d зол. / ход\nОкупаемость: %.1f х."), job.gain, job.payback)
    elseif job.group == "books" then
        return "+" .. tostring(job.gain) .. tr(" гримуаров / ход")
    end
    local targets = tostring(job.site.targets)
    return job.new_spread and (targets .. tr("\nНет строения распространения")) or targets
end

local function short_place(job)
    local name = job.site and job.site.name or settlement_name(job.region)
    return job.kind == "remove" and (tr("Снести · ") .. name) or name
end

local function offers()
    local candidates = {}
    for key in pairs(pending) do candidates[#candidates + 1] = key end
    table.sort(candidates)
    return candidates
end

local function allowance(gold, supplies)
    local purse, stock = balances()
    if purse >= gold and stock >= supplies then return end
    return tr("Не хватает ") .. math.max(0, gold - purse) .. tr(" зол. и ") .. math.max(0, supplies - stock) .. tr(" ресурсов культа.")
end

local function fields_for(column)
    if column == "heading_place" then return tab=="other" and other_fields or (tab == "remove" or tab == "conversion") and remove_fields or building_fields end
    if column == "heading_effect" then return tab=="remove" and {} or effect_fields[tab] end
    if column == "heading_cost" then return tab=="remove" and {} or cost_fields end
end

local function apply_filters(changed_lane)
    local orders = {remove=reverse_sort.remove,other=reverse_sort.other}
    if lane_groups[tab] then
        for i,lane in ipairs({"books","supplies"}) do orders[lane_groups[tab][i]]=reverse_sort[tab..lane] end
    end
    rows = management.rank(scan_jobs, scan_sites, catalog.builds, filters, orders, change_type and tab ~= "remove")
    if changed_lane then book_pages[changed_lane] = 1
    else book_pages.books, book_pages.supplies = 1, 1 end
end

local function draw_books(show)
    for column, lane in ipairs({"books", "supplies"}) do
        local prefix = lane .. "_lane_"
        for _, suffix in ipairs({"heading", "previous", "page", "next", "all"}) do visible(prefix .. suffix, show) end
        local group = lane_groups[tab] and lane_groups[tab][column]
        local list = group and rows[group] or {}
        local last = math.max(1, math.ceil(#list / book_per_page))
        book_pages[lane] = math.min(book_pages[lane], last)
        book_page_jobs[lane] = {}
        local heading = lane == "books" and tr("Симбионт") or tr("Паразит")
        if change_type then heading = heading .. (lane == "books" and tr(" > Паразит") or tr(" > Симбионт")) end
        button(prefix .. "heading", heading .. " (" .. #list .. ")" .. (reverse_sort[tab..lane] and tr(": обратный порядок") or tr(": обычный порядок")), not busy and not scanning, reverse_sort[tab..lane])
        control(prefix .. "heading"):SetTooltipText(tab == "gold" and tr("По окупаемости; затем по стоимости.")
            or tab == "spread" and tr("Сначала без распространения, затем по числу доступных соседей.")
            or tr("По приросту гримуаров, затем ресурсов культа; при равенстве — сначала дешевле."), true)
        for i = 1, book_per_page do
            local job = show and list[(book_pages[lane] - 1) * book_per_page + i]
            local selected = job and is_selected(job)
            for _, suffix in ipairs({"bg", "place", "building", "gain", "price", "pick"}) do visible(prefix .. suffix .. i, not not job) end
            visible(prefix .. "selection" .. i, not not selected)
            if job then
                book_page_jobs[lane][i] = job
                write(prefix .. "place" .. i, job.site.name)
                write(prefix .. "building" .. i, (job.changing_type and conversion_name(job) or building_name(job.level)) .. (job.site.province and "\n" .. job.site.province or ""))
                control(prefix .. "building" .. i):SetTooltipText((job.changing_type and building_name(job.current).." > " or "")..building_name(job.level), true)
                local gain = tab == "books" and string.format(tr("%+d грим./ход\n%+d рес./ход"), job.books_gain, job.supplies_gain)
                    or tab == "gold" and string.format(tr("%+.1f зол./ход\n%s"),job.gain,job.gain>0 and type(job.payback)=="number" and string.format(tr("Окуп.: %.1f х."),job.payback) or job.gain==0 and tr("Доход без изменений") or tr("Доход снижается"))
                    or (tostring(job.site.targets)..tr(" соседей\n")..(job.new_spread and tr("Нет распространения") or tr("Есть распространение")))
                write(prefix .. "gain" .. i, gain)
                write(prefix .. "price" .. i, job.gold .. tr("з · ") .. job.supplies .. tr("р · ") .. job.turns .. tr("х"))
                control(prefix .. "price" .. i):SetTooltipText(job.gold .. tr(" зол. · ") .. job.supplies .. tr(" рес.\nСрок: ") .. job.turns .. tr(" х."), true)
                button(prefix .. "pick" .. i, selected and tr("Убрать") or tr("Выбрать"), not busy and not scanning, selected)
            end
        end
        write(prefix .. "page", book_pages[lane] .. " / " .. last)
        button(prefix .. "previous", tr("Назад"), book_pages[lane] > 1 and not busy and not scanning)
        button(prefix .. "next", tr("Далее"), book_pages[lane] < last and not busy and not scanning)
        button(prefix .. "all", page_selected(book_page_jobs[lane]) and tr("Снять страницу") or tr("Выбрать страницу"), #book_page_jobs[lane] > 0 and not busy and not scanning)
    end
end

local function draw_filters(active, count)
    local current = filters[tab]
    for _, column in ipairs({"heading_place", "heading_effect", "heading_cost"}) do
        local fields = fields_for(column)
        local filtered = false
        for _, field in ipairs(fields or {}) do filtered = filtered or current[field[1]] ~= nil end
        local title = column == "heading_place" and tr("Поселение и постройка")
            or column == "heading_cost" and tr("Цена и срок")
            or (tab == "gold" or tab == "conversion") and tr("Прибавка и окупаемость") or tab == "books" and tr("Производство за ход")
            or tab=="other" and tr("Тип и уровень")
            or tab == "spread" and tr("Доступные регионы") or tr("Доступные цели")
        visible(column, active)
        button(column, title .. (filtered and " ·" or ""), fields ~= nil and not busy, filter_column == column or filtered)
    end
    local fields = active and fields_for(filter_column)
    visible("spread_mode", not not fields and (tab=="spread" or tab=="remove"))
    button("spread_mode", tab=="remove" and tr("Режим: Снос") or tr("Режим: Улучшение"), not busy and not scanning, tab=="remove")
    control("spread_mode"):SetTooltipText(tr("Переключить улучшения и снос построек распространения. Выбранные работы сохраняются в общей очереди."),true)
    for i = 1, 3 do
        local field = fields and fields[i]
        visible("filter_label_" .. i, not not field)
        if field then write("filter_label_" .. i, tr(field[2])) end
        for j = 1, 5 do
            local option = field and field[3][j-1]
            local id = "filter_option_" .. i .. "_" .. j
            local show = field and (j == 1 or option ~= nil)
            visible(id, not not show)
            if show then
                local value
                if option then value = option[1] end
                button(id, option and tr(option[2]) or tr("Любой"), not busy, current[field[1]] == value)
            end
        end
    end
    visible("filter_done", not not fields)
    button("filter_done", tr("Показать (") .. count .. ")", not busy)
    visible("filter_reset", active and next(current) ~= nil)
    button("filter_reset", tr("Сбросить фильтры"), not busy)
end

local function draw_missing_cults()
    local last=math.max(1,math.ceil(#missing_sites/per_page))
    missing_page=math.min(missing_page,last)
    for _,id in ipairs({"heading","previous","next","page","all"}) do visible("preset_missing_"..id,show_preset) end
    write("preset_missing_heading",tr("Нет дохода / гримуаров · ")..#missing_sites)
    visible("preset_missing_empty",show_preset and #missing_sites==0)
    write("preset_missing_empty",scanning and tr("Обновляю список культов…") or tr("У всех культов есть доход и гримуары\nили уже идёт их строительство."))
    for i=1,per_page do
        local entry=missing_sites[(missing_page-1)*per_page+i]
        for _,id in ipairs({"bg","place","province","status","pick"}) do
            visible("preset_missing_"..id..i,show_preset and entry~=nil)
        end
        local selected=entry and preset_selected(entry.region)
        visible("preset_missing_selection"..i,show_preset and not not selected)
        if entry then
            write("preset_missing_place"..i,entry.site.name)
            control("preset_missing_place"..i):SetTooltipText(entry.site.name,true)
            write("preset_missing_province"..i,entry.site.province or "")
            write("preset_missing_status"..i,entry.missing_gold and entry.missing_books and tr("Нет дохода и гримуаров")
                or entry.missing_gold and tr("Нет дохода") or tr("Нет гримуаров"))
            control("preset_missing_province"..i):SetTooltipText(entry.site.province or "",true)
            button("preset_missing_pick"..i,selected and tr("Убрать") or tr("Выбрать"),not busy and not scanning,selected)
        end
    end
    write("preset_missing_page",missing_page.." / "..last)
    button("preset_missing_previous",tr("Назад"),missing_page>1 and not scanning and not busy)
    button("preset_missing_next",tr("Далее"),missing_page<last and not scanning and not busy)
    button("preset_missing_all",preset_page_selected() and tr("Снять страницу") or tr("Выбрать страницу"),
        #preset_page_entries()>0 and not scanning and not busy)
end

function render()
    if not panel or not panel:Visible() then return end
    local gold, supplies = balances()
    write("title", tr("Управление культами"))
    write("faction", tr("Обманщики"))
    write("balance", gold .. tr(" золота     ·     ") .. supplies .. tr(" ресурсов культа"))
    button("close", "×", true)
    for _, key in ipairs(tabs) do
        button(key, tr(tab_names[key]), not busy, not show_preset and (key==tab or key=="spread" and tab=="remove"))
    end
    button("preset", tr("Пресет построек"), not busy, show_preset)
    local active = not show_preset
    visible("change_type", active and tab ~= "remove")
    button("change_type", change_type and tr("Смена типа: ВКЛ") or tr("Смена типа: ВЫКЛ"), not busy and not scanning, change_type)
    visible("sort_direction", active and tab == "remove")
    local descending = (tab == "spread") ~= not not reverse_sort[tab]
    button("sort_direction", descending and tr("По убыванию") or tr("По возрастанию"), not busy and not scanning, reverse_sort[tab])
    for _, id in ipairs({"sort", "header"}) do
        visible(id, active)
    end
    local listing = active and not filter_column
    local single_table=tab=="remove" or tab=="other"
    for _, id in ipairs({"previous", "next", "all", "page"}) do visible(id, listing and single_table) end
    visible("other_sort",listing and tab=="other")
    button("other_sort",reverse_sort.other and tr("Сначала дороже") or tr("Сначала дешевле"),not busy and not scanning,reverse_sort.other)
    local current = rows[tab]
    local count = #current + (lane_groups[tab] and #(rows[lane_groups[tab][2]] or {}) or 0)
    draw_filters(active, count)
    local status = scanning and tr("Обновляю список работ…") or (count == 0 and
        (next(filters[tab]) and tr("Нет работ по выбранным фильтрам.")
            or tab == "gold" and not change_type and tr("Нет доступных работ. Строящиеся и сносимые ячейки заняты.") or tr("Подходящих работ нет."))
        or next(filters[tab]) and ((tab == "books" and tr("Вариантов в списках: ") or tr("Работ по фильтрам: ")) .. count)
        or change_type and tab~="remove" and tr("Смена типа: выбери перестройки, затем проверь общую очередь")
        or lane_groups[tab] and tr("Слева только Симбионт · справа только Паразит · улучшения своей ветки")
        or reverse_sort[tab] and ({gold=tr("Сначала дольше окупится"), conversion=tr("Выгодные замены симбиоза паразитизмом · сначала дольше окупится"),
            spread=tr("Сначала с постройкой, затем по возрастанию числа доступных регионов"), other=tr("Дипломатические и военные улучшения · сначала дороже"), remove=tr("Постройки распространения без соседних целей · обратный порядок")})[tab]
        or tr(criteria[tab]))
    if tab=="spread" or tab=="remove" then
        status=(tab=="remove" and tr("Режим: Снос") or tr("Режим: Улучшение")).." · "..status
    end
    write("sort",status)
    local last_page = math.max(1, math.ceil(#current / per_page))
    page = math.min(page, last_page)
    page_jobs = {}
    for i = 1, per_page do
        local job = listing and single_table and current[(page - 1) * per_page + i]
        local selected = job and is_selected(job)
        for _, id in ipairs({"row_bg", "place", "building", "effect", "price", "pick"}) do visible(id .. i, not not job) end
        visible("row_mark" .. i, not not selected)
        visible("row_selection" .. i, not not selected)
        if job then
            page_jobs[i] = job
            write("place" .. i, job.site.name)
            write("building" .. i, (job.changing_type and conversion_name(job)
                or (job.kind == "remove" and tr("Снести · ") or "") .. building_name(job.level))
                .. (job.site.province and ("\n" .. job.site.province) or ""))
            control("building" .. i):SetTooltipText(job.changing_type
                and (building_name(job.current) .. " > " .. building_name(job.level)) or building_name(job.level), true)
            write("effect" .. i, effect(job))
            local cost = job.kind == "remove" and tr("Снос") or string.format(tr("%d зол.\n%d рес.\n%d х."), job.gold, job.supplies, job.turns)
            write("price" .. i, cost)
            button("pick" .. i, selected and tr("Убрать") or tr("Выбрать"), not busy and not scanning, selected)
        end
    end
    write("page", page .. " / " .. last_page)
    button("previous", tr("Назад"), page > 1 and not busy)
    button("next", tr("Далее"), page < last_page and not busy)
    button("all", page_selected() and tr("Снять на странице") or tr("Выбрать страницу"), #page_jobs > 0 and not busy and not scanning)
    draw_books(listing and lane_groups[tab]~=nil)
    write("disclosure", active and ((tab == "gold" or tab == "conversion") and tr("Окупаемость приблизительная. Она рассчитана по приросту дохода от одной работы.") or tr("Цены, срок и наличие ресурсов проверяются при отправке работ.")) or tr("Пресет достраивает отсутствующие категории. Готовые и строящиеся здания пропускаются."))

    local choosing = show_preset and picker_slot ~= nil
    visible("preset_heading", show_preset)
    for _,id in ipairs({"mode_label","mode","preset_save","preset_offer"}) do
        visible(id,show_preset and not choosing)
    end
    draw_missing_cults()
    write("preset_heading", tr("Пресет построек"))
    local chosen=0
    for region in pairs(preset_jobs) do if preset_selected(region) then chosen=chosen+1 end end
    write("preset_offer",tr("Культов в списке: ")..#missing_sites..tr("\nВыбрано культов: ")..chosen..tr("\nВыбери работы и проверь очередь."))
    for i = 1, catalog.preset_slots do
        visible("preset_label" .. i, show_preset and not choosing)
        visible("preset_slot" .. i, show_preset)
        local level = catalog.preset_builds[draft.levels[i]]
        if show_preset then
            local name = level and building_name(draft.levels[i]) or tr("Пусто")
            write("preset_label" .. i, tr("Ячейка ")..i.."\n"..(level and tr(level.label):gsub(" · ","\n") or tr("Пусто")))
            button("preset_slot" .. i, nil, not busy, picker_slot == i)
            local slot = control("preset_slot" .. i)
            if slot then
                slot:SetImagePath(level and level.icon or empty_slot_icon, building_image_index, true)
                local position=({tr("слева сверху"),tr("справа сверху"),tr("слева снизу"),tr("справа снизу")})[i]
                slot:SetTooltipText(tr("Ячейка ")..i.." · "..position.."\n"..(level and name or tr("Выбрать постройку")), true)
            end
        end
    end
    for _, id in ipairs({"picker_bg", "picker_hint", "picker_clear", "picker_cancel"}) do visible(id, choosing) end
    write("picker_hint", choosing and (tr("Выбери постройку для ячейки ") .. picker_slot) or "")
    button("picker_clear", tr("Оставить пустой"), not busy)
    button("picker_cancel", tr("Отмена"), not busy)
    for i, key in ipairs(catalog.preset_options) do
        visible("preset_option" .. i, choosing)
        if choosing then
            button("preset_option" .. i, nil, not busy, draft.levels[picker_slot] == key)
            local option = control("preset_option" .. i)
            if option then
                option:SetImagePath(catalog.preset_builds[key].icon, building_image_index, true)
                option:SetTooltipText(building_name(key), true)
            end
        end
    end
    write("mode_label", tr("При основании"))
    button("mode", tr(mode_name[draft.mode]), not busy)
    button("preset_save", tr("Сохранить пресет"), not busy)

    local queue = reviewing and reviewing.jobs or selections
    local cost_gold, cost_supplies = management.total(queue)
    local display = #queue > 0 and queue or recent
    local names = {}
    local demolition = false
    local last_queue_page = math.max(1, math.ceil(#display / per_page))
    queue_page = math.min(queue_page, last_queue_page)
    for i, job in ipairs(display) do
        if job.kind == "remove" then demolition = true end
        if i > (queue_page - 1) * per_page and i <= queue_page * per_page then
            names[#names + 1] = short_place(job) .. "\n" .. (job.changing_type and conversion_name(job) or building_name(job.level))
        end
    end
    local shortage = allowance(cost_gold, cost_supplies)
    write("queue_title", busy and tr("Работы отправляются") or reviewing and tr("Подтверждение работ")
        or (#queue == 0 and #recent > 0 and tr("Последние принятые работы") or tr("К постановке в очередь")))
    write("queue_items", #names > 0 and table.concat(names, "\n") or (count == 0 and active and not scanning and tr("Подходящих работ на вкладке нет.") or tr("Выбери работы слева.")))
    write("queue_page", #display > 0 and (tr("Работ ") .. #display .. " · " .. queue_page .. " / " .. last_queue_page) or "")
    button("queue_previous", nil, queue_page > 1)
    button("queue_next", nil, queue_page < last_queue_page)
    write("total", tr("Всего   ") .. cost_gold .. tr(" зол. · ") .. cost_supplies .. tr(" рес."))
    write("feedback", feedback ~= "" and feedback or shortage or "")
    button("clear", tr("Очистить"), #queue > 0 and not busy)
    local ready = #queue > 0 and (not reviewing or not shortage) and not busy and not scanning and player_turn()
    button("review", reviewing and (demolition and tr("Подтвердить работы и снос") or tr("Поставить в очередь")) or tr("Проверить очередь"), ready)
end

function refresh()
    if not panel or not panel:Visible() then return end
    scan_id = scan_id + 1
    local token = scan_id
    scanning = true
    render()
    local managers = player():foreign_slot_managers()
    local count, index = managers:num_items(), 0
    local jobs, sites = {}, {}
    local function scan()
        if token ~= scan_id then return end
        if not panel:Visible() then scanning = false; return end
        local ok, message = pcall(function()
            for i = index, math.min(index + 2, count - 1) do
                local manager = managers:item_at(i)
                local region = manager:region()
                native.scan_manager(manager, catalog.builds, jobs)
                sites[region:name()] = site_of(region, manager)
            end
        end)
        if not ok then
            scanning = false
            feedback = tr("Не удалось прочитать культы. Подробности в журнале игры.")
            log(message)
            render()
            return
        end
        index = index + 3
        if index < count then cm:real_callback(scan, 25); return end
        scan_jobs, scan_sites = jobs, sites
        missing_sites=management.missing_economy(sites)
        inventory_ready=true
        update_opener()
        apply_filters()
        scanning = false
        log("scan|cults=" .. count .. "|jobs=" .. #jobs)
        local function new_count(list)
            local total=0
            for _,job in ipairs(list) do if job.new_spread then total=total+1 end end
            return total
        end
        log("spread_rows|sym="..#rows.spread.."|sym_new="..new_count(rows.spread)
            .."|para="..#rows.spread_parasitic.."|para_new="..new_count(rows.spread_parasitic))
        render()
    end
    cm:real_callback(scan, 25)
end

local function save_inbox()
    cm:set_saved_value(inbox_key, pending)
    update_opener()
end

local function prune_inbox()
    local changed = false
    for key in pairs(pending) do
        local region = cm:get_region(key)
        if region:is_null_interface() or region:foreign_slot_manager_for_faction(catalog.faction):is_null_interface() then
            pending[key], changed = nil, true
        end
    end
    if changed then save_inbox() end
end

local function queue_valid(job)
    if not player_turn() then return false end
    if job.kind == "remove" then
        local region = cm:get_region(job.region)
        if region:is_null_interface() then return false end
        return target_count(region) == 0
    end
    local target = catalog.builds[job.level]
    if target and target.group == "spread" and not job.changing_type then
        local region = cm:get_region(job.region)
        if not region or region:is_null_interface() or target_count(region) == 0 then return false end
        if native.spread_state then
            local manager=region:foreign_slot_manager_for_faction(catalog.faction)
            if manager:is_null_interface() then return false end
            local _,pending=native.spread_state(manager,catalog.builds)
            if pending then return false end
        end
        return true
    end
    return true
end

local function execute(queue, origin)
    if busy or not player_turn() or #queue == 0 then return false end
    local gold, supplies = management.total(queue)
    local shortage = allowance(gold, supplies)
    if shortage then feedback = shortage; render(); return false end
    busy = true
    local index, completed = 1, 0
    local function finish(reason)
        busy = false
        if completed > 0 then
            recent = {}
            local accepted = {}
            for i = 1, completed do
                recent[i] = queue[i]
                accepted[queue[i].slot] = true
            end
            for i = #scan_jobs, 1, -1 do
                if accepted[scan_jobs[i].slot] then table.remove(scan_jobs, i) end
            end
            apply_filters()
        end
        reset_selection()
        feedback = completed .. tr(" из ") .. #queue .. tr(" работ приняты игрой.") .. (reason and ("\n" .. reason) or "")
        if origin and completed > 0 then
            local remaining = {}
            for i = completed + 1, #queue do remaining[#remaining + 1] = queue[i].level end
            pending[origin] = #remaining > 0 and remaining or nil
            save_inbox()
        elseif completed>0 then
            local touched={}
            for i=1,completed do
                local job=queue[i]
                if job.preset_region and pending[job.preset_region] then touched[job.preset_region]={} end
            end
            for i=completed+1,#queue do
                local job=queue[i]
                if touched[job.preset_region] then
                    local remaining=touched[job.preset_region]
                    remaining[#remaining+1]=job.level
                end
            end
            for region,remaining in pairs(touched) do pending[region]=#remaining>0 and remaining or nil end
            if next(touched) then save_inbox() end
        end
        refresh()
        if not panel or not panel:Visible() then log(feedback) end
        if not reason and drain_presets then cm:real_callback(drain_presets, 200) end
    end
    local function advance()
        local job = queue[index]
        if not job then finish(); return end
        if not queue_valid(job) then finish(tr("Условия изменились. Проверь оставшиеся работы.")); return end
        local call_ok, issued, detail = pcall(native.issue, job)
        if not call_ok or not issued then
            log("issue failed|" .. tostring(detail or issued))
            finish(tr("Игра отклонила работу в поселении ") .. settlement_name(job.region) .. ".")
            return
        end
        local attempts = 0
        local function verify()
            attempts = attempts + 1
            local checked, queued = pcall(native.queued, job)
            if checked and queued then
                completed, index = completed + 1, index + 1
                log("queued|" .. job.region .. "|" .. job.level .. "|" .. job.kind .. "|slot=" .. tostring(job.slot)
                    .. "|targets_at_scan=" .. tostring(job.site and job.site.targets))
                advance()
            elseif attempts < 8 then
                cm:real_callback(verify, 125)
            else
                if not checked then log(queued) end
                finish(tr("Очередь поселения ") .. settlement_name(job.region) .. tr(" не подтвердилась."))
            end
        end
        cm:real_callback(verify, 125)
    end
    render()
    advance()
    return true
end

function prepare_preset(region, manual)
    local levels = {}
    local positions=management.preset_positions(manual and draft.levels or preset.levels,catalog.preset_builds)
    local offered = manual and draft.levels or type(pending[region]) == "table" and pending[region] or preset.levels
    local present={}
    if manual then
        local location=cm:get_region(region)
        if not location or location:is_null_interface() then return nil,tr("Культ больше недоступен.") end
        local manager=location:foreign_slot_manager_for_faction(catalog.faction)
        if manager:is_null_interface() then return nil,tr("Культ больше недоступен.") end
        local site=site_of(location,manager)
        if not site then return nil,tr("Культ больше недоступен.") end
        present=site.groups
        for _,job in ipairs(selections) do
            if job.region==region and job.kind~="remove" then
                local group=catalog.preset_group(job.level)
                if group then present[group]=true end
            end
        end
    end
    local configured=false
    for _,value in ipairs(offered) do
        if value~="" then
            configured=true
            local building=catalog.preset_builds[value]
            if not building then return nil,tr("Неизвестная постройка пресета.") end
            if not present[building.group] then levels[#levels+1]=value end
        end
    end
    if manual and configured and #levels==0 then return nil,tr("Все категории пресета уже построены, строятся или выбраны.") end
    if #levels == 0 then return nil, tr("В пресете нет построек.") end
    local ok, jobs = pcall(native.scan, player(), catalog.preset_builds, region)
    if not ok then log(jobs); return nil, tr("Не удалось прочитать культ.") end
    if manual then
        local available={}
        for _,job in ipairs(jobs) do if not selected_slots[job.slot] then available[#available+1]=job end end
        jobs=available
    end
    local plan = management.preset(jobs, catalog.preset_builds, region, levels, positions)
    if not plan then return nil, tr("Ячейки пресета заняты или постройки в них недоступны.") end
    if not manual then
        local gold, supplies = management.total(plan)
        local shortage = allowance(gold, supplies)
        if shortage then return nil, shortage end
    end
    return plan
end

local function choose_preset(entry,enabled)
    if not enabled then
        for _,job in ipairs(preset_jobs[entry.region] or {}) do if is_selected(job) then choose(job,false) end end
        preset_jobs[entry.region]=nil
        return true
    end
    local plan,reason=prepare_preset(entry.region,true)
    if not plan then return false,reason end
    for _,job in ipairs(plan) do job.preset_region=entry.region;choose(job,true) end
    preset_jobs[entry.region]=plan
    return true
end

function drain_presets()
    if busy or #selections > 0 or not player_turn() or preset.mode ~= "auto" then return end
    prune_inbox()
    for _, key in ipairs(offers()) do
        local plan = prepare_preset(key)
        if plan then execute(plan, key); return end
    end
end

local function save_preset()
    local groups = {}
    for _, key in ipairs(draft.levels) do
        if key ~= "" then
            local group = catalog.preset_builds[key].group
            if groups[group] then feedback = tr("Выбери только одну постройку из каждой категории."); return end
            groups[group] = true
        end
    end
    if next(groups) == nil and draft.mode ~= "off" then feedback = tr("Выбери постройки для пресета."); return end
    preset = {mode=draft.mode, levels={unpack(draft.levels)}}
    cm:set_saved_value(saved_key, preset)
    feedback = tr("Пресет сохранён.")
    if preset.mode == "auto" then cm:real_callback(drain_presets, 200) end
end

local function open_management()
    if not panel then
        panel = core:get_or_create_component("changeling_cult_management", layout_root .. "panel.twui.xml")
        if not panel then log("could not create panel"); return end
        local root=core:get_ui_root()
        local root_x,root_y=root:Position()
        local root_w,root_h=root:Dimensions()
        local width,height=panel:Dimensions()
        local x=root_x+math.max(0,math.floor((root_w-width)/2))
        local y=root_y+math.max(0,math.floor((root_h-height)/2))
        panel:SetDockingPoint(0)
        panel:SetMoveable(true)
        panel:SetInteractive(true)
        panel:MoveTo(x, y)
    end
    panel:SetVisible(true)
    refresh()
end

local position_probe = 0
local function log_panel_position(stage)
    if not panel or not panel:Visible() then return end
    local x,y=panel:Position()
    local dx,dy=panel:GetDockOffset()
    log("panel_position|"..stage.."|"..x..","..y.."|dock="..panel:DockingPoint().."|offset="..dx..","..dy)
end

local function review_selection()
    local jobs, skipped = {}, {}
    for _, job in ipairs(selections) do
        local current = queue_valid(job)
        local ok, valid, reason = pcall(native.validate, job)
        if current and ok and valid then
            jobs[#jobs + 1] = job
        else
            skipped[#skipped + 1] = settlement_name(job.region)
            log("review skipped|" .. job.region .. "|" .. tostring(reason or valid))
        end
    end
    queue_page = 1
    if #jobs > 0 then reviewing = {jobs=jobs} end
    if #skipped > 0 then feedback = tr("Условия изменились. Пропущено работ · ") .. #skipped .. "\n" .. table.concat(skipped, ", ", 1, math.min(3, #skipped)) end
end

local function click(id)
    if id == "cmgr_open" then
        if not opener:Visible() then return end
        if panel and panel:Visible() then picker_slot, filter_column = nil, nil; panel:SetVisible(false) else open_management() end
        return
    end
    if not panel or not panel:Visible() then return end
    local action = id:sub(6)
    local page_action = action == "books_lane_all" or action == "supplies_lane_all" or action == "preset_missing_all"
    if page_action then page_ui_probe("before_selection") end
    if action == "close" then picker_slot, filter_column = nil, nil; panel:SetVisible(false); return end
    if busy then return end
    feedback = ""
    if tab_names[action] then
        tab, page, show_preset, picker_slot, filter_column = action=="spread" and spread_mode or action, 1, false, nil, nil
        apply_filters()
    elseif action=="spread_mode" and not show_preset and filter_column
        and (tab=="spread" or tab=="remove") and not scanning then
        spread_mode=tab=="remove" and "spread" or "remove"
        tab,page=spread_mode,1
        apply_filters()
    elseif action == "change_type" and not show_preset and tab ~= "remove" and not scanning then
        change_type = not change_type
        filter_column = nil
        apply_filters()
    elseif action == "preset" then
        show_preset, picker_slot, filter_column = not show_preset, nil, nil
    elseif show_preset and not scanning and action == "preset_missing_previous" then
        missing_page=math.max(1,missing_page-1)
    elseif show_preset and not scanning and action == "preset_missing_next" then
        missing_page=missing_page+1
    elseif show_preset and not scanning and missing_actions[action] then
        local entry=missing_sites[(missing_page-1)*per_page+missing_actions[action]]
        if entry then
            local ok,reason=choose_preset(entry,not preset_selected(entry.region))
            if not ok then feedback=entry.site.name.."\n"..reason end
        end
    elseif show_preset and not scanning and action=="preset_missing_all" then
        local enabled,skipped=not preset_page_selected(),0
        for _,entry in ipairs(preset_page_entries()) do
            if not enabled or not preset_selected(entry.region) then
                local ok=choose_preset(entry,enabled)
                if not ok then skipped=skipped+1 end
            end
        end
        if skipped>0 then feedback=tr("Не выбрано культов: ")..skipped..tr(". Проверь доступность построек пресета.") end
    elseif tab ~= "remove" and not show_preset and lane_actions[action] and not scanning then
        local instruction = lane_actions[action]
        local lane, command = instruction.lane, instruction.command
        if book_pages[lane] then
            if command == "heading" then reverse_sort[tab..lane] = not reverse_sort[tab..lane]; apply_filters(lane)
            elseif command == "previous" then book_pages[lane] = math.max(1, book_pages[lane] - 1)
            elseif command == "next" then book_pages[lane] = book_pages[lane] + 1
            elseif command == "all" then choose_page(book_page_jobs[lane])
            elseif command == "pick" then
                local index = instruction.index
                local job = index and book_page_jobs[lane][index]
                if job then choose(job, not is_selected(job)) end
            end
        end
    elseif action == "sort_direction" and not show_preset and not scanning then
        reverse_sort[tab], page = not reverse_sort[tab], 1
        apply_filters()
    elseif action=="other_sort" and not show_preset and tab=="other" and not scanning then
        reverse_sort.other,page=not reverse_sort.other,1
        apply_filters()
    elseif not show_preset and fields_for(action) then
        filter_column = filter_column ~= action and action or nil
    elseif action == "filter_done" then
        filter_column = nil
    elseif action == "filter_reset" and not show_preset then
        filters[tab], page = {}, 1
        apply_filters()
    elseif filter_column and action:match("^filter_option_") then
        local row, choice = action:match("^filter_option_(%d)_(%d)$")
        local field = fields_for(filter_column)[tonumber(row)]
        local option = field and field[3][tonumber(choice)-1]
        if field and (choice == "1" or option) then
            local value
            if option then value = option[1] end
            filters[tab][field[1]], page = value, 1
            apply_filters()
        end
    elseif show_preset and picker_slot and action == "picker_clear" then
        draft.levels[picker_slot], picker_slot = "", nil
    elseif action == "picker_cancel" then
        picker_slot = nil
    elseif action == "previous" then
        page = math.max(1, page - 1)
    elseif action == "next" then
        page = page + 1
    elseif action == "queue_previous" then
        queue_page = math.max(1, queue_page - 1)
    elseif action == "queue_next" then
        queue_page = queue_page + 1
    elseif action == "all" and not scanning then
        choose_page(page_jobs)
    elseif action == "clear" then
        reset_selection()
        if preset.mode == "auto" then cm:real_callback(drain_presets, 200) end
    elseif action == "mode" then
        for index, mode in ipairs(modes) do
            if mode == draft.mode then draft.mode = modes[index % #modes + 1]; break end
        end
    elseif action == "preset_save" then
        save_preset()
    elseif action == "review" and not scanning and player_turn() then
        if reviewing then execute(reviewing.jobs, reviewing.origin); return end
        if #selections > 0 then review_selection() end
    else
        local row = tonumber(action:match("^pick(%d)$"))
        local job = row and page_jobs[row]
        if job and not scanning then choose(job, not is_selected(job)) end
        if show_preset then
            local slot = tonumber(action:match("^preset_slot(%d+)$"))
            local option = tonumber(action:match("^preset_option(%d+)$"))
            local level = catalog.preset_options[option]
            if slot and draft.levels[slot] ~= nil then
                picker_slot = picker_slot ~= slot and slot or nil
            elseif picker_slot and level then
                draft.levels[picker_slot], picker_slot = level, nil
            end
        end
    end
    if page_action then page_ui_probe("after_selection") end
    render()
    if page_action then page_ui_probe("after_render") end
end

cm:add_first_tick_callback(function()
    if cm:get_local_faction_name(true) ~= catalog.faction or cm:is_multiplayer() then return end
    local saved = cm:get_saved_value(saved_key)
    if type(saved) == "table" and mode_name[saved.mode] and type(saved.levels) == "table" then
        preset.mode = saved.mode
        for i = 1, catalog.preset_slots do
            local key = saved.levels[i]
            if type(key) == "string" and catalog.preset_builds[key] then preset.levels[i] = key end
        end
    end
    draft = {mode=preset.mode, levels={unpack(preset.levels)}}
    local stored_inbox = cm:get_saved_value(inbox_key)
    if type(stored_inbox) == "table" then pending = stored_inbox end
    opener = core:get_or_create_component("cmgr_open", layout_root .. "open.twui.xml")
    if not opener then log("could not create launcher button"); return end
    opener:PropagatePriority(80)
    opener:SetInteractive(true)
    update_opener()
    place_opener()
    cm:repeat_real_callback(place_opener, 100, "changeling_cult_management_launcher")
    core:add_listener("changeling_cult_management_click", "ComponentLClickUp", function(ctx)
        return ctx.string:sub(1, 5) == "cmgr_"
    end, function(ctx)
        local ok, error = pcall(click, ctx.string)
        if not ok then log(error) end
    end, true)
    core:add_listener("changeling_cult_management_moved", "ComponentMoved", function(ctx)
        return ctx.string == "changeling_cult_management"
    end, function()
        position_probe = position_probe + 1
        local probe = position_probe
        log_panel_position("moved")
        cm:real_callback(function()
            if position_probe == probe then log_panel_position("after_150ms") end
        end, 150)
    end, true)
    core:add_listener("changeling_cult_management_found", "ForeignSlotManagerCreatedEvent", function(ctx)
        return ctx:requesting_faction():name() == catalog.faction and not ctx:is_allied()
    end, function(ctx)
        -- Expansion can create cults after the turn-start scan has finished.
        -- Refresh independently of whether a construction preset is configured.
        if panel and panel:Visible() then
            cm:real_callback(function() if not busy then refresh() end end, 150)
        end
        if table.concat(preset.levels) == "" then return end
        pending[ctx:region():name()] = true
        save_inbox()
        if preset.mode == "auto" then cm:real_callback(drain_presets, 250) end
    end, true)
    core:add_listener("changeling_cult_management_turn", "FactionTurnStart", function(ctx)
        return ctx:faction():name() == catalog.faction
    end, function()
        reset_selection()
        prune_inbox()
        refresh()
        if preset.mode == "auto" then cm:real_callback(drain_presets, 500) end
    end, true)
    core:add_listener("changeling_cult_management_lost", "ForeignSlotManagerRemovedEvent", function(ctx)
        return ctx:owner():name() == catalog.faction
    end, function()
        cm:real_callback(function()
            prune_inbox()
            if not busy then refresh() end
        end, 150)
    end, true)
    log("ready|test.30")
end)
