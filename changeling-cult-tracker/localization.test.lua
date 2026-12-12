-- Isolated detector checks complement the full RU/EN rendering regression.
local source=assert(io.open("changeling_cult_tracker.lua")):read("*a")
local helper=assert(source:match("^(.-)local faction_key"))
local text=assert(loadstring(helper.."return tr"))()
common=nil;assert(text("русский","English")=="English")
common={};assert(text("русский","English")=="English")
common.get_localised_string=function()error("not ready")end
assert(text("русский","English")=="English")
common.get_localised_string=function(key)return key end
assert(text("русский","English")=="English")
common.get_localised_string=function(key)if key=="factions_screen_name_wh3_main_ksl_the_ice_court" then return "Ледяной Двор" end return key end
assert(text("русский","English")=="русский","Recover from an unavailable load-time API")
common.get_localised_string=function(key)if key=="uied_component_texts_localised_string_tx_total_attitude_NewState_Text_5c0047" then return "Общий уровень отношения:" end return key end
assert(text("русский","English")=="русский","Support second known vanilla fingerprint")
common.get_localised_string=function()return "The Ice Court"end
assert(text("русский","English")=="English")
print("Tracker locale fallback and retry tests passed")

local prefix=assert(source:match("^(.-)local function expansion_targets"))
local settlement=assert(loadstring(prefix.."return settlement_name"))()
local region={name=function()return "hidden_internal_key"end}
common=nil;assert(settlement(region)=="Nearby settlement")
common={get_localised_string=function()error("not ready")end};assert(settlement(region)=="Nearby settlement")
common={get_localised_string=function(key)
    if key=="factions_screen_name_wh3_main_ksl_the_ice_court" then return "Ледяной Двор" end
    return key
end};assert(settlement(region)=="Соседнее поселение")
common.get_localised_string=function(key)if key=="regions_onscreen_hidden_internal_key" then return "Custom settlement name" end return key end
assert(settlement(region)=="Custom settlement name","Never translate native or modded settlement names")
