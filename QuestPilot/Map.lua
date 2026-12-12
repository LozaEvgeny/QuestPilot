local _, Q = ...
local U, M = Q.Util, {pins={}}
Q.Map=M

-- Only client-declared child/parent rectangles may translate a point. Never
-- reuse a zone's normalized x/y on a continent or invent an instance entrance.
local function parentRectangle(child,ancestor,cache)
    local key=child .. ":" .. ancestor
    if cache[key]~=nil then return cache[key] or nil end
    local api=_G.C_Map or {}
    local current,seen=child,{}
    local left,right,top,bottom=0,1,0,1
    for _=1,12 do
        if current==ancestor then
            local rect={left,right,top,bottom}; cache[key]=rect; return rect
        end
        if seen[current] then break end
        seen[current]=true
        local info=U.Call(api.GetMapInfo,current)
        if not U.Safe(info) or type(info)~="table" or not U.ID(info.parentMapID) then break end
        local parent=info.parentMapID
        local x1,x2,y1,y2=U.Call(api.GetMapRectOnMap,current,parent)
        if not U.Number(x1) or not U.Number(x2) or not U.Number(y1) or not U.Number(y2)
            or x2<=x1 or y2<=y1 or x1< -10 or x2>10 or y1< -10 or y2>10 then break end
        left,right=x1+left*(x2-x1),x1+right*(x2-x1)
        top,bottom=y1+top*(y2-y1),y1+bottom*(y2-y1)
        current=parent
    end
    cache[key]=false
end

local function worldPosition(point)
    local api=_G.C_Map or {}
    local input=U.Call(_G.CreateVector2D,point.x,point.y)
    if not U.Safe(input) or not input then return end
    local continent,world=U.Call(api.GetWorldPosFromMapPos,point.mapID,input)
    if not U.Number(continent) or continent<0 or continent~=math.floor(continent)
        or not U.Safe(world) or not world then return end
    local wx,wy=U.Call(function() return world:GetXY() end)
    if not U.Number(wx) or not U.Number(wy) then return end
    return continent,world,wx,wy
end

local function separateFloors(a,b)
    local api=_G.C_Map or {}
    local aGroup=U.Call(api.GetMapGroupID,a)
    local bGroup=U.Call(api.GetMapGroupID,b)
    return not U.Safe(aGroup) or not U.Safe(bGroup)
        or (U.ID(aGroup) and U.ID(bGroup) and aGroup==bGroup)
end

local function worldProjection(point,mapID)
    local api=_G.C_Map or {}
    -- Do not flatten two named floors of one dungeon onto each other.
    if separateFloors(point.mapID,mapID) then return end
    local continent,world=worldPosition(point)
    if continent==nil then return end
    local actual,vector=U.Call(api.GetMapPosFromWorldPos,continent,world,mapID)
    if not U.ID(actual) or actual~=mapID or not U.Safe(vector) or not vector then return end
    local x,y=U.Call(function() return vector:GetXY() end)
    local projected={mapID=mapID,x=x,y=y}
    if U.Location(projected) then return projected end
end

local function worldDelta(a,b)
    if separateFloors(a.mapID,b.mapID) then return end
    local aWorld,_,an,aw=worldPosition(a)
    local bWorld,_,bn,bw=worldPosition(b)
    if aWorld==nil or bWorld==nil or aWorld~=bWorld then return end
    -- Client world vectors increase north (x) and west (y), in yards.
    -- Convert to the same east/south axes used by normalized map positions.
    local dx,dy=aw-bw,an-bn
    if not U.Number(dx) or not U.Number(dy) then return end
    local distance=math.sqrt(dx*dx+dy*dy)
    if U.Number(distance) then return dx,dy,distance end
end

-- Shared physical distance for neighboring zones/cities. Different world
-- instances and named floors remain incomparable; this is not a walking path.
function M.WorldDistance(a,b)
    if not U.Location(a) or not U.Location(b) then return end
    local _,_,distance=worldDelta(a,b)
    return distance
end

