local _,Q=...
local function scenario(fn)
    local saved={}
    for _,key in ipairs({"state","snapshot","knowledge","plan","journeyPlan","classJourneys","classSnapshot","pending","generation"}) do saved[key]=Q[key] end
    local tab,advanced,selected=Q.UI.tab,Q.UI.advanced,Q.UI.selected
    local menuSelected,preview=Q.MenuUI.selected,Q.MenuUI.preview
    local nearby=Q.MenuUI.nearby; Q.MenuUI.nearby=false
    local questDungeon,questSelected,questOverview=Q.MenuUI.questDungeon,Q.MenuUI.questSelected,Q.MenuUI.questOverview
    local mapSelected=Q.Map.selected
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local s={level=14,classID=7,raceID=2,faction="Horde",completed={},quests={},offered={},historyKnown=true,
        position={mapID=1413,x=.5,y=.5}}
    local st=Q.State.New({},"menu-test")
    for _,id in ipairs({101,102,103,201,202,203}) do
        k.cache[id]={id=id,name="Quest " .. id,minLevel=10,faction="Horde",confidence="published",
            pickupLocations={{mapID=1413,x=.4,y=.5}},locations={{mapID=1413,x=.7,y=.5}},turninLocations={{mapID=1413,x=.4,y=.5}}}
    end
    k.cache[103].preAll={102}; k.cache[102].preAll={101}
    for _,id in ipairs({101,102,103}) do k.cache[id].classMask=64 end
    Q.state,Q.snapshot,Q.knowledge=st,s,k
    Q.journeyPlan=nil; Q.classJourneys={}; Q.classSnapshot=s
    Q.plan={actions={{id=201,title="First quest",action="accept",location={mapID=1413,x=.4,y=.5}},
        {id=202,title="Second quest",action="accept",location={mapID=1413,x=.45,y=.5}}},problems={}}
    Q.MenuUI.dungeonSnapshot=nil; Q.UI.advanced=false; Q.UI.selected=nil
    Q.MenuUI.questDungeon=nil; Q.MenuUI.questSelected=nil; Q.MenuUI.questOverview=false
    local ok,err=pcall(fn,k,s,st)
    for _,key in ipairs({"state","snapshot","knowledge","plan","journeyPlan","classJourneys","classSnapshot","pending","generation"}) do Q[key]=saved[key] end
    Q.UI.tab,Q.UI.advanced,Q.UI.selected=tab,advanced,selected
    Q.MenuUI.selected,Q.MenuUI.preview=menuSelected,preview; Q.Map.selected=mapSelected
    Q.MenuUI.nearby=nearby
    Q.MenuUI.questDungeon,Q.MenuUI.questSelected,Q.MenuUI.questOverview=questDungeon,questSelected,questOverview
    Q.MenuUI.dungeonSnapshot=nil; Q.UI:Refresh()
    assert(ok,err)
end

