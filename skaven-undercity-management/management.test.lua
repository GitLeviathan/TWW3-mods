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
assert(#m.rank({a,b},sites,builds,'gold',{},false,false)==1)
assert(#m.rank({a,b},sites,builds,'warp',{},false,false)==1)
assert(#m.rank({a,b},sites,builds,'gold',{max_cost=2000},false,false)==0)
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
assert(#m.rank({remove,b},sites,builds,'remove',{},false,false)==1)
assert(#m.rank({b},sites,builds,'spread',{},false,false)==0)
local cross=job(1,'money_thieves_2','money_crafting_1')
assert(#m.rank({cross},sites,builds,'gold',{},false,false)==0)
assert(#m.rank({cross},sites,builds,'gold',{},false,true)==1)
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
print('Skaven management: resource deltas, filtering, conversion, combined discovery/queued effects, safe automation and fixed presets passed')
