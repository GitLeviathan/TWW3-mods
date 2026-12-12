local faction_key = "wh3_dlc24_tze_the_deceivers"
local context_prefix = "changeling_cult_tracker_"
local slot_template = "wh3_dlc24_tze_cult_changeling"

local function list(items)
    return {
        num_items = function() return #items end,
        item_at = function(_, index) return assert(items[index + 1]) end,
    }
end

local function faction(key)
    return {name = function() return key end, is_null_interface = function() return not key end}
end

local player = faction(faction_key)
local foreign = faction("reikland")
local no_cult = {is_null_interface = function() return true end}

local function region(key, owner, abandoned)
    local result = {owner = owner, neighbors = {}, chance = 0}
    result.name = function() return key end
    result.province_name = function() return result.province or "province_one" end
    result.is_abandoned = function() return abandoned end
    result.owning_faction = function() return result.owner end
    result.adjacent_region_list = function() return list(result.neighbors) end
    result.foreign_slot_manager_for_faction = function(_, key)
        assert(key == faction_key)
        return result.cult or no_cult
    end
    return result
end

local function add_cult(region, template)
    region.cult = {
        is_null_interface = function() return false end,
        region = function() return region end,
        slots = function()
            return list({{template_key = function() return template or slot_template end}})
        end,
    }
    return region.cult
end

local center = region("center", foreign)
local adjacent = region("adjacent", foreign)
local other_adjacent = region("new_settlement", foreign)
local abandoned = region("ruin", foreign, true)
local own = region("own", player)
local vacant_owner = region("no_owner", faction(nil))
local occupied = region("occupied", foreign)
local unrelated = region("unrelated", foreign)
local first_cult = add_cult(center)
local other_cult = add_cult(occupied)
local unrelated_slots = add_cult(unrelated, "allied_outpost")
center.neighbors = {adjacent, other_adjacent, abandoned, own, vacant_owner, occupied, unrelated}
occupied.neighbors = {adjacent}
occupied.chance = 5
unrelated.neighbors = {adjacent}
local cults = {first_cult, other_cult, unrelated_slots}
player.foreign_slot_managers = function() return list(cults) end

