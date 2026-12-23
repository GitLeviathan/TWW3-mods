// Catches a package with missing executable/UI assets, accidental heroes in the
// collection, or entries that register a second release action in the prison.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {readEntry} from '../mod-tools/pack.mjs';
import {decode,index} from './data.mjs';
import {lordRewards} from './lord-bonus-data.mjs';
import {interceptionText} from './interception-text.mjs';
const root=new URL('./',import.meta.url);
const file=new URL('eltharion_eternal_prison.pack',root);
const manifest=JSON.parse(readFileSync(new URL('.build-cache/manifest.json',root)));
assert.equal(manifest.version,'test.30');
assert(!manifest.entries.some(n=>n.endsWith('\\tabs.twui.xml')),'top navigation tabs must be absent');
assert(!manifest.entries.some(n=>n.endsWith('\\open.twui.xml')),'standalone launcher must be absent');
assert(!manifest.entries.includes('ui\\campaign ui\\dungeon_of_athel_tamarha.twui.xml'),'native prison layout must not be overwritten');
assert(manifest.catalog.length>50,'full legendary-lord catalog missing');
assert(manifest.catalog.some(r=>r.key==='wh2_main_def_malekith'));
assert(!manifest.catalog.some(r=>['wh2_dlc15_hef_eltharion','wh2_dlc16_wef_ariel','wh3_dlc29_vmp_krell'].includes(r.key)));
assert(manifest.catalog.every(r=>r.race&&r.unit&&r.category==='legendary_lords'));
assert.equal(new Set(manifest.catalog.map(r=>r.key)).size,manifest.catalog.length);
assert.equal(manifest.catalog.filter(r=>r.key.startsWith('wh3_main_dae_daemon_prince')).length,1);
assert(manifest.catalog.some(r=>r.key==='wh3_main_dae_daemon_prince'&&r.race==='wh3_main_sc_dae_daemons'));
assert.equal(manifest.catalog.find(r=>r.key==='wh3_dlc26_kho_skulltaker').race,'wh3_main_sc_kho_khorne');
assert.equal(manifest.catalog.find(r=>r.key==='wh3_dlc20_kho_valkia').race,'wh3_main_sc_kho_khorne');
assert.equal(manifest.catalog.find(r=>r.key==='wh_dlc01_chs_prince_sigvald').race,'wh_main_sc_chs_chaos');
assert(!manifest.catalog.some(r=>r.key==='vco_wh_main_chs_archaon'));
assert(!manifest.catalog.some(r=>/malus_darkblade_mp|grimgor_ironhide_quest_battle|skin_wolf_werekin_chieftain/.test(r.key)));
assert(manifest.catalog.some(r=>r.key==='wh3_dlc23_chd_astragoth'));
assert(manifest.catalog.filter(r=>!r.portrait.includes('build_slot_empty')).length>80,'portraits are not resolved');
for(const name of ['script\\campaign\\mod\\codex_eltharion_eternal_prison.lua',
    'ui\\campaign ui\\codex_eltharion_prison\\panel.twui.xml',
    'ui\\campaign ui\\codex_eltharion_prison\\panel_compact.twui.xml',
    'ui\\campaign ui\\codex_eltharion_prison\\entry.twui.xml']){
    assert(readEntry(file,name).length>20,name);
}
const packaged=index(file);
function interceptionTable(name) {
    const entry=packaged.find(e=>e.name===`db\\${name}_tables\\codex_epr_interception`);
    assert(entry,`Missing interception table ${name}`);
    return decode(entry,name);
}
const missions=interceptionTable('missions');
const battles=interceptionTable('battle_set_pieces');
const armies=interceptionTable('battle_set_piece_armies');
const battleArmies=interceptionTable('battle_set_piece_armies_junctions');
const generals=interceptionTable('battle_set_piece_armies_characters');
const armyGenerals=interceptionTable('battle_set_piece_armies_characters_junctions');
const escorts=interceptionTable('battle_set_piece_armies_units');
const armyEscorts=interceptionTable('battle_set_piece_armies_units_junctions');
const objective=interceptionTable('scripted_objectives')[0];
const questLoc=readEntry(file,'text\\db\\codex_epr_interception.loc');
const questText=new Map();
let locOffset=14;
function readLocField(){
    const length=questLoc.readUInt16LE(locOffset);
    locOffset+=2;
    const value=questLoc.toString('utf16le',locOffset,locOffset+length*2);
    locOffset+=length*2;
    return value;
}
for(let i=0;i<questLoc.readUInt32LE(10);i++){
    const key=readLocField();
    assert(!questText.has(key));
    questText.set(key,readLocField());
    locOffset++; // tooltip flag
}
assert.equal(locOffset,questLoc.length);
assert(questText.get(`scripted_objectives_localised_text_${objective.key}`));
assert.deepEqual(Object.keys(interceptionText).sort(),Object.keys(manifest.interceptions).sort());
assert.equal(missions.length,112);
assert.equal(new Set(missions.map(r=>r.key)).size,missions.length);
for(const field of ['localised_title','localised_description','localised_mission_completed_text']){
    assert.equal(new Set(missions.map(r=>r[field])).size,missions.length,`Repeated quest field ${field}`);
    for(const mission of missions){
        assert(mission[field] && questText.get(`missions_${field}_${mission.key}`)===mission[field],`Missing ${field} for ${mission.key}`);
    }
}
assert.equal(manifest.interceptions.wh3_main_sla_nkari.faction,'wh3_main_sla_seducers_of_slaanesh');
for (const [subtype,record] of Object.entries(manifest.interceptions)) {
    const mission=missions.find(r=>r.key===record.mission);
    assert(mission?.mission_type==='FIGHT_SET_PIECE_BATTLE' && mission.quest_mission &&
        mission.quest_character===null && !mission.can_be_manually_cancelled && mission.location_x>0 && mission.location_y>0);
    const [title,briefing,report]=interceptionText[subtype];
    assert(mission.localised_title.endsWith(title) && mission.localised_description.startsWith(briefing));
    assert.equal(mission.localised_mission_completed_text,report);
    const battle=battles.find(r=>r.battle_name===mission.set_piece_battle);
    assert(battle?.teleport_cost===0 && !battle.can_autoresolve_in_campaign);
    assert.equal(questText.get(`battle_set_pieces_localised_name_${battle.battle_name}`),title);
    assert.equal(questText.get(`battle_set_pieces_localised_description_${battle.battle_name}`),briefing);
    const battleArmyNames=new Set(battleArmies.filter(r=>r.battle_name===battle.battle_name).map(r=>r.army_name));
    const roster=armies.filter(r=>battleArmyNames.has(r.army_name));
    assert.equal(roster.length,2);
    assert(roster.some(r=>r.is_frontend_player_army && r.faction==='wh2_main_hef_yvresse'));
    const enemy=roster.find(r=>r.is_primary_army && !r.is_frontend_player_army);
    assert(enemy && /_qb\d*$/.test(enemy.faction));
    const general=generals.find(r=>r.character_name===armyGenerals.find(a=>a.army_name===enemy.army_name)?.character_name);
    assert.equal(general?.agent_subtype,subtype);
    assert.equal(general.unit_type,manifest.catalog.find(r=>r.key===subtype).unit);
    const units=armyEscorts.filter(r=>r.army_name===enemy.army_name);
    assert(units.every(r=>escorts.some(e=>e.unit_name===r.unit_name)));
    assert.equal(units.reduce((sum,r)=>sum+r.number_of_unit,0),10);
    const battleScript=readEntry(file,battle.battle_script.replaceAll('/','\\')).toString('utf8');
    assert(battleScript.includes(objective.key) && battleScript.includes('complete_objective_on_message'));
}
assert(interceptionTable('pooled_resource_factor_junctions').some(r=>r.resource==='wardens_supply' && r.factor==='codex_epr_interception'));
assert(!packaged.some(entry=>/\\(?:bonus_hud|bonus_popup|hud_campaign_resource_bar_default)\.twui\.xml$/.test(entry.name)));
for (const table of ['campaign_prison_actions','campaign_group_campaign_prison_actions','campaign_groups',
                     'campaign_group_members','campaign_group_member_criteria_factions']) {
    assert(!packaged.some(entry=>entry.name.startsWith(`db\\${table}_tables\\`)),
        `Adding a prison action in ${table} can break the native prison UI`);
}
const source = readEntry(file,'script\\campaign\\mod\\codex_eltharion_eternal_prison.lua').toString('utf8');
assert(source.includes('action="wh2_dlc15_prison_action_indoctrinate"'));
function rewards(table){
    const entry=packaged.find(entry=>entry.name===`db\\${table}_tables\\codex_epr_race_rewards`);
    assert(entry,`Missing racial bonuses table ${table}`);
    return decode(entry,table);
}
const stat=rewards('effect_bonus_value_ids_unit_sets');
const factionBundles=rewards('effect_bundles').filter(row=>row.bundle_target==='faction');
assert.deepEqual(factionBundles.filter(row=>row.is_global_effect).map(row=>[row.key,row.ui_icon]),
    [['codex_epr_reward_summary','vortex_hef_5.png']]);
