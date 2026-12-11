local undercity = require("skaven_undercity_common")
local faction_key
local expansion_bonus = "under_empire_adjacent_region_expansion_chance"
local prefix = "skaven_undercity_tracker_"
local published_regions = {}
local published_provinces = {}
local published_missing = {}
local refresh_queued = false
local map_mode, mode_button = "present", nil
local revision = 0
local missing_count = 0
local mode_next = {present="missing", missing="present"}
local mode_names = {present="ВКЛ · есть города", missing="ВЫКЛ · нет городов"}

local function update_mode()
    common.set_context_value(prefix .. "map_mode", map_mode)
    if not undercity.ui_valid(mode_button) then return end
    mode_button:SetState("active")
    mode_button:SetTooltipText("На карте: " .. mode_names[map_mode] .. ".\nНажми: " .. mode_names[mode_next[map_mode]] .. ".", true)
    for _, key in ipairs({"present", "missing"}) do
        local glyph = undercity.find_ui(mode_button, "glyph_" .. key)
        if glyph then glyph:SetVisible(key == map_mode) end
    end
end

local ui_failure=false
local function place_mode_button_native()
    local root = core:get_ui_root()
    if not undercity.ui_valid(root) then return false,"invalid_root" end
    if not undercity.ui_valid(mode_button) then
        mode_button=undercity.find_ui(root,prefix.."map_mode")
        if not mode_button then
            local ok,value=pcall(core.get_or_create_component,core,prefix.."map_mode","ui/campaign ui/skaven_undercity_tracker/map_mode.twui.xml")
            if ok and undercity.ui_valid(value) then mode_button=value end
        end
        if not mode_button then return false,"invalid_mode_button" end
        mode_button:PropagatePriority(80);mode_button:SetInteractive(true);update_mode()
    end
    local provinces = undercity.find_ui(root, "tab_regions")
    if not (provinces and provinces:Visible() and provinces:CurrentState():match("^selected")) then
        mode_button:SetVisible(false)
        return true
    end
    local dropdown = undercity.find_ui(root, "dropdown_regions")
    local header = dropdown and dropdown:Visible() and undercity.find_ui(dropdown, "panel", "panel_clip", "header")
    if not (header and header:Visible()) then mode_button:SetVisible(false); return true end
    local manager = undercity.find_ui(root, "umgr_open")
    local manager_width = 0
    if manager then manager_width = manager:Dimensions() end
    local width, height = mode_button:Dimensions()
    local x, y = header:Position()
    local header_width, header_height = header:Dimensions()
    mode_button:MoveTo(x + header_width - manager_width - width - 16, math.floor(y + (header_height - height) / 2))
    mode_button:SetVisible(true)
    return true
end
local function place_mode_button()
    local ok,placed,reason=pcall(place_mode_button_native)
    if not ok or not placed then
        if not ui_failure and out then out("SKAVEN_UNDERCITY_TRACKER|ui_unavailable|"..tostring(ok and reason or placed)) end
        ui_failure=true
    else ui_failure=false end
end

local function settlement_name(region)
    local key = region:name()
    local loc_key = "regions_onscreen_" .. key
    local name = common.get_localised_string(loc_key)
    if not name or name == "" or name == loc_key or name == key then
        return "Соседнее поселение"
    end
    return name
end

