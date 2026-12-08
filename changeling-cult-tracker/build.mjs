import { createHash } from 'node:crypto';
import { open, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { zstdDecompressSync } from 'node:zlib';

const gameData = process.argv[2] ?? 'D:/Steam/steamapps/common/Total War WARHAMMER III/data';
const layoutPath = 'ui\\campaign ui\\city_info_bar.twui.xml';
const provinceLayoutPath = 'ui\\campaign ui\\dropdown_regions.twui.xml';
const modeLayoutPath = 'ui\\campaign ui\\changeling_cult_tracker\\map_mode.twui.xml';
const scriptPath = 'script\\campaign\\mod\\changeling_cult_tracker.lua';

async function readStockLayout(packPath, layoutPath) {
  const file = await open(packPath);
  try {
    const header = Buffer.alloc(28);
    await file.read(header, 0, header.length, 0);
    if (header.toString('ascii', 0, 4) !== 'PFH5' || (header.readUInt32LE(4) & ~0xf) !== 0) {
      throw new Error('Expected an unflagged PFH5 pack');
    }
    const index = Buffer.alloc(header.readUInt32LE(20));
    const indexOffset = header.length + header.readUInt32LE(12);
    await file.read(index, 0, index.length, indexOffset);
    let cursor = 0;
    let offset = indexOffset + index.length;
    for (let entry = 0; entry < header.readUInt32LE(16); entry++) {
      const length = index.readUInt32LE(cursor);
      const end = index.indexOf(0, cursor + 5);
      if (end < 0) throw new Error('Invalid pack entry');
      const name = index.toString('utf8', cursor + 5, end);
      if (name === layoutPath) {
        const contents = Buffer.alloc(length);
        await file.read(contents, 0, length, offset);
        if (index[cursor + 4] === 0) return contents.toString('utf8');
        const xml = zstdDecompressSync(contents.subarray(4));
        if (xml.length !== contents.readUInt32LE(0)) throw new Error(`Truncated layout: ${layoutPath}`);
        return xml.toString('utf8');
      }
      cursor = end + 1;
      offset += length;
    }
    throw new Error(`Could not find ${layoutPath} in ${packPath}`);
  } finally {
    await file.close();
  }
}

function appendDefinitions(layout, definitions, newline) {
  const definitionsEnd = /^[\t ]*<\/components>\r?$/m;
  if (!definitionsEnd.test(layout)) throw new Error('Missing component definitions');
  const text = definitions.map((definition) => definition.trimEnd().split(/\r?\n/)
    .map((line) => '\t\t' + line).join(newline)).join(newline);
  return layout.replace(definitionsEnd, (closing) => text + newline + closing);
}

function addBadge(layout, badge) {
  const cultIconLinkEnd = /^([\t ]*)<\/wh3_dae_trickster_cult_building>\r?$/m;
  const badgeRef = badge.match(/^<(\w+)\r?\n\s+this="([A-F0-9-]+)"/);
  const hierarchyEnd = layout.indexOf('</hierarchy>');
  const hierarchy = layout.slice(0, hierarchyEnd);
  const definitions = layout.slice(hierarchyEnd);
  if (!badgeRef || hierarchyEnd < 0 || !cultIconLinkEnd.test(hierarchy) || layout.includes(badgeRef[1])) {
    throw new Error('The city information bar no longer matches the expected cult icon layout');
  }
  const newline = layout.includes('\r\n') ? '\r\n' : '\n';
  const [, name, guid] = badgeRef;
  return hierarchy.replace(cultIconLinkEnd, (closing, indent) =>
    `${indent}\t<${name} this="${guid}"/>${newline}${closing}`)
    + appendDefinitions(definitions, [badge], newline);
}

function addProvinceBadges(layout, badge) {
  const cultIcons = /^([\t ]*)<wh3_main_dae_cult this="([A-F0-9-]+)"\/>\r?$/gm;
  const name = 'changeling_cult_province_count';
  const anchors = [...layout.matchAll(cultIcons)];
  if (anchors.length !== 2 || layout.includes(name)) {
    throw new Error('The province list no longer matches the expected cult icon layout');
  }
  const newline = layout.includes('\r\n') ? '\r\n' : '\n';
  const definitions = [];
  const withLinks = layout.replace(cultIcons, (_, indent, iconGuid) => {
    const definition = badge.replaceAll('changeling_cult_target_count', name)
      .replace('offset="22.00,1.00"', 'offset="13.00,0.00"')
      .replaceAll('="19"', '="16"')
      .replaceAll('CcoCampaignSettlement', 'CcoCampaignProvince')
      .replaceAll('RegionRecordKey', 'Key')
      .replaceAll('changeling_cult_tracker_count_', 'changeling_cult_tracker_province_count_')
      .replaceAll('changeling_cult_tracker_tooltip_', 'changeling_cult_tracker_province_tooltip_')
      .replace(/[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{16}/g, (guid) => {
        const hex = createHash('sha256').update(iconGuid + guid).digest('hex').slice(0, 32).toUpperCase();
        return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16)}`;
      });
    const guid = definition.match(/\bthis="([^"]+)"/)[1];
    definitions.push(definition);
    return [
      `${indent}<wh3_main_dae_cult this="${iconGuid}">`,
      `${indent}\t<${name} this="${guid}"/>`,
      `${indent}</wh3_main_dae_cult>`,
    ].join(newline) + (newline === '\r\n' ? '\r' : '');
  });
  return appendDefinitions(withLinks, definitions, newline);
}

function addMapModes(layout, missing) {
  const newline = layout.includes('\r\n') ? '\r\n' : '\n';
  const hierarchyEnd = layout.indexOf('</hierarchy>');
  const hierarchy = layout.slice(0, hierarchyEnd);
  const missingRef = missing.match(/^<(\w+)\r?\n\s+this="([A-F0-9-]+)"/);
  const foreignEnd = /^([\t ]*)<\/foreign_slot_holder>\r?$/m;
  if (!missingRef || hierarchyEnd < 0 || !foreignEnd.test(hierarchy) || layout.includes(missingRef[1])) {
    throw new Error('Missing native foreign-slot holder anchor');
  }
  // Schematic zoom has a separate native icon list. Normal icon_holder siblings
  // are not carried into it by CampaignCityInfoBar's native foreign-slot handling.
  const schematicList = /(<icons_list this="6B2C1BAF-30F3-487B-A885632254ED8D4E">[\s\S]*?)([\t ]*)<\/icons_list>/;
  if (!schematicList.test(hierarchy)) throw new Error('Missing native schematic icon list anchor');
  const schematicMissing = missing.replaceAll(missingRef[1], missingRef[1] + '_schematic')
    .replace(/[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{16}/g, (guid) => {
      const hex = createHash('sha256').update('cult_missing_schematic:' + guid).digest('hex').slice(0, 32).toUpperCase();
      return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16)}`;
    });
  const schematicGuid = schematicMissing.match(/\bthis="([^"]+)"/)[1];
  // The engine manages foreign_slot_holder children (smoke first, icon second).
  // A separate sibling in icon_holder participates in its native HorizontalList.
  layout = hierarchy.replace(foreignEnd, (closing, indent) =>
    `${closing}${newline}${indent}<${missingRef[1]} this="${missingRef[2]}"/>`)
    .replace(schematicList, (_, content, indent) =>
      `${content}${indent}\t<${missingRef[1]}_schematic this="${schematicGuid}"/>${newline}${indent}</icons_list>`)
    + appendDefinitions(layout.slice(hierarchyEnd), [missing, schematicMissing], newline);
  // Cross-context ScriptObject reads need key-suffixed global events, as in the
  // stock nemesis-crown and Khorne UI. The generic event is local to CcoScriptObject.
  const callback = `<callback_with_context callback_id="ContextVisibilitySetter" context_object_id="CcoCampaignSettlement"
    context_function_id="PlayersFaction.FactionRecordContext.Key != &quot;wh3_dlc24_tze_the_deceivers&quot; || ScriptObjectContext(&quot;changeling_cult_tracker_map_mode&quot;).StringValue != &quot;missing&quot;">
    <child_m_user_properties>
      <property name="event0" value="ScriptObjectValueUpdatedchangeling_cult_tracker_map_mode"/>
      <property name="event1" value="ScriptObjectValueUpdatedchangeling_cult_tracker_revision"/>
    </child_m_user_properties>
  </callback_with_context>`;
  for (const [tag, guid] of [
    ['icon', '40B475B7-BE32-4A30-A4669DBEB6EA4065'],
    ['smoke_particle_emitter', 'E4822C10-7491-4EA0-BC21EB74F655A90A'],
  ]) {
    const component = new RegExp(`<${tag}\\s+this="${guid}"\\s+id="${tag}"[\\s\\S]*?<\\/${tag}>`);
    if (!component.test(layout)) throw new Error(`Missing native cult ${tag}`);
    layout = layout.replace(component, (definition) => {
      // CampaignCityInfoBar controls native icon visibility. Opacity remains
      // independent of that controller and covers owned/discovered/alert states.
      const nativeCallback = tag === 'icon' ? callback
        .replace('ContextVisibilitySetter', 'ContextOpacitySetter')
        .replace('<child_m_user_properties>', '<child_m_user_properties><property name="all_states" value=""/>')
        : callback;
      const callbacks = nativeCallback.split('\n').map(line => '\t\t\t\t' + line).join(newline);
      if (definition.includes('</callbackwithcontextlist>')) {
        return definition.replace('</callbackwithcontextlist>', `${callbacks}${newline}\t\t\t</callbackwithcontextlist>`);
      }
      return definition.replace('<componentimages>', `<callbackwithcontextlist>${newline}${callbacks}${newline}\t\t\t</callbackwithcontextlist>${newline}\t\t\t<componentimages>`);
    });
  }
  return layout;
}

function buildPack(entries) {
  const header = Buffer.alloc(28);
  header.write('PFH5');
  header.writeUInt32LE(3, 4); // Mod, selectable in the launcher.
  header.writeUInt32LE(entries.length, 16);
  const index = Buffer.concat(entries.map(([name, contents]) => {
    const metadata = Buffer.alloc(5);
    metadata.writeUInt32LE(contents.length);
    return Buffer.concat([metadata, Buffer.from(name + '\0')]);
  }));
  header.writeUInt32LE(index.length, 20);
  return Buffer.concat([header, index, ...entries.map(([, contents]) => contents)]);
}

const uiPack = join(gameData, 'ui3.pack');
const [layout, provinces, badge, script, missing, mode] = await Promise.all([
  readStockLayout(uiPack, layoutPath),
  readStockLayout(uiPack, provinceLayoutPath),
  readFile(new URL('./badge.xml', import.meta.url), 'utf8'),
  readFile(new URL('./changeling_cult_tracker.lua', import.meta.url), 'utf8'),
  readFile(new URL('./missing-marker.xml', import.meta.url), 'utf8'),
  readFile(new URL('./map-mode.xml', import.meta.url), 'utf8'),
]);
const output = new URL('./changeling_cult_tracker.pack', import.meta.url);
const cityBadge = badge.replace('StringValue != &quot;&quot;">',
  'StringValue != &quot;&quot; &amp;&amp; ScriptObjectContext(&quot;changeling_cult_tracker_map_mode&quot;).StringValue != &quot;missing&quot;">')
  .replace(/(callback_id="ContextVisibilitySetter"[\s\S]*?<child_m_user_properties>)/,
    '$1<property name="event1" value="ScriptObjectValueUpdatedchangeling_cult_tracker_map_mode"/>');
if (cityBadge === badge) throw new Error('Missing city badge visibility anchor');
const entries = [
  [scriptPath, Buffer.from(script.replaceAll('\r\n', '\n'))],
  [layoutPath, Buffer.from(addMapModes(addBadge(layout, cityBadge), missing))],
  [provinceLayoutPath, Buffer.from(addProvinceBadges(provinces, badge))],
  [modeLayoutPath, Buffer.from(mode)],
];
await writeFile(output, buildPack(entries));
for (const [name, contents] of entries) {
  const readback = await readStockLayout(fileURLToPath(output), name);
  if (!Buffer.from(readback).equals(contents)) throw new Error(`Pack readback differs: ${name}`);
}
console.log(fileURLToPath(output));
console.log(`Read back ${entries.length} entries; SHA-256 ${createHash('sha256').update(await readFile(output)).digest('hex')}`);
