-- Native Listview/List/VSlider own wheel input, clipping and thumb dragging.
local scrolling={}
function scrolling.install(deps)
    local ui=deps.ui
    local root,host,list,box,slider,left,right,context,history_context
    local rows,texts={},{}
    local failed_root,drag_frame,drag_on
    local follow_pending
    local side_root
    local init,show,render,tick,place,scroll,apply_drag=ui.init,ui.show,ui.render_history,ui.tick,ui.place_handle,ui.scroll,ui.apply_drag
    local function blocked() return deps.blocked and deps.blocked() or false end
    local function clean(text) return deps.clean and deps.clean(tostring(text or '')) or tostring(text or '') end
    local function legacy_controls(visible)
        for _,c in ipairs({ui.up or false,ui.down or false,ui.track or false}) do if c then c:SetVisible(visible==true) end end
        if ui.handle then ui.handle:SetVisible(false) end
    end
    local function borders()
        if side_root==ui.panel then return end
        side_root=ui.panel
        left,right=ui.deep_find(ui.panel,'th_drag_left'),ui.deep_find(ui.panel,'th_drag_right')
        for _,c in ipairs({left or false,right or false}) do if c then c:AddScriptEventReporter() end end
    end
    local function bind()
        if not ui.panel or failed_root==ui.panel then return false end
        if root==ui.panel and list then return true end
        borders()
        local candidate=ui.deep_find(ui.panel,'th_history_host')
        if not candidate then return false end
        candidate:SetVisible(false) -- A partial native tree must never cover the fallback body.
        local created=assert(deps.create('th_history_list','ui/talkhammer/th_history_list.twui.xml',candidate))
        local content=assert(ui.deep_find(created,'list_box'))
        local bar=assert(ui.deep_find(created,'vslider'))
        root,host,list,box,slider=ui.panel,candidate,created,content,bar
        rows,texts={},{};context=nil;follow_pending=nil;legacy_controls()
        return true
    end
    local function property(name)
        return tonumber(slider:GetProperty(name)) or 0
    end
    local function position(value)
        slider:SetProperty('Value',tostring(math.max(property('minValue'),math.min(value,property('maxValue')))))
        slider:Layout()
    end
    local function paint(entries,key)
        if not bind() then return false end
        local same=context==key
        local old,maximum=property('Value'),property('maxValue')
        local follow=not same or old>=maximum-1
            or follow_pending and follow_pending.root==root and follow_pending.context==context and follow_pending.value==old
        local changed=not same
        for i,text in ipairs(entries) do
            text=clean(text)
            local row=rows[i]
            if not row then
                row=assert(deps.create('th_history_entry_'..i,'ui/talkhammer/th_history_entry.twui.xml',box))
                rows[i]=row
                row:SetCanResizeWidth(true);row:SetCanResizeHeight(true)
                row:SetInteractive(false)
            end
            row:SetVisible(true)
            if texts[i]~=text then
                row:Resize(695,24);row:SetStateText(text)
                local _,height=row:TextDimensions()
                assert(type(height)=='number' and height>=0,'Message height unavailable')
                row:Resize(695,math.max(24,math.ceil(height)+12))
                texts[i]=text;changed=true
            end
        end
        for i=#entries+1,#rows do
            if texts[i]~=nil then changed=true end
            rows[i]:SetVisible(false);texts[i]=nil
        end
        if changed then
            list:Layout();position(follow and property('maxValue') or old)
            follow_pending=follow and {root=root,context=key,value=property('Value')} or nil
        end
        context=key
        ui.label:SetVisible(false);host:SetVisible(not blocked());legacy_controls()
        return true
    end
    local function safe_paint(entries,key)
        local ok,result=pcall(paint,entries,key)
        if ok then return result end
        failed_root=ui.panel
        follow_pending=nil
        if root==ui.panel and host then pcall(function() host:SetVisible(false) end) end
        legacy_controls(true)
        if deps.log then deps.log('SCROLL|native list unavailable: '..tostring(result)) end
        return false
    end
    local function key(title,explicit)
        return table.concat({ui.mode or 'talk',deps.ruler and deps.ruler.counterpart or '',tostring(explicit or title or '')},'|')
    end
    local function drag()
        local frame=ui.frame
        if not frame then return end
        if ui.panel then borders() end
        if not left and not right then if apply_drag then return apply_drag() end;return end
        local enabled=not ui.drag_enabled or ui.drag_enabled()
        local hover=(left and left:IsMouseOverChildren()) or (right and right:IsMouseOverChildren())
        local on=not blocked() and enabled and (hover or frame:IsDragged()) or false
        if drag_frame~=frame or drag_on~=on then
            frame:SetInteractive(true);frame:SetMoveable(on)
            drag_frame,drag_on=frame,on
        end
    end
    ui.apply_drag=function() drag() end
    ui.init=function(...)
        local result=init(...)
        if result then
            local ok,err=pcall(bind)
            if not ok then
                failed_root=ui.panel
                if root==ui.panel and host then pcall(function() host:SetVisible(false) end) end
                legacy_controls(true)
                if deps.log then deps.log('SCROLL|initialization: '..tostring(err)) end
            end
            drag()
        end
        return result
    end
    ui.show=function(text,title,...)
        local result=show(text,title,...)
        if not safe_paint({text or ''},'plain|'..key(title)) then return result end
        return result
    end
    ui.show_history=function(header,lines,title,explicit)
        ui.lines,ui.header,ui.speaker=lines,header,title
        ui.view_end,ui.view_first=#lines,1
        history_context='history|'..key(title,explicit)
        return ui.render_history()
    end
    ui.render_history=function()
        local lines=ui.lines
        if type(lines)~='table' then return render() end
        local entries={}
        if ui.header and ui.header~='' then entries[#entries+1]=ui.header end
        for _,line in ipairs(lines) do entries[#entries+1]=line end
        ui.in_history=true
        local result=show('',ui.speaker)
        if not safe_paint(entries,history_context or key(ui.speaker)) then
            return render()
        end
        return result
    end
    ui.place_handle=function()
        if root==ui.panel and list and failed_root~=ui.panel then legacy_controls() elseif place then return place() end
    end
    ui.scroll=function(direction)
        follow_pending=nil
        if root==ui.panel and list and failed_root~=ui.panel then position(property('Value')+(direction<0 and -40 or 40));return true end
        if scroll then return scroll(direction) end
        return false
    end
    ui.tick=function(...)
        local result=tick(...)
        local pending=follow_pending;follow_pending=nil
        if pending and root==ui.panel and failed_root~=ui.panel and pending.root==root and pending.context==context and pending.value==property('Value') then
            position(property('maxValue'))
        end
        drag()
        if root==ui.panel and host then host:SetVisible(failed_root~=ui.panel and not blocked()) end
        return result
    end
    if deps.core then
        for _,event in ipairs({'ComponentMouseOn','ComponentMouseOff'}) do
            deps.core:add_listener('TalkHammerBorderDrag'..event,event,function(c)
                return c.string=='th_drag_left' or c.string=='th_drag_right'
            end,function() drag() end,true)
        end
    end
end
return scrolling
