local panel = {}
local prefix = "th_gift_"
local ui_path = "ui/talkhammer/"
local control_ids = { "open", "header", "scroll_host", "next", "back", "send" }
local exits = { th_mask_toggle = true, th_news = true, th_close = true }

function panel.install(deps)
    local ui, ruler, cm, state = deps.ui, deps.ruler, deps.cm, deps.state
    local components, root, selection, open_shown = {}, nil, nil, nil
    local queued
    local function tr(en, ru) return deps.language() == "ru" and ru or en end
    local function available()
        if ui.mode ~= "talk" or not ui.frame or not ui.field or not ui.speak_btn or not ruler.counterpart or ruler.accept_shown
            or (ruler.expansion_mask_active and ruler.expansion_mask_active())
            or (ruler.awaiting and ruler.awaiting[ruler.counterpart]) then return false end
        local ok, visible = pcall(function() return ui.frame:Visible() end)
        return ok and visible
    end
    local function current()
        return selection and available() and selection.key == ruler.counterpart
            and selection.turn == cm:turn_number() and selection.campaign == state.data
    end
    local function set(id, label)
        local control = components[id]
        if label then control:SetStateText(label) end
        control:SetVisible(label ~= nil)
    end
    local function close()
        local draft = selection and selection.draft
        selection = nil
        queued = nil
        if components.picker then pcall(function() components.picker:SetVisible(false) end) end
        if components.scroll_host then pcall(function() components.scroll_host:DestroyChildren() end) end
        if ui.set_message_overlay then ui.set_message_overlay('gift_picker',false) end
        if draft then
            pcall(function()
                draft.field:SetStateText(draft.text)
                draft.field:SetVisible(draft.field_visible)
            end)
            pcall(function()
                draft.button:SetStateText(draft.caption)
                draft.button:SetVisible(draft.button_visible)
            end)
        end
    end
    local function guard(fn, ...)
        local ok, reason = pcall(fn, ...)
        if ok then return end
        close()
        if deps.log then deps.log("EXPANSION|picker: " .. tostring(reason)) end
    end
    local function refresh()
        if not components.picker then return end
        if selection and not current() then close() end
        local visible = not selection and not not available()
        if visible ~= open_shown then
            open_shown = visible
            set("open", visible and tr("Settlement gift", "Дар поселения") or nil)
        end
    end

    local function choice_label(choice)
        if not deps.labels then return choice.label end
        if choice.owner then return deps.labels.region(choice.key)..' · '..deps.labels.faction(choice.owner) end
        return deps.labels.faction(choice.key)
    end
    local function draw(rebuild)
        local step = selection.step
        local review = step == "review"
        if ui.set_message_overlay then ui.set_message_overlay('gift_picker',true) end
        components.picker:SetVisible(true)
        if rebuild then
            components.scroll_host:DestroyChildren()
            local list = assert(deps.create(prefix .. "list", ui_path .. "th_gift_list.twui.xml", components.scroll_host))
            local box = assert(ui.deep_find(list, "list_box"))
            local query = review and "" or deps.fold(selection.filter)
            selection.rows = {}
            for _, choice in ipairs(selection.choices) do
                if query == "" or deps.index_of(deps.fold(choice_label(choice)), query) then
                    local id = "choice_" .. (#selection.rows + 1)
                    local row = assert(deps.create(prefix .. id, ui_path .. "th_gift_row.twui.xml", box))
                    row:SetStateText(choice_label(choice))
                    selection.rows[#selection.rows + 1] = {choice=choice, control=row, mark=ui.deep_find(row, "th_gift_mark")}
                end
            end
        end
        local donor = selection.cities[1] and selection.cities[1].owner
        for _, entry in ipairs(selection.rows) do
            entry.enabled = not review and (step ~= "city" or not donor or entry.choice.owner == donor)
            entry.control:SetInteractive(entry.enabled)
            if entry.mark then
                entry.mark:SetVisible(step == "city" and entry.enabled)
                if step == "city" and entry.enabled then
                    local state_name = selection.chosen[entry.choice.key] and "selected" or "active"
                    entry.mark:SetImagePath("ui/skins/default/checkbox_" .. state_name .. ".png", 0, true)
                end
            end
        end
        local heading = step == "city" and tr("Select settlements from one donor (%d)", "Выбери поселения одного владельца (%d)"):format(#selection.cities)
            or tr("Choose the recipient", "Выбери получателя")
        if review then
            heading = tr("Gift (%d) · Recipient: ", "Дар (%d) · Получатель: "):format(#selection.cities) .. choice_label(selection.recipient)
        elseif #selection.rows == 0 then
            heading = heading .. " · " .. tr("No matches", "Ничего не найдено")
        end
        set("header", heading)
        set("next", step == "city" and #selection.cities > 0 and tr("Choose recipient", "Выбрать получателя") or nil)
        set("back", step == "city" and tr("Cancel", "Отмена") or tr("Back", "Назад"))
        set("send", review and tr("Propose gift", "Предложить дар") or nil)
        refresh()
    end
    local function choose_step(step, choices)
        selection.step, selection.choices, selection.filter = step, choices, ""
        local searching = step ~= "review"
        ui.field:SetStateText("")
        ui.field:SetVisible(searching)
        ui.speak_btn:SetStateText(tr("Search", "Найти"))
        ui.speak_btn:SetVisible(searching)
        draw(true)
    end
    local function update_search()
        if selection.step == "review" then return end
        local raw = ui.field:GetStateText()
        local query = type(raw) == "string" and raw:match("^%s*(.-)%s*$") or ""
        if query ~= selection.filter then
            selection.filter = query
            draw(true)
        end
    end
    local function click(id)
        if id == "open" then
            if not open_shown or not available() or not components.picker then return end
            local key = ruler.counterpart
            selection = { key = key, turn = cm:turn_number(), campaign = state.data, cities={}, chosen={}, draft = {
                field = ui.field, button = ui.speak_btn, text = ui.field:GetStateText() or "",
                caption = ui.speak_btn:GetStateText() or tr("Speak", "Сказать"),
                field_visible = ui.field:Visible(), button_visible = ui.speak_btn:Visible(),
            } }
            choose_step("city", ruler.gift_choices(key))
            return
        end
        if not current() then close(); refresh(); return end
        if id == "back" then
            if selection.step == "review" then
                choose_step("recipient", ruler.gift_choices(selection.key, selection.cities[1].key))
            elseif selection.step == "recipient" then
                choose_step("city", ruler.gift_choices(selection.key))
            else
                close()
                refresh()
            end
        elseif id == "send" and selection.step == "review" then
            local key, regions, recipient = selection.key, {}, selection.recipient.key
            for i, city in ipairs(selection.cities) do regions[i] = city.key end
            close()
            refresh()
            ruler.offer_settlement_gift(key, regions, recipient)
        elseif id == "next" and selection.step == "city" and #selection.cities > 0 then
            choose_step("recipient", ruler.gift_choices(selection.key, selection.cities[1].key))
        else
            local index = tonumber(id:match("^choice_(%d+)$"))
            local row = index and selection.rows[index]
            local picked = row and row.enabled and row.choice
            if picked and selection.step == "city" then
                if selection.chosen[picked.key] then
                    selection.chosen[picked.key] = nil
                    for i, city in ipairs(selection.cities) do
                        if city.key == picked.key then table.remove(selection.cities, i); break end
                    end
                else
                    selection.cities[#selection.cities+1], selection.chosen[picked.key] = picked, true
                end
                draw()
            elseif picked and selection.step == "recipient" then
                selection.recipient = picked
                choose_step("review", selection.cities)
            end
        end
    end

    local init, tick, hide = ui.init, ruler.tick, ui.hide
    ui.init = function(...)
        local result = init(...)
        if result and ui.panel and ui.panel ~= root then
            if ui.set_message_overlay then ui.set_message_overlay('gift_picker',false) end
            root, components, selection, open_shown = ui.panel, {}, nil, nil
            components.picker = ui.deep_find(root, prefix .. "picker")
            if components.picker then
                components.picker:SetVisible(false)
                for _, id in ipairs(control_ids) do components[id] = ui.deep_find(root, prefix .. id) end
                refresh()
            end
        end
        return result
    end
    ruler.tick = function(...)
        -- Release the field before the mask or native conversation redraws it.
        if selection and not current() then close() end
        local result = tick(...)
        local event = queued
        queued = nil
        guard(function()
            refresh()
            if event and event.key == ruler.counterpart and event.selection == selection and event.root == root
                and (not selection or selection.rows == event.rows) then
                click(event.id)
            end
            if selection then update_search() end
        end)
        return result
    end
    ui.hide = function(...)
        close()
        return hide(...)
    end
    deps.core:add_listener("TalkHammerGiftPicker", "ComponentLClickUp", function(context)
        local id = context.string
        return type(id) == "string" and (exits[id] or id:sub(1, #prefix) == prefix)
    end, function(context)
        local id = context.string
        if exits[id] then
            close()
        else
            queued = { id = id:sub(#prefix + 1), key = ruler.counterpart, selection = selection, root = root,
                rows = selection and selection.rows }
        end
    end, true)
    return { is_active = function() return selection ~= nil end, consume_speak = function()
        if not selection then return false end
        if current() then guard(update_search) else close(); guard(refresh) end
        return true
    end }
end

return panel
