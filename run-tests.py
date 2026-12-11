"""Run repository Lua 5.1 tests with the available Windows runtime."""
import os
import sys
from pathlib import Path

sys.path.insert(0, r'D:\ChatGPT\TWW3\tools\lua313')
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent
for name in sys.argv[1:]:
    path = (root / name).resolve()
    os.chdir(path.parent)
    print(f'RUN {path.relative_to(root)}', flush=True)
    LuaRuntime().execute(path.read_text(encoding='utf-8-sig'))
os.chdir(root)
