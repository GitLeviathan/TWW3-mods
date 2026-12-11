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
                for attribute in ('this', 'uniqueguid', 'currentstate', 'defaultstate', 'componentimage'):
                    value = element.get(attribute)
                    if value:
                        assert re.fullmatch(r'[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{16}', value), f'Invalid TWUI GUID: {name} {value}'
            identifiers = [e.get('id') for e in layout.iter() if e.get('id')]
            assert len(identifiers) == len(set(identifiers)), f'Duplicate component IDs: {name}'
            if name.endswith('open.twui.xml'):
                opener = next(e for e in layout.iter() if e.get('id') == 'epr_open')
                assert next(opener.iter('component_text')) is not None
                assert next(e for e in opener.iter() if e.get('name') == 'active').get('interactive') == 'true'
    print(f"PASS: packaged Lua compiles; {len(entries)-1} XML layouts parse; opener is interactive")
