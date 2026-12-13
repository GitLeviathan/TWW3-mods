local m=dofile('management.lua')
local builds=dofile('../skaven-undercity-common/catalog.lua').builds
local p='wh2_dlc12_under_empire_'
local site={region='nuln',name='Nuln',gdp=1500,targets=3,discovery=40,threshold=100,slots={},pending={}}
local d=m.delta(site,builds[p..'money_crafting_1'],builds[p..'money_crafting_2'])
assert(d.gold==200 and d.food==-1 and d.warp==20 and d.discovery==20)
d=m.delta(site,builds[p..'money_thieves_1'],builds[p..'money_thieves_2']);assert(math.abs(d.gold-150)<.001 and d.food==-1)
d=m.delta(site,builds[p..'warpstone_mine_1'],builds[p..'warpstone_mine_2']);assert(d.gold==-50 and d.upkeep==50 and d.spread==5)
assert(not m.delta({gdp=nil},builds[p..'money_thieves_1'],builds[p..'money_thieves_2']))
assert(not m.delta(site,{unknown=true},builds[p..'money_crafting_2']))
assert(not m.delta(site,builds[p..'money_crafting_1'],builds[p..'money_crafting_2'],true),'damaged forecasts must not invent old income')
local function job(id,level,current,kind,index)
 return {region='nuln',slot=id,slot_index=index or id-1,level=p..level,current=current and p..current,kind=kind or 'upgrade',gold=3000,turns=3,resources={}}
