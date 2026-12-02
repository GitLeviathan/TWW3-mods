-- View-only: load the selected unit's static battle asset, never a campaign character.
local models = __MODEL_MAP__
local native_scenes = __NATIVE_SCENE_MAP__
local rotations = __ROTATION_MAP__
local current_key, current_page
local current_rotation = 0
local function log(text) if out then out('MASK_PREVIEW|' .. text) end end
local function describe(label, component)
    local x,y=component:Position()
    local width,height=component:Dimensions()
    log(label .. '|id=' .. component:Id() .. '|position=' .. tostring(x) .. ',' .. tostring(y)
        .. '|size=' .. tostring(width) .. ',' .. tostring(height)
        .. '|visible=' .. tostring(component:Visible()) .. '|children=' .. tostring(component:ChildCount()))
end
local function selected_key(page)
    local name = find_uicomponent(page, 'mask_model_name')
    local context = name and name:GetContextObjectId('CcoMainUnitRecord')
    return context and common.get_context_value('CcoMainUnitRecord', context, 'Key')
end
local function rotation_controls(page, key)
    for _, direction in ipairs({'left', 'right'}) do
        local button = find_uicomponent(page, 'mask_rotate_' .. direction)
        if button then
            if rotations[key] and not button:Visible() then button:SetState('active') end
            button:SetVisible(rotations[key] ~= nil)
        end
    end
end
local function update(rotation_delta)
    local root = core:get_ui_root()
    local page = find_uicomponent(root, 'mask_model_page')
    if not page or not page:Visible() then current_key, current_page = nil, nil; current_rotation = 0; return end
    local label = find_uicomponent(root, 'button_mask_view', 'button_txt')
    if label then label:SetText('Показать характеристики') end
    local name = find_uicomponent(page, 'mask_model_name')
    local holder = find_uicomponent(page, 'mask_asset_holder')
    local notice = find_uicomponent(page, 'mask_model_unavailable')
    if not name or not holder then return end
    local key = selected_key(page)
    rotation_controls(page, key)
    if not key or key == '' then
        if current_key ~= 'no-key' then
            holder:DestroyChildren()
            current_key, current_page = 'no-key', nil
            if notice then notice:SetText('Не удалось определить выделенную форму'); notice:SetVisible(true) end
            log('selection context missing')
        end
        return
    end
    local address = tostring(page:Address())
    if key ~= current_key or address ~= current_page then
        current_rotation = 0
    elseif rotation_delta and rotations[key] then
        current_rotation = (current_rotation + rotation_delta) % #rotations[key]
    else
        return
    end
    -- Destroy the previous model before attempting another, so a failed lookup cannot
    -- display a stale model or the equipment window's placeholder captain.
    holder:DestroyChildren()
    current_key, current_page = key, address
    local layout = rotations[key] and rotations[key][current_rotation + 1] or models[key]
    if not layout then
        if notice then notice:SetText('3D-просмотр этой формы пока недоступен'); notice:SetVisible(true) end
        log('unsupported|' .. tostring(key))
        return
    end
    local ok, created = pcall(function()
        local address = holder:CreateComponent('mask_current_model', layout)
        assert(address, 'CreateComponent returned no address')
        local scene = UIComponent(address)
        -- CreateComponent can return the first component under the layout's root,
        -- renamed to the ID supplied by Lua. Its state identifies the viewport.
        local direct = scene:CurrentState() == 'mask_model_view'
        local viewport = direct and scene or find_uicomponent(scene, 'mask_model_renderer')
        assert(viewport and viewport:CurrentState() == 'mask_model_view', 'Created layout has no model viewport')
        -- Both return shapes need the same placement. The native equipment viewport
        -- carries centre docking; leaving it active can override MoveTo on layout.
        scene:SetDockingPoint(0)
        scene:MoveTo(holder:Position())
        local native_scene = native_scenes[key]
        if native_scene then
            local unit = name:GetContextObject('CcoMainUnitRecord')
            assert(unit, 'Selected form has no main-unit context')
            viewport:SetContextObject(unit)
            if rotations[key] then log('private-scene|' .. key .. '|angle=' .. tostring(current_rotation * 30))
            else log('native-scene|' .. key .. '|' .. native_scene) end
        end
        describe('holder', holder)
        describe(direct and 'viewport-direct' or 'viewport-child', viewport)
        return address
    end)
    if notice then
        notice:SetVisible(not (ok and created))
        if not ok or not created then notice:SetText('Не удалось загрузить модель формы') end
    end
    log((ok and created and 'loaded|' or 'failed|') .. tostring(key) .. '|' .. tostring(layout))
    if not ok then log('create-error|' .. tostring(created)) end
end
cm:add_first_tick_callback(function()
    log('form preview v11 general selected-form scenes and validated body animations')
    cm:repeat_real_callback(function()
        local ok, err = pcall(update)
        if not ok then
            local text = tostring(err)
            if current_key ~= 'error:' .. text then log('error|' .. text); current_key = 'error:' .. text end
        end
    end, 200, 'tww3_mask_direct_asset_preview')
    core:add_listener('tww3_mask_preview_rotate', 'ComponentLClickUp',
        function(context) return context.string == 'mask_rotate_left' or context.string == 'mask_rotate_right' end,
        function(context)
            local root = core:get_ui_root()
            local page = find_uicomponent(root, 'mask_model_page')
            if not page or not page:Visible() or tostring(page:Address()) ~= current_page then return end
            local key = selected_key(page)
            if key ~= current_key or not rotations[key] then return end
            local button = find_uicomponent(page, context.string)
            if not button or not context.component
                or tostring(UIComponent(context.component):Address()) ~= tostring(button:Address()) then return end
            local ok, err = pcall(update, context.string == 'mask_rotate_left' and -1 or 1)
            if not ok then log('rotation-error|' .. tostring(err)) end
        end, true)
    core:add_listener('tww3_mask_preview_caption', 'ComponentLClickUp',
        function(context) return context.string == 'button_mask_view' end,
        function()
            cm:real_callback(function()
                local root = core:get_ui_root()
                local page = find_uicomponent(root, 'mask_model_page')
                local label = find_uicomponent(root, 'button_mask_view', 'button_txt')
                if page and label then label:SetText(page:Visible() and 'Показать характеристики' or 'Показать 3D-модель') end
                update()
            end, 50)
        end, true)
end)
