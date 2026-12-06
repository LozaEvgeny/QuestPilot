local _,Q=...
Test("turn-in preview button and tracker use the same route without browsing side effects",function()
    local names={"state","snapshot","knowledge","journeyPlan","plan","game","pending","generation"}
    local saved={};for _,key in ipairs(names) do saved[key]=Q[key] end
    local oldAPI,oldTab=ShortestPathForever,Q.UI.tab
    local k=Q.Knowledge.New();k:Index()
    local s={level=44,classID=7,raceID=6,faction="Horde",historyKnown=true,quests={},completed={},position={mapID=1454,x=.5,y=.5}}
    k.cache[991001]={id=991001,name="Длинное название готового задания",turninLocations={{mapID=1454,x=.6,y=.5}}}
    k.areaIndex[2437]={991001} -- RFC provider area
    -- Use an explicit reviewed roster fixture, independent of area aliases.
    local oldRoster=Q.DungeonRoster.rfc;Q.DungeonRoster.rfc={991001}
    s.quests[991001]={title=k.cache[991001].name,ready=true,objectives={}}
    Q.state=Q.State.New({},"circuit-ui");Q.snapshot=s;Q.knowledge=k;Q.journeyPlan=nil;Q.plan={actions={},problems={}}
    Q.game={Position=function() return s.position end};ShortestPathForever=nil
    local ok,err=pcall(function()
        Q.MenuUI:Open("dungeons","rfc")
        assert(Q.DungeonUI.turnins:IsVisible())
        local row=Q.MenuUI.checklist.rows[1]
        Eq(row.id,991001);Eq(row.ready,true);Eq(Q.MenuUI.checklist.ready,1)
        assert(Q.DungeonUI.quests[1].status:GetText():find("67E8A5",1,true))
        Eq(Q.DungeonUI.follow:GetText(),"Вести на сдачу")
        assert(Q.DungeonUI.nowLabel:GetText():find("ГОТОВО К СДАЧЕ",1,true))
        local before=Q.Util.JSON(Q.state.char);local snapshot=Q.Util.JSON(s)
        Q.DungeonUI.turnins.scripts.OnClick()
        local c=Q.DungeonCircuit
        assert(c.frame:IsShown());assert(c.start:IsEnabled());assert(c.text:GetText():find(s.quests[991001].title,1,true))
        Eq(Q.Util.JSON(Q.state.char),before);Eq(Q.Util.JSON(s),snapshot)
        c.start.scripts.OnClick();Eq(Q.state.char.journey.kind,"turnins");Eq(Q:CurrentTask().id,991001)
        Eq(c.frame:IsShown(),false);Eq(Q.UI.currentPin:GetText(),"Маршрут сдачи")
        Q.UI.currentPin.scripts.OnClick();Eq(c.frame:IsShown(),true);Eq(Q.state.char.journey.kind,"turnins")
        c.stop.scripts.OnClick();Eq(Q.state.char.journey,nil)
        s.quests={};c.preview=nil;c:RefreshUI();Eq(c.start:IsEnabled(),false)
        c.frame:Hide()
    end)
    Q.DungeonRoster.rfc=oldRoster;ShortestPathForever=oldAPI;Q.UI.tab=oldTab
    for _,key in ipairs(names) do Q[key]=saved[key] end
    if Q.DungeonCircuit.frame then Q.DungeonCircuit.frame:Hide() end
    Q.MenuUI.dungeonSnapshot=nil;Q.UI:Refresh()
    assert(ok,err)
end)

Test("ready prerequisite is highlighted separately from completed and failed quest stages",function()
    local k=Q.Knowledge.New();k:Index()
    local s={level=44,classID=7,raceID=6,faction="Horde",historyKnown=true,quests={},completed={},position={mapID=1454,x=.5,y=.5}}
    local p=Q.State.New({},"ready-prerequisite").char.preferences
    k.areaIndex[1337]={991002}
    k.cache[991002]={id=991002,name="Final",minLevel=1,preAll={991001},pickupLocations={{mapID=1454,x=.4,y=.5}}}
    k.cache[991001]={id=991001,name="Prequest",minLevel=1,turninLocations={{mapID=1454,x=.4,y=.5}}}
    s.quests[991001]={title="Prequest",ready=true,objectives={}}
    local r=Q.Journeys.Dungeon("uldaman",k,s,p);local row
    for _,v in ipairs(r.checklist.rows) do if v.id==991002 then row=v end end
    assert(row and row.ready);assert(row.label:find("Предквест",1,true));Eq(r.checklist.ready,1)
    local timeline=Q.DungeonBrowser.Timeline(row,k,s,p)
    Eq(timeline.steps[1].state,"ready");Eq(timeline.steps[1].color,"67E8A5");Eq(timeline.steps[2].state,"later")
    s.quests[991001].failed=true;r=Q.Journeys.Dungeon("uldaman",k,s,p);Eq(r.checklist.ready,0)
    s.quests={};s.completed[991001]=true;r=Q.Journeys.Dungeon("uldaman",k,s,p);Eq(r.checklist.ready,0)
end)
