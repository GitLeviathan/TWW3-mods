local logic = dofile("management.lua")
local buildings = {
    income1 = {group="gold", tier=1, share=.50, host_bonus=.10},
    income2 = {group="gold", tier=2, share=.75, host_bonus=.25},
    income3 = {group="gold", share=1, host_bonus=.50},
    tribute = {group="gold", flat_gold=150, host_bonus=-.10},
    books1 = {group="books", books=8},
    books2 = {group="books", books=12},
    spread1 = {group="spread", tier=1, spread=2},
    spread2 = {group="spread", tier=2, spread=4},
}
local sites = {
    wei = {name="Вэй-Цзинь", gdp=8000, provinces=1, targets=3},
    hai = {name="Хайчай", gdp=2200, provinces=0, targets=0},
    red = {name="Красная крепость", gdp=2700, provinces=2, targets=2},
    fort = {name="Форт Оберштир", gdp=1600, provinces=4, targets=5},
}
local function job(region, slot, level, current, kind, gold, supplies)
    return {
        region=region, slot=slot, level=level, current=current, kind=kind,
        gold=gold or 1000, supplies=supplies or 10, turns=2, affordable=true,
    }
end
local jobs = {
    job("wei", 1, "income2", "income1", "upgrade", 2000, 20),
    job("wei", 2, "tribute", nil, "build"),
    job("hai", 3, "income3", "income2", "upgrade", 3000, 30),
    job("red", 4, "income1", "tribute", "upgrade", 1600, 10),
    job("fort", 5, "books2", "books1", "upgrade", 1700, 10),
    job("red", 6, "books1", nil, "build", 1000, 15),
    job("wei", 7, "books1", nil, "build", 1000, 10),
    job("wei", 7, "spread1", nil, "build"),
    job("wei", 9, "spread1", nil, "build"),
    job("red", 6, "spread1", nil, "build"),
    job("fort", 8, "spread2", "spread1", "upgrade"),
    job("fort", 10, "spread1", nil, "build"),
    job("hai", 11, "spread1", "spread1", "remove", 0, 0),
    job("fort", 8, "spread1", "spread1", "remove", 0, 0),
    job("hai", 12, "books1", "books1", "remove", 0, 0),
}
local rows = logic.rank(jobs, sites, buildings)
assert(#rows.gold==3 and rows.gold[1].region=="wei" and rows.gold[2].region=="red")
assert(rows.gold[1].gain==2818 and rows.gold[1].payback<1 and rows.gold[2].gain==1500)
assert(#rows.books==3 and rows.books[1].region=="wei" and rows.books[2].region=="red")
assert(#rows.spread==3 and rows.spread[1].region=="wei" and rows.spread[2].region=="red")
assert(rows.spread[3].region=="fort" and rows.spread[3].kind=="upgrade")
assert(#rows.remove==1 and rows.remove[1].region=="hai")
local reversed = logic.rank(jobs, sites, buildings, nil, {gold=true, books=true, spread=true, remove=true})
for group, entries in pairs(rows) do
    for i, entry in ipairs(entries) do
        assert(logic.same(entry, reversed[group][#entries-i+1]),
            "Changing direction reverses rows while preserving the chosen job in each settlement")
    end
end
local filtered = logic.rank(jobs, sites, buildings, {spread={targets=3, present=true, current_tier=1, tier=2}})
assert(#filtered.spread==1 and filtered.spread[1].region=="fort")
filtered = logic.rank(jobs, sites, buildings, {spread={targets=4, present=false}})
assert(#filtered.spread==0)
local alternatives = {job("wei", 1, "income2", "income1", "upgrade", 1000, 20), job("wei", 2, "income1", nil, "build", 2000, 10)}
filtered = logic.rank(alternatives, sites, buildings, {gold={tier=1, supplies=10, turns=2}})
assert(#filtered.gold==1 and filtered.gold[1].slot==2, "Filter before choosing one job per settlement")
local preset = logic.preset(jobs, buildings, "wei", {"books1", "spread1"})
assert(#preset==2 and preset[1].slot~=preset[2].slot)
assert(not logic.preset(jobs, buildings, "wei", {"books1","books1"}))
assert(not logic.preset(jobs, buildings, "hai", {"books1"}))
local catalog = dofile("catalog.lua")
local growth = "wh3_dlc24_tze_the_changeling_growth_"
local production_jobs = {job("prod",301,growth.."symbiotic_1",nil,"build",900,20),
    job("prod",301,growth.."parasitic_1",nil,"build",100,1)}
local production_sites = {prod={name="Production",gdp=0,targets=1}}
local production = logic.rank(production_jobs,production_sites,catalog.builds)
assert(#production.books==1 and production.books[1].level==growth.."symbiotic_1"
    and production.books[1].books_gain==8 and production.books[1].supplies_gain==2)
assert(#production.supplies==1 and production.supplies[1].level==growth.."parasitic_1"
    and production.supplies[1].books_gain==4 and production.supplies[1].supplies_gain==3)
assert(catalog.builds[growth.."symbiotic_3"].supplies_output==6 and catalog.builds[growth.."parasitic_3"].supplies_output==9)
local mixed = logic.rank({job("prod",301,growth.."parasitic_2",growth.."symbiotic_2","upgrade",100)},production_sites,catalog.builds)
assert(#mixed.books==0 and #mixed.supplies==1 and mixed.supplies[1].books_gain==-4 and mixed.supplies[1].supplies_gain==2,
    "A conversion belongs to its target branch and exposes both signed gains")
local symmetric = logic.rank({job("prod",301,growth.."symbiotic_3",growth.."parasitic_3","upgrade",100)},production_sites,catalog.builds)
assert(#symmetric.books==1 and #symmetric.supplies==0 and symmetric.books[1].books_gain==4
    and symmetric.books[1].supplies_gain==-3, "Symbiotic target belongs on the left even when supplies decrease")
local resource_only = logic.rank({job("prod",301,growth.."parasitic_3",growth.."symbiotic_2","upgrade",100)},production_sites,catalog.builds)
assert(#resource_only.supplies==1 and resource_only.supplies[1].books_gain==0 and resource_only.supplies[1].supplies_gain==5)
local filtered_production = logic.rank(production_jobs,production_sites,catalog.builds,{books={books_gain=8}})
assert(#filtered_production.books==1 and #filtered_production.supplies==0)
-- Both branches must contribute improvements to each ordinary category.
local branch_sites, branch_jobs = {}, {}
for group, chain in pairs({gold="income",books="growth",spread="expansion"}) do
    for _, branch in ipairs({"symbiotic","parasitic"}) do
        local region = group .. branch
        branch_sites[region] = {name=region,gdp=1000,targets=2}
        local key = "wh3_dlc24_tze_the_changeling_" .. chain .. "_" .. branch .. "_"
        branch_jobs[#branch_jobs+1] = job(region,#branch_jobs+100,key.."2",key.."1","upgrade",1000)
    end
end
local branch_rows = logic.rank(branch_jobs,branch_sites,catalog.builds)
for _, group in ipairs({"gold","books","spread"}) do
    local entries = {}
    for _, entry in ipairs(branch_rows[group]) do entries[#entries+1]=entry end
    if group=="books" then for _, entry in ipairs(branch_rows.supplies) do entries[#entries+1]=entry end end
    assert(#entries==2, group .. " must consider upgrades from both cult branches")
    local seen = {}
    for _, entry in ipairs(entries) do
        seen[catalog.builds[entry.level].branch] = true
        if group=="gold" and catalog.builds[entry.level].branch=="parasitic" then
            assert(entry.gain==150 and math.abs(entry.payback-1000/150)<.001)
        end
    end
    assert(seen.symbiotic and seen.parasitic)
end
local flat_build = job("newflat",200,"wh3_dlc24_tze_the_changeling_income_parasitic_1",nil,"build",300)
local flat_rows = logic.rank({flat_build},{newflat={name="New",gdp=0,targets=0}},catalog.builds).gold
assert(#flat_rows==1 and flat_rows[1].gain==150 and flat_rows[1].payback==2,
    "A new parasitic income building is valid even with zero host GDP")
local prefix = "wh3_dlc24_tze_the_changeling_income_"
local lower_tier = logic.rank({job("low",201,prefix.."parasitic_1",prefix.."symbiotic_2","upgrade",100)},
    {low={name="Low",gdp=100,targets=0}},catalog.builds)
assert(#lower_tier.gold==0 and #lower_tier.conversion==0,
    "Profitable lower-tier branch changes must not bypass the replacement restriction through Income")
local conversion_sites = {low={name="Low",gdp=200,targets=0}, other={name="Other",gdp=100,targets=0},
    rich={name="Rich",gdp=2000,targets=0}}
local conversions = {
    job("low",20,prefix.."parasitic_2",prefix.."symbiotic_2","upgrade",300),
    job("low",20,prefix.."parasitic_3",prefix.."symbiotic_2","upgrade",900),
    job("other",21,prefix.."parasitic_1",prefix.."symbiotic_1","upgrade",400),
    job("low",22,prefix.."parasitic_1",prefix.."symbiotic_2","upgrade"), -- downgrade
    job("rich",23,prefix.."parasitic_3",prefix.."symbiotic_3","upgrade"), -- loss
    job("low",24,prefix.."symbiotic_3",prefix.."parasitic_2","upgrade"), -- reverse branch
    job("low",25,prefix.."parasitic_2",nil,"build"),
    job("low",26,prefix.."parasitic_2",prefix.."symbiotic_2","remove"),
}
local conversion_rows = logic.rank(conversions,conversion_sites,catalog.builds).conversion
assert(conversion_rows and #conversion_rows==3, "Retain all profitable same/higher native upgrades, exclude other work")
assert(conversion_rows[1].level==prefix.."parasitic_2" and conversion_rows[2].level==prefix.."parasitic_3")
assert(conversion_rows[1].income_before==150 and conversion_rows[1].income_after==300
    and conversion_rows[1].gain==150 and conversion_rows[1].payback==2)
assert(conversion_rows[2].income_after==450 and conversion_rows[2].gain==300 and conversion_rows[2].payback==3)
local conversion_filtered = logic.rank(conversions,conversion_sites,catalog.builds,
    {conversion={current_tier=2,gain=200,gold=1000,turns=2,payback=4,supplies=10}}).conversion
assert(#conversion_filtered==1 and conversion_filtered[1].level==prefix.."parasitic_3")
local conversion_reverse = logic.rank(conversions,conversion_sites,catalog.builds,nil,{conversion=true}).conversion
for i, entry in ipairs(conversion_rows) do assert(logic.same(entry,conversion_reverse[#conversion_rows-i+1])) end
local old_income, new_income = logic.income({gdp=900},catalog.builds[prefix.."parasitic_1"],catalog.builds[prefix.."symbiotic_1"])
assert(old_income==150 and math.abs(new_income-550)<.001, "Share income must account for changed host income")
local fractional_jobs = {job("fractional",40,prefix.."parasitic_1",prefix.."symbiotic_1","upgrade",100)}
local fractional_sites = {fractional={name="Fractional",gdp=299,targets=0}}
local fractional = logic.rank(fractional_jobs,fractional_sites,catalog.builds).conversion[1]
assert(fractional.gain==.5 and fractional.income_before==149.5 and fractional.payback==200,
    "Fractional gain must stay precise for payback")
assert(#logic.rank(fractional_jobs,fractional_sites,catalog.builds,{conversion={gain=1}}).conversion==0,
    "Fractional gain must stay precise for filtering")
local full_preset_levels = {catalog.preset_options[1], catalog.preset_options[2], catalog.preset_options[3], catalog.preset_options[4]}
local full_preset_jobs = {}
for i, level in ipairs(full_preset_levels) do
    full_preset_jobs[i] = job("wei", i, level, nil, "build")
end
local full_preset = logic.preset(full_preset_jobs, catalog.preset_builds, "wei", full_preset_levels)
assert(#full_preset == catalog.preset_slots and full_preset[4].slot == 4)
local gold,supplies = logic.total(preset)
assert(gold==2000 and supplies==20)
assert(not logic.same(jobs[1], job("wei",1,"income2","income1","upgrade",1999,20)))
assert(logic.same(jobs[1], job("wei",1,"income2","income1","upgrade",2000,20)))
print("Cult management: return on investment, cost sorting, spread order, demolition, distinct preset slots and revalidation passed")