local function expansion_targets(region)
    local targets = {}
    for _, neighbor in ipairs(undercity.targets(region, faction_key)) do
        targets[#targets + 1] = {key = neighbor:name(), name = settlement_name(neighbor)}
    end
    return targets
end

local function publish(scope, previous, current)
    local context_prefix = prefix .. scope
    local changed = false
    for key, item in pairs(current) do
        local old = previous[key]
        if not old or old.tooltip ~= item.tooltip then
            common.set_context_value(context_prefix .. "tooltip_" .. key, item.tooltip)
            changed = true
        end
        if not old or old.count ~= item.count then
            common.set_context_value(context_prefix .. "count_" .. key, item.count)
            changed = true
        end
    end
    for key in pairs(previous) do
        if not current[key] then
            common.set_context_value(context_prefix .. "tooltip_" .. key, "")
            common.set_context_value(context_prefix .. "count_" .. key, "")
            changed = true
        end
    end
    return changed
end

local function chance_text(value)
    return type(value) == "number" and tostring(value) .. "%" or "нет данных"
end

local function bonus(method, object, key)
    local ok, value = pcall(method, cm, object, key)
    if ok and type(value) == "number" then return value end
end

local function add_to_province(provinces, region, targets, chance, global)
    local key = region:province_name()
    local province = provinces[key]
    if not province then
        province = {targets = {}, cults = {}}
        provinces[key] = province
    end
    for _, target in ipairs(targets) do
        province.targets[target.key] = target.name
    end
    province.cults[#province.cults + 1] = settlement_name(region) .. " (местный " .. chance_text(chance) .. ", общий " .. chance_text(global) .. ")"
end

local function publish_missing(cult_regions)
    local current = {}
    local changed = false
    missing_count = 0
    local regions = cm:model():world():region_manager():region_list()
    for i = 0, regions:num_items() - 1 do
        local region = regions:item_at(i)
        local key = region:name()
        local missing = not cult_regions[key]
        current[key] = not not missing
        if missing then missing_count = missing_count + 1 end
        if published_missing[key] ~= current[key] then
            common.set_context_value(prefix .. "missing_" .. key, missing and "1" or "")
            common.set_context_value(prefix .. "present_" .. key, missing and "" or "1")
            changed = true
        end
    end
    for key in pairs(published_missing) do
        if current[key] == nil then
            common.set_context_value(prefix .. "missing_" .. key, "")
            changed = true
        end
    end
    published_missing = current
    return changed
end

local function province_badges(provinces)
    local badges = {}
    for key, province in pairs(provinces) do
        local names = {}
        for _, name in pairs(province.targets) do names[#names + 1] = name end
        table.sort(names)
        table.sort(province.cults)
        local count = tostring(#names)
        badges[key] = {
            count = count,
            tooltip = "Уникальных целей распространения из этой провинции: " .. count
                .. "\n• " .. table.concat(names, "\n• ")
                .. "\n\nШансы городов-источников:"
                .. "\n• " .. table.concat(province.cults, "\n• "),
        }
    end
    return badges
end

local function refresh()
    local faction = undercity.player()
    if not faction then return end
    faction_key = faction:name()
    local regions, provinces, cult_regions = {}, {}, {}
    local global = bonus(cm.get_factions_bonus_value, faction, "under_empire_adjacent_region_expansion_chance_global")
    local managers = faction:foreign_slot_managers()
    for index = 0, managers:num_items() - 1 do
        local manager = managers:item_at(index)
        if undercity.is_city(manager, faction_key) then
            local region = manager:region()
            local key = region:name()
            cult_regions[key] = true
            local targets = expansion_targets(region)
            local chance = bonus(cm.get_regions_bonus_value, region, expansion_bonus)
            local names = {}
            for _, target in ipairs(targets) do names[#names + 1] = target.name end
            local tooltip = "Доступно соседних целей: " .. tostring(#targets)
            if #names > 0 then tooltip = tooltip .. "\n• " .. table.concat(names, "\n• ") end
            tooltip = tooltip .. "\n\nМестный шанс: " .. chance_text(chance)
                .. "\nОбщефракционный шанс: " .. chance_text(global)
                .. "\nОбщий шанс проверяется после неудачи местного распространения."
                .. "\nНе более одного успешного естественного создания за ход; цели проверяются в штатном порядке, это не равные независимые броски."
            if #targets == 0 then tooltip = tooltip .. "\nПодходящих соседей сейчас нет." end
            regions[key] = {count = #targets > 0 and tostring(#targets) or "", tooltip = tooltip}
            if #targets > 0 then add_to_province(provinces, region, targets, chance, global) end
        end
    end
    local province_entries = province_badges(provinces)
    local city_changed = publish("", published_regions, regions)
    local province_changed = publish("province_", published_provinces, province_entries)
    published_regions, published_provinces = regions, province_entries
    local missing_changed = publish_missing(cult_regions)
    if city_changed or province_changed or missing_changed then
        -- Cross-context CCO callbacks listen to this keyed event after all data is ready.
        revision = revision + 1
        common.set_context_value(prefix .. "revision", tostring(revision))
        if out then out("SKAVEN_UNDERCITY_TRACKER|refresh|revision=" .. revision .. "|missing=" .. missing_count) end
    end
end

local function queue_refresh()
    if refresh_queued then return end
    refresh_queued = true
    cm:callback(function()
        refresh_queued = false
        refresh()
    end, 0.1)
end

cm:add_first_tick_callback(function()
    local faction = undercity.player()
    if not faction then common.set_context_value(prefix .. "enabled", ""); return end
    faction_key = faction:name()
    common.set_context_value(prefix .. "enabled", "1")
    local saved_mode = cm:get_saved_value(prefix .. "map_mode")
    if mode_next[saved_mode] then map_mode = saved_mode end
    common.set_context_value(prefix .. "revision", "0")
    mode_button = core:get_or_create_component(prefix .. "map_mode", "ui/campaign ui/skaven_undercity_tracker/map_mode.twui.xml")
    if mode_button then
        mode_button:PropagatePriority(80)
        mode_button:SetInteractive(true)
    end
    update_mode()
    place_mode_button()
    cm:repeat_real_callback(place_mode_button, 100, prefix .. "map_mode_position")
    core:add_listener(prefix .. "map_mode_click", "ComponentLClickUp", function(context)
        return context.string == prefix .. "map_mode"
    end, function()
        map_mode = mode_next[map_mode]
        cm:set_saved_value(prefix .. "map_mode", map_mode)
        update_mode()
        if out then out("SKAVEN_UNDERCITY_TRACKER|mode|" .. map_mode .. "|revision=" .. revision .. "|missing=" .. missing_count) end
    end, true)
    local function player_faction(context)
        return context:faction():name() == faction_key
    end
    local function player_building(context)
        return context:slot_manager():faction():name() == faction_key
    end
    local events = {
        FactionTurnStart = player_faction,
        FactionTurnEnd = player_faction,
        ForeignSlotBuildingCompleteEvent = player_building,
        ForeignSlotBuildingDismantledEvent = player_building,
        ForeignSlotManagerCreatedEvent = function(context) return context:requesting_faction():name() == faction_key end,
        ForeignSlotManagerRemovedEvent = function(context) return context:owner():name() == faction_key end,
        RegionFactionChangeEvent = function() return true end,
        PanelOpenedCampaign = function() return true end,
    }
    for event, predicate in pairs(events) do
        core:add_listener(prefix .. event, event, predicate, queue_refresh, true)
    end
    queue_refresh()
    if out then out("SKAVEN_UNDERCITY_TRACKER|ready|test.2|mode=" .. map_mode) end
end)
