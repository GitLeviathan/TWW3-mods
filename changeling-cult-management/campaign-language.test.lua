-- Reuse the complete Russian gameplay fixture before checking English UI output.
local fixture = dofile("campaign.test.lua")
local env,ui,click = fixture.env,fixture.ui,fixture.click
env.common = nil
click("gold")
assert(ui("title").text == "Cult management")
assert(ui("gold").text == "Income" and ui("books").text == "Grimoires")
assert(ui("faction").text == "The Deceivers")
assert(ui("review").text == "Review queue")
assert(ui("balance").text:find("cult supplies",1,true))
assert(ui("books_lane_heading").text:find("Symbiotic",1,true))
assert(ui("books_lane_heading").tooltip == "By payback, then cost.")
click("heading_effect")
assert(ui("filter_label_1").text == "Gold per turn")
assert(ui("filter_label_2").text == "Payback")
assert(ui("filter_option_1_1").text == "Any")
assert(ui("filter_option_1_2").text == "100+")
assert(ui("filter_option_2_2").text == "up to 1 turn")
click("filter_done")
fixture.job("wei",1300,"wh3_dlc24_tze_the_changeling_income_symbiotic_2")
env.native.building_state = function() return {present={gold=true},pending={}} end
fixture.rescan() -- Missing common must also be safe when fetching native names.
assert(ui("books_lane_building1").text:find("Income",1,true))
assert(ui("books_lane_gain1").text:find("gold/turn",1,true))
assert(ui("books_lane_price1").tooltip:find("supplies\nDuration:",1,true))
env.common = {get_localised_string=function(key)
    if key=="regions_onscreen_wei" then return "Доход" end
    if key=="factions_screen_name_wh3_main_ksl_the_ice_court" then return "The Ice Court" end
    return key
end}
fixture.rescan()
assert(ui("books_lane_place1").text == "Доход", "Native names must not pass through the custom dictionary")
click("books_lane_pick1")
assert(ui("total").text == "Total   1000 gold · 10 supplies")
assert(ui("queue_items").text:find("Доход",1,true))
click("review")
assert(ui("queue_title").text == "Confirm jobs" and ui("review").text == "Queue jobs")
click("clear")
click("preset")
assert(ui("preset_heading").text == "Building preset")
assert(ui("preset_label1").text:find("Symbiotic\nincome",1,true))
assert(ui("preset_offer").text:find("Cults listed:",1,true))
click("preset_slot2")
assert(ui("picker_hint").text == "Choose a building for slot 2")
assert(ui("picker_clear").text == "Leave empty")
assert(ui("preset_option2").tooltip == "Income · symbiotic I")
click("preset_option2")
click("preset_save")
assert(ui("feedback").text == "Choose only one building from each category.")
env.common.get_localised_string = function(key)
    if key=="factions_screen_name_wh3_main_ksl_the_ice_court" then return "Ледяной Двор" end
    return key
end
click("gold")
assert(ui("title").text == "Управление культами" and ui("gold").text == "Доход", "Russian remains available after early English fallback")
print("Cult management English controls, filters, queue, preset, errors, native names and runtime Russian recovery passed")
