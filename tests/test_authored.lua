local _,Q=...
local function fixture()
    local s={interface=16001,level=10,classID=7,race="Skyborne",raceID=99,faction="Horde",build="1.60.1.69977",
        quests={},completed={},historyKnown=true,position={mapID=2521,x=.5,y=.5},revision=1}
    local p=Q.State.New({},"authored-test").char.preferences
    local k=Q.Knowledge.New(); k.ready=true
    return s,p,k
end
local function pt(x) return {mapID=2521,x=x,y=.5} end
local function row(id,action,index,x)
    return {index=index,conditions={},guards={},unsupported={},points=x and {pt(x)} or {},hints={},
        actions={{questID=id,action=action,objective=1,condition=""}}}
end
local function pack(rows)
    return {name="Test route",id="test",minLevel=1,maxLevel=14,conditions={},steps=rows,source="test",license="CC-BY-NC-SA-4.0"}
end
local function withPacks(packs,fn)
    local original=Q.OpenRoutePacks; Q.OpenRoutePacks=packs
    local ok,err=pcall(fn); Q.OpenRoutePacks=original; assert(ok,err)
end
local function log(s,k,id,ready,x)
    s.quests[id]={title="Quest"..id,ready=ready,objectives={{finished=ready,numRequired=1,numFulfilled=ready and 1 or 0}},location=x and pt(x)}
    k.cache[id]={name="Quest"..id,locations=x and {pt(x)},turninLocations=x and {pt(x)}}
end

Test("authored conditions use tri-state matching and no unknown negation",function()
    local s=fixture()
    Eq(Q.Authored.Condition("Shaman !Tauren Horde/Hunter !Tauren Horde",s),true)
    Eq(Q.Authored.Condition("Warrior Alliance/Shaman Alliance",s),false)
    Eq(Q.Authored.Condition("!Alien",s),nil)
    Eq(Q.Authored.Condition("skip",s),false)
    s.classID=4; s.race="Troll"
    Eq(Q.Authored.Condition("Orc Rogue/Troll Rogue",s),true)
    Eq(Q.Authored.Condition("Shaman Troll/Shaman Orc/Warrior Orc/Warrior Troll",s),false)
    s.classID=7
    Eq(Q.Authored.Condition("Shaman Troll/Shaman Orc/Warrior Orc/Warrior Troll",s),true)
    s.race=nil; s.raceID=99
    Eq(Q.Authored.Condition("!Tauren",s),nil)
end)

