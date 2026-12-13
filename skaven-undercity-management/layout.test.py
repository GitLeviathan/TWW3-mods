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
for name in ['view_cities','view_work','hide_completed','work_all','work_income','work_spread','work_remove',
             'preset','review','clear','close','mode','preset_save','slot_panel','slot_heading','slot_close']:
    assert 'umgr_'+name in ids,name
for i in range(1,5):
    for name in ['city_name','city_status','work_open','queue_item','queue_remove','preset_slot']:
        assert f'umgr_{name}{i}' in ids
for i in range(1,17):
    assert f'umgr_city_slot{i}' in ids and f'umgr_preset_option{i}' in ids
assert panel.find('.//callback_with_context[@callback_id="StoredPositionCallback"]') is not None
assert 'script\\campaign\\mod\\skaven_undercity_management.lua' in entries
assert not any('changeling_cult_management' in name for name in entries)
# Icon controls must stay legible in every state without the engine's text baseline.
for name in ['overview_previous','overview_next','choice_previous','choice_next','queue_previous','queue_next',
             'preset_previous','preset_next','picker_previous','picker_next','close','details_previous','details_next']:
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

components={e.attrib['id']:e for e in panel.find('components')}
owner=components['skaven_undercity_management'].find('states/active')
panel_size=(int(owner.attrib['width']),int(owner.attrib['height']))
assert panel_size==(1120,684)
for id,component in components.items():
    if not id.startswith('umgr_'):
        continue
    x,y=map(float,component.attrib['offset'].split(','))
    active=component.find('states/active')
    w,h=int(active.get('width')),int(active.get('height'))
    assert 0<=x and 0<=y and x+w<=panel_size[0] and y+h<=panel_size[1],id
for row in range(4):
    slots=[components[f'umgr_city_slot{row*4+col+1}'] for col in range(4)]
    boxes=[(*map(float,slot.get('offset').split(',')),int(slot.find('states/active').get('width'))) for slot in slots]
    assert len({y for x,y,w in boxes})==1
    assert all(a[0]+a[2]<b[0] for a,b in zip(boxes,boxes[1:]))
for index in range(1,17):
    marker=components[f'umgr_city_upgrade{index}']
    slot=components[f'umgr_city_slot{index}']
    slot_x,slot_y=map(float,slot.get('offset').split(','))
    icon_x,icon_y=map(float,marker.get('offset').split(','))
    state=marker.find('states/active')
    assert marker.get('visible')=='false' and state.get('interactive')=='false'
    assert int(marker.get('priority'))>int(slot.get('priority'))
    image=state.find('imagemetrics/image')
    icon_path=marker.find('componentimages/component_image').get('imagepath').replace('/',chr(92))
    assert struct.unpack_from('>II',entries[icon_path],16)==(13,12)
    assert (int(image.get('width')),int(image.get('height')))==(13,12)
    assert (icon_x-slot_x,icon_y-slot_y)==(200,4)
    for slot_state in slot.find('states'):
        right_inset=float(slot_state.find('component_text').get('textxoffset').split(',')[1])
        slot_right=slot_x+int(slot_state.get('width'))
        assert slot_right-right_inset<icon_x and icon_x+13<slot_right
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
assert frame_count > 100, frame_count
print(f'{frame_count} stock frame states checked for visible centering, fitting caps and symmetric text insets')
