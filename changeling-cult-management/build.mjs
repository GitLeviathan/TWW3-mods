import { createHash } from 'node:crypto';
import { readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { crc32, deflateSync } from 'node:zlib';
import { modPack, readEntry } from '../mod-tools/pack.mjs';

const folder = new URL('./', import.meta.url);
const output = fileURLToPath(new URL('changeling_cult_management.pack', folder));
const prefix = 'ui/campaign ui/changeling_cult_management';
const entryPath = value => value.replaceAll('/', '\\');
const skin = 'ui/skins/default/';
const assets = new Map();

function texture(name, width, height, pixels) {
  const file = `${prefix}/${name}.png`;
  function chunk(type, contents) {
    const nameAndData = Buffer.concat([Buffer.from(type), contents]);
    const bytes = Buffer.alloc(8 + nameAndData.length);
    bytes.writeUInt32BE(contents.length);
    nameAndData.copy(bytes, 4);
    bytes.writeUInt32BE(crc32(nameAndData), 4 + nameAndData.length);
    return bytes;
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width);
  header.writeUInt32BE(height, 4);
  header[8] = 8;
  header[9] = 6;
  assets.set(entryPath(file), Buffer.concat([
    Buffer.from('89504e470d0a1a0a', 'hex'), chunk('IHDR', header),
    chunk('IDAT', deflateSync(pixels)), chunk('IEND', Buffer.alloc(0)),
  ]));
  return file;
}

function pixel(name, hex) {
  return texture(name, 1, 1, Buffer.from('00' + hex + 'ff', 'hex'));
}

function arrowTexture(direction, inactive) {
  const width = 26;
  const height = 14;
  const stride = 1 + width * 4;
  const pixels = Buffer.alloc(stride * height);
  const ink = inactive ? [153, 164, 163, 255] : [248, 233, 207, 255];
  for (let y = 0; y < height; y++) {
    const fromCenter = Math.abs(y - (height - 1) / 2);
    for (let x = 0; x < width; x++) {
      const fromTip = direction === 'left' ? x : width - 1 - x;
      const head = fromTip < 8 && fromCenter <= fromTip + 0.5;
      const shaft = fromTip >= 6 && fromCenter <= 1.5;
      if (head || shaft) pixels.set(ink, y * stride + 1 + x * 4);
    }
  }
  return texture('queue_arrow_' + direction + (inactive ? '_inactive' : ''), width, height, pixels);
}

const palette = {
  window: pixel('window', '102532'), header: pixel('header', '0c3c44'), line: pixel('line', '5c8493'),
  row: pixel('row', '142c34'), alt: pixel('alt', '10252f'), queue: pixel('queue', '11252f'),
  selection: pixel('selection', '254854'), accent: pixel('accent', 'd4b264'),
};
function guid(key) {
  const hex = createHash('sha256').update('changeling-cult-management:' + key).digest('hex').toUpperCase();
  return [hex.slice(0, 8), hex.slice(8, 12), hex.slice(12, 16), hex.slice(16, 32)].join('-');
}
const links = [];
const components = [];
function component(id, x, y, width, height, options = {}) {
  const { color = '#F8E9CFFF', size = 14, text = true, action = false, interactive = action, art = [], position = '', layer = 5,
    align = action ? 'Center' : 'Left', valign = 'Center', callbacks = '', shader = '' } = options;
  const idGuid = guid(id);
  const defaultState = guid(id + 'active');
  const states = action ? ['active', 'selected', 'inactive'] : ['active'];
  const images = art.map(([path], index) => `<component_image this="${guid(id+'asset'+index)}"
      uniqueguid="${guid(id+'asset'+index)}" imagepath="${path}"/>`).join('');
  const stateXml = states.map(state => {
    const stateGuid = guid(id + state);
    const metrics = art.filter(([, , only]) => !only || only === state).map(asset => {
      const index = art.indexOf(asset);
      const image = guid(id + state + 'image' + index);
      const [, inset, , bounds] = asset;
      const margin = inset ? ` margin="${inset}" tile="true"` : '';
      const [imageWidth, imageHeight, imageX = (width - imageWidth) / 2, imageY = (height - imageHeight) / 2] = bounds ?? [width, height];
      const offset = bounds ? ` offset="${imageX.toFixed(2)},${imageY.toFixed(2)}"` : '';
      return `<image this="${image}" uniqueguid="${image}" componentimage="${guid(id+'asset'+index)}"
        width="${imageWidth}" height="${imageHeight}"${offset}${margin}/>`;
    }).join('');
    const selected = action && state === 'selected' ? '#FFF2CFFF' : color;
    const ink = state === 'inactive' ? '#8FA8B1FF' : selected;
    const content = text ? `<component_text textvalign="${valign}" texthalign="${align}"
      texthbehaviour="Never split" textxoffset="${action ? '8.00,8.00' : '0.00,0.00'}" textyoffset="0.00,0.00"
      font_m_font_name="${size >= 16 ? 'brand_header' : 'body'}" font_m_size="${size}"
      font_m_colour="${ink}" font_m_leading="2" fontcat_name="${size >= 16 ? 'header_16' : 'body_12'}"/>` : '';
    return `<${state} this="${stateGuid}" uniqueguid="${stateGuid}" name="${state}" width="${width}"
      height="${height}" interactive="${interactive && state !== 'inactive'}"${shader ? ` shader_name="${shader}" shadervars="1.00,1.00,0.00,0.00"` : ''}>
      ${metrics ? `<imagemetrics>${metrics}</imagemetrics>` : ''}${content}</${state}>`;
  }).join('');
  components.push(`<${id} this="${idGuid}" id="${id}" uniqueguid="${idGuid}" currentstate="${defaultState}"
    defaultstate="${defaultState}" offset="${x}.00,${y}.00" priority="${layer}" tooltipslocalised="false"
    allowhorizontalresize="false" allowverticalresize="false" ${position}>
    ${callbacks}${images ? `<componentimages>${images}</componentimages>` : ''}<states>${stateXml}</states></${id}>`);
  links.push(`<${id} this="${idGuid}"/>`);
}

const buttonFrames = ['active', 'selected', 'inactive'].map(state =>
  [skin + `button_square_medium_text_${state}.png`, '0.00,25.00,0.00,25.00', state]);
function button(id, x, y, width, height) {
  component(id, x, y, width, height, {
    action: true, art: buttonFrames,
  });
}

function layout(owner) {
  const group = links.pop();
  const root = guid(owner + 'root');
  const state = guid(owner + 'rootstate');
  return `<?xml version="1.0"?><layout version="142"><hierarchy><root this="${root}">
    ${group.replace('/>', `>${links.join('')}</${owner}>`)}
    </root></hierarchy><components>
    <root this="${root}" id="root" uniqueguid="${root}" currentstate="${state}" defaultstate="${state}">
    <states><default this="${state}" name="default" uniqueguid="${state}" width="1600" height="900"/></states></root>
    ${components.join('\n')}</components></layout>`;
}

const panel = 'changeling_cult_management';
const child = name => 'cmgr_' + name;
const label = (name, x, y, w, h, options) => component(child(name), x, y, w, h, options);
const control = (name, x, y, w, h) => button(child(name), x, y, w, h);
const queueArrow = (name, x, direction) => component(child(name), x, 397, 66, 34, {action:true, text:false,
  art:[...buttonFrames, [arrowTexture(direction, false), '', 'active', [26,14]],
    [arrowTexture(direction, true), '', 'inactive', [26,14]]]});
const buildingTile = (name, x, y) => component(child(name), x, y, 74, 74, {action:true, text:false,
  art:[[skin + 'building_frame.png'], [skin + 'build_slot_empty.png', '', '', [64,64]],
    [skin + 'building_frame_selected.png', '', 'selected']]});
const border = [skin + 'tooltip_frame.png', '16.00,20.00,16.00,20.00'];
label('top_line', 18, 60, 1260, 2, {text:false, art:[[palette.line]], layer:1});
label('header', 18, 131, 842, 30, {text:false, art:[[palette.header]], layer:1});
label('queue_bg', 874, 108, 404, 492, {text:false, art:[[palette.queue]], layer:1});
label('emblem', 20, 12, 43, 43, {text:false, art:[['ui/flags/wh3_dlc24_tze_the_deceivers/mon_64.png']]});
label('title', 75, 12, 530, 29, {size:20});
label('faction', 75, 38, 300, 20, {size:14, color:'#A6E4F4FF'});
label('balance', 741, 15, 462, 32, {color:'#E9CB7EFF'});
control('close', 1230, 14, 48, 34);
control('gold', 18, 67, 118, 31);
control('books', 143, 67, 130, 31);
control('spread', 280, 67, 162, 31);
control('other', 449, 67, 104, 31);
control('change_type', 560, 67, 223, 31);
label('toolbar_divider', 1060, 70, 2, 25, {text:false, art:[[palette.line]], layer:1});
control('sort_direction', 900, 67, 150, 31);
control('preset', 1080, 67, 198, 31);
label('sort', 19, 104, 842, 24, {size:14, color:'#B8DDE5FF'});
control('heading_place', 24, 132, 360, 28);
control('heading_effect', 389, 132, 238, 28);
control('heading_cost', 632, 132, 222, 28);
for (let i = 1; i <= 3; i++) {
  const y = 179 + (i - 1) * 45;
  label('filter_label_' + i, 31, y, 176, 34);
  for (let j = 1; j <= 5; j++) {
    control(`filter_option_${i}_${j}`, 213 + (j - 1) * 125, y, 119, 34);
  }
}
control('filter_done', 621, 319, 232, 36);
control('spread_mode', 31, 319, 280, 36);
control('filter_reset', 642, 104, 212, 25);
for (let index = 1; index <= 6; index++) {
  const y = 162 + (index-1) * 66;
  label('row_bg'+index, 18, y, 842, 65, {text:false, art:[[index%2 ? palette.row : palette.alt]], layer:1});
  label('row_selection'+index, 18, y, 842, 65, {text:false, art:[[palette.selection]], layer:2});
  label('row_mark'+index, 18, y, 4, 65, {text:false, art:[[palette.accent]], layer:3});
  label('place'+index, 28, y+1, 355, 24, {size:17});
  label('building'+index, 28, y+25, 355, 38, {size:14, color:'#B8CBD2FF'});
  label('effect'+index, 394, y+2, 233, 61, {size:14, color:'#A6E4F4FF'});
  label('price'+index, 632, y+2, 118, 61, {size:13, color:'#E9CB7EFF'});
  control('pick'+index, 754, y+15, 100, 34);
}
control('previous', 19, 566, 104, 36);
control('next', 240, 566, 104, 36);
control('all', 365, 566, 198, 36);
control('other_sort',642,566,212,36);
label('page', 132, 566, 105, 36, {color:'#B8CBD2FF'});
for (const [lane, x] of [['books', 18], ['supplies', 444]]) {
  control(lane + '_lane_heading', x + 6, 164, 404, 28);
  for (let i = 1; i <= 4; i++) {
    const y = 194 + (i - 1) * 90;
    const name = lane + '_lane_';
    label(name+'bg'+i, x, y, 416, 89, {text:false, art:[[i%2 ? palette.row : palette.alt]], layer:1});
    label(name+'selection'+i, x, y, 416, 89, {text:false, art:[[palette.selection]], layer:2});
    label(name+'place'+i, x+10, y+1, 242, 22, {size:15});
    label(name+'building'+i, x+10, y+25, 242, 60, {size:12, color:'#B8CBD2FF', valign:'Top'});
    label(name+'gain'+i, x+260, y, 146, 35, {size:12, color:'#A6E4F4FF'});
    label(name+'price'+i, x+260, y+36, 146, 18, {size:11, color:'#E9CB7EFF'});
    control(name+'pick'+i, x+260, y+55, 146, 34);
  }
  control(lane+'_lane_previous', x, 566, 65, 36);
  label(lane+'_lane_page', x+70, 566, 78, 36, {align:'Center'});
  control(lane+'_lane_next', x+153, 566, 65, 36);
  control(lane+'_lane_all', x+223, 566, 193, 36);
}
label('queue_title', 886, 114, 378, 34, {size:18});
label('queue_items', 886, 155, 378, 238, {size:14, valign:'Top'});
queueArrow('queue_previous', 883, 'left');
label('queue_page', 960, 397, 230, 33, {size:14, color:'#B8CBD2FF'});
queueArrow('queue_next', 1202, 'right');
label('feedback', 886, 437, 378, 55, {size:13, color:'#A6E4F4FF', valign:'Top'});
label('queue_summary_line', 886, 495, 378, 2, {text:false, art:[[palette.line]], layer:1});
label('total', 886, 501, 378, 30, {color:'#E9CB7EFF'});
control('clear', 883, 540, 106, 36);
control('review', 996, 540, 272, 36);
label('preset_heading', 21, 107, 416, 33, {size:18});
for (let index = 1; index <= 4; index++) {
  const x = 24 + (index-1) * 103;
  buildingTile('preset_slot'+index, x+9, 151);
  label('preset_label'+index, x, 231, 98, 42, {size:11, align:'Center'});
}
label('picker_bg', 18, 231, 416, 385, {text:false, art:[[palette.window], border], layer:1});
label('picker_hint', 31, 238, 390, 25, {size:15});
for (let index = 1; index <= 16; index++) {
  const x = 30 + (index-1) % 4 * 103;
  const y = 270 + Math.floor((index-1) / 4) * 78;
  buildingTile('preset_option'+index, x, y);
}
control('picker_clear', 31, 582, 200, 34);
control('picker_cancel', 307, 582, 110, 34);
label('mode_label', 24, 305, 404, 24);
control('mode', 24, 334, 404, 36);
control('preset_save', 24, 380, 404, 36);
label('preset_offer', 24, 443, 404, 70, {color:'#A6E4F4FF'});
label('preset_missing_heading', 450, 107, 404, 40, {size:16});
label('preset_missing_empty', 454, 166, 392, 64, {size:13, color:'#B8CBD2FF', valign:'Top'});
for (let index=1;index<=6;index++) {
  const y=162+(index-1)*65;
  label('preset_missing_bg'+index, 444, y, 416, 64, {text:false, art:[[index%2 ? palette.row : palette.alt]], layer:1});
  label('preset_missing_selection'+index, 444, y, 416, 64, {text:false, art:[[palette.selection]], layer:2});
  label('preset_missing_place'+index, 454, y+1, 396, 23, {size:15});
  label('preset_missing_province'+index, 454, y+25, 280, 17, {size:11, color:'#B8CBD2FF'});
  label('preset_missing_status'+index, 454, y+43, 280, 20, {size:12, color:'#E9CB7EFF'});
  control('preset_missing_pick'+index, 746, y+27, 104, 34);
}
control('preset_missing_previous', 444, 566, 65, 36);
label('preset_missing_page', 514, 566, 78, 36, {align:'Center'});
control('preset_missing_next', 597, 566, 65, 36);
control('preset_missing_all', 667, 566, 193, 36);
label('disclosure', 19, 629, 1260, 26, {size:14, color:'#B8CBD2FF'});
component(panel, 0, 0, 1296, 674, {text:false, interactive:true, layer:250,
  position:'moveable="Movable XP" clipchildren="true"',
  // Match the native movable-panel persistence setup in dev_ui/unit_info_clone.
  callbacks:`<callbackwithcontextlist>
    <callback_with_context callback_id="StoredPositionCallback"><child_m_user_properties>
      <property name="unique_id" value="changeling_cult_management"/>
    </child_m_user_properties></callback_with_context>
    <callback_with_context callback_id="TopmostWhenDraggingCallback"/>
  </callbackwithcontextlist>`,
  art:[[palette.window], border]});
assets.set(entryPath(prefix + '/panel.twui.xml'), Buffer.from(layout(panel)));

links.length = 0;
components.length = 0;
const open = 'cmgr_open';
const round = skin + 'button_round_medium_';
component('cmgr_open_glyph', 9, 6, 26, 26, {text:false, shader:'brighten_t0', layer:6,
  art:[['ui/skins/wh3_dlc24_tze_the_deceivers/wh3_dae_cult_building.png']]});
component('cmgr_open_hammer_glow', 20, 17, 20, 20, {text:false, shader:'brighten_t0', layer:7,
  art:[[skin + 'icon_build_glow.png']]});
component('cmgr_open_hammer', 20, 17, 20, 20, {text:false, shader:'brighten_t0', layer:8,
  art:[[skin + 'icon_build.png']]});
component(open, 0, 0, 44, 44, {action:true, text:false, position:'visible="false"',
  art:[[round + 'active.png', '', 'active'], [round + 'selected.png', '', 'selected'],
    [round + 'inactive.png', '', 'inactive']]});
assets.set(entryPath(prefix + '/open.twui.xml'), Buffer.from(layout(open)));

const parts = await Promise.all(['localization', 'catalog', 'management', 'native'].map(async name =>
  `local ${name} = (function()\n${await readFile(new URL(`${name}.lua`, folder), 'utf8')}\nend)()\n`));
parts.push(await readFile(new URL('campaign.lua', folder), 'utf8'));
assets.set('script\\campaign\\mod\\changeling_cult_management.lua', Buffer.from(parts.join('\n')));
const pack = modPack(assets);
await writeFile(output, pack);
for (const [name, content] of assets) {
  if (!readEntry(output, name).equals(content)) throw new Error(`Pack verification failed for ${name}`);
}
console.log(output);
console.log('SHA256', createHash('sha256').update(pack).digest('hex'));
