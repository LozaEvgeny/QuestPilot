local _,Q=...
local function fixture(fn)
    local saved,globals={},{}
    for _,key in ipairs({"state","snapshot","knowledge","plan","game","journeyPlan","classJourneys","classSnapshot","pending","generation"}) do saved[key]=Q[key] end
    for _,key in ipairs({"WorldMapFrame","C_QuestLog","InCombatLockdown","IsInInstance","IsModifierKeyDown","IsShiftKeyDown","IsControlKeyDown","IsAltKeyDown","ChatEdit_GetActiveWindow","UnitIsDeadOrGhost","hooksecurefunc","QuestPOIButton_OnClick","QuestMapLogTitleButton_OnClick","POIButtonMixin","QuestieLoader","QuestieFrame1","QuestieFrame2"}) do globals[key]={_G[key]} end
    local oldOpen,oldStop,oldNavigate=Q.Map.Open,Q.PathBridge.Stop,Q.PathBridge.Navigate
    local oldHooks,oldFrames=Q.MapSelection.hooks,Q.MapSelection.frames
    local lastID,lastAt=Q.MapSelection.lastID,Q.MapSelection.lastAt
    local oldMapSelected=Q.Map.selected
    local st=Q.State.New({},"map-selection");st.char.activityMode="leveling"
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local s={level=33,classID=7,raceID=2,faction="Horde",locale="ruRU",completed={},historyKnown=true,offered={},items={},
        position={mapID=1413,x=.5,y=.5},quests={}}
    for _,id in ipairs({880001,880002}) do
        k.cache[id]={id=id,name="Map quest "..id,minLevel=1,locations={{mapID=1413,x=.3,y=.4}},turninLocations={{mapID=1458,x=.5,y=.6}}}
        s.quests[id]={id=id,title=k.cache[id].name,ready=false,objectives={{text="Collect the item",type="item",finished=false}}}
    end
    s.quests[880002].ready=true
    Q.state,Q.snapshot,Q.knowledge=st,s,k
    Q.game=Q.GameAdapter.New(st);Q.game.Snapshot=function()return Q.Util.Copy(s)end;Q.game.Enrich=function()end
    Q.plan={actions={},problems={},warnings={}};Q.journeyPlan=nil;Q.classJourneys={};Q.classSnapshot=s
    WorldMapFrame=CreateFrame("Frame",nil,UIParent);WorldMapFrame:Show()
    C_QuestLog={IsOnQuest=function(id)return s.quests[id]~=nil end}
    for _,key in ipairs({"InCombatLockdown","IsInInstance","IsModifierKeyDown","IsShiftKeyDown","IsControlKeyDown","IsAltKeyDown","UnitIsDeadOrGhost"}) do _G[key]=function()return false end end
    ChatEdit_GetActiveWindow=function()end
    local calls={}
    Q.Map.Open=function()calls.map=true end
    Q.PathBridge.Stop=function()calls.stops=(calls.stops or 0)+1;return true end
    Q.PathBridge.Navigate=function(_,task,follow)calls.path=task;calls.follow=follow;return true end
    Q.MapSelection.hooks={};Q.MapSelection.frames={};Q.MapSelection.lastID=nil;Q.MapSelection.lastAt=nil
    local ok,err=pcall(fn,k,s,st,calls)
    for _,key in ipairs({"state","snapshot","knowledge","plan","game","journeyPlan","classJourneys","classSnapshot","pending","generation"}) do Q[key]=saved[key] end
    for key,value in pairs(globals) do _G[key]=value[1] end
    Q.Map.Open,Q.PathBridge.Stop,Q.PathBridge.Navigate=oldOpen,oldStop,oldNavigate
    Q.MapSelection.hooks,Q.MapSelection.frames=oldHooks,oldFrames
    Q.MapSelection.lastID,Q.MapSelection.lastAt=lastID,lastAt;Q.Map.selected=oldMapSelected
    Q.UI:Refresh();assert(ok,err)
end

Test("map click immediately follows the selected journal quest without moving the map",function()
    fixture(function(k,s,st,calls)
        assert(Q.MapSelection:Click(880001,"LeftButton"))
        Eq(Q:CurrentTask().id,880001);Eq(Q:CurrentTask().action,"objective");Eq(st.char.activityMode,"leveling")
        Eq(calls.path.id,880001);Eq(calls.follow,true);Eq(calls.map,nil)
        assert(Q.UI.instruction.text~="")
        assert(Q.MapSelection:Click(880002,"LeftButton"));Eq(Q:CurrentTask().id,880002);Eq(Q:CurrentTask().action,"turnin")
        local stops=calls.stops;assert(Q.MapSelection:Click(880002,"LeftButton"));Eq(calls.stops,stops)
        Eq(st.char.completed[880002],nil)
    end)
end)

