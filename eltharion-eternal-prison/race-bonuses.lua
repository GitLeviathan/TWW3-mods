local M = {}
local faction_bundle = "codex_epr_racial_rewards"
local summary_bundle = "codex_epr_reward_summary"
local movement_bundle = "codex_epr_victory_movement"
local winds_bundle = "codex_epr_winds_cap"
local winds_resource = "wh3_main_winds_of_magic"
local winds_effect = "wh3_main_effect_winds_of_magic_pool_cap"
local vanguard_bundle = "codex_epr_eltharion_vanguard"
local changeling = "wh3_dlc24_tze_the_changeling"
local eltharion = "wh2_dlc15_hef_eltharion"
local grimgor = "wh_main_grn_grimgor_ironhide"
local grimgor_unit = "wh_main_grn_cha_grimgor_ironhide"

local function valid(interface)
    return interface and not interface:is_null_interface()
end

local function new_bundle(cm, key, turns)
    local bundle = cm:create_new_custom_effect_bundle(key)
    assert(valid(bundle), "Missing effect bundle " .. key)
    bundle:set_duration(turns)
    return bundle
end

function M.new(cm, core, collection, state, catalog, definitions, faction_key, changed, personal)
    local controller = {}
    local last_signature, last_summary, revealed
    local enabled = {}
    local rules = {}
    local winds_percent = 0
    local victory_queue = state.reward_victories
    local applied_winds = state.reward_winds
    local vanguard_force
    personal = personal or {}
    for race in pairs(definitions) do rules[#rules + 1] = race end
    table.sort(rules)

    local function reveal_undercities(faction)
        local regions = faction:region_list()
        for i = 0, regions:num_items() - 1 do
            local slots = regions:item_at(i):foreign_slot_managers()
            for j = 0, slots:num_items() - 1 do
                local slot = slots:item_at(j)
                if valid(slot) then
                    local owner = slot:faction()
                    if valid(owner) and owner:name() ~= faction_key and owner:culture() == "wh2_main_skv_skaven" then
                        cm:foreign_slot_set_reveal_to_faction(faction, slot)
                    end
                end
            end
        end
    end

    local function refresh_winds(faction)
        if winds_percent == 0 and not next(applied_winds) then return end
        local seen = {}
        local forces = faction:military_force_list()
        for i = 0, forces:num_items() - 1 do
            local force = forces:item_at(i)
            local cqi = force:command_queue_index()
            seen[cqi] = true
            local has_bundle = force:has_effect_bundle(winds_bundle)
            local manager = force:pooled_resource_manager()
            local resource = valid(manager) and manager:resource(winds_resource)
            local value = 0
            if winds_percent > 0 and valid(resource) then
                local current_bonus = has_bundle and applied_winds[cqi] or 0
                value = math.floor(math.max(0, resource:maximum_value() - (current_bonus or 0)) * winds_percent / 100 + 0.5)
            end
            if value > 0 and (not has_bundle or applied_winds[cqi] ~= value) then
                local bundle = new_bundle(cm, winds_bundle, 0)
                bundle:add_effect(winds_effect, "force_to_force_own", value)
                cm:apply_custom_effect_bundle_to_force(bundle, force)
                applied_winds[cqi] = value
            elseif value == 0 then
                if has_bundle then cm:remove_effect_bundle_from_force(winds_bundle, cqi) end
                applied_winds[cqi] = nil
            end
        end
        for cqi in pairs(applied_winds) do
            if not seen[cqi] then
                local force = cm:get_military_force_by_cqi(cqi)
                if valid(force) and force:has_effect_bundle(winds_bundle) then
                    cm:remove_effect_bundle_from_force(winds_bundle, cqi)
                end
                applied_winds[cqi] = nil
            end
        end
    end

    local function refresh_vanguard(faction)
        local captured = state.prisoners[changeling]
        if not captured and not vanguard_force then return end
        local target
        local forces = faction:military_force_list()
        for i = 0, forces:num_items() - 1 do
            local force = forces:item_at(i)
            local cqi = force:command_queue_index()
            local general = force:has_general() and force:general_character()
            local has_bundle = force:has_effect_bundle(vanguard_bundle)
            if captured and force:is_army() and not force:is_armed_citizenry()
                and valid(general) and general:character_details():character_subtype_key() == eltharion then
                target = cqi
                if not has_bundle then cm:apply_effect_bundle_to_force(vanguard_bundle, cqi, 0) end
            elseif has_bundle then
                cm:remove_effect_bundle_from_force(vanguard_bundle, cqi)
            end
            if cqi == vanguard_force then vanguard_force = nil end
        end
        if vanguard_force then
            local old = cm:get_military_force_by_cqi(vanguard_force)
            if valid(old) and old:has_effect_bundle(vanguard_bundle) then
                cm:remove_effect_bundle_from_force(vanguard_bundle, vanguard_force)
            end
        end
        vanguard_force = target
    end

    local function grant_turn_rewards(faction)
        local turn = cm:turn_number()
        if enabled.trade_influence and state.reward_influence_turn ~= turn then
            local partners = 0
            local factions = cm:model():world():faction_list()
            for i = 0, factions:num_items() - 1 do
                local other = factions:item_at(i)
                if other:name() ~= faction_key and not other:is_dead() and faction:trade_agreement_with(other) then
                    partners = partners + 1
                end
            end
            if partners > 0 then cm:change_influence(faction_key, partners) end
            state.reward_influence_turn = turn
        end
        if enabled.undercity_detection then reveal_undercities(faction) end
        if enabled.victory_movement then
            for cqi in pairs(victory_queue) do
                local force = cm:get_military_force_by_cqi(cqi)
                if valid(force) and force:faction():name() == faction_key then
                    cm:apply_effect_bundle_to_force(movement_bundle, cqi, 1)
                end
            end
        end
        for cqi in pairs(victory_queue) do victory_queue[cqi] = nil end
    end

    function controller.refresh()
        local faction = cm:get_faction(faction_key)
        if not faction then return end
        local effects, keys, summary = {}, {}, {}
        enabled, winds_percent = {}, 0
        local function add(effect, amount)
            if not effect then return end
            if effect.dynamic == "winds_cap" then winds_percent = amount; return end
            local id = effect.key .. "|" .. effect.scope
            if not effects[id] then
                keys[#keys + 1] = id
                effects[id] = {key = effect.key, scope = effect.scope, value = 0}
            end
            effects[id].value = effects[id].value + amount * (effect.multiplier or 1)
        end
        for _, race in ipairs(rules) do
            local count, total, complete = collection.progress(state, catalog, race)
            if count > 0 then
                local data = definitions[race]
                for i, effect in ipairs(data.base) do
                    local amount = collection.bonus_value(data, i, count, total)
                    add(effect, amount)
                    if data.hud_base then summary[#summary+1] = {key=data.hud_base[i],value=amount} end
                end
                if complete then
                    for _, effect in ipairs(data.full or {}) do add(effect, effect.value) end
                    if data.scripted then enabled[data.scripted] = true end
                    if data.hud_full then summary[#summary+1] = {key=data.hud_full,value=1} end
                end
            end
        end
        for key in pairs(state.prisoners) do
            local reward = personal[key]
            if reward then
                for _, effect in ipairs(reward.effects) do add(effect, effect.value) end
            end
        end
        local grimgor_reward = personal[grimgor]
        if grimgor_reward and grimgor_reward.victory then
            if state.prisoners[grimgor] then state.grimgor_defeated = true end
            if state.grimgor_defeated then
                for _, effect in ipairs(grimgor_reward.victory.effects) do add(effect, effect.value) end
            end
        end
        local parts = {}
        table.sort(keys)
        for i, id in ipairs(keys) do parts[i] = id .. "=" .. effects[id].value end
        local signature = table.concat(parts, ";")
        if signature ~= last_signature then
            if #keys > 0 then
                local bundle = new_bundle(cm, faction_bundle, 0)
                for _, id in ipairs(keys) do
                    local effect = effects[id]
                    bundle:add_effect(effect.key, effect.scope, effect.value)
                end
                cm:apply_custom_effect_bundle_to_faction(bundle, faction)
            elseif faction:has_effect_bundle(faction_bundle) then
                cm:remove_effect_bundle(faction_bundle, faction_key)
            end
            last_signature = signature
        end
        local summary_parts = {}
        for i, effect in ipairs(summary) do summary_parts[i] = effect.key .. "=" .. effect.value end
        local summary_signature = table.concat(summary_parts, ";")
        if summary_signature ~= last_summary then
            if #summary > 0 then
                local bundle = new_bundle(cm, summary_bundle, 0)
                for _, effect in ipairs(summary) do
                    bundle:add_effect(effect.key, "faction_to_faction_own", effect.value)
                end
                cm:apply_custom_effect_bundle_to_faction(bundle, faction)
            elseif faction:has_effect_bundle(summary_bundle) then
                cm:remove_effect_bundle(summary_bundle, faction_key)
            end
            last_summary = summary_signature
        end
        refresh_winds(faction)
        refresh_vanguard(faction)
        if enabled.undercity_detection and not revealed then
            reveal_undercities(faction)
            revealed = true
        end
    end

    function controller.install()
        local function guard(callback)
            return function(context)
                local ok, problem = pcall(callback, context)
                if not ok and out then out("ELTHARION_PRISON|reward_error|" .. tostring(problem)) end
            end
        end
        local recruitment_costs = (definitions.wh2_main_sc_hef_high_elves or {}).recruitment_costs or {}
        local refund_batch
        local function settle_refunds()
            local batch = refund_batch
            refund_batch = nil
            if not enabled.recruitment_refund then return end

            local charges, expected = batch.charges, {}
            for _, amount in pairs(batch.recruits) do expected[#expected + 1] = amount end
            if #expected == 0 or #expected ~= #charges then return end
            table.sort(charges)
            table.sort(expected)
            local refund = 0
            for i, amount in ipairs(expected) do
                if charges[i] ~= amount then return end
                refund = refund + math.ceil(amount / 2)
            end
            cm:change_influence(faction_key, refund)
            if out then out("ELTHARION_PRISON|recruitment_influence_refund|" .. refund) end
        end
        local function recruitment_batch()
            if not refund_batch then
                -- The engine may report the debit before or after recruitment.
                -- Reconcile both events together, before handling another purchase.
                refund_batch = {recruits = {}, charges = {}}
                cm:callback(guard(settle_refunds), 0.1)
            end
            return refund_batch
        end
        core:add_listener("codex_epr_recruitment_debit", "InfluenceChangedEvent",
            function(context)
                return enabled.recruitment_refund and context:faction():name() == faction_key and context:amount() < 0
            end, guard(function(context)
                local charges = recruitment_batch().charges
                charges[#charges + 1] = -context:amount()
            end), true)
        core:add_listener("codex_epr_recruitment_refund", "CharacterRecruited",
            function(context)
                return enabled.recruitment_refund and context:character():faction():name() == faction_key
            end, guard(function(context)
                local character = context:character()
                local amount = recruitment_costs[character:background_skill()]
                if amount then recruitment_batch().recruits[character:command_queue_index()] = amount end
            end), true)
        core:add_listener("codex_epr_reward_turn", "FactionTurnStart",
            function(context) return context:faction():name() == faction_key end,
            guard(function(context)
                grant_turn_rewards(context:faction())
                changed()
            end), true)
        core:add_listener("codex_epr_reward_battle", "CharacterCompletedBattle",
            function(context)
                local character = context:character()
                return enabled.victory_movement and character:faction():name() == faction_key
                    and cm:char_is_general_with_army(character) and character:won_battle()
            end,
            guard(function(context)
                local force = context:character():military_force()
                victory_queue[force:command_queue_index()] = true
                changed()
            end), true)
        core:add_listener("codex_epr_grimgor_victory", "BattleCompleted",
            function() return not state.grimgor_defeated end,
            guard(function(context)
                if context:model():pending_battle():has_been_fought()
                    and cm:pending_battle_cache_faction_won_battle_against_unit(faction_key, grimgor_unit) then
                    state.grimgor_defeated = true
                    changed()
                end
            end), true)
        core:add_listener("codex_epr_reward_created", "CharacterCreated",
            function(context) return winds_percent > 0 and context:character():faction():name() == faction_key end,
            guard(function()
                cm:callback(guard(function() changed() end), 0.1)
            end), true)
        local function update_vanguard()
            local faction = cm:get_faction(faction_key)
            if faction then refresh_vanguard(faction) end
        end
        for _, event in ipairs({"CharacterReplacingGeneral", "CharacterRecruited", "CharacterConvalescedOrKilled", "CharacterFactionChangeEvent"}) do
            core:add_listener("codex_epr_vanguard_" .. event, event,
                function() return state.prisoners[changeling] ~= nil end,
                guard(function() cm:callback(guard(update_vanguard), 0.1) end), true)
        end
        core:add_listener("codex_epr_vanguard_before_battle", "ScriptEventPendingBattle",
            function() return state.prisoners[changeling] ~= nil end, guard(update_vanguard), true)
    end

    return controller
end

return M
