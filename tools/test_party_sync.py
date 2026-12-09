"""Two independent Lua clients exchange actual PartySync protocol packets.

No live game chat/network calls. The transport is a recorded in-memory queue.
"""
from collections import deque
from pathlib import Path
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
queue, sent = deque(), []


def send(sender, prefix, message, channel, target):
    assert prefix == "QPSync1" and channel == "WHISPER" and len(message.encode()) <= 180
    assert "Local quest" not in message and "Local objective" not in message
    row = (sender, prefix, message, channel, target)
    sent.append(row)
    queue.append(row)


def client(name, other):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute((ROOT / "tests/harness.lua").read_text("utf-8"))
    loader = lua.eval("function(source,name,ns) local f,e=loadstring(source,name);assert(f,e);f('QuestPilot',ns) end")
    ns = lua.table()
    for line in (ROOT / "QuestPilot/QuestPilot.toc").read_text("utf-8").splitlines():
        if line and not line.startswith("#"):
            loader((ROOT / "QuestPilot" / line).read_text("utf-8"), line, ns)
    lua.globals().CLIENT_NAME = name
    lua.globals().CLIENT_GUID = "Player-1-" + name
    lua.globals().REMOTE_NAME = other
    lua.globals().REMOTE_GUID = "Player-1-" + other
    lua.globals().SEND_PACKET = send
    lua.execute((ROOT / "tests/party_sync_client.lua").read_text("utf-8"))
    return lua


clients = {"Leader": client("Leader", "Follower"), "Follower": client("Follower", "Leader")}
leader, follower = clients["Leader"], clients["Follower"]
now = 0


def pump():
    for _ in range(50):
        if not queue:
            return
        sender, prefix, message, channel, target = queue.popleft()
        clients[target.split("-", 1)[0]].globals().RECEIVE(prefix, message, channel, sender + "-TestRealm")
    raise AssertionError("Sync feedback loop")


def tick(seconds=2):
    global now
    for _ in range(seconds):
        now += 1
        for lua in clients.values():
            lua.globals().TEST_TIME = now
            lua.globals().TICK()
        pump()


def check(lua, code):
    lua.execute(code)


check(leader, "assert(QuestPilot.PartySync:SetLead())")
check(follower, "assert(QuestPilot.PartySync:SetFollow('Player-1-Leader'))")
pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='idle')")
leader.globals().SELECT_QUEST(880001);pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='following' and QuestPilot:CurrentTask().id==880001);assert(QuestPilot:CurrentTask().location.x==.7)")
check(leader, "assert(QuestPilot.PartySync.peers['Player-1-Follower'].status=='following');assert(QuestPilot:CurrentTask().location.x==.3)")
print("PASS real two-client selection and ACK; follower computes its own destination")

check(follower, "LIVE.quests[880002].ready=true")
leader.globals().SELECT_QUEST(880002);pump();tick()
check(follower, "assert(QuestPilot:CurrentTask().id==880002 and QuestPilot:CurrentTask().action=='turnin')")
check(leader, "assert(QuestPilot:CurrentTask().action=='objective')")
tick(17)
check(leader, "assert(QuestPilot.PartySync.peers['Player-1-Follower'].status=='following')")
print("PASS independent completion and heartbeat ACK without feedback or repeated routing")

check(follower, "LIVE.quests[880003]=nil")
leader.globals().SELECT_QUEST(880003);pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='missing' and QuestPilot:CurrentTask().id==880002)")
check(leader, "assert(QuestPilot.PartySync.peers['Player-1-Follower'].status=='missing')")
check(follower, "LIVE.completed[880003]=true;QuestPilot.PartySync:Request()")
pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='done' and QuestPilot:CurrentTask().id==880002)")
print("PASS missing/already-turned-in quests do not invent progress or replace local navigation")

check(follower, "QuestPilot.state.char.activityMode='dungeons';QuestPilot.state.char.journey={kind='dungeon',key='sm'}")
leader.globals().SELECT_QUEST(880001);pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='busy' and QuestPilot.state.char.journey.kind=='dungeon')")
check(follower, "QuestPilot.state.char.activityMode='leveling';QuestPilot.state.char.journey=nil;QuestPilot.PartySync:Request()")
pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='following' and QuestPilot:CurrentTask().id==880001)")
check(follower, "COMBAT=true")
leader.globals().SELECT_QUEST(880002);pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='combat' and QuestPilot:CurrentTask().id==880001)")
check(follower, "COMBAT=false")
tick()
check(follower, "assert(QuestPilot.PartySync.status=='following' and QuestPilot:CurrentTask().id==880002)")
print("PASS dungeon scope and fresh deferred application after combat")

