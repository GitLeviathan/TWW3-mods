-- Catches releasing the wrong FM, granting progress on failed RELEASE,
-- protecting by stale CQI, and admitting unique heroes/generic lords.
local c=dofile('collection.lua')
local A=dofile('adapter.lua')
local function eq(a,b) assert(a==b,tostring(a)..' ~= '..tostring(b)) end
local function list(items)
    return {num_items=function() return #items end,item_at=function(_,i) return items[i+1] end}
end
local function fixture(mode)
    local world,held,callbacks,events,locks,wounds={},{},{},{},{},{}
    local faction={name=function()return 'enemy'end,is_null_interface=function()return false end,
        character_list=function()return list(world)end,subculture=function()return 'dark_elves'end}
    local warden={name=function()return 'wh2_main_hef_yvresse'end,is_null_interface=function()return false end,
        is_human=function()return true end,treasury=function()return 10000 end}
    local char,fm,details
    details={character_type=function(_,t)return t=='general'end,is_unique=function()return true end,
        character_subtype_key=function()return 'malekith'end,start_pos_key=function()return '100'end,
        get_forename=function()return 'Malekith'end,get_surname=function()return ''end}
    local wounded=mode=='wounded'
    char={is_null_interface=function()return false end,character_details=function()return details end,
        command_queue_index=function()return 41 end,faction=function()return faction end,
        family_member=function()return fm end,is_wounded=function()return wounded end}
    fm={is_null_interface=function()return false end,character=function()return char end,
        command_queue_index=function()return 17 end,character_details=function()return details end}
    world[1],held[1]=char,fm
    local cm={get_faction=function(_,key) return key=='wh2_main_hef_yvresse' and warden or faction end,
        turn_number=function()return 9 end,callback=function(_,f)callbacks[#callbacks+1]=f end,
        get_family_member_by_cqi=function(_,id)if id==17 then return fm end end,
        faction_perform_action_on_prisoner=function(_,f,p,action)
            eq(f,warden);eq(p,fm);eq(action,'codex_eltharion_eternal_transfer')
            if mode=='error' then error('engine failure') end
            if mode~='refuse' then table.remove(held,1) end
        end,
        lock_starting_character_recruitment=function(_,id,key)locks[#locks+1]={id,key}end,
        wound_character=function(_,lookup,turns) wounds[#wounds+1]={lookup,turns};wounded=true end,
        model=function()return {prison_system=function()return {get_faction_prisoners=function()return list(held)end}end,
            world=function()return {faction_list=function()return list({faction})end}end}end}
    local core={add_listener=function(_,name,event,cond,fn)events[event]={cond,fn}end}
    local state=c.new()
    local catalog={malekith={key='malekith',race='dark_elves',name='Malekith'}}
    local controller=A.new(cm,core,c,state,catalog,function()end)
    local function flush()while #callbacks>0 do local f=table.remove(callbacks,1);f()end end
    return {control=controller,state=state,char=char,fm=fm,details=details,held=held,
        world=world,flush=flush,locks=locks,wounds=wounds,events=events,faction=faction}
end
local f=fixture()
eq(f.control.transfer('malekith'),true);f.flush()
eq(c.count(f.state),1);eq(#f.held,0)
eq(f.state.prisoners.malekith.fm,17)
eq(f.state.prisoners.malekith.race,'dark_elves')
eq(f.locks[1][1],'100');eq(f.locks[1][2],'enemy')
eq(f.wounds[1][1],'character_cqi:41');assert(f.wounds[1][2]>=100000)
eq(f.control.transfer('malekith'),false)
-- Destruction does not clear custody, even if the FM now vanishes.
f.fm.is_null_interface=function()return true end
f.world[1]=nil
f.control.reconcile();eq(c.count(f.state),1)
-- A re-created character has a new CQI and FM, but the same subtype.
f.fm.is_null_interface=function()return false end
f.char.command_queue_index=function()return 99 end
f.char.is_wounded=function()return false end
f.world[1]=f.char
f.control.protect(f.char)
eq(f.wounds[#f.wounds][1],'character_cqi:99')
f=fixture('wounded');f.control.transfer('malekith');f.flush()
eq(#f.wounds,1) -- Native RELEASE may already leave the lord briefly wounded.
for _,mode in ipairs({'refuse','error'}) do
    f=fixture(mode);f.control.transfer('malekith');f.flush()
    eq(c.count(f.state),0);eq(c.occupied(f.state),0);eq(#f.held,1);eq(#f.wounds,0)
end
f=fixture();f.details.character_type=function()return false end
eq(f.control.transfer('malekith'),false);eq(c.count(f.state),0)
f=fixture();f.details.is_unique=function()return false end
eq(f.control.transfer('malekith'),false)
f=fixture();f.state.chambers=1
eq(c.reserve(f.state,{key='morathi',race='dark_elves'}),true)
eq(c.commit(f.state,'morathi'),true)
eq(f.control.transfer('malekith'),false);eq(#f.held,1)
-- Recover a save interrupted after successful native RELEASE but before commit.
f=fixture();eq(c.reserve(f.state,{key='malekith',race='dark_elves',fm=17}),true)
table.remove(f.held,1);f.control.reconcile();eq(c.count(f.state),1)
-- Exercise real registered event handlers, including the automatic capture
-- path and loss of the original character before native confirmation.
f=fixture();f.control.install_listeners()
local capture=f.events.ImprisonmentEvent
local context={faction=function()return {name=function()return 'wh2_main_hef_yvresse'end}end,
    prisoner_family_member=function()return f.fm end}
eq(capture[1](context),true);capture[2](context)
f.fm.is_null_interface=function()return true end;f.world[1]=nil
f.flush();eq(c.count(f.state),1)
f=fixture();f.control.install_listeners();f.control.transfer('malekith');f.flush()
f.char.command_queue_index=function()return 123 end;f.char.is_wounded=function()return false end
f.events.CharacterCreated[2]({character=function()return f.char end});f.flush()
eq(f.wounds[#f.wounds][1],'character_cqi:123')
print('adapter: transfer confirmation, custody, respawn, capacity and exclusions PASS')
