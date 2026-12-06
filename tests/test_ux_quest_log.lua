local _,Q=...
local function fixture(fn)
    local saved={}
    for _,key in ipairs({"state","snapshot","knowledge","plan","game","journeyPlan","classJourneys","classSnapshot","pending","generation"}) do saved[key]=Q[key] end
    local oldMap,oldAPI,oldCombat=QuestMapFrame,C_QuestLog,InCombatLockdown
    local oldFollow,oldDetails=Q.UI.questLogFollow,Q.UI.questLogDetails
    local oldNamed=QuestPilotQuestLogFollow
    local oldOpen,oldStop,oldNavigate=Q.Map.Open,Q.PathBridge.Stop,Q.PathBridge.Navigate
    local selected=Q.Map.selected
    local st=Q.State.New({},"journal-bridge")
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local s={level=33,classID=7,raceID=2,faction="Horde",locale="ruRU",completed={},historyKnown=true,offered={},items={},
        position={mapID=1413,x=.5,y=.5},quests={}}
    for _,id in ipairs({880001,880002}) do
        k.cache[id]={id=id,name="Selected quest " .. id,faction="Horde",minLevel=1,
            locations={{mapID=1413,x=.3,y=.4}},turninLocations={{mapID=1458,x=.5,y=.6}}}
        s.quests[id]={id=id,title=k.cache[id].name,ready=false,objectives={{text="Find the item",type="item",finished=false}}}
    end
    s.quests[880002].ready=true
    Q.state,Q.knowledge,Q.snapshot=st,k,s
    Q.game=Q.GameAdapter.New(st)
    Q.game.Snapshot=function() return Q.Util.Copy(s) end
    Q.game.Enrich=function() end
    Q.plan={actions={},problems={}}; Q.journeyPlan=nil; Q.classJourneys={}; Q.classSnapshot=s
    QuestMapFrame=CreateFrame("Frame",nil,UIParent)
    QuestMapFrame.DetailsFrame=CreateFrame("Frame",nil,QuestMapFrame)
    QuestMapFrame.DetailsFrame.questID=880001
    C_QuestLog={IsOnQuest=function(id) return s.quests[id]~=nil end}
    local calls={}
    Q.Map.Open=function(_,task) calls.map=task end
    Q.PathBridge.Stop=function() calls.stops=(calls.stops or 0)+1; return true end
    Q.PathBridge.Navigate=function(_,task,follow) calls.path=task; calls.follow=follow; return true end
    Q.UI.questLogFollow=nil; Q.UI.questLogDetails=nil; Q.UI.tracker:Show()
    local ok,err=pcall(fn,k,s,st,calls)
    for _,key in ipairs({"state","snapshot","knowledge","plan","game","journeyPlan","classJourneys","classSnapshot","pending","generation"}) do Q[key]=saved[key] end
    QuestMapFrame,C_QuestLog,InCombatLockdown=oldMap,oldAPI,oldCombat
    Q.UI.questLogFollow,Q.UI.questLogDetails=oldFollow,oldDetails
    QuestPilotQuestLogFollow=oldNamed
    Q.Map.Open,Q.PathBridge.Stop,Q.PathBridge.Navigate=oldOpen,oldStop,oldNavigate
    Q.Map.selected=selected; Q.UI:Refresh()
    assert(ok,err)
end