Test("dungeon menu shows preparation locations full chains and correct future levels",function()
    scenario(function(k,s,st)
        s.level=17; s.classID=4; s.raceID=10
        local m=Q.MenuUI
        m:Open("dungeons","lordaeron")
        Eq(m.entry.key,"lordaeron"); Eq(m.start:IsShown(),true)
        Eq(m.details:IsShown(),false); Eq(m.questList:IsShown(),true)
        Eq(#m.checklist.rows,6); Eq(m.checklist.outside,4); Eq(m.checklist.inside,2)
        local function row(id) for _,r in ipairs(m.questRows) do if r:IsShown() and r.entry.id==id then return r end end; error("Missing quest row") end
        row(92401).scripts.OnClick(row(92401)); assert(row(92401).detail.text:find("Серебряный бор",1,true))
        row(97288).scripts.OnClick(row(97288))
        for _,expected in ipairs({"Вся цепочка","три реагента","сыворотка"}) do assert(row(97288).detail.text:find(expected,1,true),expected) end
        m.questOverviewButton.scripts.OnClick(); assert(m.questOverviewText.text:find("Вход:",1,true))
        m.start.scripts.OnClick(); Eq(st.char.journey.key,"lordaeron")
        assert(Q:CurrentTask().instruction)
        m:Open("dungeons","wc"); row(914).scripts.OnClick(row(914)); assert(row(914).detail.text:find("Забытые пруды",1,true))
        row(1491).scripts.OnClick(row(1491)); assert(row(1491).detail.text:find("Рога ящера",1,true))
        m:Open("dungeons","sfk"); row(1098).scripts.OnClick(row(1098)); assert(row(1098).detail.text:find("18",1,true)); Eq(row(1098).go:IsShown(),false)
        st.char.preferences.uiLocale="enUS"
        m:Refresh(); assert(m.questSummary.text:find("Pre-entry preparation:",1,true)); assert(row(1098).detail.text:find("18",1,true))
    end)
end)

Test("dungeon browser shows future empty dungeons and explains uncertainty without changing the route",function()
    scenario(function(k,s,st)
        local m=Q.MenuUI
        local before=Q.Util.JSON(st.char)
        m:Open("dungeons","kroldok")
        Eq(#m:Entries(),#Q.Dungeons:Keys()); Eq(m.entry.key,"kroldok")
        Eq(#m.checklist.rows,0); Eq(m.start:IsShown(),false)
        assert(m.questNext.text:find("не хватает данных",1,true) or m.questNext.text:find("QuestieDB",1,true))
        local visible=false
        for _,row in ipairs(m.rows) do if row.entry and row.entry.key=="kroldok" then visible=true end end
        Eq(visible,true)
        m.questOverviewButton.scripts.OnClick()
        assert(m.questOverviewText.text:find("не минимальный уровень входа",1,true))
        Eq(Q.Util.JSON(st.char),before)
        m.dungeonFilter.scripts.OnClick()
        assert(#m:Entries()<#Q.Dungeons:Keys())
        m.dungeonFilter.scripts.OnClick(); Eq(#m:Entries(),#Q.Dungeons:Keys())
    end)
end)

Test("simple menu has eight click-accessible tabs and launcher with legacy tools hidden",function()
    scenario(function()
        local m=Q.MenuUI
        local count=0; for _ in pairs(m.tabs) do count=count+1 end; Eq(count,8)
        for _,tab in ipairs({"route","class","dungeons","chains","professions","farming","bis","equipment"}) do
            m.tabs[tab].scripts.OnClick(); Eq(Q.UI.tab,tab); Eq(Q.UI.frame:IsShown(),true)
            Eq(Q.UI.legacy:IsShown(),false); Eq(m.header:IsShown(),true)
            Eq(Q.HandbookUI.frame:IsShown(),tab=="chains" or tab=="professions")
        end
        m.launcher.scripts.OnClick(); Eq(Q.UI.frame:IsShown(),false)
        m.launcher.scripts.OnClick(); Eq(Q.UI.frame:IsShown(),true)
        Q.UI.advanced=true; Q.UI:Refresh(); Eq(Q.UI.legacy:IsShown(),true)
        Q.UI.legacyClose.scripts.OnClick(); Eq(Q.UI.frame:IsShown(),false)
    end)
end)

Test("warlock menu shows both heart quests objectives and starts their separate final goals",function()
    scenario(function(k,s,st)
        s.classID=9; s.raceID=10; s.level=20
        for _,pair in ipairs({{1476,1474},{65593,65597}}) do
            local active,goal=pair[1],pair[2]
            k.cache[active]={id=active,classMask=256,minLevel=20,raceMask=178,locations={{mapID=1421,x=.47,y=.85}}}
            k.cache[goal]={id=goal,classMask=256,minLevel=20,raceMask=178,preAny={active}}
        end
        s.quests[1476]={title="Чистые сердца",ready=false,objectives={{text="Сердце Далина: 0/1",type="item",finished=false}}}
        s.quests[65593]={title="Сердца влюбленных",ready=false,objectives={{text="Сердце Авелины: 0/1",type="item",finished=false}}}
        Q.classJourneys=Q.Journeys.ClassCatalog(k,s,st.char.preferences)
        local m=Q.MenuUI; m:Open("route")
        assert(m.tabs.class.text:find("!",1,true))
        m:Open("class",1474)
        assert(m.details.text:find("Чистые сердца",1,true)); assert(m.details.text:find("Сердце Далина: 0/1",1,true))
        Eq(m.start:IsShown(),true); m.start.scripts.OnClick()
        Eq(st.char.journey.id,1474); Eq(Q:CurrentTask().id,1476)
        m:Open("class",65597)
        assert(m.details.text:find("Сердца влюбленных",1,true)); assert(m.details.text:find("Сердце Авелины: 0/1",1,true))
        m.start.scripts.OnClick(); Eq(st.char.journey.id,65597); Eq(Q:CurrentTask().id,65593)
        Eq(next(s.completed),nil)
        s.quests[65593]=nil; s.completed[65593]=true
        Q.journeyPlan=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences); m:Refresh()
        Eq(m.start:IsShown(),false); assert(not m.details.text:find("учителем шаманов",1,true))
        assert(m.details.text:find("После принятия задания",1,true))
        st.char.preferences.uiLocale="enUS"; m:Refresh()
        assert(m.details.text:find("class trainer",1,true))
    end)
end)

Test("missing database preserves three live class quests and explains recovery instead of telling player to accept again",function()
    scenario(function(k,s,st)
        s.classID=9; s.raceID=2; s.level=21
        s.quests={
            [1476]={title="Чистые сердца",ready=false,objectives={{text="Сердце Далина: 0/1",type="item",finished=false}}},
            [65593]={title="Сердца влюбленных",ready=false,objectives={{text="Сердце Авелины: 0/1",type="item",finished=false}}},
            [1511]={title="Зелье Кен'зиглы",ready=true,objectives={}},
        }
        Q.classJourneys=Q.Journeys.ClassCatalog(k,s,st.char.preferences)
        Eq(#Q.classJourneys,4) -- three live quests plus the Soran'ruk equipment quest
        local m=Q.MenuUI
        for _,pair in ipairs({{1474,1476},{65597,65593},{1513,1511}}) do
            m:Open("class",pair[1])
            assert(m.entry.title:find(s.quests[pair[2]].title,1,true),"row does not match journal name")
            assert(m.details.text:find("QuestieDB",1,true) and m.details.text:find("перезапусти",1,true))
            assert(not m.details.text:find("Нет данных",1,true) and not m.details.text:find("Проверь продолжение",1,true))
            Eq(m.start:IsShown(),true); Eq(m.start.text,"Отслеживать цели")
            m.start.scripts.OnClick(); Eq(st.char.journey.id,pair[1]); Eq(Q:CurrentTask().id,pair[2]); Eq(Q:CurrentTask().location,nil)
        end
        st.char.preferences.excluded[1513]=true
        Eq(Q.Journeys.ClassRoute(1513,k,s,st.char.preferences).task,nil)
        st.char.preferences.excluded[1513]=nil; s.quests[1511]=nil
        local r=Q.Journeys.ClassRoute(1513,k,s,st.char.preferences)
        Eq(r.task,nil); Eq(r.journalOnly,nil)
    end)
end)

Test("missing database does not claim an absent class quest was accepted",function()
    scenario(function(k,s,st)
        s.classID=9; s.raceID=2; s.level=21
        local route=Q.Journeys.ClassRoute(1513,k,s,st.char.preferences)
        Eq(route.task,nil); Eq(route.inJournal,nil)
        local text=Q.MenuUI:ClassText(route)
        assert(text:find("QuestieDB",1,true))
        assert(not text:find("уже взято",1,true))
        st.char.preferences.uiLocale="enUS"
        assert(not Q.MenuUI:ClassText(route):find("already accepted",1,true))
    end)
end)

Test("missing database keeps native quest navigation and matching button guidance",function()
    scenario(function(k,s,st)
        s.classID=9; s.raceID=2; s.level=21
        s.quests[1511]={title="Зелье Кен'зиглы",ready=true,objectives={},location={mapID=1413,x=.5,y=.5}}
        Q.classJourneys=Q.Journeys.ClassCatalog(k,s,st.char.preferences)
        local m=Q.MenuUI; m:Open("class",1513)
        Eq(m.start:IsShown(),true); Eq(m.start.text,"Вести по этому квесту")
        assert(m.details.text:find("точке из игры",1,true))
        assert(not m.details.text:find("«Отслеживать цели»",1,true))
        assert(not m.details.text:find("Стрелка и подробный маршрут появятся",1,true))
        m.start.scripts.OnClick()
        Eq(Q:CurrentTask().location.mapID,1413); Eq(Q:CurrentTask().id,1511)
    end)
end)

Test("missing database respects unfinished intermediate class branch pauses",function()
    scenario(function(k,s,st)
        s.classID=9; s.raceID=2; s.level=21
        s.quests[1511]={title="Зелье Кен'зиглы",ready=true,objectives={}}
        for _,preference in ipairs({"deferred","excluded"}) do
            st.char.preferences[preference][1515]={reason="manual"}
            local route=Q.Journeys.ClassRoute(1513,k,s,st.char.preferences)
            Eq(route.journalOnly,true); Eq(route.task,nil)
            assert(not Q.MenuUI:ClassText(route):find("«Отслеживать цели»",1,true))
            s.completed[1515]=true
            Eq(Q.Journeys.ClassRoute(1513,k,s,st.char.preferences).task.id,1511)
            s.quests[1515]={title="Live again",objectives={}}
            Eq(Q.Journeys.ClassRoute(1513,k,s,st.char.preferences).task,nil)
            st.char.preferences[preference][1515]=nil; s.completed[1515]=nil; s.quests[1515]=nil
        end
    end)
end)

Test("dungeon checklist mirrors three accepted quests and keeps missing pickup and two inside starts visible",function()
    scenario(function(k,s,st)
        s.level=17; s.classID=9; s.raceID=10; s.items={}
        for _,id in ipairs({92401,92421,95216}) do s.quests[id]={title="Live " .. id,objectives={}} end
        local m=Q.MenuUI
        m:Open("dungeons","lordaeron")
        Eq(#m.checklist.rows,6); Eq(m.checklist.collected,3); Eq(m.checklist.outside,4)
        Eq(m.checklist.missing,1); Eq(m.checklist.inside,2); Eq(m.checklist.inLog,3)
        local row=m.questRows[1]; Eq(row.entry.id,92422); Eq(row.entry.status,"prerequisite")
        Eq(row.detail:IsShown(),false); row.scripts.OnClick(row)
        assert(row.detail.text:find("Кристоф",1,true)); assert(row.detail.text:find("65.2, 60.2",1,true))
        Eq(row.go:IsShown(),true); Eq(row.map:IsShown(),true)
        row.go.scripts.OnClick(row.go)
        Eq(st.char.journey.focusGoal,92422); Eq(Q:CurrentTask().id,356)
        assert(Q.UI.nextStep.text:find("осталось 1 из 4",1,true)); assert(not Q.UI.nextStep.text:find("Следующий этап",1,true))
        Eq(Q.UI.currentPin.text,"Квесты данжа")
        Q.UI.frame:Hide(); Q.UI.currentPin.scripts.OnClick()
        Eq(Q.UI.frame:IsShown(),true); Eq(Q.UI.tab,"dungeons"); Eq(st.char.journey.key,"lordaeron")
        s.quests[92422]={title="Accepted Kristof",objectives={}}
        Q.journeyPlan=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences); Q.UI:Refresh()
        Eq(m.checklist.missing,0); Eq(m.checklist.collected,4); Eq(m.checklist.inside,2)
        Eq(Q:CurrentTask().dungeonEntry,true)
        Eq(s.completed[92422],nil)
        m:Open("route"); Eq(m.questList:IsShown(),false); Eq(m.details:IsShown(),true)
    end)
end)

Test("collect missing button resumes full preparation from an old subset without losing journal progress",function()
    scenario(function(k,s,st)
        s.level=17
        for _,id in ipairs({92401,92421,95216}) do s.quests[id]={title="Live " .. id,objectives={}} end
        st.char.journey={kind="dungeon",key="lordaeron",goals={92401,92421,95216}}
        Q.journeyPlan=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        Eq(Q.journeyPlan.phase,"enter")
        local m=Q.MenuUI; m:Open("dungeons","lordaeron")
        Eq(m.checklist.missing,1); Eq(m.start.text,"Собрать недостающие квесты")
        m.start.scripts.OnClick()
        Eq(st.char.journey.followCatalog,true); Eq(Q:CurrentTask().id,356)
        Eq(m.checklist.inLog,3); Eq(next(s.completed),nil)
    end)
end)

Test("deferred missing quest shows pickup reason and explicit restore without faking progress",function()
    scenario(function(k,s,st)
        s.level=17
        for _,id in ipairs({92401,92421,95216}) do s.quests[id]={title="Live " .. id,objectives={}} end
        st.char.preferences.deferred[92422]={reason="manual"}
        Q.Journeys.Start({kind="dungeon",key="lordaeron"})
        Eq(Q:CurrentTask().dungeonChecklist,true); Eq(Q.journeyPlan.phase,"prepare")
        local m=Q.MenuUI; m:Open("dungeons","lordaeron")
        for _,row in ipairs(m.questRows) do
            if row:IsShown() and row.entry.id==92422 then
                row.scripts.OnClick(row)
                assert(row.detail.text:find("отложил",1,true)); assert(row.detail.text:find("Кристоф",1,true))
                Eq(row.go:IsShown(),true); Eq(row.go.text,"Вернуть к сбору"); Eq(row.entry.canFollow,false)
                Eq(row.map:IsShown(),true)
                row.go.scripts.OnClick(row.go)
                Eq(st.char.preferences.deferred[92422],nil); Eq(Q:CurrentTask().id,356)
                break
            end
        end
        Eq(m.checklist.missing,1); Eq(next(s.completed),nil)
    end)
end)

Test("map selection and current title select visible simple menu details not hidden legacy rows",function()
    scenario(function()
        Q.MenuUI:Open("class")
        Q.UI:Select(202,"accept"); Eq(Q.UI.tab,"route"); Eq(Q.MenuUI.entry.task.id,202)
        Q.UI:Current(); Eq(Q.MenuUI.entry.task.id,201)
        Q.UI:Select(203,"accept"); Eq(Q.MenuUI.entry.task.id,203); Eq(Q.MenuUI.entry.preview,true)
        Q.snapshot=Q.Util.Copy(Q.snapshot)
        Q.snapshot.quests[203]={title="Newly accepted",ready=false,objectives={{text="Find proof",type="item",finished=false}}}
        Q.plan.actions[1]={id=203,title="Newly accepted",action="objective",location={mapID=1413,x=.7,y=.5}}
        Q.UI:Refresh(); Eq(Q.MenuUI.entry.task.action,"objective"); Eq(Q.MenuUI.entry.task.location.x,.7)
        Eq(Q.MenuUI.preview,nil)
    end)
end)

Test("leveling preview stays read-only and Follow starts the selected quest instead of the old head",function()
    scenario(function(k,s,st)
        s.quests[202]={title="Nearby objective",ready=false,objectives={{finished=false,type="item",text="Proof: 0/1"}}}
        local m=Q.MenuUI
        m:Open("route","202:accept") -- an old forecast must be resolved against the real journal
        Eq(Q:CurrentTask().id,201);Eq(st.char.journey,nil)
        Eq(m.start.text,"Вести по этому квесту")
        m.start.scripts.OnClick()
        Eq(st.char.journey.kind,"quest");Eq(st.char.journey.id,202)
        Eq(Q:CurrentTask().id,202);Eq(Q:CurrentTask().action,"objective")
        Eq(m.entry.task.id,202);Eq(m.entry.task.action,"objective")
        local following=false
        for _,row in ipairs(m.rows) do
            if row.entry and row.entry.task.id==202 and row.entry.task.action=="objective" then following=row.following:IsShown() end
        end
        Eq(following,true)
        Q.plan.actions={{id=201,title="Old distant quest",action="objective"}}
        Q.journeyPlan=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        m:Refresh();Eq(Q:CurrentTask().id,202);Eq(m.entry.task.id,202)
        m.stop.scripts.OnClick();Eq(st.char.journey,nil);Eq(Q:CurrentTask().id,201)
    end)
end)

Test("unaccepted leveling entries keep a working Continue leveling action",function()
    scenario(function(k,s,st)
        s.quests[202]={title="Selected quest",ready=false,objectives={{finished=false,type="item",text="Proof: 0/1"}}}
        assert(Q.Journeys.Start({kind="quest",id=202}))
        local m=Q.MenuUI;m:Open("route","201:accept")
        Eq(m.entry.task.id,201);Eq(m.start.text,"Продолжить прокачку")
        m.start.scripts.OnClick()
        Eq(st.char.journey,nil);Eq(Q:CurrentTask().id,201)
        Eq(st.char.preferences.pinned,false)
    end)
end)

Test("class tab readiness start and continuation keep a saved goal through acceptance and pause safely",function()
    scenario(function(k,s,st)
        local route=Q.Journeys.Quest(103,k,s,st.char.preferences); route.level=10
        Q.classJourneys={route}
        Q.MenuUI:Open("route"); assert(Q.MenuUI.tabs.class.text:find("!",1,true))
        Q.MenuUI.tabs.class.scripts.OnClick(); Eq(Q.MenuUI.entry.task.id,101)
        Q.MenuUI.start.scripts.OnClick(); Eq(st.char.journey.id,103); Eq(Q:CurrentTask().id,101)
        s.quests[101]={title="First",ready=false,objectives={{text="Heads: 0/1",type="item",finished=false}}}
        Q.journeyPlan=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        Q.UI:Current(); Eq(Q.MenuUI.selected,103); Eq(Q:CurrentTask().action,"objective")
        Eq(Q.Map:NavigationTarget().id,101)
        st.char.preferences.deferred[101]={reason="manual"}
        Q.journeyPlan=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        Q.UI:Refresh(); Eq(Q:CurrentTask(),nil); Eq(Q.MenuUI.start:IsShown(),false)
        Eq(Q.MenuUI.stop:IsShown(),true)
        assert(Q.UI.instruction.text:find("Задание отложено",1,true))
        assert(Q.UI.instruction.text:find("К квестам",1,true))
        Q.UI.currentPin.scripts.OnClick(); Eq(st.char.journey,nil); Eq(Q:CurrentTask().id,201)
        assert(st.char.preferences.deferred[101],"returning to leveling silently restored deferred work")
    end)
end)

Test("explicit dungeon subset stays frozen and keeps partial scope visible",function()
    scenario(function(k,s,st)
        Q.DungeonCatalog.test={id="test",areaID=999,instanceID=777,name={enUS="Test"},low=13,high=18}
        k.areaIndex[999]={201,202,203}; k.cache[203].otherRequirements=true
        local route=Q.Journeys.Dungeon("test",k,s,st.char.preferences)
        local text=Q.MenuUI:Text({route=route,task=route.task})
        assert(text:find("Это часть заданий",1,true))
        Eq(Q.Journeys.Start({kind="dungeon",key="test",goals={201,202}}),true)
        Eq(#st.char.journey.goals,2); Eq(st.char.journey.partial,true)
        Eq(Q.State.New(st.root,st.key).char.journey.goals[1],201)
        s.completed[201]=true; s.completed[202]=true
        local done=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences); Eq(done.done,true)
        Q.DungeonCatalog.test=nil
    end)
end)

Test("blocked catalog dungeon stays visible with explanatory checklist and no fake map target",function()
    scenario(function(k,s,st)
        Q.DungeonCatalog.testBlocked={id="testBlocked",areaID=1999,low=13,high=18,name={enUS="Blocked"}}
        k.areaIndex[1999]={203}; k.cache[203].otherRequirements=true
        local route=Q.Journeys.Dungeon("testBlocked",k,s,st.char.preferences)
        Eq(route.task.dungeonChecklist,true); Eq(route.task.location,nil)
        Eq(Q.Journeys.Start({kind="dungeon",key="testBlocked"}),true)
        Q.MenuUI:Open("dungeons","testBlocked")
        Eq(Q.MenuUI.entry.key,"testBlocked"); Eq(#Q.MenuUI.checklist.rows,1)
        Eq(Q.MenuUI.checklist.rows[1].canFollow,false)
        Q.DungeonCatalog.testBlocked=nil
    end)
end)

Test("expanded dungeon quest exposes follow button for a live prerequisite with a blocked future step",function()
    scenario(function(k,s,st)
        local m=Q.MenuUI
        k.areaIndex[1337]={203}
        k.cache[203].preAll={202}; k.cache[203].requiredItems={99001}
        s.quests[202]={title="Испытание выносливости",ready=true,objectives={}}
        s.items={[99001]=0}
        m:Open("dungeons","uldaman")
        local row
        for _,candidate in ipairs(m.questRows) do
            if candidate:IsShown() and candidate.entry.id==203 then row=candidate; break end
        end
        assert(row,"Selected dungeon quest is missing")
        row.scripts.OnClick(row)
        Eq(row.go:IsShown(),true); Eq(row.go.text,"Вести по квесту")
        Eq(row.map:IsShown(),true)
        row.go.scripts.OnClick(row.go)
        Eq(st.char.journey.key,"uldaman"); Eq(st.char.journey.focusGoal,203)
        Eq(Q:CurrentTask().id,202); Eq(Q:CurrentTask().action,"turnin")
        Eq(Q.Map:NavigationTarget().id,202)
        Eq(s.completed[202],nil); Eq(s.completed[203],nil)
        st.char.preferences.uiLocale="enUS"; m:Refresh()
        Eq(row.go.text,"Follow this quest")
    end)
end)

Test("action card uses live objective names and hides authored English and source prose",function()
    scenario(function(k,s,st)
        s.quests[201]={title="Ящеры-воры",ready=false,objectives={{text="Голова ящера: 2/12",type="item",finished=false,numFulfilled=2,numRequired=12}}}
        Q.plan.actions[1]={id=201,title="Ящеры-воры",action="objective",authored={name="Route",step=1,total=2,hint="Kill raptors and loot heads",source="Test source"},location={mapID=1413,x=.5,y=.5}}
        Q.UI:Refresh()
        assert(Q.UI.instruction.text:find("Голова ящера",1,true))
        Eq(Q.UI.explanation:IsShown(),false); Eq(Q.UI.trackerStatus:IsShown(),false)
        Eq(Q.UI.coordinateButton:IsShown(),false); Eq(Q.UI.dungeonPrepButton:IsShown(),false)
        Eq(Q.UI.advice.text,"")
    end)
end)

Test("class cards expose reward level future and completion without fake start buttons",function()
    scenario(function(k,s,st)
        s.locale="ruRU"; s.level=13; s.raceID=91
        Q.classJourneys=Q.Journeys.ClassCatalog(k,s,st.char.preferences)
        Q.MenuUI:Open("class")
        local m=Q.MenuUI
        assert(m.details.text:find("Доступно с уровня 4",1,true))
        assert(m.details.text:find("Награда:",1,true)); assert(m.details.text:find("Зачем делать:",1,true))
        Eq(m.start:IsShown(),false); Eq(m.info:IsShown(),true)
        assert(not m.tabs.class.text:find("!",1,true))
        m.rows[2].scripts.OnClick(m.rows[2]); assert(m.details.text:find("Доступно с уровня 10",1,true))
        m.rows[3].scripts.OnClick(m.rows[3]); assert(m.details.text:find("Пока рано",1,true)); Eq(m.start:IsShown(),false)
        for _,r in ipairs(m:Entries()) do assert(not r.title:find("·",1,true)) end
        s.completed[92468]=true; Q.classJourneys=Q.Journeys.ClassCatalog(k,s,st.char.preferences)
        m:Open("class",92468); assert(m.details.text:find("Уже пройдено",1,true))
        Eq(m.start:IsShown(),false)
    end)
end)

Test("sleeping bag everyday Russian text uses words instead of technical markers and raw IDs",function()
    scenario(function(k,s,st)
        s.locale="ruRU"; s.level=13
        Q.MenuUI:Open("chains")
        local text=Q.HandbookUI.details.text
        for _,bad in ipairs({"[ ]","[+]","#80001","Rekindle","Student Fodder","·"}) do
            assert(not text:find(bad,1,true),bad .. " leaked into everyday UI")
        end
        assert(text:find("Не взято",1,true)); assert(text:find("Каменные ступени",1,true))
        assert(not Q.HandbookUI.cards[1].text:find("·",1,true))
        s.locale="enUS"
        Eq(Q.Handbook.QuestName({id=79192,name="Stepping Stones",ruName="Каменные ступени"},s),"Stepping Stones")
        s.quests[79192]={title="Client title"}
        Eq(Q.Handbook.QuestName({id=79192,name="Stepping Stones"},s),"Client title")
    end)
end)
