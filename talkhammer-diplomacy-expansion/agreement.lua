local agreements = {}

function agreements.new(deps)
    local api = {}
    local function save() deps.save() end
    local function members(room)
        local out = {[deps.player()]=true}
        for _, key in ipairs(room.members) do out[key]=true end
        return out
    end
    function api.validate(room, terms)
        if type(terms)~='table' or type(terms.payments)~='table' then return nil,'terms' end
        local allowed, affected, payments = members(room), {}, {}
        local function party(k)
            if type(k)~='string' or not allowed[k] then return false end
            local relation=deps.relation(k)
            return relation=='player' or relation=='vassal' or relation=='ally'
        end
        local settlement
        if terms.settlement and type(terms.settlement)~='table' then return nil,'settlement' end
        if terms.settlement and terms.settlement.region~='' then
            local s=terms.settlement
            if type(s.region)~='string' or not party(s.from) or not party(s.to) or s.from==s.to
                or deps.owner(s.region)~=s.from then return nil,'settlement' end
            settlement={region=s.region,from=s.from,to=s.to}
            affected[s.from],affected[s.to]=true,true
        end
        if #terms.payments>32 then return nil,'payments' end
        for _,p in ipairs(terms.payments) do
            if type(p)~='table' or not party(p.from) or not party(p.to) or p.from==p.to
                or type(p.amount)~='number' or p.amount~=p.amount or p.amount<=0 or p.amount>100000
                or p.amount~=math.floor(p.amount) then return nil,'payment' end
            payments[#payments+1]={from=p.from,to=p.to,amount=p.amount}
            affected[p.from],affected[p.to]=true,true
        end
        if not settlement and #payments==0 then return nil,'empty' end
        return {settlement=settlement,payments=payments},affected
    end
    function api.propose(room, terms)
        if room.agreement and (room.agreement.status=='executing' or room.agreement.status=='manual') then return nil,'busy' end
        local normalized,affected=api.validate(room,terms)
        if not normalized then return nil,affected end
        local previous=room.agreement
        room.agreement_archive=room.agreement_archive or {}
        if previous then room.agreement_archive[#room.agreement_archive+1]=previous end
        room.agreement={revision=(previous and previous.revision or 0)+1,status='discussion',
            terms=normalized,affected=affected,decisions={}}
        save(); return true
    end
    function api.respond(room, revision, replies)
        local a=room.agreement
        if not a or a.revision~=revision or a.status~='discussion' then return end
        local seen={}
        for _,r in ipairs(replies or {}) do
            if not seen[r.key] and a.affected[r.key] and r.key~=deps.player() then
                seen[r.key]=true
                if r.decision=='accept' or r.decision=='refuse' or r.decision=='amend' then
                    a.decisions[r.key]=r.decision
                end
            end
        end
        save()
    end
    function api.prepare(room, force)
        local a=room.agreement
        if not a or a.status~='discussion' then return nil,'busy' end
        local outgoing={}
        for k in pairs(a.affected) do
            local relation=deps.relation(k)
            if relation~='player' and relation~='vassal' and relation~='ally' then return nil,'relation' end
            if k~=deps.player() and a.decisions[k]~='accept' and not(force and relation=='vassal') then return nil,'consent' end
        end
        local s=a.terms.settlement
        if s and deps.owner(s.region)~=s.from then return nil,'owner' end
        for _,p in ipairs(a.terms.payments) do outgoing[p.from]=(outgoing[p.from] or 0)+p.amount end
        for k,n in pairs(outgoing) do if not deps.balance(k) or deps.balance(k)<n then return nil,'funds' end end
        return true
    end
    local function balances_equal(snapshot)
        for k,n in pairs(snapshot) do if deps.balance(k)~=n then return false end end
        return true
    end
    local function finish(room, status)
        local a=room.agreement
        if a.status~='executing' then return end
        a.status=status
        a.journal.actual={}
        for k in pairs(a.journal.before) do a.journal.actual[k]=deps.balance(k) end
        local s=a.terms.settlement
        a.journal.owner=s and deps.owner(s.region) or nil
        save()
        if deps.completed then deps.completed(room,a) end
    end
    local function rollback(room)
        local a=room.agreement
        a.journal.phase='rollback'; save()
        -- Restore each recorded balance once; a mismatch remains terminal and visible.
        for k,n in pairs(a.journal.before) do
            local actual=deps.balance(k)
            if actual and actual~=n then pcall(deps.adjust,k,n-actual) end
            save()
        end
        finish(room,balances_equal(a.journal.before) and 'rolled_back' or 'manual')
    end
    function api.recover(room)
        local a=room.agreement
        if not a or a.status~='executing' then return end
        local j,s=a.journal,a.terms.settlement
        if not j or not j.before or not j.expected then
            a.status='manual'; save(); return
        end
        if j.phase=='transfer' and (not s or deps.owner(s.region)==s.to) and balances_equal(j.expected) then
            finish(room,'complete')
        elseif s and deps.owner(s.region)~=s.from then
            finish(room,'manual')
        else
            -- Only compensate balances reachable from our recorded operations. External changes are ambiguous.
            local possible={}
            for k,n in pairs(j.before) do possible[k]={[n]=true} end
            for _,step in ipairs(j.steps or {}) do
                possible[step.key][step.before]=true
                possible[step.key][step.before+step.delta]=true
            end
            -- Older journals without steps can only be reconciled at their exact snapshots.
            local safe=true
            for k,n in pairs(j.before) do
                local actual=deps.balance(k)
                if not possible[k][actual] and actual~=j.expected[k] then safe=false end
            end
            if safe then rollback(room) else finish(room,'manual') end
        end
    end
    function api.execute(room, revision, force)
        local a=room.agreement
        if not a or a.revision~=revision then return nil,'revision' end
        local ok,why=api.prepare(room,force)
        if not ok then return nil,why end
        local before,expected,decisions={},{},{}
        for k in pairs(a.affected) do
            before[k]=deps.balance(k); expected[k]=before[k]
            if before[k]==nil then return nil,'unavailable' end
            decisions[k]=k==deps.player() and 'player' or a.decisions[k]=='accept' and 'voluntary' or 'ordered'
        end
        for _,p in ipairs(a.terms.payments) do
            expected[p.from]=expected[p.from]-p.amount; expected[p.to]=expected[p.to]+p.amount
        end
        a.status='executing'; a.journal={before=before,expected=expected,phase='payments',decisions=decisions,steps={}}
        save()
        for _,p in ipairs(a.terms.payments) do
            for _,op in ipairs({{p.from,-p.amount},{p.to,p.amount}}) do
                local n=deps.balance(op[1])
                a.journal.steps[#a.journal.steps+1]={key=op[1],delta=op[2],before=n}; save()
                pcall(deps.adjust,op[1],op[2])
                save()
                if deps.balance(op[1])~=n+op[2] then rollback(room); return true end
            end
        end
        a.journal.phase='transfer'; save()
        local s=a.terms.settlement
        if s then
            if deps.begin then deps.begin(s) end
            pcall(deps.transfer,s.region,s.to)
            save()
            deps.defer(function() if room.agreement==a then api.recover(room) end end)
        else api.recover(room) end
        return true
    end
    function api.cancel(room)
        local a=room.agreement
        if not a or a.status~='discussion' then return nil,'busy' end
        a.status='cancelled'; save(); return true
    end
    return api
end

function agreements.install(deps, contacts)
    local cm,state=deps.cm,deps.state
    local transfers={}
    local function player() return cm:get_local_faction_name(true) end
    local function current() return state.data~=nil end
    local function faction(k)
        local f=cm:get_faction(k)
        if f and not f:is_null_interface() and not f:is_dead() then return f end
    end
    return agreements.new({
        player=player,
        save=function() if current() then state.save() end end,
        relation=function(k)
            if not current() or not faction(k) then return end
            if k==player() then return 'player' end
            local c=contacts()[k]; return c and c.relation
        end,
        balance=function(k) local f=current() and faction(k); return f and f:treasury() end,
        owner=function(k)
            if not current() then return end
            local r=cm:get_region(k)
            if r and not r:is_null_interface() and not r:is_abandoned() then return r:owning_faction():name() end
        end,
        adjust=function(k,n) if current() then cm:treasury_mod(k,n) end end,
        transfer=function(k,to) if current() then return cm:transfer_region_to_faction(k,to) end end,
        defer=function(fn)
            local campaign,key=state.data,player()
            cm:callback(function() if state.data==campaign and player()==key then fn() end end,1)
        end,
        begin=function(s)
            if deps.chronicle and deps.chronicle.begin_settlement_gift then
                local gift={region=s.region,from=s.from,to=s.to,campaign=state.data}
                transfers[s.region]=gift
                deps.chronicle.begin_settlement_gift(gift)
            end
        end,
        completed=function(room,a)
            if not current() then return end
            local ru=deps.language()=='ru'
            local text=(ru and 'Соглашение группы «' or 'Group agreement: ')..room.title..(ru and '»: ' or ': ')..a.status
            local function name(k) return deps.ruler.label_for(k) or deps.world.name_of(k) end
            local s=a.terms.settlement
            if s then
                if a.status~='complete' and transfers[s.region] and deps.chronicle and deps.chronicle.finish_settlement_gift then
                    deps.chronicle.finish_settlement_gift(transfers[s.region],false)
                end
                transfers[s.region]=nil
                text=text..' | '..(ru and 'Поселение ' or 'Settlement ')..s.region..': '..name(s.from)..(ru and ' передаёт фракции ' or ' gives to ')..name(s.to)..' | '..tostring(a.journal.owner)
                if a.status=='complete' and deps.chronicle then deps.chronicle.add('settlement_agreement',s.from,s.to,s.region) end
            end
            for _,p in ipairs(a.terms.payments) do text=text..' | '..name(p.from)..(ru and ' платит фракции ' or ' pays ')..name(p.to)..': '..p.amount end
            for k,mode in pairs(a.journal.decisions or {}) do
                text=text..' | '..name(k)..': '..(mode=='ordered' and (ru and 'приказ сюзерена' or 'ordered') or mode)
            end
            for k,n in pairs(a.journal.actual) do text=text..' | '..name(k)..': '..(ru and 'было ' or 'was ')..a.journal.before[k]..(ru and ', стало ' or ', now ')..n end
            room.messages[#room.messages+1]={key=player(),line=text,turn=cm:turn_number()}
            if state.remember then
                for k in pairs(a.affected) do
                    if k~=player() then state.remember(k,cm:turn_number(),text,'note',{short=text}) end
                end
            end
            state.save()
            if deps.changed then deps.changed(room.id) end
        end,
    })
end

return agreements
