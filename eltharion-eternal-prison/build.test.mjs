// Catches a package with missing executable/UI assets, accidental heroes in the
// collection, or a transfer that kills/rewards instead of only releasing a slot.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {readEntry} from '../mod-tools/pack.mjs';
import {decode,index} from './data.mjs';
import {lordRewards} from './lord-bonus-data.mjs';
const root=new URL('./',import.meta.url);
const file=new URL('eltharion_eternal_prison.pack',root);
const manifest=JSON.parse(readFileSync(new URL('.build-cache/manifest.json',root)));
assert.equal(manifest.version,'0.1.0-test.15');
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
    'ui\\campaign ui\\codex_eltharion_prison\\entry.twui.xml',
    'ui\\campaign ui\\codex_eltharion_prison\\bonus_hud.twui.xml',
    'ui\\campaign ui\\codex_eltharion_prison\\bonus_popup.twui.xml',
    'db\\campaign_prison_actions_tables\\codex_eltharion_eternal_transfer']){
    assert(readEntry(file,name).length>20,name);
}
const row=readEntry(file,'db\\campaign_prison_actions_tables\\codex_eltharion_eternal_transfer');
let p=0;assert.equal(row.readUInt32LE(p),0xfffefdfc);p+=4;
assert.equal(row.readUInt32LE(p),1);p+=4;assert.equal(row[p++],1);assert.equal(row.readUInt32LE(p),1);p+=4;
function str(){const n=row.readUInt16LE(p);p+=2;const s=row.toString('utf8',p,p+n);p+=n;return s;}
assert.equal(str(),'codex_eltharion_eternal_transfer');assert.equal(str(),'RELEASE');
assert.equal(row[p++],0);assert.equal(row[p++],0);assert.equal(row.readInt32LE(p),9999999);p+=4;
assert.equal(row[p++],0);assert.equal(p,row.length);
const packaged=index(file);
const transferKey='codex_eltharion_eternal_transfer';
for (const [table,expected] of [
    ['campaign_groups',{id:transferKey}],
    ['campaign_group_members',{group:transferKey,id:transferKey,priority:0}],
    ['campaign_group_member_criteria_factions',{faction:'wh2_main_hef_yvresse',member:transferKey,context:'ACTOR'}],
    ['campaign_group_campaign_prison_actions',{campaign_group:transferKey,prison_action:transferKey}],
]) {
    const registration=packaged.find(entry=>entry.name===`db\\${table}_tables\\${transferKey}`);
    assert(registration,`Missing prison action registration in ${table}`);
    assert.deepEqual(decode(registration,table),[expected]);
}
function rewards(table){
    const entry=packaged.find(entry=>entry.name===`db\\${table}_tables\\codex_epr_race_rewards`);
    assert(entry,`Missing racial bonuses table ${table}`);
    return decode(entry,table);
}
const stat=rewards('effect_bonus_value_ids_unit_sets');
assert(stat.some(r=>r.effect==='codex_epr_cavalry_upkeep'&&r.unit_set==='codex_epr_cavalry'&&r.bonus_value_id==='upkeep_mod'));
assert(stat.some(r=>r.effect==='codex_epr_large_mass'&&r.unit_set==='codex_epr_large'&&r.bonus_value_id==='unit_mass_percentage_mod'));
assert(rewards('effect_bonus_value_attrition_record_junctions').some(r=>r.effect==='codex_epr_vampire_immunity'&&r.attrition_record==='vampire_territory'&&r.bonus_value_id==='immunity'));
assert(rewards('effect_bonus_value_special_ability_group_junctions').some(r=>r.effect==='codex_epr_spell_cost'&&r.special_ability_group==='wh3_main_lore_tzeentch_upgraded'));
assert(rewards('effect_bundles_to_effects_junctions').some(r=>r.effect_bundle_key==='codex_epr_victory_movement'&&r.value===10));
assert(rewards('army_special_abilities').some(r=>r.army_special_ability==='codex_epr_banishment'&&r.unit_special_ability==='wh3_main_spell_bound_banishment'));
assert.equal(Object.keys(lordRewards).length,112);
assert.equal(Object.values(lordRewards).filter(r=>r.stat==='health').length,7);
assert.equal(lordRewards.wh_main_brt_louen_leoncouer.value,15);
assert.equal(lordRewards.wh2_dlc10_hef_alith_anar.value,15);
assert.equal(lordRewards.wh3_dlc23_chd_zhatan.value,-8);
assert(stat.some(r=>r.effect==='codex_epr_mw_all_experience'&&r.unit_set==='wh2_dlc15_mistwalkers'&&r.bonus_value_id==='xp_gain_rate_mod'));
const abilities=rewards('unit_set_unit_ability_junctions').filter(r=>r.key.startsWith('codex_epr_mw_'));
assert.equal(abilities.length,15);
assert.equal(new Set(abilities.map(r=>r.unit_ability)).size,15);
const targetSets=new Set(abilities.map(r=>r.unit_set));
assert.equal(targetSets.size,5);
for(const set of targetSets) {
    assert.equal(abilities.filter(r=>r.unit_set===set).length,3);
    const records=rewards('unit_set_to_unit_junctions').filter(r=>r.unit_set===set);
    assert.equal(records.length,1);
    assert.match(records[0].unit_record,/^wh2_dlc15_hef_inf_mistwalkers_/);
}
assert(rewards('unit_set_unit_attribute_junctions').some(r=>
    r.key==='codex_epr_mw_faith_stalk'&&r.unit_set==='codex_epr_mw_faith'&&r.unit_attribute==='stalk'));
assert.deepEqual(rewards('effect_bundles_to_effects_junctions').filter(r=>r.effect_bundle_key==='codex_epr_eltharion_vanguard'),[{
    effect_bundle_key:'codex_epr_eltharion_vanguard',
    effect_key:'wh2_dlc16_effect_force_enable_attribute_guerrilla_deployment_all',
    effect_scope:'force_to_force_own',value:1,advancement_stage:'start_turn_completed',
}]);
console.log(`PASS: package, RELEASE action and ${manifest.catalog.length} legendary lords`);
