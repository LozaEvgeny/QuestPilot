"""Run our Lua sources under Lua 5.1; never load player-exported Lua."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
runtime = LuaRuntime(unpack_returned_tuples=True)
runtime.execute((ROOT / "tests/harness.lua").read_text(encoding="utf-8"))
namespace = runtime.table()
files = [line.strip() for line in (ROOT / "QuestPilot/QuestPilot.toc").read_text(encoding="utf-8").splitlines()
         if line.strip() and not line.startswith("#")]
loader = runtime.eval("function(source, name, ns) local f,e=loadstring(source,name); assert(f,e); return f('QuestPilot',ns) end")
for filename in files:
    loader((ROOT / "QuestPilot" / filename).read_text(encoding="utf-8"), filename, namespace)
for path in sorted((ROOT / "tests").glob("test_*.lua")):
    loader(path.read_text(encoding="utf-8"), path.name, namespace)
runtime.execute("RunTests()")
print(f"Compiled {len(files)} addon modules with Lua 5.1.")
