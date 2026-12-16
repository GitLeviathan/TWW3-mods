local M = {}
local folder = "ui/campaign ui/codex_eltharion_prison/"
local page_size, hud_size = 7, 3

function M.set_button(item, caption, enabled, selected)
    if not item then return end
    local state = enabled and (selected and "selected" or "active") or "inactive"
    local current = item:CurrentState()
    if current ~= state and (state ~= "active" or current ~= "hover") then item:SetState(state) end
    item:SetInteractive(enabled)
    if caption then item:SetText(caption, "") end
end

local function projected_effect(data, count, total, bonus_value)
    if not data.approved or count == 0 then return nil end
    if count == total and not data.per_lord then return data.last end
    if count == 1 then return data.first end
    local index = 0
    local template = data.first:gsub("−", "-")
    return (template:gsub("[+-]%d+[.,]?%d*", function(original)
        index = index + 1
        if not (data.starts[index] and data.ends[index]) then return original end
        local value = bonus_value(data, index, count, total)
        local magnitude = string.format("%.1f", math.abs(value)):gsub("%.0$", ""):gsub("%.", ",")
        return (value < 0 and "−" or "+") .. magnitude
    end))
end

function M.new(collection, state, catalog, definitions, race_name, core)
    local ui = {page = 1, hud_page = 1, only = false, open = false}
    local known = {}
    for _, lord in pairs(catalog) do known[lord.race] = true end
    local order = {}
    for race in pairs(known) do order[#order + 1] = race end
    table.sort(order, function(a, b) return race_name(a) < race_name(b) end)

    local function list(available_only)
        local found, other = {}, {}
        for _, race in ipairs(order) do
            local data = definitions[race]
            local count, total, complete = collection.progress(state, catalog, race)
            local effect = data and projected_effect(data, count, total, collection.bonus_value)
            if effect or not available_only then
                local destination = effect and found or other
                destination[#destination + 1] = {key = race, name = race_name(race), data = data,
                    count = count, total = total, complete = complete, effect = effect}
            end
        end
        for _, item in ipairs(other) do found[#found + 1] = item end
        return found
    end

    local function pages(rows, size)
        return math.max(1, math.ceil(#rows / size))
    end

    function ui.select(race)
        ui.race, ui.only, ui.page = race, false, 1
        if not race then return end
        for index, row in ipairs(list(false)) do
            if row.key == race then ui.page = math.ceil(index / page_size); return end
        end
    end

    function ui.render(control, text, button)
        local rows = list(ui.only)
        local last = pages(rows, page_size)
        ui.page = math.max(1, math.min(ui.page, last))
        local first = (ui.page - 1) * page_size + 1
        local selected = rows[first]
        for i = first, math.min(first + page_size - 1, #rows) do
            if rows[i].key == ui.race then selected = rows[i] end
        end
        ui.race = selected and selected.key
        button("bonus_filter", ui.only and "Только открытые награды" or "Все расы", true, ui.only)
        for i = 1, page_size do
            local item = rows[first + i - 1]
            local id = "bonus_race" .. i
            local widget = control(id)
            if widget then
                widget:SetVisible(item ~= nil)
                if item then button(id, string.format("%s   %d / %d", item.name, item.count, item.total), true, item == selected) end
            end
        end
        button("bonus_prev", "Назад", ui.page > 1)
        button("bonus_next", "Далее", ui.page < last)
        text("bonus_page", ui.page .. " / " .. last)
        local data = selected and selected.data
        text("bonus_title", selected and selected.name or "Нет открытых наград")
        text("bonus_status", selected and string.format("%d / %d в постоянных камерах · %s", selected.count, selected.total,
            data and data.approved and "Бонусы Иврессе" or "Проект") or "Покажите все расы, чтобы посмотреть возможные награды.")
        text("bonus_current_label", data and "По текущей коллекции" or "")
        text("bonus_current", selected and (selected.effect or (data and data.approved and "Требуется постоянный узник этой расы." or "Эффекты строки ещё обсуждаются.")) or "")
        text("bonus_first_label", data and "За первого лорда" or "")
        text("bonus_first", data and data.first or "")
        text("bonus_last_label", data and "За всех лордов, суммарно" or "")
        local full_effect = data and data.per_lord
            and projected_effect(data, selected.total, selected.total, collection.bonus_value)
        text("bonus_last", full_effect or (data and data.last) or "")
        text("bonus_reward_label", data and (data.pendingReward and "Награда за полный набор · в разработке"
            or selected.complete and "Награда за полный набор · коллекция собрана" or "Награда за полный набор") or "")
        text("bonus_reward", data and data.reward or "")
    end

    function ui.click(action)
        if action == "bonus_filter" then
            ui.only, ui.page = not ui.only, 1
        elseif action == "bonus_prev" or action == "bonus_next" then
            ui.page = ui.page + (action == "bonus_next" and 1 or -1)
        else
            local index = tonumber(action:match("^bonus_race(%d+)$"))
            local row = index and list(ui.only)[(ui.page - 1) * page_size + index]
            if row then ui.race = row.key end
        end
    end

    local function hud_components()
        local root = core:get_ui_root()
        local hud = find_uicomponent(root, "hud_campaign")
        local resources = hud and find_uicomponent(hud, "resources_bar_holder")
        local anchor = hud and find_uicomponent(hud, "button_athel_tamarha_dungeon")
        return root, hud, resources, anchor
    end

    local function set_text(parent, id, value)
        local child = find_uicomponent(parent, "epr_hud_" .. id)
        if child then child:SetStateText(value) end
    end

    local function popup_button(popup, id, caption, enabled)
        M.set_button(find_uicomponent(popup, "epr_hud_" .. id), caption, enabled)
    end

    function ui.hud_sync(prison_open)
        local root, hud, resources, anchor = hud_components()
        if not hud then ui.open = false; return end
        local icon = find_uicomponent(hud, "codex_prison_bonus_hud")
        local popup = find_uicomponent(hud, "codex_prison_bonus_popup")
        if prison_open or not resources or not resources:Visible(true) or not anchor or not anchor:Visible(true) then
            if icon then icon:SetVisible(false) end
            if popup then popup:SetVisible(false) end
            ui.open = false
            return
        end
        if not icon then
            icon = core:get_or_create_component("codex_prison_bonus_hud", folder .. "bonus_hud.twui.xml", hud)
            if not icon then return end
            icon:PropagatePriority(55)
        end
        local x, y = resources:Position()
        local width, height = resources:Dimensions()
        local root_x = root:Position()
        local screen_w = root:Dimensions()
        local upper_right = find_uicomponent(hud, "bar_small_top")
        local right_limit = upper_right and upper_right:Visible(true) and upper_right:Position() or (root_x + screen_w)
        local icon_x, icon_y = x + width + 8, y + math.max(0, math.floor((height - 38) / 2))
        if icon_x + 38 > right_limit then
            icon_x, icon_y = x + width - 38, y + height + 4
        end
        icon_x = math.max(root_x, math.min(icon_x, root_x + screen_w - 38))
        icon:MoveTo(icon_x, icon_y)
        icon:SetVisible(true)
        local current = list(true)
        local trigger = find_uicomponent(icon, "epr_hud_toggle")
        if trigger then trigger:SetTooltipText("Бонусы Атель Тамары · рас с открытыми наградами: " .. #current, true) end
        if not ui.open then
            if popup then popup:SetVisible(false) end
            return
        end
        if not popup then
            popup = core:get_or_create_component("codex_prison_bonus_popup", folder .. "bonus_popup.twui.xml", hud)
            if not popup then ui.open = false; return end
            popup:PropagatePriority(65)
        end
        local popup_w = popup:Dimensions()
        popup:MoveTo(math.max(root_x, math.min(icon_x + 38 - popup_w, root_x + screen_w - popup_w)), icon_y + 42)
        popup:SetVisible(true)
        local last = pages(current, hud_size)
        ui.hud_page = math.max(1, math.min(ui.hud_page, last))
        set_text(popup, "title", "Бонусы Атель Тамары")
        set_text(popup, "note", #current > 0 and "" or "Открытых наград пока нет")
        for i = 1, hud_size do
            local item = current[(ui.hud_page - 1) * hud_size + i]
            set_text(popup, "race" .. i, item and item.name or "")
            set_text(popup, "effect" .. i, item and item.effect or "")
            set_text(popup, "reward" .. i, item and item.complete and not item.data.pendingReward and item.data.reward or "")
        end
        set_text(popup, "page", ui.hud_page .. " / " .. last)
        popup_button(popup, "prev", "Назад", ui.hud_page > 1)
        popup_button(popup, "next", "Далее", ui.hud_page < last)
        popup_button(popup, "close", "Закрыть", true)
        popup_button(popup, "details", "Подробнее в Атель Тамаре", true)
    end

    function ui.hud_click(action, open_prison)
        if action == "hud_toggle" then ui.open = not ui.open
        elseif not ui.open then return
        elseif action == "hud_close" then ui.open = false
        elseif action == "hud_prev" then ui.hud_page = ui.hud_page - 1
        elseif action == "hud_next" then ui.hud_page = ui.hud_page + 1
        elseif action == "hud_details" then
            local _, _, _, anchor = hud_components()
            ui.open = false
            if anchor and anchor:Visible(true) then open_prison(anchor) end
        end
        ui.hud_sync(false)
    end

    return ui
end

return M
