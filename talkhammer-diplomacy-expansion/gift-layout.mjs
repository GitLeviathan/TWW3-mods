import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { actionRow, placeActionButton, styleConversationLayout } from '../changeling-diplomacy/mask-layout.mjs';

function componentGuid(seed) {
  const hex = createHash('sha256').update(seed).digest('hex').slice(0, 32).toUpperCase();
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16)}`;
}

export function giftListLayouts(native) {
  const adjust = (layout, id, rewrite) => {
    const section = layout.match(new RegExp('<' + id + '\\r?\\n[\\s\\S]*?</' + id + '>'))?.[0];
    assert(section, 'Missing native list component: ' + id);
    return layout.replace(section, rewrite(section));
  };
  let list = native.replace(/\s*<sort_header this="[^"]+">[\s\S]*?<\/sort_header>/, '')
    .replace(/\s*<(?:sort_header|sort_arrow_button)\r?\n[\s\S]*?<\/(?:sort_header|sort_arrow_button)>/g, '');
  list = adjust(list, 'listview', section => section.replace(/offset="[^"]+"/, 'offset="0.00,0.00"')
    .replace('width="300"', 'width="722"').replace('height="500"', 'height="217"')
    .replace(/\s*<componentimages>[\s\S]*?<\/componentimages>/, '')
    .replace(/\s*<imagemetrics>[\s\S]*?<\/imagemetrics>/, ''));
  list = adjust(list, 'list_clip', section => section.replace(/(?<!dock_)offset="[^"]+"/, 'offset="3.00,0.00"')
    .replace('dock_offset="5.00,0.00"', 'dock_offset="3.00,0.00"')
    .replace('width="270"', 'width="689"').replace('height="480"', 'height="217"')
    .replace(/\s+shadervars="[^"]+"/, ''));
  list = adjust(list, 'list_box', section => section.replace('<column width="264"', '<column width="686"'));
  list = adjust(list, 'vslider', section => section.replace('dimensions="20.00,430.00"', 'dimensions="20.00,165.00"'));
  assert(list.includes('sizetocontent="true"') && list.includes('dimensions="20.00,165.00"'));

  const [root, row, mark, rootState, rowState, markState, asset, metric] =
    ['root','row','mark','root-state','row-state','mark-state','asset','metric'].map(name => componentGuid('th_gift_list_row:' + name));
  const rowLayout = `<?xml version="1.0"?><layout version="142">
  <hierarchy><root this="${root}"><th_gift_row this="${row}"><th_gift_mark this="${mark}"/></th_gift_row></root></hierarchy>
  <components>
    <root this="${root}" id="root" uniqueguid="${root}" currentstate="${rootState}" defaultstate="${rootState}">
      <states><default this="${rootState}" uniqueguid="${rootState}" name="default" width="686" height="27"/></states>
    </root>
    <th_gift_row this="${row}" id="th_gift_row" uniqueguid="${row}" currentstate="${rowState}" defaultstate="${rowState}">
      <states><active this="${rowState}" uniqueguid="${rowState}" name="active" width="686" height="27" interactive="true">
        <component_text textvalign="Center" texthalign="Left" textxoffset="33.00,4.00" texthbehaviour="Never split"
          font_m_font_name="body" font_m_size="14" font_m_colour="#FFF8D7FF" fontcat_name="body_12"/>
      </active></states>
    </th_gift_row>
    <th_gift_mark this="${mark}" id="th_gift_mark" uniqueguid="${mark}" currentstate="${markState}" defaultstate="${markState}" offset="4.00,3.00">
      <componentimages><component_image this="${asset}" uniqueguid="${asset}" imagepath="ui/skins/default/checkbox_active.png"/></componentimages>
      <states><default this="${markState}" uniqueguid="${markState}" name="default" width="21" height="21" interactive="false">
        <imagemetrics><image this="${metric}" uniqueguid="${metric}" componentimage="${asset}" width="21" height="21"/></imagemetrics>
      </default></states>
    </th_gift_mark>
  </components></layout>`;
  return {list, row:rowLayout};
}

export function addGiftPanel(layout) {
  layout = styleConversationLayout(layout);
  const definitions = [];
  function clone(sourceId, id, x, y, width, height, interactive) {
    const source = layout.match(new RegExp('<' + sourceId + '\\r?\\n[\\s\\S]*?</' + sourceId + '>'));
    assert(source, 'Missing TalkHammer component ' + sourceId);
    const guid = new Map();
    let definition = source[0].replaceAll(sourceId, id)
      .replace(/[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{16}/g, (old) => {
        if (!guid.has(old)) {
          guid.set(old, componentGuid(id + old));
        }
        return guid.get(old);
      });
    definition = sourceId === 'th_accept' ? placeActionButton(definition, x, y, width, height)
      : definition.replace(/offset="[^"]+"/, `offset="${x}.00,${y}.00"`)
      .replace(/(?<![\w_])width="\d+"/g, `width="${width}"`)
      .replace(/(?<![\w_])height="\d+"/g, `height="${height}"`);
    if (interactive !== undefined) {
      definition = definition.replace(/interactive="(?:true|false)"/, `interactive="${interactive}"`);
    }
    if (id.startsWith('th_group_choice_')) {
      definition = definition.replace(/font_m_font_name="[^"]*"/g, 'font_m_font_name="body"')
        .replace(/font_m_size="[^"]*"/g, 'font_m_size="16"')
        .replace(/fontcat_name="[^"]*"/g, 'fontcat_name="body_16"')
        .replace(/font_m_leading="[^"]*"/g, 'font_m_leading="1"');
    }
    if (sourceId === 'th_frame') {
      definition = definition.replace(/(offset="[^"]+")/, '$1 priority="260"');
    }
    if ((id === 'th_gift_open' || id === 'th_gift_picker' || id.startsWith('th_group_')) && !definition.slice(0, definition.indexOf('>')).includes('visible="false"')) {
      definition = definition.replace(/(offset="[^"]+")/, '$1 visible="false"');
    }
    const firstGuid = definition.match(/this="([^"]+)"/)[1];
    definitions.push(definition);
    return { id, guid: firstGuid };
  }
  const hasMask = layout.includes('id="th_mask_toggle"');
  const open = clone('th_accept', 'th_gift_open', hasMask ? 504 : 710, actionRow.y, hasMask ? 198 : 200, actionRow.height);
  const picker = clone('th_frame', 'th_gift_picker', 170, 66, 760, 314, true);
  const children = [
    clone('th_title', 'th_gift_header', 18, 4, 722, 34),
    clone('th_title', 'th_gift_scroll_host', 19, 40, 722, 217, false),
    clone('th_accept', 'th_gift_back', 22, 264, 150, 44),
    clone('th_accept', 'th_gift_next', 495, 264, 243, 44),
    clone('th_accept', 'th_gift_send', 495, 264, 243, 44),
  ];
  const groups = clone('th_accept', 'th_group_open', 921, 38, 126, 31);
  const members = clone('th_accept', 'th_group_members', 770, 38, 145, 31);
  const manage = clone('th_accept', 'th_group_manage', 604, 38, 160, 31);
  const agreementButtons = [
    clone('th_accept', 'th_group_terms', 20, actionRow.y, 150, actionRow.height),
    clone('th_accept', 'th_group_order', 468, actionRow.y, 190, actionRow.height),
    clone('th_accept', 'th_group_approve', 664, actionRow.y, 122, actionRow.height),
    clone('th_accept', 'th_group_confirm', 664, actionRow.y, 122, actionRow.height),
    clone('th_accept', 'th_group_discuss', 332, actionRow.y, 130, actionRow.height),
    clone('th_accept', 'th_group_adopt', 176, actionRow.y, 150, actionRow.height),
    clone('th_accept', 'th_group_formalize', 176, actionRow.y, 150, actionRow.height),
    clone('th_accept', 'th_group_cancel', 792, actionRow.y, 120, actionRow.height),
  ];
  const groupPicker = clone('th_frame', 'th_group_picker', 20, 66, 1060, 314, true);
  const groupChildren = [clone('th_title', 'th_group_heading', 16, 4, 1028, 40)];
  for (let index = 0; index < 6; index++) {
    groupChildren.push(clone('th_accept', `th_group_choice_${index + 1}`,
      16 + index % 2 * 520, 46 + Math.floor(index / 2) * 68, 508, 64));
  }
  groupChildren.push(
    clone('th_accept', 'th_group_back', 16, 262, 140, 48),
    clone('th_accept', 'th_group_previous', 166, 262, 173, 48),
    clone('th_accept', 'th_group_next', 349, 262, 173, 48),
    clone('th_accept', 'th_group_quick', 532, 262, 292, 48),
    clone('th_accept', 'th_group_action', 834, 262, 210, 48),
  );
  const link = ({id, guid}) => `<${id} this="${guid}"/>`;
  const additions = `    ${link(open)}
    <${picker.id} this="${picker.guid}">
      ${children.map(link).join('\n      ')}
    </${picker.id}>
    ${link(groups)}
    ${link(members)}
    ${link(manage)}
    ${agreementButtons.map(link).join('\n    ')}
    <${groupPicker.id} this="${groupPicker.guid}">
      ${groupChildren.map(link).join('\n      ')}
    </${groupPicker.id}>
`;
  assert.equal(layout.split('</th_frame>').length, 3, 'Expected frame in hierarchy and components');
  return layout.replace('</th_frame>', additions + '</th_frame>')
    .replace('</components>', definitions.join('\n') + '\n</components>');
}
