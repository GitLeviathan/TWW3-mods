-- Strict UI tree: missing children are not invented, destroyed handles fail.
local U=dofile('ui.lua')
local c=dofile('collection.lua')
local B=dofile('bonus-ui.lua')
local function eq(a,b)assert(a==b,tostring(a)..' ~= '..tostring(b))end
local state=c.new()
local cat={a={key='a',race='r1',name='A'},b={key='b',race='r2',name='B'}}
local bonuses={r1={name='Одна раса',first='+5% к эффекту',last='+5% к эффекту',reward='Особая награда',approved=true,starts={5},ends={5}},
    r2={name='Другая раса',first='Черновик',last='Черновик',reward='Черновик',approved=false}}
local sequence=0
local function component(id,parent,w,h)
    sequence=sequence+1
    local v={id=id,parent=parent,children={},text='',enabled=true,visible=true,valid=true,address=sequence,w=w or 100,h=h or 30,x=0,y=0}
    local function alive(self)assert(self.valid,'Using a destroyed UIC')end
    local state_text,all_text={}
    function v:SetStateText(t)alive(self);state_text[self.state or 'active']=t;self.text=t end
    function v:SetText(t)alive(self);state_text={};all_text=t;self.text=t end
    function v:CurrentState()alive(self);return self.state or 'active' end
    function v:SetState(s)alive(self);self.state=s;self.text=state_text[s] or all_text or '' end
    function v:SetInteractive(e)alive(self);assert(type(e)=='boolean');self.enabled=e end
    function v:SetVisible(e)alive(self);self.visible=e end
    function v:Visible()alive(self);return self.visible end
    function v:SetImagePath(p)alive(self);self.image=p end
    function v:SetTooltipText(t)alive(self);self.tip=t end
    function v:Dimensions()alive(self);return self.w,self.h end
    function v:Position()alive(self);return self.x,self.y end
    function v:Address()alive(self);return self.address end
    function v:Id()alive(self);return self.id end
    function v:MoveTo(x,y)alive(self);self.x,self.y=x,y end
    function v:PropagatePriority()alive(self)end
    function v:Destroy()
        alive(self)
        local function kill(node)node.valid=false;for _,child in pairs(node.children)do kill(child)end end
        kill(self);if self.parent then self.parent.children[self.id]=nil end
    end
    if parent then parent.children[id]=v end
    return v
end
local root=component('root',nil,1920,1080)
function find_uicomponent(parent,id)
    if not parent or not parent.valid then return end
    if parent.children[id]then return parent.children[id]end
    for _,child in pairs(parent.children)do local found=find_uicomponent(child,id);if found then return found end end
