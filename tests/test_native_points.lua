local _,Q=...
local function row(id,x,y,map)
    return {questID=id,mapID=map or 2521,x=x,y=y,childDepth=0,isQuestStart=false,
        isMapIndicatorQuest=false,inProgress=true,numObjectives=1}
end
local function fixture(fn)
    local log,map,questMap,secret=C_QuestLog,WorldMapFrame,GetQuestUiMapID,issecretvalue
    local state=Q.State.New({},"native-poi"); local game=Q.GameAdapter.New(state)
    function game:Position() return {mapID=2521,x=.58,y=.76} end
    C_QuestLog={}; WorldMapFrame=nil; GetQuestUiMapID=nil
    local ok,err=pcall(fn,game,state)
    C_QuestLog,WorldMapFrame,GetQuestUiMapID,issecretvalue=log,map,questMap,secret
    assert(ok,err)
end

Test("ordinary quest POI fills missing travel waypoint without database or opening the map",function()
    fixture(function(g)
        local queried=0
        C_QuestLog.GetQuestsOnMap=function(map) queried=queried+1; Eq(map,2521); return {row(99001,.53,.42)} end
        local point=g:QuestLocation(99001,g:Position())
        Eq(point.x,.53); Eq(point.y,.42); Eq(point.mapID,2521)
        Eq(point.source,"C_QuestLog.GetQuestsOnMap"); Eq(point.confidence,"live"); Eq(queried,1)
        Eq(WorldMapFrame,nil)
    end)
end)

Test("snapshot batches eight visible quest pins once per map and updates objective to turn-in",function()
    fixture(function(g,st)
        local queried,ready=0,false
        C_QuestLog.GetNumQuestLogEntries=function() return 8 end
        C_QuestLog.GetInfo=function(i) return {questID=99000+i,title=i==1 and "Освобождение мертвеней" or "Quest " .. i} end
        C_QuestLog.IsComplete=function() return ready end
        C_QuestLog.GetQuestObjectives=function() return {{text="Goal",type="monster",finished=ready}} end
        C_QuestLog.GetQuestsOnMap=function(map)
            queried=queried+1; local points={}
            for i=1,8 do points[i]=row(99000+i,.4+i*.01,ready and .8 or .3,map) end
            return points
        end
        GetQuestUiMapID=function(id,ignore) Eq(ignore,true); return 2521 end
        local s=g:Snapshot(); Eq(queried,1)
        local k=Q.Knowledge.New(); k:Connect(nil)
        Eq(k:JournalCoverage(s,st.char.preferences).located,8)
        local plan=Q.Planner.Build(k,s,st.char.preferences)
        assert(plan.actions[1].location); Eq(plan.actions[1].action,"objective")
        ready=true; s=g:Snapshot(); Eq(queried,2)
        plan=Q.Planner.Build(k,s,st.char.preferences,plan)
        Eq(plan.actions[1].action,"turnin"); Eq(plan.actions[1].location.y,.8)
        Eq(s.quests[99001].title,"Освобождение мертвеней")
        C_QuestLog.GetQuestsOnMap=function() return {} end
        s=g:Snapshot(); Eq(s.quests[99001].location,nil) -- No old objective/turn-in cache.
    end)
end)

