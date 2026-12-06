local _,Q=...
local U,J=Q.Util,Q.Journeys
local function fixture()
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local s={classID=3,raceID=95,faction="Alliance",level=5,locale="ruRU",position={mapID=2521,x=.5,y=.78},
        quests={},completed={},offered={},items={},historyKnown=true}
    return k,s,Q.State.New({},"hunter-test")
end
local function cards(k,s,st)
    local out={};for _,r in ipairs(J.ClassCatalog(k,s,st.char.preferences)) do out[r.id]=r end;return out
end

Test("hunter milestones stay visible before their level without inventing route or completion",function()
    local k,s,st=fixture();local before=U.JSON(st.char)
    local rows=cards(k,s,st)
    assert(rows[94050] and rows[94793] and rows[8232] and rows[7632])
    Eq(rows[94050].level,10);Eq(rows[8232].level,50);Eq(rows[7632].level,60)
    for _,r in pairs(rows) do Eq(r.task,nil);assert(not r.done) end
    Eq(rows[6081],nil);Eq(rows[6089],nil);Eq(rows[6103],nil)
    Eq(U.JSON(st.char),before);Eq(next(s.completed),nil)
    s.classID=7;for _,r in pairs(cards(k,s,st)) do assert(r.card.classID==7) end
end)

Test("hunter branches match known races and preserve accepted evidence without guessing unknown races",function()
    local k,s,st=fixture()
    s.raceID=96;s.faction="Horde";local rows=cards(k,s,st)
    assert(rows[94050]);Eq(rows[94793],nil);Eq(rows[6081],nil)
    s.raceID=2;rows=cards(k,s,st);assert(rows[6081]);Eq(rows[94050],nil)
    s.raceID=6;rows=cards(k,s,st);assert(rows[6089]);Eq(rows[6081],nil)
    s.raceID=3;s.faction="Alliance";rows=cards(k,s,st);assert(rows[6086]);Eq(rows[94050],nil)
    s.raceID=4;rows=cards(k,s,st);assert(rows[6103]);Eq(rows[6086],nil)
    s.raceID=91;rows=cards(k,s,st);Eq(rows[94050],nil);assert(rows[8232])
    s.quests[94978]={ready=false,objectives={}}
    assert(J.ClassCardMatches(J.ClassCard(94050),s))
end)

Test("Skyborne availability uses the verified high race bits and keeps other gates",function()
    local k,s,st=fixture();s.level=10
    local f={id=94978,classMask=4,raceMask=12884901888,minLevel=10,confidence="transferred"}
    Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"candidate")
    s.raceID=96;Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"candidate")
    s.level=9;Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"blocked")
    s.level=10;f.raceMask=4294967373;Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"blocked")
    s.raceID=95;Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"candidate")
    f.raceMask=130;Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"blocked")
    s.raceID=91;Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"unknown")
    s.quests[f.id]={ready=false};Eq(Q.Availability.Evaluate(f.id,f,s,st.char.preferences).status,"active")
    Eq(U.RaceMatches(4294967296,95),true);Eq(U.RaceMatches(4294967296,96),false)
end)

Test("accepted hunter stage survives a missing database without inventing unseen prerequisites",function()
    local k,s,st=fixture();s.level=10
    s.quests[94979]={title="Живое задание",ready=false,objectives={},location={mapID=2521,x=.6,y=.7}}
    local route=J.ClassRoute(94050,k,s,st.char.preferences)
    assert(route.journalOnly and route.inJournal);Eq(route.task.id,94979);Eq(route.task.location.mapID,2521)
    st.char.preferences.deferred[94979]={reason="manual"}
    route=J.ClassRoute(94050,k,s,st.char.preferences);assert(route.inJournal and route.userPaused);Eq(route.task,nil)
    Eq(next(s.completed),nil)
end)

Test("taming binding rejects changed data ambiguous goals stale completion and unrelated events",function()
    local k,s,st=fixture();local id=94978;local target=Q.HunterTaming[id]
    local f={id=id,classMask=4,area=-261,sourceItem=target.itemID,targets={{{target.npcID,nil,17}}}}
    k.cache[id]=f
    local log={ready=false,objectives={{type="event",text="Different localized credit",finished=false,numFulfilled=0,numRequired=1}}}
    s.quests[id]=log
    local function present()
        return Q.Nameplates.Targets(k,s,st.char.preferences,{id=id,action="objective"})[target.npcID]~=nil
    end
    assert(present());Eq(k:TargetState(log,1,f.targets[1][1],f.targets[1],id),false)
    log.objectives[1].finished=true;assert(not present());log.objectives[1].finished=false
    log.ready=true;assert(not present());log.ready=false
    log.failed=true;assert(not present());log.failed=nil
    log.objectives[2]={type="event",finished=false};assert(not present());log.objectives[2]=nil
    log.objectives[1].numRequired=2;assert(not present());log.objectives[1].numRequired=1
    f.sourceItem=1;assert(not present());f.sourceItem=target.itemID
    f.targets[1][1][1]=999;assert(not present());f.targets[1][1][1]=target.npcID
    f.targets[1][2]={999};assert(not present());f.targets[1][2]=nil
    f.targets[3]={{123}};assert(not present());f.targets[3]=nil
    st.char.preferences.deferred[id]={reason="manual"};assert(not present());st.char.preferences.deferred[id]=nil
    st.char.preferences.excluded[id]=true;assert(not present());st.char.preferences.excluded[id]=nil
    s.quests[id]=nil;assert(not present());s.quests[800001]=log
    k.cache[800001]=U.Copy(f);k.cache[800001].id=800001
    Eq(next(Q.Nameplates.Targets(k,s,st.char.preferences,{id=800001,action="objective"})),nil)
end)

Test("class journal explains an empty catalog and a missing provider instead of a blank page",function()
    local saved={};local keys={"knowledge","state","snapshot","classJourneys","classSnapshot","plan","game"}
    for _,key in ipairs(keys) do saved[key]=Q[key] end
    local tab,selected,advanced=Q.UI.tab,Q.MenuUI.selected,Q.UI.advanced
    local k,s,st=fixture();s.classID=4;k.problem=nil
    Q.knowledge=k;Q.snapshot=s;Q.state=st;Q.classSnapshot=nil
    Q.plan={actions={},problems={},warnings={}};Q.game={Position=function()return s.position end}
    local ok,err=pcall(function()
        Q.UI:Build()
        Q.MenuUI:Open("class");local ui=Q.ClassJournal
        assert(ui.empty:IsShown());assert(ui.empty:GetText():find("не означает",1,true));assert(not ui.content:IsShown())
        k.problem="providerMissing";Q.UI:Refresh();assert(ui.empty:GetText():find("QuestieDB",1,true))
        k.problem=nil;k.ready=false;Q.UI:Refresh();assert(ui.empty:GetText():find("загружается",1,true))
        k.ready=true;s.classID=3;Q.UI:Refresh();assert(not ui.empty:IsShown());assert(ui.content:IsShown())
    end)
    for _,key in ipairs(keys) do Q[key]=saved[key] end
    Q.UI.tab=tab;Q.MenuUI.selected=selected;Q.UI.advanced=advanced;Q.UI:Refresh();assert(ok,err)
end)
