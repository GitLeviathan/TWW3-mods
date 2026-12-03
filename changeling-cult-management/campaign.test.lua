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
        foreign_slot_manager_for_faction=function() return {is_null_interface=function() return false end} end,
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
        region=function() return locations[name] end,
        slots=function() return list({{has_building=function() return false end}}) end,
        job={region=name, slot=slot, kind=kind or "build", level=level or income,
            current=kind == "remove" and level or nil, gold=kind == "remove" and 0 or 1000,
            supplies=kind == "remove" and 0 or 10, turns=2},
    }
end
add_site("wei", 5)
add_site("hai", 9)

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
local root = {Dimensions=function() return 1920,1080 end}
local provinces_open = true
local provinces = {Visible=function() return true end,
    CurrentState=function() return provinces_open and "selected_hover" or "active" end}
local header = {Visible=function() return true end, Position=function() return 1550,256 end,
    Dimensions=function() return 345,34 end}
function open:MoveTo(x, y) self.x, self.y = x, y end
function open:Dimensions() return 34,34 end
function open:PropagatePriority(value) self.priority = value end
local env = setmetatable({catalog=catalog, management=management}, {__index=_G})
env.out = function() end
env.common = {get_localised_string=function(name) return name end}
env.find_uicomponent = function(parent,id)
    if parent == root then
        if id == "tab_regions" then return provinces end
        if id == "dropdown_regions" then return header end
    elseif parent == header and id == "panel" then return header end
    return buttons[id]