Test("native journal button follows the currently open quest and replaces dungeon guidance",function()
    fixture(function(k,s,st,calls)
        st.char.journey={kind="dungeon",key="sm"}
        st.char.preferences.excluded[880001]=true; st.char.preferences.deferred[880001]={reason="manual"}
        st.char.preferences.deferred[880002]={reason="manual"}; st.char.preferences.compact=true
        Q.UI:AttachQuestLog()
        local button=Q.UI.questLogFollow
        Eq(button.text,"Вести в QuestPilot"); Eq(button:IsEnabled(),true)
        Eq(button.parent,QuestMapFrame.DetailsFrame)
        Eq(button.point[1],"TOPRIGHT"); Eq(button.point[3],"BOTTOMRIGHT")
        Q.UI:AttachQuestLog(); Eq(Q.UI.questLogFollow,button)
        button.scripts.OnClick()
        Eq(st.char.journey.kind,"quest"); Eq(st.char.journey.id,880001)
        Eq(Q:CurrentTask().id,880001); Eq(Q:CurrentTask().action,"objective")
        Eq(calls.map.id,880001); Eq(calls.path.id,880001); Eq(calls.follow,true)
        Eq(st.char.preferences.excluded[880001],nil); Eq(st.char.preferences.deferred[880001],nil)
        assert(st.char.preferences.deferred[880002]); Eq(st.char.preferences.compact,false)
        Eq(Q.UI.tracker:IsShown(),true); Eq(st.char.completed[880001],nil)
        -- Selection is read at click time, without waiting for the label refresh.
        QuestMapFrame.DetailsFrame.questID=880002
        button.scripts.OnClick()
        Eq(st.char.journey.id,880002); Eq(Q:CurrentTask().action,"turnin")
        Eq(calls.map.location.mapID,1458); Eq(calls.path.id,880002)
        button.scripts.OnClick(); Eq(st.char.journey.id,880002) -- idempotent, not a pin toggle
        local restored=Q.State.New(st.root,"journal-bridge")
        Eq(restored.char.journey.kind,"quest"); Eq(restored.char.journey.id,880002)
    end)
end)

Test("journal selection handles absent coordinates and updates from objectives to turnin",function()
    fixture(function(k,s,st,calls)
        k.cache[880001]=nil
        assert(Q.Journeys.FollowJournalQuest(880001))
        Eq(Q:CurrentTask().id,880001); Eq(Q:CurrentTask().location,nil)
        Eq(calls.path,nil); Eq(calls.map,nil)
        assert(Q.UI.instruction.text~=""); assert(Q.UI.destination.text:find(Q.L.noLocation,1,true))
        s.quests[880001].ready=true; s.quests[880001].location={mapID=1413,x=.4,y=.3}
        local route=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        Eq(route.task.action,"turnin"); Eq(route.task.location.x,.4)
        st.char.preferences.deferred[880001]={reason="manual"}
        route=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        Eq(route.task,nil); Eq(route.userPaused,true)
        st.char.preferences.deferred[880001]=nil
        s.quests[880001]=nil
        route=Q.Journeys.Build(st.char.journey,k,s,st.char.preferences)
        Eq(route.done,true); Eq(route.task,nil); Eq(s.completed[880001],nil)
    end)
end)

Test("journal button rejects stale selection hidden details nonjournal quests and combat",function()
    fixture(function(k,s,st,calls)
        Q.UI:AttachQuestLog(); local button=Q.UI.questLogFollow
        local details=QuestMapFrame.DetailsFrame
        details.questID=880099; Q.UI:RefreshQuestLog(); Eq(button:IsEnabled(),false)
        button.scripts.OnClick(); Eq(st.char.journey,nil)
        details.questID=880001; details:Hide()
        button.scripts.OnClick(); Eq(st.char.journey,nil)
        details:Show(); InCombatLockdown=function() return true end
        Q.UI:RefreshQuestLog(); Eq(button:IsEnabled(),false)
        button.scripts.OnClick(); Eq(st.char.journey,nil); Eq(calls.path,nil)
        InCombatLockdown=function() return false end
        Q.UI:RefreshQuestLog(); Eq(button:IsEnabled(),true)
        s.quests[880001]=nil; button.scripts.OnClick(); Eq(st.char.journey,nil)
        Eq(Q.Journeys.FollowJournalQuest("880001"),false)
    end)
end)

Test("cold snapshot finds a selected or followed journal quest under a collapsed header",function()
    fixture(function(k,s,st)
        local selected=880001
        C_QuestLog.GetNumQuestLogEntries=function() return 0 end
        C_QuestLog.GetSelectedQuest=function() return selected end
        C_QuestLog.GetTitleForQuestID=function(id) return s.quests[id].title end
        local game=Q.GameAdapter.New(st)
        Eq(game:Snapshot().quests[880001].title,s.quests[880001].title)
        selected=nil; st.char.journey={kind="quest",id=880002}
        game=Q.GameAdapter.New(st)
        Eq(game:Snapshot().quests[880002].title,s.quests[880002].title)
        s.quests[880002]=nil; Eq(game:Snapshot().quests[880002],nil)
    end)
end)
