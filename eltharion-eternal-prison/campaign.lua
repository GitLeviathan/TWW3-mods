local save_key="codex_eltharion_eternal_prison_v1"
local state,controller,view,rewards
cm:add_first_tick_callback(function()
    if cm:is_multiplayer() or cm:get_local_faction_name(true)~=adapter.faction then return end
    local problem
    state,problem=collection.new(cm:get_saved_value(save_key))
    if not state then out("ELTHARION_PRISON|disabled|"..tostring(problem));return end
    -- Preserve the campaign's initial roster so installing/removing another
    -- mod does not silently change a completed collection's denominator.
    if next(state.catalog) then
        for key,definition in pairs(state.catalog) do
            if catalog[key] then definition.portrait=catalog[key].portrait end
        end
        catalog=state.catalog
    else for key,definition in pairs(catalog)do state.catalog[key]=definition end end
    for key,race in pairs(patrons)do
        for _,group in ipairs({state.catalog,state.prisoners,state.pending})do
            if group[key] then group[key].race=race end
        end
    end
    local function changed()
        if rewards then
            local ok,problem=pcall(rewards.refresh)
            if not ok then out("ELTHARION_PRISON|reward_error|"..tostring(problem))end
        end
        cm:set_saved_value(save_key,state)
        if view then view.render()end
    end
    controller=adapter.new(cm,core,collection,state,catalog,changed)
    controller.install_listeners()
    controller.reconcile()
    local search=interception.new(cm,core,collection,state,catalog,interception_definitions,adapter,controller,changed)
    view=ui.new(cm,core,collection,state,catalog,controller,changed,bonus_ui,bonus_definitions,personal_definitions,search)
    view.install()
    cm:add_saving_game_callback(function(context)cm:save_named_value(save_key,state,context)end)
    rewards=race_bonuses.new(cm,core,collection,state,catalog,bonus_definitions,adapter.faction,changed,personal_definitions)
    rewards.install()
    search.install()
    confederation.install(cm,core,collection,state,catalog,interception_definitions,adapter,function(count)
        if state.search and state.serving[state.search.key] then search.update() end
        controller.status="Конфедерация · На службе: +"..count.." · Камеры: +"..count
        changed()
    end)
    changed()
    out("ELTHARION_PRISON|ready|test.28|collected="..collection.count(state).."|chambers="..state.chambers)
end)