local values, listeners, scheduled = {}, {}, {}
local local_faction_key = faction_key
local startup
local writes = 0
local revision_snapshots={}
local tracker_logs={}
out=setmetatable({}, {__call=function(_,value) tracker_logs[#tracker_logs+1]=value end})
local saved_mode="all"
local mode_button={visible=false,SetState=function(self,v) self.state=v end,
    SetTooltipText=function(self,v) self.tooltip=v end,SetInteractive=function() end,
    SetVisible=function(self,v) self.visible=v end,MoveTo=function(self,x,y) self.x,self.y=x,y end,
    Dimensions=function() return 44,44 end,PropagatePriority=function() end}
local glyphs={}
for _,name in ipairs({"present","missing"}) do glyphs["glyph_"..name]={SetVisible=function(self,v) self.visible=v end} end
local provinces_open=true
local ui_root={}
local dropdown={Visible=function() return true end}
local header={Visible=function() return true end,Position=function() return 1550,256 end,Dimensions=function() return 345,34 end}
function find_uicomponent(parent,id)
    if parent==mode_button then return glyphs[id] end
    if parent==ui_root and id=="cmgr_open" then return {Dimensions=function() return 44,44 end} end
    if parent==ui_root and id=="tab_regions" then return {Visible=function() return true end,CurrentState=function() return provinces_open and "selected" or "active" end} end
    if parent==ui_root and id=="dropdown_regions" then return dropdown end
    if parent==dropdown then return header end
end
local test_language = TEST_LANGUAGE or "ru"
local localized = {
    factions_screen_name_wh3_main_ksl_the_ice_court = test_language == "ru" and "Ледяной Двор" or "The Ice Court",
    regions_onscreen_adjacent = "Альтдорф",
    regions_onscreen_center = "Первый культ",
    regions_onscreen_occupied = "Второй культ",
}
common = {
    get_localised_string = function(key) return localized[key] or key end,
    set_context_value = function(key, value)
        writes = writes + 1; values[key] = value
        if key==context_prefix.."revision" then
            local snapshot={}
            for name,item in pairs(values) do snapshot[name]=item end
            revision_snapshots[value]=snapshot
        end
    end,
}
cm = {
    add_first_tick_callback = function(_, callback) startup = callback end,
    get_local_faction_name = function() return local_faction_key end,
    get_faction = function(_, key) assert(key == faction_key); return player end,
    model=function() return {world=function() return {region_manager=function() return {region_list=function() return list({center,adjacent,other_adjacent,abandoned,own,vacant_owner,occupied,unrelated}) end} end} end} end,
    get_saved_value=function() return saved_mode end,
    set_saved_value=function(_,_,value) saved_mode=value end,
    repeat_real_callback=function(_,fn) cm.place_mode_button=fn end,
    get_regions_bonus_value = function(_, region, key)
        assert(key == "the_changeling_cult_adjacent_region_expansion_chance")
        return region.chance
    end,
    callback = function(_, callback) scheduled[#scheduled + 1] = callback end,
}
core = {
    get_ui_root=function() return ui_root end,
    get_or_create_component=function() return mode_button end,
    add_listener = function(_, _, event, predicate, action)
        listeners[event] = function(context) if predicate(context) then action() end end
    end,
}

local function flush()
    local pending = scheduled
    scheduled = {}
    for _, callback in ipairs(pending) do callback() end
end

values[context_prefix.."missing_center"]="1" -- Stale UI context from a previous campaign.
assert(loadfile("changeling_cult_tracker.lua"))()
startup()
flush()
assert(#tracker_logs>0 and tracker_logs[1]:find("CULT_TRACKER|ready|test.8",1,true),"Log startup with the game's callable out table")
assert(tonumber(values[context_prefix.."revision"])>0,"Publish a keyed revision after the initial map data")
assert(values[context_prefix.."map_mode"]=="present" and glyphs.glyph_present.visible,"Retire a saved all-mode by reverting to existing cults")
assert(mode_button.visible and mode_button.x==1791 and mode_button.y==251,"The round mode button sits left of the enlarged management opener")
assert(values[context_prefix.."missing_adjacent"]=="1" and values[context_prefix.."missing_center"]~="1","Mark settlements without an actual cult")
assert(values[context_prefix.."missing_unrelated"]=="1","An unrelated outpost is not a Changeling cult")
assert(values[context_prefix.."missing_ruin"]=="1" and values[context_prefix.."missing_own"]=="1" and values[context_prefix.."missing_no_owner"]=="1","The absent-cult map includes every unculted region, including ruins and unowned settlements")
local function cycle_mode() listeners.ComponentLClickUp({string=context_prefix.."map_mode"}) end
cycle_mode();assert(saved_mode=="missing" and glyphs.glyph_missing.visible and mode_button.tooltip:find(test_language == "ru" and "нет культов" or "no cults",1,true))
cycle_mode();assert(saved_mode=="present" and glyphs.glyph_present.visible and not glyphs.glyph_missing.visible,"The second click returns directly to existing cults, without a both mode")
provinces_open=false;cm.place_mode_button();assert(not mode_button.visible)
provinces_open=true;cm.place_mode_button();assert(mode_button.visible)
local count_key = context_prefix .. "count_center"
local tooltip_key = context_prefix .. "tooltip_center"
local province_count = context_prefix .. "province_count_province_one"
local province_tooltip = context_prefix .. "province_tooltip_province_one"
assert(values[tooltip_key]:find(test_language == "ru" and "Доступно для распространения культа:" or "Available cult expansion targets:",1,true))
assert(values[province_tooltip]:find(test_language == "ru" and "из этой провинции:" or "from this province:",1,true))
assert(values[context_prefix.."missing_tooltip"] == (test_language == "ru" and "Культ Обманщиков отсутствует" or "No Deceivers cult"))
assert(values[count_key] == "2", "only eligible enemy settlements without a slot manager count")
assert(values[tooltip_key]:find("Альтдорф", 1, true))
assert(values[tooltip_key]:find("0%", 1, true))
assert(not values[tooltip_key]:find("new_settlement", 1, true), "never show an internal region key")
assert(not values[context_prefix .. "count_unrelated"], "an outpost is not a cult")
assert(values[province_count] == "2", "count a target shared by two cults only once")
local _, shared_target_count = values[province_tooltip]:gsub("Альтдорф", "")
assert(shared_target_count == 1, "list a shared target once in the province tooltip")
assert(values[province_tooltip]:find("Первый культ (0%)", 1, true))
assert(values[province_tooltip]:find("Второй культ (5%)", 1, true))

occupied.province = "province_two"
listeners.RegionFactionChangeEvent()
flush()
assert(values[province_count] == "2")
assert(not values[province_tooltip]:find("Второй культ", 1, true), "do not include a cult from another province")
assert(values[context_prefix .. "province_count_province_two"] == "1")
occupied.province = nil
listeners.RegionFactionChangeEvent()
flush()
assert(values[context_prefix .. "province_count_province_two"] == "")

local prior_writes = writes
local unchanged_revision=values[context_prefix.."revision"]
listeners.RegionFactionChangeEvent()
listeners.RegionFactionChangeEvent()
assert(#scheduled == 1, "coalesce events from the same update")
flush()
assert(writes == prior_writes, "do not republish unchanged values")
assert(values[context_prefix.."revision"]==unchanged_revision,"Do not send redundant cross-context updates")

center.chance = 10
listeners.ForeignSlotBuildingCompleteEvent({slot_manager = function() return {faction = function() return player end} end})
flush()
assert(values[tooltip_key]:find("10%", 1, true))
assert(values[province_tooltip]:find("Первый культ (10%)", 1, true))

cults[#cults + 1] = add_cult(adjacent)
local previous_revision=tonumber(values[context_prefix.."revision"])
other_adjacent.owner = player
listeners.ForeignSlotManagerCreatedEvent({requesting_faction = function() return player end})
flush()
assert(values[count_key] == "" and values[tooltip_key] == "", "clear the label when all targets are gone")
assert(values[context_prefix.."missing_center"]~="1" and values[context_prefix.."missing_occupied"]~="1","A cult with no expansion targets must not become an absent cult")
assert(values[context_prefix.."missing_adjacent"]=="" and values[context_prefix.."missing_new_settlement"]=="1","Creating a cult clears its marker; ownership alone does not create a cult")
assert(tonumber(values[context_prefix.."revision"])>previous_revision,"Notify map callbacks after missing flags have changed")
assert(revision_snapshots[values[context_prefix.."revision"]][context_prefix.."missing_adjacent"]=="",
    "A revision callback must see the finished data, rather than the previous missing marker")
assert(values[province_count] == "" and values[province_tooltip] == "", "hide the province badge when no targets remain")

adjacent.cult = nil
table.remove(cults)
listeners.ForeignSlotManagerRemovedEvent({owner = function() return player end})
flush()
assert(values[count_key] == "1", "restored targets return to the label")
assert(values[context_prefix.."missing_adjacent"]=="1","Removing a cult restores its missing marker")
assert(values[province_count] == "1")

table.remove(cults, 1)
listeners.ForeignSlotManagerRemovedEvent({owner = function() return player end})
flush()
assert(values[count_key] == "" and values[tooltip_key] == "", "clear the label after removing its cult")

saved_mode="unknown"
assert(loadfile("changeling_cult_tracker.lua"))();startup();flush()
assert(values[context_prefix.."map_mode"]=="present","An invalid saved mode falls back to existing cults")
local_faction_key = "other"
local prior_writes = writes
listeners.RegionFactionChangeEvent()
flush()
assert(writes == prior_writes, "do not track non-Changeling players")
print("Cult tracker tests passed")
