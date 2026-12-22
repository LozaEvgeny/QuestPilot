local _,Q=...
local function scenario(fn)
    local saved={};local keys={"state","snapshot","knowledge","plan","journeyPlan","pending","generation"}
    for _,key in ipairs(keys) do saved[key]=Q[key] end
    local tab,advanced=Q.UI.tab,Q.UI.advanced
    local m,d=Q.MenuUI,Q.DungeonUI
    local old={m.selected,m.questSelected,m.nearby,d.catalog,d.key,d.selectedID,d.stageID,d.query}
    local expanded=d.expanded;d.expanded={}
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local s={level=40,classID=7,raceID=2,faction="Horde",completed={},quests={},offered={},historyKnown=true,
        position={mapID=1413,x=.5,y=.5}}
    local st=Q.State.New({},"dungeon-ui-test")
    for _,id in ipairs({800101,800102,800103}) do
        k.cache[id]={id=id,name="Этап "..id,minLevel=10,faction="Horde",confidence="published",
            pickupLocations={{mapID=1413,x=.4,y=.5}},locations={{mapID=1413,x=.6,y=.5}},turninLocations={{mapID=1413,x=.4,y=.5}}}
    end
    k.cache[800103].name="Очень длинное название заключительного задания в цепочке подземелья"
    k.cache[800103].preAll={800102};k.cache[800102].preAll={800101};k.areaIndex[1337]={800103}
    Q.state,Q.snapshot,Q.knowledge=st,s,k;Q.plan={actions={},problems={}};Q.journeyPlan=nil
    m.dungeonSnapshot=nil;m.nearby=false;m.questDungeon=nil;m.questSelected=nil
    d.catalog=true;d.key=nil;d.stageID=nil;d.query=""
    local ok,err=pcall(fn,k,s,st,m,d)
    for _,key in ipairs(keys) do Q[key]=saved[key] end
    Q.UI.tab,Q.UI.advanced=tab,advanced
    m.selected,m.questSelected,m.nearby,d.catalog,d.key,d.selectedID,d.stageID,d.query=unpack(old)
    d.expanded=expanded
    m.dungeonSnapshot=nil;Q.UI:Refresh()
    assert(ok,err)
end

Test("dungeon timeline keeps confirmed completion separate from unknown earlier steps",function()
    scenario(function(k,s,st,m,d)
        s.quests[800103]={title=k.cache[800103].name,ready=false,objectives={}}
        s.completed[800101]=true
        m:Open("dungeons","uldaman")
        local t=d.timeline;Eq(t.count,3);Eq(t.completed,1);Eq(t.current,3)
        Eq(t.steps[1].state,"done");Eq(t.steps[2].state,"later");Eq(t.steps[3].state,"active")
        Eq(t.steps[2].caption,"Предыдущий этап")
        assert(not s.completed[800102]);assert(d.quests[1]:GetHeight()>79)
        assert(d.now:GetHeight()>d.nowText:GetHeight()+d.nowName:GetHeight())
    end)
end)

Test("catalog search chain preview map and hints browse without changing the current journey",function()
    scenario(function(k,s,st,m,d)
        s.completed[800101]=true
        s.quests[800102]={title="Этап 800102",ready=false,objectives={}}
        Q.Journeys.Start({kind="dungeon",key="uldaman"})
        local before=Q.Util.JSON(st.char);local snap=Q.Util.JSON(s)
        m:Open("dungeons","uldaman");Eq(d.catalog,false);Eq(m.body:IsShown(),false);Eq(d.frame:IsVisible(),true)
        Eq(d.stageID,800102)
        d.quests[1].chain.scripts.OnClick()
        d.stages[3].scripts.OnClick(d.stages[3]);Eq(d.stageID,800103)
        Eq(d.nowLabel:GetText(),"ПРОСМОТР ЭТАПА");Eq(d.readScroll.scroll,0)
        local open=Q.HintUI.Open;local requested
        Q.HintUI.Open=function(_,id) requested=id end;d.hint.scripts.OnClick();Q.HintUI.Open=open
        Eq(requested,800103)
        local map=Q.Map.Open;local mapped
        Q.Map.Open=function(_,task) mapped=task end;d.map.scripts.OnClick();Q.Map.Open=map
        Eq(mapped.id,800103);Eq(mapped.location.x,.4)
        d.back.scripts.OnClick();Eq(d.catalog,true);Eq(d.catalogScroll:IsShown(),true);Eq(d.readScroll:IsShown(),false)
        d.search:SetText("УЛЬДА");d.search.scripts.OnTextChanged(d.search)
        Eq(d.tiles[1].entry.key,"uldaman");Eq(d.tiles[2]:IsShown(),false)
        d.tiles[1].scripts.OnClick(d.tiles[1]);Eq(d.catalog,false);Eq(m.entry.key,"uldaman")
        Eq(d.query,"");Eq(d.quests[1]:IsVisible(),true)
        Eq(Q.Util.JSON(st.char),before);Eq(Q.Util.JSON(s),snap)
    end)
end)

