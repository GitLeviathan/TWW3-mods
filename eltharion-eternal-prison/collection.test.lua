-- Removing a capacity/duplicate guard, changing prices, or tying a record to
-- its original faction must break these tests. Expected values are hand-derived.
local path = "collection.lua"
local c = dofile(path)
local function eq(a,b) assert(a==b, tostring(a).." ~= "..tostring(b)) end
local function record(key, race)
    return {key=key, race=race or "dark_elves", name=key, fm=10, startpos="123", faction="naggarond"}
end
local state = c.new()
eq(state.chambers,1)
eq(c.next_price(state),500)
local charged=0
eq(c.buy(state,499,function() error("Must not debit insufficient funds") end),false)
eq(state.chambers,1)
eq(c.buy(state,500,function(cost) charged=charged+cost; return true end),true)
eq(charged,500)
eq(state.chambers,2)
eq(c.next_price(state),1000)
eq(c.buy(state,1000,function() return false end),false)
eq(state.chambers,2)
eq(c.reserve(state,record("malekith")),true)
eq(c.reserve(state,record("malekith")),false)
eq(c.reserve(state,record("morathi")),true)
eq(c.reserve(state,record("lokhir")),false)
c.abort(state,"morathi")
eq(c.reserve(state,record("lokhir")),true)
eq(c.commit(state,"malekith"),true)
eq(c.commit(state,"malekith"),false)
eq(c.count(state),1)
eq(c.occupied(state),2)
local restored = c.new(state)
eq(c.count(restored),1)
eq(restored.prisoners.malekith.faction,"naggarond")
eq(restored.pending.lokhir.key,"lokhir")
-- Loaded records are copied; a later UI mutation cannot mutate the save input.
restored.prisoners.malekith.name="changed"
eq(state.prisoners.malekith.name,"malekith")
local catalog={malekith=record("malekith"),morathi=record("morathi"),karl=record("karl","empire")}
local got,total,complete=c.progress(state,catalog,"dark_elves")
eq(got,1);eq(total,2);eq(complete,false)
eq(c.progress(state,catalog,"empire"),0)
eq(c.interpolate(0,5,2,10),0)
eq(c.interpolate(1,5,2,10),2)
eq(c.interpolate(3,5,2,10),6)
eq(c.interpolate(5,5,2,10),10)
eq(c.interpolate(1,1,2,10),10)
eq(c.interpolate(1,0,2,10),0)
eq(c.interpolate(99,5,2,10),10)
state.catalog.malekith={key='malekith',race='dark_elves',name_key='land_units_onscreen_name_malekith',category='legendary_lords'}
eq(c.new(state).catalog.malekith.name_key,'land_units_onscreen_name_malekith')
eq(c.new({version=99}),nil)
local malformed=c.new({chambers=-1,prisoners="bad",pending={bad=false}})
eq(malformed.chambers,1);eq(c.count(malformed),0)
for _,invalid in ipairs({math.huge,-math.huge,0/0,1.5})do
    eq(c.new({chambers=invalid}).chambers,1)
end
print("collection: prices, transactions, capacity, persistence and progress PASS")
