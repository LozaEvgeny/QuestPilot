local _,Q=...
local function fixture()
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local s={level=14,classID=7,raceID=2,faction="Horde",completed={},quests={},offered={},historyKnown=true,
        position={mapID=1413,x=.5,y=.5}}
    local p=Q.State.New({},"browser-test").char.preferences
    for _,id in ipairs({800101,800102,800103}) do
        k.cache[id]={id=id,name="Quest " .. id,minLevel=10,faction="Horde",confidence="published",
            pickupLocations={{mapID=1413,x=.4,y=.5}},locations={{mapID=1413,x=.6,y=.5}},turninLocations={{mapID=1413,x=.4,y=.5}}}
    end
    k.cache[800103].preAll={800102}; k.cache[800102].preAll={800101}
    k.areaIndex[1337]={800103}
    return k,s,p
end

Test("dungeon prequests can start early while their final quest remains level locked",function()
    local k,s,p=fixture(); k.cache[800103].minLevel=40
    local r=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(r.task.id,800101); Eq(r.checklist.rows[1].level,40)
    Eq(#r.checklist.rows[1].descriptor.sequence,3)
    s.completed[800101]=true; s.completed[800102]=true
    r=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(r.task.dungeonChecklist,true); Eq(r.checklist.rows[1].status,"locked")
    Eq(r.checklist.rows[1].canFollow,false); Eq(r.checklist.missing,1)
    s.level=40; r=Q.Journeys.Dungeon("uldaman",k,s,p); Eq(r.task.id,800103)
end)

Test("early preparation still denies wrong faction class unknown conditions and exclusions",function()
    local k,s,p=fixture(); k.cache[800103].minLevel=40
    k.cache[800101].faction="Alliance"
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    k.cache[800101].faction="Horde"; k.cache[800103].classMask=1
    Eq(#Q.Journeys.Dungeon("uldaman",k,s,p).catalog,0)
    k.cache[800103].classMask=0; k.cache[800101].otherRequirements=true
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    k.cache[800101].otherRequirements=nil; p.excluded[800101]=true
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
end)

Test("an unknown future condition does not block a known prerequisite but is checked when reached",function()
    local k,s,p=fixture();k.cache[800103].otherRequirements=true
    local route=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(route.task.id,800101);Eq(route.checklist.rows[1].canFollow,true)
    s.completed[800101]=true;s.completed[800102]=true
    route=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(route.task.dungeonChecklist,true);Eq(route.checklist.rows[1].canFollow,false)
    assert(route.task.instruction:find("Quest 800103",1,true))
    Eq(s.completed[800103],nil)
    s.offered[800103]=true
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).task.id,800103)
end)

Test("preparing an earlier step still honors a concrete future item requirement",function()
    local k,s,p=fixture();k.cache[800103].requiredItems={99001};s.items={[99001]=0}
    local route=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(route.task.dungeonChecklist,true);Eq(route.checklist.rows[1].canFollow,false)
    s.items[99001]=1
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).task.id,800101)
end)

