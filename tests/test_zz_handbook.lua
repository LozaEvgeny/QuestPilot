local _,Q=...
local H=Q.Handbook
local function snapshot(faction)
    return {level=14,faction=faction or "Horde",quests={},completed={},historyKnown=true,
        position={mapID=1413,x=.45,y=.7},professions={},offered={}}
end

Test("bag follows both faction starts and all six acceptance turn-in transitions",function()
    for _,faction in ipairs({"Horde","Alliance"}) do
        local s=snapshot(faction)
        local seq=H.Sequence(s)
        Eq(#seq,6); Eq(seq[1].id,faction=="Horde" and 79007 or 79008)
        Eq(H.Progress(s).point.mapID,faction=="Horde" and 1413 or 1436)
        for i,step in ipairs(seq) do
            local p=H.Progress(s); Eq(p.index,i); Eq(p.action,"accept")
            s.quests[step.id]={title="Local " .. step.id,ready=false}
            p=H.Progress(s); Eq(p.index,i); Eq(p.action,"turnin")
            Eq(p.point,Q.HandbookData.bag.points[step.to])
            -- Becoming ready or arriving does not mark completion or skip a hand-in.
            s.quests[step.id].ready=true; Eq(H.Progress(s).index,i)
            s.quests[step.id]=nil; s.completed[step.id]=true
        end
        Eq(H.Progress(s).status,"done")
    end
end)

Test("bag level faction unknown history abandonment and mid-chain resume are conservative",function()
    local s=snapshot(); s.level=13; Eq(H.Progress(s).status,"level")
    s.level=14; s.faction="Neutral"; Eq(H.Progress(s).status,"faction")
    s.quests[79008]={}; Eq(H.Progress(s).step.id,79008)
    s=snapshot(); s.historyKnown=false
    Eq(H.Progress(s).uncertain,true)
    s.completed[79007]=false; Eq(H.Progress(s).uncertain,false)
    s.quests[79974]={}; local p=H.Progress(s); Eq(p.index,4); Eq(p.action,"turnin")
    Eq(s.completed[79192],nil)
    s.completed[79980]=true; s.quests[79974]=nil
    p=H.Progress(s); Eq(p.step.id,79974); Eq(p.action,"accept"); Eq(p.point.mapID,1442)
    s.completed[80001]=true; Eq(H.Progress(s).step.id,79974) -- optional campfire not a gate
end)

Test("bag navigation persists separately never completes on arrival and corpse retains priority",function()
    local state,s,plan,game,ui=Q.state,Q.snapshot,Q.plan,Q.game,Q.UI
    Q.UI=nil; Q.state=Q.State.New({},"bag"); Q.snapshot=snapshot()
    local before=Q.Util.JSON(Q.state.char.preferences)
    assert(H.Start()); Eq(Q.Waypoints.Target().guideID,"sleeping_bag")
    Q.state=Q.State.New(Q.state.root,"bag"); Eq(Q.state.char.activeGuide,"sleeping_bag")
    Eq(Q.State.New(Q.state.root,"friend").char.activeGuide,nil)
    Q.Waypoints.Reconcile(Q.snapshot); Eq(Q.state.char.activeGuide,"sleeping_bag")
    Q.snapshot.quests[79007]={title="Название клиента"}
    Q.Waypoints.QuestEvent("QUEST_ACCEPTED",79007)
    Eq(Q.Waypoints.Target().location.mapID,1436); Eq(Q.Waypoints.Target().title,"Название клиента")
    Q.game={DeathNavigation=function() return {action="corpse"} end}
    Eq(Q.Map:NavigationTarget().action,"corpse")
    Q.game={DeathNavigation=function() return nil end}
    Eq(Q.Map:NavigationTarget().guideID,"sleeping_bag")
    Q.Waypoints.Clear(); Eq(Q.state.char.activeGuide,nil); Eq(next(Q.state.char.completed),nil)
    Eq(Q.Util.JSON(Q.state.char.preferences),before)
    assert(H.Start()); assert(Q.Waypoints.Set({mapID=1413,x=.1,y=.2,title="Manual"}))
    Eq(Q.state.char.activeGuide,nil); Eq(Q.Waypoints.Target().title,"Manual")
    assert(H.Start()); Q.snapshot.completed[79976]=true; H.Reconcile(Q.snapshot)
    Eq(Q.state.char.activeGuide,nil); Eq(Q.Waypoints.Target(),nil)
    Q.state,Q.snapshot,Q.plan,Q.game,Q.UI=state,s,plan,game,ui
end)

Test("bag step changes discard stale selected map pins but preserve other previews",function()
    local state,s,ui,selected=Q.state,Q.snapshot,Q.UI,Q.Map.selected
    Q.UI=nil; Q.state=Q.State.New({},"bag-map"); Q.snapshot=snapshot(); assert(H.Start())
    Q.Map.selected=H.Target(); local same=Q.Map.selected
    H.Reconcile(Q.snapshot); Eq(Q.Map.selected,same)
    Q.snapshot.quests[79007]={}; H.Reconcile(Q.snapshot); Eq(Q.Map.selected,nil)
    Q.Map.selected=H.Target(); Q.snapshot.quests[79007]=nil; Q.snapshot.completed[79007]=true
    H.Reconcile(Q.snapshot); Eq(Q.Map.selected,nil)
    Q.Map.selected={action="objective",id=123}; H.Reconcile(Q.snapshot); Eq(Q.Map.selected.id,123)
    Q.state,Q.snapshot,Q.UI,Q.Map.selected=state,s,ui,selected
end)

Test("bag invalid saved intent is discarded and does not change completion",function()
    local root={characters={x={activeGuide={code="bad"}},y={activeGuide="unknown"},
        z={activeGuide="sleeping_bag",waypoint={mapID=1413,x=.1,y=.1,title="Manual"}}}}
    for _,key in ipairs({"x","y","z"}) do Eq(Q.State.New(root,key).char.activeGuide,nil) end
end)

Test("profession adapter preserves secondary index holes and missing data is not zero",function()
    local gp,info,lines,line=GetProfessions,GetProfessionInfo,GetNumSkillLines,GetSkillLineInfo
    GetProfessions=function() return nil,2,nil,nil,nil,6 end
    GetProfessionInfo=function(i)
        if i==2 then return "Herbalism",123,30,75,0,0,182 end
        return "First Aid",456,75,150,0,0,129
    end
    GetNumSkillLines=nil; GetSkillLineInfo=nil
    local game=Q.GameAdapter.New(Q.State.New({},"skills"))
    local professions=game:Professions(); Eq(professions[182].rank,30); Eq(professions[129].max,150)
    GetProfessions=nil
    Eq(next(game:Professions()),nil)
    GetNumSkillLines=function() return 3 end
    GetSkillLineInfo=function(i)
        if i==1 then return "Травничество",false,false,50,0,0,75 end
        if i==2 then return "Первая помощь",true,false,0,0,0,0 end
        return "First Aid",false,false,0/0,0,0,75
    end
    professions=game:Professions(); Eq(professions[182].rank,50); Eq(professions[129],nil)
    GetProfessions,GetProfessionInfo,GetNumSkillLines,GetSkillLineInfo=gp,info,lines,line
end)

Test("profession trainer filtering uses faction not race and favors the current zone",function()
    local s=snapshot(); s.position.mapID=2521; s.raceID=91
    for _,prof in ipairs(Q.HandbookData.professions) do
        local trainers=H.Trainers(prof,s)
        Eq(#trainers,5); Eq(trainers[1].mapID,2521); Eq(trainers[2].mapID,2521)
        for _,t in ipairs(trainers) do assert(t.faction~="Alliance"); assert(Q.Util.Location(t)) end
        s.faction="Neutral"; Eq(#H.Trainers(prof,s),2); s.faction="Horde"
    end
end)

Test("handbook tabs actual controls update tracker and restore the underlying quest UI",function()
    local state,s,tab,plan=Q.state,Q.snapshot,Q.UI.tab,Q.plan
    Q.state=Q.State.New({},"handbook-ui"); Q.snapshot=snapshot(); Q.snapshot.position.mapID=2521
    Q.plan={actions={},problems={},warnings={}}
    local b=Q.HandbookUI
    b:Open("chains"); assert(b.frame:IsShown()); assert(b.go:IsShown())
    assert(b.details:GetText():find("Сейчас: Взять",1,true))
    b.go.scripts.OnClick(); Eq(Q.state.char.activeGuide,"sleeping_bag")
    assert(Q.UI.instruction:GetText():find("обгоревшие",1,true))
    Eq(Q.UI.now:GetText(),Q.Activity:Name() .. "  /  " .. Q.L.accept)
    Q.plan.actions={{id=94897,action="objective",title="Посторонний квест прокачки"}}
    Q.UI:RenderTracker();Eq(Q.UI.nextStep:GetText(),"")
    Q.UI:Current(); Eq(Q.UI.tab,"chains")
    b:Open("professions"); b.cards[2].scripts.OnClick()
    assert(b.details:GetText():find("Первая помощь",1,true)); assert(b.details:GetText():find("неизвестен",1,true))
    Eq(b.trainers[1].mapID,2521)
    b.go.scripts.OnClick(); Eq(Q.state.char.activeGuide,nil); Eq(Q.Waypoints.Target().location.mapID,2521)
    Q.UI:RenderTracker();assert(Q.UI.nextStep:GetText():find("Посторонний квест прокачки",1,true))
    b.next.scripts.OnClick(); Eq(b.trainer,2)
    b.stop.scripts.OnClick(); Eq(Q.Waypoints.Target(),nil)
    Q.UI.tab="route"; Q.UI:Refresh(); Eq(b.frame:IsShown(),false)
    Q.state,Q.snapshot,Q.plan,Q.UI.tab=state,s,plan,tab; Q.UI:Refresh()
end)

Test("bag source cards and English fallback contain no untrusted executable content",function()
    local locale=Q.state.char.preferences.uiLocale
    Q.state.char.preferences.uiLocale="enUS"
    Eq(H.Text("русский","English"),"English")
    local b=Q.HandbookData.bag
    assert(b.source:find("https://www.wowhead.com/forever/",1,true)==1)
    Eq(b.start.Horde,79007); Eq(b.start.Alliance,79008)
    for _,id in ipairs(H.IDs()) do assert(Q.Util.ID(id)) end
    Q.state.char.preferences.uiLocale=locale
end)
