local source = ...
local create = dofile('host-audience.lua')
local price, owner, ready, blocked, rankings, quotes = 2250, 'dwarfs', true, false, 0, 0
local region = { name = function() return 'karaz' end,
    is_null_interface = function() return false end, is_abandoned = function() return false end,
    owning_faction = function() return { name = function() return owner end } end }
local factions = {}
for _, key in ipairs({'greenskins', 'player', 'dwarfs'}) do
    factions[key] = { is_null_interface = function() return false end, is_dead = function() return false end,
        at_war_with = function(_, other) return other == factions.dwarfs end,
        has_home_region = function() return true end, home_region = function() return region end }
end
local rec = {}
local service = create({
    cm = { get_faction = function(_, key) return factions[key] end,
        get_region = function() return region end, turn_number = function() return 21 end },
    armies = { rank = function() rankings = rankings + 1; return {}, ready and {} or nil end,
        asked_marches = function() return {} end,
        weigh = function(_, _, _, _, _, _, _, score)
            assert(score == 19)
            quotes = quotes + 1
            return { stance = price == 0 and 'free' or 'price', price = price }
        end, deliver_paid = function() end },
    ruler = {}, state = { faction = function() return rec end, offer = function() return rec.offer end,
        set_offer = function(_, treaty, amount, turn, against)
            rec.offer = { treaty = treaty, amount = amount, turn = turn, against = against }
            return rec.offer
        end, save = function() end, clear_offer = function() rec.offer = nil end },
    actions = setmetatable({}, { __index = function() return blocked end }),
    region_label = function() return 'Караз-а-Карак' end,
    regard = function() return 19 end, russian = function() return true end,
})
local me, meta = { key = 'player', turn = 21 }, { kind = 'fight', against = 'dwarfs' }
local text = assert(service.offer('greenskins', me, meta))
assert(text:find('2250', 1, true) and text:find('Караз-а-Карак', 1, true))
assert(rec.offer.amount == 2250 and rec.offer.place == 'karaz' and quotes == 1)
price = 0
assert(service.valid('greenskins', me, rec.offer) and rec.offer.amount == 2250 and quotes == 1,
    'Accepting rechecks the target and army but never recalculates the agreed price')
assert(service.offer('greenskins', me, meta):find('2250', 1, true) and quotes == 1,
    'Repeated audience reuses the visible terms')
owner = 'player'
assert(not service.valid('greenskins', me, rec.offer) and rankings == 3,
    'A change in ownership invalidates the offer before dispatch or pricing')
owner = 'dwarfs'
rec.offer = nil
assert(service.offer('greenskins', me, meta):find('бесплатно', 1, true) and rec.offer.amount == 0)
price = 2250
assert(service.valid('greenskins', me, rec.offer) and rec.offer.amount == 0 and quotes == 2)
ready = false
assert(not service.valid('greenskins', me, rec.offer), 'An unavailable army invalidates the offer')
rec.offer = nil
assert(not service.offer('greenskins', me, meta):find('бесплатно', 1, true) and not rec.offer and quotes == 2,
    'No eligible army means no offer and no price')
ready = true
service.offer('greenskins', me, meta)
blocked = true
assert(not service.valid('greenskins', me, rec.offer))
blocked = false
assert(not service.valid('greenskins', { key = 'player', turn = 22 }, rec.offer))
rec.offer = { treaty = 'trade' }
service.offer('greenskins', me, meta)
assert(rec.offer.treaty == 'trade', 'An existing unrelated offer is preserved')

if source then
    local entry = assert(source:match('(if event_name == "Audience" and opts%.meta.-)\nlog%(faction_key %.%. " reacts'))
    local run = assert(loadstring('return function(event_name,opts,ruler,state,me,them,faction_key,reason,add_transcript) '
        ..entry..' return "stock" end'))()
    rec.offer, price = nil, 2250
    local shown
    local ruler = { expansion_host_audience = function() return service end,
        expansion_host_show = function(_, _, line) shown = line end }
    local state = { faction = function() return rec end }
    assert(run('Audience', {meta = meta}, ruler, state, me, {}, 'greenskins', 'audience', function() end) == nil)
    assert(shown:find('2250',1,true) and rec.offer.amount == 2250 and rec.subject_turn == 21)
    assert(run('Audience', {meta = {kind = 'peace'}}, ruler, state, me, {}, 'greenskins', 'audience', function() end) == 'stock')
end
print('Host audience: fixed paid and free quotes, live checks, expiry and existing offers passed')