Test("chain guidance follows its live prerequisite and rechecks a newly locked final step",function()
    scenario(function(k,s,st,m,d)
        k.cache[800103].minLevel=50
        m:Open("dungeons","uldaman");Eq(d.follow:IsShown(),true)
        d.quests[1].chain.scripts.OnClick()
        d.stages[3].scripts.OnClick(d.stages[3]);d.follow.scripts.OnClick()
        Eq(st.char.journey.focusGoal,800103);Eq(Q.journeyPlan.task.id,800101)
        local before=Q.Util.JSON(st.char)
        s.completed[800101]=true;s.completed[800102]=true
        -- Even if the painted button was ready a moment ago, its action must be checked again.
        d.follow.scripts.OnClick();Eq(Q.Util.JSON(st.char),before)
        Eq(d:CurrentRow().canFollow,false)
    end)
end)

Test("dungeon coordinate links reject stale forged hidden and combat actions",function()
    scenario(function(k,s,st,m,d)
        m:Open("dungeons","uldaman")
        local link=next(d.coordinateLinks);assert(link,"expected a registered pickup coordinate")
        local before=Q.Util.JSON(st.char)
        local nav=Q.PathBridge.Navigate;local called=0
        Q.PathBridge.Navigate=function(_,task,keep) called=called+1;Eq(task.id,800101);Eq(keep,false);return true end
        d.now.scripts.OnHyperlinkClick(d.now,"qpdungeon:forged",nil,"LeftButton");Eq(called,0)
        local combat=InCombatLockdown;InCombatLockdown=function() return true end
        d.now.scripts.OnHyperlinkClick(d.now,link,nil,"LeftButton");InCombatLockdown=combat;Eq(called,0)
        s.quests[800101]={title="Этап 800101",ready=false,objectives={}}
        d.now.scripts.OnHyperlinkClick(d.now,link,nil,"LeftButton");Eq(called,0)
        s.quests[800101]=nil;m.dungeonSnapshot=nil;m:Refresh();link=next(d.coordinateLinks);assert(link)
        d.frame:Hide();d.now.scripts.OnHyperlinkClick(d.now,link,nil,"LeftButton");Eq(called,0)
        d.frame:Show();d.now.scripts.OnHyperlinkClick(d.now,link,nil,"LeftButton");Eq(called,1)
        Q.PathBridge.Navigate=nav
        Eq(Q.Util.JSON(st.char),before)
    end)
end)

Test("dungeon search uses plain Cyrillic names and never pattern syntax",function()
    Eq(Q.DungeonBrowser.Search("Зул'Фаррак","ЗУЛ'ф"),true)
    Eq(Q.DungeonBrowser.Search("Пещеры Стенаний","СТЕН"),true)
    Eq(Q.DungeonBrowser.Search("Пещеры Стенаний",".*"),false)
end)

