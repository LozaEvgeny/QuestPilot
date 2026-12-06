local _,Q=...
local function fixture(fn)
    local state,game,plan,snapshot,k,map=Q.state,Q.game,Q.plan,Q.snapshot,Q.knowledge,C_Map
    Q.state=Q.State.New({},"waypoint-test"); Q.knowledge=Q.Knowledge.New(); Q.knowledge:Index()
    local pos={mapID=1454,x=.5,y=.5}
    Q.game={Position=function() return pos end}
    Q.snapshot={quests={},completed={},position=pos,level=14,classID=7,raceID=2,faction="Horde",historyKnown=true}
    Q.plan={actions={{id=94897,action="objective",title="Quest",location={mapID=1454,x=.2,y=.3}}},problems={}}
    C_Map={GetMapInfo=function(id)
        if id==1454 then return {name="Оргриммар",parentMapID=1411} end
        if id==1411 then return {name="Дуротар"} end
    end,GetMapWorldSize=function() return 1000,1000 end,
        GetMapRectOnMap=function(child,parent) if child==1454 and parent==1411 then return .1,.3,.2,.4 end end}
    local ok,err=pcall(fn,pos)
    Q.state,Q.game,Q.plan,Q.snapshot,Q.knowledge,C_Map=state,game,plan,snapshot,k,map
    Q.UI:Refresh()
    assert(ok,err)
end

Test("waypoint coordinates accept decimal comma and explicit map but reject invalid input",function()
    fixture(function()
        local point=Q.Waypoints.Parse("Оргриммар","49,5","50.2","NPC | test")
        Eq(point.mapID,1454); Eq(point.x,.495); Eq(point.y,.502)
        Eq(Q.Waypoints.Parse("#1454","0","100").y,1)
        for _,bad in ipairs({{"999","50","50"},{"1454","nan","50"},{"1454","-1","50"},
            {"1454","101","50"},{"1454","50; print(1)","50"},{"1454","1e2","50"}}) do
            Eq(Q.Waypoints.Parse(unpack(bad)),nil)
        end
        Eq(Q.Waypoints.Parse("1454","1","2",string.rep("a",241)),nil)
        Eq(Q.Waypoints.Parse("1454","1","2","bad\nname"),nil)
    end)
end)

Test("manual navigation persists and survives replans without touching quest state",function()
    fixture(function()
        local old=Q.plan
        assert(Q.Waypoints.Command("49.5 50.2")); Eq(Q.Map:NavigationTarget().action,"waypoint")
        Eq(Q.state.char.preferences.pinned,false); Eq(next(Q.state.char.completed),nil); Eq(Q.plan,old)
        Eq(Q.State.New(Q.state.root,Q.state.key).char.waypoint.x,.495)
        Eq(Q.State.New(Q.state.root,"other").char.waypoint,nil)
        Q.plan={actions={{id=93736,action="turnin"}},problems={}}
        Eq(Q.Map:NavigationTarget().location.x,.495)
        assert(Q.Waypoints.Command("#1411 20 30")); Eq(Q.Map:NavigationTarget().location.mapID,1411)
        Q.Waypoints.Reconcile(Q.snapshot); assert(Q.Waypoints.Target())
        Q.Waypoints.Clear(); Eq(Q.Map:NavigationTarget().id,93736)
        Q.state.char.waypoint={mapID=1454,x=0/0,y=.3,title="bad"}
        Eq(Q.State.New(Q.state.root,Q.state.key).char.waypoint,nil)
    end)
end)

Test("corpse overrides manual point then resurrection restores it",function()
    fixture(function()
        Q.Waypoints.Command("20 30")
        Q.game.DeathNavigation=function() return {action="corpse",status="unknown"} end
        Eq(Q.Map:NavigationTarget().action,"corpse")
        Q.game.DeathNavigation=nil; Eq(Q.Map:NavigationTarget().action,"waypoint")
    end)
end)