Test("map selection preserves dungeon class farm special journeys and in-instance leveling",function()
    fixture(function(k,s,st,calls)
        for _,mode in ipairs({"dungeons","class","farming"}) do
            st.char.activityMode=mode;st.char.journey={kind="quest",id=880002}
            local before=Q.Util.JSON(st.char)
            Eq(Q.MapSelection:Click(880001,"LeftButton"),false);Eq(Q.Util.JSON(st.char),before)
        end
        st.char.activityMode="leveling"
        for _,kind in ipairs({"dungeon","turnins","class","reward","hyjal"}) do
            st.char.journey={kind=kind,id=880002,key="sm"}
            local before=Q.Util.JSON(st.char)
            Eq(Q.MapSelection:Click(880001,"LeftButton"),false);Eq(Q.Util.JSON(st.char),before)
        end
        st.char.journey=nil;st.char.activeGuide="sleeping_bag";Eq(Q.MapSelection:Click(880001,"LeftButton"),false)
        st.char.activeGuide=nil;s.inInstance=true;Eq(Q.MapSelection:Click(880001,"LeftButton"),false)
        s.inInstance=false;IsInInstance=function()return true,"party"end;Eq(Q.MapSelection:Click(880001,"LeftButton"),false)
        Eq(calls.path,nil)
    end)
end)

Test("map clicks reject hover modifiers hidden map combat failed and stale nonjournal quests",function()
    fixture(function(k,s,st,calls)
        Eq(Q.MapSelection:Click(880001,"RightButton"),false)
        Eq(Q.MapSelection:Click(880001,nil),false)
        Eq(Q.MapSelection:Click("880001","LeftButton"),false)
        Eq(Q.MapSelection:Click(880099,"LeftButton"),false)
        WorldMapFrame:Hide();Eq(Q.MapSelection:Click(880001,"LeftButton"),false);WorldMapFrame:Show()
        for _,name in ipairs({"InCombatLockdown","IsModifierKeyDown","IsShiftKeyDown","IsControlKeyDown","IsAltKeyDown","UnitIsDeadOrGhost"}) do
            _G[name]=function()return true end;Eq(Q.MapSelection:Click(880001,"LeftButton"),false);_G[name]=function()return false end
        end
        s.quests[880001].failed=true;Eq(Q.MapSelection:Click(880001,"LeftButton"),false);s.quests[880001].failed=false
        C_QuestLog.IsOnQuest=function()return false end;Eq(Q.MapSelection:Click(880001,"LeftButton"),false)
        Eq(st.char.journey,nil);Eq(calls.path,nil)
    end)
end)

Test("native and pooled Questie click hooks read current IDs and attach only once",function()
    fixture(function(k,s,st,calls)
        local hooks={};local count=0
        hooksecurefunc=function(object,key,callback)
            count=count+1
            if type(object)=="string" then hooks[object]=key else hooks[key]=callback end
        end
        QuestPOIButton_OnClick=function()end;QuestMapLogTitleButton_OnClick=function()end;POIButtonMixin=nil
        QuestieLoader={_modules={QuestieFrame={CreateIconFrame=function()end}}}
        QuestieFrame1=CreateFrame("Button",nil,WorldMapFrame);QuestieFrame1.data={Id=880001,Type="event"}
        QuestieFrame1.HookScript=function(frame,event,fn)frame.scripts[event]=fn end
        Q.MapSelection:Attach();local attached=count;Q.MapSelection:Attach();Eq(count,attached)
        assert(hooks.QuestPOIButton_OnClick and hooks.QuestMapLogTitleButton_OnClick and hooks.CreateIconFrame)
        Eq(st.char.journey,nil) -- attachment/automatic updates are not clicks
        hooks.QuestPOIButton_OnClick({questID=880001},"LeftButton");Eq(Q:CurrentTask().id,880001)
        QuestieFrame1.data={Id=880002,Type="complete"}
        QuestieFrame1.scripts.OnClick(QuestieFrame1,"LeftButton");Eq(Q:CurrentTask().id,880002)
        QuestieFrame2=CreateFrame("Button",nil,WorldMapFrame);QuestieFrame2.data={Id=880001,Type="event"};QuestieFrame2.miniMapIcon=true
        QuestieFrame2.HookScript=QuestieFrame1.HookScript
        hooks.CreateIconFrame(2);QuestieFrame2.scripts.OnClick(QuestieFrame2,"LeftButton");Eq(Q:CurrentTask().id,880002)
        QuestieFrame2.miniMapIcon=false;QuestieFrame2.scripts.OnClick(QuestieFrame2,"LeftButton");Eq(Q:CurrentTask().id,880001)
    end)
end)

Test("map selection supports missing locations and explicitly requested collapsed journal quests",function()
    fixture(function(k,s,st,calls)
        k.cache[880001]=nil
        assert(Q.MapSelection:Click(880001,"LeftButton"));Eq(Q:CurrentTask().id,880001);Eq(Q:CurrentTask().location,nil)
        Eq(calls.path,nil);Eq(calls.map,nil)
        C_QuestLog.GetNumQuestLogEntries=function()return 0 end
        C_QuestLog.GetTitleForQuestID=function(id)return s.quests[id].title end
        local game=Q.GameAdapter.New(st)
        local snap=game:Snapshot(880002)
        Eq(snap.quests[880002].title,s.quests[880002].title)
        Eq(game:Snapshot(880099).quests[880099],nil)
    end)
end)