Test("skip chain cancels the destination and persists without abandoning or completing quests",function()
    scenario(function(k,s,st,m,d)
        s.quests[800101]={title="Этап 800101",ready=true,objectives={}}
        local quests=Q.Util.JSON(s.quests);local completed=Q.Util.JSON(s.completed)
        assert(Q.Journeys.Start({kind="dungeon",key="uldaman"}))
        m:Open("dungeons","uldaman")
        local stopped=0;local stop=Q.PathBridge.Stop
        Q.PathBridge.Stop=function() stopped=stopped+1;return true end
        d.skip.scripts.OnClick()
        Q.PathBridge.Stop=stop
        Eq(stopped,1);Eq(d.skip:GetText(),"Вернуть цепочку");Eq(d.follow:IsShown(),false)
        for _,id in ipairs({800101,800102,800103}) do assert(Q.State.IsSkipped(st.char.preferences,id)) end
        Eq(Q:CurrentTask(),nil);Eq(d.checklist.missing,0);Eq(d.checklist.ready,0)
        Eq(d.checklist.completed,0);Eq(d.checklist.skipped,1)
        Eq(Q.Util.JSON(s.quests),quests);Eq(Q.Util.JSON(s.completed),completed)
        local loaded=Q.State.New(Q.Util.Copy(st.root),st.key)
        assert(Q.State.IsSkipped(loaded.char.preferences,800103))
        local other=Q.State.New(loaded.root,"another-character")
        Eq(Q.State.IsSkipped(other.char.preferences,800103),false)
        -- Later acceptance must not silently opt this chain back in.
        s.quests[800101]=nil;s.completed[800101]=true
        s.quests[800102]={title="Этап 800102",ready=true,objectives={}}
        local route=Q.Journeys.Dungeon("uldaman",k,s,loaded.char.preferences,nil,true)
        Eq(route.task,nil);Eq(route.checklist.missing,0);Eq(route.checklist.ready,0)
        Eq(Q.Journeys.JournalQuest(800102,k,s,loaded.char.preferences).task,nil)
        Eq(Q.DungeonCircuit.Build(k,s,loaded.char.preferences).total,0)
        m.dungeonSnapshot=nil;m:Refresh();d.skip.scripts.OnClick()
        Eq(Q.State.IsSkipped(st.char.preferences,800101),false)
        Eq(Q.State.IsSkipped(st.char.preferences,800103),false)
        Eq(d.skip:GetText(),"Пропустить цепочку");assert(Q:CurrentTask())
    end)
end)

