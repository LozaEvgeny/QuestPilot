local Q=QuestPilot;local sync=Q.PartySync
assert(sync.role=="follow" and sync.received)
local fs,ls,seq=sync.session,sync.leaderSession,sync.lastSequence
local function packet(f,l,s,id) return sync:Packet("STATE",f,l,s,id) end
local function unchanged(text,sender,channel,prefix)
    local before=Q.Util.JSON(Q.state.char)
    local oldSeq=sync.lastSequence
    TEST_TIME=TEST_TIME+3 -- do not accidentally test the rate limiter instead of validation
    sync:Receive(prefix or "QPSync1",text,channel or "WHISPER",sender or "Leader-TestRealm")
    assert(Q.Util.JSON(Q.state.char)==before,"Rejected message changed navigation/preferences")
    assert(sync.lastSequence==oldSeq,"Rejected message advanced the sequence")
end
local valid=packet(fs,ls,seq+1,880002)
unchanged(valid,"Stranger-TestRealm")
unchanged(valid,"Leader-OtherRealm")
unchanged(valid,nil,"PARTY")
unchanged(valid,nil,"GUILD")
unchanged(valid,nil,nil,"OtherAddon")
unchanged(packet(fs+1,ls,seq+1,880002))
if fs>1 then unchanged(packet(fs-1,ls,seq+1,880002)) end
unchanged(packet(fs,ls,0,880002))
unchanged("2|STATE|1|1|1|880002|"..Q.version)
unchanged("1|STATE|"..fs.."|"..ls.."|"..(seq+1).."|2147483647|"..Q.version)
unchanged("1|STATE|"..fs.."|"..ls.."|"..(seq+1).."|-5|"..Q.version)
unchanged("1|STATE|"..fs.."|"..ls.."|"..(seq+1).."|1e4|"..Q.version)
unchanged("1|EXEC|"..fs.."|"..ls.."|"..(seq+1).."|880002|"..Q.version)
unchanged("return loadstring('error(1)')()")
unchanged(string.rep("x",181))
-- Another real party member is not the selected leader.
local oldName,oldGUID=UnitFullName,UnitGUID
UnitFullName=function(unit)if unit=="party2" then return "Other","TestRealm" end;return oldName(unit)end
UnitGUID=function(unit)if unit=="party2" then return "Player-1-Other" end;return oldGUID(unit)end
unchanged(valid,"Other-TestRealm")
UnitFullName,UnitGUID=oldName,oldGUID
-- A newer selection wins. Duplicate/conflicting/stale packets do not reroute.
TEST_TIME=TEST_TIME+3
sync:Receive("QPSync1",packet(fs,ls,seq+2,880002),"WHISPER","Leader-TestRealm")
assert(Q:CurrentTask().id==880002)
local paths=#PATHS
unchanged(packet(fs,ls,seq+1,880001))
unchanged(packet(fs,ls,seq+2,880001))
sync:Receive("QPSync1",packet(fs,ls,seq+2,880002),"WHISPER","Leader-TestRealm")
assert(#PATHS==paths,"Duplicate state restarted navigation")
-- Every protected local scope rejects a valid, authenticated newer choice.
for _,mode in ipairs({"dungeons","class","farming"}) do
    Q.state.char.activityMode=mode
    TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
    local before=Q.Util.JSON(Q.state.char)
    sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
    assert(Q.Util.JSON(Q.state.char)==before and sync.status=="busy")
end
Q.state.char.activityMode="leveling"
for _,intent in ipairs({{kind="dungeon",key="sm"},{kind="class",id=8413},{kind="reward",id=8413},{kind="hyjal",id=8413}}) do
    Q.state.char.journey=intent
    TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
    local before=Q.Util.JSON(Q.state.char)
    sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
    assert(Q.Util.JSON(Q.state.char)==before and sync.status=="busy")
end
Q.state.char.journey=nil
for _,key in ipairs({"activeGuide","waypoint"}) do
    Q.state.char[key]=key=="activeGuide" and "sleeping_bag" or {mapID=1413,x=.4,y=.5}
    TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
    local before=Q.Util.JSON(Q.state.char)
    sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
    assert(Q.Util.JSON(Q.state.char)==before and sync.status=="busy")
    Q.state.char[key]=nil
end
IN_INSTANCE=true;TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
local before=Q.Util.JSON(Q.state.char)
sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
assert(Q.Util.JSON(Q.state.char)==before and sync.status=="busy");IN_INSTANCE=false
-- Existing pause/compact choices are not rewritten by a received command.
Q.state.char.preferences.excluded[880001]=true
TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
assert(sync.status=="paused" and Q.state.char.preferences.excluded[880001])
Q.state.char.preferences.excluded[880001]=nil;Q.state.char.preferences.compact=true
TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
assert(Q:CurrentTask().id==880001 and Q.state.char.preferences.compact==true)
-- Different addon builds never select a quest; a matching fresh state can recover.
seq=sync.lastSequence+1
unchanged("1|STATE|"..fs.."|"..ls.."|"..seq.."|880002|0.0.0-other")
assert(sync.status=="mismatch" and not sync.received)
TEST_TIME=TEST_TIME+3
sync:Receive("QPSync1",packet(fs,ls+1,seq,880002),"WHISPER","Leader-TestRealm")
assert(Q:CurrentTask().id==880002 and sync.leaderSession==ls+1)
unchanged(packet(fs,ls,seq+1,880001));ls=ls+1
-- The ninth packet in one rate window cannot change the route.
TEST_TIME=TEST_TIME+3;seq=sync.lastSequence
for i=1,8 do sync:Receive("QPSync1",packet(fs,ls,seq,880002),"WHISPER","Leader-TestRealm") end
sync:Receive("QPSync1",packet(fs,ls,seq+1,880001),"WHISPER","Leader-TestRealm")
assert(sync.lastSequence==seq and Q:CurrentTask().id==880002)
-- Offline leaders cannot apply an old queued combat selection after combat.
TEST_TIME=TEST_TIME+3;COMBAT=true
sync:Receive("QPSync1",packet(fs,ls,seq+1,880001),"WHISPER","Leader-TestRealm")
assert(sync.status=="combat")
local connected=UnitIsConnected
UnitIsConnected=function(unit)return unit~="party1"end
COMBAT=false;TEST_TIME=TEST_TIME+3;sync:Tick()
assert(sync.status=="offline" and Q:CurrentTask().id==880002)
UnitIsConnected=connected;TEST_TIME=TEST_TIME+3;sync:Tick()
assert(Q:CurrentTask().id==880002,"Reconnection applied an old combat selection")
TEST_TIME=TEST_TIME+3;seq=sync.lastSequence+1
sync:Receive("QPSync1",packet(fs,ls,seq,880001),"WHISPER","Leader-TestRealm")
assert(sync.status=="following" and Q:CurrentTask().id==880001)
-- An identical character name with a different GUID cannot keep consent.
UnitGUID=function(unit)if unit=="party1" then return "Player-2-Replacement" end;return oldGUID(unit)end
unchanged(packet(fs,ls,seq+1,880002))
sync:Tick();assert(sync.role=="off" and not sync.received)
UnitGUID=oldGUID
print("PASS party sync denials: sender/GUID/channel/versioned schema/session/order, scope and local preferences")
