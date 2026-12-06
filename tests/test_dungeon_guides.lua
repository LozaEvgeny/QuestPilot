local _,Q=...
local function fixture()
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local s={level=17,classID=4,raceID=10,faction="Horde",locale="ruRU",quests={},completed={},items={},historyKnown=true,
        position={mapID=1458,x=.5,y=.7}}
    return k,s,Q.State.New({},"dungeon-guide-tests").char.preferences
end
local function part(route,id)
    for _,r in ipairs(route.catalog) do if r.descriptor and r.descriptor.id==id then return r end end
    error("Missing quest " .. id)
end

Test("Horde preparation works without provider and keeps corrected Tabitha landmark separate",function()
    local k,s,p=fixture()
    for key,count in pairs({lordaeron=6,wc=7,sfk=3,rfc=5}) do
        local r=Q.Journeys.Dungeon(key,k,s,p)
        Eq(#r.catalog,count); assert(r.task,"No preparation for " .. key)
    end
    k.cache[92401]={id=92401,minLevel=15,pickupLocations={{mapID=1458,x=.34,y=.21}}}
    local pickup=Q.Dungeons:Pickup(92401,k,s,p)
    Eq(pickup.location.mapID,1421); Eq(pickup.canGo,true)
    Eq(k:Get(92401).pickupLocations[1].mapID,1458)
    Eq(Q.Journeys.Quest(92401,k,s,p).task.location.mapID,1421)
    s.faction="Alliance"
    local r=Q.Journeys.Dungeon("lordaeron",k,s,p)
    Eq(#r.catalog,0); Eq(r.guide,nil); Eq(r.task,nil)
end)

Test("Lordaeron collects four outside quests then uses the correct instance and live completion",function()
    local k,s,p=fixture()
    for _,id in ipairs({95216,92421,92422,92401}) do
        s.quests[id]={title="Live " .. id,ready=false,objectives={{text="0/1",type="item",finished=false}}}
    end
    local r=Q.Journeys.Dungeon("lordaeron",k,s,p)
    Eq(r.taken,4); Eq(r.phase,"enter"); Eq(r.task.dungeonEntry,true)
    Eq(r.task.location,nil); assert(r.task.destination:find("Наземные",1,true))
    assert(Q.Guide.Brief(r.task,s,k,p).destination)
    s.inInstance=true; s.instanceID=33
    Eq(Q.Journeys.Dungeon("lordaeron",k,s,p).phase,"enter")
    s.instanceID=2999
    r=Q.Journeys.Dungeon("lordaeron",k,s,p)
    assert(r.task and not r.task.dungeonEntry)
    s.quests[95216].ready=true
    Eq(part(r,95216).task.location,nil)
    r=Q.Journeys.Dungeon("lordaeron",k,s,p)
    Eq(part(r,95216).task.action,"turnin"); Eq(part(r,95216).task.location.mapID,1458)
    Eq(s.completed[95216],nil)
end)

Test("all five Unending Torment stages follow real hand-ins and resume midway",function()
    local k,s,p=fixture()
    local sequence={97288,97289,97290,97291,97292}
    for _,id in ipairs(sequence) do
        local r=Q.Journeys.Quest(97292,k,s,p)
        Eq(r.task.id,id); Eq(r.task.action,"accept")
        assert(r.task.instruction)
        s.quests[id]={title="Live " .. id,ready=false,objectives={{type="event",text="0/1",finished=false}}}
        r=Q.Journeys.Quest(97292,k,s,p)
        Eq(r.task.action,"objective"); assert(r.task.instruction)
        s.quests[id].ready=true
        r=Q.Journeys.Quest(97292,k,s,p)
        Eq(r.task.action,"turnin"); assert(r.task.instruction)
        s.quests[id]=nil; s.completed[id]=true
    end
    Eq(Q.Journeys.Quest(97292,k,s,p).done,true)
    s.completed={}; s.quests[97291]={title="Reagents",ready=false,objectives={}}
    local r=Q.Journeys.Quest(97292,k,s,p)
    Eq(r.task.id,97291); Eq(r.task.location,nil)
    assert(r.task.instruction:find("54.6, 49.6",1,true))
end)

Test("item-started quests in bags do not send the player back into a dungeon",function()
    local k,s,p=fixture()
    for _,case in ipairs({{"lordaeron",97292,97288,280438},{"lordaeron",95204,95204,275521},{"wc",3369,6981,10441}}) do
        s.items={[case[4]]=1}
        local r=Q.Journeys.Dungeon(case[1],k,s,p,{case[2]})
        Eq(r.task.id,case[3]); Eq(r.task.fromBag,true); Eq(r.task.location,nil)
        assert(not r.task.dungeonEntry)
        Eq(s.quests[case[3]],nil); Eq(s.completed[case[3]],nil)
    end
    s.inInstance=true; s.instanceID=2999; s.items={[280438]=1}
    s.quests[92401]={title="Another objective",ready=false,objectives={}}
    local inside=Q.Journeys.Dungeon("lordaeron",k,s,p,{97292,92401})
    Eq(inside.task.id,97288); Eq(inside.task.fromBag,true)
    local old=C_Item
    C_Item={GetItemCount=function(id) return id==280438 and 1 or 0 end}
    Q.GameAdapter.New(Q.State.New({},"item-read")):Enrich(s,k,{97288})
    Eq(s.items[280438],1)
    C_Item=old
end)

Test("Wailing preparation traverses every oasis and raptor prerequisite without manual unlocks",function()
    local k,s,p=fixture()
    for _,id in ipairs({870,877,880,1489,1490,914}) do
        local r=Q.Journeys.Quest(914,k,s,p)
        Eq(r.task.id,id); Eq(r.task.action,"accept")
        s.quests[id]={title="Live",ready=false,objectives={{type="event",text="Work",finished=false}}}
        r=Q.Journeys.Quest(914,k,s,p); Eq(r.task.id,id); Eq(r.task.action,"objective")
        s.quests[id].ready=true; Eq(Q.Journeys.Quest(914,k,s,p).task.action,"turnin")
        s.quests[id]=nil; s.completed[id]=true
    end
    Eq(Q.Journeys.Quest(914,k,s,p).done,true)
    Eq(Q.Journeys.Quest(1491,k,s,p).task.id,865)
    p.deferred[865]={reason="manual"}
    Eq(Q.Journeys.Quest(1491,k,s,p).task,nil)
    Eq(s.completed[865],nil)
    p.deferred[865]=nil; s.completed[865]=true
    Eq(Q.Journeys.Quest(1491,k,s,p).task.id,1491)
    s.quests[959]={title="Dock",ready=false,objectives={}}
    Eq(Q.Journeys.Quest(959,k,s,p).task.location.mapID,1413)
    s.quests[6981]={title="Shard",ready=false,objectives={}}
    local shard=Q.Journeys.Quest(3369,k,s,p)
    Eq(shard.task.id,6981); Eq(shard.task.location.x,.63)
    s.quests[6981].ready=true
    assert(math.abs(Q.Journeys.Quest(3369,k,s,p).task.location.x-.482)<.000001)
end)

Test("SFK respects level 18 quests and Vincent's indoor hand-in",function()
    local k,s,p=fixture()
    local r=Q.Journeys.Dungeon("sfk",k,s,p)
    Eq(r.task.id,1013); Eq(part(r,1098).task,nil); Eq(part(r,1014).task,nil)
    s.level=18
    r=Q.Journeys.Dungeon("sfk",k,s,p)
    assert(part(r,1098).task and part(r,1014).task)
    s.quests[1098]={title="Vincent",ready=true,objectives={}}
    r=Q.Journeys.Dungeon("sfk",k,s,p,{1098})
    Eq(r.task.dungeonEntry,true)
    s.inInstance=true; s.instanceID=33
    r=Q.Journeys.Dungeon("sfk",k,s,p,{1098})
    Eq(r.task.id,1098); Eq(r.task.action,"turnin"); Eq(r.task.location,nil)
    assert(r.task.instruction:find("Винсента",1,true))
end)

Test("full preparation retains future level quests and adds them on level-up without changing explicit subsets",function()
    local k,s,p=fixture()
    local intent={kind="dungeon",key="sfk",goals={1013},followCatalog=true}
    local r=Q.Journeys.Build(intent,k,s,p)
    Eq(r.waitingLevel,18); Eq(#r.selectedGoals,1)
    s.completed[1013]=true
    r=Q.Journeys.Build(intent,k,s,p)
    Eq(r.done,false); Eq(r.task.dungeonChecklist,true); Eq(r.waitingLevel,18)
    s.level=18
    r=Q.Journeys.Build(intent,k,s,p)
    Eq(#r.selectedGoals,3); assert(r.task.id==1098 or r.task.id==1014)
    Eq(s.completed[1098],nil); Eq(s.quests[1098],nil)
    intent.followCatalog=nil
    Eq(Q.Journeys.Build(intent,k,s,p).done,true)
end)

Test("editorial guidance never bypasses unknown history excluded goals or live waypoints",function()
    local k,s,p=fixture()
    s.historyKnown=false
    Eq(Q.Journeys.Quest(97292,k,s,p).task,nil)
    s.historyKnown=true; p.excluded[97291]=true
    Eq(Q.Journeys.Quest(97292,k,s,p).task,nil)
    p.excluded[97291]=nil
    local live={mapID=1458,x=.12,y=.34}
    s.quests[97291]={title="Live reagents",ready=false,location=live,objectives={}}
    local r=Q.Journeys.Quest(97292,k,s,p)
    Eq(r.task.location,live); Eq(r.task.title,"Live reagents")
end)

Test("legacy full preparation regroups after a hand-in while retaining the unlocked chain",function()
    local k,s,p=fixture()
    local intent={kind="dungeon",key="wc",focusGoal=1491,followCatalog=true}
    local r=Q.Journeys.Build(intent,k,s,p); Eq(r.task.id,865); Eq(r.task.action,"accept")
    s.quests[865]={title="Raptor horns",ready=true,objectives={}}
    r=Q.Journeys.Build(intent,k,s,p); Eq(r.task.id,865); Eq(r.task.action,"turnin")
    s.quests[865]=nil; s.completed[865]=true
    r=Q.Journeys.Build(intent,k,s,p); Eq(r.task.id,870); Eq(r.task.action,"accept")
    Eq(part(r,1491).task.id,1491); Eq(part(r,1491).task.action,"accept")
    s.quests[1491]={title="Smart drinks",objectives={}}
    r=Q.Journeys.Build(intent,k,s,p)
    assert(r.task and not r.task.dungeonEntry and r.task.id~=1491)
    Eq(r.checklist.collected,1); Eq(r.checklist.outside,6)
    Eq(s.completed[1491],nil)
    Eq(Q.Journeys.Valid({kind="dungeon",key="wc",focusGoal="1491"}),false)
end)

Test("unknown requirements remain visible as missing and never claim dungeon preparation is complete",function()
    local k,s,p=fixture()
    for _,id in ipairs({92401,92421,95216}) do s.quests[id]={title="Live",objectives={}} end
    s.historyKnown=false
    local r=Q.Journeys.Dungeon("lordaeron",k,s,p)
    Eq(r.checklist.collected,3); Eq(r.checklist.missing,1); Eq(r.task.dungeonChecklist,true)
    for _,row in ipairs(r.checklist.rows) do
        if row.id==92422 then assert(row.reason); Eq(row.canFollow,false); Eq(row.status,"prerequisite") end
    end
    Eq(s.completed[92422],nil)
end)
