import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { moviePack, readEntry } from '../mod-tools/pack.mjs';
import { addGiftPanel, giftListLayouts } from './gift-layout.mjs';
import { addConversationScroll, conversationLayouts } from './conversation-scroll-layout.mjs';
import { verifyMaskLayout } from '../changeling-diplomacy/mask-layout.mjs';
import { factionColours } from './faction-colours.mjs';

const stock = 'D:/Steam/steamapps/workshop/content/1142710/3808547073/talkhammer.pack';
const defaultOutput = fileURLToPath(new URL('./00_talkhammer_diplomacy_expansion.pack', import.meta.url));
const [base = stock, output = defaultOutput, mainBase = stock] = process.argv.slice(2);
const nativeUi = process.env.TWW3_UI_PACK || 'D:/Steam/steamapps/common/Total War WARHAMMER III/data/ui3.pack';
const palette = factionColours(process.env.TWW3_DB_PACK || 'D:/Steam/steamapps/common/Total War WARHAMMER III/data/db.pack');
const rulerPath = 'script\\talkhammer\\lib\\ruler.lua';
const mainPath = 'script\\talkhammer\\main.lua';
const layoutPath = 'ui\\talkhammer\\th_panel.twui.xml';
const pickerPath = 'script\\talkhammer\\lib\\gift_panel.lua';
const groupChatPath = 'script\\talkhammer\\lib\\group_chat.lua';
const groupPanelPath = 'script\\talkhammer\\lib\\group_panel.lua';
const jsonPath = 'script\\talkhammer\\lib\\json.lua';
const chroniclePath = 'script\\talkhammer\\lib\\chronicle.lua';
const russianPath = 'script\\talkhammer\\lib\\lang_ru.lua';
const source = readEntry(base, rulerPath).toString('utf8');
const module = (await readFile(new URL('./settlement-gifts.lua', import.meta.url), 'utf8')).trimEnd();
const influence = (await readFile(new URL('./vassal-influence.lua', import.meta.url), 'utf8')).trimEnd();
const natural = (await readFile(new URL('./natural-gifts.lua', import.meta.url), 'utf8')).trimEnd();
const services = await Promise.all([
  ['negotiation', 'negotiation.lua'],
  ['council', 'council-deadlines.lua'],
  ['military', 'military-tasks.lua'],
  ['conversational', 'conversational-envoys.lua'],
  ['gift_reactions', 'gift-reactions.lua'],
].map(async ([name, file]) =>
  'local ' + name + ' = (function()\n' + (await readFile(new URL('./' + file, import.meta.url), 'utf8')).trimEnd() + '\nend)()'));
const protectedOutput = (await readFile(new URL('./protected-output.lua', import.meta.url), 'utf8')).trimEnd();
const picker = await readFile(new URL('./gift-panel.lua', import.meta.url));
const groupChat = await readFile(new URL('./group-chat.lua', import.meta.url));
const groupPanel = await readFile(new URL('./group-panel.lua', import.meta.url));
const agreementModule = await readFile(new URL('./agreement.lua', import.meta.url));
const proseModule = await readFile(new URL('./dialogue-prose.lua', import.meta.url));
const internalDisputes = await readFile(new URL('./internal-disputes.lua', import.meta.url));
const blocMediation = await readFile(new URL('./bloc-mediation.lua', import.meta.url));
const mediationUi = await readFile(new URL('./mediation-ui.lua', import.meta.url));
const conversationScroll = await readFile(new URL('./conversation-scroll.lua', import.meta.url));
const playerLabels = await readFile(new URL('./player-labels.lua', import.meta.url));
const hostAudience = (await readFile(new URL('./host-audience.lua', import.meta.url), 'utf8')).trimEnd();
const giftChronicle = (await readFile(new URL('./gift-chronicle.lua', import.meta.url), 'utf8')).trimEnd();

function activate(text, pattern, replacement) {
  const matches = text.matchAll(new RegExp(pattern.source, pattern.flags.replace('g', '') + 'g'));
  assert.equal([...matches].length, 1, 'Expected one TalkHammer hook: ' + pattern.source);
  return text.replace(pattern, replacement);
}

