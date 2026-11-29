local directory = (... or ".") .. "/"
local gifts = assert(loadfile(directory .. "settlement-gifts.lua"))()
local influence = assert(loadfile(directory .. "vassal-influence.lua"))()
local protect_output = assert(loadfile(directory .. "protected-output.lua"))()
local natural = assert(loadfile(directory .. "natural-gifts.lua"))()
local normal_output, fallback_output
local game_environment = { out = setmetatable({}, {__call = function(_, message) normal_output = message end}) }
local safe_out, module_environment = protect_output(game_environment, function(why, message)
    assert(why:find("attempt to perform arithmetic on a string value", 1, true))
    fallback_output = message
end)
safe_out("normal request")
assert(normal_output == "normal request")
game_environment.out = function() error("attempt to perform arithmetic on a string value") end
assert(pcall(module_environment.out, "queued after logger failure"))
assert(fallback_output == "queued after logger failure")
module_environment.TALKHAMMER_U8 = {}
assert(module_environment.TALKHAMMER_U8 == game_environment.TALKHAMMER_U8)
local names = { player = "Обманщики", sisters = "Сёстры Сумерек", kislev = "Ледяной двор", malus = "Хаг Греф",
    har_ganeth = "Хар Ганет" }
local cities = { faraway = "Дальняя гавань", home = "Свой город", grond = "Гронд" }
local current_turn, moves, stock_accepts, stock_cases = 80, 0, 0, 0
local confederations, war, player_vassal = 0, false, true
local city_owners = { faraway = "sisters", home = "player" }
local faction_records, region_records, dead = {}, {}, {}
local human = {player = true}
local notes = {}
local listeners = {}
local scheduled
local async_transfer = false
local gift_to_record, recorded_gifts = nil, {}
local track_calls = 0

local function list(entries)
    return {
        num_items = function() return #entries end,
        item_at = function(_, index) return entries[index + 1] end,
    }
end

