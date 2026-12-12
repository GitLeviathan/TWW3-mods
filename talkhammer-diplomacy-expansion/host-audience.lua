-- Temporary adapter for the upstream Greenskin "fight" audience.
return function(deps)
    local api = {}
    local cm, armies, state = deps.cm, deps.armies, deps.state

    local function tr(en, ru) return deps.russian() and ru or en end
    local function unavailable()
        return tr('I cannot send an army on this march now.', 'Сейчас я не могу отправить армию в этот поход.')
    end

    local function target_owner(region, enemy)
        return region and not region:is_null_interface() and not region:is_abandoned()
            and region:owning_faction():name() == enemy
    end

    local function can_march(speaker, me, enemy)
        if not (armies and armies.rank and armies.weigh and armies.deliver_paid and armies.asked_marches)
            or deps.actions.blocked or cm:turn_number() ~= me.turn then return false end
        local ruler, player, foe = cm:get_faction(speaker), cm:get_faction(me.key), cm:get_faction(enemy)
        if not (ruler and player and foe) then return false end
        for _, faction in ipairs({ruler, player, foe}) do
            if faction:is_null_interface() or faction:is_dead() then return false end
        end
        return ruler:at_war_with(foe) and player:at_war_with(foe)
            and not ruler:at_war_with(player) and #armies.asked_marches(speaker, me.key) == 0
    end

    function api.is_bound(offer)
        return type(offer) == 'table' and offer.treaty == 'send host' and offer.kind == 'attack'
            and offer.expansion_host_audience == true
    end

    function api.valid(speaker, me, offer)
        if not api.is_bound(offer) or not me or me.key ~= offer.host_client or me.turn ~= offer.turn then return false end
        local read, valid = pcall(function()
            if not can_march(speaker, me, offer.against) or not target_owner(cm:get_region(offer.place), offer.against) then return false end
            local _, army = armies.rank(speaker, offer.place, 'attack')
            return army ~= nil
        end)
        return read and valid == true
    end

    local function describe(offer)
        local target = deps.region_label(offer.place)
        if offer.amount == 0 then
            return tr('I can send my army to attack %s for free. Do we have a deal?',
                'Могу отправить войско на %s бесплатно. Договорились?'):format(target)
        end
        return tr('I can send my army to attack %s for %d gold. Do we have a deal?',
            'Могу отправить войско на %s за %d золота. Договорились?'):format(target, offer.amount)
    end

    function api.reminder(offer)
        return describe(offer)..' '..tr('Use Accept to confirm these terms.', 'Подтверди эти условия кнопкой «Принять».')
    end

    api.unavailable = unavailable
    function api.declined()
        return tr('Then the offer is withdrawn.', 'Тогда снимаю предложение.')
    end
    function api.sent()
        return tr('Agreed. The army has its marching orders.', 'Договорились. Войско получило приказ выступать.')
    end

    function api.offer(speaker, me, meta, snapshot)
        local existing = state.offer(speaker, me.turn)
        if existing then
            if api.is_bound(existing) then
                if api.valid(speaker, me, existing) then return describe(existing) end
                state.clear_offer(speaker)
            end
            return unavailable()
        end
        if state.faction(speaker).offer_refused_turn == me.turn then return unavailable() end

        local checked, region, quote = pcall(function()
            local enemy = meta.against
            if type(enemy) ~= 'string' or enemy == speaker or enemy == me.key
                or not can_march(speaker, me, enemy) then return end
            local foe = cm:get_faction(enemy)
            local target = foe:has_home_region() and foe:home_region()
            if not target_owner(target, enemy) then
                local regions = foe:region_list()
                for i = 0, regions:num_items() - 1 do
                    local candidate = regions:item_at(i)
                    if target_owner(candidate, enemy) then target = candidate; break end
                end
            end
            if not target_owner(target, enemy) then return end
            local key = target:name()
            local _, army, _, need, parts = armies.rank(speaker, key, 'attack')
            if not army then return end
            return key, armies.weigh(speaker, me.key, key, 'attack', army, need, parts, deps.regard(speaker, snapshot, me))
        end)
        if not checked or not quote or (quote.stance ~= 'free' and quote.stance ~= 'price') then return unavailable() end
        local amount = quote.price
        if type(amount) ~= 'number' or amount < 0 or amount > 1000000000 or amount ~= math.floor(amount) then return unavailable() end
        local offer = state.set_offer(speaker, 'send host', amount, me.turn, meta.against)
        offer.kind, offer.place = 'attack', region
        offer.expansion_host_audience, offer.host_client = true, me.key
        state.save()
        return describe(offer)
    end

    return api
end