let main = readEntry(mainBase, mainPath).toString('utf8');
main = activate(main, /^local function log\(msg\) if out then out\(TAG \.\. tostring\(msg\)\) end end$/m, `local safe_out, talkhammer_environment = (function()
${protectedOutput}
end)()(getfenv(1), function(why, message)
    local file = io.open("talkhammer_data/expansion.log", "a")
    if not file then return end
    file:write(os.date("%H:%M:%S"), " [", tostring(why), "] ", tostring(message), "\\n")
    file:close()
end)
local function log(msg) safe_out(TAG .. tostring(msg)) end
log("DIPLOMACY|Expansion test.41")`);
main = activate(main, /^or ui\.pending_moved\) then$/m,
  'or ui.pending_moved or (ui.needs_scroll_tick and ui.needs_scroll_tick())) then');
main = activate(main, /^local env_ok, env_why = pcall\(setfenv, chunk, getfenv\(1\)\)$/m,
  'local env_ok, env_why = pcall(setfenv, chunk, talkhammer_environment)');
if (main.includes('mask.install')) {
  main = activate(main, /^        if not ok then log\("MASK\|install failed: " \.\. tostring\(error\)\) end$/m, `$&
        if ok then
            ruler.expansion_mask_active = function()
                return (ruler.mask_preview_active and ruler.mask_preview_active())
                    or (cm:get_local_faction_name(true) == "wh3_dlc24_tze_the_deceivers"
                        and state.setting("changeling_mask_enabled", true))
            end
        end`);
}
main = activate(main, /^voices\.load\(function\(ok\)$/m, `local gift_picker, group_panel, diplomacy_chat, bloc_mediation_control
local player_labels=load_module("talkhammer/lib/player_labels.lua")
local labels=player_labels and player_labels.new({world=world,ruler=ruler,
    localise=function(key) return common.get_localised_string(key) end,
    language=function() return lang and lang.code end})
if ui then
    local prose=load_module("talkhammer/lib/dialogue_prose.lua")
    if prose then prose.install(ui) end
    local scrolling=load_module("talkhammer/lib/conversation_scroll.lua")
    if scrolling then scrolling.install({ui=ui,ruler=ruler,core=core,log=log,
        notify=function(event) common.call_context_command('UiMsg("'..event..'")') end,
        clean=function(text) return u8.clean(u8.fold_typography(prose and prose.clean(text) or text)) end,
        create=function(id,path,parent)
            local address=parent:CreateComponent(id,path)
            return address and UIComponent(address)
        end,
        blocked=function() return (gift_picker and gift_picker.is_active())
            or (ruler.mask_preview_active and ruler.mask_preview_active()) end}) end
    local module = load_module("talkhammer/lib/gift_panel.lua")
    if module then
        local ok, result = pcall(module.install, { ui = ui, ruler = ruler, core = core,
            labels = labels,
            cm = cm, state = state, fold = u8.fold, index_of = u8.index_of, log = log,
            create = function(id, path, parent)
                local address = parent:CreateComponent(id, path)
                return address and UIComponent(address)
            end,
            language = function() return lang and lang.code end })
        if ok then gift_picker = result else log("EXPANSION|picker failed: " .. tostring(result)) end
    end
    local groups = load_module("talkhammer/lib/group_chat.lua")
    local group_view = load_module("talkhammer/lib/group_panel.lua")
    if groups and group_view then
        local ok, result = pcall(function()
            local function language() return lang and lang.code end
            local function player() return cm:get_local_faction_name(true) end
            local chat = groups.install({cm=cm, core=core, state=state, ruler=ruler, world=world, p2=p2, json=json, labels=labels,
                chronicle=chronicle, agreement_module=load_module("talkhammer/lib/agreement.lua"),
                language=language, cut=u8.cut, changed=function(id) if group_panel then group_panel.changed(id) end end})
            diplomacy_chat=chat
            return group_view.install({ui=ui, core=core, ruler=ruler, state=state, chat=chat, language=language, labels=labels,
                player=player, fold=u8.fold, index_of=u8.index_of, name_of=ruler.label_for, log=log,
                region_name=chronicle and chronicle.pretty_region,
                faction_colours=load_module("talkhammer/lib/group_colours.lua"),
                can_open=function()
                    return not (gift_picker and gift_picker.is_active())
                        and not (ruler.mask_preview_active and ruler.mask_preview_active())
                        and not (ruler.awaiting and ruler.awaiting[ruler.counterpart])
                end})
        end)
        if ok then group_panel = result else log("EXPANSION|group panel failed: " .. tostring(result)) end
    end
end
do
    local disputes=load_module("talkhammer/lib/internal_disputes.lua")
    local mediation=load_module("talkhammer/lib/bloc_mediation.lua")
    local presentation=load_module("talkhammer/lib/mediation_ui.lua")
    if disputes and mediation and presentation then
        local present=presentation.new({ui=ui,ruler=ruler,player=function() return cm:get_local_faction_name(true) end,
            campaign=function() return state.data end,
            language=function() return lang and lang.code end,
            groups=function() return group_panel end,
            busy=function() return (gift_picker and gift_picker.is_active())
                or (ruler.mask_preview_active and ruler.mask_preview_active()) end})
        local ok,why=pcall(mediation.install,{cm=cm,core=core,state=state,world=world,ruler=ruler,labels=labels,
            actions=actions,parley=parley,vassals=vassals,chat=diplomacy_chat,
            language=function() return lang and lang.code end,cut=u8.cut,log=log,present=present,
            changed=function(id) if group_panel then group_panel.changed(id) end end},disputes)
        if ok then bloc_mediation_control=why else log("EXPANSION|bloc mediation failed: "..tostring(why)) end
    end
end
voices.load(function(ok)`);
main = activate(main, /^on_speak = function\(\)$/m,
  '$&\nif group_panel and group_panel.consume_speak() then return end\n'
  + 'if gift_picker and gift_picker.consume_speak() then\n'
  + '    if ruler.mask_trace_input then ruler.mask_trace_input("gift_search") end\n'
  + '    return\nend');
main = activate(main, /^events\.init\(\{$/m, `if chronicle and chronicle.is_settlement_gift_event then
    local handle_event = events.handle
    events.handle = function(name, context)
        if name == "RegionFactionChangeEvent" and chronicle.is_settlement_gift_event(context) then return end
        return handle_event(name, context)
    end
end
events.init({`);

let ruler = source;
// Remove the fight-audience hooks after upstream binds the spoken price to the actual host offer.
ruler = activate(ruler, /^function ruler\.accept_offer\(key, me, offer\)\r?\nme = me or ruler\.snapshot\(\)$/m, `$&
local host=ruler.expansion_host_audience()
if host.is_bound(offer) and not host.valid(key,me,offer) then
    state.clear_offer(key)
    return false, host.unavailable(), "host_audience_unavailable"
end`);
ruler = activate(ruler, /^function ruler\.why_short\(note, why\)$/m, `$&
if why=="host_audience_unavailable" then return note end`);
ruler = activate(ruler, /^if offer\.treaty == "send host" and armies and armies\.deliver_paid then$/m, `$&
local host=ruler.expansion_host_audience()
if host.is_bound(offer) and not host.valid(faction_key,me,offer) then
    local refund=give_back()
    local note=host.unavailable()
    state.clear_offer(faction_key)
    state.remember(faction_key,turn,note..refund,"note",{short=note})
    return false,nil
end`);
const reactionStart = ruler.indexOf('function ruler.react(reason, faction_key, event_name, opts)');
assert(reactionStart >= 0);
ruler = ruler.slice(0, reactionStart) + activate(ruler.slice(reactionStart), /^ruler\.counterpart = faction_key$/m, `$&
if event_name == "Audience" and opts.meta and opts.meta.kind == "fight" then
    local line=ruler.expansion_host_audience().offer(faction_key,me,opts.meta,them)
    state.faction(faction_key).subject_turn=me.turn
    add_transcript("event", faction_key .. " " .. tostring(reason))
    ruler.expansion_host_show(faction_key,me,line)
    return
end`);
const askStart = ruler.indexOf('local function ask(');
const askEnd = ruler.indexOf('response_format = response_schema(', askStart);
assert(askEnd > askStart);
let ask = ruler.slice(askStart, askEnd);
ask = activate(ask, /^local function ask\(([^\r\n]+)\)$/m,
  (_line, args) => 'local diplomacy_expansion\nlocal function ask(' + args + ', expansion_proposal, conversation_request)');
ask = activate(ask, /^(\.\. language_rule)$/m,
  '$1\n.. diplomacy_expansion.prompt(expansion_proposal)\n.. (player_dialogue and diplomacy_expansion.context(speaker_key, expansion_proposal) or "")');
ruler = ruler.slice(0, askStart) + ask + ruler.slice(askEnd);
ruler = activate(ruler, /^response_format = (response_schema\([^)\r\n]*\)),$/m,
  (_line, schema) => 'response_format = diplomacy_expansion.schema(' + schema + ', expansion_proposal),');
ruler = activate(ruler,/^p2\.post\("\/chat\/completions", request, function\(err, res\)$/m,
  `$&
if conversation_request and not diplomacy_expansion.current_conversation(conversation_request) then
    if conversation_request.campaign==state.data and ruler.expansion_pending_dialogue
        and ruler.expansion_pending_dialogue[speaker_key]==conversation_request then
        ruler.awaiting[speaker_key]=nil
        ruler.expansion_pending_dialogue[speaker_key]=nil
    end
    return
end`);

const talkStart = ruler.indexOf('function ruler.talk_to(faction_key, text)');
const talkEnd = ruler.indexOf('function ruler.take_turn(trigger)', talkStart);
assert(talkStart >= 0 && talkEnd > talkStart);
let talk = ruler.slice(talkStart, talkEnd);
talk = activate(talk, /^function ruler\.talk_to\(faction_key, text\)$/m, 'function ruler.talk_to(faction_key, text, selection)');
talk = activate(talk, /^ruler\.awaiting\[faction_key\] = os\.clock\(\)$/m, `if not selection then
    local host=ruler.expansion_host_audience()
    local standing=state.offer and state.offer(faction_key,me.turn)
    local previous=standing or state.faction(faction_key).offer
    if host.is_bound(previous) then
        local words=table.concat(u8.words(text)," ")
        local reject=words=="нет" or words=="отказываюсь" or words=="no" or words=="i decline"
        local accept=ruler.plain_yes(text) or words=="да хочу мы договорились" or words=="да хочу"
        if reject or accept then
            ruler.counterpart=faction_key
            add_transcript("you",text)
            state.remember(faction_key,me.turn,text,"you")
            local line
            if not standing then
                line=host.unavailable()
            elseif reject then
                ruler.settle(faction_key,false,me)
                line=host.declined()
            elseif standing.amount==0 then
                local agreed=ruler.settle(faction_key,true,me)
                line=agreed and host.sent() or host.unavailable()
            else
                line=host.reminder(standing)
            end
            ruler.expansion_host_show(faction_key,me,line)
            return
        end
    end
    local ok, handled = pcall(diplomacy_expansion.handle, faction_key, text, me.key, me.turn)
    if not ok then
        log("EXPANSION|order failed: " .. tostring(handled))
        ruler.last_error = T("note.no_answer", "No answer - say it again")
        return
    end
    if handled then ruler.publish_status(nil, { activity = "idle" }); return end
end
local prepared, expansion_proposal, expansion_error = pcall(diplomacy_expansion.prepare, faction_key, text, me.key, me.turn, selection)
if not prepared then
    log("EXPANSION|prepare failed: " .. tostring(expansion_proposal))
    expansion_error = TALKHAMMER_LANG and TALKHAMMER_LANG.code == "ru"
        and "Не удалось проверить условия сделки. Подробности в журнале TalkHammer."
        or "The proposal could not be checked. See the TalkHammer log."
end
local conversation_request
if expansion_proposal or expansion_error then
    diplomacy_expansion.cancel_conversation(faction_key)
else
    conversation_request=diplomacy_expansion.prepare_conversation(faction_key,text,me.key,me.turn)
end
if expansion_error then
    log("EXPANSION|" .. tostring(expansion_error))
    state.remember(faction_key, me.turn, expansion_error, "note", { short = expansion_error })
    ruler.show_conversation(faction_key)
    ruler.publish_status(nil, { activity = expansion_error })
    return
end
ruler.awaiting[faction_key] = os.clock()
ruler.expansion_pending_dialogue=ruler.expansion_pending_dialogue or {}
ruler.expansion_pending_dialogue[faction_key]=conversation_request`);
talk = activate(talk, /^deliver\(faction_key, them, decision\)$/m, `if expansion_proposal then
    log("EXPANSION|reply for " .. faction_key .. " gift=" .. tostring(decision.gift_agreed)
        .. " confederation=" .. tostring(decision.influence_agreed))
    return diplomacy_expansion.finish(expansion_proposal, decision)
end
if diplomacy_expansion.finish_conversation(conversation_request,decision) then
    ruler.awaiting[faction_key]=nil
    ruler.publish_status(nil,diplomacy_expansion.conversation_status(faction_key))
    return
end
local standing=state.offer and state.offer(faction_key,me.turn)
local host=ruler.expansion_host_audience()
if host.is_bound(standing) and (decision.army_order and decision.army_order~="" or decision.army_cancel==true
    or decision.action=="turn_against" or decision.action=="counter_offer" or decision.claims_deal==true
    or decision.answer=="accept" or (tonumber(decision.paid) or 0)>0) then
    ruler.expansion_host_show(faction_key,me,host.reminder(standing))
    return
end
deliver(faction_key, them, decision)`);
talk = activate(talk, /^end, text([^\r\n]*)\)$/m,
  (_line, args) => 'end, text' + args + ', expansion_proposal, conversation_request)');
ruler = ruler.slice(0, talkStart) + talk + ruler.slice(talkEnd);

ruler = activate(ruler, /^if ok then subject, subject_meta = got, meta$/m, `$&
if type(subject_meta)=="table" and subject_meta.kind=="fight" then subject,subject_meta=nil,nil end`);

ruler = activate(ruler, /^ok, note, why_code = ruler\.settle\(key, true, me\)$/m,
  'ok, note, why_code = ruler.settle(key, true, me, spec.expansion and spec.print or nil)');

ruler = activate(ruler, /^return ruler\s*$/m, () => `do
local create_host_audience = (function()
${hostAudience}
end)()
function ruler.expansion_host_audience()
    return create_host_audience({cm=cm,armies=armies,state=state,actions=actions,
        regard=function(key,them,me)
            return disposition and disposition.score(key,me.key,them,me,state.faction(key)) or 0
        end,
        region_label=function(key)
            local loc_key="regions_onscreen_"..key
            local value=common.get_localised_string(loc_key)
            if value and value~="" and value~=loc_key then return value end
            return TALKHAMMER_LANG and TALKHAMMER_LANG.code=="ru" and "вражеское поселение" or "the enemy settlement"
        end,
        russian=function() return TALKHAMMER_LANG and TALKHAMMER_LANG.code=="ru" end})
end
function ruler.expansion_host_show(key,me,line)
    add_transcript(key,line)
    state.remember(key,me.turn,line,"ruler")
    state.save()
    log("HOST_AUDIENCE|"..key.." "..line)
    if ui then ruler.show_conversation(key) end
    ruler.publish_status(me,{activity="idle"})
end
local expansion = (function()
${module}
end)()
local influence = (function()
${influence}
end)()
local natural = (function()
${natural}
end)()
${services.join('\n')}
local function ask_envoy(key, prompt, reply, correspondence)
    if not p2 or not p2.post or not p2.strict_format then return false end
    local language = TALKHAMMER_LANG and TALKHAMMER_LANG.code == "ru" and "Russian" or "the current interface language"
    local profile = state.character_of and state.character_of(key)
    local recent
    if correspondence and chronicle and chronicle.text then
        local ok, text = pcall(chronicle.text, key)
        if ok and type(text) == "string" and text ~= "" then recent = text end
    end
    local snapshot = ruler.snapshot(key)
    local player = cm:get_local_faction_name(true)
    local preferences = type(slaanesh_stage) == "function" and slaanesh_stage(cm, json, log, key) or nil
    local campaign, turn = state.data, cm:turn_number()
    local request = {
        messages = {
            { role = "system", content = "You are " .. ruler.identity(key) .. " in the Warhammer Fantasy Old World."
                .. " Answer in " .. language .. ", in character. Your reply represents only your own faction."
                .. " Express conditions or refusal honestly. No deal or war has happened just because you answer."
                .. (type(profile) == "string" and "\\n" .. profile or "")
                .. (snapshot and snapshot.ok and "\\n" .. ruler.describe(snapshot, player) or "")
                .. (recent and "\\nConfirmed campaign events:\\n" .. recent or "")
                .. (preferences and not prompt:match("Confederation:") and "\\n" .. preferences or "")
                .. "\\nReturn one short line, a verdict of accept/decline/counter, and an integer gold amount."
                .. " Only a permitted exact gold payment belongs in gold. Otherwise set gold to zero." },
            { role = "user", content = prompt },
        },
        response_format = p2.strict_format("court_reply", {
            type = "object", properties = {
                line = {type = "string"}, verdict = {type = "string", enum = {"accept", "decline", "counter"}},
                gold = {type = "integer"},
            },
            required = {"line", "verdict", "gold"}, additionalProperties = false,
        }),
    }
    local replied
    local function finish(line, decision)
        if replied then return end
        replied = true
        reply(line, decision)
    end
    local id = p2.post("/chat/completions", request, function(err, response)
        if campaign ~= state.data or turn ~= cm:turn_number() then return finish() end
        local choice = response and response.choices and response.choices[1]
        local content = choice and choice.message and choice.message.content
        if err or type(content) ~= "string" then return finish() end
        local decision = json.decode(content)
        if type(decision) ~= "table" or type(decision.line) ~= "string" or decision.line == ""
            or type(decision.gold) ~= "number" or decision.gold < 0 or decision.gold ~= math.floor(decision.gold)
            or (decision.verdict ~= "accept" and decision.verdict ~= "decline" and decision.verdict ~= "counter") then
            return finish()
        end
        finish(decision.line, decision)
    end)
    return id ~= nil or replied == true
end
local init = ruler.init
ruler.init = function(deps)
    init(deps)
    diplomacy_expansion = expansion.install({
        cm = cm, core = core, ruler = ruler, state = state, world = world, actions = actions, chronicle = chronicle,
        influence = influence, natural = natural, negotiation = negotiation, council = council, military = military,
        conversational=conversational,reactions=gift_reactions,json=json,
        ask_envoy = ask_envoy,
        is_open = function()
            local frame = ui and (ui.frame or ui.panel)
            return frame and ui.mode == "talk" and frame:Visible()
        end,
        localise = function(key) return common.get_localised_string(key) end,
        fold = u8.fold, words = u8.words, stem = u8.ru_stem,
        language = function() return TALKHAMMER_LANG and TALKHAMMER_LANG.code end,
        transcript = add_transcript,
        speak = function(key, line)
            if not (p2 and p2.speak) then return end
            local voice = ruler.voice_id
            if not voice and voices then
                local ok, assigned = pcall(voices.for_faction, key)
                if ok then voice = assigned end
            end
            pcall(p2.speak, line, voice)
        end,
    })
end
end

return ruler
`);

const layout = addConversationScroll(addGiftPanel(readEntry(mainBase, layoutPath).toString('utf8')));
verifyMaskLayout(layout);
const giftList = giftListLayouts(readEntry(nativeUi, 'ui\\templates\\listview.twui.xml').toString('utf8'));
const historyList = conversationLayouts(readEntry(nativeUi, 'ui\\templates\\listview.twui.xml').toString('utf8'));
let chronicle = readEntry(stock, chroniclePath).toString('utf8');
chronicle = activate(chronicle, /^chronicle\.pretty_region = function\(key\) return pretty_region\(key\) end$/m, `$&

local gift_chronicle = (function()
${giftChronicle}
end)()
local function gift_place(key)
    local loc_key = "regions_onscreen_" .. key
    local name = common and common.get_localised_string(loc_key)
    if type(name) == "string" and name ~= "" and name ~= loc_key then return name end
    return pretty_region(key)
end`);
chronicle = activate(chronicle, /^local UNCAPPED = \{ death = true,/m,
  'local UNCAPPED = { settlement_agreement = true, settlement_gift = true, death = true,');
chronicle = activate(chronicle, /^if e\.k == "region" then\r?\nif b ~= "" and r then[^\n]*\nif r then[^\n]*\nreturn TS\("chron\.region_any"[^\n]*$/m,
  `if e.k == "settlement_agreement" then
    x.r = gift_place(e.r)
    return TS("chron.settlement_agreement", "{a} transferred {r} to {b} under a group agreement", x)
elseif e.k == "settlement_gift" then
    x.r = gift_place(e.r)
    return TS("chron.settlement_gift", "{a} voluntarily gave the settlement of {r} to {b} as a diplomatic gift", x)
elseif e.k == "region" then
    if b ~= "" and r then return TS("chron.region_from", "Ownership of {r} passed from {b} to {a}", x) end
    if r then return TS("chron.region", "{a} became the owner of {r}", x) end
    return TS("chron.region_any", "{a} became the owner of a province", x)`);
chronicle = activate(chronicle, /^if lost > 0 and gained == 0 then[\s\S]*?\.\. window \.\. " - the war is even"\r?\nend$/m,
  `if gained == 0 then return "has lost " .. provinces(lost) .. " in the last " .. window end
if lost == 0 then return "has gained " .. provinces(gained) .. " in the last " .. window end
return "has gained " .. provinces(gained) .. " and lost " .. provinces(lost) .. " in the last " .. window
end`);
chronicle = activate(chronicle, /^reputation = deps\.reputation$/m, `$&
gift_chronicle.install(chronicle, state, world, cm, gift_place)
function chronicle.is_settlement_gift_event(context)
    local region, owner
    pcall(function()
        region = context:region():name()
        owner = context:region():owning_faction():name()
    end)
    if not region or not owner then return false end
    return chronicle.is_settlement_gift_change(region, faction_key_of(context, "previous_faction"), owner)
end`);
chronicle = activate(chronicle, /^if new_owner then\r?\nchronicle\.add\("region", new_owner, previous, region_key\)$/m,
  'if new_owner and not chronicle.is_settlement_gift_change(region_key, previous, new_owner) then\n'
  + 'chronicle.add("region", new_owner, previous, region_key)');
let russian = readEntry(stock, russianPath).toString('utf8');
for (const [key, translated] of [
  ['region', 'Фракция {a} стала владельцем поселения {r}'],
  ['region_any', 'Фракция {a} получила новое поселение'],
  ['region_from', 'Поселение {r} перешло от фракции {b} к фракции {a}'],
]) {
  russian = activate(russian, new RegExp('^\\["chron\\.' + key + '"\\] = .*,$', 'm'),
    `["chron.${key}"] = "${translated}",`);
}
russian = activate(russian, /^\["chron\.region_from"\] = .*,$/m,
  '$&\n["chron.settlement_gift"] = "Фракция {a} добровольно передала поселение {r} в дар фракции {b}",\n["chron.settlement_agreement"] = "Фракция {a} передала поселение {r} фракции {b} по групповому соглашению",');
let json = readEntry(stock, jsonPath).toString('utf8');
json = activate(json, /^local SUB = string\.sub$/m, 'local SUB = byte_sub');
json = activate(json, /^SUB = has_high\(s\) and byte_sub or string\.sub\r?\n/m, '');
json = activate(json, /NUM_CHARS\[string\.sub\(chars, k, k\)\]/, 'NUM_CHARS[byte_sub(chars, k, k)]');
json = activate(json, /elseif c == "-" or \(c >= "0" and c <= "9"\) then return parse_number\(s, i\)/,
  'elseif c == "-" or c:match("^%d$") then return parse_number(s, i)');
const entries = new Map([
  [mainPath, Buffer.from(main, 'utf8')], [rulerPath, Buffer.from(ruler, 'utf8')],
  [layoutPath, Buffer.from(layout, 'utf8')], [pickerPath, picker], [jsonPath, Buffer.from(json, 'utf8')],
  ['ui\\talkhammer\\th_gift_list.twui.xml', Buffer.from(giftList.list)],
  ['ui\\talkhammer\\th_gift_row.twui.xml', Buffer.from(giftList.row)],
  ['ui\\talkhammer\\th_history_list.twui.xml', Buffer.from(historyList.list)],
  ['ui\\talkhammer\\th_history_entry.twui.xml', Buffer.from(historyList.row)],
  [groupChatPath, groupChat], [groupPanelPath, groupPanel],
  ['script\\talkhammer\\lib\\agreement.lua', agreementModule],
  ['script\\talkhammer\\lib\\dialogue_prose.lua', proseModule],
  ['script\\talkhammer\\lib\\internal_disputes.lua', internalDisputes],
  ['script\\talkhammer\\lib\\bloc_mediation.lua', blocMediation],
  ['script\\talkhammer\\lib\\mediation_ui.lua', mediationUi],
  ['script\\talkhammer\\lib\\conversation_scroll.lua', conversationScroll],
  ['script\\talkhammer\\lib\\player_labels.lua', playerLabels],
  ['script\\talkhammer\\lib\\group_colours.lua', palette.lua],
  ['db\\ui_colours_tables\\talkhammer_group_speakers', palette.table],
  [chroniclePath, Buffer.from(chronicle, 'utf8')], [russianPath, Buffer.from(russian, 'utf8')],
]);
const pack = moviePack(entries);
pack.writeUInt32LE(3, 4); // Selectable Mod pack.
await writeFile(output, pack);
for (const [path, content] of entries) assert.deepEqual(readEntry(output, path), content);
console.log(output);
console.log('SHA256', createHash('sha256').update(pack).digest('hex'));
