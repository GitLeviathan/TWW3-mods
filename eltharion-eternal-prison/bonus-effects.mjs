import assert from 'node:assert/strict';
import path from 'node:path';
import {decode, encode, index} from './data.mjs';
import {lordRewards} from './lord-bonus-data.mjs';

const prefix = 'codex_epr_';
const faction = 'faction_to_faction_own';
const armies = 'faction_to_force_own';
const heroes = 'faction_to_character_own';
const regions = 'faction_to_region_own';
const ownForce = 'force_to_force_own';
const movement = 'wh_main_effect_force_all_campaign_movement_range';
const boundBanishment = 'wh3_main_spell_bound_banishment';
const sunder = 'wh_dlc06_unit_contact_sundered_armour';
const frostbite = 'wh_dlc08_unit_contact_frostbite';
const vanguard = 'wh2_dlc16_effect_force_enable_attribute_guerrilla_deployment_all';
const ref = (key, scope=armies, value, multiplier) => ({key, scope,
  ...(value===undefined?{}:{value}), ...(multiplier===undefined?{}:{multiplier})});

export function encodeLocalisation(rows) {
  const count=Buffer.alloc(4);
  count.writeUInt32LE(rows.length);
  const field=value=>{
    const length=Buffer.alloc(2);
    length.writeUInt16LE(value.length);
    return Buffer.concat([length,Buffer.from(value,'utf16le')]);
  };
  return Buffer.concat([Buffer.from('fffe4c4f430001000000','hex'),count,
    ...rows.flatMap(([key,value])=>[field(key),field(value),Buffer.from([0])])]);
}

