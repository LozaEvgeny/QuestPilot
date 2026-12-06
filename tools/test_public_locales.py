"""Cold-start the distributable without external addons or private farming data."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
for client, saved, expected in (
    ("enUS", "auto", "enUS"), ("enGB", "auto", "enUS"),
    ("ruRU", "auto", "ruRU"), ("enUS", "ruRU", "ruRU"),
    ("ruRU", "enUS", "enUS"),
):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute((ROOT / "tests/harness.lua").read_text("utf-8"))
    lua.globals().TEST_LOCALE = client
    lua.globals().SAVED_UI = saved
    lua.globals().EXPECTED_UI = expected
    lua.execute('GetLocale=function() return TEST_LOCALE end')
    namespace = lua.table()
    loader = lua.eval("function(s,n,q) return assert(loadstring(s,n))('QuestPilot',q) end")
    for line in (ROOT / "QuestPilot/QuestPilot.toc").read_text("utf-8").splitlines():
        if line and not line.startswith("#"):
            loader((ROOT / "QuestPilot" / line).read_text("utf-8"), line, namespace)
    lua.execute((ROOT / "tests/public_locales.lua").read_text("utf-8"))
    print(f"PASS public build: client={client}, saved={saved}, UI={expected}")
