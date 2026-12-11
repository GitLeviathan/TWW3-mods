local M={}
local folder="ui/campaign ui/codex_eltharion_prison/"
local function localise(key,fallback)
    local value=common.get_localised_string(key)
    return type(value)=="string" and value~="" and value~=key and value or fallback
end
function M.new(cm,core,collection,state,catalog,controller,changed)
    local self={race="",tab="all",page=1,selected=nil}
    local panel,opener
    local per_page=8
    local page_rows={}
    local controls={}
    local purchase_pending=false
    local races={""}
    local found={}
    for _,record in pairs(catalog)do found[record.race]=true end
    for race in pairs(found)do races[#races+1]=race end
    table.sort(races)
    local function race_name(race)
        return race=="" and "Все расы" or localise("cultures_screen_name_"..race:gsub("_sc_","_"),race)
    end
    local function name(record)
        return record.name_key and localise(record.name_key,record.name or record.key) or record.name or record.key
    end
    local function control(id)
        if not panel then return end
        if not controls[id] then controls[id]=find_uicomponent(panel,"epr_"..id)end
        return controls[id]
    end
    local function text(id,value)
        local item=control(id);if item then item:SetStateText(value)end
    end
    local function button(id,value,enabled,selected)
        local item=control(id)
        if item then
            item:SetState(enabled and (selected and "selected" or "active") or "inactive")
            item:SetInteractive(enabled)
            if value then item:SetStateText(value)end
        end
    end
    local function player_turn()
        return cm:get_local_faction_name(true)=="wh2_main_hef_yvresse" and cm:is_local_players_turn()
    end
    function self.rows()
        local native=controller.native_prisoners()
        local rows={}
        for key,record in pairs(catalog)do
            if (self.race=="" or self.race==record.race)
                and (self.tab=="all" or self.tab=="captured" and state.prisoners[key]
                    or self.tab=="native" and native[key] and not state.prisoners[key]) then
                rows[#rows+1]=record
            end
        end
        table.sort(rows,function(a,b)return name(a)==name(b) and a.key<b.key or name(a)<name(b)end)
        return rows
    end
    function self.render()
        if not panel or not panel:Visible() then return end
        local rows=self.rows()
        local last=math.max(1,math.ceil(#rows/per_page))
        self.page=math.min(self.page,last)
        local native=controller.native_prisoners()
        local treasury=cm:get_faction("wh2_main_hef_yvresse"):treasury()
        local active=player_turn()
        text("title","Атель Тамара · Легендарные узники")
        text("capacity",string.format("Камеры: %d / %d занято  ·  Казна: %d",collection.occupied(state),state.chambers,treasury))
        button("buy","Новая камера: "..collection.next_price(state),active and not purchase_pending and treasury>=collection.next_price(state))
        button("close","×",true)
        button("race_previous","‹",true)
        button("race_next","›",true)
        text("race",race_name(self.race))
        button("all","Все",true,self.tab=="all")
        button("captured","Постоянные узники",true,self.tab=="captured")
        button("native","Обычная тюрьма",true,self.tab=="native")
        text("page",self.page.." / "..last)
        button("previous","Назад",self.page>1)
        button("next","Далее",self.page<last)
        text("feedback",controller.status or "")
        text("disclosure","test.1 · Переманивание и бонусы пока недоступны")
        if self.race~="" then
            local k,n,complete=collection.progress(state,catalog,self.race)
            text("progress",string.format("Коллекция расы: %d / %d%s",k,n,complete and " · Собрана!" or ""))
        else
            local total=0;for _ in pairs(catalog)do total=total+1 end
            text("progress","Поймано: "..collection.count(state).." / "..total)
        end
        page_rows={}
        for i=1,per_page do
            local row=rows[(self.page-1)*per_page+i]
            page_rows[i]=row
            for _,part in ipairs({"card","portrait","name","status"})do
                local item=control(part..i);if item then item:SetVisible(row~=nil)end
            end
            if row then
                button("card"..i,nil,true,self.selected==row.key)
                text("name"..i,name(row))
                text("status"..i,state.prisoners[row.key] and "В вечном заточении"
                    or state.pending[row.key] and "Переводится…" or native[row.key] and "В обычной тюрьме" or "Ещё не пойман")
                local portrait=control("portrait"..i)
                if portrait then portrait:SetImagePath(row.portrait or "ui/skins/default/build_slot_empty.png")end
            end
        end
        local selected=self.selected and catalog[self.selected]
        local can_transfer=selected and native[selected.key] and not state.prisoners[selected.key]
            and (state.pending[selected.key]~=nil or collection.occupied(state)<state.chambers)
        text("selected_name",selected and name(selected) or "Выбери легендарного лорда")
        text("selected_race",selected and race_name(selected.race) or "")
        text("selected_status",selected and (state.prisoners[selected.key] and "Постоянный узник"
            or native[selected.key] and "Доступен перевод из обычной тюрьмы" or "Лорд ещё не пойман") or "")
        text("selected_rule","Уничтожение фракции не отменяет заточение.")
        text("selected_bonus","Персональный и расовый бонусы ещё не назначены.")
        button("transfer",selected and state.pending[selected.key] and "Повторить перевод" or "В постоянную камеру",active and can_transfer or false)
        local portrait=control("selected_portrait")
        if portrait then portrait:SetImagePath(selected and selected.portrait or "ui/skins/default/build_slot_empty.png")end
    end
    local function open()
        if not panel then
            panel=core:get_or_create_component("codex_eltharion_prison",folder.."panel.twui.xml")
            if not panel then return end
            panel:PropagatePriority(250)
            local w,h=core:get_ui_root():Dimensions()
            panel:MoveTo(math.max(0,math.floor((w-1100)/2)),math.max(0,math.floor((h-672)/2)))
        end
        panel:SetVisible(true);self.render()
    end
    function self.click(id)
        local action=id:match("^epr_(.+)$")
        if action=="open" then open();return end
        if not panel or not panel:Visible() then return end
        if action=="close" then panel:SetVisible(false);return end
        if action=="buy" and player_turn() and not purchase_pending then
            purchase_pending=true
            cm:real_callback(function()purchase_pending=false;self.render()end,300)
            local faction=cm:get_faction("wh2_main_hef_yvresse")
            local ok,reason=collection.buy(state,faction:treasury(),function(cost)
                cm:treasury_mod("wh2_main_hef_yvresse",-cost)
                return true
            end)
            controller.status=ok and "Новая камера построена." or reason=="funds" and "Недостаточно монет." or "Покупка не выполнена."
            changed()
        elseif action=="transfer" and player_turn() and self.selected then
            controller.transfer(self.selected)
        elseif action=="all" or action=="captured" or action=="native" then
            self.tab,self.page=action,1
        elseif action=="next" then self.page=math.min(self.page+1,math.max(1,math.ceil(#self.rows()/per_page)))
        elseif action=="previous" then self.page=math.max(1,self.page-1)
        elseif action=="race_next" or action=="race_previous" then
            local index=1
            for i,race in ipairs(races)do if race==self.race then index=i;break end end
            index=((index-1+(action=="race_next" and 1 or -1))%#races)+1
            self.race,self.page=races[index],1
        else
            local index=tonumber((action or ""):match("^card(%d+)$"))
            if index and page_rows[index]then self.selected=page_rows[index].key end
        end
        self.render()
    end
    function self.install()
        opener=core:get_or_create_component("epr_open",folder.."open.twui.xml")
        if not opener then return end
        opener:SetStateText("Вечная тюрьма")
        opener:SetTooltipText("Коллекция легендарных лордов Атель Тамары",true)
        opener:PropagatePriority(80)
        local function place()
            local width=core:get_ui_root():Dimensions()
            opener:MoveTo(math.max(0,width-190),112)
        end
        place()
        cm:repeat_real_callback(place,1000,"codex_eltharion_prison_opener")
        core:add_listener("codex_ep_click","ComponentLClickUp",function(ctx)return ctx.string:sub(1,4)=="epr_"end,
            function(ctx)
                local ok,problem=pcall(self.click,ctx.string)
                if not ok and out then out("ELTHARION_PRISON|ui_error|"..tostring(problem))end
            end,true)
    end
    return self
end
return M
