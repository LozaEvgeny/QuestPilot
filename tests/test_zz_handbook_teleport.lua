local _,Q=...
local H=Q.Handbook
local key="gnomeregan_teleport"
local function snapshot()
    return {level=55,classID=7,raceID=6,faction="Horde",quests={},completed={},historyKnown=true,
        position={mapID=1454,x=.75,y=.25},professions={},offered={},locale="ruRU"}
end
local function scenario(fn)
    local keys={"state","snapshot","plan","journeyPlan","RequestPlan","game","pending"}
    local saved={};for _,name in ipairs(keys) do saved[name]=Q[name] end
    local b=Q.HandbookUI
    local tab,chain,profession,trainer,selected=Q.UI.tab,b.chain,b.profession,b.trainer,Q.Map.selected
    Q.state=Q.State.New({},"teleport-test");Q.snapshot=snapshot();Q.journeyPlan=nil
    Q.plan={actions={},problems={},warnings={}};Q.RequestPlan=function() end
    Q.game={Position=function() return Q.snapshot.position end}
    local ok,err=pcall(fn,Q.snapshot,Q.state.char,b)
    for _,name in ipairs(keys) do Q[name]=saved[name] end
    Q.UI.tab=tab;b.chain=chain;b.profession=profession;b.trainer=trainer;Q.Map.selected=selected
    Q.UI:Refresh();assert(ok,err)
end

Test("teleporter follows acceptance of Rig Wars without requiring a boss kill",function()
    scenario(function(s,c)
        assert(H.Start(key));Eq(c.activeGuide,key)
        local task=H.Target();Eq(task.guideIndex,1);Eq(task.guideAction,"accept");Eq(task.location.mapID,1454)
        local guide=Q.Guide.Step(task,s,Q.knowledge,c.preferences)
        assert(guide.instruction:find("достаточно принять",1,true));assert(guide.why:find("1 / 3",1,true))
        s.quests[2841]={ready=false};H.Reconcile(s)
        task=H.Target();Eq(task.guideIndex,2);Eq(task.guideAction,"accept");Eq(task.location.x,.755)
        Eq(s.completed[2841],nil);assert(task.instruction:find("Совиком",1,true))
        s.quests[2842]={title="Главный инженер Скути",ready=false};H.Reconcile(s)
        task=H.Target();Eq(task.guideIndex,2);Eq(task.guideAction,"objective");Eq(task.location.mapID,1434)
        assert(Q.Guide.Step(task,s,Q.knowledge,c.preferences).instruction:find("корабль",1,true))
        s.quests[2842].ready=true;Eq(H.Target().guideAction,"turnin")
        s.quests[2842]=nil;s.completed[2842]=true;H.Reconcile(s)
        Eq(H.Target().guideIndex,3);Eq(H.Target().guideAction,"accept")
        s.quests[2843]={ready=false};Eq(H.Target().guideAction,"objective")
        s.position=Q.Util.Copy(H.Target().location);H.Reconcile(s)
        Eq(c.activeGuide,key);Eq(s.completed[2843],nil)
        s.quests[2843].ready=true;Eq(H.Target().guideAction,"turnin")
        s.quests[2843]=nil;s.completed[2843]=true;H.Reconcile(s)
        Eq(c.activeGuide,nil);Eq(H.Progress(s,key).status,"done");Eq(H.Start(key),false)
        Eq(s.completed[2841],nil);Eq(next(c.completed),nil)
    end)
end)

Test("teleporter resumes later journal evidence and keeps faction level history gates",function()
    local s=snapshot()
    s.faction="Alliance";Eq(H.Progress(s,key).status,"faction")
    s.faction="Neutral";Eq(H.Progress(s,key).status,"faction")
    s.faction="Horde";s.level=24;Eq(H.Progress(s,key).status,"level")
    s.quests[2842]={ready=false};Eq(H.Progress(s,key).step.id,2842)
    s.quests={};s.completed[2841]=true;Eq(H.Progress(s,key).step.id,2842)
    s.completed={};s.level=55;s.historyKnown=false
    assert(H.Progress(s,key).uncertain)
    s.completed[2841]=false;assert(not H.Progress(s,key).uncertain)
    s.quests[2843]={ready=false};Eq(H.Progress(s,key).step.id,2843)
    Eq(H.Progress(s,key).action,"objective");Eq(s.completed[2842],nil)
    s.completed[2843]=true;Eq(H.Progress(s,key).status,"next")
    s.quests={};Eq(H.Progress(s,key).status,"done")
    local ids={};for _,id in ipairs(H.IDs()) do ids[id]=true end
    assert(ids[2841] and ids[2842] and ids[2843] and ids[79976])
end)

