-- Present a persisted complaint through the existing TalkHammer UI. No model or native actions here.
local presentation={}
function presentation.new(deps)
    local ui,ruler=deps.ui,deps.ruler
    local active
    local hide=ui and ui.hide
    if hide then ui.hide=function(...) active=nil;return hide(...) end end
    return function(d,request)
        if not ui or not ruler or ruler.accept_shown or (deps.busy and deps.busy()) then return false end
        local campaign=deps.campaign and deps.campaign()
        if active and (active.campaign~=campaign or active.player~=deps.player() or not ui.frame or not ui.frame:Visible()
            or ui.mode~=active.mode or active.mode=='talk' and ruler.counterpart~=active.who) then active=nil end
        if active then return false end
        for _,key in ipairs({ruler.counterpart or '',d.from,d.to}) do
            if ruler.awaiting and ruler.awaiting[key] then return false end
        end
        if d.room_id then
            local groups=deps.groups()
            if not groups or groups.present(d.room_id)~=true then return false end
            active={campaign=campaign,player=deps.player(),mode='group'}
            return true
        end
        if not ui.init() or not ui.frame or not ui.field or ui.mode~='talk' then return false end
        if (ui.field:GetStateText() or ''):match('%S') or (ui.compose or ''):match('%S') then return false end
        local who=d.from==deps.player() and d.to or d.from
        if not ruler.show_conversation then return false end
        if request then
            local clear=ruler.pending_field_clear
            local ok,asked=pcall(request)
            ruler.pending_field_clear=clear
            if not ok or not asked then return false end
        end
        ruler.counterpart=who;ruler.pending_panel=nil
        ruler.show_conversation(who)
        if ui.set_sub then
            local ru=deps.language and deps.language()=='ru'
            ui.set_sub((ru and 'Спор №' or 'Dispute #')..d.id..(ru and ' · Срок для решения: ход ' or ' · Mediation until turn ')..d.due)
        end
        if not ui.frame:Visible() or ui.mode~='talk' then return false end
        active={campaign=campaign,player=deps.player(),mode='talk',who=who}
        return true
    end
end
return presentation