Test("quest map and POI map identity take priority over player map and unrelated opened map",function()
    fixture(function(g)
        local calls={}
        GetQuestUiMapID=function() return 1411 end
        C_QuestLog.GetQuestsOnMap=function(map)
            calls[#calls+1]=map
            return {row(99001,.2,.3,map)}
        end
        WorldMapFrame=CreateFrame("Frame")
        WorldMapFrame.GetMapID=function() return 1454 end
        WorldMapFrame.SetMapID=function() error("Must not change the displayed map") end
        local p=g:QuestLocation(99001,g:Position()); Eq(p.mapID,1411); Eq(#calls,1)
        p=g:QuestLocation(99001,nil); Eq(p.mapID,1411)
        C_QuestLog.GetQuestsOnMap=function(map) return {row(99001,.2,.3,9999)} end
        Eq(g:QuestLocation(99001,g:Position()),nil)
    end)
end)

Test("native POI rejects quest-start child-map invalid indicator and secret entries",function()
    fixture(function(g)
        local secret={}; issecretvalue=function(value) return value==secret end
        local rows={row(99001,.2,.3),row(99001,.4,.5),row(99001,.6,.7),row(99001,50,70),row(99001,secret,.5),row(99001,.1,.2)}
        rows[1].isQuestStart=true; rows[2].childDepth=1; rows[3].isMapIndicatorQuest=true
        rows[6].isQuestStart=secret
        C_QuestLog.GetQuestsOnMap=function() return rows end
        Eq(g:QuestLocation(99001,g:Position()),nil)
        C_QuestLog.GetQuestsOnMap=function() return secret end
        Eq(g:QuestLocation(99001,g:Position()),nil)
        C_QuestLog.GetQuestsOnMap=function() error("Unsupported") end
        Eq(g:QuestLocation(99001,g:Position()),nil)
    end)
end)

Test("fresh native waypoints remain authoritative and malformed POIs never replace them",function()
    fixture(function(g)
        C_QuestLog.GetQuestsOnMap=function() error("Should not need POI lookup") end
        C_QuestLog.GetNextWaypoint=function() return 2521,.11,.22 end
        local p=g:QuestLocation(99001,g:Position()); Eq(p.x,.11); Eq(p.source,"C_QuestLog.GetNextWaypoint")
        C_QuestLog.GetNextWaypoint=nil
        C_QuestLog.GetNextWaypointForMap=function() return .33,.44 end
        p=g:QuestLocation(99001,g:Position()); Eq(p.x,.33); Eq(p.source,"C_QuestLog.GetNextWaypointForMap")
    end)
end)

Test("native map enumeration is bounded and reuses no more than sixteen maps per snapshot",function()
    fixture(function(g)
        local calls=0
        C_QuestLog.GetQuestsOnMap=function(map)
            calls=calls+1; local rows={}
            for i=1,600 do rows[i]=row(99001,.5,.5,map) end
            rows[501]=row(99002,.5,.5,map)
            return rows
        end
        local cache={maps={},count=0}
        for map=1,30 do g:MapQuestPoints(map,cache) end
        Eq(calls,16); Eq(#cache.maps[1][99001],32); Eq(cache.maps[1][99002],nil)
        g:MapQuestPoints(1,cache); Eq(calls,16)
    end)
end)

Test("arrow and route use the same ordinary live POI and report distinct missing states",function()
    fixture(function(g,st)
        local oldGame,oldPlan=Q.game,Q.plan
        local oldRoute,oldCanvas,oldGoal=Q.Map.route,Q.Map.routeCanvas,Q.Map.routeGoal
        local ok,err=pcall(function()
            C_QuestLog.GetQuestsOnMap=function() return {row(99001,.53,.42)} end
            Q.game=g; Q.plan={actions={{id=99001,action="turnin",location=g:QuestLocation(99001,g:Position())}}}
            WorldMapFrame=CreateFrame("Frame"); WorldMapFrame.ScrollContainer={Child=CreateFrame("Frame")}
            WorldMapFrame.ScrollContainer.Child:SetSize(800,600)
            WorldMapFrame.GetMapID=function() return 2521 end
            WorldMapFrame.GetCanvas=function(self) return self.ScrollContainer.Child end
            Q.Map.route,Q.Map.routeCanvas,Q.Map.routeGoal=nil,nil,nil
            local arrow,label=CreateFrame("Texture"),CreateFrame("FontString")
            Q.Map:Arrow(arrow,label); Q.Map:UpdateRoute()
            Eq(arrow:IsShown(),true); Eq(Q.Map.routeGoal.x,.53); Eq(Q.Map.routeGoal.y,.42)
            Q.plan.actions[1].location=nil; Q.Map:Arrow(arrow,label); Q.Map:UpdateRoute()
            Eq(label:GetText(),Q.L.noLocation); Eq(Q.Map.routeGoal,nil)
            Q.plan.actions={}; Q.Map:Arrow(arrow,label); Eq(label:GetText(),Q.L.noArrowGoal)
            Q.plan.actions={{location={mapID=2521,x=.2,y=.3}}}
            g.Position=function() return nil end
            Q.Map:Arrow(arrow,label); Eq(label:GetText(),Q.L.playerLocationUnknown)
        end)
        Q.game,Q.plan=oldGame,oldPlan
        if Q.Map.route then Q.Map.route:Hide() end
        Q.Map.route,Q.Map.routeCanvas,Q.Map.routeGoal=oldRoute,oldCanvas,oldGoal
        assert(ok,err)
    end)
end)
