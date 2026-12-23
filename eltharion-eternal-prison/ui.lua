local M={}
local folder="ui/campaign ui/codex_eltharion_prison/"
-- lib_campaign_ui.lua lists both the runtime panel and layout identifiers.
local native_ids={"dungeon_of_athel_tamarha","athel_tamarha_dungeon"}
local native_events={dungeon_of_athel_tamarha=true,athel_tamarha_dungeon=true}
local native_groups={"centre_holder","out_ring_mask","outer_ring_content_holder"}
local silhouette="ui/skins/warhammer2/prisoner_silhouette.png"
local search_text={
    available="Фракция погибла. Можно начать розыск.",
    busy="Сначала завершите текущий розыск.",
    full="Для розыска нужна свободная камера.",
    supplies="Для розыска нужны 5 припасов Стражей.",
    ready="Перехват доступен в журнале заданий.",
    retry="Повторный перехват со следующего хода.",
}
local function localise(key,fallback)
    local value=common.get_localised_string(key)
    return type(value)=="string" and value~="" and value~=key and value or fallback
end
function M.new(cm,core,collection,state,catalog,controller,changed,bonus_factory,bonus_definitions,personal,search)
    personal=personal or {}
    local self={race="",race_page=1,tab="all",page=1,selected=nil,section="native"}
    local panel,entry,mounted_address
    local page_address,entry_address
    local layout_kind
    local failed_page,entry_hint
    local open_epoch=0
    local last_diagnostic
    local native_visibility={}
    local per_page=8
    local page_rows={}
    local purchase_pending, purchase_quote = false, nil
    local races={""}
    local found={}
    for _,record in pairs(catalog)do found[record.race]=true end
    for race in pairs(found)do races[#races+1]=race end
    local function race_name(race)
        if race=="" then return "Все расы" end
        local definition=bonus_definitions[race]
        return definition and definition.name or localise("cultures_subcultures_name_"..race,race)
    end
    local races_sorted=false
    local bonus=bonus_factory.new(collection,state,catalog,bonus_definitions,race_name)
    local function name(record)
        return record.name_key and localise(record.name_key,record.name or record.key) or record.name or record.key
    end
    local function reward_lines(key, with_targets)
        local reward=personal[key]
        if not reward then return "" end
        if state.serving[key] and not with_targets then return "Личная награда приостановлена" end
        local status=state.prisoners[key] and "Открыто" or "За постоянное заточение"
        if state.serving[key] then status="Личная награда приостановлена" end
        local lines={reward.label..(reward.pending and " (в разработке)" or "")}
        if with_targets then lines[1]=reward.target.." · "..lines[1] end
        if reward.special then
            lines[#lines+1]=(with_targets and reward.special.target.." · " or "").."«"..reward.special.label.."»"
        end
        if reward.army then lines[#lines+1]="Армия Эльтариона · «"..reward.army.."»" end
        if reward.victory then
            if not with_targets then return table.concat(reward.victory.labels,"\n") end
            lines[#lines+1]=state.grimgor_defeated and "Открыто за победу над Гримгором" or "За победу над Гримгором"
            for _,label in ipairs(reward.victory.labels)do lines[#lines+1]="«"..label.."»" end
        end
        return (with_targets and status.."\n" or "")..table.concat(lines,"\n")
    end
    local function control(id)
        local parent=id:match("^section_") and entry or panel
        if not parent then return end
        if id=="selected_portrait" or id:match("^portrait%d+$") then
            parent=find_uicomponent(panel,"epr_"..id.."_mask")
            if not parent then return end
        end
        return find_uicomponent(parent,"epr_"..id)
    end
    local function text(id,value)
        local item=control(id);if item then item:SetStateText(value)end
    end
    local function button(id,value,enabled,selected)
        bonus_factory.set_button(control(id),value,enabled,selected)
    end
    local function player_turn()
        return cm:get_local_faction_name(true)=="wh2_main_hef_yvresse" and cm:is_local_players_turn()
    end
    local function visible(id,value)
        local item=control(id)
        if item then item:SetVisible(value)end
    end
    local roster_controls={"buy","confirm_buy","cancel_buy","race_previous","race_next","race","progress","page","previous","next","feedback",
        "race_title","race_side","race_page","empty_roster","selected_backdrop","selected_name","selected_race","selected_status","selected_rule",
        "selected_race_count","selected_bonus","selected_reward","transfer","selected_frame","selected_portrait","selected_portrait_mask"}
    local bonus_controls={"bonus_backdrop","bonus_filter","bonus_prev","bonus_next","bonus_page","bonus_title","bonus_status",
        "bonus_current_label","bonus_first_label","bonus_last_label","bonus_reward_label","bonus_current","bonus_first","bonus_last","bonus_reward"}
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
    function self.rows(native)
        native=native or controller.native_prisoners()
        local searching=state.search and state.search.key
        local show_search=self.tab=="search"
        local rows={}
        for key,record in pairs(catalog)do
            if (self.race=="" or self.race==record.race)
                and (self.tab=="all" or self.tab=="captured" and collection.collected(state,key)
                    or self.tab=="native" and native[key] and not collection.collected(state,key)
                    or show_search and search and not native[key] and (key==searching or search.can_search(key))) then
                rows[#rows+1]=record
            end
        end
        table.sort(rows,function(a,b)
            if show_search and searching then
                if a.key==searching then return b.key~=searching end
                if b.key==searching then return false end
            end
            local left,right=name(a),name(b)
            return left==right and a.key<b.key or left<right
        end)
        return rows
    end
    function self.render()
        if not active_host() or self.section~="collection" or not panel or not panel:Visible() then return end
        local show_bonuses=self.tab=="bonuses"
        for _,id in ipairs(roster_controls)do visible(id,not show_bonuses)end
        for i=1,8 do visible("race_pick"..i,not show_bonuses)end
        for _,id in ipairs(bonus_controls)do visible(id,show_bonuses)end
        for i=1,7 do visible("bonus_race"..i,show_bonuses)end
        local total,caught=0,0
        for key in pairs(catalog)do
            total=total+1
            if collection.collected(state,key) then caught=caught+1 end
        end
        local count = string.format("  %d / %d", caught, total)
        button("all","Все лорды"..count,true,self.tab=="all")
        button("captured","Коллекция"..count,true,self.tab=="captured")
        button("native","Обычная тюрьма",true,self.tab=="native")
        button("search","Розыск",search~=nil,self.tab=="search")
        button("bonuses","Бонусы",true,show_bonuses)
        text("title","Легендарные узники")
        local treasury=cm:get_faction("wh2_main_hef_yvresse"):treasury()
        local occupied=collection.occupied(state)
        text("capacity",string.format("Камеры — всего %d, занято %d, свободно %d  ·  Казна %d",
            state.chambers,occupied,state.chambers-occupied,treasury))
        text("disclosure","")
        button("back","В Атель Тамару",true)
        if show_bonuses then
            for i=1,per_page do
                for _,part in ipairs({"card","name","status"})do visible(part..i,false)end
                visible("portrait"..i.."_mask",false)
            end
            bonus.render(control,text,button)
            return
        end
        local native=controller.native_prisoners()
        local rows=self.rows(native)
        local last=math.max(1,math.ceil(#rows/per_page))
        self.page=math.min(self.page,last)
        local active=player_turn()
        if not races_sorted then
            local names={}
            for _,race in ipairs(races)do names[race]=race_name(race)end
            table.sort(races,function(a,b)
                if a=="" or b=="" then return a=="" and b~="" end
                return names[a]==names[b] and a<b or names[a]<names[b]
            end)
            races_sorted=true
        end
        local race_pages=math.ceil(#races/8)
        self.race_page=math.max(1,math.min(self.race_page,race_pages))
        text("race_title","Расы")
        text("race_page",self.race_page.." / "..race_pages)
        for i=1,8 do
            local race=races[(self.race_page-1)*8+i]
            local id="race_pick"..i
            visible(id,race~=nil)
            if race then
                local k,n=collection.progress(state,catalog,race)
                local caption=race=="" and count or string.format("  %d / %d",k,n)
                button(id,race_name(race)..caption,true,self.race==race)
                local item=control(id)
                if item then item:SetTooltipText(race_name(race)..caption,true) end
            end
        end
        local price=collection.next_price(state)
        visible("buy",not purchase_quote)
        visible("confirm_buy",purchase_quote~=nil)
        visible("cancel_buy",purchase_quote~=nil)
        button("buy","Построить камеру · "..price.." монет",active and not purchase_pending and treasury>=price)
        button("confirm_buy",purchase_quote and "Потратить "..purchase_quote.." монет" or "",active and treasury>=price and purchase_quote==price)
        button("cancel_buy","Отмена",true)
        button("race_previous","Назад",self.race_page>1)
        button("race_next","Далее",self.race_page<race_pages)
        text("race",race_name(self.race))
        text("page",self.page.." / "..last)
        button("previous","Назад",self.page>1)
        button("next","Далее",self.page<last)
        text("feedback",purchase_quote and string.format("Сейчас камер %d, после покупки будет %d. Остаток в казне %d монет.",
            state.chambers,state.chambers+1,math.max(0,treasury-purchase_quote)) or controller.status or "")
        if self.tab=="search" then
            text("progress","Целей: "..#rows)
        elseif self.race~="" then
            local k,n,complete=collection.progress(state,catalog,self.race)
            text("progress",string.format("Собрано: %d / %d%s",k,n,complete and " · Собрана!" or ""))
        else
            text("progress","Собрано: "..caught.." / "..total)
        end
        visible("empty_roster",#rows==0)
        text("empty_roster",self.tab=="search" and "Здесь пока нет целей для розыска."
            or self.tab=="captured" and "Коллекция пока пуста."
            or self.tab=="all" and "В этой коллекции пока нет лордов." or "Здесь пока нет узников.")
        page_rows={}
        local selected_on_page=false
        for i=1,per_page do
            local row=rows[(self.page-1)*per_page+i]
            page_rows[i]=row
            if row and row.key==self.selected then selected_on_page=true end
        end
        if not selected_on_page then self.selected=page_rows[1] and page_rows[1].key end
        for i=1,per_page do
            local row=page_rows[i]
            for _,part in ipairs({"card","portrait","name","status"})do visible(part..i,row~=nil)end
            visible("portrait"..i.."_mask",row~=nil)
            if row then
                button("card"..i,nil,true,self.selected==row.key)
                text("name"..i,name(row))
                local card=control("card"..i)
                if card then
                    local summary=reward_lines(row.key,true)
                    card:SetTooltipText(name(row)..(summary~="" and "\n"..summary or ""),true)
                end
                text("status"..i,state.prisoners[row.key] and "В вечном заточении" or state.serving[row.key] and "На службе"
                    or controller.busy[row.key] and "Переводится…"
                    or state.pending[row.key] and "Перевод не завершён" or native[row.key] and "В обычной тюрьме"
                    or state.search and state.search.key==row.key and
                        (state.search.phase=="ready" and "Перехват" or state.search.phase=="retry" and "Повтор через ход" or "В розыске")
                    or self.tab=="search" and "Цель розыска" or "Ещё не пойман")
                local portrait=control("portrait"..i)
                if portrait then portrait:SetImagePath(row.portrait or silhouette)end
            end
        end
        local selected=self.selected and catalog[self.selected]
        local serving=selected and state.serving[selected.key]
        local transferring=selected and controller.busy[selected.key]
        local retry=selected and state.pending[selected.key]
        local can_transfer=selected and native[selected.key] and not collection.collected(state,selected.key) and not transferring
            and (retry~=nil or occupied<state.chambers)
        local search_status,remaining
        if search and selected and not native[selected.key] then search_status,remaining=search.status(selected.key) end
        text("selected_name",selected and name(selected) or "Выберите легендарного лорда")
        text("selected_race",selected and race_name(selected.race) or "")
        text("selected_status",selected and (state.prisoners[selected.key] and "Постоянный узник"
            or serving and "На службе у Иврессе"
            or native[selected.key] and "Доступен перевод из обычной тюрьмы"
            or search_status=="tracking" and ("До перехвата · "..remaining.." х.")
            or search_text[search_status] or "Лорд ещё не пойман") or "")
        text("selected_reward",selected and reward_lines(selected.key,false) or "")
        local k,n,complete
        if selected then k,n,complete=collection.progress(state,catalog,selected.race) end
        visible("selected_race_count",selected~=nil)
        text("selected_race_count",selected and string.format("%d / %d",k,n) or "")
        text("selected_rule",selected and (complete and "Коллекция расы собрана" or "Коллекция расы") or "")
        visible("selected_bonus",selected~=nil)
        button("selected_bonus","Бонусы этой расы",selected~=nil)
        local search_button=search_status and (search_status=="ready" and "Перехват"
            or search_status=="tracking" and "В розыске" or search_status=="retry" and "Перехват отложен"
            or "Начать розыск · 5 припасов")
        visible("transfer",not serving)
        button("transfer",search_button or (transferring and "Переводим…" or retry and "Повторить перевод" or "В постоянную камеру"),
            active and (can_transfer or search_status=="available") or false)
        local transfer=control("transfer")
        if transfer then
            local tooltip=search_status=="ready" and "Выберите армию Иврессе и откройте «Перехват» в журнале заданий."
                or search_status and "Розыск занимает 2 хода и резервирует одну постоянную камеру."
                or "Перевод даёт штатные припасы и бонус к влиянию за освобождение узника."
            transfer:SetTooltipText(tooltip,true)
        end
        local portrait=control("selected_portrait")
        if portrait then portrait:SetImagePath(selected and selected.portrait or silhouette)end
    end
    local function navigation()
        local icon=control("section_collection")
        if icon then
            icon:SetState("active")
            icon:SetInteractive(true)
            icon:SetTooltipText(entry_hint and "Легендарные узники\n"..entry_hint or "Легендарные узники",true)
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
    local function place_entry(host)
        -- Follow the native ring, which stays centred independently of screen
        -- aspect ratio. The next node above the Watchers sits at -10 degrees.
        local ring=find_uicomponent(host,"outer_ring_content_holder")
        local rx,ry=ring:Position()
        local rw,rh=ring:Dimensions()
        local ew,eh=entry:Dimensions()
        entry:MoveTo(math.floor(rx+rw*0.973-ew/2),math.floor(ry+rh*0.417-eh/2))
    end
    local function place_page(host)
        local x,y=host:Position()
        local w,h=host:Dimensions()
        local pw,ph=panel:Dimensions()
        panel:MoveTo(x+math.floor((w-pw)/2),y+math.floor((h-ph)/2))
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
        layout_kind,failed_page,entry_hint=nil,nil,nil
        native_visibility={}
        self.section="native"
        purchase_quote=nil
    end
    function self.mount(retry)
        local host=native_window()
        if not host or not host:Visible() then return false end
        if active_host()then return true end
        local wanted=desired_layout(host)
        if host:Address()==mounted_address then restore(host)end
        panel=nil
        native_visibility={}
        for _,id in ipairs(native_groups)do
            if not find_uicomponent(host,id)then
                diagnostic("wait|host="..host:Id().."|missing="..id)
                return false
            end
        end
        -- Parent explicitly: neither component is allowed on the campaign root.
        entry=core:get_or_create_component("codex_eltharion_prison_entry",folder.."entry.twui.xml",host)
        if not entry then
            diagnostic("entry_failed|host="..host:Id())
            return false
        end
        mounted_address=host:Address()
        entry_address=entry:Address()
        page_address=nil
        self.section="native"
        entry:PropagatePriority(60)
        place_entry(host);navigation()
        local attempt=tostring(mounted_address).."|"..wanted
        if not retry and failed_page==attempt then return false end
        local ok,page=pcall(function()
            -- The engine may retain hidden pages across a close and resize.
            local previous=find_uicomponent(host,"codex_eltharion_prison")
            if previous then
                local pw,ph=previous:Dimensions()
                local expected_w,expected_h=wanted=="compact"and 980 or 1100,wanted=="compact"and 552 or 672
                if pw~=expected_w or ph~=expected_h then previous:Destroy()end
            end
            return core:get_or_create_component("codex_eltharion_prison",folder..(wanted=="compact"and "panel_compact.twui.xml"or "panel.twui.xml"),host)
        end)
        if not ok or not page or not find_uicomponent(page,"epr_back") then
            local incomplete=find_uicomponent(host,"codex_eltharion_prison")
            if incomplete then incomplete:SetVisible(false);incomplete:Destroy()end
            failed_page=attempt
            entry_hint="Страница не загрузилась. Нажмите, чтобы повторить."
            diagnostic("page_failed|host="..host:Id().."|layout="..wanted.."|detail="..tostring(page))
            navigation()
            return false
        end
        panel=page
        failed_page,entry_hint=nil,nil
        page_address=panel:Address()
        layout_kind=wanted
        panel:SetVisible(false)
        panel:PropagatePriority(50)
        place_page(host)
        navigation()
        local w,h=host:Dimensions()
        diagnostic("attached|host="..host:Id().."|size="..w.."x"..h.."|layout="..wanted)
        return true
    end
    function self.select_section(section)
        if not self.mount(section=="collection")then return end
        local host=active_host()
        if not host then return end
        self.section=section
        if section=="collection"then
            panel:SetVisible(true)
            local ok,problem=pcall(self.render)
            if not ok then
                self.section="native"
                panel:SetVisible(false)
                restore(host)
                entry_hint="Коллекция не открылась. Нажмите, чтобы повторить."
                diagnostic("render_failed|"..tostring(problem))
                navigation()
                return
            end
            hide_native(host)
            entry_hint=nil
        else purchase_quote=nil;restore(host);panel:SetVisible(false)end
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
        place_entry(host);place_page(host)
    end
    function self.click(id)
        local action=id:match("^epr_(.+)$")
        if action=="section_collection"then
            self.select_section("collection");return
        end
        if not active_host()or self.section~="collection"or not panel or not panel:Visible()then return end
        if action=="back"then self.select_section("native");return
        elseif action=="bonuses" or action=="selected_bonus" and self.selected and catalog[self.selected] then
            self.tab="bonuses"
            purchase_quote=nil
            bonus.select(action=="selected_bonus" and catalog[self.selected].race or nil)
        elseif action=="search" and search and self.tab~="search" then
            self.tab,self.page,self.race,self.race_page,self.selected="search",1,"",1,state.search and state.search.key
        elseif action=="all" or action=="captured" or action=="native" then
            self.tab,self.page=action,1
        elseif self.tab=="bonuses" then
            if action then bonus.click(action)end
        elseif action=="buy" and player_turn() and not purchase_pending and not purchase_quote then
            local price=collection.next_price(state)
            if cm:get_faction("wh2_main_hef_yvresse"):treasury()>=price then purchase_quote=price end
        elseif action=="cancel_buy" then
            purchase_quote=nil
        elseif action=="confirm_buy" and player_turn() and not purchase_pending and purchase_quote==collection.next_price(state) then
            purchase_quote=nil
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
            purchase_quote=nil
            local search_status=search and search.status(self.selected)
            if controller.native_prisoners()[self.selected] or not search_status then
                controller.transfer(self.selected)
            elseif search_status=="available" then
                search.start(self.selected)
            end
        elseif action=="next" then self.page=math.min(self.page+1,math.max(1,math.ceil(#self.rows()/per_page)))
        elseif action=="previous" then self.page=math.max(1,self.page-1)
        elseif action=="race_next" or action=="race_previous" then
            self.race_page=self.race_page+(action=="race_next" and 1 or -1)
        else
            local race_index=tonumber((action or ""):match("^race_pick(%d+)$"))
            local race=race_index and races[(self.race_page-1)*8+race_index]
            if race then self.race,self.page=race,1
            else
                local index=tonumber((action or ""):match("^card(%d+)$"))
                if index and page_rows[index]then self.selected=page_rows[index].key end
            end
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
