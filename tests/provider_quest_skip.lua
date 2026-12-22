local Q=QuestPilot
Q:Initialize()
for i=1,12000 do TEST_TIME=TEST_TIME+.016;Q:Tick(.016);if Q.plan and not Q.job and not Q.pending then break end end
assert(Q.knowledge.ready)
local s=Q.Util.Copy(Q.snapshot)
s.level=38;s.classID=3;s.raceID=2;s.faction="Horde";s.completed={[6522]=true};s.quests={};s.offered={};s.items={}
s.historyKnown=true;s.inInstance=false;s.position={mapID=1413,x=.45,y=.70}
for _,id in ipairs({6521,97196}) do s.quests[id]={title=Q.Journeys.Name(id,Q.knowledge,s),ready=false,objectives={}} end
Q.snapshot=s;Q.MenuUI.dungeonSnapshot=nil
local d,m=Q.DungeonUI,Q.MenuUI
m:Open("dungeons","rfd");m.questSelected=93604;m:Refresh()
local row=d:CurrentRow();assert(row.id==93604 and #row.descriptor.sequence==10)
assert(row.descriptor.sequence[1]==92914,"Expected Strange Pillars as first prerequisite")
local ids=Q.DungeonBrowser.SkipIDs(row,Q.knowledge)
assert(Q.state:Change("skipChain",93604,ids))
local p=Q.state.char.preferences
for _,id in ipairs({92914,96010,96018,93016,93394,93341,93594,93404,93601,93604}) do
    assert(Q.State.IsSkipped(p,id),"Missing Agamaggan chain step "..id)
end
for _,id in ipairs({6626,3341,97196,3523,3525,6521}) do assert(not Q.State.IsSkipped(p,id),"Unrelated RFD quest skipped "..id) end
local function check()
    local route=Q.Journeys.Dungeon("rfd",Q.knowledge,s,p,nil,true)
    for _,part in ipairs(route.routes) do assert(part.id~=93604) end
    for _,r in ipairs(route.checklist.rows) do if r.id==93604 then assert(r.part.skipped and not r.canFollow and not r.ready) end end
    assert(not Q.Journeys.MissingPreparation(route.checklist):find(Q.Journeys.Name(93604,Q.knowledge,s),1,true))
    assert(not route.task or not Q.State.IsSkipped(p,route.task.id))
end
check()
-- Even a live/ready middle stage cannot reactivate the skipped chain.
s.quests[93394]={title=Q.Journeys.Name(93394,Q.knowledge,s),ready=true,objectives={}}
check()
local circuit=Q.DungeonCircuit.Build(Q.knowledge,s,p)
for _,r in ipairs(circuit.rows) do assert(r.id~=93394) end
assert(Q.state:Change("restoreChain",93604))
assert(not Q.State.IsSkipped(p,92914) and not Q.State.IsSkipped(p,93394))
print("PASS real Forever RFD: ten-stage Agamaggan chain skipped/restored; independent quests and live quest state preserved ("..GetLocale()..")")
