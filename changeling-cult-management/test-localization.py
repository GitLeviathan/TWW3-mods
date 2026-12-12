"""Run the Lua 5.1 suites and audit every custom Russian source literal."""
import json
import os
from pathlib import Path
import re
import sys

folder = Path(__file__).resolve().parent
sys.path.insert(0, str(folder.parents[1] / "tools" / "lua313"))
from lupa.lua51 import LuaRuntime

os.chdir(folder)
locale = LuaRuntime().execute((folder / "localization.lua").read_text(encoding="utf-8"))
strings = set()
cyrillic = re.compile("[А-Яа-яЁё]")
literal = re.compile(r'"(?:[^"\\]|\\.)*"')
for filename in ("campaign.lua", "catalog.lua"):
    source = (folder / filename).read_text(encoding="utf-8")
    for match in literal.finditer(source):
        value = json.loads(match[0])
        if cyrillic.search(value):
            strings.add(value)
            if filename == "campaign.lua" and match.start() > source.index("local preset ="):
                assert source[:match.start()].endswith("tr("), f"Untranslated runtime literal: {value!r}"
for value in strings:
    translated = locale.text(value)
    assert translated != value and not cyrillic.search(translated), f"Missing English: {value!r}"
    placeholders = r"%[-+0-9.]*[a-z]"
    assert re.findall(placeholders, value) == re.findall(placeholders, translated), value
print(f"English dictionary covers all {len(strings)} Russian literals; format substitutions preserved", flush=True)
for filename in ("localization.test.lua", "management.test.lua", "native-state.test.lua", "native-upgrades.test.lua", "campaign-language.test.lua"):
    LuaRuntime().execute((folder / filename).read_text(encoding="utf-8"))
    print(f"PASS {filename}", flush=True)
