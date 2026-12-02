local negotiation = {}
local commission_verbs = { ["договорись"] = true, ["договоритесь"] = true,
    ["прекрати"] = true, ["прекратите"] = true, ["передай"] = true, ["передайте"] = true }
local letter_verbs = { ["передай"] = true, ["передайте"] = true, ["отправь"] = true, ["отправьте"] = true,
    ["напиши"] = true, ["напишите"] = true, ["скажи"] = true, ["скажите"] = true,
    ["передать"] = true, ["отправить"] = true, ["написать"] = true, ["сказать"] = true }
local thanks_verbs = { ["поблагодари"] = true, ["поблагодарите"] = true, ["поблагодарить"] = true,
    ["поблагадори"] = true, ["поблагадорите"] = true, ["поблагадорить"] = true,
    ["благодари"] = true, ["благодарите"] = true, ["отблагодари"] = true, ["отблагодарите"] = true }
local contact_prepositions = { ["обратись"] = "к", ["обратитесь"] = "к", ["обратиться"] = "к",
    ["свяжись"] = "с", ["свяжитесь"] = "с", ["связаться"] = "с", ["поговори"] = "с", ["поговорите"] = "с" }
local courtesy_words = { ["пожалуйста"] = true, ["прошу"] = true }
local request_words = { ["можешь"] = true, ["можете"] = true }
local references = { ["ей"] = true, ["ему"] = true, ["ней"] = true, ["нему"] = true, ["ним"] = true }
local first_person = { ["мне"] = true, ["нам"] = true, ["себе"] = true }

local function trim(text)
    return text:match("^%s*(.-)%s*$")
end

local function unsigned(text)
    if not text or not text:match("^%d[%d ]*$") then return end
    local amount = tonumber((text:gsub(" ", "")))
    if amount and amount >= 0 and amount < math.huge then return amount end
end

local function without_courtesy(text, fold)
    local word, rest = text:match("^(%S-)[,!]?[ \t]+(.+)$")
    return word and courtesy_words[fold(word)] and rest or text
end

local function opening(text, fold)
    local verb, rest = without_courtesy(text, fold):match("^(%S+)%s+(.+)$")
    if not verb then return end
    verb = fold(verb)
    if request_words[verb] then
        verb, rest = rest:match("^(%S+)%s+(.+)$")
        if verb then return fold(verb), rest end
        return
    end
    return verb, rest
end

local function thank_fields(text)
    local recipient, reason = text:match("^(.-)%s+за%s+(.+)$")
    return recipient or text, reason
end

local function letter_fields(verb, rest, fold)
    local statement = rest:gsub("[.!?]+$", "")
    if thanks_verbs[verb] then
        local recipient, reason = thank_fields(statement)
        return recipient, reason, true
    end
    local preposition = contact_prepositions[verb]
    if preposition then
        local target = statement:match("^" .. preposition .. "%s+(.+)$")
        if not target then return end
        local name, directive, message = target:match("^(.-)%s+и%s+(%S+)%s*(.*)$")
        if directive and thanks_verbs[fold(directive)] then
            local reason = message:match("^за%s+(.+)$") or message:match("^%S+%s+за%s+(.+)$")
            return name, reason, true
        end
        local first_word = target:match("^([^%s,]+)")
        if references[fold(first_word)] then return first_word end
        return
    end
    if not letter_verbs[verb] then return end
    local prefix, content = rest:match("^([^:]+):%s*(.*)$")
    if not prefix then prefix, content = rest:match("^(.-),%s+что%s+(.+)$") end
    if prefix then
        local recipient = prefix:gsub("^сообщение%s+", ""):gsub("^письмо%s+", "")
            :gsub("%s+сообщение%s*$", ""):gsub("%s+письмо%s*$", "")
        if not first_person[fold(trim(recipient))] then return recipient, content end
        return
    end
    local recipient, reason = thank_fields(statement)
    local name = recipient:match("^спасибо%s+(.+)$") or recipient:match("^(.-)%s+спасибо$")
        or recipient:match("^(.-)%s+благодарность$") or recipient:match("^благодарность%s+(.+)$")
    if name then return name, reason, true end
end

