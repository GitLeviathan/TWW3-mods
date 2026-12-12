-- Resolve on demand: localisation can be unavailable while campaign scripts load.
local function localised(key)
    if not common or type(common.get_localised_string) ~= "function" then return nil end
    local ok, value = pcall(common.get_localised_string, key)
    if ok and type(value) == "string" and value ~= "" and value ~= key then return value end
end

local function tr(ru, en)
    local fingerprints = {
        {"factions_screen_name_wh3_main_ksl_the_ice_court", "Ледяной Двор", "The Ice Court"},
        {"uied_component_texts_localised_string_tx_total_attitude_NewState_Text_5c0047", "Общий уровень отношения:", "Total attitude value:"},
    }
    for _, fingerprint in ipairs(fingerprints) do
        local value = localised(fingerprint[1])
        if value == fingerprint[2] then return ru end
        if value == fingerprint[3] then return en end
    end
    return en
end

local faction_key = "wh3_dlc24_tze_the_deceivers"
local cult_template = "wh3_dlc24_tze_cult_changeling"
local expansion_bonus = "the_changeling_cult_adjacent_region_expansion_chance"
local prefix = "changeling_cult_tracker_"
local published_regions = {}
local published_provinces = {}
local published_missing = {}
local refresh_queued = false
local map_mode, mode_button = "present", nil
local revision = 0
local missing_count = 0
local mode_next = {present="missing", missing="present"}
local function mode_name(mode)
    return mode == "present" and tr("ВКЛ · есть культы", "ON · cults present") or tr("ВЫКЛ · нет культов", "OFF · no cults")
end
local missing_tooltip

local function update_mode()
    common.set_context_value(prefix .. "map_mode", map_mode)
    if not mode_button then return end
    mode_button:SetState("active")
    mode_button:SetTooltipText(tr("На карте: ", "On the map: ") .. mode_name(map_mode) .. tr(".\nНажми: ", ".\nClick: ") .. mode_name(mode_next[map_mode]) .. ".", true)
    for _, key in ipairs({"present", "missing"}) do
        local glyph = find_uicomponent(mode_button, "glyph_" .. key)
        if glyph then glyph:SetVisible(key == map_mode) end
    end
end

local function place_mode_button()
    if not mode_button then return end
    local root = core:get_ui_root()
    local provinces = find_uicomponent(root, "tab_regions")
    if not (provinces and provinces:Visible() and provinces:CurrentState():match("^selected")) then
        mode_button:SetVisible(false)
        return
    end
    local dropdown = find_uicomponent(root, "dropdown_regions")
    local header = dropdown and dropdown:Visible() and find_uicomponent(dropdown, "panel", "panel_clip", "header")
    if not (header and header:Visible()) then mode_button:SetVisible(false); return end
    local manager = find_uicomponent(root, "cmgr_open")
    local manager_width = 44
    if manager then manager_width = manager:Dimensions() end
    local width, height = mode_button:Dimensions()
    local x, y = header:Position()
    local header_width, header_height = header:Dimensions()
    mode_button:MoveTo(x + header_width - manager_width - width - 16, math.floor(y + (header_height - height) / 2))
    mode_button:SetVisible(true)
end

local function settlement_name(region)
    local key = region:name()
    local loc_key = "regions_onscreen_" .. key
    local name = localised(loc_key)
    if not name or name == "" or name == loc_key or name == key then
        return tr("Соседнее поселение", "Nearby settlement")
    end
    return name
end

local function expansion_targets(region)
    local targets = {}
    local neighbors = region:adjacent_region_list()
    -- Match the eligibility checks and the order used by the game's expansion roll.
    for index = 0, neighbors:num_items() - 1 do
        local neighbor = neighbors:item_at(index)
        local owner = neighbor:owning_faction()
        if not neighbor:is_abandoned() and not owner:is_null_interface() and owner:name() ~= faction_key
            and neighbor:foreign_slot_manager_for_faction(faction_key):is_null_interface() then
            targets[#targets + 1] = {key = neighbor:name(), name = settlement_name(neighbor)}
        end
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

local function add_to_province(provinces, region, targets, chance)
    local key = region:province_name()
    local province = provinces[key]
    if not province then
        province = {targets = {}, cults = {}}
        provinces[key] = province
    end
    for _, target in ipairs(targets) do
        province.targets[target.key] = target.name
    end
    province.cults[#province.cults + 1] = settlement_name(region) .. " (" .. tostring(chance) .. "%)"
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
            tooltip = tr("Доступно для распространения из этой провинции: ", "Available cult expansion targets from this province: ") .. count
                .. "\n• " .. table.concat(names, "\n• ")
                .. tr("\n\nШанс распространения в начале хода по культам:", "\n\nExpansion chance at the start of the turn, by cult:")
                .. "\n• " .. table.concat(province.cults, "\n• "),
        }
    end
    return badges
end

local function refresh()
    if cm:get_local_faction_name(true) ~= faction_key then return end
    local text = tr("Культ Обманщиков отсутствует", "No Deceivers cult")
    if missing_tooltip ~= text then
        missing_tooltip = text
        common.set_context_value(prefix .. "missing_tooltip", text)
        update_mode()
    end
    local regions, provinces, cult_regions = {}, {}, {}
    local managers = cm:get_faction(faction_key):foreign_slot_managers()
    for index = 0, managers:num_items() - 1 do
        local manager = managers:item_at(index)
        local slots = manager:slots()
        local is_cult = false
        for slot = 0, slots:num_items() - 1 do
            if slots:item_at(slot):template_key() == cult_template then is_cult = true; break end
        end
        if is_cult then
            local region = manager:region()
            cult_regions[region:name()] = true
            local targets = expansion_targets(region)
            if #targets > 0 then
                local key = region:name()
                local count = tostring(#targets)
                local chance = cm:get_regions_bonus_value(region, expansion_bonus)
                local names = {}
                for _, target in ipairs(targets) do names[#names + 1] = target.name end
                local tooltip = tr("Доступно для распространения культа: ", "Available cult expansion targets: ") .. count
                    .. "\n• " .. table.concat(names, "\n• ")
                    .. tr("\n\nШанс распространения в начале хода: ", "\n\nExpansion chance at the start of the turn: ") .. tostring(chance) .. "%"
                if chance <= 0 then
                    tooltip = tooltip .. tr("\nБонус к распространению сейчас не действует.", "\nThe expansion bonus is currently inactive.")
                end
                regions[key] = {count = count, tooltip = tooltip}
                add_to_province(provinces, region, targets, chance)
            end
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
        if out then out("CULT_TRACKER|refresh|revision=" .. revision .. "|missing=" .. missing_count) end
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
    if cm:get_local_faction_name(true) ~= faction_key then return end
    local saved_mode = cm:get_saved_value(prefix .. "map_mode")
    if mode_next[saved_mode] then map_mode = saved_mode end
    common.set_context_value(prefix .. "revision", "0")
    mode_button = core:get_or_create_component(prefix .. "map_mode", "ui/campaign ui/changeling_cult_tracker/map_mode.twui.xml")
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
        if out then out("CULT_TRACKER|mode|" .. map_mode .. "|revision=" .. revision .. "|missing=" .. missing_count) end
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
    }
    for event, predicate in pairs(events) do
        core:add_listener(prefix .. event, event, predicate, queue_refresh, true)
    end
    queue_refresh()
    if out then out("CULT_TRACKER|ready|test.8|mode=" .. map_mode) end
end)
