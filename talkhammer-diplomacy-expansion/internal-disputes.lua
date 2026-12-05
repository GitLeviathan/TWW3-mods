-- Pure, campaign-persisted mediation queue. Native actions live in the adapter.
local disputes={}

function disputes.new(deps)
    local api={}
    local running=false
    local in_flight={}
    local delay=type(deps.delay)=='number' and deps.delay==deps.delay and deps.delay<1000000 and math.floor(deps.delay) or 3
    delay=math.max(3,delay)
    local function save()
        if deps.save then deps.save() elseif deps.state.save then deps.state.save() end
    end
    local function current(data,player)
        return deps.state.data==data and deps.player()==player
    end
    local function store(create)
        local data=deps.state.data
        if type(data)~='table' then return end
        local player=deps.player()
        if type(player)~='string' or player=='' then return end
        if not data.internal_disputes and create then data.internal_disputes={} end
        local all=data.internal_disputes
        if not all then return end
        if not all[player] and create then all[player]={next_id=1,items={}} end
        return all[player],data,player
    end
    local function is_war(d) return d.kind=='war' or d.kind=='declare_war' end
    local function valid(d)
        if not deps.alive(d.from) or not deps.alive(d.to) then return nil,'dead' end
        if is_war(d) and deps.at_war(d.from,d.to)==true then return nil,'already_war' end
        if not deps.protected(d.from,d.to) then return nil,'protection_changed' end
        if d.relations_recorded and (deps.relation(d.from)~=d.relation_from or deps.relation(d.to)~=d.relation_to) then
            return nil,'relationship_changed'
        end
        if deps.eligible then
            local ok,reason=deps.eligible(d)
            if not ok then return nil,reason or 'ineligible' end
        end
        if is_war(d) and deps.at_war(d.from,d.to)==nil then return nil,'unavailable' end
        return true
    end
    -- Copy only save-safe descriptors; callbacks, interfaces, cycles and campaign references are rejected.
    local function facts_copy(value,seen,depth,budget)
        budget.n=budget.n+1
        if budget.n>512 or depth>8 then return nil,false end
        local kind=type(value)
        if kind=='nil' or kind=='boolean' or kind=='string' then return value,true end
        if kind=='number' then return value,value==value and value~=math.huge and value~=-math.huge end
        if kind~='table' or seen[value] or getmetatable(value)~=nil then return nil,false end
        seen[value]=true
        local out={}
        for key,item in pairs(value) do
            if type(key)~='string' and (type(key)~='number' or key<1 or key~=math.floor(key)) then return nil,false end
            local copied,ok=facts_copy(item,seen,depth+1,budget)
            if not ok then return nil,false end
            out[key]=copied
        end
        seen[value]=nil
        return out,true
    end
    local function lookup(id)
        local bucket=store(false)
        for _,d in ipairs(bucket and bucket.items or {}) do if d.id==id then return d end end
    end
    function api.list(status)
        local bucket=store(false)
        local out={}
        for _,d in ipairs(bucket and bucket.items or {}) do
            if not status or d.status==status then out[#out+1]=d end
        end
        return out
    end
    function api.pending() return api.list('pending') end
    function api.present()
        if not deps.present then return false end
        local bucket,data,player=store(false)
        for _,d in ipairs(bucket and bucket.items or {}) do
            if d.status=='pending' and not d.presented_at and valid(d) then
                local previous=d.due
                d.due=math.max(previous,deps.turn()+delay)
                local ok,shown=pcall(deps.present,d)
                if not current(data,player) then return false end
                if ok and shown==true then
                    d.presented_at=deps.turn();save();return true
                end
                d.due=previous
                return false -- One audience at a time; do not steal an active discussion.
            end
        end
        return false
    end
    local function verify(d)
        if deps.verify then return deps.verify(d)
        elseif is_war(d) then return deps.at_war(d.from,d.to)==true end
        return false
    end
    function api.observe()
        local bucket,data,player=store(false)
        for _,d in ipairs(bucket and bucket.items or {}) do
            local ambiguous=d.status=='failed' and d.outcome=='unverified'
                or d.status=='manual' and (d.outcome=='interrupted_execution' or d.outcome=='verification_unavailable'
                    or d.outcome=='verification_error' or d.outcome=='native_result_unconfirmed')
            if d.execution_started_at and (is_war(d) or d.kind=='rebellion') and (d.status=='executing' or ambiguous) then
                local ok,confirmed=pcall(verify,d)
                if not current(data,player) then return end
                if ok and confirmed==true then
                    if ambiguous then d.corrected_outcome=d.outcome;d.outcome_reported=nil end
                    d.status='executed';d.outcome='verified';d.finished_at=deps.turn();in_flight[d]=nil;save()
                end
            end
        end
    end
    function api.raise(from,to,kind,reason,facts)
        if type(from)~='string' or from=='' or type(to)~='string' or to=='' or from==to
            or type(kind)~='string' or kind=='' or type(reason)~='string' then return nil,'terms' end
        local bucket,data,player=store(false)
        for _,d in ipairs(bucket and bucket.items or {}) do
            if d.kind==kind and ((d.from==from and d.to==to) or (d.from==to and d.to==from))
                and (d.status=='pending' or d.status=='executing' or d.status=='manual' or d.status=='failed') then
                return d,false
            end
        end
        local copied,copy_ok=facts_copy(facts or {},{},0,{n=0})
        if not copy_ok then return nil,'facts' end
        local d={from=from,to=to,kind=kind,reason=reason,facts=copied,status='pending'}
        if deps.relation then
            d.relations_recorded=true
            d.relation_from,d.relation_to=deps.relation(from),deps.relation(to)
        end
        local ok,why=valid(d)
        if not ok then return nil,why end
        bucket,data,player=store(true)
        if not bucket then return nil,'campaign' end
        d.id=bucket.next_id; bucket.next_id=d.id+1
        d.raised_at=deps.turn(); d.due=d.raised_at+delay
        bucket.items[#bucket.items+1]=d
        save()
        if deps.notify then
            d.notification='attempting'; save()
            local delivered,result=pcall(deps.notify,d)
            if not current(data,player) then return d,true end
            d.notification=delivered and result~=false and 'sent' or 'failed'
            if d.notification=='failed' then d.status='manual'; d.outcome='notification_failed'; save(); return d,true end
            save()
        end
        if deps.discuss then
            d.discussion='attempting'; save()
            local opened,room_id=pcall(deps.discuss,d)
            if not current(data,player) then return d,true end
            if not opened or room_id==false then
                d.status='manual'; d.outcome='discussion_failed'; d.discussion='failed'
            else
                d.discussion='opened'
                if type(room_id)=='string' or type(room_id)=='number' then d.room_id=room_id end
            end
            save()
        end
        return d,true
    end
    function api.settle(id,reason)
        local d=lookup(id)
        if not d or d.status~='pending' then return nil,'busy' end
        if reason~=nil and type(reason)~='string' then return nil,'reason' end
        d.status='resolved'; d.resolution=reason or ''; d.finished_at=deps.turn(); save()
        return true
    end
    api.resolved=api.settle
    api.resolve=api.settle
    function api.tick()
        if running then return nil,'busy' end
        local bucket,data,player=store(false)
        if not bucket then return end
        running=true
        local ok,err=pcall(function()
            api.observe()
            for _,d in ipairs(bucket.items) do
                if not current(data,player) then return end
                if d.status=='executing' and not in_flight[d] then
                    d.status='manual'; d.outcome='interrupted_execution'; d.finished_at=deps.turn(); save()
                elseif d.status=='executing' and deps.await_result and deps.turn()>d.execution_started_at then
                    d.status='manual';d.outcome='native_result_unconfirmed';d.finished_at=deps.turn();in_flight[d]=nil;save()
                elseif d.status=='pending' and ((deps.notify and d.notification~='sent') or (deps.discuss and d.discussion~='opened')) then
                    -- Persisting the complaint precedes delivery. An interrupted callback is not acknowledged mediation.
                    d.status='manual'
                    d.outcome=deps.notify and d.notification~='sent' and 'interrupted_notification' or 'interrupted_discussion'
                    d.finished_at=deps.turn(); save()
                elseif d.status=='pending' then
                    local eligible,why=valid(d)
                    if not eligible then
                        d.status=why=='already_war' and 'already_war' or 'cancelled'
                        d.outcome=why; d.finished_at=deps.turn(); save()
                    elseif deps.turn()>=d.due and (not deps.present or d.presented_at) and not (deps.hold and deps.hold(d)) then
                        d.status='executing'; d.execution_started_at=deps.turn(); save()
                        in_flight[d]=true
                        local called,result=pcall(deps.execute,d)
                        if not current(data,player) then in_flight[d]=nil; return end
                        d.execution_returned=called
                        local function finish()
                            if not current(data,player) or d.status~='executing' then in_flight[d]=nil; return end
                            local verified,why_verified,verification_ok=false,nil,true
                            if called and result~=false then
                                verification_ok,verified,why_verified=pcall(function()
                                    if deps.verify then return deps.verify(d)
                                    elseif is_war(d) then return deps.at_war(d.from,d.to)==true
                                    else return result==true end
                                end)
                            end
                            if not verification_ok then
                                d.status='manual'; d.outcome='verification_error'
                            elseif not verified and called and result~=false and deps.await_result then
                                d.outcome='awaiting_native_result';save();return
                            else
                                d.status=verified and 'executed' or 'failed'
                                d.outcome=verified and 'verified' or (not called and 'execution_error' or result==false and 'execution_rejected' or why_verified or 'unverified')
                            end
                            d.finished_at=deps.turn(); in_flight[d]=nil; save()
                        end
                        if deps.defer and called and result~=false then
                            local scheduled,accepted=pcall(deps.defer,finish)
                            if (not scheduled or accepted==false) and d.status=='executing' then
                                d.status='manual'; d.outcome='verification_unavailable'; in_flight[d]=nil; save()
                            end
                        else finish() end
                    end
                end
            end
        end)
        running=false
        if not ok then error(err) end
    end
    return api
end

return disputes
