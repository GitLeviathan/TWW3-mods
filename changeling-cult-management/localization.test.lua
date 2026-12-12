local environment = setmetatable({}, {__index=_G})
local localisation = setfenv(assert(loadfile("localization.lua")), environment)()
assert(localisation.text("Управление культами") == "Cult management", "Missing common must fall back to English")
environment.common = {get_localised_string=function() error("not ready") end}
assert(localisation.text("Пресет сохранён.") == "Preset saved.")
environment.common.get_localised_string = function(key)
    if key == "factions_screen_name_wh3_main_ksl_the_ice_court" then return "Ледяной Двор" end
    return key
end
assert(localisation.text("Управление культами") == "Управление культами", "Retry when common becomes ready")
environment.common.get_localised_string = function(key)
    if key == "uied_component_texts_localised_string_tx_total_attitude_NewState_Text_5c0047" then return "Общий уровень отношения:" end
    return key
end
assert(localisation.text("Пресет сохранён.") == "Пресет сохранён.")
for _, value in ipairs({"The Ice Court", "Cour de glace", "冰雪宫廷", "Ледяной Дворец", ""}) do
    environment.common.get_localised_string = function() return value end
    assert(localisation.text("Пресет сохранён.") == "Preset saved.", "Only exact vanilla Russian fingerprints select Russian")
end
assert(localisation.text("custom settlement name") == "custom settlement name")
print("Cult management locale readiness, exact RU fingerprints and EN fallback passed")