assert(factionBundles.some(row=>row.key==='codex_epr_racial_rewards'&&row.priority===0));
const summaries=rewards('effects').filter(row=>row.effect.startsWith('codex_epr_tooltip_'));
assert(summaries.length>=50&&summaries.every(row=>row.priority>0));
assert(!stat.some(row=>row.effect.startsWith('codex_epr_tooltip_')));
const summaryLoc=readEntry(file,'text\\db\\codex_epr_reward_summary.loc');
assert.equal(summaryLoc.readUInt32LE(10),summaries.length+3);
assert(summaryLoc.includes(Buffer.from('Гномы · %+n% к стоимости строительства','utf16le')));
assert(summaryLoc.includes(Buffer.from('Пленники погибших фракций','utf16le')));
assert(rewards('pooled_resource_factors').some(r=>r.key==='codex_epr_lost_prisoner'&&!r.is_hidden));
assert(rewards('pooled_resource_factor_junctions').some(r=>r.resource==='wardens_supply'&&r.factor==='codex_epr_lost_prisoner'));
assert(stat.some(r=>r.effect==='codex_epr_cavalry_upkeep'&&r.unit_set==='codex_epr_cavalry'&&r.bonus_value_id==='upkeep_mod'));
assert(stat.some(r=>r.effect==='codex_epr_large_mass'&&r.unit_set==='codex_epr_large'&&r.bonus_value_id==='unit_mass_percentage_mod'));
assert(rewards('effect_bonus_value_attrition_record_junctions').some(r=>r.effect==='codex_epr_vampire_immunity'&&r.attrition_record==='vampire_territory'&&r.bonus_value_id==='immunity'));
assert(rewards('effect_bonus_value_special_ability_group_junctions').some(r=>r.effect==='codex_epr_spell_cost'&&r.special_ability_group==='wh3_main_lore_tzeentch_upgraded'));
assert(rewards('effect_bundles_to_effects_junctions').some(r=>r.effect_bundle_key==='codex_epr_victory_movement'&&r.value===10));
assert(rewards('army_special_abilities').some(r=>r.army_special_ability==='codex_epr_banishment'&&r.unit_special_ability==='wh3_main_spell_bound_banishment'));
assert.equal(Object.keys(lordRewards).length,112);
assert.equal(Object.values(lordRewards).filter(r=>r.stat==='ward').length,7);
const wardEffects=stat.filter(r=>r.effect.startsWith('codex_epr_mw_')&&r.bonus_value_id==='unit_damage_resistance_all_mod');
assert.deepEqual(wardEffects.map(r=>r.unit_set).sort(),[
    'codex_epr_mw_faith','codex_epr_mw_knights','codex_epr_mw_spire','wh2_dlc15_mistwalkers',
]);
assert(source.includes('["wh2_dlc15_skill_innate_hef_archmage_army_3_dampener"]=15'));
assert.equal(lordRewards.wh_main_brt_louen_leoncouer.value,15);
assert.equal(lordRewards.wh2_dlc10_hef_alith_anar.value,15);
assert.equal(lordRewards.wh3_dlc23_chd_zhatan.value,-8);
assert(stat.some(r=>r.effect==='codex_epr_mw_all_experience'&&r.unit_set==='wh2_dlc15_mistwalkers'&&r.bonus_value_id==='xp_gain_rate_mod'));
const abilities=rewards('unit_set_unit_ability_junctions').filter(r=>r.key.startsWith('codex_epr_mw_'));
assert.equal(abilities.length,14);
assert.equal(new Set(abilities.map(r=>r.unit_ability)).size,14);
assert(!abilities.some(r=>r.unit_ability==='wh2_dlc15_lord_passive_best_of_da_best'));
const targetSets=new Set(abilities.map(r=>r.unit_set));
assert.equal(targetSets.size,5);
for(const set of targetSets) {
    assert.equal(abilities.filter(r=>r.unit_set===set).length,set==='codex_epr_mw_faith'?2:3);
    const records=rewards('unit_set_to_unit_junctions').filter(r=>r.unit_set===set);
    assert.equal(records.length,1);
    assert.match(records[0].unit_record,/^wh2_dlc15_hef_inf_mistwalkers_/);
}
assert(rewards('unit_set_unit_attribute_junctions').some(r=>
    r.key==='codex_epr_mw_faith_stalk'&&r.unit_set==='codex_epr_mw_faith'&&r.unit_attribute==='stalk'));
assert.deepEqual(rewards('unit_set_unit_attribute_junctions')
    .filter(r=>r.unit_set==='codex_epr_mw_faith'&&r.key.startsWith('codex_epr_mw_faith_charge_'))
    .map(r=>r.unit_attribute).sort(),['charge_defense','charge_reflection']);
assert.deepEqual(rewards('effect_bundles_to_effects_junctions').filter(r=>r.effect_bundle_key==='codex_epr_eltharion_vanguard'),[{
    effect_bundle_key:'codex_epr_eltharion_vanguard',
    effect_key:'wh2_dlc16_effect_force_enable_attribute_guerrilla_deployment_all',
    effect_scope:'force_to_force_own',value:1,advancement_stage:'start_turn_completed',
}]);
console.log(`PASS: package, native RELEASE action and ${manifest.catalog.length} legendary lords`);