for key in pairs(names) do
    faction_records[key] = {
        is_null_interface = function() return false end,
        is_dead = function() return dead[key] == true end,
        is_human = function() return human[key] == true end,
        is_vassal_of = function(_, other) return key == "sisters" and other:name() == "player" and player_vassal end,
        at_war_with = function() return war end,
        subculture = function() return (key == "sisters" or key == "malus") and "elves" or key end,
        was_confederated = function() return dead[key] == "confederated" end,
        faction_leader = function()
            return { is_null_interface = function() return key ~= "har_ganeth" end,
                character_subtype_key = function() return "wh2_dlc10_def_crone_hellebron" end }
        end,
        name = function() return key end,
        region_list = function()
            local entries = {}
            for region, owner in pairs(city_owners) do
                if owner == key then entries[#entries + 1] = region_records[region] end
            end
            return list(entries)
        end,
    }
end
for key in pairs(cities) do
    region_records[key] = {
        name = function() return key end,
        is_null_interface = function() return false end,
        owning_faction = function() return faction_records[city_owners[key]] end,
    }
end

local ruler = {
    counterpart = "sisters",
    table_action = function() return nil end,
    ledger_text = function() return "Старый дар · Сёстры Сумерек → Дальняя гавань → Ледяной двор", "vanilla card" end,
    settle = function() stock_accepts = stock_accepts + 1; return true, "stock" end,
    show_conversation = function() stock_cases = stock_cases + 1 end,
    publish_status = function() end,
}
local picked_request
ruler.talk_to = function(key, line, selection)
    picked_request = {key = key, line = line, selection = selection}
end
local cm = {
    get_faction = function(_, key) return faction_records[key] end,
    get_region = function(_, key) return region_records[key] end,
    get_local_faction_name = function() return "player" end,
    turn_number = function() return current_turn end,
    transfer_region_to_faction = function(_, region, receiver)
        assert(gift_to_record and gift_to_record.region == region and gift_to_record.to == receiver)
        moves = moves + 1
        if not async_transfer then city_owners[region] = receiver end
    end,
    callback = function(_, action) scheduled = action end,
    force_confederation = function(_, absorber, absorbed)
        assert(absorber == "malus" and absorbed == "sisters")
        confederations = confederations + 1
        dead[absorbed] = "confederated"
        for key, listener in pairs(listeners) do
            local context = {
                faction = function() return faction_records[absorbed] end,
                confederation = function() return faction_records.kislev end,
            }
            assert(not listener.condition(context))
            context.confederation = function() return faction_records[absorber] end
            assert(listener.condition(context))
            listener.received()
            listeners[key] = nil
        end
    end,
}
local deps = {
    cm = cm, ruler = ruler,
    core = { add_listener = function(_, key, event, condition, received)
        assert(event == "FactionJoinsConfederation")
        listeners[key] = {condition = condition, received = received}
    end, remove_listener = function(_, key) listeners[key] = nil end },
    state = { data = {}, remember = function(_, _, text) notes[#notes + 1] = text end },
    world = { keys = {"player", "sisters", "kislev", "malus"}, name_of = function(key) return names[key] end,
        leader_name = function(key) if key == "har_ganeth" then return "Ведьма Хеллеброн" end end },
    actions = { blocked = false },
    chronicle = {
        begin_settlement_gift = function(gift)
            assert(not gift_to_record and city_owners[gift.region] == gift.from)
            gift_to_record = gift
            track_calls = track_calls + 1
        end,
        finish_settlement_gift = function(gift, confirmed)
            assert(gift_to_record == gift)
            if confirmed then
                assert(city_owners[gift.region] == gift.to)
                recorded_gifts[#recorded_gifts + 1] = gift
            end
            gift_to_record = nil
        end,
    },
    localise = function(key) return cities[key:match("^regions_onscreen_(.+)$")] end,
    fold = function(text) return (text:gsub("[A-Z]", string.lower)) end,
    language = function() return "ru" end,
    transcript = function() end,
    influence = influence,
    natural = natural,
    words = function(text)
        local result = {}
        text = text:gsub("Г", "г"):gsub("Х", "х"):gsub("П", "п"):gsub("В", "в"):gsub("ё", "е")
        text = text:gsub("[A-Z]", string.lower)
        for word in text:gmatch("[^%s%p]+") do result[#result + 1] = word end
        return result
    end,
}
local controller = gifts.install(deps)
assert(#ruler.gift_choices("sisters") == 2)
assert(#ruler.gift_choices("sisters", "home") == 1)
assert(ruler.gift_choices("sisters", "home")[1].key == "sisters")
ruler.offer_settlement_gift("sisters", "faraway", "kislev")
assert(picked_request.key == "sisters" and picked_request.selection.recipient == "kislev")
assert(picked_request.line:find("Дальняя гавань", 1, true) and not picked_request.line:find("faraway", 1, true))
local picked = assert(controller.prepare("sisters", "Обычная реплика", "player", current_turn, picked_request.selection))
assert(picked.region == "faraway" and picked.to == "kislev")
local sentence = 'Передайте поселение «Дальняя гавань» в дар фракции «Ледяной двор».'
local function prepare(text)
    local deal, reason = controller.prepare("sisters", text or sentence, "player", current_turn)
    assert(deal, reason)
    return deal
end
local function offer()
    local deal = prepare()
    assert(controller.finish(deal, { line = "Согласны при вашем подтверждении.", gift_agreed = true }))
    local card = assert(ruler.table_action("sisters", current_turn))
    assert(card.kind == "settlement_gift")
    return card
end
local function accept(card)
    return ruler.settle("sisters", true, {turn = current_turn}, card.print)
end

assert(controller.prepare("sisters", "Как поживает Ледяной двор?", "player", current_turn) == nil)
assert(controller.prepare("sisters", 'Благодарю за «приветствие» и «ответ».', "player", current_turn) == nil)
assert(ruler.settle("sisters", true, {turn = current_turn}))
assert(stock_accepts == 1)
local donor = prepare()
assert(donor.from == "sisters" and donor.to == "kislev" and donor.region == "faraway")
local plain = prepare('дар: Дальняя гавань -> Ледяной двор')
assert(plain.region == donor.region and plain.to == donor.to)
donor = plain
assert(controller.prompt(donor):find("Дальняя гавань", 1, true))
local base_schema = { json_schema = { schema = {
    properties = { action = { enum = {"none", "gift_gold"} } }, required = {"action"},
} } }
local changed = controller.schema(base_schema, donor)
assert(changed.json_schema.schema.properties.gift_agreed.type == "boolean")
assert(changed.json_schema.schema.properties.action.enum[2] == nil)
assert(base_schema.json_schema.schema.properties.action.enum[2] == "gift_gold")
controller.finish(donor, {line = "Отказываюсь.", gift_agreed = false})
assert(moves == 0 and ruler.table_action("sisters", current_turn) == nil)
deps.world.keys = {"sisters", "kislev", "malus"}
local landless = prepare("[дар: Дальняя гавань -> Обманщики]")
assert(landless.from == "sisters" and landless.to == "player")
controller.finish(landless, {line = "Отказываюсь.", gift_agreed = false})
human.sisters = true
local human_gift, human_reason = controller.prepare("sisters", sentence, "player", current_turn)
assert(not human_gift and human_reason)
human.sisters = false

local card = offer()
local log, ledger = ruler.ledger_text("sisters", nil, true)
assert(ledger:find("Поселение: Дальняя гавань\nДаритель: Сёстры Сумерек\nПолучатель: Ледяной двор", 1, true))
assert(not log:find("→", 1, true) and log:find("Дальняя гавань", 1, true), "Old notes must remain readable")
assert(not notes[#notes]:find("→", 1, true), "New gift notes must not use the overlapping glyph")
assert(not ruler.settle("sisters", true, {turn = current_turn}))
assert(moves == 0)
assert(not accept({print = "settlement_gift|different"}))
assert(accept(card))
assert(moves == 1 and city_owners.faraway == "kislev")
assert(#recorded_gifts == 1 and recorded_gifts[1].from == "sisters" and recorded_gifts[1].to == "kislev")
assert(not accept(card) and moves == 1)

city_owners.faraway = "sisters"
card = offer()
city_owners.faraway = "player"
assert(not accept(card) and moves == 1)
city_owners.faraway = "sisters"
card = offer()
dead.kislev = true
assert(not accept(card) and moves == 1)
dead.kislev = false

card = offer()
current_turn = current_turn + 1
assert(not accept(card) and ruler.table_action("sisters", current_turn) == nil and moves == 1)
card = offer()
deps.state.data = {}
assert(not accept(card) and moves == 1)

card = offer()
assert(ruler.settle("sisters", false, {turn = current_turn}))
assert(not accept(card) and moves == 1)
card = offer()
deps.actions.blocked = true
assert(not accept(card) and moves == 1)
deps.actions.blocked = false
assert(ruler.settle("sisters", false, {turn = current_turn}))

local outgoing = prepare('[дар: Свой город -> Сёстры Сумерек]')
assert(outgoing.from == "player" and outgoing.to == "sisters")
local wrong, reason = controller.prepare("sisters", '[дар: Свой город -> Ледяной двор]', "player", current_turn)
assert(not wrong and reason)

async_transfer = true
card = offer()
assert(accept(card) and moves == 2 and scheduled)
assert(#recorded_gifts == 1 and gift_to_record, "An unfinished transfer must not become a gift in the chronicle")
assert(not accept(card) and moves == 2)
city_owners.faraway = "kislev"
scheduled()
assert(notes[#notes]:find("передано", 1, true))
assert(#recorded_gifts == 2 and not gift_to_record)
city_owners.faraway = "sisters"
card = offer()
assert(accept(card) and moves == 3)
scheduled()
assert(notes[#notes]:find("не подтвердила", 1, true) and city_owners.faraway == "sisters")
assert(#recorded_gifts == 2 and not gift_to_record and track_calls == 3)
assert(stock_cases > 0)

local influence_text = "[конфедерация: Сёстры Сумерек -> Хаг Греф] Поддерживаю это соглашение."
local plain_influence = "конфедерация: Сёстры Сумерек -> Хаг Греф"
local function influence_with(key, agree)
    ruler.counterpart = key
    local deal, reason = controller.prepare(key, influence_text, "player", current_turn)
    assert(deal, reason)
    assert(deal.from == "sisters" and deal.to == "malus")
    assert(controller.finish(deal, {line = "Ответ.", influence_agreed = agree}))
end
war = true
local invalid, message = controller.prepare("sisters", influence_text, "player", current_turn)
assert(not invalid and message)
war = false
player_vassal = false
invalid, message = controller.prepare("malus", influence_text, "player", current_turn)
assert(not invalid and message)
player_vassal = true
local parsed_influence = assert(controller.prepare("sisters", plain_influence, "player", current_turn))
assert(parsed_influence.to == "malus")
influence_with("malus", true)
assert(not ruler.table_action("malus", current_turn))
influence_with("sisters", false)
assert(not ruler.table_action("sisters", current_turn) and confederations == 0)
current_turn = current_turn + 1
local background = assert(controller.prepare("sisters", influence_text, "player", current_turn))
ruler.counterpart = "malus"
assert(controller.finish(background, {line = "Согласна.", influence_agreed = true}))
assert(not ruler.table_action("sisters", current_turn))
influence_with("malus", true)
local confederation = assert(ruler.table_action("malus", current_turn))
assert(confederation.kind == "vassal_confederation")
assert(not ruler.settle("malus", true, {turn = current_turn}))
assert(confederations == 0)
war = true
assert(not ruler.settle("malus", true, {turn = current_turn}, confederation.print))
assert(confederations == 0)
war = false
influence_with("malus", true)
confederation = assert(ruler.table_action("malus", current_turn))
assert(ruler.settle("malus", true, {turn = current_turn}, confederation.print))
assert(confederations == 1)
assert(not ruler.settle("malus", true, {turn = current_turn}, confederation.print))

dead.sisters = false
deps.world.keys[#deps.world.keys + 1] = "har_ganeth"
ruler.counterpart = "sisters"
city_owners.grond = "sisters"
async_transfer = false
local instruction = "передай своё поселение Гронд ведьме Хелеброн"
local original_moves = moves
assert(controller.prepare("sisters", instruction .. "?", "player", current_turn) == nil)
assert(controller.prepare("sisters", instruction .. " или Хаг Греф", "player", current_turn) == nil)
assert(controller.prepare("sisters", instruction .. " если она заплатит", "player", current_turn) == nil)
assert(controller.prepare("sisters", "Передай привет ведьме Хелеброн", "player", current_turn) == nil)
local unknown, why_unknown = controller.prepare("sisters", "Передай поселение Гронд незнакомцу", "player", current_turn)
assert(not unknown and why_unknown:find("Кому передать", 1, true))
local leader_name = deps.world.leader_name
deps.world.leader_name = function(key)
    if key == "malus" then return "Ведьма Хелеброн" end
    return leader_name(key)
end
local ambiguous, why_ambiguous = controller.prepare("sisters", instruction, "player", current_turn)
assert(not ambiguous and why_ambiguous:find("Кому передать", 1, true))
deps.world.leader_name = leader_name
local order = prepare(instruction)
assert(order.automatic and order.region == "grond" and order.to == "har_ganeth" and order.from == "sisters")
assert(controller.finish(order, { line = "Прошу оплаты.", gift_agreed = false }))
assert(moves == original_moves and not ruler.table_action("sisters", current_turn))
order = prepare(instruction)
city_owners.grond = "player"
assert(controller.finish(order, { line = "Согласна.", gift_agreed = true }))
assert(moves == original_moves and city_owners.grond == "player")
local missing, why_missing = controller.prepare("sisters", instruction, "player", current_turn)
assert(not missing and why_missing)
city_owners.grond = "sisters"
order = prepare(instruction)
assert(controller.finish(order, { line = "Согласна.", gift_agreed = true }))
assert(moves == original_moves + 1 and city_owners.grond == "har_ganeth")
assert(not ruler.table_action("sisters", current_turn))
assert(not controller.finish(order, { line = "Повтор.", gift_agreed = true }))
assert(moves == original_moves + 1)

-- A renamed character still resolves by their current subtype, and both courts keep the exchange.
names.morathi = "Культ удовольствий"
faction_records.morathi = {
    is_null_interface = function() return false end, is_dead = function() return false end,
    is_human = function() return false end,
    faction_leader = function()
        return { is_null_interface = function() return false end,
            character_subtype_key = function() return "wh2_main_def_morathi" end }
    end,
}
deps.world.keys[#deps.world.keys + 1] = "morathi"
deps.world.leader_name = function(key) return key == "morathi" and "Whorathi" or leader_name(key) end
local history, news, replies = {}, {}, {}
deps.state.remember = function(key, _, line)
    history[key] = history[key] or {}
    history[key][#history[key] + 1] = line
end
ruler.news_add = function(_, text, _, keys) news[#news + 1] = { text = text, keys = keys } end
deps.ask_envoy = function(who, _, receive)
    replies[#replies + 1] = { who = who, receive = receive }
    return true
end
deps.negotiation = assert(loadfile(directory .. "negotiation.lua"))()
local diplomacy = gifts.install(deps)
assert(diplomacy.handle("sisters", "поблагодарите Морати за Гронд", "player", current_turn))
assert(replies[1].who == "sisters")
replies[1].receive("Благодарим за Гронд.", { verdict = "accept", gold = 0 })
assert(replies[2].who == "morathi")
replies[2].receive("Приму вашу благодарность.", { verdict = "accept", gold = 0 })
for _, key in ipairs({ "sisters", "morathi" }) do
    local transcript = table.concat(history[key], "\n")
    assert(transcript:find("Благодарим за Гронд.", 1, true) and transcript:find("Приму вашу благодарность.", 1, true))
end
assert(news[#news].keys[1] == "sisters" and news[#news].keys[2] == "morathi" and moves == original_moves + 1)
print("Natural gift: named ruler, ambiguity, refusal, stale ownership, and single automatic transfer passed")
print("Settlement gifts: consent, confirmation, live ownership, expiry, and delayed transfer passed")
print("Vassal influence: both parties, refusal, eligibility, direction, and confirmation passed")
print("Correspondence: renamed recipient, shared court histories, and one result in the news passed")
-- Exercise the actual expansion surface consumed by the patched normal dialogue.
deps.conversational=dofile('conversational-envoys.lua')
deps.json={encode=function(payload) assert(payload.current_message); return 'current commission context' end}
deps.world.keys={'player','sisters','malus'}
dead.sisters=nil; dead.malus=nil; player_vassal=true; war=false
ruler.expansion_mask_active=function() return false end
local integrated=gifts.install(deps)
local format={json_schema={schema={type='object',properties={action={type='string'}},required={'action'}}}}
local extended=integrated.schema(format)
assert(extended.json_schema.schema.properties.commission and not format.json_schema.schema.properties.commission)
local token=assert(integrated.prepare_conversation('sisters','Предложи ему конфедерацию','player',current_turn))
assert(integrated.context('sisters'):find('current commission context',1,true))
assert(not integrated.context('sisters',{}):find('current commission context',1,true),'Gift requests must not receive incompatible commission schema instructions')
assert(integrated.finish_conversation(token,{line='Ты хочешь присоединить Хаг Греф к нам?',commission={stage='clarify',from='malus',to='sisters'}}))
local confirm=assert(integrated.prepare_conversation('sisters','Да','player',current_turn))
local previous=#replies
assert(integrated.finish_conversation(confirm,{line='Согласны принять их.',commission={stage='accept',from='malus',to='sisters'}}))
assert(#replies==previous+1 and replies[#replies].who=='malus')
replies[#replies].receive('Отказываюсь.',{verdict='decline',gold=0})
assert(not integrated.finish_conversation(nil,{line='Ordinary reply'}))
print('Normal dialogue integration: schema, context, clarification and single recipient request passed')
