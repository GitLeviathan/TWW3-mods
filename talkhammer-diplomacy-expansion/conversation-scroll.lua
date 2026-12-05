-- Native Listview/List/VSlider own wheel input, clipping and thumb dragging.
local scrolling={}
function scrolling.install(deps)
    local ui=deps.ui
    local root,host,list,box,slider,context,history_context
    local rows,texts={},{}
    local failed_root
    local follow_pending
    local message_view,latest_requested=true,false
    local overlay_holds={}
    local init,show,render,tick,place,scroll=ui.init,ui.show,ui.render_history,ui.tick,ui.place_handle,ui.scroll
    local function blocked() return deps.blocked and deps.blocked() or false end
    local function clean(text) return deps.clean and deps.clean(tostring(text or '')) or tostring(text or '') end
    local function legacy_controls(visible)
        for _,c in ipairs({ui.up or false,ui.down or false,ui.track or false}) do if c then c:SetVisible(visible==true) end end
        if ui.handle then ui.handle:SetVisible(false) end
    end
    local function message_visible() return message_view and not next(overlay_holds) and not blocked() end
    local function visibility()
        local visible=message_visible()
        local native=root==ui.panel and list and failed_root~=ui.panel
        if root==ui.panel and host then host:SetVisible(native and visible or false) end
        if ui.label then ui.label:SetVisible(not native and visible or false) end
        legacy_controls(not native and visible)
    end
    ui.set_message_view=function(visible)
        message_view=visible==true
        if not message_view then follow_pending=nil;latest_requested=false end
        visibility()
    end
    ui.set_message_overlay=function(key,visible)
        overlay_holds[key]=visible==true or nil
        if visible==true then follow_pending=nil;latest_requested=false end
        visibility()
    end
    ui.scroll_to_latest=function()
        latest_requested=true
        follow_pending=nil
        if type(ui.lines)=='table' then ui.view_end=#ui.lines;ui.view_first=1 end
    end
    if deps.ruler and type(deps.ruler.show_conversation)=='function' then
        local show_conversation=deps.ruler.show_conversation
        local personal_context
        deps.ruler.show_conversation=function(faction_key,fallback,...)
            if not faction_key then return show_conversation(faction_key,fallback,...) end
            -- Selection/reopening also needs latest when content has not changed.
            local reopen=not message_view or not ui.frame or not ui.frame:Visible()
            if fallback~=nil or reopen or personal_context~=faction_key then ui.scroll_to_latest() end
            personal_context=faction_key
            ui.set_message_view(true)
            return show_conversation(faction_key,fallback,...)
        end
    end
    local function bind()
        if not ui.panel or failed_root==ui.panel then return false end
        if root==ui.panel and list then return true end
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
        local minimum,maximum,current=property('minValue'),property('maxValue'),property('Value')
        value=math.max(minimum,math.min(value,maximum))
        -- Setting Value/Layout alone can move the thumb without dispatching the
        -- Listview scroll callback. The template's arrow owns that dispatch.
        local bottom=value>=maximum and value>minimum
        local button=assert(ui.deep_find(slider,(bottom or value>current) and 'bottom' or 'top'))
        local step=button:GetProperty('stepSize') or '10'
        -- Never reset Value to zero: a hidden/disabled click would leave the
        -- viewport at the beginning. An endpoint step clamps from any offset.
        button:SetProperty('stepSize',tostring((bottom or value<=minimum) and math.max(1,maximum-minimum+1) or math.max(1,math.abs(value-current))))
        local ok,err=pcall(function() button:SimulateLClick() end)
        button:SetProperty('stepSize',step)
        if not ok then error(err) end
    end
    local function paint(entries,key)
        if not bind() then return false end
        local same=context==key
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
        if changed or latest_requested then
            -- Native callbacks ignore input while their parent is hidden.
            visibility()
            list:Layout()
            if message_visible() then position(property('maxValue')) end
            follow_pending=message_visible() and {root=root,context=key,remaining=3} or nil
        end
        context=key;latest_requested=false
        visibility()
        return true
    end
    local function safe_paint(entries,key)
        local ok,result=pcall(paint,entries,key)
        if ok then return result end
        failed_root=ui.panel
        follow_pending=nil
        if root==ui.panel and host then pcall(function() host:SetVisible(false) end) end
        visibility()
        if deps.log then deps.log('SCROLL|native list unavailable: '..tostring(result)) end
        return false
    end
    local function key(title,explicit)
        return table.concat({ui.mode or 'talk',deps.ruler and deps.ruler.counterpart or '',tostring(explicit or title or '')},'|')
    end
    ui.init=function(...)
        local result=init(...)
        if result then
            local ok,err=pcall(bind)
            if not ok then
                failed_root=ui.panel
                if root==ui.panel and host then pcall(function() host:SetVisible(false) end) end
                visibility()
                if deps.log then deps.log('SCROLL|initialization: '..tostring(err)) end
            end
        end
        return result
    end
    ui.show=function(text,title,...)
        local result=show(text,title,...)
        safe_paint({text or ''},'plain|'..key(title));visibility()
        return result
    end
    ui.show_history=function(header,lines,title,explicit)
        local next_context='history|'..key(title,explicit)
        ui.view_end,ui.view_first=#lines,1
        ui.lines,ui.header,ui.speaker=lines,header,title
        history_context=next_context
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
            local fallback=render();visibility();latest_requested=false;return fallback
        end
        return result
    end
    ui.place_handle=function()
        if root==ui.panel and list and failed_root~=ui.panel then legacy_controls() elseif place then place() end
        visibility()
    end
    ui.scroll=function(direction)
        follow_pending=nil
        if not message_visible() then return false end
        if root==ui.panel and list and failed_root~=ui.panel then position(property('Value')+(direction<0 and -40 or 40));return true end
        if scroll then return scroll(direction) end
        return false
    end
    ui.tick=function(...)
        local result=tick(...)
        local pending=follow_pending;follow_pending=nil
        local handle=root==ui.panel and slider and ui.deep_find(slider,'handle')
        if pending and message_visible() and not (handle and handle:IsDragged()) and root==ui.panel and failed_root~=ui.panel and pending.root==root and pending.context==context then
            local ok,err=pcall(position,property('maxValue'))
            if ok then
                pending.remaining=pending.remaining-1
                if pending.remaining>0 then follow_pending=pending end
            else
                failed_root=ui.panel
                if deps.log then deps.log('SCROLL|native callback unavailable: '..tostring(err)) end
                render()
            end
        end
        visibility()
        return result
    end
end
return scrolling
