import assert from 'node:assert/strict';
import path from 'node:path';
import {decode, encode, index} from './data.mjs';
import {encodeLocalisation} from './bonus-effects.mjs';
import {interceptionHomes} from './interception-homes.mjs';
import {interceptionText} from './interception-text.mjs';

const script = 'script/battle/quest_battles/codex_epr/interception.lua';
const factor = 'codex_epr_interception';
const objective = 'codex_epr_interception_defeat_escort';
const orders = 'Выберите армию Иврессе и бесплатно телепортируйте её к месту перехвата. Победа отправит лорда в постоянную камеру и откроет его бонусы.';
const prince = 'wh3_main_dae_daemon_prince';
const infantry = ['melee_infantry', 'monstrous_infantry'];
const ranged = ['missile_infantry', 'missile_cavalry', 'warmachine'];
const mobile = ['melee_cavalry', 'monstrous_cavalry', 'war_beast', 'chariot'];

function escort(units) {
  const selected = new Map();
  function add(preferred, tier, count) {
    const candidates = units.filter(unit => !selected.has(unit.unit));
    const score = unit => (preferred.includes(unit.caste) ? 0 : 10) + Math.abs(unit.tier - tier);
    candidates.sort((a,b) => score(a)-score(b) || a.multiplayer_cost-b.multiplayer_cost || a.unit.localeCompare(b.unit));
    const unit = candidates[0];
    if (unit) selected.set(unit.unit, count);
  }
  add(infantry, 2, 3);
  add(infantry, 3, 2);
  add(ranged, 2, 2);
  add(mobile, 3, 2);
  add(['monster', 'monstrous_infantry', 'melee_cavalry'], 4, 1);
  return selected;
}