Test("authored forecast hand-ins cannot jump ahead of the remaining field circuit",function()
    withPacks({pack({row(1,"objective",1,.6),row(2,"objective",2,.9),row(1,"turnin",3,.61),row(2,"turnin",4,.61)})},function()
        local s,p,k=fixture(); log(s,k,1,false,.6); log(s,k,2,false,.9)
        k.cache[1].turninLocations={pt(.61)}; k.cache[2].turninLocations={pt(.61)}
        Q.Authored.Prepare(s,p)
        local plan=Q.Planner.Build(k,s,p)
        Eq(#plan.actions,2); Eq(plan.actions[1].id,1); Eq(plan.actions[2].id,2)
        s.quests[1].ready=true
        Q.Authored.Prepare(s,p); plan=Q.Planner.Build(k,s,p)
        Eq(plan.actions[1].id,2); Eq(plan.actions[2].id,1)
    end)
end)

Test("authored order holds ready hand-in until planned field work and respects pin",function()
    withPacks({pack({row(2,"objective",10,.7),row(1,"turnin",20,.51)})},function()
        local s,p,k=fixture(); log(s,k,1,true,.51); log(s,k,2,false,.7)
        Q.Authored.Prepare(s,p)
        local plan=Q.Planner.Build(k,s,p)
        Eq(plan.actions[1].id,2); Eq(plan.actions[1].authored.rank,10)
        p.pinned=1
        plan=Q.Planner.Build(k,s,p); Eq(plan.actions[1].id,1)
        p.pinned=false; p.deferred[2]={reason="unavailable"}
        Q.Authored.Prepare(s,p); plan=Q.Planner.Build(k,s,p)
        Eq(plan.actions[1].id,1); Eq(s.completed[2],nil)
    end)
end)

Test("authored rejoin does not send player back for missed level-one pickup",function()
    withPacks({pack({row(3,"accept",1,.2),row(1,"turnin",40,.51),row(2,"objective",50,.7),row(4,"accept",80,.8)})},function()
        local s,p,k=fixture(); log(s,k,1,true,.51); log(s,k,2,false,.7)
        Q.Authored.Prepare(s,p)
        Eq(Q.Authored.Match(3,"accept",s),nil); Eq(Q.Authored.Match(4,"accept",s),nil)
        s.completed[1]=true; s.quests[1]=nil
        Q.Authored.Prepare(s,p)
        Eq(Q.Planner.Build(k,s,p).actions[1].id,2)
        p.mode="journal"; Q.Authored.Prepare(s,p); Eq(s.authored,nil)
    end)
end)

Test("unsupported steps and wrong class cannot supply instructions or locations",function()
    local bad=row(1,"objective",1,.2); bad.unsupported={".deathskip"}
    local wrong=row(2,"objective",2,.3); wrong.conditions={"Warrior"}
    withPacks({pack({bad,wrong,row(3,"objective",3,.7)})},function()
        local s,p,k=fixture(); for id=1,3 do log(s,k,id,false) end
        Q.Authored.Prepare(s,p)
        Eq(Q.Authored.Match(1,"objective",s),nil); Eq(Q.Authored.Match(2,"objective",s),nil)
        Eq(#k:Locations(1,"objective",s,p),0); Eq(#k:Locations(3,"objective",s,p),1)
        p.authored=false; Q.Authored.Prepare(s,p); Eq(s.authored,nil)
    end)
end)

Test("authored objective advances by live index without borrowing completed point",function()
    local first=row(1,"objective",1,.2); local second=row(1,"objective",2,.8); second.actions[1].objective=2
    withPacks({pack({first,second})},function()
        local s,p,k=fixture(); log(s,k,1,false)
        s.quests[1].objectives={{finished=true},{finished=false}}
        Q.Authored.Prepare(s,p); Eq(k:Locations(1,"objective",s,p)[1].x,.8)
        s.quests[1].location=pt(.6)
        Eq(k:Locations(1,"objective",s,p)[1].x,.6)
        s.quests[1].objectives[2]=nil
        Q.Authored.Prepare(s,p); Eq(s.authored,nil)
    end)
end)

Test("public Skyborne data works without RXP or external DB and keeps locale",function()
    local s,p,k=fixture(); s.level=1
    s.quests[92460]={title="Совершеннолетие",ready=true,objectives={}}
    Q.Authored.Prepare(s,p)
    assert(s.authored and s.authored.pack.name=="1-14 Zephras Isle")
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].id,92460); Eq(plan.actions[1].location.mapID,2521)
    local step=Q.Guide.Step(plan.actions[1],s,k,p)
    Eq(step.title,"Совершеннолетие"); assert(step.advice:find("Rorian",1,true)); assert(step.caution)
    assert(not _G.RXPGuides)
end)

Test("new race unsupported history and outside-instance fallback do not invent routes",function()
    local s,p=fixture(); s.quests[92460]={ready=true,objectives={}}
    s.inInstance=true; Q.Authored.Prepare(s,p); Eq(s.authored,nil)
    s.inInstance=false; s.interface=0; Q.Authored.Prepare(s,p); Eq(s.authored,nil)
    s.interface=16001; s.quests={}; Q.Authored.Prepare(s,p); Eq(s.authored,nil)
end)

Test("authored availability guard means not turned in, not missing from journal",function()
    local s=fixture(); local r=row(1,"turnin",1,.5)
    r.guards={{kind="isQuestAvailable",id=2,condition=""}}
    s.quests[2]={ready=false}; Eq(Q.Authored.StepAllowed(r,s),true)
    s.completed[2]=true; Eq(Q.Authored.StepAllowed(r,s),false)
    s.completed[2]=nil; s.historyKnown=false; Eq(Q.Authored.StepAllowed(r,s),false)
    s.completed[2]=false; Eq(Q.Authored.StepAllowed(r,s),true)
    r.guards[1].kind="isQuestNotComplete"; s.quests[2]=nil
    Eq(Q.Authored.StepAllowed(r,s),true)
end)
