local groups=dofile('group-chat.lua')
local state={data={},save=function() end}
local callbacks,ticks={},{}
local service={recover=function() end,respond=function() end,tick=function(room) ticks[room.id]=(ticks[room.id] or 0)+1 end,
    has_consent=function(room) return room.agreement.consented==true end}
local chat=groups.new({state=state,player=function() return 'me' end,contacts=function() return {a={name='Alpha'},b={name='Beta'}} end,
    now=function() return 7 end,agreements=service,timeout=function() end,
    ask=function(_,_,cb) callbacks[#callbacks+1]=cb;return true end})
local function room(title) return assert(chat.create(title,{'a','b'})) end
local function denied(fn,id,reason) local ok,why=fn(id);assert(not ok and why==reason,tostring(why)..' expected '..reason) end
local old,new=room('Old'),room('New')
assert(type(chat.view)=='function','Management API must expose filtered views')
assert(chat.view()[1]==new,'New rooms sort first')
assert(chat.send(old.id,'Latest'));callbacks[#callbacks]({{key='a',line='Answer'}})
assert(chat.view()[1]==old,'New same-turn activity outranks newer room id')
assert(chat.pin(new.id,true));assert(chat.view()[1]==new,'Pinned first')
assert(chat.rename(new.id,' Renamed '));assert(new.title=='Renamed' and new.custom_title=='Renamed')
assert(#chat.view({query='alpha'})==2,'Search includes member names')
assert(#chat.view({query='renamed'})==1 and #chat.view({query='absent'})==0)
assert(chat.archive(new.id));assert(#chat.view()==1 and #chat.view({archived=true})==1)
assert(chat.status(new.id)=='closed');assert(#chat.list()==2,'All-room listing retains archived journals')
local before=ticks[new.id];chat.list();assert(ticks[new.id]>before,'Archived journals still reconcile')
for _,fn in ipairs({chat.send,chat.adopt,chat.formalize,chat.discuss}) do
    local ok,why=fn(new.id,'hello');assert(not ok and why=='archived','Archived writes require restore')
end
assert(chat.restore(new.id));assert(new.restored and not new.archived)
local linked=room('Factual title');linked.internal_dispute_id=1;linked.internal_dispute_revision=1
linked.internal_dispute_terminal='resolved';linked.agreement={revision=1,status='cancelled'}
assert(chat.rename(linked.id,'Display title'));assert(linked.title=='Factual title' and linked.custom_title=='Display title')
assert(chat.manage_info(linked.id).archived,'Original cancelled placeholder autoarchives terminal dispute')
assert(chat.restore(linked.id));chat.list();assert(not linked.archived,'Restored terminal room stays active')
assert(chat.pin(linked.id,true));linked.restored=nil;chat.list();assert(not linked.archived,'Pinned dispute stays active')
local permanent=room('Permanent');permanent.agreement={status='complete'};chat.list();assert(not permanent.archived,'Manual rooms never autoarchive')
local active=room('Open dispute');active.internal_dispute_id=2
denied(chat.archive,active.id,'dispute');denied(chat.delete,active.id,'dispute')
active.internal_dispute_terminal='resolved';active.agreement={status='discussion',revision=2,terms={}}
assert(not chat.manage_info(active.id).archived,'Later unrelated discussion prevents autoarchive')
denied(chat.delete,active.id,'discussion');denied(chat.archive,active.id,'discussion')
active.agreement={status='waiting_condition'}
assert(chat.status(active.id)=='condition');denied(chat.archive,active.id,'condition');denied(chat.delete,active.id,'condition')
for _,status in ipairs({'manual','executing'}) do active.agreement.status=status;denied(chat.archive,active.id,status);denied(chat.delete,active.id,status) end
active.agreement={status='discussion',consented=true};assert(chat.status(active.id)=='needs_confirmation')
active.agreement.consented=false;assert(chat.status(active.id)=='discussion')
active.agreement={status='complete'};active.protections={{status='active',until_turn=99}}
assert(chat.status(active.id)=='protection');assert(not chat.manage_info(active.id).can_delete);denied(chat.delete,active.id,'protection')
denied(chat.archive,active.id,'protection')
active.archived=true;local archived_ticks=ticks[active.id];chat.list()
assert(ticks[active.id]>archived_ticks,'Legacy archived guarantee still reconciles');assert(chat.restore(active.id))
active.protections=nil;active.truces={{status='active'}};assert(chat.status(active.id)=='truce');denied(chat.delete,active.id,'ceasefire')
active.truces=nil;active.amendment={};denied(chat.delete,active.id,'amendment')
active.amendment=nil;assert(chat.send(active.id,'Pending'));assert(chat.status(active.id)=='waiting')
denied(chat.archive,active.id,'waiting');denied(chat.delete,active.id,'waiting');callbacks[#callbacks](nil)
active.agreement={status='complete'};active.restored=nil;assert(chat.manage_info(active.id).archived)
local highest=active.id;local tick_before=ticks[active.id];assert(chat.delete(active.id));chat.list()
assert(ticks[active.id]==tick_before+1,'Deletion checks reconcile once; tombstone never ticks afterwards')
assert(active.deleted,'Deletion retains an internal tombstone')
for _,entry in ipairs(chat.view({archived=true})) do assert(entry~=active,'Deleted room disappears from views') end
denied(chat.send,active.id,'deleted');denied(chat.restore,active.id,'deleted')
assert(room('After deletion').id>highest,'Deleted ids never reused')
local loaded=groups.new({state=state,player=function() return 'me' end,agreements=service})
assert(loaded.get(new.id).restored and loaded.get(new.id).pinned,'Management metadata survives reload')

for _,kind in ipairs({'protection','ceasefire','alert','discussion','amendment','manual','failed','executing','condition'}) do
    local protected=room('Protected '..kind)
    protected.internal_dispute_id=100+protected.id;protected.internal_dispute_terminal='resolved'
    protected.agreement={status='complete'}
    if kind=='protection' then protected.protections={{status='active'}}
    elseif kind=='ceasefire' then protected.truces={{status='active'}}
    elseif kind=='alert' then protected.protection_alerts={{from='a',to='b'}}
    elseif kind=='discussion' then protected.agreement.status='discussion'
    elseif kind=='amendment' then protected.amendment={}
    elseif kind=='manual' or kind=='failed' then protected.internal_dispute_terminal=kind
    elseif kind=='condition' then protected.agreement.status='waiting_condition'
    else protected.agreement.status=kind end
    local info=chat.manage_info(protected.id)
    assert(not info.archived and not info.can_archive and not info.can_delete,kind..' blocks automatic/manual archive and deletion')
end

-- Migration retains ids, journals and consents while assigning stable activity.
do
    local first={id=40,title='Older',members={'a','b'},messages={{line='old',turn=1}}}
    local second={id=12,title='Recent',members={'a','b'},messages={{line='new',turn=9}},
        agreement={status='discussion',decisions={a='accept'}}}
    local legacy_state={data={diplomacy_groups={me={next_id=2,rooms={first,second}}}},save=function() end}
    local legacy=groups.new({state=legacy_state,player=function() return 'me' end,contacts=function() return {a=true,b=true} end})
    assert(legacy.view()[1]==second,'Legacy activity uses last message turn before id')
    assert(second.agreement.decisions.a=='accept' and first.messages[1].line=='old','Migration preserves consent and history')
    assert(legacy.create('Next',{'a','b'}).id==41,'Legacy low counter cannot reuse an old id')
end

-- All management operations work under the campaign's hostile Cyrillic pattern
-- helpers: native match/find/sub must never inspect these strings.
do
    local saved={find=string.find,match=string.match,sub=string.sub}
    for name,fn in pairs(saved) do
        string[name]=function(s,...)
            for i=1,#s do assert(string.byte(s,i)<128,'Native '..name..' received Cyrillic') end
            return fn(s,...)
        end
    end
    local title='Переговоры';local renamed='Совет'
    local cyrillic=room(title);assert(chat.rename(cyrillic.id,' '..renamed..' '))
    local function fold(s) if s=='СОВЕТ' then return renamed end;return s end
    assert(#chat.view({query='СОВЕТ',fold=fold})==1,'Caller fold supports Cyrillic case normalization')
    assert(cyrillic.title==renamed and chat.archive(cyrillic.id) and chat.restore(cyrillic.id))
    for name,fn in pairs(saved) do string[name]=fn end
end

-- Retry of the same persisted grievance must reuse its journal; another grievance
-- between the same members remains an independent room.
do
    local controls
    local adapter=dofile('bloc-mediation.lua')
    local bridge={new=function(d) controls=d;return {list=function() return {} end,pending=function() return {} end,tick=function() end} end}
    local actual=dofile('agreement.lua').new({player=function() return 'me' end,save=state.save,
        relation=function() return 'vassal' end,turn=function() return 7 end})
    local isolated=groups.new({state={data={},save=function() end},player=function() return 'me' end,
        contacts=function() return {a=true,b=true} end,agreements=actual,now=function() return 7 end,
        ask=function() return true end,timeout=function() end})
    adapter.install({state={data={},save=function() end},cm={turn_number=function() return 7 end,
        get_local_faction_name=function() return 'me' end},chat=isolated,ruler={label_for=function(k) return k end}},bridge)
    local d={id=11,from='a',to='b',due=10,reason='same grievance',kind='war'}
    local id=controls.discuss(d);assert(id)
    assert(controls.discuss(d)==id and #isolated.list()==1,'Repeated opening reuses exact dispute id')
    d.id=12;assert(controls.discuss(d)~=id and #isolated.list()==2,'Distinct disputes never merge')
    local partial=assert(isolated.create('Interrupted setup',{'a','b'}))
    partial.internal_dispute_id=13;partial.internal_dispute_from='a';partial.internal_dispute_to='b'
    assert(actual.propose(partial,{dispute='Original grievance',payments={},diplomacy={},resolves_dispute=true}))
    local agreement=partial.agreement
    d.id=13
    assert(controls.discuss(d)==false,'Interrupted setup must not be reported as successfully opened')
    assert(partial.agreement==agreement and partial.agreement.revision==1 and #partial.messages==0,
        'Rejecting incomplete setup preserves the original placeholder and journal')
    partial.internal_dispute_revision=1
    assert(controls.discuss(d)==false,'Saved revision marker without initial audience seed remains incomplete')
    partial.agreement.decisions.a='accept'
    partial.agreement.terms.payments={{from='a',to='b',amount=100}}
    assert(controls.discuss(d)==false and partial.agreement.decisions.a=='accept'
        and partial.agreement.terms.payments[1].amount==100,'Incomplete setup cannot overwrite concrete terms or consent')
end
print('Group management: views, activity, metadata, archive safety and tombstones passed')