Test("teleporter saved route survives reload mode switches and farming detours",function()
    scenario(function(s,c)
        assert(H.Start(key))
        Q.state=Q.State.New(Q.state.root,"teleport-test");c=Q.state.char
        Eq(c.activeGuide,key);Eq(H.Target().guideID,key)
        assert(Q.Activity:Select("dungeons"));Eq(c.activeGuide,nil)
        assert(Q.Activity:Select("leveling"));Eq(c.activeGuide,key)
        if Q.FarmingData.publicUnavailable then Eq(Q.Farming.Start(70),false) else local card=Q.Farming.Get(70);assert(card);assert(Q.Farming.Start(70));assert(Q.Farming.Stop()) end
        Eq(c.activeGuide,key);Eq(H.Target().guideID,key)
        Q.Map.selected=H.Target();s.quests[2841]={ready=false};H.Reconcile(s);Eq(Q.Map.selected,nil)
        local old=H.Target();Q.Map.selected=old;H.Reconcile(s);Eq(Q.Map.selected,old)
        Q.Waypoints.Clear();Eq(c.activeGuide,nil)
        local malformed=Q.State.New({characters={bad={activeGuide={key=key}}}},"bad")
        Eq(malformed.char.activeGuide,nil);Eq(H.Start("unknown"),false)
    end)
end)

Test("useful quest controls select teleporter without changing routes and keep existing cards",function()
    scenario(function(s,c,b)
        b.chain="sleeping_bag";b:Open("chains")
        assert(b.cards[3]:IsShown());assert(b.cards[3]:GetText():find("Гномреган",1,true))
        local before=Q.Util.JSON(c)
        b.cards[3].scripts.OnClick();Eq(Q.Util.JSON(c),before)
        assert(b.details:GetText():find("Скути",1,true));assert(b.details:GetText():find("Техновойны",1,true))
        b.go.scripts.OnClick();Eq(c.activeGuide,key)
        assert(Q.UI.instruction:GetText():find("Ногга",1,true))
        assert(Q.MenuUI.activity:GetText():find("Гномреган",1,true))
        b.cards[1].scripts.OnClick();assert(b.details:GetText():find("Уютный спальный мешок",1,true))
        Eq(c.activeGuide,key)
        Q.UI:Current();Eq(b.chain,key)
        b.cards[2].scripts.OnClick();Eq(Q.UI.tab,"dungeons");Eq(c.activeGuide,key)
        b:Open("professions");assert(not b.cards[3]:IsShown())
        b.cards[2].scripts.OnClick();assert(b.details:GetText():find("Первая помощь",1,true))
        b:Open("chains");Eq(b.chain,key)
        s.completed[2843]=true;H.Reconcile(s);b:Refresh()
        assert(b.go:GetText():find("К телепорту",1,true));b.go.scripts.OnClick()
        Eq(Q.Waypoints.Target().location.mapID,1434);Eq(c.activeGuide,nil)
        s.faction="Alliance";b:Refresh();assert(not b.cards[3]:IsShown());Eq(b.chain,"sleeping_bag")
    end)
end)

Test("teleporter English presentation and source date follow the selected guide",function()
    scenario(function(s,c,b)
        c.preferences.uiLocale="enUS";s.locale="enUS"
        b:Open("chains");b.cards[3].scripts.OnClick()
        assert(b.details:GetText():find("Goblin Transponder",1,true))
        assert(b.details:GetText():find("Chief Engineer Scooty",1,true))
        assert(H.SourceLabel(Q.HandbookData.gnomeregan):find("2026-12-02",1,true))
        assert(H.Start(key));assert(H.Target().instruction:find("Nogg",1,true))
        assert(H.GuideName(key):find("Gnomeregan",1,true))
    end)
end)