Test("generic checklist keeps complete chain and pickup levels after accepting the final quest",function()
    local k,s,p=fixture(); s.quests[800103]={title="Live name",objectives={},ready=false}
    s.completed[800101]=true; s.completed[800102]=true
    local r=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(#r.checklist.rows[1].descriptor.sequence,3); Eq(r.checklist.rows[1].title,"Live name")
    Eq(r.checklist.collected,1); Eq(r.checklist.missing,0)
    local text=Q.DungeonBrowser.ChainText(r.checklist.rows[1].descriptor,k,s,p)
    assert(text:find("800101",1,true)); assert(text:find("10",1,true))
end)

Test("curated dungeon checklist includes additional provider quests without duplicating authored steps",function()
    local k,s,p=fixture(); k.areaIndex[719]={800103,6565,6562,6563}; s.level=24
    local r=Q.Journeys.Dungeon("bfd",k,s,p)
    local extra,main=0,0
    for _,part in ipairs(r.catalog) do
        if part.id==800103 then extra=extra+1; Eq(part.descriptor.provider,true) end
        if part.descriptor.id==6563 then main=main+1 end
        assert(part.descriptor.id~=6565,"authored continuation duplicated as main quest")
    end
    Eq(extra,1); Eq(main,1)
end)

Test("dungeon level bands distinguish group difficulty from quest acceptance",function()
    local B=Q.DungeonBrowser
    Eq(B.LevelBand("uldaman",10),"later"); Eq(B.LevelBand("uldaman",36),"soon")
    Eq(B.LevelBand("uldaman",40),"now"); Eq(B.LevelBand("uldaman",48),"past")
end)

Test("display chain expansion is bounded on cyclic data",function()
    local k,s,p=fixture(); k.cache[800101].preAll={800103}
    local rows,issue=Q.Journeys.Sequence(800103,k,s,p,nil,true)
    Eq(issue,"cycle"); assert(#rows<=3)
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
end)

Test("explicit generic subset never expands into descendant goals via shared ancestors",function()
    local k,s,p=fixture(); k.areaIndex[1337]={800101,800102,800103}
    local r=Q.Journeys.Dungeon("uldaman",k,s,p,{800101})
    Eq(#r.selectedGoals,1); Eq(r.selectedGoals[1],800101)
    s.quests[800101]={title="Ancestor",ready=false,objectives={}}
    r=Q.Journeys.Dungeon("uldaman",k,s,p,{800101})
    Eq(#r.selectedGoals,1)
end)

Test("inside starter uses area evidence without pretending to know indoor coordinates",function()
    local k,s,p=fixture(); k.cache[800103].starters={{900101}}
    local read=k.Read
    k.Read=function(self,entity,id,field)
        if id==900101 and field=="spawns" then return {[1337]={{-1,-1}}} end
        return read(self,entity,id,field)
    end
    Eq(Q.Dungeons:StartsInside("uldaman",800103,k),true)
    s.completed[800101]=true; s.completed[800102]=true
    local r=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(r.checklist.outside,0); Eq(r.checklist.inside,1)
    assert(not r.task or not r.task.dungeonChecklist)
end)

Test("accepted dungeon prerequisite can be followed before a future item requirement is met",function()
    local k,s,p=fixture()
    s.completed[800101]=true
    s.quests[800102]={title="Current prerequisite",ready=true,objectives={}}
    s.items={[99001]=0}; k.cache[800103].requiredItems={99001}
    local route=Q.Journeys.Dungeon("uldaman",k,s,p,nil,nil,800103)
    Eq(route.task.id,800102); Eq(route.task.action,"turnin")
    Eq(route.checklist.rows[1].canFollow,true); Eq(route.checklist.rows[1].reason,nil)
    Eq(route.checklist.rows[1].goal,800103)
    -- Completing the current step is not evidence that the next item gate is met.
    s.quests[800102]=nil; s.completed[800102]=true
    route=Q.Journeys.Dungeon("uldaman",k,s,p,nil,nil,800103)
    Eq(route.checklist.rows[1].canFollow,false)
    Eq(route.task.dungeonChecklist,true)
    Eq(s.completed[800103],nil)
end)

Test("live prerequisite navigation still honors its defer exclude and missing destination",function()
    local k,s,p=fixture()
    s.completed[800101]=true
    s.quests[800102]={title="Current prerequisite",ready=false,objectives={}}
    k.cache[800103].otherRequirements=true
    local route=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(route.task.id,800102); Eq(route.task.action,"objective")
    p.deferred[800102]={reason="manual"}
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    p.deferred[800102]=nil; p.excluded[800102]=true
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    p.excluded[800102]=nil; k.cache[800102].locations={}
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
end)

Test("an earlier future gate does not hide an explicit pause on a later dungeon step",function()
    local k,s,p=fixture()
    s.completed[800101]=true
    s.quests[800102]={title="Current prerequisite",ready=true,objectives={}}
    k.cache[800103].otherRequirements=true
    k.cache[800104]={id=800104,name="Later step",minLevel=10,faction="Horde",confidence="published",
        preAll={800103},pickupLocations={{mapID=1413,x=.4,y=.5}}}
    k.areaIndex[1337]={800104}
    p.excluded[800104]=true
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    p.excluded[800104]=nil; p.deferred[800104]={reason="manual"}
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
end)

Test("live prerequisite navigation respects accepted sibling pauses but skips satisfied requirements",function()
    local k,s,p=fixture()
    k.cache[800103].preAll={800101,800102}; k.cache[800103].otherRequirements=true
    s.quests[800101]={title="First prerequisite",ready=true,objectives={}}
    s.quests[800102]={title="Second prerequisite",ready=false,objectives={}}
    p.deferred[800102]={reason="manual"}
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    p.deferred[800102]=nil; p.excluded[800102]=true
    Eq(Q.Journeys.Dungeon("uldaman",k,s,p).checklist.rows[1].canFollow,false)
    -- Acceptance-only requirements are already satisfied by a journal entry.
    k.cache[800103].preAll={800101,-800102}
    local route=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(route.task.id,800101); Eq(route.checklist.rows[1].canFollow,true)
    -- A completed sibling also no longer blocks the unfinished live step.
    k.cache[800103].preAll={800101,800102}
    s.quests[800102]=nil; s.completed[800102]=true
    route=Q.Journeys.Dungeon("uldaman",k,s,p)
    Eq(route.task.id,800101); Eq(route.checklist.rows[1].canFollow,true)
end)

local function preparationGateFixture(fn)
    local k,s,p=fixture()
    local oldGuide,oldStep=Q.DungeonGuides.uldaman,Q.DungeonSteps[800104]
    Q.DungeonGuides.uldaman={entry={location={mapID=1413,x=.4,y=.4},ru="Вход",en="Entrance"},quests={
        {id=800104,goal=800104,sequence={800104}},
        {id=800103,goal=800103,sequence={800101,800102,800103}}}}
    Q.DungeonSteps[800104]={inside={objective=true}}
    k.cache[800104]={id=800104,name="Accepted indoor quest",minLevel=10,faction="Horde",confidence="published"}
    s.quests[800104]={title="Accepted indoor quest",objectives={}}
    local ok,err=pcall(fn,k,s,p)
    Q.DungeonGuides.uldaman,Q.DungeonSteps[800104]=oldGuide,oldStep
    assert(ok,err)
end

Test("level-only preparation exception does not bypass a concrete gate on a future chain step",function()
    preparationGateFixture(function(k,s,p)
        k.cache[800101].minLevel=18
        local function route() return Q.Journeys.Dungeon("uldaman",k,s,p,{800104,800103},true) end
        Eq(route().task.dungeonEntry,true)
        k.cache[800103].requiredItems={99001};s.items={[99001]=0}
        local blocked=route()
        Eq(blocked.checklist.missing,1)
        assert(not blocked.task or not blocked.task.dungeonEntry,"Future item gate incorrectly treated as level-only")
        k.cache[800103].requiredItems=nil;k.cache[800103].skill={164,100};s.skills={[164]=1}
        blocked=route()
        assert(not blocked.task or not blocked.task.dungeonEntry,"Future skill gate incorrectly treated as level-only")
    end)
end)

Test("automatic preparation preserves a selected collected quest's explicit pause before entry",function()
    preparationGateFixture(function(k,s,p)
        s.quests[800103]={title="Accepted paused quest",objectives={}}
        local function route() return Q.Journeys.Dungeon("uldaman",k,s,p,{800104,800103},true) end
        p.deferred[800103]={reason="manual"}
        local paused=route()
        Eq(paused.checklist.missing,0);Eq(paused.missing,1)
        assert(not paused.task or not paused.task.dungeonEntry,"Deferred selected quest lost its preparation pause")
        p.deferred[800103]=nil;p.excluded[800103]=true
        paused=route()
        assert(not paused.task or not paused.task.dungeonEntry,"Excluded selected quest lost its preparation pause")
    end)
end)