function M.Project(point,mapID,cache)
    if not U.Location(point) or not U.ID(mapID) then return end
    if point.mapID==mapID then return point end
    cache=cache or {}
    local x,y
    local rect=parentRectangle(point.mapID,mapID,cache)
    if rect then
        x=rect[1]+point.x*(rect[2]-rect[1]); y=rect[3]+point.y*(rect[4]-rect[3])
    else
        rect=parentRectangle(mapID,point.mapID,cache)
        -- City and surrounding zone may be siblings in the map tree. Use the
        -- client's world-space conversion, requiring the exact requested map.
        if not rect then return worldProjection(point,mapID) end
        x=(point.x-rect[1])/(rect[2]-rect[1]); y=(point.y-rect[3])/(rect[4]-rect[3])
    end
    local projected={mapID=mapID,x=x,y=y}
    if U.Location(projected) then return projected end
end

function M:Diagnostics()
    local map=_G.WorldMapFrame
    local shown=map and U.Call(map.IsShown,map)
    local mapID=map and U.Call(map.GetMapID,map)
    return {visibleMap=U.ID(mapID) and mapID or nil,mapOpen=U.Safe(shown) and shown==true,
        routeShown=self.route and self.route:IsShown() or false,routeGoal=self.routeGoal,
        routeReason=self.routeReason,routePixels=self.routePixels,routeSegments=self.routeSegments,
        routeLevel=self.route and self.route:GetFrameLevel() or nil,arrowReason=self.arrowReason,
        arrowFrameShown=Q.UI and Q.UI.arrowFrame and Q.UI.arrowFrame:IsShown() or false}
end

-- Detail tiles are child frames, not necessarily at the canvas frame level.
-- Keep our overlay above those tiles without touching Blizzard's own layers.
function M:OverlayLevel(map,canvas)
    local level=canvas:GetFrameLevel()
    -- Explored terrain is an opaque native PIN (usually around level 2000),
    -- not a detail tile. Include all native background overlays, while leaving
    -- ordinary quest/player/POI pin levels under the client's own management.
    local manager=U.Call(map.GetPinFrameLevelsManager,map)
    if U.Safe(manager) and manager then
        for _,kind in ipairs({"MAP_EXPLORATION","EVENT_OVERLAY","FOG_OF_WAR","QUEST_BLOB","SCENARIO_BLOB","MAP_HIGHLIGHT"}) do
            local value=U.Call(manager.GetValidFrameLevel,manager,"PIN_FRAME_LEVEL_" .. kind)
            if U.Number(value) and value>=0 and value<10000 then level=math.max(level,value) end
        end
    end
    U.Call(function()
        local pool=map.detailLayerPool
        if not pool or type(pool.EnumerateActive)~="function" then return end
        local count=0
        for layer in pool:EnumerateActive() do
            count=count+1; if count>32 then break end
            local value=U.Call(layer.GetFrameLevel,layer)
            if U.Number(value) and value>=0 and value<10000 then level=math.max(level,value) end
        end
    end)
    return level
end

function M:Name(id)
    local info=U.Call(_G.C_Map and C_Map.GetMapInfo,id)
    if info and type(info.name)=="string" and info.name~="" then return U.Text(info.name) end
    if id==2521 then return "Zephras Isle" end
    return "Map #" .. tostring(id)
end

local function sameDestination(a,b)
    if not a or not b or a.id~=b.id or a.action~=b.action then return false end
    local p,q=a.location,b.location
    return U.Location(p) and U.Location(q) and p.mapID==q.mapID and p.x==q.x and p.y==q.y
end

function M:Open(task)
    if not task or not U.Location(task.location) or U.Call(_G.InCombatLockdown) then return end
    if not _G.WorldMapFrame and _G.C_AddOns then U.Call(C_AddOns.LoadAddOn,"Blizzard_WorldMap") end
    local map=_G.WorldMapFrame
    if not map then return end
    local current=self:NavigationTarget()
    self.selected=not sameDestination(current,task) and task or nil
    map:Show()
    if map.SetMapID then map:SetMapID(task.location.mapID) end
    self:Refresh()
end

