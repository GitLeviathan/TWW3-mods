local dir = (... or ".") .. "/"
local panel = assert(loadfile(dir .. "gift-panel.lua"))()
local components, turn, submitted = {}, 81, nil
local function component(id)
    if not components[id] then
        components[id] = {
            visible = false, text = "",
            SetVisible = function(self, value) self.visible = value end,
            SetStateText = function(self, value) self.text = value end,
            GetStateText = function(self) return self.text end,
            Visible = function(self) return self.visible end,
            SetInteractive = function(self, value) self.interactive=value end,
            SetImagePath = function(self, path) self.image=path end,
            DestroyChildren = function() end,
        }
    end
    return components[id]
end
local listener
local ui = { panel = {}, frame = component("frame"), mode = "talk", deep_find = function(_, id) return component(id) end,
    field = component("field"), speak_btn = component("speak"),
    init = function() return true end, hide = function() component("frame").visible = false end }
ui.frame.visible = true
local history_overlays={}
ui.set_message_overlay=function(key,visible) history_overlays[key]=visible end
ui.field.text, ui.speak_btn.text = "Черновик реплики", "Сказать"
local ruler = { counterpart = "sisters", tick = function() end,
    gift_choices = function(_key, region)
        if region then return {{key = "kislev", label = "Ледяной двор"}, {key = "player", label = "Обманщики"}} end
        local cities = {{key = "fort", label = "Форт Оберштир", owner="sisters"}}
        for i = 2, 10 do cities[i] = {key = "city_" .. i, label = "City " .. i, owner="sisters"} end
        cities[11] = {key="home",label="Home",owner="player"}
        return cities
    end,
    offer_settlement_gift = function(key, region, recipient) submitted = {key, region, recipient} end,
}
local masked = false
local native_find = string.find
ruler.expansion_mask_active = function() return masked end
local gift_deps={ ui = ui, ruler = ruler, cm = { turn_number = function() return turn end },
    create = function(id) return component(id) end,
    state = { data = {} }, language = function() return "ru" end, fold = string.lower,
    index_of = function(text, query) return native_find(text, query, 1, true) end,
    core = { add_listener = function(_, _, _, predicate, callback)
        listener = function(id)
            local context = { string = id }
            if predicate(context) then callback(context) end
        end
    end } }
local picker = panel.install(gift_deps)
assert(ui.init())
local prefix = "th_gift_"
local function click(id) listener(prefix .. id); ruler.tick() end
local function part(id) return component(prefix .. id) end
assert(part("open").visible and not part("picker").visible)
click("open")
assert(part("picker").visible and part("choice_1").text == "Форт Оберштир")
assert(history_overlays.gift_picker==true,'Settlement picker must hide history in the same draw, before the next UI tick')
assert(part("choice_10").text == "City 10", "The scroll list must contain items past the old eight-row page")
assert(ui.field.text == "" and ui.speak_btn.text == "Найти")
ui.field.text = "City 3"
assert(picker.consume_speak(), "Enter/Speak must stay in the picker")
assert(part("choice_1").text == "City 3")
click("back")
assert(not part("picker").visible and not submitted)
assert(history_overlays.gift_picker==false,'Closing the settlement picker releases only its own overlay hold')
assert(ui.field.text == "Черновик реплики" and ui.speak_btn.text == "Сказать")
assert(not picker.consume_speak(), "ordinary chat must retain its submit path")
click("open")
click("choice_1")
assert(not part("choice_11").interactive, "Other owners must be unavailable until the selection is cleared")
ui.field.text = "City 10"
ruler.tick()
click("choice_1")
click("next")
assert(part("choice_1").text == "Ледяной двор")
ui.field.text = "двор"
string.find = function() error("The campaign's native find must stay out of settlement filtering") end
ruler.tick()
string.find = native_find
assert(part("choice_1").text == "Ледяной двор")
click("choice_1")
assert(part("send").visible and not submitted)
assert(part("header").text:find("Получатель: Ледяной двор", 1, true))
assert(part("choice_1").text=="Форт Оберштир" and part("choice_2").text=="City 10")
click("send")
assert(submitted[1] == "sisters" and submitted[2][1] == "fort" and submitted[2][2] == "city_10" and submitted[3] == "kislev")
assert(not part("picker").visible)
submitted = nil
click("open")
click("choice_1")
click("next")
click("choice_1")
turn = turn + 1
click("send")
assert(not submitted and not part("picker").visible)
click("open")
ui.field.text = "Гронд"
listener("th_mask_toggle")
assert(not part("picker").visible and not picker.consume_speak(), "Switching masks must release the search field before redrawing chat")
assert(ui.field.text == "Черновик реплики" and ui.speak_btn.text == "Сказать")
masked = true
ruler.tick()
assert(not part("open").visible)
print("Gift picker: single scroll list, cross-filter selection, review, submit and safe input routing passed")

-- Presentation uses localized structured keys rather than cached English/raw labels.
masked=false;gift_deps.labels={region=function() return 'Локализованное поселение' end,faction=function() return 'Локализованная фракция' end}
ruler.tick();click('open')
assert(part('choice_1').text=='Локализованное поселение · Локализованная фракция','Gift city labels use game localization')
click('choice_1');click('next')
assert(part('choice_1').text=='Локализованная фракция','Recipient labels use game localization')
click('choice_1');click('send')
assert(submitted[2][1]=='fort' and submitted[3]=='kislev','Localization must not change native selection keys')
