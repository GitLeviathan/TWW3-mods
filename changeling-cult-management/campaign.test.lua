-- The game's reduced math library does not expose math.huge.
local standard_huge=math.huge
math.huge=nil
local catalog = dofile("catalog.lua")
local management = dofile("management.lua")
local key = catalog.faction
local income = "wh3_dlc24_tze_the_changeling_income_symbiotic_1"
local spread = "wh3_dlc24_tze_the_changeling_expansion_parasitic_1"
local entries, callbacks, listeners, save, issued, enqueued = {}, {}, {}, {}, {}, {}
local gold, supplies = 4200, 50

local function list(values)
    return {num_items=function() return #values end, item_at=function(_,i) return values[i+1] end}
end

local function region(name, gdp)
    return {
        name=function() return name end, gdp=function() return gdp end, is_null_interface=function() return false end,
        province_name=function() return "province_" .. name end,
        adjacent_region_list=function() return list({}) end,
        foreign_slot_manager_for_faction=function()
            for _,manager in ipairs(entries) do if manager.job.region==name then return manager end end
            return {is_null_interface=function() return true end}
        end,
    }
end

local locations = {wei=region("wei", 2400), hai=region("hai", 1000), new=region("new", 1000),
    expand=region("expand", 1000)}
locations.expand.adjacent_region_list = function()
    return list({{
        is_abandoned=function() return false end, province_name=function() return "target" end,
        owning_faction=function() return {name=function() return "other" end, is_null_interface=function() return false end} end,
        foreign_slot_manager_for_faction=function() return {is_null_interface=function() return true end} end,
    }})
end
local faction = {
    treasury=function() return gold end,
    foreign_slot_managers=function() return list(entries) end,
    pooled_resource_manager=function() return {resource=function() return {
        is_null_interface=function() return false end, value=function() return supplies end,
    } end} end,
}
local function add_site(name, slot, level, kind)
    entries[#entries+1] = {
        is_null_interface=function() return false end,
        region=function() return locations[name] end,
        slots=function() return list({{has_building=function() return false end}}) end,
        job={region=name, slot=slot, slot_index=0, kind=kind or "build", level=level or income,
            current=kind == "remove" and level or nil, gold=kind == "remove" and 0 or 1000,
            supplies=kind == "remove" and 0 or 10, turns=2},
    }
end
add_site("wei",5,"wh3_dlc24_tze_the_changeling_income_symbiotic_2","upgrade");entries[1].job.current=income
add_site("hai",9,"wh3_dlc24_tze_the_changeling_income_symbiotic_2","upgrade");entries[2].job.current=income

local function button()
    return {
        SetState=function(self,state) self.state=state end,
        SetStateText=function(self,text) self.text=text end,
        SetVisible=function(self,value) self.visible=value end,
        Visible=function(self) return self.visible end,
        SetInteractive=function(self,value) self.enabled=value end,
        SetImagePath=function(self,value,index) self.image,self.image_index=value,index end,
        SetTooltipText=function(self,value) self.tooltip=value end,
    }
end
local buttons = setmetatable({}, {__index=function(self,id) local v=button(); rawset(self,id,v); return v end})
local open, panel = button(), button()
panel.x, panel.y, panel.docking = 0, 0, 0
function panel:Position() return self.x, self.y end
function panel:Dimensions() return 1296,674 end
function panel:SetDockingPoint(value) self.docking=value; self.x,self.y=0,0 end
function panel:SetMoveable(value) self.moveable=value end
function panel:MoveTo(x,y) self.x,self.y=x,y end
local root = {Dimensions=function() return 1920,1080 end,Position=function() return 0,0 end}
local provinces_open = true
local provinces = {Visible=function() return true end,
    CurrentState=function() return provinces_open and "selected_hover" or "active" end}
local header = {Visible=function() return true end, Position=function() return 1550,256 end,
    Dimensions=function() return 345,34 end}
function open:MoveTo(x, y) self.x, self.y = x, y end
function open:Dimensions() return 44,44 end
function open:PropagatePriority(value) self.priority = value end
local env = setmetatable({catalog=catalog, management=management}, {__index=_G})
env.out = function() end
env.common = {get_localised_string=function(name)
    if name=="factions_screen_name_wh3_main_ksl_the_ice_court" then return "Ледяной Двор" end
    return name
end}
env.localization = setfenv(assert(loadfile("localization.lua")),env)()
env.find_uicomponent = function(parent,id)
    if parent == root then
        if id == "tab_regions" then return provinces end
        if id == "dropdown_regions" then return header end
    elseif parent == header and id == "panel" then return header end
    return buttons[id]
end
env.native = {
    scan_manager=function(manager,_,jobs)
        if not manager.no_jobs and not enqueued[manager.job.slot] then jobs[#jobs+1] = manager.job end
    end,
    scan=function(_,_,region_key)
        local rows = {}
        for _, obj in ipairs(entries) do
            if obj.job.region==region_key then env.native.scan_manager(obj,nil,rows) end
        end
        return rows
    end,
    validate=function(job) return not enqueued[job.slot], "slot_changed" end,
    issue=function(job) issued[#issued+1]=job; return true end,
    queued=function(job) return enqueued[job.slot] == true end,
}
env.core = {
    get_ui_root=function() return root end,
    get_or_create_component=function(_,id,path,parent)
        if id=="cmgr_open" then
            open.parent, open.path = parent or root, path
            return open
        end
        panel.path = path
        return panel
    end,
    add_listener=function(_,_,event,filter,invoke) listeners[event]={filter,invoke} end,
}
env.cm = {
    add_first_tick_callback=function(_,fn) fn() end,
    get_local_faction_name=function() return key end,
    is_multiplayer=function() return false end,
    is_local_players_turn=function() return true end,
    get_faction=function() return faction end,
    get_region=function(_,name) return locations[name] end,
    real_callback=function(_,fn) callbacks[#callbacks+1]=fn end,
    repeat_real_callback=function(_,fn) env.place_opener=fn end,
    set_saved_value=function(_,name,value) save[name]=value end,
    get_saved_value=function(_,name) return save[name] end,
}
save.changeling_cult_management_preset = { mode="offer", levels={income,"",""} }
setfenv(assert(loadfile("campaign.lua")),env)()
local function event(name,ctx)
    local listener = listeners[name]
    if listener[1](ctx) then listener[2](ctx) end
end
local function click(id) event("ComponentLClickUp", {string="cmgr_"..id}) end
local function step() assert(table.remove(callbacks,1))() end
local function flush() while #callbacks>0 do step() end end


-- All ordinary categories share the two branch columns and one selection queue.
local parasitic = "wh3_dlc24_tze_the_changeling_income_parasitic_1"
local growth = "wh3_dlc24_tze_the_changeling_growth_"
local expansion = "wh3_dlc24_tze_the_changeling_expansion_"
local function ui(id) return buttons["cmgr_"..id] end
local function open_spread(mode)
    click("spread")
    if ui("spread_mode").text ~= (mode=="remove" and "Режим: Снос" or "Режим: Улучшение") then
        click("heading_place"); click("spread_mode"); click("filter_done")
    end
end
local function rescan()
    click("open"); click("open"); flush()
end
local function job(name,slot,level,current,cost)
    if not current then
        local root=level:sub(1,-2)
        current=root.."1"
        if level:sub(-1)=="1" then level=root.."2" end
    end
    add_site(name,slot,level,current and "upgrade" or "build")
    local value = entries[#entries].job
    value.current,value.gold = current,cost or 1000
    return value
end
local function neighbors(name,count)
    locations[name].adjacent_region_list = function()
        local result = {}
        for i=1,count do result[i] = {
            is_abandoned=function() return false end,
            owning_faction=function() return {name=function() return "other" end,is_null_interface=function() return false end} end,
            foreign_slot_manager_for_faction=function() return {is_null_interface=function() return true end} end,
        } end
        return list(result)
    end
end

assert(open.parent == root and open.x == 1843 and open.y == 251)
provinces_open = false; env.place_opener()
assert(not open:Visible())
click("open"); assert(not panel:Visible(), "A hidden launcher cannot open management")
provinces_open = true; env.place_opener()
assert(open:Visible() and open.enabled and open.priority > 20)
assert(open.path:sub(-9)==".twui.xml")
job("wei",5,parasitic); job("hai",9,parasitic)
click("open"); flush()
assert(panel:Visible() and panel.path:sub(-9)==".twui.xml")
assert(panel.moveable and panel.enabled and panel.docking==0,
    "The panel must accept native dragging without being anchored to the screen center")
assert(panel.x==312 and panel.y==203, "Undocking must preserve the initial centered position")
panel:MoveTo(180,120)
click("close"); click("open"); flush()
assert(panel.x==180 and panel.y==120, "Reopening must retain the user's window position")
assert(ui("books_lane_heading").text:find("Симбионт",1,true))
assert(ui("supplies_lane_heading").text:find("Паразит",1,true))
assert(ui("books_lane_place1").text=="wei" and ui("supplies_lane_place1").text=="hai")
assert(ui("books_lane_gain1").text:find("+845.0 зол./ход",1,true))
assert(ui("supplies_lane_gain1").text:find("+150.0 зол./ход",1,true))
assert(ui("books_lane_price1").text=="1000з · 10р · 2х")
assert(not ui("pick1").visible and ui("books_lane_pick1").visible)

click("books_lane_pick1")
click("supplies_lane_pick2") -- the same wei slot, opposite branch
assert(not ui("books_lane_selection1").visible and ui("supplies_lane_selection2").visible)
assert(ui("total").text=="Всего   1000 зол. · 10 рес.")
click("books_lane_all")
assert(ui("total").text=="Всего   2000 зол. · 20 рес.", "Mass selection preserves an existing slot alternative")
click("supplies_lane_all")
assert(not ui("clear").enabled, "Both columns recognize the same selected slots")
click("books_lane_all")
click("review")
assert(#issued==0 and ui("review").text=="Поставить в очередь")
click("review"); assert(#issued==1 and issued[1].region=="wei")
step(); assert(#issued==1, "The next order waits for native confirmation")
enqueued[5]=true; step()
assert(#issued==2 and issued[2].region=="hai")
enqueued[9]=true; flush()
assert(ui("feedback").text:find("2 из 2",1,true))

-- New-cult offers and the fourth preset slot retain the shared confirmation path.
add_site("new",12)
event("ForeignSlotManagerCreatedEvent", {
    requesting_faction=function() return {name=function() return key end} end,
    is_allied=function() return false end,region=function() return locations.new end,
})
assert(#issued==2)
flush()
click("preset")
click("preset_missing_pick2")
assert(ui("preset_missing_pick2").text=="Убрать" and ui("total").text=="Всего   1000 зол. · 10 рес.",
    "Picking a preset cult immediately adds its jobs to the shared queue")
assert(ui("review").text=="Проверить очередь" and #issued==2)
supplies=0; click("review")
assert(#issued==2 and ui("feedback").text:find("Не хватает",1,true))
supplies=50; click("review")
assert(#issued==3 and issued[3].slot==12)
enqueued[12]=true; flush()
assert(not open.tooltip:find("Новые культы",1,true))
assert(ui("preset_slot4").visible and ui("preset_slot4").image=="ui/skins/default/build_slot_empty.png")
click("preset_slot4")
assert(ui("preset_option1").visible and ui("preset_option1").image_index==1)
click("preset_option1"); click("preset_save")
assert(save.changeling_cult_management_preset.levels[4]~="")
assert(not ui("preset_option1").visible)

-- Ordinary production excludes conversions. Change-type mode retains every
-- same/higher-tier alternative and places it according to the source branch.
entries={}
job("wei",70,growth.."symbiotic_1")
job("wei",70,growth.."parasitic_1")
job("hai",71,growth.."symbiotic_2")
job("wei",72,growth.."parasitic_1",growth.."symbiotic_1",100)
job("wei",72,growth.."parasitic_2",growth.."symbiotic_1",200)
job("wei",72,growth.."parasitic_3",growth.."symbiotic_1",300)
job("hai",73,growth.."symbiotic_1",growth.."parasitic_1",100)
job("hai",74,growth.."parasitic_1",growth.."symbiotic_2",100) -- forbidden downgrade
rescan(); click("books")
assert(ui("books_lane_place1").text=="hai" and ui("books_lane_place2").text=="wei")
assert(not ui("books_lane_pick3").visible and not ui("supplies_lane_pick2").visible)
assert(ui("books_lane_gain1").text=="+4 грим./ход\n+2 рес./ход")
click("change_type")
assert(ui("books_lane_heading").text:find("Симбионт > Паразит",1,true))
assert(ui("supplies_lane_heading").text:find("Паразит > Симбионт",1,true))
assert(ui("books_lane_pick3").visible and not ui("books_lane_pick4").visible)
assert(ui("books_lane_gain1").text=="+4 грим./ход\n+7 рес./ход")
assert(ui("books_lane_gain2").text=="+0 грим./ход\n+4 рес./ход")
assert(ui("books_lane_gain3").text=="-4 грим./ход\n+1 рес./ход")
assert(ui("supplies_lane_gain1").text=="+4 грим./ход\n-1 рес./ход")
click("books_lane_pick2")
assert(ui("books_lane_selection2").visible and ui("total").text=="Всего   200 зол. · 10 рес.")
click("books_lane_all")
assert(not ui("clear").enabled, "Every alternative on this page refers to the same selected slot")
click("books_lane_all")
assert(ui("total").text=="Всего   300 зол. · 10 рес.", "A page selects only its first alternative per slot")
click("books_lane_pick2")
click("supplies_lane_all")
assert(ui("total").text=="Всего   300 зол. · 20 рес.")
click("change_type") -- chosen conversions survive return to ordinary work
assert(ui("total").text=="Всего   300 зол. · 20 рес.")
click("gold"); assert(ui("total").text=="Всего   300 зол. · 20 рес.")
click("clear")

-- Per-column pages and sorting are independent; filters apply to both columns
-- and remain attached to their category.
entries={}; gold,supplies=20000,200
for i=1,6 do
    local name="extra"..i
    locations[name]=region(name,160*i)
    job(name,80+i,income,nil,1000)
    job(name,90+i,parasitic,nil,100*i)
    job(name,100+i,growth.."symbiotic_3")
    job(name,110+i,growth.."parasitic_3")
end
rescan(); click("gold")
assert(ui("books_lane_place1").text=="extra6" and ui("supplies_lane_place1").text=="extra1")
click("supplies_lane_next")
assert(ui("supplies_lane_page").text=="2 / 2")
click("books_lane_heading")
assert(ui("books_lane_place1").text=="extra1" and ui("supplies_lane_page").text=="2 / 2")
assert(ui("supplies_lane_place1").text=="extra5")
click("books"); click("gold")
assert(ui("books_lane_place1").text=="extra1", "Gold keeps its own sort direction")
click("books")
assert(ui("books_lane_place1").text=="extra1", "Book sorting is independent from gold")
click("books_lane_heading")
assert(ui("books_lane_place1").text=="extra6")
click("supplies_lane_next")
click("books_lane_heading")
assert(ui("supplies_lane_page").text=="2 / 2", "Sorting left preserves the right page")
click("heading_effect"); click("filter_option_2_5"); click("filter_done")
assert(ui("books_lane_pick1").visible and ui("supplies_lane_pick1").visible)
click("gold"); click("heading_effect"); click("filter_option_1_3"); click("filter_done")
assert(ui("books_lane_place1").text=="extra5" and not ui("books_lane_pick3").visible)
assert(not ui("supplies_lane_pick1").visible, "Gold gain threshold filters both branches")
click("books")
assert(ui("filter_reset").visible and ui("supplies_lane_pick1").visible, "Book filter survives switching categories")
click("filter_reset"); click("gold")
assert(not ui("supplies_lane_pick1").visible, "Clearing book filters leaves gold filters intact")
click("filter_reset"); click("books")

-- A page operation must not invoke native pattern functions with patterns.
local native_find,native_match = string.find,string.match
string.find=function(value,pattern,init,plain)
    assert(plain==true,"Mass selection must not parse a native pattern")
    return native_find(value,pattern,init,plain)
end
string.match=function() error("Mass selection must not call native match") end
local mass_ok,mass_error=pcall(function()
    click("books_lane_all")
    assert(ui("total").text=="Всего   4000 зол. · 40 рес.")
    for i=1,4 do assert(ui("books_lane_selection"..i).visible) end
    click("books_lane_all"); assert(not ui("clear").enabled)
end)
string.find,string.match=native_find,native_match
assert(mass_ok,mass_error)

-- Spread is also split by branch, and zero-target empty sites are not offered.
entries={}
neighbors("expand",1); neighbors("wei",0); neighbors("hai",0)
job("expand",140,expansion.."symbiotic_1")
job("expand",140,spread)
add_site("wei",141,spread,"remove")
rescan(); open_spread("spread")
assert(ui("books_lane_place1").text=="expand" and ui("supplies_lane_place1").text=="expand")
assert(ui("books_lane_gain1").text=="1 соседей\nЕсть распространение")
click("books_lane_pick1")
click("heading_effect")
assert(ui("spread_mode").visible and ui("spread_mode").text=="Режим: Улучшение")
click("filter_option_1_2")
click("spread_mode")
assert(ui("spread_mode").visible and ui("spread_mode").text=="Режим: Снос",
    "The spread filter stays open when changing to demolition")
assert(ui("spread").state=="selected" and not ui("remove").visible,
    "Demolition belongs to the single Spread navigation tab")
assert(ui("total").text=="Всего   1000 зол. · 10 рес.","Mode changes preserve selected upgrades")
click("heading_place"); click("filter_option_1_2"); click("filter_done")
assert(ui("sort").text:find("Режим: Снос",1,true),"The list always identifies the current spread mode")
click("gold"); click("spread")
assert(not ui("change_type").visible and ui("place1").text=="wei","Spread remembers its mode after visiting another tab")
click("heading_place")
assert(ui("filter_option_1_2").state=="selected","Demolition keeps its own tier filter")
click("spread_mode"); click("heading_effect")
assert(ui("filter_option_1_2").state=="selected","Improvement keeps its region-count filter")
click("filter_reset"); click("filter_done"); click("clear")
open_spread("remove"); click("filter_reset")
assert(not ui("change_type").visible and ui("place1").text=="wei")
click("pick1"); neighbors("wei",1)
local before_remove=#issued
click("review"); click("review")
assert(#issued==before_remove and ui("feedback").text:find("Пропущено",1,true), "New targets invalidate selected demolition")
click("clear"); neighbors("wei",0)
rescan(); open_spread("remove"); click("pick1"); click("review")
neighbors("wei",1); click("review")
assert(#issued==before_remove and ui("feedback").text:find("Условия изменились",1,true), "Demolition is rechecked at final dispatch")
flush()

-- Spread construction is checked both at review and at final dispatch.
click("clear"); open_spread("spread"); click("books_lane_pick1")
neighbors("expand",0)
click("review"); click("review")
assert(#issued==before_remove and ui("feedback").text:find("Пропущено",1,true), "No-target spread construction cannot pass review")
click("clear"); rescan(); open_spread("spread")
assert(not ui("books_lane_pick1").visible and not ui("supplies_lane_pick1").visible)
neighbors("expand",1); rescan(); open_spread("spread")
assert(ui("books_lane_pick1").visible, "A newly available target restores a construction recommendation")
click("books_lane_pick1")
env.native.spread_state=function() return true,true end
click("review")
assert(not ui("review").text:find("Поставить",1,true), "A newly queued spread in another slot invalidates a preserved selection")
env.native.spread_state=nil
click("clear")
click("books_lane_pick1"); click("review")
neighbors("expand",0); click("review")
assert(#issued==before_remove and ui("feedback").text:find("Условия изменились",1,true), "A target disappearing after review prevents dispatch")

-- Accepted demolition disappears while the asynchronous refresh runs.
click("clear"); neighbors("wei",0)
rescan(); open_spread("remove"); click("pick1"); click("review"); click("review")
assert(#issued==before_remove+1 and issued[#issued].kind=="remove")
enqueued[141]=true; step()
assert(not ui("pick1").visible, "Accepted demolition is removed before the rescan completes")
flush()
assert(not ui("pick1").visible)

neighbors("wei",0); neighbors("hai",0)
add_site("wei",241,spread,"remove"); add_site("hai",242,spread,"remove")
rescan(); open_spread("remove")
assert(ui("sort_direction").visible, "Dismantle must retain its sort direction control")
local first_remove=ui("place1").text
click("sort_direction")
assert(ui("place1").text~=first_remove, "Dismantle direction must actually reverse the visible rows")

-- Cults created after the turn-start scan must appear in an already open panel,
-- including when the player has no construction preset configured.
click("clear"); click("preset")
for i=1,4 do click("preset_slot"..i); click("picker_clear") end
click("mode"); click("mode"); click("preset_save")
assert(save.changeling_cult_management_preset.mode=="off")
entries={}; rescan(); click("books")
assert(not ui("books_lane_pick1").visible)
job("new",321,growth.."symbiotic_1")
event("ForeignSlotManagerCreatedEvent", {
    requesting_faction=function() return {name=function() return key end} end,
    is_allied=function() return false end,region=function() return locations.new end,
})
flush()
assert(ui("books_lane_pick1").visible and ui("books_lane_place1").text=="new",
    "A new cult must appear without reopening the panel, even with no preset")

-- The preset overview inventories all cults, including those with no available
-- jobs, and counts pending construction as an existing economic category.
entries={}
env.native.building_state=function(manager) return manager.economy end
for i=1,9 do
    local name="econ"..i
    locations[name]=region(name,0)
    add_site(name,400+i)
    local manager=entries[#entries]
    manager.no_jobs=true
    manager.economy={present={gold=i==1 or i>=8,books=i==2 or i>=8},pending={books=i==9}}
end
locations.built=region("built",0)
add_site("built",499)
entries[#entries].no_jobs=true
entries[#entries].economy={present={},pending={}}
entries[#entries].slots=function() return list({
    {has_building=function() return true end,building=function() return parasitic end},
    {has_building=function() return true end,building=function() return growth.."symbiotic_3" end},
}) end
rescan(); click("preset")
assert(ui("preset_missing_heading").visible and ui("preset_missing_heading").text:find("7",1,true))
assert(ui("preset_offer").text:find("Культов в списке: 7",1,true) and open.tooltip:find("7",1,true),
    "Preset counter, overview and opener must use current inventory, never historical pending")
assert(ui("preset_missing_place1").text=="econ1" and ui("preset_missing_status1").text=="Нет гримуаров")
assert(ui("preset_missing_place2").text=="econ2" and ui("preset_missing_status2").text=="Нет дохода")
assert(ui("preset_missing_status3").text=="Нет дохода и гримуаров")
click("preset_missing_next")
assert(ui("preset_missing_page").text=="2 / 2" and ui("preset_missing_place1").text=="econ7")
assert(not ui("preset_missing_bg2").visible)
click("preset_missing_previous")
assert(ui("preset_missing_page").text=="1 / 2")
click("preset_slot3")
assert(ui("preset_option16").visible and ui("preset_missing_place1").visible)
assert(not ui("mode").visible and not ui("preset_save").visible,
    "The compact picker must hide the settings it overlays")
click("picker_cancel")
assert(ui("mode").visible and ui("preset_save").visible)
click("gold")
assert(not ui("preset_missing_heading").visible and not ui("preset_missing_bg1").visible,
    "The overview belongs only to the preset page")

-- Manual application fills only absent categories, including when the selected
-- old cult was never in the new-cult inbox. Existing/queued branches are kept.
entries={}
locations.partial=region("partial",100)
add_site("partial",600,growth.."symbiotic_1")
entries[1].job.slot_index=1
entries[1].economy={present={gold=true,diplomacy=true},pending={gold=true}}
locations.second=region("second",100)
add_site("second",601,growth.."symbiotic_1")
entries[2].job.slot_index=1
entries[2].economy={present={gold=true,diplomacy=true},pending={}}
rescan();click("preset")
for i,index in ipairs({2,1,4}) do click("preset_slot"..i);click("preset_option"..index) end
local before_preset=#issued
click("preset_missing_pick1")
assert(#issued==before_preset and ui("total").text=="Всего   1000 зол. · 10 рес.",
    "Selecting builds only missing grimoires and does not issue orders yet")
assert(ui("queue_items").text:find("partial",1,true) and ui("review").text=="Проверить очередь")
click("preset_missing_pick2")
assert(ui("total").text=="Всего   2000 зол. · 20 рес." and ui("preset_missing_selection1").visible
    and ui("preset_missing_selection2").visible,"Several cults share one selection queue")
click("preset_missing_pick1")
assert(ui("total").text=="Всего   1000 зол. · 10 рес." and ui("preset_missing_selection2").visible)
click("preset_missing_pick1")
click("preset_slot1");click("preset_option10")
assert(ui("total").text=="Всего   2000 зол. · 20 рес.","Editing icons preserves previously selected jobs")
click("books");click("preset")
assert(ui("preset_missing_selection1").visible and ui("preset_missing_selection2").visible)
assert(ui("preset_missing_all").text=="Снять страницу")
click("preset_missing_all");assert(not ui("clear").enabled)
click("preset_missing_all");assert(ui("total").text=="Всего   2000 зол. · 20 рес.")
click("review")
assert(#issued==before_preset and ui("review").text=="Поставить в очередь")
click("review")
assert(#issued==before_preset+1 and issued[#issued].region=="partial" and issued[#issued].level==growth.."symbiotic_1")
enqueued[600],enqueued[601]=true,true
for _,manager in ipairs(entries) do manager.economy.present.books=true;manager.economy.pending.books=true end
flush()
assert(#issued==before_preset+2 and issued[#issued].region=="second")
assert(not ui("clear").enabled and ui("preset_offer").text:find("Культов в списке: 0",1,true))
assert(open.tooltip:find("0",1,true))

-- Page selection has the same behavior as ordinary rows: preserve another
-- page and unrelated work, allow selection while unaffordable, and clear all.
entries={}
locations.regular=region("regular",100)
job("regular",800,growth.."symbiotic_2",growth.."symbiotic_1")
entries[1].economy={present={gold=true,books=true},pending={}}
rescan();click("books");click("books_lane_pick1")
for i=1,7 do
    local name="page"..i;locations[name]=region(name,100);add_site(name,810+i,growth.."symbiotic_1")
    entries[#entries].job.slot_index=1
    entries[#entries].economy={present={gold=true,diplomacy=true},pending={}}
end
rescan();click("preset")
gold,supplies=0,0
local saved_find,saved_match=string.find,string.match
string.find=function(value,pattern,init,plain) assert(plain==true);return saved_find(value,pattern,init,plain) end
string.match=function() error("Preset page selection must not invoke native patterns") end
local bulk_ok,bulk_error=pcall(function() click("preset_missing_all") end)
string.find,string.match=saved_find,saved_match
assert(bulk_ok,bulk_error)
assert(ui("total").text=="Всего   7000 зол. · 70 рес.","Preset page preserves ordinary selections and permits shortages")
local before_bulk=#issued
click("review")
assert(#issued==before_bulk and not ui("review").enabled and ui("feedback").text:find("Не хватает",1,true))
gold,supplies=20000,200
click("preset_missing_next");click("preset_missing_pick1")
assert(ui("total").text=="Всего   8000 зол. · 80 рес.")
click("gold");click("preset")
assert(ui("preset_missing_page").text=="2 / 2" and ui("preset_missing_selection1").visible)
click("preset_missing_previous");click("preset_missing_all")
assert(ui("total").text=="Всего   2000 зол. · 20 рес.","Deselecting page preserves the other page and ordinary work")
click("preset_missing_next")
assert(ui("preset_missing_pick1").text=="Убрать")
click("clear")
assert(ui("preset_missing_pick1").text=="Выбрать" and not ui("clear").enabled)
entries={entries[1]}
rescan();click("books");click("books_lane_pick1");click("review")
assert(ui("review").text=="Поставить в очередь")
rescan()
assert(ui("review").text=="Поставить в очередь" and ui("total").text=="Всего   1000 зол. · 10 рес.",
    "Inventory refresh must preserve an ordinary prepared queue with no preset target")

-- A preset reserves slots already selected through ordinary tabs and skips
-- those categories, so deselecting the preset cannot erase unrelated work.
click("clear");entries={}
locations.reserve=region("reserve",100)
job("reserve",900,income)
entries[1].economy={present={diplomacy=true},pending={}}
local regular_scan=env.native.scan
env.native.scan=function(faction,buildings,name)
    if name~="reserve" then return regular_scan(faction,buildings,name) end
    return {
        {region=name,slot=900,slot_index=0,kind="build",level=growth.."symbiotic_1",gold=1000,supplies=10,turns=2},
        {region=name,slot=901,slot_index=1,kind="build",level=growth.."symbiotic_1",gold=1000,supplies=10,turns=2},
    }
end
rescan();click("gold");click("filter_reset");click("books_lane_pick1")
click("preset");click("preset_missing_pick1")
assert(ui("total").text=="Всего   2000 зол. · 20 рес.","Preset adds only missing books in an unreserved slot")
click("preset_missing_pick1")
assert(ui("total").text=="Всего   1000 зол. · 10 рес.","Removing a preset preserves the income selected through its ordinary tab")
env.native.scan=regular_scan

click("clear");entries={}
locations.zero=region("zero",0)
job("zero",950,"wh3_dlc24_tze_the_changeling_income_symbiotic_2",income)
entries[1].economy={present={gold=true},pending={}}
rescan();click("gold")
assert(ui("books_lane_pick1").visible and ui("books_lane_gain1").text=="+0.0 зол./ход\nДоход без изменений",
    "An available zero-income upgrade must be rendered without a payback claim")

click("clear");entries={}
local other_prefix="wh3_dlc24_tze_the_changeling_"
job("wei",1001,other_prefix.."diplomacy_symbiotic_2",other_prefix.."diplomacy_symbiotic_1",1500)
job("wei",1002,other_prefix.."caster_2",other_prefix.."caster_1",3000)
job("hai",1003,other_prefix.."diplomacy_parasitic_2",other_prefix.."diplomacy_parasitic_1",2000)
job("wei",1001,other_prefix.."diplomacy_parasitic_2",other_prefix.."diplomacy_symbiotic_1",500)
job("wei",1004,other_prefix.."flamer_3",other_prefix.."flamer_2",4000)
add_site("new",1005,other_prefix.."caster_1")
for _,manager in ipairs(entries) do manager.economy={present={},pending={}} end
rescan();click("other")
assert(ui("other").state=="selected" and ui("pick4").visible and not ui("pick5").visible)
assert(not ui("books_lane_heading").visible and ui("other_sort").visible)
assert(ui("effect1").text=="Симбионт\nI > II")
click("other_sort")
assert(ui("building1").text:find("IV",1,true),"Other chains display their verified fourth level")
click("other_sort");click("pick1");click("pick3")
assert(ui("total").text=="Всего   4500 зол. · 20 рес.","Different buildings in one cult remain separately selectable")
click("all")
assert(ui("total").text=="Всего   10500 зол. · 40 рес.")
click("all");assert(not ui("clear").enabled)
click("heading_effect");click("filter_option_1_3");click("filter_done")
assert(ui("pick2").visible and not ui("pick3").visible and ui("effect1").text:find("Военная",1,true))
click("filter_reset");click("change_type")
assert(ui("pick1").visible and not ui("pick2").visible
    and ui("effect1").text=="Симбионт I > Паразит II","Cross-branch diplomacy appears only with type-change enabled")
click("pick1");click("change_type")
assert(ui("total").text=="Всего   500 зол. · 10 рес.","Explicitly selected conversions survive returning to ordinary improvements")
click("clear");entries={};add_site("new",1050,income)
entries[1].economy={present={},pending={}}
rescan();click("gold")
assert(not ui("books_lane_pick1").visible and not ui("supplies_lane_pick1").visible,
    "Ordinary tabs never offer new buildings in empty cult slots")

-- Preferred slot comes from the full preset, including already fulfilled
-- categories. Wrong-slot candidates must not win merely by scan order.
click("clear");entries={}
locations.placed=region("placed",100)
add_site("placed",1100,growth.."symbiotic_1")
entries[1].economy={present={gold=true,diplomacy=true},pending={}}
local default_scan=env.native.scan
env.native.scan=function(faction,buildings,name)
    if name~="placed" then return default_scan(faction,buildings,name) end
    return {
        {region=name,slot=1100,slot_index=0,kind="build",level=growth.."symbiotic_1",gold=1000,supplies=10,turns=2},
        {region=name,slot=1101,slot_index=1,kind="build",level=growth.."symbiotic_1",gold=1000,supplies=10,turns=2},
    }
end
rescan();click("preset");click("preset_missing_pick1")
local before_placed=#issued
click("review");click("review")
assert(#issued==before_placed+1 and issued[#issued].slot==1101 and issued[#issued].slot_index==1,
    "The second icon places books in native slot1, after the first configured category was skipped")
enqueued[1101]=true;entries[1].economy.present.books=true;flush()
entries[1].economy.present.books=nil
env.native.scan=function() return {{region="placed",slot=1100,slot_index=0,kind="build",level=growth.."symbiotic_1",gold=1000,supplies=10,turns=2}} end
rescan();click("preset_missing_pick1")
assert(not ui("clear").enabled and ui("feedback").text:find("Ячейки пресета",1,true),
    "An unavailable preferred slot never silently falls back to another empty one")
env.native.scan=default_scan

click("clear");entries={}
locations.misplaced=region("misplaced",100)
job("misplaced",1200,"wh3_dlc24_tze_the_changeling_income_symbiotic_2",income)
entries[1].job.slot_index=2
entries[1].economy={present={gold=true},pending={}}
rescan();click("preset_slot1");click("preset_option2");click("preset_save");click("gold")
assert(ui("books_lane_pick1").visible,"Existing buildings remain upgradeable outside their preset-preferred slot")
click("books_lane_pick1");click("review")
local before_misplaced=#issued
click("review")
assert(#issued==before_misplaced+1 and issued[#issued].slot==1200 and issued[#issued].slot_index==2,
    "An existing income upgrade stays in its current native slot even when preset prefers slot0")
enqueued[1200]=true;flush()
assert(panel.x==180 and panel.y==120,"Rendering, scanning and queue changes never recenter the moved panel")
print("Cult management campaign: branch columns, change-type alternatives, shared queue, independent sorting/paging/filters, presets and target revalidation passed")
math.huge=standard_huge
return {env=env,ui=ui,click=click,rescan=rescan,job=job,open=open}
