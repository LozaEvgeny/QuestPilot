local _,Q=...
local M=Q.Map
local function fixture(fn)
    local oldMap,oldGame,oldPlan,oldSelected=WorldMapFrame,Q.game,Q.plan,M.selected
    local oldRoute,oldCanvas,oldGoal=M.route,M.routeCanvas,M.routeGoal
    M.route,M.routeCanvas,M.routeGoal=nil,nil,nil
    local map=CreateFrame("Frame"); local canvas=CreateFrame("Frame",nil,map)
    canvas:SetSize(800,600); map.mapID=2521
    map.ScrollContainer={Child=canvas}
    map.GetCanvas=function(self) return self.ScrollContainer.Child end
    map.GetMapID=function(self) return self.mapID end
    WorldMapFrame=map
    local player={mapID=2521,x=.20,y=.30}
    Q.game={Position=function() return player end}
    Q.plan={actions={{id=94897,action="turnin",title="Current",location={mapID=2521,x=.70,y=.75}}}}
    local ok,err=pcall(fn,map,canvas,player)
    M:HideRoute()
    WorldMapFrame,Q.game,Q.plan,M.selected=oldMap,oldGame,oldPlan,oldSelected
    M.route,M.routeCanvas,M.routeGoal=oldRoute,oldCanvas,oldGoal
    assert(ok,err)
end