end
common={get_localised_string=function(key)return key end}
local paid,turn,treasury=0,true,2000
local callbacks,listeners,created={}, {},0
local repeat_sync
local function flush()local queue=callbacks;callbacks={};for _,fn in ipairs(queue)do fn()end end
local cm={get_local_faction_name=function()return 'wh2_main_hef_yvresse'end,
    is_local_players_turn=function()return turn end,
    get_faction=function()return {treasury=function()return treasury end}end,
    treasury_mod=function(_,key,amount)eq(key,'wh2_main_hef_yvresse');paid=paid-amount;treasury=treasury+amount end,
    repeat_real_callback=function(_,fn)repeat_sync=fn end,
    real_callback=function(_,fn)callbacks[#callbacks+1]=fn end}
local core={get_ui_root=function()return root end,
    get_or_create_component=function(_,id,file,parent)
        assert(parent and (parent.id=='dungeon_of_athel_tamarha' or parent.id=='athel_tamarha_dungeon'),'New UI must be a child of the native prison')
        if parent.children[id]then return parent.children[id],false end
        created=created+1
        local is_tabs=file:find('entry.twui.xml',1,true)
        local compact=file:find('panel_compact.twui.xml',1,true)
        local panel=component(id,parent,is_tabs and 120 or compact and 980 or 1100,is_tabs and 120 or compact and 552 or 672)
        if is_tabs then component('epr_section_collection',panel)
        else
            for _,part in ipairs({'title','capacity','back','buy','confirm_buy','cancel_buy','race_previous','race','race_next','all','captured','native','search','bonuses','progress','page','previous','next','feedback','disclosure','selected_name','selected_race','selected_status','selected_rule','selected_bonus','transfer','bonus_title','bonus_current','bonus_reward','bonus_filter','empty_roster','selected_race_count'})do component('epr_'..part,panel)end
            component('epr_selected_portrait',component('epr_selected_portrait_mask',panel))
            for i=1,8 do
                for _,part in ipairs({'card','name','status','race_pick'})do component('epr_'..part..i,panel)end
                component('epr_portrait'..i,component('epr_portrait'..i..'_mask',panel))
            end
        end
        return panel,true
    end,
    add_listener=function(_,name,event,condition,fn)listeners[name]={event=event,condition=condition,fn=fn}end}
local function fire(event,id)
    for _,listener in pairs(listeners)do local ctx={string=id}
        if listener.event==event and (listener.condition==true or listener.condition(ctx))then listener.fn(ctx)end
    end
end
local function native_window(id)
    local host=component(id or 'dungeon_of_athel_tamarha',root,1600,900);host.x,host.y=50,40
    for _,id in ipairs({'centre_holder','out_ring_mask','outer_ring_content_holder','movie_holder','button_close','button_info_holder'})do component(id,host)end
    local ring=host.children.outer_ring_content_holder
    ring.w,ring.h=1000,1000;ring.x,ring.y=host.x+300,host.y-53
    host.children.out_ring_mask.visible=false
    return host
end
local transferred
local controller={status='',busy={},native_prisoners=function()return {a={}}end,transfer=function(key)transferred=key;return true end}
local search_state,started,eligible
local search={status=function(key)if key=="b" then return search_state,2 end end,
    can_search=function()return eligible==true end,
    start=function(key)started=key end}
local ui=U.new(cm,core,c,state,cat,controller,function()end,B,bonuses,nil,search)
ui.install();eq(created,0);ui.click('epr_buy');eq(paid,0)
local host=native_window();fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush();eq(created,2)
local page=host.children.codex_eltharion_prison
local tabs=host.children.codex_eltharion_prison_entry
assert(page and tabs);eq(page.visible,false);eq(tabs.visible,true)
assert(not tabs.children.epr_section_native,'Text navigation tabs must be absent')
eq(tabs.children.epr_section_collection.tip,'Легендарные узники')
-- Entry follows the native ring rather than screen width or a top toolbar.
local ring=host.children.outer_ring_content_holder
eq(tabs.x+60,ring.x+973);eq(tabs.y+60,ring.y+417)
ring.x=ring.x+40;repeat_sync();eq(tabs.x+60,ring.x+973)
ui.click('epr_section_collection')
local back=page.children.epr_back
local back_caption=back.text
eq(back_caption,'В Атель Тамару')
eq(page.children.epr_capacity.text,'Камеры — всего 1, занято 0, свободно 1  ·  Казна 2000')
back:SetState('hover')
assert(back_caption~='' and back.text==back_caption,'Button caption must survive the transition to hover')
ui.render()
eq(back:CurrentState(),'hover')
back:SetState('active')
eq(page.visible,true);eq(tabs.visible,false);eq(host.children.centre_holder.visible,false);eq(host.children.outer_ring_content_holder.visible,false)
eq(host.children.movie_holder.visible,true);eq(host.children.button_close.visible,true)
assert(page.x>=host.x and page.x+page.w<=host.x+host.w)
assert(page.y>=host.y+70 and page.y+page.h<=host.y+host.h-70)
ui.click('epr_buy');eq(state.chambers,1);eq(paid,0)
eq(page.children.epr_feedback.text,'Сейчас камер 1, после покупки будет 2. Остаток в казне 1500 монет.')
ui.click('epr_cancel_buy');ui.click('epr_confirm_buy');eq(paid,0)
ui.click('epr_buy');ui.click('epr_confirm_buy');eq(state.chambers,2);eq(paid,500)
eq(page.children.epr_capacity.text,'Камеры — всего 2, занято 0, свободно 2  ·  Казна 1500')
ui.click('epr_buy');eq(state.chambers,2);eq(paid,500)
flush();treasury=0;ui.click('epr_buy');eq(state.chambers,2)
turn=false;treasury=10000;ui.click('epr_buy');ui.click('epr_transfer');eq(transferred,nil)
turn=true;ui.click('epr_card1');ui.click('epr_transfer');eq(transferred,'a')
eq(page.children.epr_race_previous.enabled,false);eq(page.children.epr_race_next.enabled,false)
eq(page.children.epr_race_previous.text,'Назад');eq(page.children.epr_race_next.text,'Далее')
ui.click('epr_race_pick2');eq(ui.race,'r2');eq(ui.selected,'b')
eq(page.children.epr_selected_race_count.text,'0 / 1')
search_state='available';ui.render()
eq(page.children.epr_transfer.text,'Начать розыск · 5 припасов')
eq(page.children.epr_transfer.enabled,true)
ui.click('epr_transfer');eq(started,'b');eq(transferred,'a')
search_state='ready';ui.render()
eq(page.children.epr_selected_status.text,'Перехват доступен в журнале заданий.')
eq(page.children.epr_transfer.enabled,false)
assert(page.children.epr_transfer.tip:find('армию Иврессе',1,true))
eligible=true
local before=paid
ui.click('epr_search')
eq(page.children.epr_search.text,'Розыск');eq(page.children.epr_search:CurrentState(),'selected')
eq(ui.race,'');eq(ui.selected,'b');eq(page.children.epr_progress.text,'Целей: 1')
eq(page.children.epr_status1.text,'Цель розыска')
local native_prisoners=controller.native_prisoners
controller.native_prisoners=function()return {}end
state.search={key='b',phase='ready'}
ui.render()
eq(page.children.epr_name1.text,'B');eq(page.children.epr_status1.text,'Перехват')
eq(page.children.epr_name2.text,'A');eq(page.children.epr_progress.text,'Целей: 2')
state.search=nil;eligible=false;controller.native_prisoners=native_prisoners
ui.render()
eq(page.children.epr_empty_roster.visible,true);eq(page.children.epr_progress.text,'Целей: 0')
eq(paid,before);eq(started,'b')
ui.click('epr_all')
search_state=nil
ui.click('epr_race_pick3');eq(ui.race,'r1');eq(ui.selected,'a')
ui.click('epr_captured');eq(page.children.epr_empty_roster.visible,true);eq(page.children.epr_portrait1_mask.visible,false)
ui.click('epr_all')
state.pending.a={key='a',race='r1',fm=17};ui.selected='a';ui.render();eq(page.children.epr_transfer.enabled,true)
eq(page.children.epr_transfer.text,'Повторить перевод')
ui.click('epr_buy');assert(page.children.epr_feedback.text:find('после покупки',1,true))
controller.status='Перевод принят';ui.click('epr_transfer');eq(page.children.epr_feedback.text,'Перевод принят')
controller.busy.a=true;ui.render();eq(page.children.epr_transfer.enabled,false)
eq(page.children.epr_transfer.text,'Переводим…')
controller.busy.a=nil;state.pending.a=nil
assert(c.reserve(state,{key='a',race='r1'}));assert(c.commit(state,'a'))
ui.race='';ui.click('epr_captured');eq(page.children.epr_progress.text,'Собрано: 1 / 2')
eq(page.children.epr_all.text,'Все лорды  1 / 2');eq(page.children.epr_captured.text,'Коллекция  1 / 2')
state.serving.b={key='b',race='r2'}
ui.render();eq(page.children.epr_status2.text,'На службе')
eq(page.children.epr_progress.text,'Собрано: 2 / 2')
ui.click('epr_card2')
eq(page.children.epr_selected_status.text,'На службе у Иврессе')
eq(page.children.epr_transfer.visible,false)
state.serving.b=nil
ui.click('epr_bonuses');eq(page.children.epr_bonus_current.text,'+5% к эффекту')
eq(page.children.epr_bonus_reward.text,'Особая награда');eq(page.children.epr_card1.visible,false)
eq(page.children.epr_portrait1_mask.visible,false);eq(page.children.epr_race_pick1.visible,false)
ui.click('epr_native');eq(page.children.epr_progress.text,'Собрано: 1 / 2')
host.children.centre_holder.visible=true;repeat_sync();eq(host.children.centre_holder.visible,false)
ui.click('epr_back');eq(page.visible,false);eq(tabs.visible,true);eq(host.children.centre_holder.visible,true);eq(host.children.out_ring_mask.visible,false)
ui.click('epr_section_collection');fire('PanelClosedCampaign','dungeon_of_athel_tamarha')
eq(host.children.centre_holder.visible,true);eq(page.visible,false)
host.visible=false;ui.click('epr_buy');eq(paid,500)
host.visible=true;fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush();eq(created,2);eq(page.visible,false)
local function destroy(node)node.valid=false;for _,child in pairs(node.children)do destroy(child)end end
destroy(host);root.children.dungeon_of_athel_tamarha=nil
local rebuilt=native_window();fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush();eq(created,4)
ui.click('epr_section_collection');eq(rebuilt.children.codex_eltharion_prison.visible,true);eq(rebuilt.children.button_close.visible,true)
eq(c.count(state),1);eq(state.chambers,2)
-- A UI refresh can remove just our page while retaining the native host.
destroy(rebuilt.children.codex_eltharion_prison)
rebuilt.children.codex_eltharion_prison=nil
repeat_sync();eq(created,5)
eq(rebuilt.children.centre_holder.visible,true)
eq(rebuilt.children.codex_eltharion_prison.visible,false)
ui.click('epr_section_collection');rebuilt.visible=false;repeat_sync()
eq(rebuilt.children.centre_holder.visible,true)
eq(rebuilt.children.codex_eltharion_prison.visible,false)
-- Reopen before the next poll, without a close notification.
rebuilt.visible=true;fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush()
ui.click('epr_section_collection');rebuilt.visible=false;rebuilt.visible=true
fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush()
eq(rebuilt.children.codex_eltharion_prison.visible,false)
eq(rebuilt.children.centre_holder.visible,true)
ui.click('epr_section_collection')
-- A delayed open callback cannot reset a selection made after a sync mount.
fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');repeat_sync()
ui.click('epr_section_collection');flush()
eq(rebuilt.children.codex_eltharion_prison.visible,true)
-- Native groups are restored by identity, not just reused names.
rebuilt.children.out_ring_mask:Destroy();local replacement=component('out_ring_mask',rebuilt)
repeat_sync();eq(replacement.visible,false)
ui.click('epr_back');eq(replacement.visible,true)
ui.click('epr_section_collection')
local live_page=rebuilt.children.codex_eltharion_prison
live_page.children.epr_buy:Destroy();component('epr_buy',live_page)
ui.render();assert(live_page.children.epr_buy.text~='')
-- Screen-sized native hosts need a compact page at 1280x720 / UI scaling.
rebuilt.w,rebuilt.h=1280,720;repeat_sync()
ui.click('epr_section_collection')
local compact=rebuilt.children.codex_eltharion_prison
eq(compact.w,980);eq(compact.h,552)
local nav=rebuilt.children.codex_eltharion_prison_entry
eq(nav.visible,false);eq(compact.children.epr_back.enabled,true)
assert(compact.y+compact.h<=rebuilt.y+rebuilt.h-70)
rebuilt.w,rebuilt.h=1600,900;repeat_sync()
eq(rebuilt.children.codex_eltharion_prison.h,672)
eq(rebuilt.children.centre_holder.visible,true)
-- Retained hidden pages must be revalidated after resizing while closed.
fire('PanelClosedCampaign','dungeon_of_athel_tamarha');rebuilt.visible=false
rebuilt.w,rebuilt.h=1280,720;rebuilt.visible=true
fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush();ui.click('epr_section_collection')
eq(rebuilt.children.codex_eltharion_prison.h,552)
fire('PanelClosedCampaign','dungeon_of_athel_tamarha');rebuilt.visible=false
rebuilt.w,rebuilt.h=1600,900;rebuilt.visible=true
fire('PanelOpenedCampaign','dungeon_of_athel_tamarha');flush();ui.click('epr_section_collection')
eq(rebuilt.children.codex_eltharion_prison.h,672)
-- The native campaign library recognizes this runtime panel name as well as
-- the layout filename's name. Either instance/event name must mount the page.
destroy(rebuilt);root.children.dungeon_of_athel_tamarha=nil
local runtime_host=native_window('athel_tamarha_dungeon')
component('dungeon_of_athel_tamarha',root,40,40) -- A same-name UI entry is not the prison content.
fire('PanelOpenedCampaign','athel_tamarha_dungeon');flush();repeat_sync()
assert(runtime_host.children.codex_eltharion_prison,'Runtime-name prison was not mounted')
ui.click('epr_section_collection')
eq(runtime_host.children.codex_eltharion_prison.visible,true)
fire('PanelClosedCampaign','athel_tamarha_dungeon')
eq(runtime_host.children.centre_holder.visible,true)
runtime_host.visible=false
local hud=component('hud_campaign',root,1920,1080)
local resources=component('resources_bar_holder',hud,790,67)
component('global_effect_list',resources)
repeat_sync()
assert(not hud.children.codex_prison_bonus_hud and not hud.children.codex_prison_bonus_popup)
runtime_host.visible=true
fire('PanelOpenedCampaign','athel_tamarha_dungeon');flush()
ui.click('epr_section_collection')
ui.click('epr_bonuses')
eq(runtime_host.children.codex_eltharion_prison.visible,true)
eq(ui.tab,'bonuses')
-- A page load or render error must leave the native window and its ring entry usable.
destroy(runtime_host)
local retry_host=native_window('athel_tamarha_dungeon')
local create=core.get_or_create_component
local page_attempts=0
function core:get_or_create_component(id,file,parent)
    if parent==retry_host and id=='codex_eltharion_prison' then
        page_attempts=page_attempts+1
        if page_attempts==1 then error('Page layout could not load')end
        if page_attempts==2 then return false end
    end
    return create(self,id,file,parent)
end
repeat_sync()
local retry_entry=retry_host.children.codex_eltharion_prison_entry
eq(retry_entry.visible,true)
assert(retry_entry.children.epr_section_collection.tip:find('Страница не загрузилась',1,true))
eq(retry_host.children.centre_holder.visible,true)
eq(retry_host.children.codex_eltharion_prison,nil)
repeat_sync()
eq(page_attempts,1)
ui.click('epr_section_collection')
eq(page_attempts,2);eq(retry_entry.visible,true)
local get_faction=cm.get_faction
cm.get_faction=function()error('Failed to render page contents')end
ui.click('epr_section_collection')
local retry_page=retry_host.children.codex_eltharion_prison
eq(retry_page.visible,false);eq(retry_entry.visible,true);eq(retry_host.children.centre_holder.visible,true)
cm.get_faction=get_faction
ui.click('epr_section_collection')
eq(retry_page.visible,true);eq(retry_entry.visible,false);eq(retry_host.children.centre_holder.visible,false)
print('ui: native ring entry, page load and render recovery, visibility restoration and existing actions PASS')
