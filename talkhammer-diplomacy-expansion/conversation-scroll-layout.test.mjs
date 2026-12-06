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
assert(!full.includes('id="th_drag_left"') && !full.includes('id="th_drag_right"'),'Do not inject drag hitboxes into the stock TalkHammer frame');
const first=rect('th_group_formalize'),second=rect('th_group_discuss'),third=rect('th_group_approve');
const terms=rect('th_group_terms');
assert.deepEqual(terms,[20,442,150,48],'The view toggle stays discoverable beside Draft terms');
assert(terms[0]+terms[2]+6<=first[0],'The view toggle must not overlap drafting');
assert(first[0]+first[2]<=second[0] && second[0]+second[2]<=third[0],'Agreement steps must run left to right without overlap');
assert.deepEqual(rect('th_group_adopt'),first);
assert.deepEqual(rect('th_group_confirm'),third);
const members=rect('th_group_members'),groups=rect('th_group_open');
const manage=rect('th_group_manage');
assert.deepEqual(manage,[604,38,160,31],'Management belongs in the free header space');
assert(manage[0]+manage[2]+6<=members[0],'Management must not overlap member navigation');
for(let index=1;index<=6;index++) {
 const [x,y,w,h]=rect('th_group_choice_'+index);
 assert.equal(h,64,'Two-line rows need a taller hitbox and background');
 assert(x>=16 && x+w<=1044 && y>=46 && y+h<=256,'Picker choices stay above the footer');
}
assert(!full.includes('id="th_group_choice_7"'));
const choice=full.match(/<th_group_choice_1\s[^>]*id="th_group_choice_1"[\s\S]*?<\/th_group_choice_1>/)[0];
assert(choice.includes('font_m_font_name="body"') && choice.includes('fontcat_name="body_16"') && choice.includes('font_m_leading="1"'));
assert.deepEqual(members,[770,38,145,31],'Members belongs beside Groups in the header');
assert.equal(members[1],groups[1]);
assert(members[0]+members[2]+6<=groups[0],'Header navigation must not overlap');
assert.deepEqual(first,[176,442,150,48],'Draft action leaves room for the explicit terms toggle');
const actionButtons=['th_group_terms','th_group_formalize','th_group_discuss','th_group_order','th_group_approve','th_group_cancel','th_speak'];
for(const [index,id] of actionButtons.entries()) {
 const [x,y,width,height]=rect(id);
 assert.equal(y,442,id+' must stay in the bottom action row');
 assert.equal(height,48,id+' must retain a readable button height');
 assert(x>=20 && x+width<=1080,id+' must fit inside the panel');
 if(index) {
  const previous=rect(actionButtons[index-1]);
  assert(previous[0]+previous[2]+6<=x,'Action buttons must run left to right with a visible gap: '+id);
 }
}
assert(rect('th_group_order')[2]>=190,'The full suzerain decision label needs enough width');
const {list,row}=conversationLayouts(native);
const stockLog=readEntry('D:/Steam/steamapps/common/Total War WARHAMMER III/data/ui3.pack','ui\\dev_ui\\custom_dev_ui\\twitch_test.twui.xml').toString();
assert(stockLog.includes('context_function_id="self.ScrollToValue(999999,true)"'),'The engine log view provides the native scroll command reference');
assert(list.includes('context_function_id="self.ScrollToValue(999999,true)"') && list.includes('value="TalkHammerHistoryLatest"'),'History must use the stock native Listview command');
assert(list.includes('self.ScrollByValue(-40,true)') && list.includes('self.ScrollByValue(40,true)'));
for(const id of ['Listview','List','VSlider','VSliderHandle','SliderIncrementButton','SliderDecrementButton']) assert(list.includes('callback_id="'+id+'"'));
assert(list.includes('clipchildren="true"') && list.includes('height="302"') && list.includes('dimensions="20.00,250.00"'));
assert(row.includes('id="th_history_entry"') && row.includes('width="695"') && !row.includes('Never split'));
console.log('Conversation layout: native wheel/thumb/arrow callbacks, clip, multiline rows, stock drag and ordered bottom actions passed');