Test("skip chain advances to unrelated work and removes only skipped preparation",function()
    scenario(function(k,s,st,m,d)
        k.cache[800104]={id=800104,name="Другой квест",minLevel=10,faction="Horde",confidence="published",
            pickupLocations={{mapID=1413,x=.8,y=.5}}}
        k.areaIndex[1337]={800103,800104}
        m:Open("dungeons","uldaman");m.questSelected=800103;m:Refresh()
        Eq(d.checklist.missing,2)
        assert(Q.Journeys.Start({kind="dungeon",key="uldaman",focusGoal=800103}))
        local history=#st.char.history
        d.skip.scripts.OnClick()
        Eq(Q:CurrentTask().id,800104);Eq(d.checklist.missing,1)
        assert(not Q.State.IsSkipped(st.char.preferences,800104))
        local route=Q.Journeys.Dungeon("uldaman",k,s,st.char.preferences,nil,true)
        assert(not Q.Journeys.MissingPreparation(route.checklist):find("800103",1,true))
        assert(not Q.DungeonBrowser.PreparationNext(route.checklist):find("800101",1,true))
        Eq(#st.char.history,history+1);assert(st:Undo());Eq(Q.State.IsSkipped(st.char.preferences,800103),false)
    end)
end)

Test("skip button rejects combat and hidden controls and preserves manual deferrals",function()
    scenario(function(k,s,st,m,d)
        m:Open("dungeons","uldaman")
        local before=Q.Util.JSON(st.char)
        local combat=InCombatLockdown;InCombatLockdown=function() return true end
        d.skip.scripts.OnClick();InCombatLockdown=combat;Eq(Q.Util.JSON(st.char),before)
        d.frame:Hide();d.skip.scripts.OnClick();Eq(Q.Util.JSON(st.char),before);d.frame:Show()
        assert(st:Change("defer",800102,"manual"));assert(st:Change("exclude",800101))
        d.skip.scripts.OnClick();d.skip.scripts.OnClick()
        assert(st.char.preferences.deferred[800102]);assert(st.char.preferences.excluded[800101])
        Q.DungeonAtlasUI.section="map";m:Refresh();Eq(d.skip:IsShown(),false)
        Q.DungeonAtlasUI.section="quests";m:Refresh()
    end)
end)

Test("skip list includes explicit continuations once and rejects invalid persisted input",function()
    scenario(function(k,s,st,m,d)
        k.cache[800103].nextQuest=800105;k.cache[800105]={id=800105,nextQuest=800103}
        m:Open("dungeons","uldaman")
        local ids=Q.DungeonBrowser.SkipIDs(d:CurrentRow(),k);Eq(#ids,4)
        Eq(st:Change("skipChain",800103,{"invalid"}),false)
        assert(st:Change("skipChain",800103,ids));assert(Q.State.IsSkipped(st.char.preferences,800105))
        st.char.preferences.skippedChains.bad="invalid"
        local loaded=Q.State.New(st.root,st.key);Eq(loaded.char.preferences.skippedChains.bad,nil)
    end)
end)

Test("skipping an independent goal keeps a shared prerequisite needed by its sibling",function()
    scenario(function(k,s,st,m,d)
        k.cache[800104]={id=800104,name="Другая ветка",minLevel=10,faction="Horde",confidence="published",
            preAll={800101},pickupLocations={{mapID=1413,x=.8,y=.5}}}
        k.areaIndex[1337]={800103,800104}
        m:Open("dungeons","uldaman");m.questSelected=800103;m:Refresh()
        assert(Q.Journeys.Start({kind="dungeon",key="uldaman",focusGoal=800103}))
        d.skip.scripts.OnClick()
        assert(Q.State.IsSkipped(st.char.preferences,800103))
        assert(not Q.State.IsSkipped(st.char.preferences,800101))
        assert(not Q.State.IsSkipped(st.char.preferences,800104))
        Eq(Q:CurrentTask().id,800101);Eq(Q.journeyPlan.currentRoute.id,800104)
        Eq(d.checklist.missing,1)
        m.questSelected=800104;m:Refresh();assert(d.follow:IsShown());Eq(d.skip:GetText(),"Пропустить цепочку")
        d.skip.scripts.OnClick();Eq(d.checklist.missing,0);Eq(Q:CurrentTask(),nil)
        m.questSelected=800103;m:Refresh();d.skip.scripts.OnClick()
        Eq(Q:CurrentTask().id,800101);Eq(Q.journeyPlan.currentRoute.id,800103)
        assert(Q.State.IsSkipped(st.char.preferences,800104))
        assert(not Q.State.IsSkipped(st.char.preferences,800101));Eq(d.checklist.missing,1)
    end)
end)

Test("skip clears a quest pickup waypoint but preserves unrelated manual coordinates",function()
    scenario(function(k,s,st,m,d)
        assert(Q.Journeys.Start({kind="dungeon",key="uldaman"}))
        assert(Q.Waypoints.Set({mapID=1413,x=.4,y=.5,title="Quest pickup",questID=800101}))
        m:Open("dungeons","uldaman");d.skip.scripts.OnClick()
        Eq(st.char.waypoint,nil);assert(st.char.journey);Eq(Q:CurrentTask(),nil)
        d.skip.scripts.OnClick()
        assert(Q.Waypoints.Set({mapID=1413,x=.2,y=.3,title="My manual point"}))
        local before=Q.Util.JSON(st.char.waypoint)
        m:Open("dungeons","uldaman");d.skip.scripts.OnClick()
        Eq(Q.Util.JSON(st.char.waypoint),before)
    end)
end)

Test("skip cancels a preview route to the selected chain while another task is current",function()
    scenario(function(k,s,st,m,d)
        local oldID=Q.PathBridge.mapQuestID
        Q.PathBridge.mapQuestID=800103
        local stop=Q.PathBridge.Stop;local stopped=0
        Q.PathBridge.Stop=function(_,preserve) assert(preserve);stopped=stopped+1;return true end
        Q.plan.actions={{id=800199,title="Other task",action="accept"}}
        m:Open("dungeons","uldaman");d.skip.scripts.OnClick()
        Q.PathBridge.Stop=stop;Q.PathBridge.mapQuestID=oldID
        Eq(stopped,1);Eq(Q.plan.actions[1].id,800199)
    end)
end)

Test("catalog search ignores name separators and yo while retaining literal punctuation",function()
    local search=Q.DungeonBrowser.Search
    for _,query in ipairs({"зулфаррак","Зул Фаррак","Зул-Фаррак","Зул’Фаррак","Зул`Фаррак","ЗулʼФаррак"}) do
        Eq(search("Зул'Фаррак",query),true,query)
    end
    Eq(search("Железношёлковая паутина","ЖЕЛЕЗНОШЕЛКОВАЯ"),true)
    Eq(search("Железношелковая паутина","железношёлковая"),true)
    Eq(search("Крепость Тёмного Клыка","  ТЕМНОГО   клыка  "),true)
    Eq(search("Кратер Ун‑Горо","унгоро"),true)
    Eq(search("Ун Горо","Ун Горо"),true)
    Eq(search("Зул'Фаррак","зул.*"),false)
    Eq(search("Зул'Фаррак",".*[%"),false)
    Eq(search("Зул'Фаррак","'—"),false)
    Eq(search("Зул'Фаррак"," \t "),true)
    Eq(search("Зул'Фаррак",nil),true)
end)