Test("arrow projects city zone coordinates and retains explicit status for unknown directions",function()
    fixture(function(pos)
        pos.mapID=1411; pos.x=.1; pos.y=.3
        Q.plan.actions[1].location={mapID=1454,x=.5,y=.5}
        Q.Map:Arrow(Q.UI.arrow,Q.UI.distance)
        Eq(Q.UI.arrow:IsShown(),true); Eq(Q.Map.arrowReason,"pointing")
        assert(math.abs(Q.UI.arrow.angle+math.pi/2)<.00001)
        Eq(Q.UI.arrowStatus:IsShown(),false)
        Q.plan.actions[1].location=nil; Q.Map:Arrow(Q.UI.arrow,Q.UI.distance)
        Eq(Q.UI.arrow:IsShown(),false); Eq(Q.UI.arrowStatus:IsShown(),true); Eq(Q.Map.arrowReason,"target_unknown")
        Eq(Q.state.char.completed[94897],nil)
        Q.UI:SetTrackerVisible(false); Q.HUD:Reset()
        Eq(Q.UI.arrowFrame:IsShown(),true); Eq(Q.UI.tracker:IsShown(),true)
    end)
end)

Test("coordinate dialog validates fields actual buttons and resume updates quest card",function()
    fixture(function()
        Q.TravelUI:OpenWaypoint(); local t=Q.TravelUI
        t.xInput:SetText("no"); t.yInput:SetText("40"); t.waySubmit.scripts.OnClick()
        Eq(Q.Waypoints.Target(),nil); Eq(t.wayFrame:IsShown(),true)
        t.xInput:SetText("49.5"); t.nameInput:SetText("My stop")
        t.xInput.scripts.OnEnterPressed()
        Eq(t.wayFrame:IsShown(),false); Eq(Q.UI.current.text,"My stop")
        Eq(Q.UI.currentPin.text,Q.L.wayStopShort); Eq(Q.UI.laterButton.text,Q.L.coordinates)
        Q.UI.currentPin.scripts.OnClick(); Eq(Q.Waypoints.Target(),nil)
        assert(Q.UI.current.text~="My stop")
        SlashCmdList.QUESTPILOT("go #1454 1 2"); Eq(Q.Waypoints.Target().location.x,.01)
        SlashCmdList.QUESTPILOT("stop"); Eq(Q.Waypoints.Target(),nil)
        SlashCmdList.QUESTPILOT("way"); Eq(t.wayFrame:IsShown(),true); t.wayFrame:Hide()
    end)
end)

Test("dungeon pickup ends only on actual quest acceptance never mere arrival",function()
    fixture(function(pos)
        Q.Waypoints.Set({mapID=1454,x=pos.x,y=pos.y,title="Pickup",questID=5761})
        Q.Map:Arrow(Q.UI.arrow,Q.UI.distance); Q.Waypoints.Reconcile(Q.snapshot)
        assert(Q.Waypoints.Target()); Eq(Q.UI.distance.text,Q.L.nearPoint)
        Q.snapshot.quests[5761]={title="Quest"}; Q.Waypoints.Reconcile(Q.snapshot)
        Eq(Q.Waypoints.Target(),nil); Eq(next(Q.state.char.completed),nil)
    end)
end)

Test("opening and browsing dungeon preparation never changes quest mode pin or selected dungeon",function()
    fixture(function()
        local before=Q.Util.JSON(Q.state.char.preferences)
        local t=Q.TravelUI; t.dungeonKey="rfc"; t.questID=5761; t.prerequisiteID=nil
        t:OpenDungeons(); Eq(Q.Util.JSON(Q.state.char.preferences),before)
        assert(t.pickupDetail.text:find("Slaying the Beast",1,true))
        t.pickupGo.scripts.OnClick(); Eq(Q.Waypoints.Target().questID,5761)
        Eq(Q.Util.JSON(Q.state.char.preferences),before)
        t.questID=5728; t:RefreshDungeons(); t.pickupPre.scripts.OnClick()
        Eq(t.prerequisiteID,5728); Eq(t.questRows[1].entry.id,5726)
        t.dungeonFrame:Hide(); Q.Waypoints.Clear()
    end)
end)