check(follower, "QuestPilot.state.char.preferences.deferred[880001]={reason='manual'}")
leader.globals().SELECT_QUEST(880001);pump();tick()
check(follower, "assert(QuestPilot.PartySync.status=='paused');assert(QuestPilot.state.char.preferences.deferred[880001])")
check(follower, "QuestPilot.state.char.preferences.deferred[880001]=nil")
follower.globals().SELECT_QUEST(880001);pump();tick()
check(follower, "assert(QuestPilot.PartySync.role=='off' and QuestPilot.PartySync.status=='manual')")
leader.globals().SELECT_QUEST(880002);pump();tick()
check(follower, "assert(QuestPilot:CurrentTask().id==880001)")
print("PASS local exclusions/deferrals and manual quest selection take priority")

check(follower, "assert(QuestPilot.PartySync:SetFollow('Player-1-Leader'))")
pump();tick()
check(follower, "SlashCmdList.QUESTPILOT('stop');assert(QuestPilot.PartySync.role=='off' and not QuestPilot.state.char.journey)")
pump();tick(17)
check(follower, "assert(QuestPilot.PartySync.role=='off' and not QuestPilot.state.char.journey)")
print("PASS manual /qp stop stays stopped after a full heartbeat interval")

check(follower, "assert(QuestPilot.PartySync:SetFollow('Player-1-Leader'))")
pump();tick()
check(follower, "COMBAT=true")
leader.globals().SELECT_QUEST(880001);pump();tick()
check(follower, "PARTY_PRESENT=false;COMBAT=false")
tick()
check(follower, "assert(QuestPilot.PartySync.role=='off' and not QuestPilot.PartySync.received)")
check(follower, "PARTY_PRESENT=true")
tick()
check(follower, "assert(QuestPilot.PartySync.role=='off')")
print("PASS leader leaving the party revokes consent and pending combat commands")

check(follower, "assert(QuestPilot.PartySync:SetFollow('Player-1-Leader'))")
pump();tick()
check(leader, "QuestPilot.PartySync:Stop()")
pump();tick()
check(follower, "assert(QuestPilot.PartySync.role=='off' and QuestPilot.PartySync.status=='leader_off')")
for lua in clients.values():
    check(lua, "assert(#QuestPilot.errors==0,table.concat(QuestPilot.errors,'\\n'))")
print(f"PASS leader stop notification; {len(sent)} bounded packets, no live messages sent")

check(leader, "assert(QuestPilot.PartySync:SetLead())")
check(follower, "assert(QuestPilot.PartySync:SetFollow('Player-1-Leader'))")
pump();tick()
follower.execute((ROOT / "tests/party_sync_denials.lua").read_text("utf-8"))
queue.clear()

# Rapid leader changes retain only the last pending choice per opted-in peer.
check(leader, "QuestPilot.PartySync.lastSend=TEST_TIME;for i=1,50 do QuestPilot.PartySync:Selected({kind='quest',id=i%2==0 and 880002 or 880001}) end;assert(#QuestPilot.Util.Keys(QuestPilot.PartySync.outbox)==1)")
before = len(sent)
leader.globals().TEST_TIME += 1
leader.globals().TICK()
assert len(sent) == before + 1 and "|880002|" in sent[-1][2]
queue.clear()
check(leader, """
    local sync=QuestPilot.PartySync;local original=C_ChatInfo.SendAddonMessage;local attempts=0
    C_ChatInfo.SendAddonMessage=function()attempts=attempts+1;return false end
    sync:Selected({kind='quest',id=880001})
    for i=1,4 do TEST_TIME=TEST_TIME+1;sync:Tick() end
    assert(attempts==3 and next(sync.outbox)==nil and sync.status=='send_error')
    C_ChatInfo.SendAddonMessage=original
""")
print("PASS latest-choice coalescing, one-message/second cap and bounded failure retries")

for locale, expected in (("ruRU", "Вести группу"), ("enUS", "Lead party")):
    ui = client("Follower", "Leader")
    ui.globals().QuestPilot.state.char.preferences.uiLocale = locale
    check(ui, "QuestPilot.PartySyncUI:Open();assert(QuestPilot.PartySyncUI.frame:IsShown());assert(#QuestPilot.errors==0)")
    assert ui.globals().QuestPilot.PartySyncUI.lead.GetText(ui.globals().QuestPilot.PartySyncUI.lead) == expected
    check(ui, """
        local row=QuestPilot.PartySyncUI.rows[1]
        row:GetScript('OnClick')()
        assert(QuestPilot.PartySync.role=='follow' and QuestPilot.PartySync.leader.guid=='Player-1-Leader')
        assert(QuestPilot.PartySyncUI.status:GetStringHeight()<=QuestPilot.PartySyncUI.status:GetHeight())
    """)
print("PASS Russian/English party window and explicit Follow click")
