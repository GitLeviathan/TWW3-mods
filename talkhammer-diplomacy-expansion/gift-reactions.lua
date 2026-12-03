local reactions={}

function reactions.install(deps,api)
    local state,cm=deps.state,deps.cm
    local function save() if state.save then state.save() end end
    local function mailbox()
        if not state.data then return end
        state.data.gift_reactions=state.data.gift_reactions or {}
        local player=cm:get_local_faction_name(true)
        local all=state.data.gift_reactions
        all[player]=all[player] or {serial=0,events={}}
        return all[player]
    end
    -- An already submitted bridge request is never replayed on load/reinstallation.
    local interrupted=false
    for _,box in pairs(state.data and state.data.gift_reactions or {}) do
        for _,event in pairs(box.events or {}) do
            if event.status=='announcement' or event.status=='reply' then
                event.status='interrupted'; interrupted=true
            end
        end
    end
    if interrupted then pcall(save) end

    local function alive_ai(key)
        local ok,f=pcall(api.live,key)
        if not ok or not f then return end
        local human_ok,human=pcall(function() return f:is_human() end)
        if human_ok and human==false then return f end
    end
    local function regions_of(gift)
        local input=gift.regions or (gift.region and {gift.region})
        if type(input)~='table' then return end
        local out,seen={},{}
        for _,key in ipairs(input) do
            if type(key)~='string' or key=='' then return end
            if not seen[key] then out[#out+1]=key;seen[key]=true end
        end
        if #out>0 then return out end
    end
    local function owned(regions,to)
        for _,key in ipairs(regions) do
            local ok,owner=pcall(api.owner_of,key)
            if not ok or owner~=to then return false end
        end
        return true
    end
    local function name(key)
        local ok,label=pcall(api.label_ruler,key)
        return ok and type(label)=='string' and label~='' and label or key
    end
    local function places(regions)
        local out={}
        for _,key in ipairs(regions) do
            local ok,label=pcall(api.place_name,key)
            out[#out+1]=ok and type(label)=='string' and label~='' and label or key
        end
        return table.concat(out,', ')
    end
    local function relation(first,second,method)
        local ok,result=pcall(function() return first[method](first,second) end)
        if ok and type(result)=='boolean' then return tostring(result) end
        return 'unknown'
    end
    local function relations(from,to)
        local a,b=alive_ai(from),alive_ai(to)
        if not a or not b then return 'Bilateral relations unknown.' end
        local function row(first,second,other_key)
            -- Native campaign scripts pass a faction key string to this attitude API.
            local ok,score=pcall(function() return first:diplomatic_attitude_towards(other_key) end)
            local attitude=ok and type(score)=='number' and score==score and score>-math.huge and score<math.huge
                and tostring(score) or 'unknown'
            return 'attitude='..attitude..', at_war='..relation(first,second,'at_war_with')
                ..', allied='..relation(first,second,'allied_with')
                ..', vassal_of_other='..relation(first,second,'is_vassal_of')
                ..', non_aggression_pact='..relation(first,second,'non_aggression_pact_with')
        end
        return from..' toward '..to..': '..row(a,b,to)..'\n'..to..' toward '..from..': '..row(b,a,from)
    end
    local function publish(event,speaker,line,stage)
        -- Publication failures must not unwind an already completed campaign transfer.
        pcall(api.report,event.from,name(speaker)..': '..line,event.to)
        if api.on_event then
            local regions={};for i,key in ipairs(event.regions) do regions[i]=key end
            pcall(api.on_event,{id=event.id,from=event.from,to=event.to,speaker=speaker,
                line=line,regions=regions,stage=stage,forced=event.forced,group_id=event.group_id})
        end
    end
    local function stop(event,status)
        event.status=status;pcall(save)
    end
    local function confirmed(gift)
        if type(gift)~='table' or not state.data then return false end
        if gift.campaign and gift.campaign~=state.data then return false end
        if type(gift.from)~='string' or type(gift.to)~='string' or gift.from==gift.to then return false end
        if not alive_ai(gift.from) or not alive_ai(gift.to) then return false end
        local regions=regions_of(gift)
        if not regions or not owned(regions,gift.to) then return false end
        local box=mailbox()
        -- A marker, even if its old event was pruned, always denotes an already consumed gift.
        if gift.reaction_id~=nil then return false end
        box.serial=(box.serial or 0)+1
        local id=tostring(box.serial)
        gift.reaction_id=id
        local event={id=id,from=gift.from,to=gift.to,regions=regions,turn=cm:turn_number(),
            forced=gift.forced,group_id=gift.group_id,status='announcement'}
        box.events[id]=event
        -- Marker and request phase precede bridge dispatch; failed requests are consumed too.
        save()
        local campaign,player=state.data,cm:get_local_faction_name(true)
        local function current(stage)
            if campaign~=state.data or player~=cm:get_local_faction_name(true) then return false end
            if box.events[id]~=event or event.status~=stage then return false end
            if event.turn~=cm:turn_number() then stop(event,'expired');return false end
            if not alive_ai(event.from) or not alive_ai(event.to) or not owned(regions,event.to) then
                stop(event,'unavailable');return false
            end
            return true
        end
        local fact='CONFIRMED SETTLEMENT GIFT: '..name(event.from)..' has already transferred '
            ..places(regions)..' to '..name(event.to)..'. The recipient owns these settlements now.'
        local coercion=gift.forced==true and 'The donor was forced/ordered to transfer these settlements.'
            or 'The player arranged this transfer; voluntary enthusiasm is not established.'
        local shared='\n'..coercion..'\nCURRENT BILATERAL FACTS:\n'..relations(event.from,event.to)
            ..'\nUse your own directional attitude score toward the other ruler and these facts to shape your reaction (positive is favorable, negative is hostile). The other ruler may feel differently; peace alone does not establish friendship. Unknown means unknown: do not invent rivalry, gratitude, alliances or past favors.'
            ..' This is correspondence after an accomplished event, not consent to a proposed transfer.'
            ..' No refusal can undo the gift. Do not promise or execute any treaty, payment or campaign action. Set gold to zero.'
        local function clean(line)
            if type(line)~='string' then return end
            line=line:gsub('%s+',' '):match('^%s*(.-)%s*$')
            if line~='' then return line end
        end
        local function request(who,prompt,stage,receive)
            local ok,sent=pcall(api.ask,who,prompt,function(line)
                local handled=pcall(function()
                    if not current(stage) then return end
                    line=clean(line)
                    if not line then stop(event,'failed');return end
                    receive(line)
                end)
                if not handled and campaign==state.data then stop(event,'failed') end
            end,true)
            if (not ok or not sent) and current(stage) then stop(event,'failed') end
        end
        request(event.from,fact..shared..'\nAddress '..name(event.to)
            ..' directly. Announce the completed gift and express your honest feelings, including resentment if coerced. Do not ask whether to send it.',
            'announcement',function(line)
                event.announcement=line;event.status='reply';save()
                publish(event,event.from,line,'announcement')
                if not current('reply') then return end
                request(event.to,fact..shared..'\n'..name(event.from)..' addresses you:\n'..line
                    ..'\nReply directly to '..name(event.from)..' with your genuine reaction. Gratitude is optional; sarcasm, suspicion, displeasure or warmth may fit your actual relations. Do not mechanically thank an enemy. Do not refuse the historical fact of receipt.',
                    'reply',function(answer)
                        event.reply=answer;event.status='completed';save()
                        publish(event,event.to,answer,'reply')
                    end)
            end)
        return true
    end
    return {confirmed=function(gift)
        local ok,result=pcall(confirmed,gift)
        return ok and result==true
    end}
end
return reactions
