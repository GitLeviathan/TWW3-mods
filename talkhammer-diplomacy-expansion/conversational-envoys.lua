local envoys={}
local function copy(t)
    local out={}; for k,v in pairs(t or {}) do out[k]=v end; return out
end

function envoys.new(deps)
    local api={}
    local function save() if deps.state.save then deps.state.save() end end
    local interrupted=false
    for _,dialogues in pairs(deps.state.data and deps.state.data.envoy_dialogues or {}) do
        for _,record in pairs(dialogues) do
            if record.status=='awaiting' then record.status='interrupted'; interrupted=true end
        end
    end
    if interrupted then save() end
    local function records()
        local data=deps.state.data
        if not data then return end
        data.envoy_dialogues=data.envoy_dialogues or {}
        local key=deps.player()
        data.envoy_dialogues[key]=data.envoy_dialogues[key] or {}
        return data.envoy_dialogues[key]
    end
    function api.prepare(key,text,player,turn)
        if not deps.eligible(key) or player~=deps.player() then return end
        local all=records(); if not all then return end
        local previous=all[key] or {}
        local draft=previous.draft
        local record={serial=(previous.serial or 0)+1,status='awaiting',text=text,draft=draft,turn=turn}
        all[key]=record; save()
        return {campaign=deps.state.data,player=player,key=key,record=record,turn=turn,draft=draft}
    end
    function api.cancel(key)
        local all=records(); local previous=all and all[key]
        if previous then all[key]={serial=previous.serial+1,status='idle'}; save() end
    end
    function api.current(token)
        if not token or token.used or token.record.status~='awaiting' or token.campaign~=deps.state.data or token.player~=deps.player() or token.turn~=deps.now() then return false end
        local all=records(); return all and all[token.key]==token.record or false
    end
    function api.finish(token,decision)
        if not token then return false end
        -- Consume stale responses so they cannot fall through into an unrelated stock action.
        if not api.current(token) then return true end
        local all=records()
        if all[token.key]~=token.record then return true end
        token.used=true
        local r,c=token.record,decision and decision.commission
        if type(c)~='table' or c.stage=='none' then r.status='idle'; r.draft=nil; save(); return false end
        if type(decision.line)~='string' or not decision.line:match('%S') then r.status='idle'; save(); return true end
        if not deps.eligible(token.key) then
            r.status='stopped'; r.draft=nil; save()
            deps.report(token.key,deps.unavailable or 'The commission is no longer available.'); return true
        end
        if c.stage=='clarify' then
            r.status='clarify'; r.draft={kind=c.kind or 'union',from=type(c.from)=='string' and c.from or '',to=type(c.to)=='string' and c.to or '',content=type(c.content)=='string' and c.content or ''}
            save(); deps.report(token.key,decision.line); return true
        end
        local draft=r.draft
        r.draft=nil
        if c.stage=='decline' then r.status='declined'; save(); deps.report(token.key,decision.line); return true end
        if c.stage~='accept' then r.status='idle'; save(); return false end
        local words=deps.fold and deps.fold(r.text) or r.text:lower()
        words=words:gsub('[%p%s]','')
        if draft and (words=='yes' or words=='да' or words=='верно' or words=='именно' or words=='подтверждаю')
            and (c.from~=draft.from or c.to~=draft.to or (c.kind or 'union')~=(draft.kind or 'union')
                or (c.kind=='letter' and c.content~=draft.content)) then
            r.status='clarify'; r.draft=draft; save()
            deps.report(token.key,deps.changed or 'Please clarify the exact parties before changing the commission.'); return true
        end
        local letter=c.kind=='letter'
        if c.kind and c.kind~='letter' and c.kind~='union' then r.status='stopped'; save(); return true end
        local ok,why
        if letter then
            ok=type(c.content)=='string' and c.content:match('%S') and c.from==token.key and deps.preview_letter
            if ok then ok,why=deps.preview_letter(token.key,c.to,c.content) end
        else ok,why=deps.preview(token.key,c.from,c.to) end
        if not ok then r.status='stopped'; save(); deps.report(token.key,why or deps.invalid or 'Specify the sender, recipient and message.'); return true end
        -- Persist the consumed decision before issuing the recipient request.
        r.status='submitted'; r.from=c.from; r.to=c.to; r.kind=c.kind or 'union'; r.content=c.content; save()
        deps.report(token.key,decision.line)
        local sent,reason
        if letter then sent,reason=deps.submit_letter(token.key,c.to,c.content)
        else sent,reason=deps.submit(token.key,c.from,c.to) end
        if not sent then r.status='stopped'; save(); if reason then deps.report(token.key,reason) end end
        return true
    end
    function api.context(key)
        if not deps.eligible(key) then return '' end
        local all=records(); local r=all and all[key]
        return '\nRULER CORRESPONDENCE AND CONFEDERATION COMMISSIONS:\n'
            .. 'Use commission.stage=none for ordinary discussion or advice. Only a CURRENT player directive, or an answer to your saved clarification, authorizes a commission. '
            .. 'Resolve references using recent dialogue; do not guess if multiple rulers are possible. Ask one concrete clarification with stage=clarify when target or direction is unclear. '
            .. 'Use kind=letter for a question, proposal, message, thank-you or explicitly requested continuation addressed by you to another ruler. from is your speaker_key, to is the exact recipient key, content is the complete message in your own voice addressed to them. Clarify missing recipient or substance, preserving all understood fields including kind/content. A saved clarification is not consent to different content. Use kind=union for confederation. Keep understood terms in from/to using EXACT faction keys from available_factions; unknown fields are empty strings. '
            .. 'A short answer such as Yes may confirm the exact saved clarification. Changing topic or cancelling means stage=none and clears that draft. '
            .. 'Once terms are understood, express your honest opinion BEFORE agreeing. State concrete grievances if present; vassalage or corruption does not substitute for voluntary consent to this commission. '
            .. 'Use stage=decline if you object: no request is sent. Use stage=accept only if the player authorized these exact terms AND you agree. '
            .. 'No additional confirmation button is needed. Lua will validate and send the recipient request after your acceptance; do not claim it was already sent or completed. '
            .. 'Set the ordinary action field to none for any non-none commission stage. Do not promise future diplomatic actions under stage=none. '
            .. 'Letters can address ONE other existing AI ruler, including a different subculture or enemy. Discuss the actual question or proposal and your honest position; do not reduce questions to thanks. A letter never executes promises, treaties, payments or campaign actions: agreed terms require a separate agreement card and explicit confirmation. Include previous exchange context only when the player currently requests a new message or continuation; never send an unsolicited followup. For kind=union only, confederation between yourself and ONE other existing AI faction is supported here. No automatic peace step; no war, no player faction, same subculture required. '
            .. 'Return normal dialogue in line, including the clarification or honest opinion. Use readable prose, never arrow symbols.\n'
            .. deps.encode({current_message=r and r.text or '',clarification=r and r.draft or nil,
                speaker_key=key,previous_exchanges=deps.correspondence_context and deps.correspondence_context(key) or '',available_factions=deps.roster(key)})
    end
    function api.schema(format)
        local out=copy(format); out.json_schema=copy(format.json_schema)
        local schema=copy(out.json_schema.schema); out.json_schema.schema=schema
        schema.properties=copy(schema.properties); schema.required=copy(schema.required)
        schema.properties.commission={type='object',properties={stage={type='string',enum={'none','clarify','decline','accept'}},
            kind={type='string',enum={'union','letter'}},from={type='string'},to={type='string'},content={type='string'}},required={'stage','kind','from','to','content'},additionalProperties=false}
        schema.required[#schema.required+1]='commission'
        return out
    end
    return api
end

function envoys.install(deps,api,negotiation)
    local cm,state=deps.cm,deps.state
    local function eligible(key)
        if not api.direct() then return false end
        local me=api.live(cm:get_local_faction_name(true)); local ruler=api.live(key)
        return me and ruler and not ruler:is_human() and ruler:is_vassal_of(me)
    end
    return envoys.new({state=state,player=function() return cm:get_local_faction_name(true) end,
        now=function() return cm:turn_number() end,eligible=eligible,preview=negotiation.preview_union,
        submit=negotiation.submit_union,preview_letter=negotiation.preview_letter,submit_letter=negotiation.submit_letter,
        correspondence_context=negotiation.correspondence_context,report=api.report,encode=deps.json.encode,fold=deps.fold,
        unavailable=api.tr('The commission is no longer available.','Поручение больше недоступно: проверь текущие дипломатические связи.'),
        invalid=api.tr('Specify the sender, recipient and message.','Уточни отправителя, адресата и содержание письма.'),
        changed=api.tr('Clarify the parties and content of the commission.','Уточни стороны и содержание поручения. Короткое подтверждение не меняет ранее названные условия.'),
        roster=function(key)
            local roster={}
            for _,k in ipairs(deps.world.keys or {}) do
                local f=api.live(k)
                if f and not f:is_human() then
                    local row={key=k,name=deps.world.name_of(k),ruler=(api.label_ruler or deps.world.name_of)(k),subculture=f:subculture()}
                    pcall(function() row.at_war_with_speaker=f:at_war_with(api.live(key)) end)
                    roster[#roster+1]=row
                end
            end
            return roster
        end})
end
return envoys
