local panel = {}
local prefix = "th_group_"
local page_size = 6

function panel.install(deps)
    local ui, ruler, state, chat = deps.ui, deps.ruler, deps.state, deps.chat
    local root, controls, draft, queued
    local stage, room_id, page, title, chosen, filter, notice
    local displayed = {}
    local armed
    local archived_view=false
    local room_drafts={}
    local drawn_archived
    local room_view='chat'
    local drafting=false
    local original_sub,original_find,original_match=string.sub,string.find,string.match
    local deal_controls={'order','approve','confirm','adopt','formalize','discuss','cancel'}

    local function tr(en, ru) return deps.language() == "ru" and ru or en end
    local function message_view(on)
        if ui.set_message_view then ui.set_message_view(on) end
    end
    local function hide_group_badges()
        if not draft then return end
        for _, name in ipairs({'att','reg','mood'}) do
            local badge=ui.badges and ui.badges[name]
            if badge then badge:SetVisible(false) end
        end
    end
    local function plain(text)
        text=state.untag and state.untag(text) or text
        return text and text:gsub(' → ','; '):gsub(' ↔ ',' / ') or ''
    end
    local function deadline_suffix(text)
        local last=#text
        while last>0 do
            local b=string.byte(text,last)
            if b<48 or b>57 then break end
            last=last-1
        end
        if last==#text then return false end
        for _,marker in ipairs({' Escalation deadline: turn ',' Срок до обострения: ход '}) do
            local matches=last>=#marker
            for i=1,#marker do
                if string.byte(text,last-#marker+i)~=string.byte(marker,i) then matches=false;break end
            end
            if matches then return true end
        end
        return false
    end
    local function visible() return root and ui.frame and ui.frame:Visible() end
    local function available()
        return visible() and ui.mode == "talk" and ui.field and ui.speak_btn
            and state.data and not ruler.accept_shown and (not deps.can_open or deps.can_open())
    end
    local function set(id, text)
        local component = controls and controls[id]
        if not component then return end
        if type(text) == "string" then component:SetStateText(text) end
        component:SetVisible(not not text)
    end
    local function tooltip(id,text)
        local component=controls and controls[id]
        if component and component.SetTooltipText then component:SetTooltipText(plain(text),'',true) end
    end
    local function probe(stage)
        if not deps.log or not deps.core or not deps.core.get_ui_root then return end
        local ok,detail=pcall(function()
            local root_name=tostring(deps.core:get_ui_root())
            return 'prefix='..tostring(string.sub(root_name,1,12))
                ..'|sub_same='..tostring(string.sub==original_sub)
                ..'|find_same='..tostring(string.find==original_find)
                ..'|match_same='..tostring(string.match==original_match)
                ..'|heading='..tostring(controls and controls.heading~=nil)
                ..'|choice='..tostring(controls and controls.choice_1~=nil)
        end)
        deps.log('GROUPS|'..stage..'|'..(ok and detail or 'probe failed'))
    end
    local function compose(enabled, caption, interactive)
        ui.field:SetVisible(enabled)
        ui.speak_btn:SetVisible(caption ~= nil)
        if caption then
            ui.speak_btn:SetStateText(caption)
            ui.speak_btn:SetInteractive(interactive~=false)
        end
    end
    local function refresh_opener()
        set("open", (stage and visible() or available()) and tr("Groups", "Группы") or nil)
    end

    local function leave()
        if not draft then return end
        local old = draft
        if old.campaign~=state.data then room_drafts={} end
        stage, room_id, draft, queued = nil, nil, nil, nil
        if ui.mode == "group" then ui.mode = old.mode end
        message_view(true)
        local same_root=ui.panel==old.root
        if same_root then
            for _, saved in ipairs(old.badges or {}) do
                if ui.badges and ui.badges[saved.name]==saved.component then
                    pcall(function() saved.component:SetVisible(saved.visible) end)
                end
            end
        end
        if same_root and ui.field == old.field and ui.speak_btn == old.button then
            local same = old.campaign == state.data and old.counterpart == ruler.counterpart
            ui.compose = same and old.compose or ""
            ui.field:SetStateText(same and old.text or "")
            ui.field:SetVisible(old.field_visible)
            ui.speak_btn:SetStateText(old.caption)
            ui.speak_btn:SetVisible(old.button_visible)
            ui.speak_btn:SetInteractive(old.button_interactive~=false)
        end
        armed=nil
        if same_root then
            set("picker", nil)
            set("members", nil)
            set("manage", nil)
            set("terms", nil)
            for _,id in ipairs(deal_controls) do set(id,nil) end
            refresh_opener()
        end
    end

    local function error_text(code)
        if code=='culture' then code='confederation_culture' elseif code=='war' then code='confederation_war' end
        local confederation={confederation={"Review the confederation parties and direction.","Проверь стороны и направление конфедерации."},
            confederation_mixed={"Confederation must be drafted separately from other campaign operations.","Оформи конфедерацию отдельно от других игровых операций."},
            confederation_culture={"These factions cannot confederate across cultures.","Эти фракции не могут объединиться в конфедерацию из-за разных культур."},
            confederation_war={"End the war between these factions before confederation.","Сначала прекрати войну между сторонами конфедерации."},
            confederation_unavailable={"The game cannot perform or verify this confederation.","Игра не позволяет исполнить или проверить эту конфедерацию."},
            confederation_empty={"The absorbed faction has no holdings to merge.","У поглощаемой фракции нет владений для объединения."}}
        if confederation[code] then return tr(unpack(confederation[code])) end
        local management={archived={"Restore this archived group before writing.","Восстанови группу из архива, чтобы продолжить переписку."},
            deleted={"This group has been deleted.","Эта группа удалена."},
            amendment={"Review the pending amendment first.","Сначала рассмотри предложенную поправку."},
            dispute={"This dispute is still open.","Этот спор ещё не завершён."},
            executing={"Wait for execution to finish.","Дождись завершения исполнения."},
            manual={"Review the uncertain execution result first.","Сначала разбери неопределённый результат исполнения."},
            discussion={"Finish or cancel the current draft first.","Сначала заверши или отмени текущий проект."},
            protection={"An active protection guarantee prevents archiving or deletion.","Действующая гарантия защиты не позволяет архивировать или удалить группу."},
            ceasefire={"A peace pledge prevents archiving or deletion.","Действующее обещание мира не позволяет архивировать или удалить группу."}}
        if management[code] then return tr(unpack(management[code])) end
        local errors={consent={"Every independent participant must agree. Choose Discuss.","Нужно согласие каждой независимой стороны. Нажми «Согласовать»."},
            relation={"A participant is no longer an ally or vassal.","Участник больше не союзник и не вассал."},
            funds={"Insufficient total funds.","Не хватает средств на все платежи."},
            owner={"Settlement owner has changed.","Владелец поселения изменился."},
            busy={"Agreement cannot be executed again.","Повторное исполнение недоступно."},
            revision={"Terms changed. Review them again.","Условия изменились. Проверь новую редакцию."},
            terms={"The draft could not be checked. Clarify its conditions and draft it again.","Проект не удалось проверить. Уточни условия и оформи их заново."},
            settlement={"The proposed settlement or its owner is invalid.","В проекте неверно указано поселение или его владелец."},
            payment={"The proposed payment needs valid parties and an amount.","В проекте неверно указаны стороны платежа или сумма."},
            payments={"The payment list is invalid.","В проекте неверно задан список платежей."},
            condition={"The campaign condition is not fulfilled.","Условие кампании ещё не выполнено."},
            deadline={"The deadline has passed.","Срок исполнения истёк."},
            negotiation={"The negotiation period has not ended.","Срок переговоров ещё не завершён."},
            threshold={"Too few eligible participants agreed to the coalition.","Для коалиции недостаточно согласных участников."},
            diplomacy={"Clarify the diplomatic obligations and participants.","Уточни дипломатические обязательства и участников."},
            unavailable={"The game cannot verify or perform these diplomatic terms.","Игра не позволяет проверить или исполнить эти дипломатические условия."},
            commitments={"A promise in the draft is invalid. Click Draft terms to prepare a corrected draft.","В проекте некорректно указано обещание. Нажми «Оформить», чтобы подготовить исправленный проект."},
            resolves_dispute={"The draft does not correctly identify the linked grievance. Draft its settlement again.","В проекте неверно обозначено урегулирование этого спора. Нажми «Оформить» для нового проекта."},
            dispute_closed={"The linked grievance has already ended. Review new terms without claiming to cancel an action that has happened.",
                "Этот спор уже завершён. Оформи новые условия без отмены уже совершённого действия."}}
        if errors[code] then return tr(unpack(errors[code])) end
        if code == "name" then return tr("Enter a group name.", "Введи название группы.") end
        if code == "members" then return tr("Select at least two rulers.", "Выбери хотя бы двух правителей.") end
        if code == "waiting" then return tr("Waiting for replies to your last message.", "Жду ответы на предыдущее сообщение.") end
        if code == "unavailable" then return tr("No members are available to reply.", "Сейчас ни один участник не может ответить.") end
        if code == "empty" then return tr("Enter a message.", "Введи сообщение.") end
        return tr("Campaign data is unavailable.", "Данные кампании пока недоступны.")
    end

    local function member_name(key, known)
        local record = known and known[key]
        return deps.labels and deps.labels.name(key) or record and record.name or deps.name_of(key)
    end
    local function speaker_name(key, known)
        local name=plain(key==deps.player() and tr('You','Ты') or member_name(key,known))
        if state.colours_on and not state.colours_on() then return name end
        local colour=deps.faction_colours and deps.faction_colours[key]
        if colour then return '[[col:'..colour..']]'..name..'[[/col]]' end
        return state.colour and state.colour(key==deps.player() and 'you' or 'ruler',name) or name
    end
    local function room_title(room,known)
        if room.custom_title and room.custom_title~='' then return room.custom_title end
        if room.internal_dispute_id then
            return tr('Dispute: ','Спор: ')..member_name(room.internal_dispute_from or room.members[1],known)
                ..' / '..member_name(room.internal_dispute_to or room.members[2],known)
        end
        return room.title
    end
    local function needs_draft(room)
        local a=room.agreement
        local t=a and a.terms or {}
        return a and room.internal_dispute_id and a.revision==room.internal_dispute_revision
            and not room.internal_dispute_terminal and not t.settlement and not t.condition
            and #(t.payments or {})==0 and #(t.diplomacy or {})==0 and #(t.commitments or {})==0
    end
    -- Bound readable labels by UTF-8 characters without native Unicode patterns.
    local function bounded(text,limit)
        text=plain(text)
        local bytes,n={},0
        for i=1,#text do
            local b=string.byte(text,i)
            if b<32 or b==127 then b=32 end
            if b<128 or b>191 then
                if n==limit then return table.concat(bytes)..'…' end
                n=n+1
            end
            bytes[#bytes+1]=string.char(b)
        end
        return table.concat(bytes)
    end
    local function status_label(room)
        local code=chat.status and chat.status(room.id) or (chat.pending(room.id) and 'waiting' or 'discussion')
        local names={waiting={'Waiting for replies','Ждём ответов'},needs_confirmation={'Needs confirmation','Нужно подтверждение'},
            discussion={'Discussion','Обсуждение'},condition={'Waiting for condition','Ожидает условия'},
            executing={'Executing','Исполняется'},manual={'Review result','Нужно разбирательство'},
            protection={'Protection active','Действует защита'},truce={'Truce active','Действует перемирие'},
            completed={'Completed','Исполнено'},closed={'Closed','Закрыто'}}
        return names[code] and tr(unpack(names[code])) or tr('Status unavailable','Статус недоступен')
    end
    local function manage_info(room)
        if chat.manage_info then return chat.manage_info(room.id) or {archived=true} end
        return {archived=not not room.archived,pinned=not not room.pinned}
    end
    local function list_rooms(known)
        -- Filter display labels locally so translated game names remain searchable.
        -- The core view owns archive eligibility and activity/pin ordering.
        local rooms=chat.view and chat.view({archived=archived_view,query='',fold=deps.fold,index_of=deps.index_of}) or chat.list()
        local rows={}
        for _,room in ipairs(rooms) do
            -- Also match the player's localized title/identities, which can differ
            -- from the factual keys retained in the journal.
            local haystack=room_title(room,known)
            for _,key in ipairs(room.members) do
                local contact=known[key]
                local faction=deps.labels and deps.labels.faction and deps.labels.faction(key) or contact and contact.faction or ''
                haystack=haystack..' '..member_name(key,known)..' '..faction
            end
            local matches=filter=='' or deps.index_of(deps.fold(haystack),filter)
            if not room.deleted and (not not room.archived)==archived_view and matches then
                local last=room.messages and room.messages[#room.messages]
                local recent=last and last.line or ''
                if last and room.internal_dispute_id and last.key==deps.player() and (last.system_kind=='mediation_seed'
                    or last==room.messages[1] and (deps.index_of(recent,'Оба правителя:')==1 or deps.index_of(recent,'Both rulers:')==1)) then
                    recent=tr('Mediation before hostile action.','Переговоры до враждебного действия.')
                end
                local turn=room.activity_turn or last and last.turn
                local names,short_names={},{}
                for i,key in ipairs(room.members) do
                    names[#names+1]=member_name(key,known)
                    if i<=2 then
                        short_names[#short_names+1]=bounded(deps.labels and deps.labels.short_name
                            and deps.labels.short_name(key) or member_name(key,known),12)
                    end
                end
                local participants=table.concat(short_names,' / ')
                if #room.members>2 then participants=participants..' +'..(#room.members-2) end
                local kind=room.internal_dispute_id and tr('Dispute','Спор') or tr('Group','Группа')
                local when=tr('turn ','ход ')..(turn or '—')
                local tooltip={plain(room_title(room,known)),tr('Participants: ','Участники: ')..table.concat(names,' / '),
                    tr('Type: ','Тип: ')..kind,tr('Last activity: ','Последнее событие: ')..when,
                    tr('Status: ','Состояние: ')..status_label(room)}
                if room.archived then tooltip[#tooltip+1]=tr('In archive','В архиве') end
                if room.pinned then tooltip[#tooltip+1]=tr('Pinned','Закреплено') end
                if recent~='' then tooltip[#tooltip+1]=tr('Last message: ','Последнее сообщение: ')..bounded(recent,400) end
                rows[#rows+1]={key=room.id,label=(room.pinned and '★ ' or '')..participants..' · '..kind..' · '..when,
                    tooltip=table.concat(tooltip,'\n')}
            end
        end
        return rows
    end
    local function dispute_summary(room,known)
        return room_title(room,known)..'. '..tr('Mediation before hostile action. The parties will state their claims.',
            'Переговоры до враждебного действия. Стороны изложат свои претензии.')
    end
    local function region_name(key)
        if deps.labels and deps.labels.region then return deps.labels.region(key) end
        return deps.region_name and deps.region_name(key) or key
    end
    local function faction_name(key,known)
        return deps.labels and deps.labels.faction and deps.labels.faction(key)
            or known[key] and known[key].faction or member_name(key,known)
    end
    local legacy_controls={
        ['Обсудите всю текущую редакцию соглашения. Каждый затронутый правитель: согласие, отказ или поправка.']='consent',
        ['Discuss the entire current agreement revision. Each affected ruler: accept, refuse or propose an amendment.']='consent',
        ['Оформите полные условия из последнего обсуждения в этой группе: конкретные договоры и явно названные обещания правителей. Не добавляйте старые посторонние сделки, суммы или сроки. Отдельно укажите, урегулируют ли условия связанный спор, если он есть. Обмен знаниями и послами — только обещания без автоматических игровых бонусов. Это запрос проекта для проверки, а не согласие или исполнение.']='draft',
        ['Draft the complete terms from the latest discussion in this group, including concrete treaties and explicitly stated ruler promises. Do not add unrelated old deals, amounts or durations. State separately whether these terms resolve the linked dispute, if any. Knowledge exchange and envoys are promises only, without automatic gameplay bonuses. This is a draft for review, not consent or execution.']='draft',
    }
    local function bytes_at(text,offset,expected)
        if offset+#expected-1>#text then return false end
        for i=1,#expected do
            if string.byte(text,offset+i-1)~=string.byte(expected,i) then return false end
        end
        return true
    end
    local function result_post(post)
        if post.system_kind=='agreement_result' or post.system_kind=='mediation_result' then return true end
        if post.system_kind~=nil or post.key~=deps.player() or type(post.line)~='string' then return false end
        -- Earlier engines persisted this exact wrapper without a system marker.
        -- Match its terminal status token and delimiter, never arbitrary dialogue.
        for _,format in ipairs({{'Соглашение группы «','»: '},{'Group agreement: ',': '}}) do
            local prefix,separator=format[1],format[2]
            if bytes_at(post.line,1,prefix) then
                for i=#prefix+2,#post.line do
                    for _,status in ipairs({'complete','manual','rolled_back'}) do
                        local token=separator..status
                        local tail=i+#token
                        if bytes_at(post.line,i,token) and (tail>#post.line or bytes_at(post.line,tail,' | ')) then return true end
                    end
                end
            end
        end
        return false
    end
    local function draft_post(post)
        return post.system_kind=='draft' or post.key==deps.player() and legacy_controls[post.line]=='draft'
    end
    local function control_post(post,room,index)
        if post.system_kind=='draft' or post.system_kind=='consent' or post.system_kind=='mediation_seed' then return true end
        if post.key~=deps.player() then return false end
        if legacy_controls[post.line] then return true end
        return room.internal_dispute_id and index==1 and post.line
            and (deps.index_of(post.line,'Оба правителя:')==1 or deps.index_of(post.line,'Both rulers:')==1)
    end
    local function draw_room()
        local room = chat.get(room_id)
        if not room then return end
        local archived=not not room.archived
        drawn_archived=archived
        if archived then armed=nil end
        local known, lines,dialogue = chat.contacts(), {},{}
        local latest_draft
        for i=#room.messages,1,-1 do
            if draft_post(room.messages[i]) then latest_draft=i;break end
        end
        for i, post in ipairs(room.messages) do
            if post.key and post.line and not control_post(post,room,i) and not result_post(post) then
                if post.system_kind=='draft_reply' then
                    if latest_draft and i>latest_draft then lines[#lines+1]=plain(post.line) end
                else dialogue[#dialogue+1] = speaker_name(post.key, known) .. " — " .. plain(post.line) end
            end
        end
        local pending = chat.pending(room.id)
        if not pending then drafting=false end
        for _,id in ipairs(deal_controls) do
            set(id,nil)
            controls[id]:SetInteractive(true)
            tooltip(id,nil)
        end
        local a=room.agreement
        local placeholder=needs_draft(room)
        local consent_ready=a and not placeholder and not room.amendment
        if consent_ready and chat.agreements and chat.agreements.has_consent then
            consent_ready=chat.agreements.has_consent(room,false)
        else
            for k in pairs(a and a.affected or {}) do
                if k~=deps.player() and a.decisions[k]~='accept' then consent_ready=false end
            end
        end
        if a then
            lines[#lines+1]=tr('AGREEMENT · revision ','СОГЛАШЕНИЕ · редакция ')..a.revision
            local status={discussion=tr('Discussion','Обсуждение'),executing=tr('Waiting for result','Ожидание результата'),
                complete=tr('Completed','Исполнено'),rolled_back=tr('Reverted','Операции отменены'),
                manual=tr('Manual resolution required. Do not repeat.','Требуется разбирательство игрока. Повтор запрещён.'),cancelled=tr('Cancelled','Отменено'),
                waiting_condition=tr('Waiting for the campaign condition','Ожидаем выполнения условия'),expired=tr('Deadline expired','Срок истёк')}
            lines[#lines+1]=status[a.status] or tr('Status unavailable','Статус недоступен')
            local function name(k) return speaker_name(k,known) end
            local function settlement(s)
                return tr('%s gives %s to %s.','Фракция «%s» передаёт поселение «%s» фракции «%s».'):format(
                    name(s.from),region_name(s.region),name(s.to))
            end
            local function payment(p)
                return tr('%s pays %d gold to %s.','Фракция «%s» выплатит %d золота фракции «%s».'):format(name(p.from),p.amount,name(p.to))
            end
            local function terms(t)
                if t.dispute and t.dispute~='' then
                    -- Only the original generated legacy description is source text.
                    -- Amendments and later edits remain reviewable even on this revision.
                    local legacy=false
                    if t==a.terms and room.internal_dispute_id and a.revision==room.internal_dispute_revision then
                        local deadline=deadline_suffix(t.dispute)
                        if deadline then
                            for _,verb in ipairs({' seeks war with ',' petitions to leave the rule of ',
                                ' seeks to worsen relations with ',' seeks to terminate a treaty with ',
                                ' намерен начать войну с ',' просит освободить его от власти ',
                                ' намерен ухудшить отношения с ',' намерен разорвать договор с '}) do
                                if deps.index_of(t.dispute,verb) then legacy=true;break end
                            end
                        end
                    end
                    lines[#lines+1]=legacy and plain(dispute_summary(room,known)) or tr('Dispute: ','Спор: ')..plain(t.dispute)
                end
                if t.negotiation_until and t.negotiation_until>0 then
                    lines[#lines+1]=tr('Negotiations until turn ','Переговоры до хода ')..t.negotiation_until
                end
                local c=t.condition
                if c and c.region~='' then
                    lines[#lines+1]=tr('Condition: %s belongs to %s.','Условие: поселение «%s» принадлежит фракции «%s».'):format(
                        region_name(c.region),name(c.owner))
                        ..(c.by_turn and c.by_turn>0 and tr(' Deadline: turn ',' Срок: ход ')..c.by_turn or '')
                end
                if t.settlement and t.settlement.region~='' then lines[#lines+1]=settlement(t.settlement) end
                for _,p in ipairs(t.payments or {}) do lines[#lines+1]=payment(p) end
                for _,d in ipairs(t.diplomacy or {}) do
                    if d.kind=='trade' then
                        lines[#lines+1]=tr('Trade agreement between %s and %s.','Торговое соглашение между фракциями «%s» и «%s».'):format(name(d.from),name(d.to))
                    elseif d.kind=='non_aggression' then
                        lines[#lines+1]=tr('Non-aggression pact between %s and %s.','Пакт о ненападении между фракциями «%s» и «%s».'):format(name(d.from),name(d.to))
                    elseif d.kind=='peace' then
                        lines[#lines+1]=tr('Peace between %s and %s.','Мир между фракциями «%s» и «%s».'):format(name(d.from),name(d.to))
                        if d.turns and d.turns>0 then
                            lines[#lines+1]=tr('Promise to maintain peace for %d turns; renewed war is still possible.',
                                'Обещание сохранять мир %d ходов; повторная война остаётся возможной.'):format(d.turns)
                        end
                    elseif d.kind=='protection' then
                        lines[#lines+1]=tr('Protection: %s guarantees %s for %d turns. A new attack opens a confirmed response.',
                            'Защита: %s гарантирует безопасность %s на %d ходов. Новое нападение откроет подтверждение ответа.'):format(name(d.from),name(d.to),d.turns)
                    elseif d.kind=='confederation' then
                        lines[#lines+1]=tr('Confederation: %s is absorbed into %s. The recipient takes over the absorbed faction\'s settlements and armies; the absorbed faction loses its independence.',
                            'Конфедерация: фракция «%s» входит в состав фракции «%s». Получатель забирает поселения и армии поглощаемой фракции; она теряет самостоятельность.'):format(plain(faction_name(d.from,known)),plain(faction_name(d.to,known)))
                    elseif d.kind=='coalition' then
                        local names={}; for _,k in ipairs(d.members or {}) do names[#names+1]=name(k) end
                        lines[#lines+1]=tr('Coalition against %s: %s. Minimum: %d. Confirmation declares war for participating factions.',
                            'Коалиция против %s: %s. Минимум: %d. Подтверждение объявит войну от участвующих фракций.'):format(
                                name(d.target),table.concat(names,', '),d.minimum)
                    end
                end
                for _,p in ipairs(t.commitments or {}) do
                    lines[#lines+1]=tr('Promise, %s to %s: %s. No automatic gameplay bonuses.',
                        'Обещание, «%s» — «%s»: %s. Без автоматических игровых бонусов.'):format(name(p.from),name(p.to),plain(p.text))
                end
                if t.resolves_dispute then
                    if room.internal_dispute_terminal and room.internal_dispute_terminal~='resolved' then
                        lines[#lines+1]=tr('The linked grievance has ended; these terms cannot retroactively cancel its action.',
                            'Связанный спор уже завершён; эти условия не могут отменить его действие задним числом.')
                    else
                        lines[#lines+1]=tr('After full verified execution, the linked grievance is settled and its postponed hostility is cancelled.',
                            'После полного подтверждённого исполнения спор будет урегулирован, отложенное враждебное действие отменено.')
                    end
                end
            end
            terms(a.terms)
            if a.condition_fulfilled then lines[#lines+1]=tr('Condition fulfilled. Review and confirm execution.','Условие выполнено. Проверь и подтверди исполнение.') end
            if a.protection_response then lines[#lines+1]=tr('Protection guarantee triggered. Confirm the response.','Наступило обязательство защиты. Подтверди ответ.') end
            local decisions={accept=tr('agreed','согласие'),refuse=tr('refused','отказ'),amend=tr('amendment','поправка')}
            for k in pairs(a.affected) do
                local mode=a.journal and a.journal.decisions and a.journal.decisions[k]
                lines[#lines+1]='● '..name(k)..': '..(mode=='ordered' and tr('suzerain order','приказ сюзерена')
                    or k==deps.player() and tr('final confirmation','итоговое подтверждение') or decisions[a.decisions[k]] or tr('no consent','нет согласия'))
            end
            if armed and (armed.a~=a or armed.revision~=a.revision or a.status~='discussion') then armed=nil end
            if armed then
                lines[#lines+1]=armed.force and tr('The order has not been issued yet. Review these obligations, then choose Confirm:',
                    'Приказ ещё не исполнен. Проверь перечисленные обязательства, затем нажми «Исполнить»:')
                    or tr('Confirm the complete package.','Подтверди весь пакет условий.')
                if armed.force then
                    for k in pairs(a.affected) do
                        if known[k] and known[k].relation=='vassal' and a.decisions[k]~='accept' then
                            lines[#lines+1]=tr('Will be ordered: ','Приказом будет навязано: ')..name(k)
                        end
                    end
                end
                set('confirm',tr('Execute','Исполнить'))
            elseif chat.agreements and a.status=='discussion' then
                set('approve',consent_ready and tr('Accept','Принять'))
                set('discuss',not placeholder and not room.amendment and chat.discuss and tr('Discuss','Согласовать'))
                set('order',tr('Suzerain decision','Решение сюзерена'))
                set('adopt',room.amendment and not drafting and not room.agreement_error and tr('Amendment','Поправка'))
                set('formalize',(not room.amendment or drafting or room.agreement_error) and chat.formalize and tr('Draft terms','Оформить'))
            end
            if a.status=='discussion' or a.status=='waiting_condition' then
                set('cancel',armed and tr('Back','Назад') or tr('Cancel','Отменить'))
            end
            if room.amendment then
                lines[#lines+1]=tr('Proposed amendment (adopt to start a new revision):','Предложенная поправка (прими для новой редакции):')
                terms(room.amendment)
            end
            if a.journal then
                for k,n in pairs(a.journal.actual or {}) do lines[#lines+1]=name(k)..tr(' treasury: was %d, now %d.',' казна: было %d, стало %d.'):format(a.journal.before[k],n) end
                if a.journal.reason=='confederation_unverified' then
                    lines[#lines+1]=tr('The game has not verified the confederation. Inspect the campaign; do not repeat the operation.',
                        'Игра не подтвердила конфедерацию. Проверь кампанию; повторять операцию нельзя.')
                end
            end
        end
        if not armed and not room.amendment and chat.formalize
            and (not a or a.status=='complete' or a.status=='cancelled' or a.status=='expired' or a.status=='rolled_back') then
            set('formalize',tr('Draft terms','Оформить'))
        end
        for _,p in ipairs(room.protections or {}) do
            if p.status=='active' then
                lines[#lines+1]=tr('Active protection guarantee: ','Действующая гарантия защиты: ')..speaker_name(p.from,known)
                    ..tr(' protects ',' защищает ')..speaker_name(p.to,known)
                    ..(p.until_turn and tr(' until turn ',' до хода ')..p.until_turn or '')
            end
        end
        for _,t in ipairs(room.truces or {}) do
            if t.status=='active' or t.status=='breached' then
                lines[#lines+1]=(t.status=='breached' and tr('Peace pledge breached: ','Обещание мира нарушено: ')
                    or tr('Peace pledge: ','Обещание мира: '))..speaker_name(t.from,known)..' / '..speaker_name(t.to,known)
                    ..tr(' until turn ',' до хода ')..t.until_turn
            end
        end
        if room.agreement_error then lines[#lines+1]=error_text(room.agreement_error) end
        if pending then lines[#lines+1] = error_text("waiting") end
        if notice then lines[#lines+1] = notice end
        local next_step
        if archived then next_step=tr('Archived journal. Open Manage to restore it.','Группа в архиве. Открой «Управление», чтобы восстановить её.')
        elseif pending then next_step=tr('Waiting for ruler replies.','Ждём ответов правителей.')
        elseif notice then next_step=notice
        elseif armed then next_step=armed.force and tr('Order prepared. Choose Execute to issue it.','Приказ подготовлен. Нажми «Исполнить».')
            or tr('Terms reviewed. Choose Execute to perform them.','Условия проверены. Нажми «Исполнить» для исполнения.')
        elseif room.agreement_error then next_step=tr('Draft the corrected terms.','Оформи исправленные условия.')
        elseif room.amendment then next_step=tr('Review and adopt the amendment.','Проверь и прими поправку.')
        elseif not a or placeholder or a.status=='cancelled' or a.status=='expired' or a.status=='rolled_back' then
            next_step=tr('Draft the discussed terms.','Нажми «Оформить» для проекта договора.')
        elseif a.status=='discussion' and consent_ready then next_step=tr('Accept the agreed package.','Нажми «Принять», затем подтверди исполнение.')
        elseif a.status=='discussion' then next_step=tr('Request consent to these exact terms.','Нажми «Согласовать» и дождись согласий.')
        elseif a.status=='executing' then next_step=tr('The game is verifying execution.','Игра проверяет исполнение договора.')
        elseif a.status=='complete' then next_step=tr('Agreement completed.','Соглашение исполнено.')
        else next_step=tr('Inspect the actual outcome before continuing.','Проверь фактический результат исполнения.') end
        if drafting and pending then
            lines[#lines+1]=tr('Preparing a new draft from the discussion. No obligations have been accepted.',
                'Готовим новый проект из обсуждения. Обязательства ещё не приняты.')
            next_step=tr('Preparing the draft.','Оформляем проект.')
        elseif #lines==0 then
            lines[#lines+1]=tr('No terms drafted. Discuss the outcome, then choose Draft terms.',
                'Проект ещё не оформлен. Обсуди результат, затем нажми «Оформить».')
        end
        if room_view=='chat' and not archived and not pending and not notice then
            next_step=tr('Discuss here. Review the agreement in Terms.','Обсуждай здесь. Проект и согласование — в «Условиях».')
        end
        if room_view=='chat' and room.internal_dispute_id and not room.internal_dispute_terminal then
            next_step=next_step..tr(' Mediation until turn ',' Срок спора: ход ')..tostring(room.internal_dispute_due)
        end
        local header=room_view=='terms' and room.internal_dispute_id and not room.internal_dispute_terminal and
            tr('Audience before hostile action. Mediation until player turn ',
                'Обращение перед враждебным действием. Срок для решения: ход игрока ')..tostring(room.internal_dispute_due)..'\n'
                ..tr('Discuss a remedy or confirm a settlement below. Closing this window does not settle the dispute.',
                    'Обсуди выход или подтверди соглашение ниже. Закрытие окна не урегулирует спор.') or ''
        ui.show_history(header,room_view=='chat' and dialogue or lines,plain(room_title(room,known)),
            'group:'..room.id..':'..room_view)
        if ui.set_sub then ui.set_sub(next_step) end
        tooltip('order',tr('Prepare the current terms as a suzerain order. Vassals can be ordered; independent allies must consent. Execution requires a separate Execute click.',
            'Подготовить текущие условия как приказ сюзерена. Приказ заменяет согласие твоих вассалов; независимые союзники должны согласиться сами. Для исполнения нужно отдельно нажать «Исполнить».'))
        tooltip('confirm',armed and (armed.force and tr('Issue the reviewed order to your current vassals and execute the agreed obligations. This changes the campaign.',
            'Издать проверенный приказ текущим вассалам и исполнить согласованные обязательства. Это действие меняет кампанию.')
            or tr('Execute the reviewed agreement. This changes the campaign.','Исполнить проверенное соглашение. Это действие меняет кампанию.')) or '')
        tooltip('cancel',armed and tr('Return to the terms without issuing an order or cancelling the draft.',
            'Вернуться к условиям, сохранив проект. Приказ не будет исполнен.')
            or tr('Cancel the current draft. This does not settle the linked dispute.','Отменить текущий проект. Сам спор этим не урегулируется.'))
        if ui.set_ledger then
            local names = {tr("Members", "Участники")}
            for i = 1, math.min(5, #room.members) do names[#names+1] = speaker_name(room.members[i], known) end
            if #room.members > 5 then names[#names+1] = tr("And %d more", "И ещё %d"):format(#room.members-5) end
            ui.set_ledger(table.concat(names, "\n"))
        end
        hide_group_badges()
        set("picker", nil)
        set("members", tr("Members", "Участники"))
        set("manage",chat.manage_info and tr("Manage", "Управление"))
        set('terms',room_view=='chat' and tr('Terms','Условия') or tr('Dialogue','Диалог'))
        if room_view=='chat' then
            for _,id in ipairs(deal_controls) do set(id,nil) end
            local can_draft=not a or a.status=='discussion' or a.status=='complete'
                or a.status=='cancelled' or a.status=='expired' or a.status=='rolled_back'
            set('formalize',can_draft and chat.formalize and tr('Draft terms','Оформить'))
        end
        if pending then
            for _,id in ipairs(deal_controls) do
                controls[id]:SetInteractive(false)
                tooltip(id,tr('Waiting for the current response. The draft is preserved.',
                    'Дожидаемся текущего ответа. Проект сохранён.'))
            end
        end
        if archived then for _,id in ipairs(deal_controls) do set(id,nil) end end
        compose(not archived,not archived and tr("Send", "Отправить") or nil,not pending)
    end

    local function draw()
        if stage == "room" then draw_room(); return end
        message_view(false)
        ui.show('',tr('Groups','Группы'))
        if ui.clear_ledger then ui.clear_ledger() end
        if ui.set_sub then ui.set_sub(tr('Choose a group or create one.','Выбери группу или создай новую.')) end
        armed=nil
        for _,id in ipairs(deal_controls) do set(id,nil) end
        local rows, heading = {}, ""
        if stage == "list" then
            probe('before_names')
            heading = archived_view and tr("Archived groups · search below", "Архив групп · поиск внизу")
                or tr("Active groups · search below", "Активные группы · поиск внизу")
            local known=chat.contacts()
            rows=list_rooms(known)
            probe('after_names')
            if #rows == 0 then heading = heading .. "\n" .. (filter~='' and tr("No matching groups.","Групп не найдено.")
                or archived_view and tr("The archive is empty.","Архив пуст.") or tr("Create your first group.", "Создай первую группу.")) end
        elseif stage == "name" then
            heading = tr("Enter a name for the new group below.", "Введи название новой группы в поле внизу.")
        elseif stage == "select" then
            local count = 0
            for key, contact in pairs(chat.contacts()) do
                if chosen[key] then count = count + 1 end
                local name=deps.labels and deps.labels.name(key) or contact.name
                local faction=deps.labels and deps.labels.faction(key) or contact.faction
                local label = name .. (name ~= faction and " · " .. faction or "")
                if filter == "" or deps.index_of(deps.fold(label), filter) then
                    rows[#rows+1] = {key=key, label=(chosen[key] and "✓ " or "") .. label, sort=label}
                end
            end
            table.sort(rows, function(a, b) return a.sort == b.sort and a.key < b.key or a.sort < b.sort end)
            heading = tr("Choose rulers. Selected: %d", "Выбери правителей. Выбрано: %d"):format(count)
            if #rows == 0 then heading = heading .. "\n" .. tr("No matching rulers.", "Никого не найдено.") end
        elseif stage=='manage' or stage=='delete' or stage=='rename' then
            local room=chat.get(room_id)
            if not room then return end
            local info=manage_info(room)
            heading=tr('Manage: ','Управление: ')..bounded(room_title(room,chat.contacts()),60)
            if stage=='rename' then
                heading=tr('Enter a new group name below.','Введи новое название группы внизу.')
            elseif stage=='delete' then
                heading=tr('Permanently delete "%s"?\nIts journal will disappear from the list.',
                    'Удалить группу «%s» навсегда?\nЕё журнал исчезнет из списка.'):format(bounded(room_title(room,chat.contacts()),40))
                if info.can_delete then rows[#rows+1]={op='delete_confirm',label=tr('Confirm deletion','Подтвердить удаление')} end
                rows[#rows+1]={op='delete_cancel',label=tr('Keep group','Сохранить группу')}
                if not info.can_delete then heading=heading..'\n'..error_text(info.delete_reason) end
            else
                if chat.rename then rows[#rows+1]={op='rename',label=tr('Rename','Переименовать')} end
                if chat.pin then rows[#rows+1]={op='pin',label=info.pinned and tr('Unpin','Открепить') or tr('Pin','Закрепить')} end
                if info.archived and info.can_restore and chat.restore then rows[#rows+1]={op='restore',label=tr('Restore','Восстановить')}
                elseif not info.archived and info.can_archive and chat.archive then rows[#rows+1]={op='archive',label=tr('Archive','В архив')} end
                if info.can_delete and chat.delete then rows[#rows+1]={op='delete',label=tr('Delete','Удалить')} end
                if not info.archived and not info.can_archive then heading=heading..'\n'..error_text(info.archive_reason) end
                if info.archived and not info.can_delete and info.delete_reason then heading=heading..'\n'..error_text(info.delete_reason) end
            end
        elseif stage == "roster" then
            local room, known = chat.get(room_id), chat.contacts()
            if not room then return end
            heading = tr("Members of %s", "Участники группы «%s»"):format(plain(room_title(room,known)))
            for _, key in ipairs(room.members) do
                local label = member_name(key, known)
                if not known[key] then label = label .. tr(" (unavailable)", " (недоступен)") end
                rows[#rows+1] = {label=label}
            end
        end
        local pages = math.max(1, math.ceil(#rows/page_size))
        page = math.min(pages, math.max(page, 1))
        displayed = {}
        for i = 1, page_size do
            local item = rows[(page-1)*page_size+i]
            displayed[i] = item
            set("choice_" .. i, item and plain(item.label))
            local control=controls["choice_" .. i]
            if control.SetTooltipText then control:SetTooltipText(item and item.tooltip or '','',true) end
            if item then controls["choice_" .. i]:SetInteractive(stage ~= "roster") end
        end
        if pages > 1 then heading = heading .. "  ·  " .. page .. "/" .. pages end
        if notice then heading = heading .. "\n" .. notice end
        set("heading", heading)
        set("previous", page > 1 and tr("Previous", "Назад по списку"))
        set("next", page < pages and tr("Next", "Далее по списку"))
        set("back", tr("Back", "Назад"))
        set("quick", stage == "select" and tr("All allies and vassals", "Все союзники и вассалы")
            or stage=='list' and (archived_view and tr('Active groups','Активные группы') or tr('Archive','Архив')))
        set("action", stage == "list" and tr("New group", "Новая группа")
            or stage == "select" and tr("Create", "Создать") or nil)
        set("members", nil)
        set("manage", nil)
        set("terms", nil)
        set("picker", true)
        compose(stage == "name" or stage == "select" or stage=='list' or stage=='rename',
            stage == "name" and tr("Continue", "Далее") or stage=='rename' and tr('Save name','Сохранить имя') or nil)
        hide_group_badges()
        if stage=='list' then probe('after_render') end
    end

    local function enter(next_stage)
        if stage=='room' then room_drafts[room_id]={text=ui.field:GetStateText(),compose=ui.compose} end
        if next_stage=='room' and (not stage or stage=='list' or stage=='select') then room_view='chat';drafting=false end
        stage, page, filter, notice = next_stage, 1, "", nil
        message_view(next_stage=='room')
        if next_stage=='room' and ui.scroll_to_latest then ui.scroll_to_latest() end
        ui.compose = ""
        ui.field:SetStateText("")
        if next_stage=='room' and room_drafts[room_id] then
            ui.compose=room_drafts[room_id].compose
            ui.field:SetStateText(room_drafts[room_id].text)
        elseif next_stage=='rename' then
            local room=chat.get(room_id)
            if room then ui.field:SetStateText(room_title(room,chat.contacts())) end
        end
        draw()
    end

    local function click(id)
        if id == "open" then
            if stage then enter("list"); return end
            if not available() then return end
            draft = {root=ui.panel, mode=ui.mode, campaign=state.data, counterpart=ruler.counterpart, field=ui.field, button=ui.speak_btn,
                text=ui.field:GetStateText(), compose=ui.compose, caption=ui.speak_btn:GetStateText(),
                field_visible=ui.field:Visible(), button_visible=ui.speak_btn:Visible()}
            local readable,interactive=pcall(function() return ui.speak_btn:Interactive() end)
            if readable and type(interactive)=='boolean' then draft.button_interactive=interactive end
            draft.badges={}
            for _, name in ipairs({'att','reg','mood'}) do
                local badge=ui.badges and ui.badges[name]
                if badge then draft.badges[#draft.badges+1]={name=name,component=badge,visible=badge:Visible()} end
            end
            ui.mode = "group"
            ui.show("", tr("Groups", "Группы"))
            enter("list")
        elseif not stage then return
        elseif id=='terms' and stage=='room' then
            room_view=room_view=='chat' and 'terms' or 'chat'
            armed,notice=nil,nil
            if ui.scroll_to_latest then ui.scroll_to_latest() end
            draw_room()
        elseif stage=='room' and (id=='order' or id=='approve' or id=='confirm' or id=='cancel' or id=='adopt' or id=='formalize' or id=='discuss') then
            local room=chat.get(room_id)
            if not room or room.deleted or room.archived or not chat.agreements then return end
            if room_view~='terms' and id~='formalize' then return end
            if chat.pending(room_id) then notice=error_text('waiting');draw_room();return end
            local ok,why
            if id=='order' or id=='approve' then
                armed=nil
                ok,why=chat.agreements.prepare(room,id=='order')
                if ok then armed={a=room.agreement,revision=room.agreement.revision,force=id=='order'} end
            elseif id=='confirm' then
                if armed and armed.a==room.agreement and armed.revision==room.agreement.revision then
                    ok,why=chat.agreements.execute(room,armed.revision,armed.force)
                else why='revision' end
                armed=nil
            elseif id=='cancel' then
                if armed then
                    armed=nil
                    notice=tr('Preparation cancelled. The draft is preserved.','Подготовка отменена. Проект сохранён.')
                    if deps.log then deps.log('GROUP_ACTION|room='..room.id..'|action=back|result=returned|reason=none|revision='..tostring(room.agreement and room.agreement.revision or 0)) end
                    draw_room()
                    return
                end
                ok,why=chat.agreements.cancel(room)
            elseif id=='adopt' then ok,why=chat.adopt(room_id); armed=nil end
            if id=='formalize' then
                armed=nil
                room_view='terms';drafting=true
                if ui.scroll_to_latest then ui.scroll_to_latest() end
                if chat.formalize then ok,why=chat.formalize(room_id) else why='unavailable' end
                if not ok then drafting=false end
            end
            if id=='discuss' then
                armed=nil
                if chat.discuss then ok,why=chat.discuss(room_id) else why='unavailable' end
            end
            notice=not ok and error_text(why or 'terms') or nil
            if not ok and why=='consent' then
                if room.amendment then
                    notice=tr('Independent participants must agree. First choose Amendment.',
                        'Нужно согласие независимых сторон. Сначала нажми «Поправка».')
                elseif needs_draft(room) then
                    notice=tr('Independent participants must agree. First choose Draft terms.',
                        'Нужно согласие независимых сторон. Сначала нажми «Оформить».')
                end
            end
            if not ok and why=='negotiation' and room.agreement and room.agreement.terms.negotiation_until then
                notice=notice..tr(' Until turn ',' До хода ')..room.agreement.terms.negotiation_until..'.'
            end
            if deps.log then
                local result=ok and ((id=='order' or id=='approve') and 'ready' or 'accepted') or 'rejected'
                deps.log('GROUP_ACTION|room='..room.id..'|action='..id..'|result='..result..'|reason='..tostring(why or (ok and 'none' or 'terms'))
                    ..'|revision='..tostring(room.agreement and room.agreement.revision or 0)
                    ..'|status='..tostring(room.agreement and room.agreement.status or 'none'))
            end
            draw_room()
        elseif id == "members" and stage == "room" then enter("roster")
        elseif id=='manage' and stage=='room' and chat.manage_info then enter('manage')
        elseif id == "back" then
            if stage == "list" then
                local counterpart = ruler.counterpart
                leave()
                if counterpart then ruler.show_conversation(counterpart) else ui.hide() end
            elseif stage == "roster" or stage=='manage' or stage=='rename' then enter("room")
            elseif stage=='delete' then enter('manage')
            else enter("list") end
        elseif id == "previous" or id == "next" then
            page = page + (id == "next" and 1 or -1)
            draw()
        elseif id == "quick" and stage == "select" then
            for key, contact in pairs(chat.contacts()) do if contact.allied then chosen[key] = true end end
            notice = nil
            draw()
        elseif id=='quick' and stage=='list' then
            archived_view=not archived_view;enter('list')
        elseif id == "action" and stage == "list" then enter("name")
        elseif id == "action" and stage == "select" then
            local keys = {}
            for key in pairs(chosen) do keys[#keys+1] = key end
            table.sort(keys)
            local room, why = chat.create(title, keys)
            if room then room_id = room.id; enter("room")
            else notice = error_text(why); draw() end
        else
            local index = tonumber(id:match("^choice_(%d+)$"))
            local item = index and displayed[index]
            if item and stage == "list" then
                local room=chat.get(item.key)
                if room and not room.deleted then room_id = item.key; enter("room") else draw() end
            elseif item and (stage=='manage' or stage=='delete') then
                local room=chat.get(room_id)
                if not room or room.deleted then enter('list');return end
                local info=manage_info(room)
                if item.op=='rename' then enter('rename')
                elseif item.op=='delete' then enter('delete')
                elseif item.op=='delete_cancel' then enter('manage')
                else
                    local op=item.op=='delete_confirm' and 'delete' or item.op
                    local allowed=op=='pin' or op=='archive' and info.can_archive or op=='restore' and info.can_restore
                        or op=='delete' and stage=='delete' and info.can_delete
                    local ok,why
                    if allowed and chat[op] then ok,why=chat[op](room_id,op=='pin' and not info.pinned or nil)
                    else why=op=='delete' and info.delete_reason or info.archive_reason end
                    if ok then
                        if op=='delete' then room_drafts[room_id]=nil;enter('list') else enter('room') end
                    else notice=error_text(why or 'unavailable');draw() end
                end
            elseif item and stage == "select" then
                chosen[item.key], notice = not chosen[item.key] or nil, nil
                draw()
            end
        end
    end

    local function guard(fn)
        local ok, error = pcall(fn)
        if not ok then
            pcall(leave)
            if deps.log then deps.log("EXPANSION|group panel: " .. tostring(error)) end
        end
    end
    local init, tick, hide, show_conversation = ui.init, ruler.tick, ui.hide, ruler.show_conversation
    ui.init = function(...)
        local result = init(...)
        if result and ui.panel and ui.panel ~= root then
            leave()
            root, controls = ui.panel, {}
            for _, id in ipairs({"open", "members", "manage", "terms", "picker", "heading", "previous", "next", "back", "quick", "action",'order','approve','confirm','adopt','formalize','discuss','cancel'}) do
                controls[id] = ui.deep_find(root, prefix .. id)
            end
            for i = 1, page_size do controls["choice_" .. i] = ui.deep_find(root, prefix .. "choice_" .. i) end
            set("picker", nil)
            set("members", nil)
            set("manage", nil)
            set("terms", nil)
        end
        return result
    end
    ui.hide = function(...) leave(); return hide(...) end
    ruler.show_conversation = function(...) leave(); return show_conversation(...) end
    ruler.tick = function(...)
        local result = tick(...)
        guard(function()
            chat.list() -- Reconcile all loaded journals even when no group is open.
            if draft and (draft.campaign ~= state.data or ui.mode ~= "group" or not visible()) then leave() end
            if stage=='room' then
                local room=chat.get(room_id)
                if not room or room.deleted then enter('list')
                elseif (not not room.archived)~=drawn_archived then draw_room() end
            end
            local action = queued
            queued = nil
            if action and action.root == root and action.stage == stage and action.room_id==room_id and action.room_view==room_view
                and (not action.choice or displayed[action.choice]==action.item) then
                local room=action.id=='cancel' and chat.get(room_id)
                -- A queued Back must never become Cancel after an asynchronous
                -- redraw replaces the reviewed preparation or agreement.
                if action.id~='cancel' or (action.cancel_arm==armed and room
                    and action.cancel_agreement==room.agreement
                    and action.cancel_revision==(room.agreement and room.agreement.revision)) then click(action.id) end
            end
            if stage == "select" or stage=='list' then
                local text = deps.fold(ui.field_text())
                if text ~= filter then filter, page = text, 1; draw() end
            end
            refresh_opener()
            hide_group_badges()
        end)
        return result
    end
    deps.core:add_listener("TalkHammerGroupChat", "ComponentLClickUp", function(context)
        return type(context.string) == "string" and context.string:sub(1, #prefix) == prefix
    end, function(context)
        local id=context.string:sub(#prefix+1)
        local choice=tonumber(id:match('^choice_(%d+)$'))
        local room=id=='cancel' and stage=='room' and chat.get(room_id)
        queued = {id=id, stage=stage, root=root,room_id=room_id,room_view=room_view,choice=choice,item=choice and displayed[choice],
            cancel_arm=room and armed,cancel_agreement=room and room.agreement,
            cancel_revision=room and room.agreement and room.agreement.revision}
    end, true)

    return {
        present=function(id)
            local room=chat.get(id)
            if not room or room.deleted then return false end
            if stage then
                if stage~='room' or room_id~=id or not visible() or ui.mode~='group' then return false end
                draw_room();return true
            end
            if ruler.accept_shown or (deps.can_open and not deps.can_open()) then return false end
            if not ui.init() or not root or not ui.field or not ui.speak_btn or ui.mode~='talk' then return false end
            if visible() and ((ui.field:GetStateText() or ''):match('%S') or (ui.compose or ''):match('%S')) then return false end
            ui.show('',tr('Audience','Обращение к сюзерену'))
            click('open')
            if not stage then return false end
            room_id=id;enter('room')
            return visible() and ui.mode=='group' or false
        end,
        changed=function(id)
            if stage == "room" and (id==nil or room_id == id) and visible() and ui.mode == "group" then
                notice=nil
                guard(draw_room)
            end
            if (stage=='list' or (stage=='manage' or stage=='delete') and (id==nil or room_id==id))
                and visible() and ui.mode=='group' then guard(draw) end
        end,
        consume_speak=function()
            if not stage or ui.mode ~= "group" then return false end
            guard(function()
                if stage == "name" then
                    local text = ui.compose_take():match("^%s*(.-)%s*$")
                    if text == "" then notice = error_text("name"); draw()
                    else title, chosen = text, {}; enter("select") end
                elseif stage=='rename' then
                    local text=ui.compose_take():match('^%s*(.-)%s*$')
                    local ok,why=chat.rename(room_id,text)
                    if ok then enter('room') else notice=error_text(why);ui.field:SetStateText(text);draw() end
                elseif stage == "room" then
                    local room=chat.get(room_id)
                    if not room or room.deleted or room.archived then return end
                    if chat.pending(room_id) then notice=error_text('waiting');draw_room();return end
                    armed=nil
                    room_view='chat'
                    local text = ui.compose_take()
                    local sent, why = chat.send(room_id, text)
                    notice = not sent and error_text(why) or nil
                    if not sent then ui.field:SetStateText(text) end
                    draw_room()
                end
            end)
            return true
        end,
    }
end

return panel