Test("historical repeatable completion does not cancel pickup and stopping clears only manual preview",function()
    fixture(function()
        Q.knowledge.cache[90000]={id=90000,repeatable=true}
        Q.snapshot.completed[90000]=true
        Q.Waypoints.Set({mapID=1454,x=.5,y=.5,title="Repeatable",questID=90000})
        Q.Waypoints.Reconcile(Q.snapshot); assert(Q.Waypoints.Target())
        Q.Map.selected=Q.Waypoints.Target()
        Q.Waypoints.QuestEvent("QUEST_REMOVED",90000); assert(Q.Waypoints.Target())
        Q.Waypoints.QuestEvent("QUEST_TURNED_IN",90000); Eq(Q.Waypoints.Target(),nil); Eq(Q.Map.selected,nil)
        Q.Waypoints.Command("50 50"); Q.Map.selected=Q.Waypoints.Target(); Q.Waypoints.Clear(); Eq(Q.Map.selected,nil)
        Q.Map.selected={id=123,action="accept"}; Q.Waypoints.Command("50 50"); Q.Waypoints.Clear(); Eq(Q.Map.selected.id,123)
        Q.Map.selected=nil
    end)
end)

Test("empty prerequisites retain original quest and disputed pickup can be checked",function()
    fixture(function()
        local t=Q.TravelUI; t.dungeonKey="rfc"; t.questID=5722; t.prerequisiteID=nil
        local before=Q.Util.JSON(Q.state.char.preferences)
        t:OpenDungeons(); t.pickupPre.scripts.OnClick()
        Eq(t.questID,5722); Eq(t.questRows[1].entry.id,5722)
        assert(t.pickupDetail.text:find(Q.L.dungeonNoPre,1,true))
        assert(t.pickupDetail.text:find(Q.L.dungeonPickupConflict,1,true))
        Eq(t.pickupGo.text,Q.L.dungeonCheckNPC)
        t.pickupGo.scripts.OnClick()
        local target=Q.Waypoints.Target()
        Eq(target.questID,5722); Eq(target.location.mapID,1456); Eq(target.pickupConflict,true)
        Eq(Q.state.char.completed[5722],nil); Eq(Q.snapshot.quests[5722],nil)
        Eq(Q.Util.JSON(Q.state.char.preferences),before)
        Eq(Q.State.New(Q.state.root,Q.state.key).char.waypoint.pickupConflict,true)
        Eq(Q.Guide.Step(target,Q.snapshot,Q.knowledge,Q.state.char.preferences).why,Q.L.dungeonPickupConflict)
        t.pickupBack.scripts.OnClick(); Eq(t.questID,5722); Eq(t.prerequisiteID,nil)
        t.dungeonFrame:Hide(); Q.Waypoints.Clear()
    end)
end)

Test("empty or satisfied prerequisites never unlock a blocked or unknown quest",function()
    fixture(function()
        local t=Q.TravelUI; t.dungeonKey="rfc"; t.questID=5728; t.prerequisiteID=nil
        t:OpenDungeons(); t.pickupPre.scripts.OnClick(); Eq(t.questID,5726)
        t.questRows[2].scripts.OnClick(t.questRows[2]); Eq(t.questID,5727)
        t.pickupPre.scripts.OnClick(); Eq(t.prerequisiteID,5727); Eq(t.questID,5726)
        t.pickupBack.scripts.OnClick(); Eq(t.questID,5728)
        t.pickupPre.scripts.OnClick()
        Q.snapshot.completed[5726]=true; Q.snapshot.completed[5727]=true
        t:RefreshDungeons(); Eq(t.questID,5728); Eq(t.questRows[1].entry.id,5728)
        assert(t.questRows[1].entry.canGo)
        Q.snapshot.level=8; t:RefreshDungeons(); t.pickupGo.scripts.OnClick()
        Eq(Q.Waypoints.Target(),nil); Eq(t.questRows[1].entry.canGo,false)
        t.prerequisiteID=999999; t.questID=nil; t:RefreshDungeons()
        Eq(t.questID,999999); Eq(t.questRows[1].entry.status.status,"unknown")
        t.pickupGo.scripts.OnClick(); Eq(Q.Waypoints.Target(),nil)
        assert(t.pickupDetail.text:find(Q.L.dungeonNoPoint,1,true))
        t.prerequisiteID=nil; t.dungeonFrame:Hide()
    end)
end)