export function writeBonusEffects(game, asset, definitions, mainUnits, landUnits) {
  const native = new Map(index(path.join(game,'db.pack')).map(entry => [entry.name,entry]));
  const tables = new Map();
  function read(table) {
    if (!tables.has(table)) {
      const entry = native.get(`db\\${table}_tables\\data__`);
      assert(entry,`Missing native table ${table}`);
      tables.set(table,decode(entry,table));
    }
    return tables.get(table);
  }
  const pending = new Map();
  function row(table, record) {
    if (!pending.has(table)) pending.set(table,[]);
    pending.get(table).push(record);
  }
  const nativeEffects = new Set(read('effects').map(value => value.effect));
  const scopeKeys = new Set(read('campaign_effect_scopes').map(value => value.key));
  const generated = new Set();
  function effect(id, {icon='army.png', beneficial=true, category='battle',priority=0}={}) {
    const key = prefix+id;
    assert(!nativeEffects.has(key)&&!generated.has(key),key);
    generated.add(key);
    row('effects',{effect:key,icon,icon_negative:icon,priority,category,is_positive_value_good:beneficial});
    return key;
  }
  const cavalry = ['melee_cavalry','missile_cavalry','monstrous_cavalry'];
  const melee = ['melee_infantry','monstrous_infantry'];
  const large = [...cavalry,'chariot','war_beast','monster','monstrous_infantry'];
  function set(id, castes=[], records=[]) {
    const key = prefix+id;
    row('unit_sets',{key,use_unit_exp_level_range:false,min_unit_exp_level_inclusive:-1,max_unit_exp_level_inclusive:-1,special_category:null});
    const selector = {exclude:false,unit_category:null,unit_class:null,unit_caste:null,unit_record:null,unit_set:key};
    for (const caste of castes) row('unit_set_to_unit_junctions',{...selector,unit_caste:caste});
    for (const unit of records) row('unit_set_to_unit_junctions',{...selector,unit_record:unit});
    return key;
  }
  const families = {
    cavalry:set('cavalry',cavalry),
    chariots:set('chariots',['chariot']),
    melee:set('melee',melee),
    large:set('large',large),
    missile:set('missile',['missile_infantry']),
    flankers:set('flankers',[...melee,...cavalry]),
    monsters:set('monsters',['monster']),
    bowmen:set('bowmen',[],[...mainUnits.values()].filter(unit=>{
      if (!['missile_infantry','missile_cavalry'].includes(unit.caste)) return false;
      const weapon=landUnits.get(unit.land_unit)?.primary_missile_weapon ?? '';
      return /(?:bow|arrow)/.test(weapon)&&!/(?:crossbow|bolt)/.test(weapon);
    }).map(unit=>unit.unit)),
  };
  assert(pending.get('unit_set_to_unit_junctions').some(join=>join.unit_set===families.bowmen&&join.unit_record),'No archers in the current catalog');

  const stats = read('effect_bonus_value_ids_unit_sets');
  const validStats = new Set(stats.map(join => join.bonus_value_id));
  function stat(id, unitSet, ids, presentation) {
    const key = effect(id,presentation);
    for (const bonus_value_id of ids) {
      assert(validStats.has(bonus_value_id),bonus_value_id);
      row('effect_bonus_value_ids_unit_sets',{effect:key,bonus_value_id,unit_set:unitSet});
    }
    return key;
  }
  function enableForSet(id, kind, value, unitSet) {
    const key = effect(id);
    const junction = `unit_set_${kind}_junctions`;
    const field = {unit_attribute:'unit_set_attribute',unit_ability:'unit_set_ability',
      special_ability_phase:'unit_set_special_ability_phase_junction'}[kind];
    const exists = kind==='unit_ability' ? read('unit_abilities').some(ability=>ability.key===value)
      : read(junction).some(link=>link[kind]===value);
    assert(exists,`Missing ${kind} ${value}`);
    row(junction,{key,[kind]:value,unit_set:unitSet});
    row(`effect_bonus_value_${junction}`,{effect:key,bonus_value_id:kind==='special_ability_phase'?'active':'enable',[field]:key});
    return ref(key,armies,1);
  }
  const attributes = (id, value, unitSet) => enableForSet(id,'unit_attribute',value,unitSet);
  const ability = (id, value, unitSet) => enableForSet(id,'unit_ability',value,unitSet);
  const contact = (id, value, unitSet) => enableForSet(id,'special_ability_phase',value,unitSet);
  const percentCharge = ['charge_bonus'];
  const upkeep = ['upkeep_mod'];

  const vampireImmunity = effect('vampire_immunity',{category:'campaign',icon:'attrition.png'});
  const attrition = read('effect_bonus_value_attrition_record_junctions');
  assert(attrition.some(r=>r.attrition_record==='vampire_territory'&&r.bonus_value_id==='immunity'));
  row('effect_bonus_value_attrition_record_junctions',{attrition_record:'vampire_territory',bonus_value_id:'immunity',effect:vampireImmunity});

  const loreLinks = read('effect_bonus_value_special_ability_group_junctions');
  const knownLores = read('special_ability_groups');
  const loreKeys = new Set(knownLores.filter(r=>!r.is_composite_group && /_lore_/.test(r.ability_group)).map(r=>r.ability_group));
  for (const link of loreLinks) if (link.effect==='wh2_dlc12_effect_magic_cooldown_all_lores'&&!/all_lore_spell_variations/.test(link.special_ability_group)) loreKeys.add(link.special_ability_group);
  assert(loreKeys.has('wh3_main_lore_tzeentch')&&loreKeys.has('wh3_dlc29_lore_undeath')&&loreKeys.size>40);
  const spellCost = effect('spell_cost',{icon:'magic_campaign.png',beneficial:false});
  const spellCooldown = effect('spell_cooldown',{icon:'magic_campaign.png',beneficial:false});
  for (const special_ability_group of [...loreKeys].sort()) {
    row('effect_bonus_value_special_ability_group_junctions',{effect:spellCost,bonus_value_id:'cost_percentage_mod',special_ability_group});
    row('effect_bonus_value_special_ability_group_junctions',{effect:spellCooldown,bonus_value_id:'recharge_rate_percentage_mod',special_ability_group});
  }

  const spells = read('unit_special_abilities');
  const banishment = spells.find(r=>r.key===boundBanishment);
  assert(banishment&&banishment.num_uses===1&&banishment.mana_cost===0);
  const armyAbility = prefix+'banishment';
  const armyAbilityId = 812510609;
  assert(!read('army_special_abilities').some(r=>r.unique_id===armyAbilityId));
  row('army_special_abilities',{army_special_ability:armyAbility,unit_special_ability:boundBanishment,
    unique_id:armyAbilityId,enables_siege_assault:false});
  const banishmentEffect = effect('enable_banishment',{icon:'magic_campaign.png'});
  row('effect_bonus_value_military_force_ability_junctions',{effect:banishmentEffect,bonus_value_id:'enable',force_ability:armyAbility});
  const undeadStrength = effect('strength_undead');
  for (const bonus_value_id of ['melee_damage_mod_mult','melee_damage_ap_mod_mult']) {
    row('effect_bonus_value_battle_context_junctions',{battle_context_key:'fighting_culture_undead',bonus_value_id,effect_key:undeadStrength});
  }

  const maps = {
    'Берег Вампиров': {base:[ref(stat('artillery_damage','all_land_artillery',['missile_damage_mod_mult','missile_damage_ap_mod_mult',
      'missile_explosion_damage_mod_mult','missile_explosion_damage_ap_mod_mult']))],
      full:[ref('wh_main_effect_force_stat_ammunition_artillery',armies,25)]},
    'Бретония': {base:[ref(stat('cavalry_charge',families.cavalry,percentCharge)),ref(stat('cavalry_upkeep',families.cavalry,upkeep,{category:'campaign',beneficial:false}))],
      full:[attributes('cavalry_glorious_charge','glorious_charge',families.cavalry)]},
    'Великий Катай': {base:[ref('wh_main_effect_economy_trade_tariff_mod',faction)], scripted:'trade_influence'},
    'Воины Хаоса': {base:[ref('wh_main_effect_character_stat_armour')],
      full:[ref(stat('melee_magic_attacks',families.melee,['unit_is_magical']),armies,1)]},
    'Высшие эльфы': {base:[ref('wh2_main_effect_hef_influence_gain',faction)], scripted:'recruitment_refund'},
    'Гномы': {base:[ref('wh_main_effect_building_construction_cost_mod',regions)],
      full:[ref('wh3_main_effect_building_construction_time_add_mod_all',regions,-1)]},
    'Гномы Хаоса': {base:[ref(stat('armour_piercing','all_units',['melee_damage_ap_mod_mult','missile_damage_ap_mod_mult','missile_explosion_damage_ap_mod_mult']))],
      full:[contact('artillery_sunder',sunder,'all_land_artillery')]},
    'Графства вампиров': {base:[ref('wh_main_effect_force_army_campaign_attrition_all_resistance')], full:[ref(vampireImmunity,armies,1)]},
    'Демоны Хаоса': {base:[ref('wh_main_effect_force_stat_magic_resistance')],
      full:[ref('wh_main_effect_attribute_enable_immune_to_psychology',armies,1)]},
    'Зверолюды': {base:[ref('wh_main_effect_force_army_campaign_ambush_attack_success_chance')],
      full:[attributes('melee_vanguard','guerrilla_deploy',families.melee)]},
    'Зеленокожие': {base:[ref('wh_main_effect_force_all_campaign_post_battle_loot_mod',faction)], scripted:'victory_movement'},
    'Империя': {base:[ref(stat('missile_reload',families.missile,['reload']),armies,undefined,-1)],
      full:[ref(stat('missile_range',families.missile,['range_mod']),armies,10)]},
    'Кислев': {base:[ref('wh_main_effect_character_stat_leadership')],
      full:[ability('our_blood','wh3_main_unit_passive_by_our_blood','all_units')]},
    'Королевства огров': {base:[ref(stat('large_charge',families.large,percentCharge))],
      full:[ref(stat('large_mass',families.large,['unit_mass_percentage_mod']),armies,20)]},
    'Кхорн': {base:[ref('wh2_dlc17_effect_weapon_str_for_all'),ref(stat('melee_attack','all_units',['melee_attack_mod']))],
      full:[ability('frenzy','wh_main_unit_passive_frenzy',families.flankers)]},
    'Легионы нежити': {base:[ref(undeadStrength)], full:[ref(banishmentEffect,armies,1)]},
    'Лесные эльфы': {base:[ref('wh3_main_effect_province_growth_faction','faction_to_province_own')],
      full:[attributes('archer_stalk','stalk',families.bowmen)]},
    'Людоящеры': {base:[ref(stat('monster_upkeep',families.monsters,upkeep,{category:'campaign',beneficial:false}))],
      full:[attributes('monster_vigour','fatigue_immune',families.monsters)]},
    'Норска': {base:[ref('wh3_dlc29_effect_force_stat_bonus_vs_large')], full:[contact('melee_frostbite',frostbite,families.melee)]},
    'Нургл': {base:[ref('wh_main_effect_force_all_campaign_replenishment_rate')],
      full:[ability('monster_regeneration','wh_main_unit_passive_regeneration',families.monsters)]},
    'Скавены': {base:[ref('wh_main_effect_technology_research_rate_mod',faction)], scripted:'undercity_detection'},
    'Слаанеш': {base:[ref('wh_dlc03_effect_tech_movement_speed_all')],
      full:[attributes('devastating_flanker','devastating_flanker',families.flankers)]},
    'Тёмные эльфы': {base:[ref('wh_main_effect_agent_action_success_chance',heroes)],
      full:[ref('wh_main_effect_agent_action_cost_mod',heroes,-100)]},
    'Тзинч': {base:[{dynamic:'winds_cap'},ref(spellCost)], full:[ref('wh3_main_effect_spell_mastery',armies,20),ref(spellCooldown,armies,-10)]},
    'Цари гробниц': {base:[ref(stat('chariot_charge',families.chariots,percentCharge)),ref(stat('chariot_upkeep',families.chariots,upkeep,{category:'campaign',beneficial:false}))],
      full:[attributes('chariot_glorious_charge','glorious_charge',families.chariots)]},
  };
  for (const data of Object.values(definitions)) {
    const mapping = maps[data.name];
    assert(mapping&&mapping.base.length===data.starts.length,`Effect count differs from the table for ${data.name}`);
    Object.assign(data,mapping);
    for (const {key,scope} of [...data.base,...(data.full??[])]) {
      if (!key) continue;
      assert(nativeEffects.has(key)||generated.has(key),key);
      assert(scopeKeys.has(scope),scope);
    }
  }
  assert.equal(Object.keys(maps).length,Object.keys(definitions).length);

  const mistwalkers = {
    all:'wh2_dlc15_mistwalkers',
    ranged:'wh2_dlc15_mistwalkers_ranged',
  };
  const names = {
    all:'Все мглаходцы', ranged:'Стрелковые мглаходцы',
    faith:'Воины веры Атель Тамары', spire:'Стража шпиля Тор Иврессе',
    astaril:'Стражи Астарила', skyhawks:'Небесные ястребы', knights:'Рыцари Тор Гавала',
  };
  for (const [unit,suffix] of Object.entries({
    faith:'faithbearers', spire:'spireguard', astaril:'sentinels', skyhawks:'skyhawks', knights:'griffon_knights',
  })) {
    const record = `wh2_dlc15_hef_inf_mistwalkers_${suffix}_0`;
    assert(mainUnits.has(record),record);
    mistwalkers[unit] = set(`mw_${unit}`,[],[record]);
  }
  const modifiers = {
    armour:['armour_mod'], morale:['morale'], attack:['melee_attack_mod'], defence:['melee_defence_mod'],
    weapon:['melee_damage_mod_mult','melee_damage_ap_mod_mult'], melee_ap:['melee_damage_ap_mod_mult'],
    anti_large:['damage_vs_large_entities'], anti_infantry:['damage_vs_infantry'],
    charge:['charge_bonus'], speed:['mod_land_movement_battle'],
    physical:['unit_damage_resistance_physical_mod'], spell:['unit_damage_resistance_magic_mod'],
    ward:['unit_damage_resistance_all_mod'],
    fire:['unit_damage_resistance_flame_mod'], fatigue:['unit_fatigue_resistance_mod'],
    ammo:['ammo_mod'], range:['range_mod'], missile:['missile_damage_mod_mult','missile_damage_ap_mod_mult'],
    missile_ap:['missile_damage_ap_mod_mult'], reload:['reload'],
    replenishment:['replenishment_percentage_bonus'], recruit:['cost_mod'], upkeep:['upkeep_mod'],
    experience:['xp_gain_rate_mod'],
  };
  const personal = {};
  const personalModifiers = new Map();
  for (const [lord,reward] of Object.entries(lordRewards)) {
    const {unit,stat:modifier,value,label,special,attributes:rewardAttributes} = reward;
    const id = `mw_${unit}_${modifier}`;
    const unitSet = mistwalkers[unit];
    assert(unitSet,unit);
    const result = personal[lord] = {label,target:names[unit],effects:[]};
    if (!personalModifiers.has(id)) {
      const key = modifiers[modifier] ? stat(id,unitSet,modifiers[modifier])
        : attributes(id,modifier,unitSet).key;
      personalModifiers.set(id,key);
    }
    result.effects.push(ref(personalModifiers.get(id),armies,modifier==='reload'||modifier==='fatigue'?-value:value));
    if (special) {
      const specialSet = mistwalkers[special.unit];
      assert(specialSet&&spells.some(row=>row.key===special.ability),special.ability);
      result.effects.push(ability(`mw_${special.ability}`,special.ability,specialSet));
      result.special = {label:special.label,target:names[special.unit]};
    }
    if (rewardAttributes) {
      result.attributes = rewardAttributes.map(({label})=>label);
      for (const {attribute} of rewardAttributes) {
        result.effects.push(attributes(`mw_${unit}_${attribute}`,attribute,unitSet));
      }
    }
  }
  personal.wh3_dlc24_tze_the_changeling.army = 'Передовое развёртывание';
  assert(nativeEffects.has(vanguard)&&scopeKeys.has(ownForce));
  assert(read('effect_bundles_to_effects_junctions').some(row=>row.effect_key===vanguard&&row.effect_scope===ownForce&&row.value===1));

  const tooltips=[
    ['effect_bundles_localised_title_codex_epr_reward_summary','Награды Атель Тамары'],
    ['effect_bundles_localised_description_codex_epr_reward_summary',
      'Расовые награды за постоянных узников. Подробности во вкладке «Бонусы» в Атель Тамаре.'],
  ];
  const lostPrisonerFactor=prefix+'lost_prisoner';
  const wardenSupply=read('pooled_resource_factor_junctions').find(row=>row.unique_id==='wardens_supply_missions');
  assert(wardenSupply?.resource==='wardens_supply');
  row('pooled_resource_factors',{key:lostPrisonerFactor,is_hidden:false});
  row('pooled_resource_factor_junctions',{...wardenSupply,unique_id:lostPrisonerFactor,factor:lostPrisonerFactor});
  tooltips.push([`pooled_resource_factors_display_name_positive_${lostPrisonerFactor}`,'Пленники погибших фракций']);
  // The HUD shows the game's native global-effect tooltip. Its display-only
  // effects summarise the rewards, including those applied through Lua.
  for (const [race,data] of Object.entries(definitions)) {
    const parts=data.first.split(/;\s*| и (?=[+−]\d)/);
    assert.equal(parts.length,data.base.length,data.name);
    const display=(id,text,beneficial=true)=>{
      const key=effect(`tooltip_${race}_${id}`,{priority:1,category:'campaign',beneficial});
      tooltips.push(['effects_description_'+key,`${data.name} · ${text}`]);
      return key;
    };
    data.hud_base=parts.map((part,i)=>display(i,part.replace(/[+−]\d+(?:[,.]\d+)?/,'%+n'),data.starts[i]>0));
    data.hud_full=display('full',data.reward);
  }
  asset('text/db/codex_epr_reward_summary.loc',encodeLocalisation(tooltips));

  for (const [id,target,title,icon,priority] of [
    ['racial_rewards','faction','Награды Атель Тамары','',0],
    ['reward_summary','faction','Награды Атель Тамары','vortex_hef_5.png',1],
    ['victory_movement','force','Движение после победы','movement.png',1],
    ['winds_cap','force','Запас Ветров магии Атель Тамары','magic_campaign.png',1],
    ['eltharion_vanguard','force','Передовое развёртывание армии Эльтариона','army.png',1],
  ]) {
    row('effect_bundles',{key:prefix+id,localised_description:'',localised_title:title,bundle_target:target,
      priority,ui_icon:icon,is_global_effect:id==='reward_summary',show_in_3d_space:false,owner_only:true});
  }
  row('effect_bundles_to_effects_junctions',{effect_bundle_key:prefix+'victory_movement',effect_key:movement,
    effect_scope:ownForce,value:10,advancement_stage:'start_turn_completed'});
  row('effect_bundles_to_effects_junctions',{effect_bundle_key:prefix+'eltharion_vanguard',effect_key:vanguard,
    effect_scope:ownForce,value:1,advancement_stage:'start_turn_completed'});
  for (const [table,records] of pending) asset(`db/${table}_tables/codex_epr_race_rewards`,encode(table,records));
  return {racial:definitions,personal};
}
