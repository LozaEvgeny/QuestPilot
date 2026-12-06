local _,Q=...
local J=Q.Journeys
local function fixture()
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local st=Q.State.New({},"journey-test")
    local s={level=14,classID=7,raceID=2,faction="Horde",completed={},quests={},offered={},historyKnown=true,
        position={mapID=1413,x=.5,y=.5}}
    for _,id in ipairs({101,102,103,104,201,202,203}) do
        k.cache[id]={id=id,name="Quest " .. id,minLevel=10,faction="Horde",confidence="published",
            pickupLocations={{mapID=1413,x=.4,y=.5}},locations={{mapID=1413,x=.7,y=.5}},turninLocations={{mapID=1413,x=.4,y=.5}}}
    end
    k.cache[102].preAll={101}; k.cache[103].preAll={102}
    return k,s,st.char.preferences
end

Test("journey traverses prerequisites through accept work hand-in and final real completion",function()
    local k,s,p=fixture()
    local route=J.Quest(103,k,s,p); Eq(#route.rows,3); Eq(route.task.id,101); Eq(route.task.action,"accept")
    for _,id in ipairs({101,102,103}) do
        s.quests[id]={title="Live " .. id,ready=false,objectives={{text="Collect 0/1",finished=false,type="item"}}}
        route=J.Quest(103,k,s,p); Eq(route.task.id,id); Eq(route.task.action,"objective")
        s.quests[id].ready=true; route=J.Quest(103,k,s,p); Eq(route.task.action,"turnin")
        s.quests[id]=nil; s.completed[id]=true
    end
    route=J.Quest(103,k,s,p); Eq(route.done,true); Eq(route.task,nil)
end)

Test("journey unknown gates disputed pickups cycle and defer cannot silently unlock tasks",function()
    local k,s,p=fixture()
    s.raceID=91; k.cache[101].raceMask=2; Eq(J.Quest(103,k,s,p).task,nil)
    k.cache[101].raceMask=nil; s.historyKnown=false; Eq(J.Quest(103,k,s,p).task,nil)
    s.historyKnown=true; p.deferred[101]={reason="manual"}; Eq(J.Quest(103,k,s,p).task,nil); Eq(s.completed[101],nil)
    p.deferred[101]=nil; k.cache[101].preAll={103}; Eq(J.Quest(103,k,s,p).issue,"cycle")
    k.cache[101].preAll=nil; k.cache[101]=false; Eq(J.Quest(103,k,s,p).issue,"missing")
    local old=Q.DungeonPickups[201]
    Q.DungeonPickups[201]={pickupConflict=true}; Eq(J.Quest(201,k,s,p).task,nil)
    Q.DungeonPickups[201]=old
end)

Test("journey supports AND prerequisites OR branch and active-only parent without fake turn-ins",function()
    local k,s,p=fixture()
    k.cache[103].preAll={101,104}; local r=J.Quest(103,k,s,p)
    Eq(r.task.id,101); s.completed[101]=true; Eq(J.Quest(103,k,s,p).task.id,104)
    k.cache[103].preAll=nil; k.cache[103].preAny={102,104}
    s.completed[104]=true; r=J.Quest(103,k,s,p); Eq(r.task.id,103)
    k.cache[103].preAny=nil; k.cache[103].parent=102
    s.quests[102]={title="Parent",ready=false}; r=J.Quest(103,k,s,p); Eq(r.task.id,103)
    Eq(s.completed[102],nil)
    k.cache[103].parent=nil; k.cache[103].preAll={-102}
    Eq(J.Quest(103,k,s,p).task.id,103); Eq(s.completed[102],nil)
end)

Test("journey accepted quest bypasses stale ancestor metadata but preserves its actual action",function()
    local k,s,p=fixture(); k.cache[101]=false
    s.quests[103]={title="Already taken",ready=false,objectives={{text="0/1",type="item",finished=false}}}
    local r=J.Quest(103,k,s,p); Eq(r.task.id,103); Eq(r.task.action,"objective")
end)

Test("class journey finishes only live explicit breadcrumbs without changing prerequisites",function()
    local k,s,p=fixture()
    k.cache[201].classMask=64;k.cache[201].area=-82;k.cache[201].breadcrumb=101
    s.quests[201]={title="Accepted introduction",ready=true,objectives={}}
    local route=J.Quest(103,k,s,p,true)
    Eq(route.task.id,201);Eq(route.task.action,"turnin")
    s.quests[201].ready=false
    Eq(J.Quest(103,k,s,p,true).task.action,"objective")
    -- Ordinary dungeon routing, other classes and nextQuest-only links are unchanged.
    Eq(J.Quest(103,k,s,p).task.id,101)
    k.cache[201].classMask=128;Eq(J.Quest(103,k,s,p,true).task.id,101)
    k.cache[201].classMask=64;k.cache[201].breadcrumb=nil;k.cache[201].nextQuest=101
    Eq(J.Quest(103,k,s,p,true).task.id,101)
    k.cache[201].breadcrumb=101
    s.quests[201]=nil;Eq(J.Quest(103,k,s,p,true).task.id,101)
    Eq(s.completed[201],nil);Eq(k.cache[101].preAll,nil)
end)

Test("class breadcrumbs preserve pauses and never rewind accepted or completed continuations",function()
    local k,s,p=fixture()
    k.cache[201].classMask=64;k.cache[201].area=-82;k.cache[201].breadcrumb=101
    s.quests[201]={title="Intro",ready=true,objectives={}}
    p.deferred[201]={reason="manual"};Eq(J.Quest(103,k,s,p,true).task,nil)
    p.deferred[201]=nil;p.excluded[201]=true;Eq(J.Quest(103,k,s,p,true).task,nil)
    p.excluded[201]=nil
    s.quests[101]={title="Continuation",ready=true,objectives={}}
    Eq(J.Quest(103,k,s,p,true).task.id,101)
    s.quests[101]=nil;s.completed[101]=true
    Eq(J.Quest(103,k,s,p,true).task.id,102)
    s.completed[101]=nil;s.quests[103]={title="Later stage",ready=false,objectives={}}
    Eq(J.Quest(103,k,s,p,true).task.id,103)
    Eq(s.completed[201],nil)
end)

Test("dungeon faction routing filters saved foreign goals but preserves neutral and live quests",function()
    local k,s,p=fixture()
    k.cache[201].faction=nil; k.cache[201].raceMask=77
    k.cache[202].faction=nil; k.cache[202].raceMask=178
    k.cache[203].faction=nil; k.cache[203].raceMask=0
    Q.DungeonCatalog.faction_test={id="faction_test",areaID=998,name={ruRU="Test",enUS="Test"}}
    k.areaIndex[998]={201,202,203}
    for _,race in ipairs({2,91}) do
        s.raceID=race
        local r=J.Dungeon("faction_test",k,s,p,{201,202,203})
        Eq(#r.catalog,2)
        for _,part in ipairs(r.catalog) do assert(part.id~=201) end
    end
    s.faction="Alliance"; s.raceID=1
    local r=J.Dungeon("faction_test",k,s,p,{201,202,203})
    Eq(#r.catalog,2); for _,part in ipairs(r.catalog) do assert(part.id~=202) end
    s.quests[202]={title="Real accepted quest",ready=false,objectives={{type="item",text="0/1"}}}
    Eq(#J.Dungeon("faction_test",k,s,p,{201,202,203}).catalog,3)
    s.quests={}; s.offered[202]=true
    Eq(#J.Dungeon("faction_test",k,s,p).catalog,3)
    Q.DungeonCatalog.faction_test=nil
end)

Test("dungeon pickup recommendation is scoped to the reviewed neutral giver and keeps real eligibility",function()
    local k,s,p=fixture()
    k.cache[1198]={id=1198,raceMask=0,starters={{4786}},pickupLocations={{mapID=1457,x=.55,y=.25}}}
    Eq(Q.Availability.Evaluate(1198,k:Get(1198),s,p).status,"candidate")
    Eq(Q.Dungeons:RecommendedForFaction(1198,k,s),false)
    Eq(Q.Dungeons:Pickup(1198,k,s,p).canGo,false)
    Eq(J.Quest(1198,k,s,p).task,nil)
    k.cache[103].preAll={1198}; Eq(J.Quest(103,k,s,p).task,nil)
    k.cache[103].preAll=nil; k.cache[103].preAny={1198,104}
    Eq(J.Quest(103,k,s,p).task.id,104)
    s.offered[1198]=true; Eq(J.Quest(1198,k,s,p).task.id,1198)
    s.offered[1198]=nil; s.quests[1198]={title="Taken",ready=true}
    Eq(Q.Dungeons:RecommendedForFaction(1198,k,s),true)
    s.quests={}; k.cache[1198].starters={{777}}
    Eq(Q.Dungeons:RecommendedForFaction(1198,k,s),true)
    Eq(k:Get(1198).raceMask,0); Eq(k:Get(1198).faction,nil)
end)

Test("class catalog deduplicates continuations and only admits class level eligible steps",function()
    local k,s,p=fixture(); k.classIDs={101,102,103,104}
    for _,id in ipairs(k.classIDs) do k.cache[id].classMask=64 end
    k.cache[101].nextQuest=102; k.cache[102].nextQuest=103
    k.cache[104].classMask=128
    local function generic()
        local result={}; for _,r in ipairs(J.ClassCatalog(k,s,p)) do if not r.card then result[#result+1]=r end end
        return result
    end
    local list=generic(); Eq(#list,1); Eq(list[1].id,103); Eq(list[1].task.id,101)
    s.level=9; Eq(#generic(),0)
    s.level=14; s.completed[103]=true; Eq(#generic(),0)
end)

Test("class gifts never become milestones and shaman cards explain level rewards and future work",function()
    local k,s,p=fixture()
    k.cache[8788]={id=8788,area=-22,classMask=1488,minLevel=1}
    k.classIDs={8788}
    Eq(k.IsClassQuest(k.cache[8788],7),false)
    Eq(J.Build({kind="class",id=8788},k,s,p).invalidClass,true)
    Eq(k.IsClassQuest({classMask=64,area=-22},7),false)
    Eq(k.IsClassQuest({classMask=64,area=-82},7),true)
    local list=J.ClassCatalog(k,s,p); Eq(#list,6)
    Eq(list[1].level,4); Eq(list[2].level,10); Eq(list[3].level,20)
    Eq(list[3].task,nil); assert(list[2].card.rewardRU:find("Тотем огня",1,true))
    Eq(list[4].level,30); Eq(list[5].level,30)
    Eq(list[4].task,nil); Eq(list[5].task,nil)
    Eq(list[6].level,50);Eq(list[6].id,8413);Eq(list[6].task,nil)
    s.completed[92468]=true
    list=J.ClassCatalog(k,s,p); Eq(list[1].id,92468); Eq(list[1].done,true)
    s.classID=3
    for _,card in ipairs(J.ClassCatalog(k,s,p)) do
        assert(card.id~=8788 and card.card and card.card.classID==3,"Holiday gift or another class leaked into hunter cards")
    end
end)

Test("dungeon collects multiple quests before entrance then uses real indoor and turn-in progress",function()
    local k,s,p=fixture()
    Q.DungeonCatalog.test={id="test",areaID=999,instanceID=777,name={ruRU="Test",enUS="Test"},low=13,high=18}
    k.areaIndex[999]={201,202}; k.areaMaps={[1]=1413}
    -- Roster membership alone does not prove an objective is indoors.
    k.cache[201].targets={{{900201,1}}}; k.cache[202].targets={{{900201,1}}}
    local read=k.Read
    k.Read=function(self,entity,id,field)
        if entity=="Npc" and id==900201 and field=="spawns" then return {[999]={{-1,-1}}} end
        return read(self,entity,id,field)
    end
    k.lib={Support={Get=function() return {private={dungeons={[999]={[4]={{1,50,50}}}}}} end}}
    local r=J.Dungeon("test",k,s,p); assert(r.task); Eq(r.task.action,"accept")
    s.quests[201]={title="First",ready=false,objectives={{text="Kill 0/1",type="monster",finished=false}}}
    r=J.Dungeon("test",k,s,p); Eq(r.task.id,202); Eq(r.task.action,"accept")
    s.quests[202]={title="Second",ready=false,objectives={{text="Gather 0/1",type="item",finished=false}}}
    r=J.Dungeon("test",k,s,p); Eq(r.task.dungeonEntry,true)
    s.inInstance=true; s.instanceID=777
    r=J.Dungeon("test",k,s,p); Eq(r.task.action,"objective"); assert(r.task.id==201 or r.task.id==202)
    k.cache[201].locations={}; k.cache[202].locations={}
    r=J.Dungeon("test",k,s,p); Eq(r.task.action,"objective"); Eq(r.task.location,nil)
    s.quests[201].ready=true; r=J.Dungeon("test",k,s,p); Eq(r.task.action,"objective"); Eq(r.task.id,202)
    s.quests[202].ready=true; r=J.Dungeon("test",k,s,p); Eq(r.task.action,"turnin")
    s.quests={}; s.completed[201]=true; s.completed[202]=true
    Eq(J.Dungeon("test",k,s,p).done,true)
    Q.DungeonCatalog.test=nil
end)

Test("journey OR requirements prefer a satisfied branch and reject completed active-only alternatives",function()
    local k,s,p=fixture(); k.cache[103].preAll=nil; k.cache[103].preAny={101,104}
    s.quests[101]={ready=false}; s.completed[104]=true
    Eq(J.Quest(103,k,s,p).task.id,103)
    s.quests={}; s.completed={[101]=true}; k.cache[103].preAny={-101,104}
    Eq(J.Quest(103,k,s,p).task.id,104)
    k.cache[103].preAny={-101}; Eq(J.Quest(103,k,s,p).task,nil)
end)

Test("journey does not advertise a start when a future chain step has unsatisfied unrelated gates",function()
    local k,s,p=fixture(); k.cache[103].minLevel=20
    Eq(J.Quest(103,k,s,p).task,nil)
    k.cache[103].minLevel=10; k.cache[103].raceMask=1
    Eq(J.Quest(103,k,s,p).task,nil)
    k.cache[103].raceMask=nil; p.excluded[103]=true
    Eq(J.Quest(103,k,s,p).task,nil)
end)

local function warlockFixture()
    local k,s,p=fixture(); s.classID=9; s.raceID=10; s.level=20
    k.classIDs={1472,1476,1474,65593,65597,1513}
    for _,id in ipairs(k.classIDs) do
        k.cache[id]={id=id,name="Warlock " .. id,minLevel=20,classMask=256,area=-61,raceMask=178,
            pickupLocations={{mapID=1458,x=.86,y=.27}},turninLocations={{mapID=1458,x=.86,y=.27}},
            locations={{mapID=1421,x=.47,y=.85}}}
    end
    k.cache[1476].preAny={1472}; k.cache[1476].nextQuest=1474; k.cache[1474].preAny={1476}
    k.cache[65593].preAny={1472}; k.cache[65593].nextQuest=65597; k.cache[65597].preAny={65593}
    k.cache[65597].requiredItems={190181}
    s.quests[1476]={title="Чистые сердца",ready=false,objectives={{text="Сердце Далина: 0/1",type="item",finished=false}}}
    s.quests[65593]={title="Сердца влюбленных",ready=false,objectives={{text="Сердце Авелины: 0/1",type="item",finished=false}}}
    return k,s,p
end

Test("both live warlock heart chains survive unknown future race and item gates",function()
    local k,s,p=warlockFixture()
    local cards=J.ClassCatalog(k,s,p); Eq(#cards,3)
    Eq(cards[1].id,1474); Eq(cards[1].task.id,1476); Eq(cards[1].task.action,"objective")
    Eq(cards[2].id,65597); Eq(cards[2].task.id,65593); Eq(cards[2].task.action,"objective")
    Eq(J.Quest(65597,k,s,p).task,nil) -- generic eligibility remains conservative
    s.quests[1476].ready=true; Eq(J.ClassRoute(1474,k,s,p).task.action,"turnin")
    Eq(J.ClassRoute(65597,k,s,p).task.id,65593)
    s.quests[1476]=nil; s.completed[1476]=true
    Eq(J.ClassRoute(1474,k,s,p).task,nil) -- no inferred permission for the next quest
    s.quests[1474]={title="Оковы",ready=false,objectives={}}
    Eq(J.ClassRoute(1474,k,s,p).task.id,1474)
    s.quests[1474]=nil; s.completed[1474]=true
    Eq(J.ClassRoute(1474,k,s,p).done,true)
    Eq(J.ClassRoute(65597,k,s,p).done,false)
    Eq(k:Get(1474).raceMask,178); Eq(k:Get(65597).requiredItems[1],190181)
end)

Test("live class step without coordinates remains readable and manual exclusions still apply",function()
    local k,s,p=warlockFixture()
    k.cache[1476].locations={}
    local r=J.ClassRoute(1474,k,s,p); Eq(r.task.id,1476); Eq(r.task.location,nil)
    k.cache[1513].raceMask=0 -- another branch is navigable but not this player's journal
    local cards=J.ClassCatalog(k,s,p); Eq(cards[1].id,1474)
    p.deferred[1476]={reason="manual"}; Eq(J.ClassRoute(1474,k,s,p).task,nil)
    p.deferred[1476]=nil; p.excluded[1476]=true; Eq(J.ClassRoute(1474,k,s,p).task,nil)
    p.excluded[1476]=nil; p.excluded[1474]=true; Eq(J.ClassRoute(1474,k,s,p).task,nil)
    p.excluded[1474]=nil; p.deferred[1474]={reason="manual"}; Eq(J.ClassRoute(1474,k,s,p).task,nil)
    p.deferred[1474]=nil; s.classID=7; Eq(J.ClassRoute(1474,k,s,p).task,nil)
end)

Test("warlock cards remain visible before level twenty without unlocking unaccepted quests",function()
    local k,s,p=warlockFixture(); s.quests={}; s.level=19
    local cards=J.ClassCatalog(k,s,p); Eq(#cards,3)
    for _,r in ipairs(cards) do Eq(r.level,20); Eq(r.task,nil); Eq(r.done,false) end
    s.level=20; cards=J.ClassCatalog(k,s,p)
    for _,r in ipairs(cards) do Eq(r.task,nil) end
    s.faction="Alliance"; cards=J.ClassCatalog(k,s,p); Eq(#cards,1); Eq(cards[1].id,1740)
end)

Test("class fallback respects intermediate manual choices even when a prior gate masks their reason",function()
    local k,s,p=fixture(); s.classID=9; s.raceID=10; s.level=20
    for _,id in ipairs({101,102,103,104}) do
        k.cache[id].classMask=256; k.cache[id].raceMask=178
        if id>101 then k.cache[id].preAll={id-1} end
    end
    s.quests[101]={title="Active class quest",ready=false,objectives={}}
    Eq(J.ClassRoute(104,k,s,p).task.id,101)
    p.deferred[103]={reason="manual"}
    Eq(J.Quest(104,k,s,p).issue,"gate"); Eq(J.ClassRoute(104,k,s,p).task,nil)
    p.deferred[103]=nil; p.excluded[103]=true
    Eq(J.ClassRoute(104,k,s,p).task,nil)
    p.excluded[103]=nil; Eq(J.ClassRoute(104,k,s,p).task.id,101)
end)

Test("selected dungeon goals finish independently of unavailable catalog entries and never enter prematurely",function()
    local k,s,p=fixture()
    Q.DungeonCatalog.test={id="test",areaID=999,instanceID=777,name={enUS="Test"},low=13,high=18}
    k.areaIndex[999]={201,202,203}; k.cache[203].otherRequirements=true
    local preview=J.Dungeon("test",k,s,p); Eq(preview.missing,1); Eq(preview.partial,true)
    s.completed[201]=true; s.completed[202]=true
    Eq(J.Dungeon("test",k,s,p).done,false)
    Eq(J.Build({kind="dungeon",key="test",goals={201,202},partial=true},k,s,p).done,true)
    s.completed[202]=nil; p.deferred[202]={reason="manual"}
    local r=J.Build({kind="dungeon",key="test",goals={201,202}},k,s,p)
    Eq(r.done,false); Eq(r.task,nil)
    Eq(J.Valid({kind="dungeon",key="test",goals={}}),false)
    Eq(J.Valid({kind="dungeon",key="test",goals={201,201}}),false)
    Eq(J.Valid({kind="dungeon",key="test",goals={"201"}}),false)
    Q.DungeonCatalog.test=nil
end)

Test("dungeon prerequisite field work is completed before its dungeon quest is collected",function()
    local k,s,p=fixture()
    Q.DungeonCatalog.test={id="test",areaID=999,instanceID=777,name={enUS="Test"},low=13,high=18}
    k.areaIndex[999]={103}; k.areaMaps={[1]=1413}
    s.quests[101]={ready=false,objectives={{type="item",text="Find proof",finished=false}}}
    local r=J.Dungeon("test",k,s,p); Eq(r.task.id,101); Eq(r.task.action,"objective"); Eq(r.task.dungeonEntry,nil)
    Q.DungeonCatalog.test=nil
end)

Test("journey saved intent validation remains per-character and conflicts yield to explicit points",function()
    local root={characters={one={journey={kind="class",id=101}},bad={journey={kind="dungeon",key="missing"}},
        manual={journey={kind="class",id=101},waypoint={mapID=1413,x=.3,y=.4,title="Point"}}}}
    Eq(Q.State.New(root,"one").char.journey.id,101)
    Eq(Q.State.New(root,"friend").char.journey,nil)
    Eq(Q.State.New(root,"bad").char.journey,nil)
    Eq(Q.State.New(root,"manual").char.journey,nil)
end)

Test("dungeon sort remains strict for a mixed catalog of accepted ready and unaccepted quests",function()
    local k,s,p=fixture()
    Q.DungeonCatalog.test={id="test",areaID=999,instanceID=777,name={enUS="Test"},low=13,high=18}
    k.areaIndex[999]={}
    for id=301,330 do
        k.cache[id]=Q.Util.Copy(k.cache[201]); k.cache[id].id=id
        k.areaIndex[999][#k.areaIndex[999]+1]=id
        if id%2==0 then s.quests[id]={title="Ready",ready=true} end
    end
    for _=1,3 do
        local r=J.Dungeon("test",k,s,p); Eq(#r.routes,30); assert(r.task)
    end
    Q.DungeonCatalog.test=nil
end)
