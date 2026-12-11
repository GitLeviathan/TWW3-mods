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
for name in ['gold','food','warp','spread','stealth','other','projects','preset','review','clear','close','mode','preset_save','change_type','filter_tier','filter_max_cost','filter_max_turns','filter_min_targets','filter_max_discovery','filter_max_payback']:
    assert 'umgr_'+name in ids,name
for i in range(1,6):
    for name in ['row_bg','row_selection','place','building','effect','price','pick','preset_city','preset_pick']:
        assert f'umgr_{name}{i}' in ids
for i in range(1,17):
    assert f'umgr_preset_option{i}' in ids
assert panel.find('.//callback_with_context[@callback_id="StoredPositionCallback"]') is not None
assert 'script\\campaign\\mod\\skaven_undercity_management.lua' in entries
assert not any('changeling_cult_management' in name for name in entries)
print(f'Skaven manager packed layout: {len(entries)} entries, linked controls, distinct GUIDs, movable panel and Lua 5.1 syntax passed')
