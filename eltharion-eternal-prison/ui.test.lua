-- Catches UI controls bypassing player-turn/capacity validation, stale selected
-- entries being transferred, and racial filtering corrupting collection data.
local U=dofile('ui.lua')
local c=dofile('collection.lua')
local function eq(a,b)assert(a==b,tostring(a)..' ~= '..tostring(b))end
local state=c.new()
local cat={a={key='a',race='r1',name='A'},b={key='b',race='r2',name='B'}}
local components={}
local function component(id)
    local v={text='',enabled=true,visible=true}
    function v:SetStateText(t)self.text=t end
    function v:SetState(s)self.state=s end
    function v:SetInteractive(e)assert(type(e)=='boolean','SetInteractive requires a boolean');self.enabled=e end
    function v:SetVisible(e)self.visible=e end
    function v:Visible()return self.visible end
    function v:SetImagePath(p)self.image=p end
    function v:SetTooltipText(t)self.tip=t end
    function v:Dimensions()return 1920,1080 end
    function v:MoveTo(x,y)self.x,self.y=x,y end
    function v:PropagatePriority()end
    components[id]=v;return v
end
function find_uicomponent(_,id)return components[id] or component(id)end
common={get_localised_string=function(key)return key end}
local paid,turn,treasury=0,true,2000
local release_purchase
local cm={get_local_faction_name=function()return 'wh2_main_hef_yvresse'end,
    is_local_players_turn=function()return turn end,
    get_faction=function()return {treasury=function()return treasury end}end,
    treasury_mod=function(_,key,amount)eq(key,'wh2_main_hef_yvresse');paid=paid-amount;treasury=treasury+amount end,
    repeat_real_callback=function()end,real_callback=function(_,fn)release_purchase=fn end}
local core={get_ui_root=function()return component('root')end,
    get_or_create_component=function(_,id)return component(id)end,add_listener=function()end}
local transferred
local controller={status='',native_prisoners=function()return {a={}}end,
    transfer=function(key)transferred=key;return true end}
local ui=U.new(cm,core,c,state,cat,controller,function()end)
ui.install();ui.click('epr_open')
ui.click('epr_buy');eq(state.chambers,2);eq(paid,500)
assert(release_purchase);release_purchase();treasury=0
ui.click('epr_buy');eq(state.chambers,2);eq(paid,500)
ui.click('epr_buy');eq(state.chambers,2);eq(paid,500)
turn=false;treasury=10000
ui.click('epr_buy');eq(state.chambers,2)
ui.click('epr_transfer');eq(transferred,nil)
turn=true
ui.click('epr_card1');ui.click('epr_transfer');eq(transferred,'a')
ui.click('epr_race_next');assert(ui.race~='')
local rows=ui.rows();for _,r in ipairs(rows)do eq(r.race,ui.race)end
eq(c.count(state),0)
state.pending.a={key='a',race='r1',fm=17};ui.selected='a';ui.render()
eq(components.epr_transfer.enabled,true)
state.pending.a=nil
assert(c.reserve(state,{key='a',race='r1'}));assert(c.commit(state,'a'))
ui.click('epr_all');ui.race='';ui.click('epr_captured')
eq(components.epr_progress.text,'Поймано: 1 / 2')
ui.click('epr_native');eq(components.epr_progress.text,'Поймано: 1 / 2')
assert(components.epr_close.text~='' and components.epr_race_next.text~='' and components.epr_race_previous.text~='')
print('ui: purchase, player-turn guard, selection and race filter PASS')
