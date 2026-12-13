from pathlib import Path
import struct
import sys
import xml.etree.ElementTree as ET
sys.path.insert(0, r'D:\ChatGPT\TWW3\tools\lua313')
from lupa.lua51 import LuaRuntime

data=(Path(__file__).parent/'skaven_undercity_management.pack').read_bytes()
assert data[:4]==b'PFH5'
p=28+struct.unpack_from('<I',data,12)[0]
offset=p+struct.unpack_from('<I',data,20)[0]
entries={}
for _ in range(struct.unpack_from('<I',data,16)[0]):
    size=struct.unpack_from('<I',data,p)[0]
    assert data[p+4]==0
    end=data.index(0,p+5)
    name=data[p+5:end].decode()
    entries[name]=data[offset:offset+size]
    offset+=size
    p=end+1
lua=LuaRuntime()
for name,content in entries.items():
    if name.endswith('.lua'):
        lua.eval('function(s) local f,e=loadstring(s); assert(f,e) end')(content.decode())
    if name.endswith('.xml'):
        doc=ET.fromstring(content)
        definitions=doc.find('components')
        refs={element.attrib['this'] for element in definitions}
        for element in doc.find('hierarchy').iter():
            if element.tag!='hierarchy':
                assert element.attrib['this'] in refs,(name,element.tag)
        guids=[element.attrib['uniqueguid'] for element in doc.iter() if 'uniqueguid' in element.attrib]
        assert len(guids)==len(set(guids)),name
panel=ET.fromstring(entries['ui\\campaign ui\\skaven_undercity_management\\panel.twui.xml'])
ids={e.attrib['id'] for e in panel.find('components')}
for name in ['gold','food','warp','spread','stealth','capture','landmark','projects','preset','review','clear','close','mode','preset_save','change_type','filter_tier','filter_max_cost','filter_max_turns','filter_min_targets','filter_max_discovery','filter_max_payback']:
    assert 'umgr_'+name in ids,name
for i in range(1,6):
    for name in ['row_bg','row_selection','place','building','effect','price','pick','preset_city','preset_pick']:
        assert f'umgr_{name}{i}' in ids
for i in range(1,17):
    assert f'umgr_preset_option{i}' in ids
assert panel.find('.//callback_with_context[@callback_id="StoredPositionCallback"]') is not None
assert 'script\\campaign\\mod\\skaven_undercity_management.lua' in entries
assert not any('changeling_cult_management' in name for name in entries)
# Icon controls must stay legible in every state without the engine's text baseline.
for name in ['previous','next','queue_previous','queue_next','preset_previous','preset_next','picker_previous','picker_next','close','city_previous','city_next','details_previous','details_next']:
    control=panel.find(f"components/umgr_{name}")
    images={image.attrib['this']:image.attrib['imagepath'].replace('/','\\') for image in control.find('componentimages')}
    for state in ['active','selected','inactive']:
        element=control.find(f'states/{state}')
        assert element.find('component_text') is None,(name,state,'text baseline on icon button')
        icons=[image for image in element.find('imagemetrics') if images[image.attrib['componentimage']] in entries]
        assert len(icons)==1,(name,state,'missing or duplicate icon')
        icon=icons[0]
        texture=entries[images[icon.attrib['componentimage']]]
        assert texture[:8]==b'\x89PNG\r\n\x1a\n',(name,state)
        width,height=struct.unpack_from('>II',texture,16)
        assert (width,height)==(int(icon.attrib['width']),int(icon.attrib['height'])),(name,state,'stretched icon')
        x,y=map(float,icon.attrib['offset'].split(','))
        bw,bh=int(element.attrib['width']),int(element.attrib['height'])
        assert x>=0 and y>=0 and x+width<=bw and y+height<=bh,(name,state,'icon outside button')
        assert x*2+width==bw and y*2+height==bh,(name,state,'icon is not centered')
print(f'Skaven manager packed layout: {len(entries)} entries, linked controls, distinct GUIDs, movable panel, centered stateful icons and Lua 5.1 syntax passed')

for name in ['capture','landmark','view_list','view_city','city_all','city_previous','city_next','filters','horizon','income','queue_toggle','details_close']:
    assert 'umgr_'+name in ids,name
for i in range(1,4):
    for name in ['alt_pick','alt_building','alt_effect','alt_price','detail']:
        assert f'umgr_{name}{i}' in ids
components={e.attrib['id']:e for e in panel.find('components')}
def xpos(name): return float(components['umgr_'+name].attrib['offset'].split(',')[0])
assert xpos('preset') > xpos('warp'), 'Preset is the rightmost native section'
assert xpos('alt_building1') > xpos('building1'), 'Income alternatives occupy separate columns'

# The stock frame has an asymmetrical transparent canvas. Check the visible
# midpoint in every state, independently of the already centered icon.
frame_count = 0
for name, component in components.items():
    images = {image.attrib['this']: image.attrib['imagepath'] for image in component.findall('componentimages/component_image')}
    for state_name in ['active', 'selected', 'inactive']:
        state = component.find(f'states/{state_name}')
        if state is None:
            continue
        skin_path = f'ui/skins/default/button_square_medium_text_{state_name}.png'
        frames = [image for image in state.findall('imagemetrics/image') if images[image.attrib['componentimage']] == skin_path]
        if not frames:
            continue
        assert len(frames) == 1, (name, state_name)
        frame = frames[0]
        width, height = int(state.attrib['width']), int(state.attrib['height'])
        assert (int(frame.attrib['width']), int(frame.attrib['height'])) == (width, height)
        x, y = map(float, frame.attrib['offset'].split(','))
        assert abs(y + height * 17.5 / 46 - height / 2) <= 0.5 and x == 0, (name, state_name, 'visible frame off-center')
        assert y + height * 33 / 46 <= height, (name, state_name, 'visible frame outside control')
        margins = [float(value) for value in frame.attrib['margin'].split(',')]
        assert margins[1] == margins[3] and 2 * margins[1] < width, (name, state_name, 'frame caps overlap')
        caption = state.find('component_text')
        if caption is not None:
            assert caption.get('texthalign') == caption.get('textvalign') == 'Center', (name, state_name)
            left, right = map(float, caption.attrib['textxoffset'].split(','))
            assert left == right == 8, (name, state_name)
        frame_count += 1
assert frame_count > 200, frame_count
print(f'{frame_count} stock frame states checked for visible centering, fitting caps and symmetric text insets')

# Match the visible row artwork to the work area, including its selected state.
sidebar_right = xpos('city_bg') + int(components['umgr_city_bg'].find('states/active').get('width'))
for i in range(1, 6):
    for kind in ['row', 'income']:
        for style in ['bg', 'selection']:
            name = f'{kind}_{style}{i}'
            for prefix in ['', 'city_']:
                control = components['umgr_' + prefix + name]
                state = control.find('states/active')
                art = state.find('imagemetrics/image')
                left = xpos(prefix + name)
                assert left == (sidebar_right + 8 if prefix else 18), control.get('id')
                assert left + int(art.get('width')) == 1262, control.get('id')
                assert control.get('visible') == 'false' and state.get('interactive') == 'false', control.get('id')
print('Ordinary and income row backgrounds, including selection, stay clear of the sidebar in city view')
