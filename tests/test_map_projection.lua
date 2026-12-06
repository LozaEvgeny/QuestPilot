local _,Q=...
local M=Q.Map

local function fixture(fn)
    local oldAPI,oldVector,oldSecret=C_Map,CreateVector2D,issecretvalue
    local oldMap,oldGame,oldPlan,oldPins,oldSelected=WorldMapFrame,Q.game,Q.plan,M.pins,M.selected
    local oldRoute,oldCanvas,oldGoal=M.route,M.routeCanvas,M.routeGoal
    local parents={[30]=20,[20]=10,[10]=1}
    local rects={[30]={.2,.4,.3,.5},[20]={.1,.9,.2,.8},[10]={.4,.9,.1,.9}}
    local calls=0
    C_Map={GetMapInfo=function(id) return {mapID=id,parentMapID=parents[id]} end,
        GetMapRectOnMap=function(id,parent)
            calls=calls+1
            if parents[id]==parent and rects[id] then return unpack(rects[id]) end
        end}
    local map=CreateFrame("Frame"); local canvas=CreateFrame("Frame",nil,map); canvas:SetSize(800,600)
    map.mapID=30; map.GetMapID=function(self) return self.mapID end
    map.GetCanvas=function() return canvas end; map.ScrollContainer={Child=canvas}
    WorldMapFrame=map
    local player={mapID=30,x=.1,y=.1}
    Q.game={Position=function() return player end}
    Q.plan={actions={{id=94897,action="objective",title="Test",location={mapID=30,x=.8,y=.8}}}}
    M.route,M.routeCanvas,M.routeGoal,M.selected=nil,nil,nil,nil; M.pins={}
    local ok,err=pcall(fn,map,player,parents,rects,function() return calls end)
    M:HideRoute()
    for _,pin in ipairs(M.pins) do pin:Hide() end
    C_Map,CreateVector2D,issecretvalue=oldAPI,oldVector,oldSecret
    WorldMapFrame,Q.game,Q.plan,M.pins,M.selected=oldMap,oldGame,oldPlan,oldPins,oldSelected
    M.route,M.routeCanvas,M.routeGoal=oldRoute,oldCanvas,oldGoal
    assert(ok,err)
end

local function near(a,b) assert(math.abs(a-b)<.000001,tostring(a) .. " != " .. tostring(b)) end

Test("map points project through city zone continent world and round-trip without changing source",function()
    fixture(function(map,player,parents,rects,calls)
        local point={mapID=30,x=.5,y=.5}; local cache={}
        local zone=M.Project(point,20,cache); Eq(zone.mapID,20); near(zone.x,.3); near(zone.y,.4)
        local continent=M.Project(point,10,cache); near(continent.x,.34); near(continent.y,.44)
        local world=M.Project(point,1,cache); near(world.x,.57); near(world.y,.452)
        local back=M.Project(world,30,cache); near(back.x,.5); near(back.y,.5)
        local before=calls(); M.Project(point,1,cache); Eq(calls(),before)
        Eq(point.mapID,30); Eq(point.x,.5); Eq(point.y,.5)
        Eq(M.Project({mapID=20,x=.8,y=.8},30),nil) -- Outside the city art.
        Eq(M.Project(point,99),nil)
    end)
end)

Test("route and quest pins remain aligned when switching among city zone and overview maps",function()
    fixture(function(map,player)
        for _,id in ipairs({30,20,10,1,20,30}) do
            map.mapID=id; M:Refresh()
            local p=M.Project(Q.plan.actions[1].location,id)
            Eq(M.routeGoal.mapID,id); near(M.routeGoal.x,p.x); near(M.routeGoal.y,p.y)
            Eq(M.route:IsShown(),true); Eq(M.pins[1]:IsShown(),true)
            near(M.pins[1].point[4],p.x*800); near(M.pins[1].point[5],-p.y*600)
        end
        map.mapID=20
        -- Player in a city, quest coordinates already in the surrounding zone.
        Q.plan.actions[1].location={mapID=20,x=.6,y=.7}
        M:Refresh(); Eq(M.routeGoal.mapID,20); Eq(M.routeGoal.x,.6)
        player.mapID=20; player.x=.4; player.y=.4; M:Refresh(); Eq(M.route:IsShown(),true)
        map.mapID=99; M:Refresh(); Eq(M.routeGoal,nil); Eq(M.route:IsShown(),false); Eq(M.pins[1]:IsShown(),false)
        Eq(M:Diagnostics().visibleMap,99); Eq(M:Diagnostics().routeShown,false)
    end)
end)

