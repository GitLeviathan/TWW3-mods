-- Guards TalkHammer's own diplomatic actions; this does not block the game's native AI.
local mediation={}
function mediation.install(deps,module)
    local cm,state,ruler=deps.cm,deps.state,deps.ruler or {}
    local actions,parley,vassals=deps.actions or {},deps.parley or {},deps.vassals or {}
    local service,bypass,audience_dispute
    local function now() return cm:turn_number() end
    local function player() return cm:get_local_faction_name(true) end
    local function tr(en,ru) return deps.language and deps.language()=='ru' and ru or en end
    local function save() if state.save then state.save() end end
    local function trace(line) if deps.log then pcall(deps.log,'MEDIATION|'..line) end end
    local function live(key)
        if type(key)~='string' or key=='' then return end
        local ok,f=pcall(function() return cm:get_faction(key) end)
        if not ok or not f then return end
        local valid=pcall(function() assert(not f:is_null_interface() and not f:is_dead()) end)
        if valid then return f end
    end
    local function bool(f,method,other)
        local ok,result=pcall(function() return f[method](f,other) end)
        return ok and result==true
    end
    local function relation(key)
        local f,me=live(key),live(player())
        if not f or not me then return 'outside' end
        if key==player() then return 'player' end
        if bool(f,'is_human') then return 'outside' end
        if bool(f,'is_vassal_of',me) then return 'vassal' end
        if bool(f,'allied_with',me) then return 'ally' end
        return 'outside'
    end
    local function protected(a,b) return a~=b and relation(a)~='outside' and relation(b)~='outside' end
    local function at_war(a,b)
        local f,g=live(a),live(b);if not f or not g then return nil end
        local ok,result=pcall(function() return f:at_war_with(g) end)
        if ok and type(result)=='boolean' then return result end
    end
    local function label(key)
        if deps.labels then return deps.labels.name(key) end
        local fn=ruler.label_for or (deps.world or {}).name_of
        local ok,name=pcall(fn,key)
        return ok and type(name)=='string' and name or key
    end
    local function intent(d)
        if d.kind=='rebellion' then return label(d.from)..tr(' petitions to leave the rule of ',' просит освободить его от власти ')..label(d.to) end
        if d.kind=='cool' then return label(d.from)..tr(' seeks to worsen relations with ',' намерен ухудшить отношения с ')..label(d.to) end
        if d.kind=='treaty' then return label(d.from)..tr(' seeks to terminate a treaty with ',' намерен разорвать договор с ')..label(d.to) end
        return label(d.from)..tr(' seeks war with ',' намерен начать войну с ')..label(d.to)
    end
    local function allegations(d)
        local f=d.facts or {};local lines={}
        for _,k in ipairs({'why','stakes'}) do if type(f[k])=='string' and f[k]~='' then lines[#lines+1]=f[k] end end
        if #lines>0 then return tr('Stated allegations/reasons (not independently verified): ','Заявленные причины и претензии (независимо не проверены): ')..table.concat(lines,'; ') end
        return tr('The autonomy system proposed hostility but supplied no concrete grievance. State a claim as your position; do not invent an accomplished betrayal or event as fact.',
            'Автономия предложила враждебное действие без конкретной претензии. Изложи свою позицию, не выдумывай уже совершённое предательство или событие.')
    end
    -- Persisted nomination text is model context, never a player-facing description.
    local function summary(d)
        return intent(d)..'. '..tr('No hostile action has been executed. Mediation until player turn ',
            'Враждебное действие ещё не исполнено. Срок переговоров: ход игрока ')..d.due..'. '..tr(
            'The rulers will state their claims during mediation; allegations are not verified events.',
            'Стороны изложат претензии в переговорах; заявления не считаются подтверждёнными событиями.')
    end
    local function seed(d)
        return summary(d)..' '..tr('I am opening mediation between the parties.', 'Открываю переговоры для урегулирования спора.')
    end
    local function listing(key)
        local lines={}
        for _,d in ipairs(service.pending()) do
            if not key or d.from==key or d.to==key then lines[#lines+1]=tr('Dispute #','Спор №')..d.id..': '..summary(d) end
        end
        return table.concat(lines,'\n')
    end
    local function context(key)
        local lines={}
        for _,d in ipairs(service.pending()) do
            if not key or d.from==key or d.to==key then
                lines[#lines+1]=intent(d)..'. '..tr('No hostile action has been executed. Mediation until player turn ',
                    'Враждебное действие ещё не исполнено. Срок переговоров: ход игрока ')..d.due..'. '..tr('Original nomination (unverified): ','Исходное заявление (не проверено): ')..d.reason..' '..allegations(d)..' '..tr('Dispute #','Спор №')..d.id
                    ..((d.from==player() or d.to==player()) and ': /dispute resolve '..d.id
                        or tr('. Settle and confirm in the named dispute group.','. Урегулирование и подтверждение — в именной группе спора.'))
            end
        end
        if #lines==0 then return '' end
        return '\nINTERNAL BLOC GRIEVANCES:\n'..table.concat(lines,'\n')
            ..'\nDiscuss positions and remedies; do not claim war or secession already happened. Consent to a completed settlement ends the grievance; cancelling a card does not.'
    end
    local old_run,old_apply,old_rebel=parley.run,parley.apply,vassals.rebel
    local handlers=actions.handlers or {}
    local old_war=handlers.declare_war and handlers.declare_war.run
    local concludes={}
    for kind,fn in pairs(actions.CONCLUDE or {}) do
        if type(kind)=='string' and kind:match('^break ') and type(fn)=='function' then concludes[kind]=fn end
    end
    local function allowed(a,b,action)
        return bypass and bypass.from==a and bypass.to==b and (bypass.action==action or bypass.action=='rebel' and action=='war')
    end
    local function execute(d)
        if actions.blocked then return false end
        trace('ISSUE #'..d.id..' '..d.kind..' '..d.from..' -> '..d.to..' turn='..now())
        local fact=d.facts or {};local action=fact.action
        bypass={from=d.from,to=d.to,action=action}
        local ok,result=pcall(function()
            if action=='rebel' and old_rebel then return old_rebel(d.from,d.to,now()) end
            if action=='war' and old_war then return old_war(d.from,d.to) end
            if action=='cool' and old_apply then return old_apply('cool',d.from,d.to) end
            if action=='conclude' and concludes[fact.treaty] then return concludes[fact.treaty](d.from,d.to) end
            return false
        end)
        bypass=nil
        return ok and result~=false
    end
    local function close_resolving_card(room,d)
        local a=room.agreement
        local changed=room.internal_dispute_terminal~=d.status
        room.internal_dispute_terminal=d.status
        if a and a.status=='discussion' then
            if room.internal_dispute_revision==a.revision then a.status='cancelled';changed=true
            elseif a.terms and a.terms.resolves_dispute then a.status='expired';changed=true end
        end
        return changed
    end
    local function publish_outcomes()
        if not service then return end
        for _,d in ipairs(service.list()) do
            if d.status~='pending' and d.status~='executing' and not d.outcome_reported then
                local line
                if d.status=='executed' then
                    line=d.kind=='war' and tr('War declaration verified: ','Объявление войны подтверждено: ')
                        or d.kind=='rebellion' and tr('Departure from vassalage verified: ','Выход из вассалитета подтверждён: ')
                        or tr('Native hostile action accepted: ','Враждебное действие принято игрой: ')
                elseif d.status=='resolved' then line=tr('Dispute settled: ','Спор урегулирован: ')
                elseif d.status=='already_war' then line=tr('War already exists; no new declaration issued: ','Война уже идёт; новое объявление не исполнено: ')
                elseif d.status=='cancelled' then line=tr('Dispute closed after circumstances changed; no action executed: ','Спор закрыт из-за изменения обстоятельств; действие не исполнено: ')
                else line=tr('Hostile action not confirmed; inspect current relations: ','Враждебное действие не подтверждено; проверь текущие отношения: ') end
                line=line..label(d.from)..' / '..label(d.to)..' (#'..d.id..')'
                if d.corrected_outcome then line=tr('Correction after checking actual relations. ','Уточнение по фактическим отношениям. ')..line end
                trace('RESULT #'..d.id..' '..d.status..' '..tostring(d.outcome)..' turn='..now())
                d.outcome_reported=true;save()
                if state.remember then pcall(state.remember,d.from,now(),line,'ruler');pcall(state.remember,d.to,now(),line,'ruler') end
                if ruler.news_add then pcall(ruler.news_add,now(),line,'audience',{d.from,d.to},true) end
                local room=d.room_id and deps.chat and deps.chat.get and deps.chat.get(d.room_id)
                if room then
                    room.messages=room.messages or {};room.messages[#room.messages+1]={key=player(),line=line,turn=now(),system_kind='mediation_result'}
                    close_resolving_card(room,d);save()
                    if deps.changed then pcall(deps.changed,room.id) end
                end
            end
        end
    end
    service=module.new({state=state,player=player,turn=now,protected=protected,relation=relation,
        alive=function(key) return live(key)~=nil end,at_war=at_war,
        eligible=function() return not actions.blocked,'actions_blocked' end,execute=execute,await_result=true,
        hold=function(d)
            local room=d.room_id and deps.chat and deps.chat.get(d.room_id)
            local a=room and room.agreement
            return room and room.internal_dispute_id==d.id and a and a.status=='executing' and a.terms and a.terms.resolves_dispute==true
        end,
        verify=function(d)
            if d.kind=='war' then return at_war(d.from,d.to)==true end
            if d.kind=='rebellion' then return live(d.from)~=nil and not bool(live(d.from),'is_vassal_of',live(d.to)) end
            return true -- cool/treaty expose no authoritative result reader; native function accepted.
        end,
        defer=cm.callback and function(fn) cm:callback(function() fn();publish_outcomes() end,1) end or nil,
        notify=function(d)
            local remedy=d.from==player() or d.to==player()
            remedy=remedy and tr('To settle this personal vassal petition: ','Для урегулирования личного обращения вассала: ')..'/dispute resolve '..d.id
                or tr('Open the dispute group and confirm a settlement. A suzerain decision binds current vassals; independent allies must consent.',
                    'Урегулирование — в группе спора с подтверждением соглашения. Решение сюзерена обязательно для текущих вассалов; независимые союзники должны согласиться.')
            local line=summary(d)..' '..remedy
            if not state.remember or not ruler.news_add then return false end
            state.remember(d.from,now(),line,'ruler');state.remember(d.to,now(),line,'ruler')
            ruler.news_add(now(),line,'audience',{d.from,d.to},true)
            return true
        end,
        discuss=function(d)
            local chat=deps.chat
            if d.from~=player() and d.to~=player() and chat and chat.create and chat.agreements then
                -- A retry after saving the room but before persisting room_id must
                -- reuse that exact grievance, without resetting its terms/consents.
                for _,existing in ipairs(chat.list and chat.list() or {}) do
                    if existing.internal_dispute_id==d.id then
                        if existing.deleted then return false end
                        local seeded=false
                        for _,post in ipairs(existing.messages or {}) do
                            if post.system_kind=='mediation_seed' then seeded=true;break end
                        end
                        -- An interrupted initial save may contain only the linked
                        -- placeholder. Do not claim it opened or reset its terms;
                        -- the dispute service can retain it for manual review.
                        if not existing.internal_dispute_revision or not seeded then return false end
                        return existing.id
                    end
                end
                local room=chat.create(tr('Dispute: ','Спор: ')..label(d.from)..' / '..label(d.to),{d.from,d.to})
                if not room then return false end
                room.internal_dispute_id=d.id;room.internal_dispute_due=d.due
                room.internal_dispute_reason=d.reason
                room.internal_dispute_from=d.from;room.internal_dispute_to=d.to
                local proposed=chat.agreements.propose(room,{dispute=summary(d),negotiation_until=0,payments={},diplomacy={},resolves_dispute=true})
                if not proposed then return false end
                room.internal_dispute_revision=room.agreement and room.agreement.revision
                save()
                if not chat.send(room.id,seed(d),{kind='mediation_seed',prompt=tr('Both rulers: address the player first with notice of your grievance, then state your positions and possible remedies to each other. Your common suzerain or ally is mediating. War and secession have not been declared. This is mediation before any hostile action.',
                    'Оба правителя: сначала обратитесь к игроку с предупреждением о споре, затем изложите друг другу позиции и способы урегулирования. Ваш общий сюзерен или союзник выступает посредником. Война и выход из подчинения ещё не объявлены. Сначала обсудите претензии.')..' '..allegations(d)..' '..tr('Original nomination (unverified): ','Исходное заявление (не проверено): ')..d.reason}) then return false end
                return room.id
            end
            -- Native request_audience clears the field and changes counterpart.
            -- Its model/UI effects must wait for the guarded presentation callback.
            return type(ruler.request_audience)=='function'
        end,
        present=deps.present and function(d)
            local ok,free=pcall(function()
                return cm:is_local_players_turn(true) and not cm:get_campaign_ui_manager():get_open_panel()
            end)
            if not ok or not free then return false end
            local room=d.room_id and deps.chat and deps.chat.get(d.room_id)
            local old_due=room and room.internal_dispute_due
            local a=room and room.agreement
            local old_text=a and a.terms and a.terms.dispute
            if room then
                room.internal_dispute_due=d.due
                room.internal_dispute_reason=d.reason
                if a and a.status=='discussion' and room.internal_dispute_revision==a.revision then
                    a.terms.dispute=summary(d)
                end
            end
            local called,shown=pcall(deps.present,d,function()
                local who=d.from==player() and d.to or d.from
                local previous=audience_dispute;audience_dispute=d
                local ok,result=pcall(ruler.request_audience,now(),who)
                audience_dispute=previous
                return ok and result~=nil and result~=false
            end)
            if not called or shown~=true then
                if room then room.internal_dispute_due=old_due end
                if a and a.terms then a.terms.dispute=old_text end
                return false
            end
            trace('PRESENT #'..d.id..' turn='..now()..' due='..d.due)
            return true
        end or nil})
    if ruler.subject_for then
        local original=ruler.subject_for
        ruler.subject_for=function(key,...)
            for _,d in ipairs(audience_dispute and {audience_dispute} or service.pending()) do
                if d.from==key or d.to==key then
                    local remedy=(d.from==player() or d.to==player()) and ' /dispute resolve '..d.id
                        or tr(' Open the named dispute group to mediate and confirm the settlement.',' Открой именную группу спора для обсуждения и подтверждения решения.')
                    return summary(d)..remedy..' '..tr('Discuss a remedy before any rebellion or war. No hostile action has happened yet.',
                        'Обсуди выход из спора до восстания или войны. Враждебное действие ещё не произошло.'),{kind='internal_dispute',dispute_id=d.id}
                end
            end
            return original(key,...)
        end
    end
    if ruler.identity then
        local original=ruler.identity
        ruler.identity=function(key,...) return original(key,...)..context(key) end
    end
    if ruler.talk_to then
        local original=ruler.talk_to
        ruler.talk_to=function(key,text,...)
            local command=type(text)=='string' and text:match('^%s*(.-)%s*$') or ''
            local resolve=command:match('^/dispute resolve (%d+)$')
            if command~='/disputes' and not resolve then return original(key,text,...) end
            local line,other
            if resolve then
                local found
                for _,d in ipairs(service.pending()) do
                    local subject=d.from==player() and d.to or d.to==player() and d.from or nil
                    if d.id==tonumber(resolve) and subject and relation(subject)=='vassal'
                        and (key==player() or key==subject) then found=d;break end
                end
                if found then
                    service.settle(found.id,'explicit_player_arbitration');found.outcome_reported=true;save()
                    line=tr('Dispute resolved by explicit suzerain decision: #','Спор урегулирован явным решением сюзерена: №')..found.id
                    other=found.from==key and found.to or found.from
                else line=tr('No pending dispute with this ruler has that id.','У этого правителя нет ожидающего спора с таким номером.') end
            else
                line=listing(key==player() and nil or key)
                if line=='' then line=tr('No pending internal bloc grievances.','Нет ожидающих споров внутри блока.') end
            end
            if state.remember then
                state.remember(key,now(),line,'ruler')
                if other and other~=key then state.remember(other,now(),line,'ruler') end
            end
            if ruler.news_add then ruler.news_add(now(),line,'audience',{key,other},true) end
            if ruler.show_conversation then pcall(ruler.show_conversation,key) end
            return true
        end
    end
    if ruler.handle_command then
        local original=ruler.handle_command
        ruler.handle_command=function(command,...)
            if type(command)=='table' and (command.cmd=='disputes' or command.cmd=='dispute') then
                local key=ruler.counterpart or player()
                return ruler.talk_to(key,'/'..command.cmd..(command.text and command.text~='' and ' '..command.text or ''))
            end
            return original(command,...)
        end
    end
    local function guard(a,b,kind,reason,facts)
        if not protected(a,b) then return false end
        if kind=='war' and at_war(a,b)==true then return false end
        local d,created=service.raise(a,b,kind,reason,facts)
        if d and created then trace('RAISED #'..d.id..' '..kind..' '..a..' -> '..b..' turn='..now()..' due='..d.due) end
        return true
    end
    if old_run then parley.run=function(pair,turn,...)
        if type(pair)=='table' and pair.kind=='war' and guard(pair.a,pair.b,'war',
            tr('A proposed hostile meeting requires mediation first.','Намерение начать враждебные переговоры требует предварительного разбора претензий.'),
            {action='war',why=pair.why,stakes=pair.stakes}) then
            if type(pair.after)=='function' then pcall(pair.after) end
            return false,'internal bloc mediation pending'
        end
        return old_run(pair,turn,...)
    end end
    if old_apply then parley.apply=function(outcome,a,b,...)
        if (outcome=='war' or outcome=='cool') and not allowed(a,b,outcome)
            and guard(a,b,outcome,tr('A hostile diplomatic outcome was proposed.','Предложено враждебное дипломатическое действие.'),{action=outcome}) then
            return false,'internal bloc mediation pending'
        end
        return old_apply(outcome,a,b,...)
    end end
    if old_war then handlers.declare_war.run=function(a,b,...)
        if not allowed(a,b,'war') and guard(a,b,'war',tr('The ruler seeks a declaration of war.','Правитель намерен объявить войну.'),{action='war'}) then
            return false,'internal bloc mediation pending'
        end
        return old_war(a,b,...)
    end end
    if old_rebel then vassals.rebel=function(key,me,turn,...)
        if not allowed(key,me,'rebel') and me==player() and relation(key)=='vassal'
            and guard(key,me,'rebellion',tr('The vassal petitions the suzerain before considering rebellion.','Вассал сначала обращается к сюзерену, прежде чем решиться на восстание.'),{action='rebel'}) then
            return false,'internal bloc mediation pending'
        end
        return old_rebel(key,me,turn,...)
    end end
    for kind,original in pairs(concludes) do
        local treaty,fn=kind,original
        actions.CONCLUDE[treaty]=function(a,b,...)
            if not allowed(a,b,'conclude') and guard(a,b,'treaty',tr('The ruler seeks to terminate ','Правитель намерен разорвать ')..treaty,{action='conclude',treaty=treaty}) then
                return false,'internal bloc mediation pending'
            end
            return fn(a,b,...)
        end
    end
    local function settled_cards()
        for _,d in ipairs(service.pending()) do
            if d.room_id and deps.chat and deps.chat.get then
                local room=deps.chat.get(d.room_id)
                local a=room and room.agreement
                if room and room.internal_dispute_id==d.id and a and a.status=='complete' then
                    local t=a.terms or {}
                    local legacy=t.resolves_dispute==nil and a.revision==room.internal_dispute_revision
                        and type(t.dispute)=='string' and t.dispute~='' and not t.settlement
                        and #(t.payments or {})==0 and #(t.diplomacy or {})==0 and #(t.commitments or {})==0
                    if t.resolves_dispute==true or legacy then service.settle(d.id,'completed_mediation_agreement') end
                end
            end
        end
        -- Reconcile old/interrupted publication markers as well: a card cannot
        -- outlive its actual complaint just because the prior news was saved first.
        for _,d in ipairs(service.list()) do
            if d.status~='pending' and d.status~='executing' and d.room_id and deps.chat and deps.chat.get then
                local room=deps.chat.get(d.room_id)
                if room and room.internal_dispute_id==d.id and close_resolving_card(room,d) then
                    save();if deps.changed then pcall(deps.changed,room.id) end
                end
            end
        end
    end
    local function tick()
        settled_cards()
        service.tick();publish_outcomes()
    end
    local original_tick=ruler.tick
    if original_tick then ruler.tick=function(...)
        local result=original_tick(...)
        settled_cards()
        service.observe();publish_outcomes()
        service.present()
        return result
    end end
    if deps.core and deps.core.add_listener then
        deps.core:add_listener('TalkHammerInternalBlocMediation','FactionTurnStart',function(event)
            return event:faction():name()==player()
        end,function() tick() end,true)
        for _,event in ipairs({'FactionLeaderDeclaresWar','PanelClosedCampaign'}) do
            deps.core:add_listener('TalkHammerInternalBlocResult'..event,event,true,function()
                service.observe();publish_outcomes()
            end,true)
        end
    end
    return {tick=tick,context=context,list=service.list,pending=service.pending,settle=service.settle,service=service}
end
return mediation
