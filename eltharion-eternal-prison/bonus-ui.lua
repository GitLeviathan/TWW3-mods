local M = {}
local page_size = 7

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

function M.new(collection, state, catalog, definitions, race_name)
    local ui = {page = 1, only = false}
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

    return ui
end

return M