Test("zoomed-out short routes retain a visible dash but identical positions never invent direction",function()
    local a={mapID=1,x=.5,y=.5}
    local b={mapID=1,x=.51,y=.5} -- 8 pixels: previously consumed by the icon gaps.
    local d=M.Dashes(a,b,800,600,1)
    Eq(#d,1); assert(d[1][3]>d[1][1]); assert(d[1][1]>400 and d[1][3]<408)
    Eq(#M.Dashes(a,a,800,600,1),0)
    b.x=.501; Eq(#M.Dashes(a,b,800,600,1),0)
end)

Test("short overview connector renders above overlapping quest pins then restores normal long-route layer",function()
    fixture(function(map,player)
        player.x=.5; player.y=.5
        local target=Q.plan.actions[1]; target.location.x=.51; target.location.y=.5
        M.selected=target -- Also cover the duplicate selected pin, not only the route pin.
        M:Refresh(); Eq(M.route:IsShown(),true)
        for _,pin in ipairs(M.pins) do assert(M.route:GetFrameLevel()>pin:GetFrameLevel()) end
        Eq(M.route.mouseEnabled,false)
        local first=M.route.lines[1]; assert(first:IsShown()); assert(first.finish[3]>first.start[3])
        target.location.x=.9; M:Refresh()
        assert(M.route:GetFrameLevel()<M.pins[1]:GetFrameLevel())
        target.location.x=.5; M:Refresh(); Eq(M.route:IsShown(),true)
        Eq(M.routeReason,"nearby_reference"); Eq(M.routePixels,0)
        Eq(M.route.label.text,Q.L.mapNearby); Eq(M.routeSegments,8)
    end)
end)

Test("projection rejects missing degenerate secret and cyclic map data with bounded reads",function()
    fixture(function(map,player,parents,rects,calls)
        local p={mapID=30,x=.5,y=.5}
        local secret={}; issecretvalue=function(v) return v==secret end
        for _,r in ipairs({{0,0,0,0},{1,.2,0,1},{0,0/0,0,1},{secret,.5,0,1},{0,1,0,math.huge}}) do
            rects[30]=r; Eq(M.Project(p,20),nil)
        end
        rects[30]={0,1,0,1}; parents[20]=30; rects[20]={0,1,0,1}
        local before=calls(); Eq(M.Project(p,99),nil); assert(calls()-before<=3)
        parents[20]=secret; Eq(M.Project(p,99),nil)
        C_Map.GetMapInfo=function() return secret end; Eq(M.Project(p,20),nil)
        C_Map.GetMapInfo=function() error("unsupported") end; Eq(M.Project(p,20),nil)
        C_Map=nil; Eq(M.Project(p,20),nil); Eq(M.Project(p,30),p)
    end)
end)

Test("sibling city world-space fallback requires correct returned map and rejects hidden values or floors",function()
    fixture(function(map,player,parents)
        local function vector(x,y) return {GetXY=function() return x,y end} end
        local p={mapID=30,x=.5,y=.5}
        CreateVector2D=vector
        C_Map.GetWorldPosFromMapPos=function(id,position) Eq(id,30); return 0,vector(100,200) end
        C_Map.GetMapPosFromWorldPos=function(continent,world,id)
            Eq(continent,0); Eq(id,40); return 40,vector(.3,.6)
        end
        local out=M.Project(p,40); Eq(out.mapID,40); Eq(out.x,.3); Eq(out.y,.6)
        C_Map.GetMapPosFromWorldPos=function() return 41,vector(.3,.6) end; Eq(M.Project(p,40),nil)
        C_Map.GetMapPosFromWorldPos=function() return 40,vector(2,.6) end; Eq(M.Project(p,40),nil)
        local secret={}; issecretvalue=function(v) return v==secret end
        C_Map.GetMapPosFromWorldPos=function() return secret,vector(.3,.6) end; Eq(M.Project(p,40),nil)
        C_Map.GetMapPosFromWorldPos=function() return 40,secret end; Eq(M.Project(p,40),nil)
        C_Map.GetMapPosFromWorldPos=function() return 40,vector(secret,.6) end; Eq(M.Project(p,40),nil)
        C_Map.GetMapPosFromWorldPos=function() return 40,vector(.3,.6) end
        C_Map.GetMapGroupID=function() return 3 end; Eq(M.Project(p,40),nil)
        C_Map.GetMapGroupID=nil
        C_Map.GetWorldPosFromMapPos=function() return 0,vector(secret,200) end; Eq(M.Project(p,40),nil)
    end)
end)

Test("corpse override projects onto overview maps and still yields to quest after resurrection",function()
    fixture(function(map,player)
        map.mapID=10
        Q.game.DeathNavigation=function() return {action="corpse",location={mapID=30,x=.7,y=.2}} end
        M:UpdateRoute(); Eq(M.routeGoal.action,"corpse"); Eq(M.routeGoal.mapID,10)
        near(M.routeGoal.x,.372); near(M.routeGoal.y,.404)
        Q.game.DeathNavigation=function() return {action="corpse"} end
        M:UpdateRoute(); Eq(M.routeGoal,nil)
        Q.game.DeathNavigation=function() return nil end
        M:UpdateRoute(); Eq(M.routeGoal.id,94897); Eq(M.routeGoal.action,"objective")
    end)
end)

Test("dungeon checklist map pin preserves quest identity action and string tooltip metadata",function()
    fixture(function(map,player)
        local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
        local s={level=17,classID=9,raceID=10,faction="Horde",quests={},completed={},historyKnown=true,position=player}
        local r=Q.Journeys.Dungeon("lordaeron",k,s,Q.State.New({},"map-checklist").char.preferences)
        local target
        for _,row in ipairs(r.checklist.rows) do if row.id==92422 then target=row.mapTask end end
        assert(target); Eq(target.id,356); Eq(target.action,"accept"); Eq(target.confidence,"published")
        map.SetMapID=function(self,id) self.mapID=id end
        M:Open(target); Eq(M.selected,target)
        local tooltip=GameTooltip.AddLine; local lines={}
        GameTooltip.AddLine=function(_,text) assert(type(text)=="string","Tooltip line must be text"); lines[#lines+1]=text end
        local ok,err=pcall(function() M.pins[1].scripts.OnEnter(M.pins[1]) end)
        GameTooltip.AddLine=tooltip
        assert(ok,err); Eq(lines[1],Q.L.accept); Eq(lines[2],Q.L.published)
    end)
end)
