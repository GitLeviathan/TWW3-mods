local agreements = {}
local function nonblank(text)
    if type(text)~='string' then return false end
    for i=1,#text do
        local b=string.byte(text,i)
        if b~=32 and (b<9 or b>13) then return true end
    end
    return false
end

function agreements.new(deps)
    local api = {}
    local function save() deps.save() end
    local function members(room)
        local out = {[deps.player()]=true}
        for _, key in ipairs(room.members) do out[key]=true end
        return out
    end
    local function turn() return deps.turn and deps.turn() or 0 end
    local function integer(n,lo,hi) return type(n)=='number' and n==n and n>=lo and n<=hi and n==math.floor(n) end
    local function exists(k) return type(k)=='string' and k~='' and (not deps.exists or deps.exists(k)) end
    local function dispute_closed(room,terms) return terms.resolves_dispute and room.internal_dispute_terminal end
    function api.validate(room, terms)
        if type(terms)~='table' or type(terms.payments)~='table' then return nil,'terms' end
        if dispute_closed(room,terms) then return nil,'dispute_closed' end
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
                or (deps.owner(s.region)~=s.from and not (type(terms.condition)=='table' and terms.condition.region==s.region and terms.condition.owner==s.from)) then return nil,'settlement' end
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
        local condition
        if terms.condition~=nil then
            local c=terms.condition
            if type(c)~='table' then return nil,'condition' end
            if c.region~='' then
                if type(c.region)~='string' or not exists(c.owner) or not integer(c.by_turn or 0,0,1000000) then return nil,'condition' end
                condition={region=c.region,owner=c.owner,by_turn=c.by_turn or 0}
            end
        end
        if terms.dispute~=nil and type(terms.dispute)~='string' then return nil,'dispute' end
        if not integer(terms.negotiation_until or 0,0,1000000) then return nil,'deadline' end
        if terms.diplomacy~=nil and type(terms.diplomacy)~='table' then return nil,'diplomacy' end
        local diplomacy,confederation={},nil
        if #(terms.diplomacy or {})>32 then return nil,'diplomacy' end
        for _,d in ipairs(terms.diplomacy or {}) do
            if type(d)~='table' then return nil,'diplomacy' end
            if d.kind=='confederation' then
                if confederation then return nil,'confederation_mixed' end
                if not party(d.from) or not party(d.to) or not exists(d.from) or not exists(d.to)
                    or d.from==d.to or d.from==deps.player() or (d.turns or 0)~=0 then return nil,'confederation' end
                if not deps.confederation_eligible then return nil,'unavailable' end
                local called,ok,why=pcall(deps.confederation_eligible,d.from,d.to)
                if not called or not ok then return nil,called and (why or 'confederation') or 'unavailable' end
                confederation={kind='confederation',from=d.from,to=d.to,turns=0}
                diplomacy[#diplomacy+1]=confederation
                affected[d.from],affected[d.to]=true,true
            elseif d.kind=='peace' or d.kind=='protection' or d.kind=='trade' or d.kind=='non_aggression' then
                if not party(d.from) or not party(d.to) or d.from==d.to or not integer(d.turns or 0,d.kind=='protection' and 1 or 0,1000000) then return nil,'diplomacy' end
                if (d.kind=='trade' or d.kind=='non_aggression') and (d.turns or 0)~=0 then return nil,'diplomacy' end
                diplomacy[#diplomacy+1]={kind=d.kind,from=d.from,to=d.to,turns=d.turns or 0}
                affected[d.from],affected[d.to]=true,true
            elseif d.kind=='coalition' then
                if not exists(d.target) or type(d.members)~='table' or #d.members>32 or not integer(d.minimum,1,#d.members) then return nil,'coalition' end
                local list,seen={},{}
                for _,k in ipairs(d.members) do
                    if not party(k) or k==d.target or seen[k] then return nil,'coalition' end
                    seen[k]=true; list[#list+1]=k; affected[k]=true
                end
                diplomacy[#diplomacy+1]={kind='coalition',target=d.target,members=list,minimum=d.minimum}
            else return nil,'diplomacy' end
        end
        local commitments={}
        if terms.commitments~=nil and type(terms.commitments)~='table' then return nil,'commitments' end
        if #(terms.commitments or {})>32 then return nil,'commitments' end
        for _,c in ipairs(terms.commitments or {}) do
            if type(c)~='table' or not party(c.from) or not party(c.to) or c.from==c.to
                or not nonblank(c.text) or #c.text>2000 then return nil,'commitments' end
            commitments[#commitments+1]={from=c.from,to=c.to,text=c.text}
            affected[c.from],affected[c.to]=true,true
        end
        if terms.resolves_dispute~=nil and type(terms.resolves_dispute)~='boolean' then return nil,'resolves_dispute' end
        if confederation then
            -- Merge changes ownership, treasury and faction existence together.
            -- Separate asset/treaty operations cannot be compensated safely.
            if settlement or #payments>0 or condition or #diplomacy~=1 then return nil,'confederation_mixed' end
            for _,c in ipairs(commitments) do
                if (c.from~=confederation.from and c.from~=confederation.to)
                    or (c.to~=confederation.from and c.to~=confederation.to) then return nil,'confederation_mixed' end
            end
        end
        if terms.resolves_dispute then
            if not room.internal_dispute_id or not nonblank(terms.dispute) then return nil,'resolves_dispute' end
            for _,k in ipairs(room.members) do
                if not party(k) then return nil,'relation' end
                affected[k]=true
            end
        end
        -- Treaties and a declaration of war on the same pair cannot coexist.
        for _,d in ipairs(diplomacy) do
            if d.kind=='coalition' then
                for _,k in ipairs(d.members) do
                    for _,other in ipairs(diplomacy) do
                        if (other.kind=='peace' or other.kind=='trade' or other.kind=='non_aggression') and
                            ((other.from==k and other.to==d.target) or (other.to==k and other.from==d.target)) then return nil,'diplomacy' end
                    end
                end
            end
        end
        if not settlement and #payments==0 and #diplomacy==0 and #commitments==0 then
            if not terms.dispute or terms.dispute=='' then return nil,'empty' end
            for _,k in ipairs(room.members) do
                if not party(k) then return nil,'relation' end
                affected[k]=true
            end
        end
        return {settlement=settlement,payments=payments,condition=condition,dispute=terms.dispute,
            negotiation_until=terms.negotiation_until or 0,diplomacy=diplomacy,commitments=commitments,resolves_dispute=terms.resolves_dispute==true},affected
    end
    function api.propose(room, terms)
        if room.agreement and (room.agreement.status=='executing' or room.agreement.status=='manual' or room.agreement.status=='waiting_condition') then return nil,'busy' end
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
    local function eligible(a,k,force)
        local r=deps.relation(k)
        return (r=='player' or r=='vassal' or r=='ally') and
            (k==deps.player() or a.decisions[k]=='accept' or (force and r=='vassal'))
    end
    local function selection(a,force)
        local mandatory,selected,operations={},{},{}
        local s=a.terms.settlement
        if s then mandatory[s.from],mandatory[s.to]=true,true end
        for _,p in ipairs(a.terms.payments) do mandatory[p.from],mandatory[p.to]=true,true end
        for _,d in ipairs(a.terms.diplomacy or {}) do
            if d.kind~='coalition' then mandatory[d.from],mandatory[d.to]=true,true end
        end
        for _,c in ipairs(a.terms.commitments or {}) do mandatory[c.from],mandatory[c.to]=true,true end
        if a.terms.resolves_dispute then for k in pairs(a.affected) do mandatory[k]=true end end
        if not s and #a.terms.payments==0 and #(a.terms.diplomacy or {})==0 then
            for k in pairs(a.affected) do mandatory[k]=true end
        end
        for k in pairs(mandatory) do
            local r=deps.relation(k)
            if r~='player' and r~='vassal' and r~='ally' then return nil,'relation' end
            if not eligible(a,k,force) then return nil,'consent' end
            selected[k]=true
        end
        for _,d in ipairs(a.terms.diplomacy or {}) do
            if d.kind=='coalition' then
                if not exists(d.target) then return nil,'target' end
                local n=0
                for _,k in ipairs(d.members) do
                    if eligible(a,k,force) then
                        n=n+1; selected[k]=true
                        operations[#operations+1]={kind='war',from=k,to=d.target}
                    end
                end
                if n<d.minimum then return nil,'threshold' end
            elseif d.kind=='peace' or d.kind=='trade' or d.kind=='non_aggression' or d.kind=='confederation' then operations[#operations+1]={kind=d.kind,from=d.from,to=d.to} end
        end
        -- Peace is always executed before new peacetime treaties, regardless of presentation order.
        local ordered={}
        for _,op in ipairs(operations) do if op.kind=='peace' then ordered[#ordered+1]=op end end
        for _,op in ipairs(operations) do if op.kind~='peace' then ordered[#ordered+1]=op end end
        return selected,ordered
    end
    function api.has_consent(room,force)
        local a=room.agreement
        if not a or a.status~='discussion' then return false,'busy' end
        local selected,why=selection(a,force)
        return selected~=nil,not selected and why or nil
    end
    function api.prepare(room, force)
        if room.deleted then return nil,'deleted' end
        if room.archived then return nil,'archived' end
        local a=room.agreement
        if not a or a.status~='discussion' then return nil,'busy' end
        if dispute_closed(room,a.terms) then return nil,'dispute_closed' end
        if a.protection_response then
            if turn()>=(a.protection_until or 0) then return nil,'deadline' end
            if not deps.at_war or deps.at_war(a.protection_defender,a.terms.diplomacy[1].target)~=true then return nil,'condition' end
        end
        if force and a.terms.dispute and a.terms.dispute~='' and turn()<(a.terms.negotiation_until or 0) then return nil,'negotiation' end
        local c=a.terms.condition
        if c and not a.condition_fulfilled and c.by_turn>0 and turn()>c.by_turn then return nil,'deadline' end
        if c and a.condition_fulfilled and deps.owner(c.region)~=c.owner then return nil,'condition' end
        local selected,ops=selection(a,force)
        if not selected then return nil,ops end
        for _,op in ipairs(ops) do
            if deps.supports and not deps.supports(op.kind) then return nil,'unavailable' end
            if op.kind=='confederation' then
                if not deps.confederation or not deps.confederation_eligible or not deps.confederation_snapshot or not deps.confederation_verified then return nil,'unavailable' end
                -- Revalidate saved/edited packages as well as current campaign facts.
                local normalized,why=api.validate(room,a.terms)
                if not normalized then return nil,why end
            elseif op.kind=='trade' or op.kind=='non_aggression' then
                if not deps[op.kind] or not deps.treaty or deps.treaty(op.kind,op.from,op.to)==nil or not deps.at_war then return nil,'unavailable' end
                local war=deps.at_war(op.from,op.to)
                if war==nil then return nil,'unavailable' end
                if war then
                    local peace=false
                    for _,p in ipairs(ops) do if p.kind=='peace' and ((p.from==op.from and p.to==op.to) or (p.from==op.to and p.to==op.from)) then peace=true end end
                    if not peace then return nil,'war' end
                end
            elseif not deps.at_war or not deps[op.kind] or deps.at_war(op.from,op.to)==nil then return nil,'unavailable' end
        end
        -- Arming a future service does not require the promised city or funds yet.
        if c and not a.condition_fulfilled then return true end
        local s=a.terms.settlement
        if s and deps.owner(s.region)~=s.from then return nil,'owner' end
        local outgoing={}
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
        if status=='complete' and dispute_closed(room,a.terms) then status='manual'; a.journal.reason='dispute_closed' end
        a.status=status
        if status=='complete' then
            room.protections=room.protections or {}
            room.truces=room.truces or {}
            for _,d in ipairs(a.terms.diplomacy or {}) do
                if d.kind=='protection' then
                    local seen={}
                    for _,k in ipairs(deps.enemies and deps.enemies(d.to) or {}) do seen[k]=true end
                    room.protections[#room.protections+1]={from=d.from,to=d.to,until_turn=turn()+d.turns,seen=seen,
                        decision=a.journal.decisions[d.from],status='active',revision=a.revision}
                elseif d.kind=='peace' and d.turns>0 then
                    room.truces[#room.truces+1]={from=d.from,to=d.to,until_turn=turn()+d.turns,status='active'}
                end
            end
        end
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
    local function operation_verified(op)
        if op.kind=='trade' or op.kind=='non_aggression' then
            return deps.treaty and deps.treaty(op.kind,op.from,op.to)==true
        end
        return deps.at_war and deps.at_war(op.from,op.to)==(op.kind=='war')
    end
    local function diplomacy_verified(j)
        for _,op in ipairs(j.planned_operations or j.operations or {}) do
            if not operation_verified(op) then return false end
        end
        return true
    end
    local function confederation_verified(j)
        local proof=j and j.confederation_proof
        local op=j and j.operations and j.operations[1]
        if not proof or type(proof.regions)~='table' or #proof.regions==0
            or not op or op.kind~='confederation' or proof.from~=op.from or proof.to~=op.to
            or not deps.confederation_verified then return false end
        local ok,result=pcall(deps.confederation_verified,proof)
        return ok and result==true
    end
    function api.recover(room)
        local a=room.agreement
        if not a or a.status~='executing' then return end
        local j,s=a.journal,a.terms.settlement
        if not j or not j.before or not j.expected then
            a.status='manual'; save(); return
        end
        if dispute_closed(room,a.terms) then j.reason='dispute_closed'; finish(room,'manual'); return end
        if j.phase=='confederation' then
            -- No native call is replayed after reload. Only the persisted region
            -- snapshot and actual disappearance/recipient ownership prove success.
            local verified=confederation_verified(j)
            if j.operations and j.operations[1] then j.operations[1].status=verified and 'verified' or 'unverified' end
            if not verified then j.reason='confederation_unverified' end
            finish(room,verified and 'complete' or 'manual');return
        end
        if j.phase=='diplomacy' then
            -- Never replay an operation whose native call may already have run.
            -- A loaded interrupted native phase may have succeeded, but cannot resume remaining calls.
            if j.planned_operations and not s and diplomacy_verified(j) and balances_equal(j.expected) then finish(room,'complete')
            else finish(room,'manual') end
            return
        end
        if j.phase=='transfer' and not diplomacy_verified(j) then finish(room,'manual'); return end
        if j.diplomacy_started then
            if not diplomacy_verified(j) then finish(room,'manual'); return end
            if j.phase=='transfer' and (not s or deps.owner(s.region)==s.to) and balances_equal(j.expected) then
                finish(room,'complete')
            else finish(room,'manual') end
            return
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
        if a.terms.condition and not a.condition_fulfilled then
            a.status='waiting_condition'; save(); return true
        end
        local selected,operations=selection(a,force)
        if operations[1] and operations[1].kind=='confederation' then
            local op=operations[1]
            local called,proof=pcall(deps.confederation_snapshot,op.from,op.to)
            if not called or type(proof)~='table' or proof.from~=op.from or proof.to~=op.to
                or type(proof.regions)~='table' or #proof.regions==0 then return nil,'unavailable' end
            local decisions={}
            for k in pairs(selected) do
                decisions[k]=k==deps.player() and 'player' or a.decisions[k]=='accept' and 'voluntary' or 'ordered'
            end
            local entry={kind=op.kind,from=op.from,to=op.to,status='attempting'}
            a.status='executing';a.journal={phase='confederation',before={},expected={},decisions=decisions,
                confederation_proof=proof,operations={entry},planned_operations=operations}
            save()
            local ok,result=pcall(deps.confederation,op.from,op.to)
            entry.native_result=ok and (result==false and 'rejected' or 'returned') or 'error'
            entry.status='pending';save()
            local function verify()
                if room.agreement~=a or a.status~='executing' then return end
                local success=confederation_verified(a.journal)
                if not success then a.journal.reason='confederation_unverified' end
                entry.status=success and 'verified' or 'unverified';save()
                finish(room,success and 'complete' or 'manual')
            end
            if deps.defer then deps.defer(verify) else verify() end
            return true
        end
        local before,expected,decisions={},{},{}
        for k in pairs(selected) do
            before[k]=deps.balance(k); expected[k]=before[k]
            if before[k]==nil then return nil,'unavailable' end
            decisions[k]=k==deps.player() and 'player' or a.decisions[k]=='accept' and 'voluntary' or 'ordered'
        end
        for _,p in ipairs(a.terms.payments) do
            expected[p.from]=expected[p.from]-p.amount; expected[p.to]=expected[p.to]+p.amount
        end
        a.status='executing'; a.journal={before=before,expected=expected,phase='payments',decisions=decisions,steps={},planned_operations=operations}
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
        local function transfer()
            a.journal.phase='transfer'; save()
            local s=a.terms.settlement
            if s then
                if deps.begin then deps.begin(s) end
                pcall(deps.transfer,s.region,s.to)
                save()
                deps.defer(function() if room.agreement==a then api.recover(room) end end)
            else api.recover(room) end
        end
        local function run(index)
            if room.agreement~=a or a.status~='executing' then return end
            if dispute_closed(room,a.terms) then a.journal.reason='dispute_closed'; finish(room,'manual'); return end
            local op=operations[index]
            if not op then transfer(); return end
            if operation_verified(op) then run(index+1); return end
            if (op.kind=='trade' or op.kind=='non_aggression') and (not deps.at_war or deps.at_war(op.from,op.to)~=false) then
                finish(room,'manual'); return
            end
            a.journal.phase='diplomacy'; a.journal.diplomacy_started=true
            a.journal.operations=a.journal.operations or {}
            local entry={kind=op.kind,from=op.from,to=op.to,status='attempting'}
            a.journal.operations[#a.journal.operations+1]=entry; save()
            pcall(deps[op.kind],op.from,op.to)
            local function verify()
                if room.agreement~=a or a.status~='executing' then return end
                local success=operation_verified(op)
                entry.status=success and 'verified' or 'failed'; save()
                if success then run(index+1) else finish(room,'manual') end
            end
            if (op.kind=='trade' or op.kind=='non_aggression') and not operation_verified(op) then
                entry.status='pending'; save()
                if deps.defer then deps.defer(verify) else finish(room,'manual') end
            else verify() end
        end
        run(1)
        return true
    end
    function api.tick(room,attack)
        local a=room.agreement
        if a and a.status=='discussion' and a.protection_response and turn()>=(a.protection_until or 0) then
            a.status='expired'; save()
        end
        if a and a.status=='waiting_condition' then
            local c=a.terms.condition
            if c.by_turn>0 and turn()>c.by_turn then a.status='expired'; save()
            elseif deps.owner(c.region)==c.owner then a.condition_fulfilled=true; a.status='discussion'; save() end
        elseif a and a.status=='discussion' and not a.condition_fulfilled and a.terms.condition and a.terms.condition.by_turn>0 and turn()>a.terms.condition.by_turn then
            a.status='expired'; save()
        end
        for _,t in ipairs(room.truces or {}) do
            if t.status=='active' then
                if turn()>=t.until_turn then t.status='expired'; save()
                elseif deps.at_war and deps.at_war(t.from,t.to) then t.status='breached'; save() end
            end
        end
        room.protection_alerts=room.protection_alerts or {}
        for _,p in ipairs(room.protections or {}) do
            if p.status=='active' then
                if turn()>=p.until_turn then p.status='expired'; save()
                else
                    p.seen=p.seen or {}
                    local changed=false
                    for enemy in pairs(p.seen) do
                        if deps.at_war and deps.at_war(p.to,enemy)==false then p.seen[enemy]=nil; changed=true end
                    end
                    if attack and attack.attacker==p.to then
                        -- Record wars initiated by the protected faction so a later unrelated
                        -- declaration by its enemy cannot be mistaken for a defensive trigger.
                        for _,enemy in ipairs(deps.enemies and deps.enemies(p.to) or {}) do
                            if not p.seen[enemy] then p.seen[enemy]=true; changed=true end
                        end
                    end
                    if changed then save() end
                    local enemies={}
                    -- A new war alone does not establish who attacked. Only a declaration event can trigger protection.
                    if attack and attack.attacker~=p.to then
                        if attack.defender==p.to then enemies[1]=attack.attacker
                        elseif not attack.defender and deps.at_war and deps.at_war(p.to,attack.attacker) then enemies[1]=attack.attacker end
                    end
                    for _,enemy in ipairs(enemies) do
                        if not p.seen[enemy] and enemy~=p.from and exists(enemy) then
                            p.seen[enemy]=true
                            room.protection_alerts[#room.protection_alerts+1]={from=p.from,to=p.to,target=enemy,decision=p.decision,until_turn=p.until_turn}
                            save()
                        end
                    end
                end
            end
        end
        a=room.agreement
        if not a or (a.status~='discussion' and a.status~='waiting_condition' and a.status~='executing' and a.status~='manual') then
            while #room.protection_alerts>0 do
                local alert=table.remove(room.protection_alerts,1); save()
                if turn()<alert.until_turn and eligible({decisions={[alert.from]=alert.decision=='voluntary' and 'accept' or nil}},alert.from,alert.decision=='ordered') then
                    local ok=api.propose(room,{payments={},diplomacy={{kind='coalition',members={alert.from},target=alert.target,minimum=1}}})
                    if ok then
                        room.agreement.protection_response=true
                        room.agreement.protection_defender=alert.to
                        room.agreement.protection_until=alert.until_turn
                        if alert.decision=='voluntary' then room.agreement.decisions[alert.from]='accept' end
                        save(); break
                    end
                end
            end
        end
    end
    function api.cancel(room)
        local a=room.agreement
        if not a or a.status~='discussion' and a.status~='waiting_condition' then return nil,'busy' end
        a.status='cancelled'; save(); return true
    end
    return api
end

function agreements.install(deps, contacts)
    local cm,state=deps.cm,deps.state
    local transfers={}
    local function player() return cm:get_local_faction_name(true) end
    local function current() return state.data~=nil end
    local function raw_faction(k)
        local ok,f=pcall(cm.get_faction,cm,k)
        if ok then return f,true end
    end
    local function faction(k)
        local f=raw_faction(k)
        if not f then return end
        local ok,live=pcall(function() return not f:is_null_interface() and not f:is_dead() end)
        if ok and live then return f end
    end
    local function region_owner(k)
        if not current() then return end
        local ok,key=pcall(function()
            local r=cm:get_region(k)
            if r and not r:is_null_interface() and not r:is_abandoned() then return r:owning_faction():name() end
        end)
        if ok then return key end
    end
    local function regions(f)
        local ok,result=pcall(function()
            local list,out,seen=f:region_list(),{},{}
            local count=list:num_items()
            if type(count)~='number' or count<1 or count>10000 or count~=math.floor(count) then return end
            for i=0,count-1 do
                local key=list:item_at(i):name()
                if not nonblank(key) or seen[key] then return end
                seen[key]=true;out[#out+1]=key
            end
            return out
        end)
        return ok and result or nil
    end
    local function confederation_eligible(from,to)
        if not current() or type(cm.force_confederation)~='function' or deps.actions and deps.actions.blocked then return nil,'unavailable' end
        local first,second=faction(from),faction(to)
        if not first or not second or from==to or from==player() then return nil,'confederation' end
        local ok,why=pcall(function()
            if first:is_human() or second:is_human() and to~=player() then return 'confederation' end
            local a,b=first:subculture(),second:subculture()
            if not nonblank(a) or not nonblank(b) then return 'unavailable' end
            if a~=b then return 'culture' end
            local war=first:at_war_with(second)
            if war==true then return 'war' end
            if war~=false or not regions(first) or not regions(second) then return 'unavailable' end
        end)
        if not ok then return nil,'unavailable' end
        if why then return nil,why end
        return true
    end
    return agreements.new({
        player=player,
        turn=function() return cm:turn_number() end,
        exists=function(k) return current() and faction(k)~=nil end,
        supports=function(kind)
            if kind=='war' then return type(cm.force_declare_war)=='function' end
            if kind=='trade' then return type(cm.force_make_trade_agreement)=='function' end
            if kind=='non_aggression' then return type(cm.force_non_aggression_pact)=='function' end
            if kind=='confederation' then return type(cm.force_confederation)=='function' end
            return type(cm.force_make_peace)=='function'
        end,
        at_war=function(a,b)
            if not current() then return end
            local first,second=faction(a),faction(b)
            if first and second and first.at_war_with then return first:at_war_with(second) end
        end,
        -- Native evidence: data_script.pack, wh3_narrative_shared_chains.lua uses both
        -- bilateral faction readers; episodic_scripting.html documents both force calls.
        treaty=function(kind,a,b)
            if not current() then return end
            local first,second=faction(a),faction(b)
            local method=kind=='trade' and 'trade_agreement_with' or kind=='non_aggression' and 'non_aggression_pact_with'
            if first and second and method and type(first[method])=='function' then
                local ok,result=pcall(first[method],first,second)
                if ok and type(result)=='boolean' then return result end
            end
        end,
        trade=function(a,b) if current() then cm:force_make_trade_agreement(a,b) end end,
        non_aggression=function(a,b) if current() then cm:force_non_aggression_pact(a,b) end end,
        peace=function(a,b) if current() then cm:force_make_peace(a,b) end end,
        war=function(a,b) if current() then cm:force_declare_war(a,b,false,false) end end,
        confederation_eligible=confederation_eligible,
        confederation_snapshot=function(from,to)
            if not confederation_eligible(from,to) then return end
            return {from=from,to=to,regions=regions(faction(from)),recipient_regions=regions(faction(to))}
        end,
        confederation=function(from,to)
            if current() then return cm:force_confederation(to,from) end
        end,
        confederation_verified=function(proof)
            if not current() or not faction(proof.to) then return false end
            local first,read=raw_faction(proof.from)
            if not read then return false end
            if first then
                local ok,gone=pcall(function() return first:is_null_interface() or first:is_dead() end)
                if not ok or not gone then return false end
            end
            if type(proof.regions)~='table' or #proof.regions==0
                or type(proof.recipient_regions)~='table' or #proof.recipient_regions==0 then return false end
            for _,key in ipairs(proof.regions) do if region_owner(key)~=proof.to then return false end end
            for _,key in ipairs(proof.recipient_regions) do if region_owner(key)~=proof.to then return false end end
            return true
        end,
        enemies=function(k)
            local out={}
            local f=current() and faction(k)
            if f and f.factions_at_war_with then
                local list=f:factions_at_war_with()
                for i=0,list:num_items()-1 do out[#out+1]=list:item_at(i):name() end
            end
            return out
        end,
        save=function() if current() then state.save() end end,
        relation=function(k)
            if not current() or not faction(k) then return end
            if k==player() then return 'player' end
            local f,me=faction(k),faction(player())
            if f and me and f.is_vassal_of and f.allied_with then
                if f:is_vassal_of(me) then return 'vassal' end
                if f:allied_with(me) then return 'ally' end
                return 'neutral'
            end
            local c=contacts()[k]; return c and c.relation
        end,
        balance=function(k) local f=current() and faction(k); return f and f:treasury() end,
        owner=region_owner,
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
            local function name(k)
                local ok,label=pcall(deps.ruler.label_for,k)
                if ok and label then return label end
                local worked,fallback=pcall(deps.world.name_of,k)
                return worked and fallback or k
            end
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
            for _,d in ipairs(a.terms.diplomacy or {}) do
                if d.kind=='coalition' then
                    text=text..' | '..(ru and 'Коалиция против ' or 'Coalition against ')..name(d.target)..' ('..d.minimum..')'
                else
                    text=text..' | '..d.kind..': '..name(d.from)..' / '..name(d.to)
                    if d.turns>0 then text=text..' ('..d.turns..(ru and ' ходов, обязательство)' or ' turns, pledge)') end
                end
            end
            for _,c in ipairs(a.terms.commitments or {}) do
                text=text..' | '..(ru and 'Обещание: ' or 'Promise: ')..name(c.from)..' / '..name(c.to)..': '..c.text
            end
            if a.terms.resolves_dispute then text=text..' | '..(ru and 'Урегулирование спора: ' or 'Dispute resolution: ')..a.terms.dispute end
            for _,op in ipairs(a.journal.operations or {}) do
                text=text..' | '..op.kind..': '..name(op.from)..' / '..name(op.to)..' = '..op.status
            end
            for k,mode in pairs(a.journal.decisions or {}) do
                text=text..' | '..name(k)..': '..(mode=='ordered' and (ru and 'приказ сюзерена' or 'ordered') or mode)
            end
            for k,n in pairs(a.journal.actual) do text=text..' | '..name(k)..': '..(ru and 'было ' or 'was ')..a.journal.before[k]..(ru and ', стало ' or ', now ')..n end
            room.messages[#room.messages+1]={key=player(),line=text,turn=cm:turn_number(),system_kind='agreement_result'}
            if state.remember then
                for k in pairs(a.affected) do
                    if k~=player() then pcall(state.remember,k,cm:turn_number(),text,'note',{short=text}) end
                end
            end
            state.save()
            if a.status=='complete' and s and #a.terms.payments==0 and deps.ruler.notify_settlement_gift then
                a.reaction_gift=a.reaction_gift or {from=s.from,to=s.to,region=s.region,campaign=state.data,
                    forced=a.journal.decisions[s.from]=='ordered'}
                -- Do not persist the campaign table inside its own state tree.
                a.reaction_gift.campaign=nil
                pcall(deps.ruler.notify_settlement_gift,a.reaction_gift)
            end
            if deps.changed then deps.changed(room.id) end
        end,
    })
end

return agreements
