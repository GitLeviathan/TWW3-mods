"""Run from this directory after node verify.mjs. Requires Lupa (Lua 5.1)."""
import json
import os
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

if os.environ.get('TWW3_PYTHON_LIBS'):
    sys.path.insert(0, os.environ['TWW3_PYTHON_LIBS'])
from lupa.lua51 import LuaRuntime

entries = json.loads(Path('.build-cache/verify.json').read_text(encoding='utf-8'))
lua_count = 0
for name, source in entries.items():
    if name.endswith('.lua'):
        lua = LuaRuntime()
        lua.eval('function(s,n) local f,e=loadstring(s,n); assert(f,e) end')(source, name)
        lua_count += 1
    elif name.endswith('.xml'):
        ET.fromstring(source)
tests = sorted(Path('.').glob('*.test.lua'))
layout=ET.fromstring(entries['ui\\talkhammer\\th_panel.twui.xml'])
def rect(identifier):
    element=next(e for e in layout.iter() if e.get('id')==identifier)
    print(identifier, element.attrib) if os.environ.get('TWW3_LAYOUT_DEBUG') else None
    x,y=map(float,element.get('offset').split(','))
    state=next(e for e in element.iter() if e.get('width') and e.get('height'))
    return x,y,float(state.get('width')),float(state.get('height'))
send=rect('th_speak')
assert rect('th_history_host') == (20,70,730,302)
assert not any(e.get('id') in ('th_drag_left','th_drag_right') for e in layout.iter())
history_layout=ET.fromstring(entries['ui\\talkhammer\\th_history_list.twui.xml'])
callbacks={e.get('callback_id') for e in history_layout.iter() if e.get('callback_id')}
assert {'Listview','List','VSlider','VSliderHandle','SliderIncrementButton','SliderDecrementButton'} <= callbacks
for identifier in ['members','manage','terms','order','approve','confirm','adopt','formalize','discuss','cancel']:
    button=rect('th_group_'+identifier)
    assert button[0]+button[2]<=send[0] or button[0]>=send[0]+send[2] or button[1]+button[3]<=send[1] or button[1]>=send[1]+send[3], identifier+' overlaps Send'
first,second,third=map(rect,['th_group_formalize','th_group_discuss','th_group_approve'])
assert first[0]+first[2]<=second[0] and second[0]+second[2]<=third[0]
order=rect('th_group_order')
assert order[1]==first[1] and second[0]+second[2]<=order[0] and order[0]+order[2]<=third[0]
assert rect('th_group_adopt')==first and rect('th_group_confirm')==third
assert rect('th_group_terms')==(20,442,150,48)
assert first==(176,442,150,48) and second==(332,442,130,48) and third==(664,442,122,48)
assert order==(468,442,190,48)
assert rect('th_group_terms')[0]+rect('th_group_terms')[2]+6<=first[0]
manage,members,groups=map(rect,['th_group_manage','th_group_members','th_group_open'])
assert manage==(604,38,160,31)
assert manage[0]+manage[2]+6<=members[0] and members[0]+members[2]+6<=groups[0]
for test in tests:
    print(test.name, flush=True)
    lua = LuaRuntime()
    lua.execute("os.setlocale('C')")
    args = ()
    if test.name == 'gift-chronicle.test.lua':
        args = (entries['script\\talkhammer\\lib\\chronicle.lua'], entries['script\\talkhammer\\lib\\lang_ru.lua'])
    if test.name in {'packed-dialogue.test.lua', 'host-audience.test.lua'}:
        args = (entries['script\\talkhammer\\lib\\ruler.lua'],)
    if test.name == 'packed-scroll-ticker.test.lua':
        args = (entries['script\\talkhammer\\main.lua'],)
    lua.execute(test.read_text(encoding='utf-8'), *args)
print(f'PASS: {len(tests)} suites, {lua_count} packaged Lua chunks, XML parsed')