function negotiation.install(deps, api)
    local cm, state, actions, world = deps.cm, deps.state, deps.actions, deps.world
    local tr, live, report = api.tr, api.live, api.report
    local label_ruler = api.label_ruler or world.name_of
    local open, last_letter, sequence = {}, {}, 0
    local function save() if state.save then state.save() end end
    local function mail_store()
        if not state.data then return end
        state.data.ruler_correspondence=state.data.ruler_correspondence or {}
        local player=cm:get_local_faction_name(true)
        local all=state.data.ruler_correspondence
        all[player]=all[player] or {history={},pending={},serial=0}
        return all[player]
    end
    -- Saved requests cannot resume an in-flight bridge callback after reload.
    local interrupted=false
    for _,box in pairs(state.data and state.data.ruler_correspondence or {}) do
        for _,pending in pairs(box.pending or {}) do
            if pending.status=='awaiting' then pending.status='interrupted'; interrupted=true end
        end
    end
    if interrupted then save() end
    local function correspondence_context(key,target)
        local box=mail_store(); local lines={}
        if not box then return '' end
        for _,entry in ipairs(box.history) do
            if (entry.from==key or entry.to==key) and (not target or entry.from==target or entry.to==target) then
                lines[#lines+1]='Turn '..entry.turn..' | '..label_ruler(entry.from)..': '..entry.content
                    ..'\n'..label_ruler(entry.to)..': '..entry.reply
            end
        end
        while #lines>6 do table.remove(lines,1) end
        return table.concat(lines,'\n')
    end
    local function register_letter(deal)
        local box=mail_store()
        box.serial=(box.serial or 0)+1
        deal.mail={id=box.serial,status='awaiting'}
        box.pending[deal.key]=deal.mail
        save()
    end

    local function fresh(deal)
        local current=deal.campaign == state.data and deal.turn == cm:turn_number()
            and deal.player == cm:get_local_faction_name(true)
        if current and deal.kind=='letter' and deal.mail then
            local box=mail_store()
            return box and box.pending[deal.key]==deal.mail and deal.mail.status~='interrupted'
        end
        return current
    end

    local function order(key, text, player)
        text = without_courtesy(trim(text), deps.fold)
        local address, message = text:match("^([^,]+),%s+(.+)$")
        local addressed_verb = message and opening(message, deps.fold)
        if addressed_verb and (commission_verbs[addressed_verb] or letter_verbs[addressed_verb]
            or thanks_verbs[addressed_verb] or contact_prepositions[addressed_verb])
            and api.resolve_faction(address, player, key) == key then text = message end
        local verb, remaining = opening(text, deps.fold)
        if not verb then return end
        local function faction(raw) return raw and api.resolve_faction(trim(raw), player, key) end
        local addressee, content, thank = letter_fields(verb, remaining, deps.fold)
        if addressee then
            if references[deps.fold(trim(addressee))] then
                local previous = last_letter[key]
                if previous and fresh(previous) then
                    local name = label_ruler(previous.target)
                    if open[key] == previous then
                        return nil, tr("Correspondence with %s is already underway.", "Переписка с %s уже идёт."):format(name)
                    elseif previous.delivered then
                        return nil, tr("The exchange with %s has already finished.", "Обмен с %s уже завершён."):format(name)
                    end
                    return nil, tr("The previous exchange did not finish. Give a new assignment to try again.",
                        "Предыдущий обмен не завершился. Чтобы повторить попытку, сформулируй поручение заново.")
                end
                return nil, tr("Name the ruler who should receive the message.", "Назови правителя, которому нужно отправить сообщение.")
            end
            if not thank and trim(content or "") == "" then
                return nil, tr("Write the message after the colon.", "Добавь текст сообщения после двоеточия.")
            end
            local recipient = faction(addressee)
            if not recipient or recipient == key or recipient == player then
                return nil, tr("Name one other ruler to receive the message.", "Назови другого правителя, которому нужно доставить сообщение.")
            end
            return { kind = "letter", key = key, target = recipient, player = player, content = content, thank = thank }
        end
        if remaining:match("[?;\r\n]") then return end
        remaining = remaining:gsub("[.!]+$", "")
        local kind, target, from, to, first, second, cap, pact
        if verb == "договорись" or verb == "договоритесь" then
            local named, direction = remaining:match("^с (.-) о конфедерации%.%s*(.+)$")
            if named then
                local a, b = direction:match("^(.-) должен войти в (.+)$")
                if not a then a, b = direction:match("^(.-) должна войти в (.+)$") end
                kind, target, from, to = "union", faction(named), faction(a), faction(b)
            else
                local partner, budget = remaining:match("^о мире с ([^.]+)%.%s*(.+)$")
                if not partner then partner = remaining:match("^о мире с ([^.]+)$") end
                if partner then
                    kind, target = "peace", faction(partner)
                    cap = budget and unsigned(deps.fold(budget):match("^можешь предложить до ([%d ]+) золота$")) or 0
                    if budget and cap == 0 then
                        return nil, tr("Specify a positive gold limit.", "Укажи предел золотом, например «Можешь предложить до 5000 золота».")
                    end
                end
            end
        elseif verb == "прекрати" or verb == "прекратите" then
            local named = remaining:match("^войну с (.-) и заключите пакт о ненападении$")
            if not named then named = remaining:match("^войну с (.-) и заключи пакт о ненападении$") end
            if not named then named = remaining:match("^войну с (.+)$") else pact = true end
            if named then kind, target, cap = "peace", faction(named), 0 end
        elseif verb == "передай" or verb == "передайте" then
            local offered, subject, wanted = remaining:match("^(.-),%s*если (%S+) уступит тебе (.+)$")
            if not offered or (subject ~= "он" and subject ~= "она") then return end
            kind = "exchange"
            wanted = trim(wanted)
            for split in offered:gmatch("()%s+") do
                local other = faction(offered:sub(1, split - 1))
                if other and other ~= key and other ~= player then
                    local outgoing = api.resolve_region(trim(offered:sub(split)), key)
                    local incoming = api.resolve_region(wanted, other)
                    if outgoing and incoming then
                        if target and (target ~= other or first ~= outgoing or second ~= incoming) then
                            return nil, tr("Name both settlements and one recipient.", "Укажи два точных названия поселений и одного получателя.")
                        end
                        target, first, second = other, outgoing, incoming
                    end
                end
            end
        end
        if not kind then return end
        if not target or target == key or target == player
            or (kind == "union" and not ((from == key and to == target) or (from == target and to == key))) then
            return nil, tr("Identify the other faction and the exact terms.", "Уточни вторую фракцию и условия сделки.")
        end
        return { kind = kind, key = key, target = target, player = player, from = from, to = to,
            first = first, second = second, cap = cap, pact = pact }
    end

    local function active(key)
        local deal = open[key]
        if deal and (deal.campaign ~= state.data or (not fresh(deal) and deal.phase ~= "applying")) then
            if deal.listener then deps.core:remove_listener(deal.listener) end
            open[key], deal = nil, nil
        end
        return deal
    end

    local function busy(key)
        for actor in pairs(open) do
            local deal = active(actor)
            if deal and (deal.key == key or deal.target == key) then return true end
        end
        return false
    end

    local function eligible(deal)
        if not fresh(deal) or (deal.kind ~= "letter" and not api.direct()) or actions.blocked then
            return false, tr("This commission is no longer available.", "Это поручение больше недоступно.")
        end
        local first, second, player = live(deal.key), live(deal.target), live(deal.player)
        if not (first and second and player) or first:is_human() or second:is_human()
            or not first:is_vassal_of(player) then
            return false, tr("Address your active AI vassal.", "Обратись к действующему вассалу под управлением ИИ.")
        end
        if deal.kind == "letter" then return true end
        if deal.kind == "union" then
            if first:subculture() ~= second:subculture() or first:at_war_with(second) then
                return false, tr("Confederation requires peace and a shared subculture.", "Для конфедерации нужен мир и общая субкультура.")
            end
            return type(cm.force_confederation) == "function" and deps.core ~= nil,
                tr("Confederation is unavailable.", "Действие конфедерации недоступно.")
        end
        if deal.kind == "exchange" then
            if api.owner_of(deal.first) ~= deal.key or api.owner_of(deal.second) ~= deal.target then
                return false, tr("One of the settlements has changed hands.", "Одно из поселений сменило владельца.")
            end
            if first:at_war_with(second) then
                return false, tr("Both sides must be at peace to exchange settlements.", "Для обмена поселениями стороны должны заключить мир.")
            end
            return true
        end
        if not first:at_war_with(second) then
            return false, tr("The two factions are already at peace.", "Эти фракции уже находятся в мире.")
        end
        if deal.cap > (actions.max_payment or 100000) or (deal.gold or 0) > player:treasury() then
            return false, tr("The payment exceeds the available treasury or game limit.", "Платёж превышает доступную казну или предел сделки.")
        end
        return true
    end

    local function details(deal)
        local a, b = world.name_of(deal.key), world.name_of(deal.target)
        if deal.kind == "union" then
            return tr('Faction “%s” will join faction “%s”.','Фракция «%s» войдёт в состав фракции «%s».'):format(world.name_of(deal.from),world.name_of(deal.to))
        elseif deal.kind == "exchange" then
            return tr('%s gives %s to %s.','Фракция «%s» передаёт поселение «%s» фракции «%s».'):format(a,api.place_name(deal.first),b)
                ..'\n'..tr('%s gives %s to %s.','Фракция «%s» передаёт поселение «%s» фракции «%s».'):format(b,api.place_name(deal.second),a)
        end
        return tr('Peace between %s and %s.','Мир между фракциями «%s» и «%s».'):format(a,b)
            .. (deal.pact and tr(" Non-aggression pact.", " Пакт о ненападении.") or "")
    end

    local function conditions(deal)
        if deal.kind == "union" then
            return "Confederation: " .. world.name_of(deal.to) .. " absorbs " .. world.name_of(deal.from)
                .. ". " .. world.name_of(deal.from) .. " ceases to be independent."
        elseif deal.kind == "exchange" then
            return "Settlement exchange. " .. world.name_of(deal.key) .. " gives " .. api.place_name(deal.first)
                .. " to " .. world.name_of(deal.target) .. " in exchange for " .. api.place_name(deal.second) .. "."
        end
        return "End the war between " .. world.name_of(deal.key) .. " and " .. world.name_of(deal.target)
            .. (deal.pact and " and immediately sign a non-aggression pact." or ".")
            .. (deal.cap > 0 and " The player will pay the second party up to " .. deal.cap
                .. " gold if needed. Request the least you accept. This is the only permitted concession." or " No payment.")
    end

    local function conclude(deal, message, recipient)
        if deal.listener then
            deps.core:remove_listener(deal.listener)
            deal.listener = nil
        end
        if open[deal.key] == deal then open[deal.key] = nil end
        if deal.campaign==state.data and deal.mail and deal.mail.status=='awaiting' then
            deal.mail.status=deal.delivered and 'delivered' or 'failed'; save()
        end
        if deal.campaign == state.data then report(deal.key, message, recipient) end
        if deal.campaign==state.data and deps.ruler and deps.ruler.publish_status then
            deps.ruler.publish_status(nil,{busy=false,activity=message})
        end
    end

    local function attempt(method, ...)
        if type(cm[method]) ~= "function" then return false end
        local ok, result = pcall(cm[method], cm, ...)
        return ok and result ~= false
    end

    local function verify(deal, check, then_do)
        local ok, changed = pcall(check)
        if ok and changed then return then_do(true) end
        cm:callback(function()
            if open[deal.key] ~= deal then return end
            if deal.campaign ~= state.data then open[deal.key] = nil; return end
            local worked, confirmed = pcall(check)
            then_do(worked and confirmed == true)
        end, 1)
    end

    local function did_not_apply(deal)
        conclude(deal, tr("The game did not confirm the agreement.", "Игра не подтвердила исполнение сделки.") .. " · " .. details(deal))
    end

    local function apply_union(deal)
        local listener = "TalkHammerEnvoyConfederation" .. deal.id
        local confirmed
        deal.listener = listener
        deps.core:add_listener(listener, "FactionJoinsConfederation", function(context)
            return context:faction():name() == deal.from and context:confederation():name() == deal.to
        end, function() deal.listener, confirmed = nil, true end, false)
        attempt("force_confederation", deal.to, deal.from)
        verify(deal, function() return confirmed == true end, function(result)
            if result then conclude(deal, tr("Confederation concluded", "Конфедерация заключена") .. " · " .. details(deal))
            else did_not_apply(deal) end
        end)
    end

    local function pay(deal)
        if deal.gold == 0 then return true end
        local player, recipient = live(deal.player), live(deal.target)
        if not player or not recipient then return false end
        local before, funds = player:treasury(), recipient:treasury()
        if before < deal.gold then return false end
        attempt("treasury_mod", deal.player, -deal.gold)
        if player:treasury() ~= before - deal.gold then return false end
        attempt("treasury_mod", deal.target, deal.gold)
        if recipient:treasury() == funds + deal.gold then return true end
        if recipient:treasury() == funds then attempt("treasury_mod", deal.player, deal.gold) end
        return false
    end

    local function apply_peace(deal)
        local function at_peace()
            local a, b = live(deal.key), live(deal.target)
            return a and b and not a:at_war_with(b)
        end
        if deal.gold > 0 and type(cm.treasury_mod) ~= "function" then return did_not_apply(deal) end
        attempt("force_make_peace", deal.key, deal.target)
        verify(deal, at_peace, function(result)
            if not result then return did_not_apply(deal) end
            local message = tr("Peace concluded", "Мир заключён") .. " · " .. details(deal)
            if deal.gold > 0 then
                local paid = pay(deal)
                message = message .. " · " .. (paid and tr("Paid ", "Уплачено ") .. deal.gold
                    or tr("Payment could not be confirmed", "Платёж не подтверждён"))
            end
            if not deal.pact then return conclude(deal, message) end
            attempt("force_non_aggression_pact", deal.key, deal.target)
            verify(deal, function()
                local a, b = live(deal.key), live(deal.target)
                return a and b and a:non_aggression_pact_with(b) == true
            end, function(pact)
                conclude(deal, message .. " · " .. (pact and tr("Pact signed", "Пакт заключён")
                    or tr("Pact was not confirmed", "Пакт не подтверждён")))
            end)
        end)
    end

    local function apply_exchange(deal)
        attempt("transfer_region_to_faction", deal.first, deal.target)
        verify(deal, function() return api.owner_of(deal.first) == deal.target end, function(outgoing)
            if not outgoing then return did_not_apply(deal) end
            if api.owner_of(deal.second) == deal.target and live(deal.key) then
                attempt("transfer_region_to_faction", deal.second, deal.key)
            end
            verify(deal, function()
                return api.owner_of(deal.first) == deal.target and api.owner_of(deal.second) == deal.key
            end, function(exchanged)
                if exchanged then return conclude(deal, tr("Exchange completed", "Обмен завершён") .. " · " .. details(deal)) end
                if api.owner_of(deal.first) == deal.target and api.owner_of(deal.second) ~= deal.key and live(deal.key) then
                    attempt("transfer_region_to_faction", deal.first, deal.key)
                end
                verify(deal, function() return api.owner_of(deal.first) == deal.key end, function(restored)
                    conclude(deal, restored and tr("The game refused the exchange. The first settlement was returned.",
                        "Игра отклонила обмен. Первое поселение вернулось владельцу.")
                        or tr("The exchange was only partially completed. Check both owners.",
                            "Обмен исполнен частично. Проверь владельцев обоих поселений."))
                end)
            end)
        end)
    end

    local handlers = { union = apply_union, peace = apply_peace, exchange = apply_exchange }
    local function start_applying(deal)
        deal.phase = "applying"
        local ok = pcall(handlers[deal.kind], deal)
        if not ok then did_not_apply(deal) end
    end

    local function hear(deal, who, first_party)
        local phase = first_party and "envoy" or "recipient"
        deal.phase = phase
        local prompt = (first_party and "Your overlord asks you to serve as their envoy and give consent for your own faction."
            or world.name_of(deal.key) .. " sent an envoy on the player's behalf and agreed to the exact stated conditions.")
            .. "\n" .. conditions(deal)
            .. "\nDecide for your own faction only. Return accept only for the exact deal. "
            .. "Use counter for any additional condition, decline for refusal. No agreement has taken effect yet."
            .. ((first_party or deal.kind ~= "peace") and " Set gold to zero."
                or " Set gold to the required payment within the stated limit, zero if you accept with no payment.")
        local requested, sent = pcall(api.ask, who, prompt, function(line, decision)
            if active(deal.key) ~= deal or deal.phase ~= phase then return end
            if line and line ~= "" then report(deal.key, world.name_of(who) .. " · " .. line) end
            if not decision or decision.verdict ~= "accept" then
                return conclude(deal, tr("The envoy has no agreement from ", "Посланник не получил согласия от ") .. world.name_of(who))
            end
            local gold = decision.gold
            if type(gold) ~= "number" or gold ~= math.floor(gold) or gold < 0
                or gold > ((not first_party and deal.kind == "peace") and deal.cap or 0) then
                return conclude(deal, tr("The requested payment exceeds the approved terms.",
                    "Запрошенный платёж выходит за пределы поручения."))
            end
            deal.gold = gold
            local ok, reason = eligible(deal)
            if not ok then return conclude(deal, reason) end
            if first_party then return hear(deal, deal.target, false) end
            if api.occupied(deal.key, deal.turn) then
                return conclude(deal, tr("Another deal is already on the table.", "На столе уже есть другая сделка."))
            end
            if deal.kind == "exchange" then
                deal.phase = "confirm"
                report(deal.key, tr("Both sides agreed. Confirm the exchange on its card.",
                    "Обе стороны согласны. Подтверди обмен на карточке."))
            else
                start_applying(deal)
            end
        end)
        if (not requested or not sent) and active(deal.key) == deal and deal.phase == phase then
            conclude(deal, tr("The envoy could not contact the court.", "Посланнику не удалось связаться с двором."))
        end
    end

    local function correspond(deal, letter)
        local from, to = label_ruler(deal.key), label_ruler(deal.target)
        local turn_phase = letter and "letter_reply" or "letter_write"
        deal.phase = turn_phase
        local who, prompt
        if letter then
            who = deal.target
            prompt = "A diplomatic message addressed to you from " .. from .. ":\n" .. letter
                .. "\nAnswer each question directly with the information you know; admit uncertainty. Respond to each proposal with your position, reasons, objections or concrete counterterms."
                .. " You may accept in principle, counter, decline, or ask a specific clarification. Do not merely acknowledge a question or turn it into thanks."
                .. " Reply in your own voice addressed to the sending ruler. Set gold to zero."
                .. " This correspondence cannot conclude a treaty, spend money, or order a campaign action."
        else
            who = deal.key
            local assignment = deal.thank and ("Thank the recipient" .. (deal.content and (" for: " .. deal.content) or "."))
                or ("Convey the following message in your own words: " .. deal.content)
            prompt = "Your overlord asks you to address a diplomatic message to " .. to .. ". " .. assignment
                .. "\nIf you agree, return accept and write the message addressed to the recipient in line."
                .. " If you refuse, return decline and give the overlord your reason instead. Set gold to zero."
                .. " This correspondence cannot conclude a treaty or order a campaign action."
        end

        local previous=correspondence_context(deal.key,deal.target)
        if previous~='' then prompt=prompt..'\nPREVIOUS EXCHANGES (context only; this is a new player-authorized message):\n'..previous end
        local function reply(line, decision)
            if open[deal.key] ~= deal or deal.phase ~= turn_phase then return end
            if deal.mail and deal.mail.status~='awaiting' then return end
            local ok, reason = eligible(deal)
            if not ok then return conclude(deal, reason) end
            line = type(line) == "string" and trim(line:gsub("%s+", " ")) or ""
            if not decision or decision.gold ~= 0 or line == ""
                or (decision.verdict~='accept' and decision.verdict~='decline' and decision.verdict~='counter') then
                return conclude(deal, tr("The exchange could not be completed.", "Не удалось завершить обмен сообщениями."))
            end
            if not letter then
                if decision.verdict == "accept" then return correspond(deal, line) end
                return conclude(deal, tr("%s declined to send the message. %s", "Отказ от отправки. %s: %s"):format(from, line))
            end
            local exchange = tr("Correspondence between %s and %s", "Переписка между %s и %s"):format(from, to)
                .. "\n" .. from .. ": " .. letter .. "\n" .. to .. ": " .. line
            deal.delivered = true
            local box=mail_store()
            box.history[#box.history+1]={id=deal.mail.id,from=deal.key,to=deal.target,content=letter,reply=line,turn=deal.turn}
            while #box.history>40 do table.remove(box.history,1) end
            save()
            conclude(deal, exchange, deal.target)
        end
        local requested, sent = pcall(api.ask, who, prompt, reply, true)
        if not requested or not sent then reply() end
    end

    local function handle(key, text, player, turn)
        if not api.direct() then return false end
        local deal, why = order(key, text, player)
        if not deal then return why ~= nil, why end
        if busy(key) or busy(deal.target) or api.occupied(key, turn) then
            return true, tr("Resolve the current proposal first.", "Сначала заверши текущее поручение или сделку.")
        end
        deal.turn, deal.campaign = turn, state.data
        local ok, reason = eligible(deal)
        if not ok then return true, reason end
        sequence = sequence + 1
        deal.id = sequence
        open[key] = deal
        if deal.kind == "letter" then
            last_letter[key] = deal
            register_letter(deal)
            report(key, tr("Preparing a message for ", "Готовится сообщение для ") .. label_ruler(deal.target) .. ".")
            correspond(deal)
        else
            report(key, tr("Commission given · ", "Поручение принято к рассмотрению · ") .. details(deal))
            hear(deal, key, true)
        end
        return true
    end

    local function card(key)
        local deal = active(key)
        if not deal or deal.phase ~= "confirm" then return end
        return {
            kind = "settlement_exchange", expansion = true, print = "exchange|" .. deal.turn .. "|" .. deal.id,
            label = tr("ACCEPT EXCHANGE", "ПРИНЯТЬ ОБМЕН"), confirm = tr("CONFIRM EXCHANGE", "ПОДТВЕРДИТЬ ОБМЕН"),
            what = details(deal),
        }
    end

    local function settle(key, accept, confirmation)
        local deal = active(key)
        local spec = card(key)
        if not spec then return false, tr("The exchange has expired.", "Предложение об обмене уже снято.") end
        if not accept then
            open[key] = nil
            return true, tr("Exchange declined.", "Обмен отклонён.")
        end
        if confirmation ~= spec.print then
            return false, tr("Confirm the exchange on its card.", "Подтверди обмен кнопкой на карточке.")
        end
        local ok, why = eligible(deal)
        if not ok then open[key] = nil; return false, why end
        start_applying(deal)
        return true, tr("Applying the agreed exchange.", "Игра оформляет согласованный обмен.")
    end

    local function preview_union(key, from, to)
        local player=cm:get_local_faction_name(true)
        if type(from)~='string' or type(to)~='string' or from==to or from==player or to==player
            or (from~=key and to~=key) then
            return nil,tr('Identify both factions and which one joins.', 'Уточни обе фракции и кто к кому присоединяется.')
        end
        local target=from==key and to or from
        local deal={kind='union',key=key,target=target,from=from,to=to,player=player,
            turn=cm:turn_number(),campaign=state.data}
        if busy(key) or busy(target) or api.occupied(key,deal.turn) then
            return nil,tr('Resolve the current commission first.', 'Сначала заверши текущее поручение или сделку.')
        end
        local ok,why=eligible(deal)
        if not ok then return nil,why end
        return deal
    end
    local function submit_union(key,from,to)
        local deal,why=preview_union(key,from,to)
        if not deal then return nil,why end
        sequence=sequence+1; deal.id=sequence; open[key]=deal
        report(key,tr('Waiting for a reply from ', 'Ожидаем ответ правителя фракции ')..world.name_of(deal.target)..'.')
        hear(deal,deal.target,false)
        return true
    end
    local function preview_letter(key,target,content)
        local player=cm:get_local_faction_name(true)
        if type(target)~='string' or target==key or target==player or type(content)~='string'
            or not content:match('%S') or #content>12000 then
            return nil,tr('Specify another ruler and a message of at most 12000 bytes.',
                'Укажи другого правителя и содержание письма длиной до 12000 байт.')
        end
        local deal={kind='letter',key=key,target=target,content=content,player=player,
            turn=cm:turn_number(),campaign=state.data}
        if busy(key) or busy(target) or api.occupied(key,deal.turn) then
            return nil,tr('Resolve the current commission first.','Сначала заверши текущее поручение или сделку.')
        end
        local ok,why=eligible(deal)
        if not ok then return nil,why end
        return deal
    end
    local function submit_letter(key,target,content)
        local deal,why=preview_letter(key,target,content)
        if not deal then return nil,why end
        sequence=sequence+1; deal.id=sequence; open[key]=deal; last_letter[key]=deal
        register_letter(deal)
        -- The normal dialogue already obtained this sender's consent and authored the letter.
        correspond(deal,content)
        return true
    end
    local function status(key)
        local deal=active(key)
        if deal then return {busy=true,activity=tr('Waiting for a reply from ','Ожидаем ответ правителя фракции ')..world.name_of(deal.target)..'.'} end
        return {busy=false,activity='idle'}
    end
    return { handle = handle, card = card, settle = settle, busy = busy,
        preview_union=preview_union,submit_union=submit_union,status=status,
        preview_letter=preview_letter,submit_letter=submit_letter,correspondence_context=correspondence_context }
end

return negotiation