end
local a=job(1,'money_crafting_2','money_crafting_1')
local b=job(2,'warpstone_mine_2','warpstone_mine_1')
local sites={nuln=site}
local duplicate=job(1,'money_crafting_2','money_crafting_1')
local f=m.forecast({a,b},sites,builds,{gold=9000,food_net=4,gold_net=500},false)
assert(f.cost==6000 and f.gold==150 and f.food==-2 and f.warp==20 and f.cities.nuln.after==80 and f.ok)
assert(not m.forecast({a,duplicate},sites,builds,{gold=9000},false).ok)
local already={region='nuln',level=p..'food_kidnappers_2',current=p..'food_kidnappers_1',kind='upgrade'}
site.pending={already};f=m.forecast({a,b},sites,builds,{gold=9000,food_net=1,gold_net=500},true)
assert(not f.ok and f.food==-2 and f.pending_food==2 and f.cities.nuln.after==100)
site.pending={};site.discovery=10
assert(not m.forecast({a,b},sites,builds,{gold=9000,food_net=1,gold_net=500},true).ok)
assert(not m.forecast({a,b},sites,builds,{gold=9000,food_net=4,gold_net=nil},true).ok)
site.discovery=nil
assert(m.forecast({a},sites,builds,{gold=9000},false).ok)
assert(not m.forecast({a},sites,builds,{gold=9000,food_net=4,gold_net=500},true).ok)
site.discovery=10;site.targets=0
local remove=job(2,'warpstone_mine_1','warpstone_mine_1','remove')
site.slots={[0]={current=p..'food_kidnappers_2'},[1]={},[2]={},[3]={}}
local starter=job(2,'money_crafting_1',nil,'build',1)
local levels={p..'food_kidnappers_1',p..'money_crafting_1','',''}
local plan,why=m.preset({starter},site,levels,builds);assert(plan and #plan==1,why)
site.slots[1]={current='wh2_dlc12_special_warlock_lab_1'}
assert(not m.preset({starter},site,levels,builds))
site.slots[1]={};assert(not m.preset({starter},site,{p..'money_crafting_1',p..'money_crafting_1','',''},builds))
assert(not m.preset({},site,{p..'annexation_doomsday_1','','',''},builds))
site.discovery=0;site.discovered=true
assert(not m.forecast({a},sites,builds,{gold=9000,food_net=10,gold_net=500},true).ok)
assert(m.forecast({a},sites,builds,{gold=9000},false).ok)
local available=m.starters({starters={'generic','unique','disabled'},builds={generic={generic_variant=true,variants={}},unique={generic_variant=false,variants={mors={disabled=false}}},disabled={generic_variant=true,variants={mors={disabled=true}}}}},'mors')
assert(#available==2 and available[1]=='generic' and available[2]=='unique')
assert(#m.starters({starters={'unique'},builds={unique={generic_variant=false,variants={mors={disabled=false}}}}},'skryre')==0)
site.discovered=false;site.discovery=20
site.pending={{unknown=true,kind='build',level='unknown_modded_building'}}
local opaque=m.forecast({a},sites,builds,{gold=9000},false)
assert(opaque.ok and opaque.unknown and opaque.cities.nuln.after==nil and #opaque.warnings>0,'An unknown pending building must make the manual discovery forecast unknown')
print('Skaven management: resource deltas, combined discovery/queued effects, safe automation and fixed presets passed')

-- Approved money comparison: native candidates grouped by fixed slot.
assert(type(m.income_groups)=='function','income_groups must compare native upgrades and replacements per slot')
local money_builds={c1={chain='craft',tier=1,section='gold',flat_gold=200,share=0,upkeep=0,food=-1,warp=20,spread=0,discovery=20},
 c2={chain='craft',tier=2,section='gold',flat_gold=400,share=0,upkeep=0,food=-2,warp=40,spread=0,discovery=40},
 t2={chain='thief',tier=2,section='gold',flat_gold=0,share=.3,upkeep=0,food=-2,warp=0,spread=0,discovery=40}}
local native_up={region='m',slot=11,slot_index=0,current='c1',level='c2',kind='upgrade',gold=2000,turns=2,resources={}}
local native_re={region='m',slot=11,slot_index=0,current='c1',level='t2',kind='upgrade',gold=3000,turns=3,resources={}}
local money_sites={m={region='m',name='M',gdp=2000,targets=1,discovery=40,threshold=100,pending={},slots={}}}
local groups=m.income_groups({native_up,native_re,native_re},money_sites,money_builds,20)
assert(#groups==1 and groups[1].upgrade.level=='c2' and groups[1].replacement.level=='t2','One slot with two legal alternatives, duplicate native candidate removed')
assert(groups[1].upgrade.projection.low==1200 and groups[1].upgrade.projection.high==1600,'Bounds include current income lost/retained during two quoted turns')
assert(groups[1].replacement.projection.low==3200 and groups[1].replacement.projection.high==3800)
assert(not m.income_groups({native_up,native_re},money_sites,money_builds,10)[1].replacement,'Short horizon cannot promote a losing conversion')
money_sites.m.gdp=nil
assert(not m.income_groups({native_up,native_re},money_sites,money_builds,20)[1].replacement,'Unknown host income cannot invent profit')
money_sites.m.gdp=2000;native_re.resources={warpstone=1}
assert(not m.income_groups({native_up,native_re},money_sites,money_builds,20)[1].replacement,'Pooled resources cannot be assigned a fabricated gold price')
native_re.resources={};native_re.damaged=true
assert(not m.income_groups({native_up,native_re},money_sites,money_builds,20)[1].replacement,'Damaged building estimates are unavailable')
native_re.damaged=false;money_builds.c1.protected=true
assert(#m.income_groups({native_up,native_re},money_sites,money_builds,20)==0,'Protected source cannot be replaced')
money_builds.c1.protected=false
assert(#m.income_groups({native_up,native_re},money_sites,money_builds,20,'other')==0,'City filter never leaks other cities')
local chosen=m.income_groups({native_up,native_re},money_sites,money_builds,20)[1].replacement
chosen.income_horizon=20;assert(m.income_valid(chosen,{native_up,native_re},money_sites,money_builds))
money_sites.m.gdp=600
assert(not m.income_valid(chosen,{native_up,native_re},money_sites,money_builds),'Changed host wealth invalidates a recommendation before submission')
print('Income comparison: conservative horizons, native-only alternatives, unknown data, protected sources and freshness passed')

-- A discarded upgrade's upper bound still belongs in the comparison.
local interval_builds={}
for k,v in pairs(money_builds) do interval_builds[k]={};for n,x in pairs(v) do interval_builds[k][n]=x end end
interval_builds.c3={chain='craft',tier=3,section='gold',flat_gold=1000,share=0,upkeep=0,food=-2,warp=0,spread=0,discovery=40}
local alternate={region='m',slot=11,slot_index=0,current='c1',level='c3',kind='upgrade',gold=0,turns=18,resources={}}
-- c2 = [1200,1600], c3 = [-2000,1600] initially; make c3 [-1000,2600].
alternate.turns=18;interval_builds.c3.flat_gold=1500
money_sites.m.gdp=1800 -- conversion [2180,2780], beats c2 upper but not c3 upper 2600.
local compare=m.income_groups({native_up,alternate,native_re},money_sites,interval_builds,20)[1]
assert(not compare.replacement,'A recommendation must beat every legal same-chain upgrade upper bound, not only the retained row')
alternate.resources={warpstone=1};money_sites.m.gdp=3000
assert(not m.income_groups({native_up,alternate,native_re},money_sites,interval_builds,20)[1].replacement,'An unpriced same-chain alternative prevents proof of superiority')

interval_builds.t3={chain='thief',tier=3,section='gold',flat_gold=0,share=.5,upkeep=0,food=-2,warp=0,spread=0,discovery=80}
local legal_down={region='m',slot=12,slot_index=1,current='t3',level='c2',kind='upgrade',gold=1000,turns=1,resources={}}
money_sites.m.gdp=100
local down=m.income_groups({legal_down},money_sites,interval_builds,20)
assert(#down==1 and down[1].replacement,'Native legal lower-tier conversion is still offered when financially superior')

-- Inventory and work views use the same validated choices.
site.slots={[0]={slot=1,current=a.current},[1]={slot=2,current=b.current},
 [2]={slot=3,active=false},[3]={slot=4,queued=p..'food_kidnappers_1'}}
site.pending={}
local cannot_build=job(3,'food_kidnappers_1',nil,'build',2)
local busy_build=job(4,'food_kidnappers_1',nil,'build',3)
local replacement=job(1,'money_thieves_2','money_crafting_1')
site.gdp=3000
site.targets=0
local overview=m.overview({a,b,remove,replacement,replacement,cannot_build,busy_build},sites,builds,20).nuln
assert(#overview[0]==2 and overview[0][1].mode=='upgrade' and overview[0][2].income_conversion,'Deduplicated legal upgrade and profitable replacement')
assert(#overview[1]==1 and overview[1][1].mode=='remove' and m.work_matches(overview[1][1],'remove'),'Zero targets only allow dismantling')
assert(not overview[2] and not overview[3],'Inactive and busy slots must not advertise construction')
site.targets=2
overview=m.overview({a,b,remove},sites,builds,20).nuln
assert(#overview[1]==1 and m.work_matches(overview[1][1],'spread'),'Existing targets offer improvement instead of dismantling')
assert(m.work_matches(overview[0][1],'income') and not m.work_matches(overview[0][1],'spread'))
site.slots[2].active=true
overview=m.overview({cannot_build},sites,builds,20).nuln
assert(overview[2][1].mode=='build','Free slots offer native construction directly')
print('Compact overview: native slot options, active slots, spread filters and profitable replacement passed')