function M:Refresh()
    local selected=self.selected
    if selected and (selected.previewNPC or selected.previewObject) then
        selected=Q.Guide.RefreshPreviewDestination(selected,Q:CurrentTask(),Q.knowledge,Q.snapshot,Q.state.char.preferences)
        self.selected=selected
    end
    self:UpdateRoute()
    for _,pin in ipairs(self.pins) do pin:Hide() end
    local map=_G.WorldMapFrame
    if not map or not map:IsShown() or not map.ScrollContainer then return end
    local canvas=U.Call(map.GetCanvas,map) or map.ScrollContainer.Child
    local mapID=U.Call(map.GetMapID,map)
    if not canvas then return end
    local width,height=canvas:GetWidth(),canvas:GetHeight()
    local tasks={}
    local current=self:NavigationTarget()
    -- Only the live destination and an explicitly opened preview belong on the
    -- map. The rest of the plan stays in the quest UI, without numbered pins.
    if selected and not sameDestination(current,selected) then
        tasks[#tasks+1]=selected
    end
    if current then tasks[#tasks+1]=current end
    local projectionCache={}
    for i,task in ipairs(tasks) do
        local p=self.Project(task.location,mapID,projectionCache)
        if p then
            local pin=self.pins[i]
            if not pin then
                pin=CreateFrame("Button",nil,canvas)
                pin:SetFrameLevel(canvas:GetFrameLevel()+3)
                pin:SetSize(18,18)
                pin.label=pin:CreateFontString(nil,"OVERLAY","GameFontNormal")
                pin.label:SetAllPoints()
                pin.label:SetText("★")
                pin:SetScript("OnEnter",function(frame)
                    if not _G.GameTooltip then return end
                    GameTooltip:SetOwner(frame,"ANCHOR_RIGHT")
                    GameTooltip:SetText(U.Text(frame.task.title))
                    GameTooltip:AddLine(Q.L[frame.task.action],1,1,1)
                    if frame.task.forecast then GameTooltip:AddLine(Q.L.forecast,.9,.75,.4,true) end
                    GameTooltip:AddLine(Q.L[frame.task.confidence],0.9,0.75,0.4,true)
                    GameTooltip:Show()
                end)
                pin:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
                pin:SetScript("OnClick",function(frame,mouse)
                    if (frame.task.previewNPC or frame.task.previewObject) and not Q.Guide.RefreshPreviewDestination(frame.task,Q:CurrentTask(),Q.knowledge,Q.snapshot,Q.state.char.preferences) then
                        self:Refresh();return
                    end
                    -- Catalogue points are references, not quest IDs or route actions.
                    if frame.task.catalogKey then return end
                    if mouse=="LeftButton" and U.Call(_G.IsShiftKeyDown) and Q.PathBridge:API() then
                        -- These buttons are not native map pins, so canvas click handlers never see them.
                        Q.PathBridge:MapClick(frame.task); return
                    end
                    if frame.task.id then
                        if Q.MapSelection:Click(frame.task.id,mouse) then return end
                        Q.UI:Select(frame.task.id,frame.task.action)
                    end
                end)
                self.pins[i]=pin
            end
            pin.task=task; pin:SetParent(canvas); pin:ClearAllPoints()
            pin:SetFrameLevel(self:OverlayLevel(map,canvas)+3)
            pin:SetPoint("CENTER",canvas,"TOPLEFT",p.x*width,-p.y*height)
            pin:Show()
        end
    end
end

-- Pure normalized-map geometry. This is a direction, never a traversable road.
-- Leave space for player/quest icons and cap the reusable native-line pool.
function M.Dashes(a,b,width,height,scale)
    local result={}
    if not U.Location(a) or not U.Location(b) or a.mapID~=b.mapID
        or not U.Number(width) or not U.Number(height) or width<=0 or height<=0 then return result end
    scale=U.Number(scale) and math.max(.1,math.min(10,scale)) or 1
    local dx,dy=(b.x-a.x)*width,(b.y-a.y)*height
    local length=math.sqrt(dx*dx+dy*dy)
    if length<=2/scale then return result end
    -- Keep short trips visible on zoomed-out maps instead of letting icon gaps
    -- consume the entire line. The exact same-point case still has no direction.
    local start,finish=math.min(10/scale,length*.18),length-math.min(14/scale,length*.22)
    if finish<=start then return result end
    local count=math.min(80,math.max(1,math.ceil((finish-start)/(16/scale))))
    local step=(finish-start)/count
    for i=0,count-1 do
        local first=start+i*step
        local last=math.min(finish,first+step*.58)
        result[#result+1]={a.x*width+dx*first/length,-a.y*height-dy*first/length,
            a.x*width+dx*last/length,-a.y*height-dy*last/length}
    end
    return result
end

function M:HideRoute(reason)
    if self.route then self.route:Hide() end
    self.routeGoal=nil
    self.routeReason=reason or "hidden"; self.routePixels=nil; self.routeSegments=0
end

function M:NavigationTarget()
    local death=Q.game and Q.game.DeathNavigation and Q.game:DeathNavigation()
    return death or Q:CurrentTask()
end

function M:UpdateRoute()
    if Q.PathBridge:External() then self:HideRoute("shortest_path"); return end
    local map=_G.WorldMapFrame
    if not map or not map:IsShown() or not map.ScrollContainer then self:HideRoute("map_closed"); return end
    local head=self:NavigationTarget()
    if head and head.viaHearth then self:HideRoute("hearth_first"); return end
    local mapID=U.Call(map.GetMapID,map)
    local projectionCache={}
    local target=self.Project(head and head.location,mapID,projectionCache)
    local player=self.Project(Q.game and Q.game:Position(),mapID,projectionCache)
    if not target then self:HideRoute("target_not_on_map"); return end
    if not player then self:HideRoute("player_not_on_map"); return end
    local canvas=U.Call(map.GetCanvas,map) or map.ScrollContainer.Child
    if not canvas then self:HideRoute("no_canvas"); return end
    local forbidden=U.Call(canvas.IsForbidden,canvas)
    if not U.Safe(forbidden) or forbidden then self:HideRoute("restricted_canvas"); return end
    local scale=U.Call(canvas.GetEffectiveScale,canvas)
    scale=U.Number(scale) and scale>0 and math.max(.1,math.min(10,scale)) or 1
    local width,height=U.Call(canvas.GetWidth,canvas),U.Call(canvas.GetHeight,canvas)
    if not U.Number(width) or not U.Number(height) or width<=0 or height<=0 then self:HideRoute("invalid_size"); return end
    local dashes=self.Dashes(player,target,width,height,scale)
    local dx,dy=(target.x-player.x)*width,(target.y-player.y)*height
    local pixels=math.sqrt(dx*dx+dy*dy)*scale
    local overlapsPins=pixels<48
    local nearby=pixels<24
    if nearby then
        -- A real 13 yd trip can be less than one map pixel. Do not invent a
        -- longer route: outline its reference point, without claiming arrival.
        local cx,cy=target.x*width,-target.y*height
        local r=22/scale
        for i=0,7 do
            local a,b=i*math.pi/4,(i+.72)*math.pi/4
            dashes[#dashes+1]={cx+r*math.cos(a),cy+r*math.sin(a),cx+r*math.cos(b),cy+r*math.sin(b)}
        end
    end
    -- Allocate only outside combat. Existing unprotected lines can continue to update.
    local combat=U.Call(_G.InCombatLockdown)
    if combat and (not self.route or self.routeCanvas~=canvas or #(self.route.lines or {})<#dashes) then self:HideRoute("combat_allocation"); return end
    local ok=pcall(function()
        local route=self.route
        if not route then
            route=CreateFrame("Frame",nil,canvas); self.route=route; route.lines={}
            route:EnableMouse(false)
            route.label=route:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
            route.label:SetSize(180,28); route.label:SetJustifyH("CENTER")
        end
        if type(route.CreateLine)~="function" then self:HideRoute("line_api_unavailable"); return end
        if not combat then
            for i=#route.lines+1,80 do route.lines[i]=route:CreateLine(nil,"ARTWORK"); route.lines[i]:Hide() end
        end
        if self.routeCanvas~=canvas then
            route:SetParent(canvas); route:ClearAllPoints(); route:SetAllPoints(canvas)
            self.routeCanvas=canvas
        end
        -- At overview scale both icons may cover the entire trip. Draw these
        -- short connectors above our goal markers (level +3), not underneath.
        route:SetFrameLevel(self:OverlayLevel(map,canvas)+(overlapsPins and 4 or 2))
        route.label:SetShown(nearby)
        if nearby then
            route.label:ClearAllPoints()
            route.label:SetPoint("TOP",route,"TOPLEFT",target.x*width,-target.y*height-26/scale)
            local advice=Q.Guide.Advice(head,Q.knowledge)
            route.label:SetText(advice and advice.moving and Q.L.searchArea or Q.L.mapNearby)
        end
        -- A gentle pulse, not rapid full-on/full-off flashing. No extra timer per dash.
        local alpha=.55+.35*(.5+.5*math.sin(U.Now()*math.pi*1.4))
        for i,ends in ipairs(dashes) do
            local line=route.lines[i]
            if not line then line=route:CreateLine(nil,"ARTWORK"); route.lines[i]=line end
            line:SetColorTexture(1,.28,.08,alpha); line:SetThickness(3/scale)
            line:SetStartPoint("TOPLEFT",route,ends[1],ends[2])
            line:SetEndPoint("TOPLEFT",route,ends[3],ends[4]); line:Show()
        end
        for i=#dashes+1,#route.lines do route.lines[i]:Hide() end
        self.routeGoal={id=head.id,action=head.action,mapID=mapID,x=target.x,y=target.y}
        self.routeReason=nearby and "nearby_reference" or "drawn"
        self.routePixels=pixels; self.routeSegments=#dashes
        route:Show()
    end)
    if not ok then self:HideRoute("draw_failed") end
end

function M:Arrow(texture,label)
    local external=Q.PathBridge:External()
    if Q.UI and Q.UI.arrow==texture and Q.UI.arrowFrame then
        Q.UI.arrowFrame:SetShown(not external and Q.UI.tracker:IsShown())
    end
    if external then
        self.arrowReason="shortest_path"; texture:Hide(); label:SetText("")
        if Q.UI and Q.UI.arrow==texture and Q.UI.arrowStatus then Q.UI.arrowStatus:Hide() end
        return
    end
    local function unavailable(reason,message)
        self.arrowReason=reason; texture:Hide(); label:SetText(message)
        if Q.UI and Q.UI.arrow==texture and Q.UI.arrowStatus then Q.UI.arrowStatus:Show() end
    end
    if Q.UI and Q.UI.arrow==texture and Q.UI.arrowStatus then Q.UI.arrowStatus:Hide() end
    local target=self:NavigationTarget()
    if not target then unavailable("no_goal",Q.L.noArrowGoal); return end
    local corpse=target.action=="corpse"
    if corpse and target.status=="release" then unavailable("release",Q.L.releaseForCorpse); return end
    if target and target.viaHearth then unavailable("hearth",Q.L.hearth); return end
    local a=Q.game and Q.game:Position()
    local b=target and target.location
    local facing=U.Call(_G.GetPlayerFacing)
    local prefix=corpse and (Q.L.corpse .. "\n") or ""
    if not U.Location(b) then unavailable("target_unknown",corpse and Q.L.corpseUnknown or Q.L.noLocation); return end
    if not U.Location(a) then unavailable("player_unknown",prefix .. Q.L.playerLocationUnknown); return end
    local dx,dy,distance
    if a.mapID~=b.mapID then
        -- Project only using client geometry; a city and its surrounding zone can share physical space.
        local projected=self.Project(b,a.mapID)
        if projected then b=projected else
            local player=self.Project(a,b.mapID)
            if player then a=player else
                -- Adjacent zones need not overlap. Their world positions can
                -- still give a bearing without allowing off-map quest pins.
                dx,dy,distance=worldDelta(a,b)
                if dx==nil then unavailable("different_map",prefix .. self:Name(b.mapID)); return end
            end
        end
    end
    if not U.Number(facing) then unavailable("facing_unknown",prefix .. Q.L.facingUnknown); return end
    if dx==nil then
        local width,height=U.Call(_G.C_Map and C_Map.GetMapWorldSize,a.mapID)
        width=U.Number(width) and width>0 and width or 1
        height=U.Number(height) and height>0 and height or 1
        dx,dy=(b.x-a.x)*width,(b.y-a.y)*height
        distance=Q.Navigation.Distance(a,b)
    end
    local atan2=math.atan2 or _G.atan2
    if not atan2 then unavailable("angle_unavailable",Q.L.facingUnknown); return end
    self.arrowReason="pointing"
    texture:SetRotation(atan2(-dx,-dy)-facing); texture:Show()
    label:SetText(distance and distance<12 and (corpse and Q.L.nearCorpse or Q.L.nearPoint)
        or prefix .. (distance and ("~" .. math.floor(distance) .. " yd") or Q.L.approx))
end
