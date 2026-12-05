-- Undamaged building effects from the installed campaign DB. Spread is in percentage points.
local prefix = "wh3_dlc24_tze_the_changeling_"
-- First levels from the Changeling cult's permitted building chains, with their faction icons.
local starters = {
    {"growth_symbiotic_1", "books", "tze_the_changeling_growth_symbiotic", "Симбиоз · гримуары"},
    {"income_symbiotic_1", "gold", "tze_the_changeling_income_symbiotic", "Симбиоз · доход"},
    {"expansion_symbiotic_1", "spread", "tze_the_changeling_expansion_symbiotic", "Симбиоз · распространение"},
    {"diplomacy_symbiotic_1", "diplomacy", "tze_the_changeling_diplomacy_symbiotic", "Симбиоз · дипломатия"},
    {"raise_army_symbiotic_1", "consume", "tze_the_changeling_raise_army_symbiotic", "Симбиоз · призыв армии"},
    {"horror_barracks_1", "horrors", "tzeentch_slither_of_potential", "Казармы ужасов"},
    {"flamer_0", "flamers", "tzeentch_the_spark", "Огнемётчики"},
    {"caster_1", "casters", "tzeentch_cult_of_deceits", "Культ обмана"},
    {"growth_parasitic_1", "books", "tze_the_changeling_growth_parasitic", "Паразитизм · гримуары"},
    {"income_parasitic_1", "gold", "tze_the_changeling_income_parasitic", "Паразитизм · доход"},
    {"expansion_parasitic_1", "spread", "tze_the_changeling_expansion_parasitic", "Паразитизм · распространение"},
    {"diplomacy_parasitic_1", "diplomacy", "tze_the_changeling_diplomacy_parasitic", "Паразитизм · дипломатия"},
    {"raise_army_parasitic_1", "consume", "tze_the_changeling_raise_army_parasitic", "Паразитизм · призыв армии"},
    {"plunder_1", "consume", "tze_the_changeling_plunder_parasitic", "Разграбление"},
    {"monster_barracks_1", "monsters", "tzeentch_many_eyed_tribute", "Казармы чудовищ"},
    {"mounted_1", "mounted", "tzeentch_transmogrification_locus", "Конница"},
}
local preset_options, preset_builds, preset_families = {}, {}, {}
for _, starter in ipairs(starters) do
    local key = prefix .. starter[1]
    preset_options[#preset_options + 1] = key
    preset_builds[key] = {group=starter[2], tier=1, icon="ui/buildings/icons/" .. starter[3] .. ".png", label=starter[4]}
    preset_families[#preset_families+1]={prefix=key:sub(1,-2),group=starter[2]}
end

local catalog = {
    faction = "wh3_dlc24_tze_the_deceivers",
    slot_set = "wh3_dlc24_slot_set_tze_changeling",
    slot_template = "wh3_dlc24_tze_cult_changeling",
    resource = "wh3_dlc24_tze_cult_supplies",
    grimoire = "wh3_main_tze_grimoires",
    preset_slots = 4,
    preset_options = preset_options,
    preset_builds = preset_builds,
    preset_group = function(key)
        if type(key)~="string" then return end
        for _,family in ipairs(preset_families) do
            if key:sub(1,#family.prefix)==family.prefix then return family.group end
        end
    end,
    category_names = {
        gold = "Доход",
        books = "Гримуары",
        spread = "Распространение",
    },
    builds = {
        ["wh3_dlc24_tze_the_changeling_income_symbiotic_1"] = {group = "gold", tier = 1, branch = "symbiotic", share = 0.50, host_bonus = 0.10},
        ["wh3_dlc24_tze_the_changeling_income_symbiotic_2"] = {group = "gold", tier = 2, branch = "symbiotic", share = 0.75, host_bonus = 0.25},
        ["wh3_dlc24_tze_the_changeling_income_symbiotic_3"] = {group = "gold", tier = 3, branch = "symbiotic", share = 1.00, host_bonus = 0.50},
        ["wh3_dlc24_tze_the_changeling_income_parasitic_1"] = {group = "gold", tier = 1, branch = "parasitic", flat_gold = 150, host_bonus = -0.10},
        ["wh3_dlc24_tze_the_changeling_income_parasitic_2"] = {group = "gold", tier = 2, branch = "parasitic", flat_gold = 300, host_bonus = -0.30},
        ["wh3_dlc24_tze_the_changeling_income_parasitic_3"] = {group = "gold", tier = 3, branch = "parasitic", flat_gold = 450, host_bonus = -0.50},

        ["wh3_dlc24_tze_the_changeling_growth_symbiotic_1"] = {group = "books", tier = 1, branch = "symbiotic", books = 8, supplies_output = 2},
        ["wh3_dlc24_tze_the_changeling_growth_symbiotic_2"] = {group = "books", tier = 2, branch = "symbiotic", books = 12, supplies_output = 4},
        ["wh3_dlc24_tze_the_changeling_growth_symbiotic_3"] = {group = "books", tier = 3, branch = "symbiotic", books = 16, supplies_output = 6},
        ["wh3_dlc24_tze_the_changeling_growth_parasitic_1"] = {group = "books", tier = 1, branch = "parasitic", books = 4, supplies_output = 3},
        ["wh3_dlc24_tze_the_changeling_growth_parasitic_2"] = {group = "books", tier = 2, branch = "parasitic", books = 8, supplies_output = 6},
        ["wh3_dlc24_tze_the_changeling_growth_parasitic_3"] = {group = "books", tier = 3, branch = "parasitic", books = 12, supplies_output = 9},

        ["wh3_dlc24_tze_the_changeling_expansion_symbiotic_1"] = {group = "spread", tier = 1, branch = "symbiotic", spread = 2},
        ["wh3_dlc24_tze_the_changeling_expansion_symbiotic_2"] = {group = "spread", tier = 2, branch = "symbiotic", spread = 4},
        ["wh3_dlc24_tze_the_changeling_expansion_symbiotic_3"] = {group = "spread", tier = 3, branch = "symbiotic", spread = 6},
        ["wh3_dlc24_tze_the_changeling_expansion_parasitic_1"] = {group = "spread", tier = 1, branch = "parasitic", spread = 4},
        ["wh3_dlc24_tze_the_changeling_expansion_parasitic_2"] = {group = "spread", tier = 2, branch = "parasitic", spread = 8},
        ["wh3_dlc24_tze_the_changeling_expansion_parasitic_3"] = {group = "spread", tier = 3, branch = "parasitic", spread = 12},
    },
}

-- Permanent upgrade chains from the installed building_levels/upgrades DB.
-- Capstone army/plunder activations consume their building and are not ordinary upgrades.
local other_chains={
    {"diplomacy_symbiotic",1,2,"diplomacy","Симбиоз · дипломатия","symbiotic"},
    {"diplomacy_parasitic",1,2,"diplomacy","Паразитизм · дипломатия","parasitic"},
    {"caster",1,3,"casters","Культ обмана"},
    {"horror_barracks",1,3,"horrors","Казармы ужасов"},
    {"flamer",0,3,"flamers","Огнемётчики"},
    {"monster_barracks",1,4,"monsters","Казармы чудовищ"},
    {"mounted",1,3,"mounted","Конница"},
}
for _,chain in ipairs(other_chains) do
    for level=chain[2],chain[3] do
        catalog.builds[prefix..chain[1].."_"..level]={group=chain[4],tier=level-chain[2]+1,other=true,
            category=chain[4]=="diplomacy" and "diplomacy" or "military",label=chain[5],branch=chain[6]}
    end
end
return catalog
