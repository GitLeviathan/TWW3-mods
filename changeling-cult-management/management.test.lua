local standard_huge=math.huge
math.huge=nil
local logic = dofile("management.lua")
local slot_buildings={a={group="gold"},b={group="books"}}
local slot_positions=logic.preset_positions({"","b","a",""},slot_buildings)
assert(slot_positions.books==1 and slot_positions.gold==2,"Empty preset entries preserve native slot indices")
local slot_jobs={
    {region="slot",kind="build",level="a",slot=10,slot_index=0},
    {region="slot",kind="build",level="a",slot=12,slot_index=2},
    {region="slot",kind="build",level="b",slot=13,slot_index=3},
    {region="slot",kind="build",level="b",slot=11,slot_index=1},
}
local slot_plan=logic.preset(slot_jobs,slot_buildings,"slot",{"a","b"},slot_positions)
assert(slot_plan and slot_plan[1].slot==12 and slot_plan[2].slot==11,"Preset placement follows preferred indices, not scan order")
assert(not logic.preset({slot_jobs[1]},slot_buildings,"slot",{"a"},slot_positions),
    "An unavailable preferred slot must not fall back to another empty slot")
local upgrade_catalog=dofile("catalog.lua")
local upgrade_prefix="wh3_dlc24_tze_the_changeling_"
local other_jobs={
    {region="a",slot=1,kind="upgrade",current=upgrade_prefix.."diplomacy_symbiotic_1",level=upgrade_prefix.."diplomacy_symbiotic_2",gold=1000,supplies=10,turns=5},
    {region="a",slot=2,kind="upgrade",current=upgrade_prefix.."caster_1",level=upgrade_prefix.."caster_2",gold=2000,supplies=20,turns=5},
    {region="b",slot=3,kind="upgrade",current=upgrade_prefix.."diplomacy_parasitic_1",level=upgrade_prefix.."diplomacy_parasitic_2",gold=1500,supplies=10,turns=5},
    {region="a",slot=1,kind="upgrade",current=upgrade_prefix.."diplomacy_symbiotic_1",level=upgrade_prefix.."diplomacy_parasitic_2",gold=500,supplies=10,turns=5},
    {region="b",slot=4,kind="build",level=upgrade_prefix.."horror_barracks_1",gold=100,supplies=10,turns=2},
}
local other_sites={a={name="A",gdp=0,targets=1},b={name="B",gdp=0,targets=1}}
local other_rows=logic.rank(other_jobs,other_sites,upgrade_catalog.builds)
assert(other_rows.other and #other_rows.other==3,"Other upgrades include both diplomacy types and separate military slots in the same cult")
assert(other_rows.other[1].slot==1 and other_rows.other[3].slot==2)
local type_rows=logic.rank(other_jobs,other_sites,upgrade_catalog.builds,nil,nil,true).other
assert(#type_rows==1 and type_rows[1].changing_type and type_rows[1].level==upgrade_prefix.."diplomacy_parasitic_2")
assert(#logic.rank(other_jobs,other_sites,upgrade_catalog.builds,{other={category="military"}}).other==1)
local build_only={}
for _,chain in ipairs({"income","growth","expansion"}) do
    build_only[#build_only+1]={region="a",slot=10+#build_only,kind="build",level=upgrade_prefix..chain.."_symbiotic_1",gold=100,supplies=10,turns=2}
end
local initial=logic.rank(build_only,other_sites,upgrade_catalog.builds)
assert(#initial.gold==0 and #initial.books==0 and #initial.spread==0,"Initial construction belongs only to presets")
local missing=logic.missing_economy({full={name="Full",has_income=true,has_books=true},
    gold={name="B",has_income=true,has_books=false},books={name="C",has_income=false,has_books=true},
    empty={name="A",has_income=false,has_books=false}})
assert(#missing==3 and missing[1].region=="empty" and missing[2].region=="gold" and missing[3].region=="books")
assert(missing[1].missing_gold and missing[1].missing_books and not missing[2].missing_gold
    and missing[2].missing_books and missing[3].missing_gold and not missing[3].missing_books,
    "The overview identifies each absent category and excludes complete cults")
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
assert(#rows.books==1 and rows.books[1].region=="fort")
assert(#rows.spread==1 and rows.spread[1].region=="fort" and rows.spread[1].kind=="upgrade")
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
local alternatives = {job("wei", 1, "income2", "income1", "upgrade", 1000, 20), job("wei", 2, "income2", "income1", "upgrade", 2000, 10)}
filtered = logic.rank(alternatives, sites, buildings, {gold={tier=2, supplies=10, turns=2}})
assert(#filtered.gold==1 and filtered.gold[1].slot==2, "Filter before choosing one job per settlement")
local preset = logic.preset(jobs, buildings, "wei", {"books1", "spread1"})
assert(#preset==2 and preset[1].slot~=preset[2].slot)
assert(not logic.preset(jobs, buildings, "wei", {"books1","books1"}))
assert(not logic.preset(jobs, buildings, "hai", {"books1"}))
local catalog = dofile("catalog.lua")
local goldprefix="wh3_dlc24_tze_the_changeling_income_"
local zero_jobs={job("zero",390,goldprefix.."symbiotic_2",goldprefix.."symbiotic_1","upgrade",1000),
    job("rich",391,goldprefix.."symbiotic_2",goldprefix.."symbiotic_1","upgrade",1000)}
local zero_sites={zero={name="Zero",gdp=0,targets=1},rich={name="Rich",gdp=1000,targets=1}}
local zero_rows=logic.rank(zero_jobs,zero_sites,catalog.builds).gold
assert(#zero_rows==2 and zero_rows[2].region=="zero" and zero_rows[2].gain==0 and zero_rows[2].payback==(1/0),
    "A native income upgrade stays available at zero predicted gain and sorts behind paying upgrades")
assert(#logic.rank(zero_jobs,zero_sites,catalog.builds,{gold={gain=1}}).gold==1,
    "An explicit gain filter still excludes zero-income upgrades")
local branch_work={job("a",401,goldprefix.."symbiotic_2",goldprefix.."symbiotic_1","upgrade",100),
    job("b",402,goldprefix.."parasitic_2",goldprefix.."parasitic_1","upgrade",100),
    job("a",401,goldprefix.."parasitic_2",goldprefix.."symbiotic_1","upgrade",100)}
local branch_sites_test={a={name="A",gdp=200,targets=1},b={name="B",gdp=200,targets=1}}
local ordinary=logic.rank(branch_work,branch_sites_test,catalog.builds)
assert(#ordinary.gold==1 and #ordinary.gold_parasitic==1 and ordinary.gold[1].level==goldprefix.."symbiotic_2",
    "Normal income lists separate branches and never recommend changing type")
local change=logic.rank(branch_work,branch_sites_test,catalog.builds,nil,nil,true)
assert(#change.gold==1 and #change.gold_parasitic==0 and change.gold[1].level==goldprefix.."parasitic_2"
    and change.gold[1].changing_type, "Type-change mode lists native cross-branch jobs by current type")
local growth = "wh3_dlc24_tze_the_changeling_growth_"
local production_jobs = {job("prod",301,growth.."symbiotic_2",growth.."symbiotic_1","upgrade",900,20),
    job("prod",302,growth.."parasitic_2",growth.."parasitic_1","upgrade",100,1)}
local production_sites = {prod={name="Production",gdp=0,targets=1}}
local production = logic.rank(production_jobs,production_sites,catalog.builds)
assert(#production.books==1 and production.books[1].level==growth.."symbiotic_2"
    and production.books[1].books_gain==4 and production.books[1].supplies_gain==2)
assert(#production.supplies==1 and production.supplies[1].level==growth.."parasitic_2"
    and production.supplies[1].books_gain==4 and production.supplies[1].supplies_gain==3)
assert(catalog.builds[growth.."symbiotic_3"].supplies_output==6 and catalog.builds[growth.."parasitic_3"].supplies_output==9)
local mixed = logic.rank({job("prod",301,growth.."parasitic_2",growth.."symbiotic_2","upgrade",100)},production_sites,catalog.builds)
assert(#mixed.books==0 and #mixed.supplies==0, "Ordinary production excludes cross-branch jobs")
local mixed_change = logic.rank({job("prod",301,growth.."parasitic_2",growth.."symbiotic_2","upgrade",100)},production_sites,catalog.builds,nil,nil,true)
assert(#mixed_change.books==1 and #mixed_change.supplies==0 and mixed_change.books[1].books_gain==-4
    and mixed_change.books[1].supplies_gain==2, "Type changes retain signed gains in the source branch")
local symmetric = logic.rank({job("prod",301,growth.."symbiotic_3",growth.."parasitic_3","upgrade",100)},production_sites,catalog.builds,nil,nil,true)
assert(#symmetric.books==0 and #symmetric.supplies==1 and symmetric.supplies[1].books_gain==4
    and symmetric.supplies[1].supplies_gain==-3, "Parasitic source remains on the right when converting to symbiosis")
local resource_only = logic.rank({job("prod",301,growth.."parasitic_3",growth.."symbiotic_2","upgrade",100)},production_sites,catalog.builds,nil,nil,true)
assert(#resource_only.books==1 and resource_only.books[1].books_gain==0 and resource_only.books[1].supplies_gain==5)
local filtered_production = logic.rank(production_jobs,production_sites,catalog.builds,{books={supplies_gain=3}})
assert(#filtered_production.books==0 and #filtered_production.supplies==1)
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
    local right = ({gold="gold_parasitic",books="supplies",spread="spread_parasitic"})[group]
    for _, entry in ipairs(branch_rows[right]) do entries[#entries+1]=entry end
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
local flat_rows = logic.rank({flat_build},{newflat={name="New",gdp=0,targets=0}},catalog.builds).gold_parasitic
assert(#flat_rows==0,"Initial parasitic buildings belong to the preset, not ordinary upgrade suggestions")
local prefix = "wh3_dlc24_tze_the_changeling_income_"
local lower_tier = logic.rank({job("low",201,prefix.."parasitic_1",prefix.."symbiotic_2","upgrade",100)},
    {low={name="Low",gdp=100,targets=0}},catalog.builds)
assert(#lower_tier.gold==0 and #lower_tier.gold_parasitic==0,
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
local conversion_result = logic.rank(conversions,conversion_sites,catalog.builds,nil,nil,true)
local conversion_rows = conversion_result.gold
assert(#conversion_rows==4 and #conversion_result.gold_parasitic==1, "Retain profitable and loss-making native upgrades in both source branches")
assert(conversion_rows[4].gain<0 and conversion_rows[4].payback==(1/0), "A loss-making replacement remains available")
assert(conversion_result.conversion==nil, "The old replacement tab no longer exists")
assert(conversion_rows[1].level==prefix.."parasitic_2" and conversion_rows[2].level==prefix.."parasitic_3")
assert(conversion_rows[1].income_before==150 and conversion_rows[1].income_after==300
    and conversion_rows[1].gain==150 and conversion_rows[1].payback==2)
assert(conversion_rows[2].income_after==450 and conversion_rows[2].gain==300 and conversion_rows[2].payback==3)
local conversion_filtered = logic.rank(conversions,conversion_sites,catalog.builds,
    {gold={current_tier=2,gain=200,gold=1000,turns=2,payback=4,supplies=10}},nil,true).gold
assert(#conversion_filtered==1 and conversion_filtered[1].level==prefix.."parasitic_3")
local conversion_reverse = logic.rank(conversions,conversion_sites,catalog.builds,nil,{gold=true},true).gold
for i, entry in ipairs(conversion_rows) do assert(logic.same(entry,conversion_reverse[#conversion_rows-i+1])) end
local old_income, new_income = logic.income({gdp=900},catalog.builds[prefix.."parasitic_1"],catalog.builds[prefix.."symbiotic_1"])
assert(old_income==150 and math.abs(new_income-550)<.001, "Share income must account for changed host income")
local fractional_jobs = {job("fractional",40,prefix.."parasitic_1",prefix.."symbiotic_1","upgrade",100)}
local fractional_sites = {fractional={name="Fractional",gdp=299,targets=0}}
local fractional = logic.rank(fractional_jobs,fractional_sites,catalog.builds,nil,nil,true).gold[1]
assert(fractional.gain==.5 and fractional.income_before==149.5 and fractional.payback==200,
    "Fractional gain must stay precise for payback")
assert(#logic.rank(fractional_jobs,fractional_sites,catalog.builds,{gold={gain=1}},nil,true).gold==0,
    "Fractional gain must stay precise for filtering")
-- Native candidates include both same-tier replacements and cross-branch upgrade edges.
local category_lanes = {gold={"gold","gold_parasitic"}, books={"books","supplies"}, spread={"spread","spread_parasitic"}}
local native_changes, change_sites = {}, {}
for group, chain in pairs({gold="income",books="growth",spread="expansion"}) do
    for _, source in ipairs({"symbiotic","parasitic"}) do
        local target = source=="symbiotic" and "parasitic" or "symbiotic"
        local region = group .. source
        local root = "wh3_dlc24_tze_the_changeling_" .. chain .. "_"
        change_sites[region] = {name=region,gdp=300,targets=2}
        local from = root .. source .. "_1"
        for tier=1,2 do
            native_changes[#native_changes+1] = job(region,600,root..target.."_"..tier,from,"upgrade",100)
        end
        native_changes[#native_changes+1] = job(region,601,root..target.."_1",nil,"build",100)
        native_changes[#native_changes+1] = job(region,602,from,from,"remove",0,0)
        native_changes[#native_changes+1] = job(region,603,root..target.."_1",root..source.."_2","upgrade",100)
    end
end
local all_changes = logic.rank(native_changes,change_sites,catalog.builds,nil,nil,true)
for group, lanes in pairs(category_lanes) do
    for i, lane in ipairs(lanes) do
        local source = i==1 and "symbiotic" or "parasitic"
        assert(#all_changes[lane]==2, group .. " preserves both native alternatives from each source branch")
        for _, entry in ipairs(all_changes[lane]) do
            assert(entry.kind=="upgrade" and entry.changing_type and catalog.builds[entry.current].branch==source)
            assert(catalog.builds[entry.level].branch~=source)
        end
    end
end
local zero_gain
for _, entry in ipairs(all_changes.gold) do if entry.gain==0 then zero_gain=entry end end
assert(zero_gain and zero_gain.payback==(1/0), "Zero-gain changes remain available without finite payback")
local cross_only = {}
for _, entry in ipairs(native_changes) do if entry.kind=="upgrade" then cross_only[#cross_only+1]=entry end end
local ordinary_cross = logic.rank(cross_only,change_sites,catalog.builds)
for _, lanes in pairs(category_lanes) do
    assert(#ordinary_cross[lanes[1]]==0 and #ordinary_cross[lanes[2]]==0,
        "Ordinary mode rejects same-tier, higher-tier and lower-tier cross-branch work in both directions")
end
local changes_filtered = logic.rank(native_changes,change_sites,catalog.builds,{gold={tier=2},books={tier=2},spread={tier=2}},nil,true)
for _, lanes in pairs(category_lanes) do
    assert(#changes_filtered[lanes[1]]==1 and #changes_filtered[lanes[2]]==1, "Shared category filters apply to both source columns")
end
local expansion = "wh3_dlc24_tze_the_changeling_expansion_"
local exhausted_sites = {spent={name="Spent",gdp=0,targets=0,has_spread=true}}
local exhausted_jobs = {
    job("spent",700,expansion.."symbiotic_1",expansion.."symbiotic_1","remove",0,0),
    job("spent",700,expansion.."symbiotic_2",expansion.."symbiotic_1","upgrade"),
    job("spent",700,expansion.."parasitic_1",expansion.."symbiotic_1","upgrade"),
}
local exhausted = logic.rank(exhausted_jobs,exhausted_sites,catalog.builds)
assert(#exhausted.spread==0 and #exhausted.spread_parasitic==0 and #exhausted.remove==1,
    "An exhausted spread cult offers demolition, without ordinary spread work")
local explicit_change = logic.rank(exhausted_jobs,exhausted_sites,catalog.builds,nil,nil,true)
assert(#explicit_change.spread==1 and explicit_change.spread[1].gain==2 and #explicit_change.remove==0,
    "Explicit type-change mode retains native spread replacements even without current targets")
-- A fresh scan after demolition must allow rebuilding when a new neighboring target appears.
local fresh_jobs = {job("spent",700,expansion.."symbiotic_1",nil,"build"),job("spent",700,expansion.."parasitic_1",nil,"build")}
local fresh_sites = {spent={name="Spent",gdp=0,targets=0,has_spread=false}}
local after_demolition = logic.rank(fresh_jobs,fresh_sites,catalog.builds)
assert(#after_demolition.spread==0 and #after_demolition.spread_parasitic==0)
fresh_sites.spent.targets=1
local new_neighbor = logic.rank(fresh_jobs,fresh_sites,catalog.builds)
assert(#new_neighbor.spread==0 and #new_neighbor.spread_parasitic==0,
    "After demolition, initial spread construction remains in the preset rather than ordinary upgrades")
assert(logic.preset(fresh_jobs,catalog.builds,"spent",{expansion.."symbiotic_1"}),
    "Native initial spread construction remains available to a preset")
fresh_sites.spent.spread_pending=true
local pending_spread = logic.rank(fresh_jobs,fresh_sites,catalog.builds)
assert(#pending_spread.spread==0 and #pending_spread.spread_parasitic==0,
    "A native spread construction already pending prevents duplicate ordinary spread work")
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
math.huge=standard_huge
