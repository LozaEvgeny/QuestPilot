local _,Q=...
local function fixture(fn)
    local oldMap,oldDeath,oldDead,oldGhost,oldSecret=C_Map,C_DeathInfo,UnitIsDeadOrGhost,UnitIsGhost,issecretvalue
    local oldGame,oldPlan,oldWorld=Q.game,Q.plan,WorldMapFrame
    local oldRoute,oldCanvas,oldGoal=Q.Map.route,Q.Map.routeCanvas,Q.Map.routeGoal
    local state=Q.State.New({},"death-test")
    local g=Q.GameAdapter.New(state)
    local mode={dead=false,ghost=false,mapID=2521,x=.8,y=.5,calls=0}
    UnitIsDeadOrGhost=function() return mode.dead end; UnitIsGhost=function() return mode.ghost end
    C_Map={GetBestMapForUnit=function() return mode.mapID end,GetMapWorldSize=function() return 1000,1000 end,
        GetPlayerMapPosition=function() return {GetXY=function() return .5,.5 end} end}
    C_DeathInfo={GetCorpseMapPosition=function(id)
        mode.calls=mode.calls+1
        if not mode.corpseMap or id==mode.corpseMap then return {GetXY=function() return mode.x,mode.y end} end
    end}
    Q.game=g; Q.plan={actions={{id=93736,action="objective",location={mapID=2521,x=.2,y=.5},viaHearth={name="Inn"}}}}
    WorldMapFrame=CreateFrame("Frame"); WorldMapFrame.ScrollContainer={Child=CreateFrame("Frame")}
    WorldMapFrame.ScrollContainer.Child:SetSize(800,600)
    WorldMapFrame.GetMapID=function() return mode.mapID end
    Q.Map.route,Q.Map.routeCanvas,Q.Map.routeGoal=nil,nil,nil
    local ok,err=pcall(fn,g,state,mode)
    Q.Map:HideRoute()
    C_Map,C_DeathInfo,UnitIsDeadOrGhost,UnitIsGhost,issecretvalue=oldMap,oldDeath,oldDead,oldGhost,oldSecret
    Q.game,Q.plan,WorldMapFrame=oldGame,oldPlan,oldWorld
    Q.Map.route,Q.Map.routeCanvas,Q.Map.routeGoal=oldRoute,oldCanvas,oldGoal
    assert(ok,err)
end

Test("death navigation transitions release ghost and resurrect without changing quest plan",function()
    fixture(function(g,state,m)
        local plan=Q.plan; local quest=plan.actions[1]
        local arrow=Q.HUD:CreateArrow(UIParent); local label=CreateFrame("FontString")
        Eq(g:DeathNavigation(),nil); Eq(m.calls,0)
        m.dead=true; g:RememberDeathMap()
        Eq(g:DeathNavigation().status,"release"); Eq(m.calls,0)
        Q.Map:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(label.text,Q.L.releaseForCorpse)
        m.ghost=true
        Q.Map:Arrow(arrow,label); Eq(arrow:IsShown(),true)
        assert(math.abs(arrow.angle+math.pi/2)<.0001); Eq(label.text,Q.L.corpse .. "\n~300 yd")
        Q.Map:UpdateRoute(); Eq(Q.Map.routeGoal.action,"corpse"); Eq(Q.Map.routeGoal.x,.8)
        Eq(Q.plan,plan); Eq(Q.plan.actions[1],quest); Eq(next(state.char.completed),nil)
        m.dead=false; m.ghost=false; quest.viaHearth=nil
        Q.Map:Arrow(arrow,label); Eq(arrow:IsShown(),true); assert(math.abs(arrow.angle-math.pi/2)<.0001)
        Q.Map:UpdateRoute(); Eq(Q.Map.routeGoal.id,93736); Eq(g.deathMapID,nil)
    end)
end)

Test("missing or invalid corpse coordinates never fall back to a quest arrow or dashed route",function()
    fixture(function(g,state,m)
        m.dead=true; m.ghost=true
        local arrow=Q.HUD:CreateArrow(UIParent); local label=CreateFrame("FontString")
        Q.Map:UpdateRoute(); Eq(Q.Map.route:IsShown(),true)
        for _,point in ipairs({{0,0},{-1,.5},{2,.5},{0/0,.5}}) do
            m.x,m.y=point[1],point[2]
            Q.Map:Arrow(arrow,label); Q.Map:UpdateRoute()
            Eq(arrow:IsShown(),false); Eq(label.text,Q.L.corpseUnknown); Eq(Q.Map.routeGoal,nil)
        end
        C_DeathInfo=nil; Q.Map:Arrow(arrow,label); Eq(label.text,Q.L.corpseUnknown)
        C_DeathInfo={GetCorpseMapPosition=function() error("not available") end}
        Eq(g:DeathNavigation().location,nil)
        local secret={}; issecretvalue=function(v) return v==secret end
        C_DeathInfo.GetCorpseMapPosition=function() return secret end
        Eq(g:DeathNavigation().location,nil)
        C_DeathInfo.GetCorpseMapPosition=function() return {GetXY=function() return secret,.5 end} end
        Eq(g:DeathNavigation().location,nil)
        m.mapID=secret; g.deathMapID=2521; Eq(g:DeathNavigation().location,nil)
        m.dead=secret; Eq(g:DeathNavigation().status,"unknown")
    end)
end)

Test("corpse on another map keeps its map identity and arrival never auto resurrects",function()
    fixture(function(g,state,m)
        g:RememberDeathMap(); Eq(g.deathMapID,2521)
        m.dead=true; m.ghost=true; m.corpseMap=2521; m.mapID=1411
        local t=g:DeathNavigation(); Eq(t.location.mapID,2521); Eq(t.location.x,.8)
        local arrow=Q.HUD:CreateArrow(UIParent); local label=CreateFrame("FontString")
        Q.Map:Arrow(arrow,label); Eq(arrow:IsShown(),false); assert(label.text:find(Q.L.corpse,1,true))
        Q.Map:UpdateRoute(); Eq(Q.Map.routeGoal,nil)
        m.mapID=2521; m.x=.5
        Q.Map:Arrow(arrow,label); Eq(label.text,Q.L.nearCorpse); Eq(m.ghost,true)
        Eq(next(state.char.completed),nil)
        -- Reload as a ghost: current-map client data is sufficient without saved coordinates.
        Q.game=Q.GameAdapter.New(state); Q.plan=nil; m.x=.8
        Q.Map:Arrow(arrow,label); Eq(arrow:IsShown(),true); Eq(Q.Map:NavigationTarget().action,"corpse")
    end)
end)