end
env.native = {
    scan_manager=function(manager,_,jobs)
        if not enqueued[manager.job.slot] then jobs[#jobs+1] = manager.job end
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

assert(open.parent == root, "Cult launcher must be anchored to the screen root")
assert(open.x and open.x > 1722 and open.y >= 256, "Cult launcher must be at the right of the provinces heading")
provinces_open = false
env.place_opener()
assert(not open:Visible(), "Closing Provinces must hide the cult launcher")
click("open")
assert(not panel:Visible(), "A hidden launcher must not open the cult panel")
provinces_open = true
env.place_opener()
assert(open:Visible() and open.enabled and open.priority > 20, "Cult launcher must be visible and clickable above the HUD")
assert(open.path:sub(-9) == ".twui.xml", "Cult launcher must load the full layout path")
click("open")
assert(panel:Visible())
assert(panel.path:sub(-9) == ".twui.xml", "Cult panel must load the full layout path")
flush()
assert(buttons.cmgr_place1.text=="wei" and buttons.cmgr_place2.text=="hai")
assert(buttons.cmgr_effect1.text:match("^%+%d+ зол%. / ход\nОкупаемость: %d+%.%d х%.$"), "Show only gold per turn and payback")
click("pick1")
click("sort_direction")
assert(buttons.cmgr_place1.text=="hai" and buttons.cmgr_place2.text=="wei")
assert(buttons.cmgr_pick2.text=="Убрать", "Changing direction preserves selected work")
click("books")
click("gold")
assert(buttons.cmgr_place1.text=="hai", "Direction is remembered per tab")
click("sort_direction")
assert(buttons.cmgr_place1.text=="wei" and buttons.cmgr_place2.text=="hai")
click("clear")
click("all")
click("review")
assert(#issued==0 and buttons.cmgr_review.text=="Поставить в очередь")
click("review")
assert(#issued==1 and issued[1].region=="wei")
step()
assert(#issued==1, "Second job was sent before the first had entered the native queue")
enqueued[5]=true
step()
assert(#issued==2 and issued[2].region=="hai")
enqueued[9]=true
flush()
assert(buttons.cmgr_feedback.text:find("2 из 2",1,true))

add_site("new",12)
event("ForeignSlotManagerCreatedEvent", {
    requesting_faction=function() return {name=function() return key end} end,
    is_allied=function() return false end, region=function() return locations.new end,
})
assert(open.text==nil and open.tooltip:find("1",1,true) and #issued==2)
click("preset")
click("preset_apply")
assert(#issued==2 and buttons.cmgr_review.text=="Поставить в очередь")
supplies=0
click("review")
assert(#issued==2 and buttons.cmgr_feedback.text:find("Не хватает",1,true))
supplies=50
click("review")
assert(#issued==3 and issued[3].region=="new")
enqueued[12]=true
flush()
assert(open.text==nil and open.tooltip=="Управление культами")

add_site("wei",15,spread,"remove")
add_site("hai",16,spread,"remove")
add_site("expand",17,spread,"build")
click("open")
click("open")
flush()
click("spread")
assert(buttons.cmgr_heading_effect.text=="Доступные регионы")
assert(buttons.cmgr_effect1.text=="1\nНет строения распространения")
click("heading_effect")
assert(buttons.cmgr_filter_option_1_3.visible and not buttons.cmgr_place1.visible)
click("filter_option_1_3")
assert(buttons.cmgr_filter_done.text=="Показать (0)")
click("filter_done")
assert(not buttons.cmgr_place1.visible)
click("remove")
assert(buttons.cmgr_place1.visible)
click("spread")
assert(not buttons.cmgr_place1.visible)
click("filter_reset")
assert(buttons.cmgr_place1.visible)
click("heading_place")
assert(not buttons.cmgr_filter_label_3.visible and not buttons.cmgr_filter_option_3_2.visible,
    "Only presence and current level filters belong in the building column")
click("filter_option_1_2")
click("filter_option_2_1")
click("filter_done")
assert(buttons.cmgr_place1.visible)
click("filter_reset")
click("remove")
assert(buttons.cmgr_place1.text=="hai" and buttons.cmgr_place2.text=="wei")
click("pick1")
click("review")
click("review")
enqueued[16]=true
step()
assert(buttons.cmgr_place1.visible and buttons.cmgr_place1.text=="wei", "Keep other settlements visible while refreshing after dismantling")
assert(not buttons.cmgr_pick1.enabled, "Wait for fresh data before choosing another job")
flush()
assert(buttons.cmgr_pick1.enabled)

click("preset")
assert(buttons.cmgr_preset_slot4.visible, "A new cult has four preset slots")
assert(buttons.cmgr_preset_slot4.image=="ui/skins/default/build_slot_empty.png" and buttons.cmgr_preset_slot4.image_index==1)
click("preset_slot4")
assert(buttons.cmgr_preset_option1.visible and buttons.cmgr_preset_option1.image:find("ui/buildings/icons/",1,true))
local before = save.changeling_cult_management_preset.levels[4]
click("preset_option1")
click("preset_save")
assert(save.changeling_cult_management_preset.levels[4] ~= before, "The icon chooser writes to the selected fourth slot")
assert(not buttons.cmgr_preset_option1.visible)
-- Two native alternatives for the same occupied slot, plus another cult.
local parasitic1 = "wh3_dlc24_tze_the_changeling_income_parasitic_1"
local parasitic2 = "wh3_dlc24_tze_the_changeling_income_parasitic_2"
locations.wei.gdp = function() return 200 end
locations.hai.gdp = function() return 100 end
local function add_conversion(name,slot,level,cost)
    add_site(name,slot,level,"upgrade")
    local job = entries[#entries].job
    job.current,job.gold = income,cost
end
add_conversion("wei",30,parasitic1,100)
add_conversion("wei",30,parasitic2,600)
add_conversion("hai",31,parasitic1,400)
click("clear")
click("open"); click("open"); flush()
click("conversion")
assert(buttons.cmgr_conversion.state=="selected" and buttons.cmgr_place1.text=="wei")
assert(buttons.cmgr_building1.text:find("Симбиоз I > Паразитизм I",1,true))
assert(buttons.cmgr_effect1.text=="100 > 150 зол. / ход\n+50 · окупаемость: 2.0 х.")
assert(buttons.cmgr_pick3.visible and not buttons.cmgr_pick4.visible, "Retain both alternatives and the other cult")
click("pick1"); click("pick2")
assert(buttons.cmgr_pick1.text=="Выбрать" and buttons.cmgr_pick2.text=="Убрать")
assert(buttons.cmgr_total.text=="Всего   600 зол. · 10 рес.")
click("all")
assert(buttons.cmgr_pick2.text=="Убрать" and buttons.cmgr_total.text=="Всего   1000 зол. · 20 рес.",
    "Selecting a page preserves a manually chosen alternative")
click("pick3")
click("sort_direction")
assert(buttons.cmgr_place1.text=="hai" and buttons.cmgr_pick2.text=="Убрать")
click("gold"); click("conversion")
assert(buttons.cmgr_place1.text=="hai", "Replacement tab remembers direction and selection")
click("sort_direction"); click("clear"); click("all")
assert(buttons.cmgr_pick1.text=="Убрать" and buttons.cmgr_pick2.text=="Выбрать" and buttons.cmgr_pick3.text=="Убрать")
assert(buttons.cmgr_total.text=="Всего   500 зол. · 20 рес.", "Page picks first alternative per slot")
assert(buttons.cmgr_all.text=="Снять на странице")
click("all")
assert(not buttons.cmgr_clear.enabled, "Page toggle clears both distinct slots")
click("heading_place")
assert(buttons.cmgr_filter_label_1.text=="Текущий уровень" and not buttons.cmgr_filter_label_2.visible)
click("filter_option_1_3"); click("filter_done")
assert(not buttons.cmgr_place1.visible)
click("filter_reset")
click("heading_effect"); click("filter_option_1_3"); click("filter_done")
assert(not buttons.cmgr_pick1.visible, "No conversion reaches the 250 gain threshold")
click("heading_effect"); click("filter_option_1_2"); click("filter_done")
assert(buttons.cmgr_pick1.visible and buttons.cmgr_pick2.visible and not buttons.cmgr_pick3.visible,
    "The 100 gain threshold retains the higher-tier option and the other cult")
click("filter_reset")
click("pick2"); click("pick3"); click("review")
assert(buttons.cmgr_review.text=="Поставить в очередь" and buttons.cmgr_total.text=="Всего   1000 зол. · 20 рес.")
local previous_issued = #issued
click("review")
assert(#issued==previous_issued+1 and issued[#issued].kind=="upgrade" and issued[#issued].level==parasitic2)
enqueued[30]=true; step()
assert(#issued==previous_issued+2 and issued[#issued].slot==31)
enqueued[31]=true; flush()
assert(buttons.cmgr_feedback.text:find("2 из 2",1,true))
-- Alternatives for one slot are on opposite sides of a page boundary.
add_conversion("wei",40,parasitic1,100)
add_conversion("wei",40,parasitic2,2000)
for slot=41,45 do add_conversion("hai",slot,parasitic1,300) end
locations.new.gdp = function() return 299 end
add_conversion("new",50,parasitic1,100)
click("open"); click("open"); flush()
click("next")
click("pick1") -- higher-tier alternative, on page 2
click("previous")
click("all")
assert(buttons.cmgr_total.text=="Всего   3500 зол. · 60 рес.")
assert(buttons.cmgr_all.text=="Снять на странице", "Page toggle must recognize a selected alternative on another page")
click("all")
assert(not buttons.cmgr_clear.enabled)
click("next")
assert(buttons.cmgr_effect2.text=="149.5 > 150 зол. / ход\n+0.5 · окупаемость: 200.0 х.",
    "Fractional income comparison must agree with the displayed gain and payback")
add_site("hai",60,parasitic2,"upgrade")
entries[#entries].job.current = parasitic1
add_site("wei",61,"wh3_dlc24_tze_the_changeling_income_symbiotic_2","upgrade")
entries[#entries].job.current = income
click("open"); click("open"); flush(); click("gold")
assert(buttons.cmgr_place1.text=="hai" and buttons.cmgr_place2.text=="wei")
assert(buttons.cmgr_building1.text:find("паразитизм",1,true) and buttons.cmgr_building2.text:find("симбиоз",1,true),
    "Income panel must show upgrades from both branches")
assert(buttons.cmgr_effect1.text=="+150 зол. / ход\nОкупаемость: 6.7 х.")
click("pick1"); click("review")
assert(buttons.cmgr_review.text=="Поставить в очередь", "Parasitic upgrades use the ordinary confirmation flow")
click("clear")
local growth = "wh3_dlc24_tze_the_changeling_growth_"
add_site("wei",70,growth.."symbiotic_1","build")
add_site("wei",70,growth.."parasitic_1","build")
add_site("hai",71,growth.."symbiotic_2","build")
click("open"); click("open"); flush(); click("books")
assert(buttons.cmgr_books_lane_place1.text=="hai" and buttons.cmgr_supplies_lane_place1.text=="wei")
assert(buttons.cmgr_books_lane_gain1.text=="+12 грим./ход\n+4 рес./ход" and buttons.cmgr_supplies_lane_gain1.text=="+4 грим./ход\n+3 рес./ход")
assert(not buttons.cmgr_supplies_lane_pick2.visible, "Only parasitic targets belong on the right")
assert(buttons.cmgr_books_lane_heading.text:find("Симбиотический",1,true)
    and buttons.cmgr_supplies_lane_heading.text:find("Паразитический",1,true))
assert(not buttons.cmgr_pick1.visible and buttons.cmgr_books_lane_pick1.visible)
click("books_lane_pick2")
assert(buttons.cmgr_books_lane_selection2.visible, "Chosen work highlights the full row")
click("supplies_lane_pick1")
assert(not buttons.cmgr_books_lane_selection2.visible and buttons.cmgr_supplies_lane_selection1.visible,
    "The two lists share a single selected alternative per slot")
assert(buttons.cmgr_total.text=="Всего   1000 зол. · 10 рес.")
click("books_lane_heading")
assert(buttons.cmgr_books_lane_place1.text=="wei" and buttons.cmgr_supplies_lane_place1.text=="wei",
    "Each list has independent production sorting")
click("books_lane_all")
assert(buttons.cmgr_total.text=="Всего   2000 зол. · 20 рес.")
click("heading_effect")
assert(not buttons.cmgr_books_lane_pick1.visible and buttons.cmgr_filter_label_2.text=="Ресурсы за ход")
click("filter_option_2_5"); click("filter_done")
assert(buttons.cmgr_books_lane_place1.text=="hai" and not buttons.cmgr_supplies_lane_pick1.visible)
click("filter_reset")
for i=1,6 do
    local name="extra"..i
    locations[name]=region(name,100)
    add_site(name,80+i,growth.."parasitic_3","build")
    add_site(name,80+i,growth.."symbiotic_3","build")
end
click("open"); click("open"); flush(); click("books")
click("supplies_lane_next")
assert(buttons.cmgr_supplies_lane_page.text=="2 / 2")
click("books_lane_heading")
assert(buttons.cmgr_supplies_lane_page.text=="2 / 2", "Sorting one list must preserve the other list's page")
click("gold")
assert(not buttons.cmgr_books_lane_pick1.visible and buttons.cmgr_pick1.visible)
click("books"); click("clear")
local native_find, native_match = string.find, string.match
string.find, string.match = function() error("Native pattern lookup used by lane action") end,
    function() error("Native pattern matching used by lane action") end
local lane_ok, lane_error = pcall(function()
    click("books_lane_all")
    assert(buttons.cmgr_total.text=="Всего   5000 зол. · 50 рес.", "A full page must select five jobs without native pattern parsing")
    for i=1,5 do assert(buttons["cmgr_books_lane_selection"..i].visible) end
    click("books_lane_all")
    assert(not buttons.cmgr_clear.enabled, "Second full-page click must clear the five jobs")
end)
string.find, string.match = native_find, native_match
assert(lane_ok,lane_error)
for i=1,5 do click("books_lane_pick"..i) end
assert(buttons.cmgr_total.text=="Всего   5000 зол. · 50 рес.", "Individual and page selection must produce the same queue")
click("books_lane_all")
assert(not buttons.cmgr_clear.enabled)
print("Cult management campaign: opening, ranked rows, native queue sequencing, offer, insufficient resources and completion passed")