Test("dash geometry uses map pixels leaves icon gaps and has a bounded pool",function()
    local a,b={mapID=2521,x=.1,y=.2},{mapID=2521,x=.9,y=.8}
    local dashes=M.Dashes(a,b,800,600,1)
    assert(#dashes>1 and #dashes<=80)
    local dx,dy=(b.x-a.x)*800,-(b.y-a.y)*600
    local length=math.sqrt(dx*dx+dy*dy)
    for _,line in ipairs(dashes) do
        for _,i in ipairs({1,3}) do
            local x,y=line[i]-a.x*800,line[i+1]+a.y*600
            assert(math.abs(x*dy-y*dx)<.00001)
            local distance=math.sqrt(x*x+y*y)
            assert(distance>=10-.0001 and distance<=length-14+.0001)
        end
        assert(line[3]>line[1] and line[4]<line[2])
    end
    Eq(#M.Dashes(a,b,100000,100000,1),80)
    Eq(#M.Dashes(a,a,800,600,1),0)
    b.mapID=1; Eq(#M.Dashes(a,b,800,600,1),0)
    Eq(#M.Dashes(nil,b,800,600),0)
    Eq(#M.Dashes(a,a,0/0,600),0)
end)

Test("map trail targets live current action not a stale clicked map pin",function()
    fixture(function(map,canvas,player)
        M.selected={id=123,action="objective",location={mapID=2521,x=.1,y=.9}}
        M:UpdateRoute()
        Eq(M.routeGoal.id,94897); Eq(M.routeGoal.action,"turnin"); Eq(M.route.mouseEnabled,false)
        Eq(M.route.parent,canvas); Eq(M.route.allPoints,canvas)
        local first=M.route.lines[1]
        Eq(first.start[1],"TOPLEFT"); Eq(first.start[2],M.route)
        local oldX=first.start[3]
        player.x=.30; M:UpdateRoute(); assert(first.start[3]~=oldX)
        local count=#M.route.lines
        local time=TEST_TIME; TEST_TIME=TEST_TIME+.25
        local alpha=first.color[4]; M:UpdateRoute(); assert(first.color[4]~=alpha)
        TEST_TIME=time; Eq(M.route.lines[1],first); Eq(#M.route.lines,count)
        Q.plan.actions[1]={id=93736,action="objective",location={mapID=2521,x=.5,y=.2}}
        M:UpdateRoute(); Eq(M.routeGoal.id,93736); Eq(M.routeGoal.action,"objective")
        Eq(M.routeGoal.x,.5); Eq(M.routeGoal.y,.2)
    end)
end)

Test("map trail hides on close other zones missing positions and empty plans",function()
    fixture(function(map,canvas,player)
        M:UpdateRoute(); assert(M.route:IsShown())
        map:Hide(); M:UpdateRoute(); Eq(M.route:IsShown(),false); Eq(M.routeGoal,nil)
        map:Show(); map.mapID=1; M:UpdateRoute(); Eq(M.route:IsShown(),false)
        map.mapID=2521; M:UpdateRoute(); Eq(M.route:IsShown(),true)
        player.mapID=1; M:UpdateRoute(); Eq(M.route:IsShown(),false)
        player.mapID=2521; Q.plan.actions[1].location=nil; M:UpdateRoute(); Eq(M.route:IsShown(),false)
        Q.plan.actions={}; M:UpdateRoute(); Eq(M.routeGoal,nil)
        Q.game.Position=function() return nil end; M:UpdateRoute(); Eq(M.route:IsShown(),false)
    end)
end)

Test("map trail follows canvas zoom and resizing without retaining long line tails",function()
    fixture(function(map,canvas,player)
        M:UpdateRoute(); local oldCount=#M.route.lines; local oldEnd=M.route.lines[1].finish[3]
        canvas:SetSize(1600,1200); canvas.scale=2; M:UpdateRoute()
        assert(M.route.lines[1].finish[3]~=oldEnd); Eq(M.route.lines[1].thickness,1.5)
        assert(#M.route.lines>=oldCount and #M.route.lines<=80)
        Q.plan.actions[1].location={mapID=2521,x=player.x+.02,y=player.y}
        M:UpdateRoute()
        Eq(M.route.lines[#M.route.lines]:IsShown(),false)
        Q.plan.actions[1].location={mapID=2521,x=.7,y=.75}
        local other=CreateFrame("Frame"); other:SetSize(400,300)
        map.ScrollContainer.Child=other
        M:UpdateRoute(); Eq(M.routeCanvas,other); Eq(M.route.parent,other); Eq(M.route.allPoints,other)
    end)
end)

Test("map trail degrades safely with forbidden canvas missing Line API and combat allocation",function()
    fixture(function(map,canvas,player)
        canvas.IsForbidden=function() return true end; M:UpdateRoute(); Eq(M.route,nil)
        canvas.IsForbidden=function() return false end
        local combat=InCombatLockdown; InCombatLockdown=function() return true end
        M:UpdateRoute(); Eq(M.route,nil)
        InCombatLockdown=combat; M:UpdateRoute(); assert(M.route:IsShown())
        local count=#M.route.lines
        InCombatLockdown=function() return true end
        player.x=.02; canvas:SetSize(1600,1200)
        M:UpdateRoute(); Eq(#M.route.lines,count); Eq(M.route:IsShown(),true)
        InCombatLockdown=combat
        M.route.CreateLine=false; M:UpdateRoute(); Eq(M.route:IsShown(),false)
        M.route.CreateLine=function() error("Unavailable") end
        M.route.lines={}; M:UpdateRoute(); Eq(M.route:IsShown(),false); Eq(M.routeGoal,nil)
    end)
end)

Test("subpixel target has a search reference ring and neither arrival nor completion is invented",function()
    fixture(function(map,canvas,player)
        Q.plan.actions[1]={id=751,action="turnin",location={mapID=2521,x=player.x+.001,y=player.y}}
        M:UpdateRoute()
        assert(M.route:IsShown()); Eq(M.routeReason,"nearby_reference"); assert(M.routePixels<2)
        Eq(M.routeSegments,8); Eq(M.route.label.text,Q.L.searchArea)
        Eq(Q.plan.actions[1].action,"turnin")
        local first=M.route.lines[1]
        assert(first.start[3]~=first.finish[3]); Eq(M.route.mouseEnabled,false)
        Q.plan.actions[1].location.x=.8; M:UpdateRoute()
        Eq(M.routeReason,"drawn"); Eq(M.route.label:IsShown(),false)
        map:Hide(); M:UpdateRoute(); Eq(M:Diagnostics().routeReason,"map_closed")
    end)
end)

Test("map route and pins sit above all native detail tile layers",function()
    fixture(function(map,canvas,player)
        local tile=CreateFrame("Frame",nil,canvas); tile:SetFrameLevel(80)
        map.detailLayerPool={EnumerateActive=function()
            local seen=false; return function() if not seen then seen=true; return tile end end
        end}
        M:Refresh(); assert(M.route:GetFrameLevel()>tile:GetFrameLevel())
        for _,pin in ipairs(M.pins) do if pin:IsShown() then assert(pin:GetFrameLevel()>tile:GetFrameLevel()) end end
        tile:SetFrameLevel(150); M:Refresh(); assert(M.route:GetFrameLevel()>150)
    end)
end)

Test("exploration background pins cannot occlude route above otherwise low detail tiles",function()
    fixture(function(map,canvas,player)
        local exploration=2002
        map.GetPinFrameLevelsManager=function()
            return {GetValidFrameLevel=function(_,kind)
                if kind=="PIN_FRAME_LEVEL_MAP_EXPLORATION" then return exploration end
                if kind=="PIN_FRAME_LEVEL_MAP_HIGHLIGHT" then return exploration+8 end
                return 2000
            end}
        end
        M:Refresh(); assert(M.route:GetFrameLevel()>exploration+8)
        for _,pin in ipairs(M.pins) do if pin:IsShown() then assert(pin:GetFrameLevel()>exploration+8) end end
        exploration=2500; M:UpdateRoute(); assert(M.route:GetFrameLevel()>2508)
        map.GetPinFrameLevelsManager=function() error("unavailable") end
        M:UpdateRoute(); Eq(M.routeReason,"drawn"); assert(M.route:GetFrameLevel()<2000)
    end)
end)
