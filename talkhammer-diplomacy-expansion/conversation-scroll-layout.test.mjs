import assert from 'node:assert/strict';
import {readEntry} from '../mod-tools/pack.mjs';
import {conversationLayouts, addConversationScroll} from './conversation-scroll-layout.mjs';
import {addGiftPanel} from './gift-layout.mjs';
const native=readEntry('D:/Steam/steamapps/common/Total War WARHAMMER III/data/ui3.pack','ui\\templates\\listview.twui.xml').toString();
const base=readEntry('D:/Steam/steamapps/common/Total War WARHAMMER III/data/00_talkhammer_true_changeling_roleplay [Codex].pack','ui\\talkhammer\\th_panel.twui.xml').toString();
const full=addConversationScroll(addGiftPanel(base));
function rect(id) {
 const section=full.match(new RegExp('<'+id+'\\s[^>]*id="'+id+'"[\\s\\S]*?</'+id+'>'))[0];
 return [...section.match(/offset="([^"]+)"/)[1].split(',').map(Number), ...['width','height'].map(k=>Number(section.match(new RegExp('\\b'+k+'="(\\d+)"'))[1]))];
}
assert.deepEqual(rect('th_history_host'),[20,70,730,302]);
assert.deepEqual(rect('th_drag_left'),[0,0,14,500]);
assert.deepEqual(rect('th_drag_right'),[1086,0,14,500]);
const first=rect('th_group_formalize'),second=rect('th_group_discuss'),third=rect('th_group_approve');
assert(first[0]+first[2]<=second[0] && second[0]+second[2]<=third[0],'Agreement steps must run left to right without overlap');
assert.deepEqual(rect('th_group_adopt'),first);
assert.deepEqual(rect('th_group_confirm'),third);
assert(rect('th_group_order')[1]+rect('th_group_order')[3]<first[1],'Alternative suzerain decision must be separate from the numbered workflow');
const {list,row}=conversationLayouts(native);
for(const id of ['Listview','List','VSlider','VSliderHandle','SliderIncrementButton','SliderDecrementButton']) assert(list.includes('callback_id="'+id+'"'));
assert(list.includes('clipchildren="true"') && list.includes('height="302"') && list.includes('dimensions="20.00,250.00"'));
assert(row.includes('id="th_history_entry"') && row.includes('width="695"') && !row.includes('Never split'));
console.log('Conversation layout: native wheel/thumb/arrow callbacks, clip, multiline rows and nonoverlapping border strips passed');
