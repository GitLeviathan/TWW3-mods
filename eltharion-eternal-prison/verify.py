"""Run the actual Lua 5.1 suites; --package also inspects the built PFH5."""
import os
from pathlib import Path
import sys

sys.path.insert(0, os.environ.get("TWW3_LUPA_PATH", "D:/ChatGPT/TWW3/tools/lua313"))
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent
os.chdir(root)
tests = sorted(root.glob("*.test.lua"))
assert tests, "No Lua tests found"
for test in tests:
    print(test.name, flush=True)
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(test.read_text(encoding="utf-8"))
print(f"PASS: {len(tests)} Lua 5.1 suites")
