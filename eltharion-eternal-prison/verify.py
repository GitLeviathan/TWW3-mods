"""Run the actual Lua 5.1 suites; --package also inspects the built PFH5."""
import os
from pathlib import Path
import sys
import json
import xml.etree.ElementTree as ET
import re

sys.path.insert(0, os.environ.get("TWW3_LUPA_PATH", "D:/ChatGPT/TWW3/tools/lua313"))
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent
os.chdir(root)
tests = sorted(root.glob("*.test.lua"))
assert tests, "No Lua tests found"
for test in tests:
    print(test.name, flush=True)
    lua = LuaRuntime(unpack_returned_tuples=True)
    args = ()
    if test.name == 'campaign.test.lua':
        entries = json.loads((root / '.build-cache/entries.json').read_text(encoding='utf-8'))
        args = (entries['script\\campaign\\mod\\codex_eltharion_eternal_prison.lua'],)
    lua.execute(test.read_text(encoding="utf-8"), *args)
print(f"PASS: {len(tests)} Lua 5.1 suites")
if "--package" in sys.argv:
    entries = json.loads((root / '.build-cache/entries.json').read_text(encoding='utf-8'))
    manifest = json.loads((root / '.build-cache/manifest.json').read_text(encoding='utf-8'))
    for name, source in entries.items():
        if name.endswith('.lua'):
            LuaRuntime().eval('function(s,n) local f,e=loadstring(s,n); assert(f,e) end')(source, name)
        elif name.endswith('.xml'):
            layout = ET.fromstring(source)
            for element in layout.iter():
                for attribute in ('this', 'uniqueguid', 'currentstate', 'defaultstate', 'componentimage', 'maskimage'):
                    value = element.get(attribute)
                    if value:
                        assert re.fullmatch(r'[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{16}', value), f'Invalid TWUI GUID: {name} {value}'
            identifiers = [e.get('id') for e in layout.iter() if e.get('id')]
            assert len(identifiers) == len(set(identifiers)), f'Duplicate component IDs: {name}'
            assert 'epr_open' not in identifiers and 'epr_close' not in identifiers
            if name.endswith(('panel.twui.xml','panel_compact.twui.xml')):
                elements = [e for e in layout.find('components') if e.get('id')]
                owner = next(e for e in elements if e.get('id').startswith('codex_'))
                owner_state = next(iter(owner.find('states')))
                width, height = float(owner_state.get('width')), float(owner_state.get('height'))
                for element in elements:
                    if element is owner or element.get('id') == 'root':
                        continue
                    x,y = map(float,element.get('offset').split(','))
                    state = next(iter(element.find('states')))
                    assert 0<=x and 0<=y and x+float(state.get('width'))<=width and y+float(state.get('height'))<=height, f'Control outside page: {name} {element.get("id")}'
                if name.endswith('panel_compact.twui.xml'):
                    assert (width,height)==(980,552)
                if name.endswith(('panel.twui.xml', 'panel_compact.twui.xml')):
                    by_id = {e.get('id'): e for e in elements}
                    local_tree = layout.find('./hierarchy/root/codex_eltharion_prison')
                    assert owner.find('./componentimages/component_image').get('imagepath').endswith('dungeon_of_athel_tamarha_bg.png')
                    assert 'epr_rune' in by_id and 'epr_selected_race_count' in by_id
                    assert all(f'epr_race_pick{i}' in by_id for i in range(1, 9))
                    for portrait in ['selected_portrait'] + [f'portrait{i}' for i in range(1, 9)]:
                        clip = by_id[f'epr_{portrait}_mask']
                        clip_art = clip.find('./componentimages/component_image')
                        assert clip.get('maskimage') == clip_art.get('this')
                        assert clip_art.get('imagepath').endswith('athel_tamarha_portrait_mask.png')
                        child = local_tree.find(f'./epr_{portrait}_mask/epr_{portrait}')
                        assert child is not None and child.get('this') == by_id[f'epr_{portrait}'].get('this')
                    nav = ('all', 'captured', 'native', 'search', 'bonuses')
                    spans = []
                    for key in nav:
                        element = by_id[f'epr_{key}']
                        x, y = map(float, element.get('offset').split(','))
                        spans.append((x, x + int(element.find('./states/active').get('width')), y))
                    assert all(current[1] < following[0] and current[2] == following[2]
                               for current, following in zip(spans, spans[1:])), 'Navigation tabs overlap or are misaligned'
                    for key in (*nav, 'transfer', 'previous', 'next', 'buy', 'confirm_buy', 'cancel_buy'):
                        for state in by_id[f'epr_{key}'].find('states'):
                            label = state.find('component_text')
                            art = state.find('./imagemetrics/image')
                            assert label.get('textvalign') == 'Center' and label.get('textyoffset') == '0.00,0.00'
                            assert art.get('offset') == '0.00,0.00'
                            assert int(art.get('height')) == int(int(state.get('height')) * 46 / 32 + 0.5)
            if name.endswith('entry.twui.xml'):
                assert 'epr_section_native' not in identifiers
                entry = next(e for e in layout.iter() if e.get('id') == 'epr_section_collection')
                owner_state = layout.find('./components/codex_eltharion_prison_entry/states/active')
                assert (owner_state.get('width'),owner_state.get('height')) == ('120','120')
                assert not list(entry.iter('component_text')), 'Round entry must have no text bar'
                art = {e.get('this'): e.get('imagepath') for e in entry.iter('component_image')}
                for state in entry.find('states'):
                    assert (state.get('width'),state.get('height')) == ('120','120')
                    assert state.get('interactive') == 'true'
                    frame = [e for e in state.iter('image') if 'building_frame' in art[e.get('componentimage')]]
                    assert len(frame)==1
                    assert (frame[0].get('width'),frame[0].get('height')) == ('132','132')
                    assert frame[0].get('offset') == '-6.00,-6.00'
                assert any(p.endswith('building_frame_hover.png') for p in art.values())
                assert any(p.endswith('dungeon_header_icon.png') for p in art.values())
    native = ET.fromstring((root / '.build-cache/native-prison.twui.xml').read_text(encoding='utf-8'))
    native_ids = {e.get('id') for e in native.iter() if e.get('id')}
    assert {'dungeon_of_athel_tamarha', 'centre_holder', 'out_ring_mask', 'outer_ring_content_holder', 'movie_holder', 'button_close', 'button_info_holder'} <= native_ids
    hud_path = root / '.build-cache/native-hud.twui.xml'
    hud = ET.fromstring(hud_path.read_text(encoding='utf-8'))
    native_bar = hud.find('./hierarchy/root/hud_campaign')
    assert native_bar.find('resources_bar_holder') is not None
    assert native_bar.find('faction_buttons_docker/button_group_management/button_athel_tamarha_dungeon') is not None
    resources = ET.fromstring((root / '.build-cache/native-resource-bar.twui.xml').read_text(encoding='utf-8'))
    assert resources.find('.//global_effect_list/template_global_effect_icon/effect_bundle_tooltip_hover') is not None
    print("PASS: packaged Lua compiles; 3 XML layouts, native prison and global-effect tooltip validated")