export function writeInterceptions(game, asset, catalog, data, battleScript) {
  const native = new Map(index(path.join(game,'db.pack')).map(entry => [entry.name,entry]));
  const read = table => decode(native.get(`db\\${table}_tables\\data__`), table);
  const output = new Map();
  const add = (table,row) => {
    if (!output.has(table)) output.set(table,[]);
    output.get(table).push(row);
  };
  const missions = read('missions');
  const missionImages = new Set(missions.map(row => row.ui_image));
  const pieces = read('battle_set_pieces');
  const armies = read('battle_set_piece_armies');
  const characters = read('battle_set_piece_armies_characters');
  const permissions = read('units_to_groupings_military_permissions');
  const player = armies.find(row => row.army_name === 'wh_dlc15_qb_hef_eltharion_final_battle_player');
  const landBattle = pieces.find(row => row.battle_name === 'wh2_dlc15_hef_imrik_black_dragon_stage_1');
  const quest = missions.find(row => row.key === 'wh2_dlc15_ME_hef_imrik_black_dragon_stage_1');
  assert(player && landBattle && quest, 'Missing the native quest-battle schema reference');
  const princeDetails = {
    agent_type:'general', forename:'1679138999', surname:'1158921843', character_model:362647950,
    magic_lore:null, num_men:100, skillset:null, male:true, portrait:'ui/portraits/portholes/no_culture/dae_prince_0.png',
  };
  const unitsWritten = new Set();
  const locales = [
    [`pooled_resource_factors_display_name_negative_${factor}`,'Розыск легендарных лордов'],
    [`pooled_resource_factors_display_name_positive_${factor}`,'Возврат припасов за розыск'],
    ['codex_epr_interception_title','Перехват'],
    ['codex_epr_interception_description',orders],
    [`scripted_objectives_localised_text_${objective}`,'Разгромите отряд беглого лорда.'],
  ];
  const definitions = {};
  const questFactions = [...data.factions.values()].filter(row => row.is_quest_faction && /_qb\d*$/.test(row.key));

  for (const record of catalog) {
    const home = interceptionHomes[record.key];
    if (!home) continue;
    const [faction,startpos,x,y] = home;
    const text = interceptionText[record.key];
    assert(text?.length===3 && text.every(value => value.trim()), `Missing quest briefing for ${record.key}`);
    const [title,briefing,report] = text;
    const fields = {
      localised_title:`Перехват · ${title}`,
      localised_description:`${briefing}\n\n${orders}`,
      localised_mission_completed_text:report,
    };
    const owner = data.factions.get(faction);
    assert(owner && !owner.is_quest_faction, `Invalid interception home for ${record.key}`);
    const leader = characters.find(row => row.character_name === record.unit && row.agent_type === 'general') ??
      characters.find(row => row.unit_type === record.unit && row.agent_type === 'general') ??
      (record.key === prince ? princeDetails : null);
    assert(leader, `Missing battle general ${record.key}`);
    const key = `codex_epr_intercept_${startpos}`;
    for (const [field,value] of Object.entries(fields)) locales.push([`missions_${field}_${key}`,value]);
    locales.push([`battle_set_pieces_localised_name_${key}`,title],
      [`battle_set_pieces_localised_description_${key}`,briefing]);
    const enemy = key+'_enemy';
    const general = key+'_lord';
    const isEligibleUnit = row => row && !row.is_naval && !row.is_renown &&
      !['lord','hero','generic'].includes(row.caste) && row.multiplayer_cost>0 && row.tier>0;
    const groups = new Set([owner.military_group, ...[...data.factions.values()]
      .filter(candidate => candidate.subculture === owner.subculture && candidate.is_quest_faction)
      .map(candidate => candidate.military_group)]);
    const roster = [...new Set(permissions.filter(row => groups.has(row.military_group)).map(row => row.unit))]
      .map(unit => data.main_units.get(unit)).filter(isEligibleUnit);
    const troops = escort(roster);
    assert.equal(troops.size,5,`Incomplete escort for ${record.key}`);
    // The enemy is a quest army even if the historical faction is later revived.
    // Chaos Dwarfs have no quest faction of their own in the native DB.
    const battleFaction = questFactions.find(row => row.subculture === owner.subculture)?.key ?? 'wh_main_dwf_dwarfs_qb1';
    add('battle_set_pieces',{
      ...landBattle, battle_name:key, battle_script:script, culture:'*', teleport_cost:0,
      can_autoresolve_in_campaign:false, campaign_loot_multiplier:0,
    });
    add('missions',{
      ...quest, key, set_piece_battle:key, location_x:x, location_y:y, quest_character:null,
      ...fields, can_be_manually_cancelled:false,
      ui_image:[`${record.race.match(/_sc_([a-z]+)_/)?.[1]}/generic`, 'hef/generic']
        .find(image => missionImages.has(image)) ?? quest.ui_image,
    });
    add('battle_set_piece_armies',{...player,army_name:key+'_player'});
    add('battle_set_piece_armies',{
      ...player, army_name:enemy, faction:battleFaction, flag_path:owner.flags_path,
      army_model:leader.character_model, is_frontend_player_army:false, is_primary_army:true,
    });
    for (const army_name of [key+'_player',enemy]) add('battle_set_piece_armies_junctions',{army_name,battle_name:key});
    add('battle_set_piece_armies_characters',{
      ...leader, character_name:general, agent_subtype:record.key, unit_type:record.unit, character_level:15,
    });
    add('battle_set_piece_armies_characters_junctions',{army_name:enemy,character_name:general,script_name:'interception_enemy'});
    for (const [unit,count] of troops) {
      const unitName = 'codex_epr_escort_'+unit;
      if (!unitsWritten.has(unit)) {
        add('battle_set_piece_armies_units',{
          unit_name:unitName, unit_type:unit, unit_level:2,
          percentage_num_men:100, percentage_num_health:100, reduce_max_number:false,
        });
        unitsWritten.add(unit);
      }
      add('battle_set_piece_armies_units_junctions',{
        army_name:enemy, unit_name:unitName, script_name:'interception_enemy', number_of_unit:count,
      });
    }
    const subtypes = [record.key, `vco_${record.key}`, ...(record.key === prince ?
      ['khorne','nurgle','slaanesh','tzeentch'].map(patron => `${prince}_${patron}`) : [])];
    definitions[record.key] = {faction,startpos,mission:key,
      subtypes:subtypes.filter(subtype => data.agent_subtypes.has(subtype))};
  }
  add('pooled_resource_factors',{key:factor,is_hidden:false});
  add('scripted_objectives',{key:objective,icon_path:null});
  add('pooled_resource_factor_junctions',{
    ...read('pooled_resource_factor_junctions').find(row => row.unique_id === 'wardens_supply_missions'),
    unique_id:factor,factor,
  });
  for (const [table,rows] of output) asset(`db/${table}_tables/codex_epr_interception`,encode(table,rows));
  asset('text/db/codex_epr_interception.loc', encodeLocalisation(locales));
  asset(script,battleScript);
  return definitions;
}
