import fs from 'node:fs';

export const patrons = {
  wh3_dlc20_kho_valkia: 'wh3_main_sc_kho_khorne',
  wh3_dlc20_nur_festus: 'wh3_main_sc_nur_nurgle',
  wh3_dlc20_tze_vilitch: 'wh3_main_sc_tze_tzeentch',
  wh3_dlc20_sla_azazel: 'wh3_main_sc_sla_slaanesh',
};

const races = {
  'Берег Вампиров': 'wh2_dlc11_sc_cst_vampire_coast',
  'Бретония': 'wh_main_sc_brt_bretonnia',
  'Великий Катай': 'wh3_main_sc_cth_cathay',
  'Воины Хаоса': 'wh_main_sc_chs_chaos',
  'Высшие эльфы': 'wh2_main_sc_hef_high_elves',
  'Гномы': 'wh_main_sc_dwf_dwarfs',
  'Гномы Хаоса': 'wh3_dlc23_sc_chd_chaos_dwarfs',
  'Графства вампиров': 'wh_main_sc_vmp_vampire_counts',
  'Демоны Хаоса': 'wh3_main_sc_dae_daemons',
  'Зверолюды': 'wh_dlc03_sc_bst_beastmen',
  'Зеленокожие': 'wh_main_sc_grn_greenskins',
  'Империя': 'wh_main_sc_emp_empire',
  'Кислев': 'wh3_main_sc_ksl_kislev',
  'Королевства огров': 'wh3_main_sc_ogr_ogre_kingdoms',
  'Кхорн': 'wh3_main_sc_kho_khorne',
  'Легионы нежити': 'wh3_dlc29_sc_nag_undead_legions',
  'Лесные эльфы': 'wh_dlc05_sc_wef_wood_elves',
  'Людоящеры': 'wh2_main_sc_lzd_lizardmen',
  'Норска': 'wh_dlc08_sc_nor_norsca',
  'Нургл': 'wh3_main_sc_nur_nurgle',
  'Скавены': 'wh2_main_sc_skv_skaven',
  'Слаанеш': 'wh3_main_sc_sla_slaanesh',
  'Тёмные эльфы': 'wh2_main_sc_def_dark_elves',
  'Тзинч': 'wh3_main_sc_tze_tzeentch',
  'Цари гробниц': 'wh2_dlc09_sc_tmb_tomb_kings',
};

export function readBonuses() {
  const bonuses = {};
  const table = fs.readFileSync(new URL('BONUS-OPTIONS.md', import.meta.url), 'utf8');
  for (const line of table.split(/\r?\n/).filter(line => line.startsWith('| ')).slice(1)) {
    const [label, first, last, reward] = line.split('|').slice(1, -1).map(cell => cell.trim());
    const name = label.replaceAll('**', '').replace(' ✓', '');
    const race = races[name];
    if (!race || bonuses[race] || !first || !last || !reward) throw Error(`Invalid bonus row: ${label}`);
    const approved = label.includes('✓');
    const numeric = /[+−]\d+(?:[,.]\d+)?/g;
    const amounts = text => [...text.matchAll(numeric)].map(match => Number(match[0].replace('−', '-').replace(',', '.')));
    const starts = approved ? amounts(first) : [];
    const ends = approved ? amounts(last) : [];
    if (starts.length !== ends.length) throw Error(`Mismatched effect totals: ${name}`);
    bonuses[race] = {name, first, last, reward, approved, starts, ends};
  }
  if (Object.keys(bonuses).length !== Object.keys(races).length) throw Error('Incomplete collection bonus table');
  return bonuses;
}
