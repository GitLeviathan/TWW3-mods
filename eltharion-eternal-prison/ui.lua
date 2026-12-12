local M={}
local folder="ui/campaign ui/codex_eltharion_prison/"
-- lib_campaign_ui.lua lists both the runtime panel and layout identifiers.
local native_ids={"dungeon_of_athel_tamarha","athel_tamarha_dungeon"}
local native_events={dungeon_of_athel_tamarha=true,athel_tamarha_dungeon=true}
local native_groups={"centre_holder","out_ring_mask","outer_ring_content_holder"}
local function localise(key,fallback)
    local value=common.get_localised_string(key)
    return type(value)=="string" and value~="" and value~=key and value or fallback
end
function M.new(cm,core,collection,state,catalog,controller,changed)
    local self={race="",tab="all",page=1,selected=nil,section="native"}
    local panel,entry,mounted_address
    local page_address,entry_address
    local layout_kind
    local open_epoch=0
    local last_diagnostic
    local native_visibility={}
    local per_page=8
    local page_rows={}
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
        local parent=id:match("^section_") and entry or panel
        return find_uicomponent(parent,"epr_"..id)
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
    local function native_window()
        local fallback,previous
        local root=core:get_ui_root()
        for _,id in ipairs(native_ids)do
            local host=find_uicomponent(root,id)
            if host then
                local content=true
                for _,group_id in ipairs(native_groups)do
                    if not find_uicomponent(host,group_id)then content=false;break end
                end
                if content then
                    if host:Visible()then return host end
                    if host:Address()==mounted_address then previous=host end
                    fallback=fallback or host
                end
            end
        end
        return previous or fallback
    end
    local function diagnostic(message)
        if message~=last_diagnostic then
            last_diagnostic=message
            if out then out("ELTHARION_PRISON|ui_"..message)end
        end
    end
    local function desired_layout(host)
        local w,h=host:Dimensions()
        return (w<1160 or h<840)and "compact"or "full"
    end
    local function active_host()
        local host=native_window()
        if host and host:Visible() and host:Address()==mounted_address then
            local page=find_uicomponent(host,"codex_eltharion_prison")
            local strip=find_uicomponent(host,"codex_eltharion_prison_entry")
            if page and strip and page:Address()==page_address and strip:Address()==entry_address
                and desired_layout(host)==layout_kind then return host end
        end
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
        if not active_host() or self.section~="collection" or not panel or not panel:Visible() then return end
        local rows=self.rows()
        local last=math.max(1,math.ceil(#rows/per_page))
        self.page=math.min(self.page,last)
        local native=controller.native_prisoners()
        local treasury=cm:get_faction("wh2_main_hef_yvresse"):treasury()
        local active=player_turn()
        text("title","Легендарные узники")
        text("capacity",string.format("Камеры: %d / %d занято  ·  Казна: %d",collection.occupied(state),state.chambers,treasury))
        button("buy","Новая камера: "..collection.next_price(state),active and not purchase_pending and treasury>=collection.next_price(state))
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
        text("disclosure","test.4 · Переманивание и бонусы пока недоступны")
        button("back","В Атель Тамару",true)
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
    local function navigation()
        local icon=control("section_collection")
        if icon then
            icon:SetState("active")
            icon:SetInteractive(true)
            icon:SetTooltipText("Легендарные узники",true)
        end
        if entry then entry:SetVisible(self.section=="native")end
    end
    local function restore(host)
        for id,snapshot in pairs(native_visibility)do
            local group=find_uicomponent(host,id)
            if group and group:Address()==snapshot.address then group:SetVisible(snapshot.visible)end
        end
        native_visibility={}
    end
    local function hide_native(host)
        for _,id in ipairs(native_groups)do
            local group=find_uicomponent(host,id)
            if group then
                local previous=native_visibility[id]
                if not previous or previous.address~=group:Address()then
                    native_visibility[id]={address=group:Address(),visible=group:Visible()}
                end
                group:SetVisible(false)
            end
        end
    end
    local function place(host)
        local x,y=host:Position()
        local w,h=host:Dimensions()
        local pw,ph=panel:Dimensions()
        panel:MoveTo(x+math.floor((w-pw)/2),y+math.floor((h-ph)/2))
        -- Follow the native ring, which stays centred independently of screen
        -- aspect ratio. The next node above the Watchers sits at -10 degrees.
        local ring=find_uicomponent(host,"outer_ring_content_holder")
        local rx,ry=ring:Position()
        local rw,rh=ring:Dimensions()
        local ew,eh=entry:Dimensions()
        entry:MoveTo(math.floor(rx+rw*0.973-ew/2),math.floor(ry+rh*0.417-eh/2))
    end
    function self.detach()
        -- Reacquire by host identity; cached UICs can already be destroyed
        -- when PanelClosedCampaign or a later UI refresh is delivered.
        local host=native_window()
        if host and host:Address()==mounted_address then
            restore(host)
            local page=find_uicomponent(host,"codex_eltharion_prison")
            local strip=find_uicomponent(host,"codex_eltharion_prison_entry")
            if page then page:SetVisible(false)end
            if strip then strip:SetVisible(false)end
        end
        panel,entry,mounted_address=nil,nil,nil
        page_address,entry_address=nil,nil
        layout_kind=nil
        native_visibility={}
        self.section="native"
    end
    function self.mount()
        local host=native_window()
        if not host or not host:Visible() then return false end
        if active_host()then return true end
        local wanted=desired_layout(host)
        if host:Address()==mounted_address then restore(host)end
        -- detach forgets runtime handles, but the engine may retain hidden
        -- children. Validate the actual page, including resize while closed.
        local previous=find_uicomponent(host,"codex_eltharion_prison")
        if previous then
            local pw,ph=previous:Dimensions()
            local expected_w,expected_h=wanted=="compact"and 980 or 1100,wanted=="compact"and 552 or 672
            if pw~=expected_w or ph~=expected_h then previous:Destroy()end
        end
        panel,entry=nil,nil
        native_visibility={}
        for _,id in ipairs(native_groups)do
            if not find_uicomponent(host,id)then
                diagnostic("wait|host="..host:Id().."|missing="..id)
                return false
            end
        end
        -- Parent explicitly: neither component is allowed on the campaign root.
        panel=core:get_or_create_component("codex_eltharion_prison",folder..(wanted=="compact"and "panel_compact.twui.xml"or "panel.twui.xml"),host)
        entry=core:get_or_create_component("codex_eltharion_prison_entry",folder.."entry.twui.xml",host)
        if not panel or not entry then
            diagnostic("create_failed|host="..host:Id().."|page="..tostring(panel~=false and panel~=nil).."|entry="..tostring(entry~=false and entry~=nil))
            if panel then panel:SetVisible(false)end
            panel,entry=nil,nil
            return false
        end
        mounted_address=host:Address()
        page_address,entry_address=panel:Address(),entry:Address()
        layout_kind=wanted
        native_visibility={}
        self.section="native"
        panel:SetVisible(false);entry:SetVisible(true)
        panel:PropagatePriority(50);entry:PropagatePriority(60)
        place(host);navigation()
        local w,h=host:Dimensions()
        diagnostic("attached|host="..host:Id().."|size="..w.."x"..h.."|layout="..wanted)
        return true
    end
    function self.select_section(section)
        if not self.mount()then return end
        local host=active_host()
        if not host then return end
        self.section=section
        if section=="collection"then
            hide_native(host);panel:SetVisible(true);self.render()
        else restore(host);panel:SetVisible(false)end
        navigation()
    end
    function self.sync()
        local host=native_window()
        if not host or not host:Visible()then
            if mounted_address then self.detach()end
            return
        end
        if not self.mount()then return end
        if self.section=="collection"then hide_native(host)end
        place(host)
    end
    function self.click(id)
        local action=id:match("^epr_(.+)$")
        if action=="section_collection"then
            self.select_section("collection");return
        end
        if not active_host()or self.section~="collection"or not panel or not panel:Visible()then return end
        if action=="back"then self.select_section("native");return
        elseif action=="buy" and player_turn() and not purchase_pending then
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
        local function guarded(fn)
            return function(ctx)
                local ok,problem=pcall(fn,ctx)
                if not ok and out then out("ELTHARION_PRISON|ui_error|"..tostring(problem))end
            end
        end
        core:add_listener("codex_ep_panel_open","PanelOpenedCampaign",function(ctx)return native_events[ctx.string]==true end,
            guarded(function(ctx)
                diagnostic("open|event="..ctx.string)
                open_epoch=open_epoch+1
                local epoch=open_epoch
                self.detach()
                cm:real_callback(guarded(function()if epoch==open_epoch then self.sync()end end),100)
            end),true)
        core:add_listener("codex_ep_panel_close","PanelClosedCampaign",function(ctx)return native_events[ctx.string]==true end,
            guarded(function()open_epoch=open_epoch+1;self.detach()end),true)
        core:add_listener("codex_ep_click","ComponentLClickUp",function(ctx)return ctx.string:sub(1,4)=="epr_"end,
            guarded(function(ctx)self.click(ctx.string)end),true)
        cm:repeat_real_callback(guarded(self.sync),250,"codex_eltharion_prison_host")
        self.sync()
    end
    return self
end
return M
