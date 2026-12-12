import assert from 'node:assert/strict';
import { createCatalog, buildCatalog } from './catalog.mjs';
const c=createCatalog();
const a=c.builds.wh2_dlc12_under_empire_money_crafting_1,b=c.builds.wh2_dlc12_under_empire_money_crafting_2;
assert.equal(a.flat_gold,200);assert.equal(b.flat_gold,400);assert.equal(a.food,-1);assert.equal(b.food,-2);assert.equal(a.warp,20);assert.equal(b.warp,40);
assert.equal(a.discovery,20);assert.equal(b.discovery,40);
const mine=c.builds.wh2_dlc12_under_empire_warpstone_mine_2;assert.equal(mine.spread,10);assert.equal(mine.upkeep,100);
assert.equal(c.builds.wh2_dlc12_under_empire_discovery_deeper_tunnels_1.discovery,-40);
assert.equal(c.builds.wh2_dlc12_under_empire_settlement_warren_5.tier,5);
assert(c.builds.wh2_dlc12_special_warlock_lab_1.protected);
assert(c.builds.wh2_dlc12_under_empire_annexation_doomsday_2.project);
assert(c.starters.every(k=>!c.builds[k].project&&!c.builds[k].protected));
const unique=buildCatalog({
 slot_template_permitted_building_chains:[{slot_template:'wh2_dlc12_underempire',chain_set:'skaven_set'}],
 building_chain_sets:[{key:'skaven_set'}],building_chain_set_items:[{set:'skaven_set',chain:'new_unique_chain',remove:false}],building_chains:[{key:'new_unique_chain'}],
 building_levels:[{level_name:'new_unique_level',chain:'new_unique_chain',level:0,upkeep_cost:25}],
 building_culture_variants:[{building:'new_unique_level',culture:'wh2_main_skv_skaven',faction:'clan_unique',icon:'unique_icon',short_description:'unique_loc'}],
 building_effects_junction:[],campaign_building_level_factorial_effect_junctions:[]
});
assert(unique.builds.new_unique_level,'New clan-specific foreign chain must be discovered without a naming whitelist');
assert.equal(unique.builds.new_unique_level.variants.clan_unique.icon,'ui/buildings/icons/unique_icon.png');
assert.equal(unique.builds.new_unique_level.label_key,'unique_loc');
assert.equal(unique.builds.new_unique_level.generic_variant,false);
assert.equal(c.builds.wh2_dlc12_under_empire_annexation_war_camp_1.name_key,'building_culture_variants_name_wh2_dlc12_under_empire_annexation_war_camp_1wh2_main_skv_skavenwh2_main_sc_skv_skaven');
assert.equal(c.builds.wh2_dlc14_under_empire_annexation_plague_cauldron_1.variants.wh2_main_skv_clan_pestilens.name_key,'building_culture_variants_name_wh2_dlc14_under_empire_annexation_plague_cauldron_1wh2_main_skv_skavenwh2_main_skv_clan_pestilens');
assert.equal(unique.builds.new_unique_level.variants.clan_unique.name_key,'building_culture_variants_name_new_unique_levelwh2_main_skv_skavenclan_unique');
assert.equal(c.builds.wh2_dlc14_under_empire_annexation_plague_cauldron_1.generic_variant,false);
console.log(`Skaven catalog: ${Object.keys(c.builds).length} levels, real economy/discovery and protected projects passed`);

assert.equal(a.section,'gold');
assert.equal(mine.section,'gold');
assert.equal(c.builds.wh2_dlc12_under_empire_food_raiding_camp_1.section,'food');
assert.equal(c.builds.wh2_dlc12_under_empire_warpstone_strip_mine_1.section,'warp');
assert.equal(c.builds.wh2_dlc12_under_empire_settlement_warren_5.section,'capture');
assert.equal(c.builds.wh2_dlc12_special_warlock_lab_1.section,'landmark');
assert.equal(unique.builds.new_unique_level.section,'landmark','New clan-specific chains remain findable without a whitelist');
