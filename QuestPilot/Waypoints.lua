local _,Q=...
local U,W=Q.Util,{}
Q.Waypoints=W

-- A waypoint is navigation intent, never quest completion or a database fact.
function W.Valid(point)
    return U.Location(point) and type(point.title)=="string" and #point.title<=240
        and (point.questID==nil or U.ID(point.questID))
        and (point.pickupConflict==nil or type(point.pickupConflict)=="boolean")
        and (point.farmID==nil or Q.Farming and Q.Farming.Get(point.farmID)~=nil)
        and (point.farmPointIndex==nil or U.ID(point.farmPointIndex) and point.farmPointIndex<=20)
end

function W.ResolveMap(value)
    if type(value)~="string" or #value>120 then return end
    value=value:match("^%s*(.-)%s*$")
    local numeric=tonumber(value:match("^#?(%d+)$"))
    local api=_G.C_Map or {}
    if numeric then
        local info=U.Call(api.GetMapInfo,numeric)
        if U.ID(numeric) and U.Safe(info) and type(info)=="table" then return numeric end
        return
    end
    -- Localized names are read from the client, not guessed or translated.
    local ids,seen={},{}
    local function add(id) if U.ID(id) and not seen[id] then seen[id]=true; ids[#ids+1]=id end end
    local position=Q.game and Q.game:Position()
    add(position and position.mapID)
    for _,id in pairs(Q.knowledge and Q.knowledge.areaMaps or {}) do add(id) end
    for _,id in ipairs({1411,1412,1413,1453,1454,1455,1456,1457,1458,2521}) do add(id) end
    local map=_G.WorldMapFrame; add(map and U.Call(map.GetMapID,map))
    local match
    for _,id in ipairs(ids) do
        local info=U.Call(api.GetMapInfo,id)
        if U.Safe(info) and type(info)=="table" and U.Safe(info.name) and type(info.name)=="string"
            and info.name:lower()==value:lower() then
            if match and match~=id then return end -- ambiguous names require a map ID
            match=id
        end
    end
    return match
end

function W.Parse(map,x,y,title)
    local mapID=W.ResolveMap(map)
    if not mapID then return nil,Q.L.wayMapError end
    local function coordinate(value)
        if type(value)~="string" or #value>16 then return end
        value=value:match("^%s*(.-)%s*$"):gsub(",",".")
        if not value:match("^%d+%.?%d*$") then return end
        local n=tonumber(value)
        if U.Number(n) and n>=0 and n<=100 then return n/100 end
    end
    local px,py=coordinate(x),coordinate(y)
    if not px or not py then return nil,Q.L.wayCoordError end
    title=type(title)=="string" and title:match("^%s*(.-)%s*$") or ""
    if #title>240 or title:find("[%z\1-\31]") then return nil,Q.L.wayTitleError end
    return {mapID=mapID,x=px,y=py,title=title~="" and title or Q.L.waypoint}
end

function W.Set(point)
    if not Q.state or not W.Valid(point) then return false end
    if point.farmID and not Q.Farming.Task(Q.Farming.Get(point.farmID),point.farmPointIndex) then return false end
    local c=Q.state.char
    if point.farmID then c.waypointReturn=nil
    elseif c.journey and Q.Activity:Get()~="leveling" then
        c.waypointReturn={journey=U.Copy(c.journey),activityMode=Q.Activity:Get()}
    elseif c.waypoint and c.waypoint.farmID then
        c.waypointReturn={waypoint=U.Copy(c.waypoint),farmReturn=U.Copy(c.farmReturn),activityMode="farming"}
    elseif not c.waypoint then c.waypointReturn=nil
    end
    Q.state.char.activeGuide=nil
    Q.state.char.journey=nil; Q.journeyPlan=nil
    if Q.Map and Q.Map.selected and Q.Map.selected.action=="waypoint" then Q.Map.selected=nil end
    Q.state.char.waypoint={mapID=point.mapID,x=point.x,y=point.y,title=point.title,questID=point.questID,pickupConflict=point.pickupConflict,farmID=point.farmID,farmPointIndex=point.farmPointIndex}
    if not point.farmID then Q.state.char.farmReturn=nil end
    if Q.UI then Q.UI:SetTrackerVisible(true); Q.UI:Refresh() end
    return true
end

function W.Clear(restore)
    if not Q.state then return end
    local c=Q.state.char;local previous=c.waypointReturn;c.waypointReturn=nil
    Q.state.char.waypoint=nil
    Q.state.char.farmReturn=nil
    Q.state.char.activeGuide=nil
    Q.state.char.journey=nil; Q.journeyPlan=nil
    if restore~=false and type(previous)=="table" then
        if Q.Journeys.Valid(previous.journey) then c.journey=U.Copy(previous.journey)
        elseif W.Valid(previous.waypoint) and previous.waypoint.farmID then c.waypoint=U.Copy(previous.waypoint);c.farmReturn=U.Copy(previous.farmReturn)
        elseif Q.Handbook.ValidGuide(previous.activeGuide) then c.activeGuide=previous.activeGuide end
        if Q.Activity.valid[previous.activityMode] then c.activityMode=previous.activityMode end
        if Q.RequestPlan then Q:RequestPlan("waypoint-return") end
    end
    if Q.Map and Q.Map.selected and Q.Map.selected.action=="waypoint" then Q.Map.selected=nil end
    if Q.UI then Q.UI:Refresh() end
end

function W.Target()
    local point=Q.state and Q.state.char.waypoint
    if not W.Valid(point) then return Q.Handbook and Q.Handbook.Target() end
    if point.farmID then
        local card=Q.Farming.Get(point.farmID)
        -- Old saved zone coordinates must never survive a correction. Keep the
        -- farm/return context visible without routing when its point was removed.
        return Q.Farming.Task(card,point.farmPointIndex) or {action="waypoint",farmID=card.id,farmPointIndex=point.farmPointIndex,title=card.title}
    end
    return {action="waypoint",title=point.title,location=point,confidence="manualPoint",questID=point.questID,pickupConflict=point.pickupConflict}
end

function W.Reconcile(snapshot)
    local point=Q.state and Q.state.char.waypoint
    if not W.Valid(point) or not point.questID then return end
    local fact=Q.knowledge and Q.knowledge:Get(point.questID)
    local done=snapshot.completed[point.questID] and not (fact and fact.repeatable)
        and not (snapshot.offered and snapshot.offered[point.questID])
    if snapshot.quests[point.questID] or done then
        W.Clear() -- Only a real acceptance/completion ends a dungeon pickup trip.
        if Q.Map and Q.Map.selected and Q.Map.selected.action=="waypoint" then Q.Map.selected=nil end
    end
end

function W.QuestEvent(event,id)
    local point=Q.state and Q.state.char.waypoint
    if W.Valid(point) and point.questID==id and (event=="QUEST_ACCEPTED" or event=="QUEST_TURNED_IN") then
        W.Clear()
    end
end

function W.Command(arguments)
    if type(arguments)~="string" or #arguments>400 then return false,Q.L.wayUsage end
    local tokens={}
    for part in arguments:gmatch("%S+") do tokens[#tokens+1]=part end
    local mapID,x,y
    if #tokens==2 then
        local position=Q.game and Q.game:Position()
        mapID=position and position.mapID; x,y=tokens[1],tokens[2]
    elseif #tokens==3 then mapID,x,y=tokens[1],tokens[2],tokens[3]
    else return false,Q.L.wayUsage end
    local point,err=W.Parse(tostring(mapID or ""),x,y)
    if not point then return false,err end
    return W.Set(point)
end
