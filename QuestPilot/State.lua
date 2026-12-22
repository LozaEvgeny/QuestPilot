local _, Q = ...
local U, State = Q.Util, {}
Q.State = State
local defaults = { mode="balanced", suggest=true, autoAccept=false, autoTurnin=false, record=true,
    excluded={}, deferred={}, skippedChains={}, targets={}, pinned=false, selectedDungeon=false, dungeonStage=1, compact=false, uiLocale="auto",
    arrowSize=96, lockFrames=false, nameplateMarks=true, syncTracker=true, preparation=true, authored=true, dungeonNotices=true, pathFollow=true, progressSound=true }

local function presentation(p)
    if not U.Number(p.arrowSize) then p.arrowSize=96 end
    p.arrowSize=math.max(48,math.min(160,math.floor(p.arrowSize)))
    for _,key in ipairs({"lockFrames","nameplateMarks","syncTracker","preparation","authored","dungeonNotices","pathFollow","progressSound"}) do
        if type(p[key])~="boolean" then p[key]=defaults[key] end
    end
end

-- Separate from temporary deferrals: skipping never changes the quest journal
-- or completion history, and restoring one chain preserves other preferences.
function State.IsSkipped(preferences,id)
    for _,ids in pairs(preferences.skippedChains or {}) do
        if type(ids)=="table" and ids[id]==true then return true end
    end
    return false
end

local function cleanSkips(p)
    local clean={}
    for root,ids in pairs(type(p.skippedChains)=="table" and p.skippedChains or {}) do
        if U.ID(root) and type(ids)=="table" then
            local copy={[root]=true};local count=0
            for id,yes in pairs(ids) do
                if U.ID(id) and yes==true and count<200 then copy[id]=true;count=count+1 end
            end
            clean[root]=copy
        end
    end
    p.skippedChains=clean
end

function State.New(root, key)
    root = type(root) == "table" and root or {}
    if root.schema and root.schema > Q.schema then return nil, "Newer SavedVariables schema" end
    root.schema = Q.schema
    root.characters = type(root.characters) == "table" and root.characters or {}
    local char = root.characters[key]
    if type(char) ~= "table" then char = {}; root.characters[key] = char end
    char.preferences = type(char.preferences) == "table" and char.preferences or {}
    for k, v in pairs(defaults) do
        if type(char.preferences[k]) ~= type(v) and not (k == "pinned" or k == "selectedDungeon") then
            char.preferences[k] = U.Copy(v)
        elseif char.preferences[k] == nil then char.preferences[k] = U.Copy(v) end
    end
    if not ({ journal=true, balanced=true, speed=true })[char.preferences.mode] then char.preferences.mode="balanced" end
    if char.preferences.pinned and not U.ID(char.preferences.pinned) then char.preferences.pinned=false end
    if not ({auto=true,ruRU=true,enUS=true})[char.preferences.uiLocale] then char.preferences.uiLocale="auto" end
    if char.preferences.selectedDungeon and not Q.DungeonCatalog[char.preferences.selectedDungeon] then char.preferences.selectedDungeon=false end
    if not U.ID(char.preferences.dungeonStage) or char.preferences.dungeonStage>100 then char.preferences.dungeonStage=1 end
    char.observations = type(char.observations) == "table" and char.observations or {}
    char.history = type(char.history) == "table" and char.history or {}
    char.completed = type(char.completed) == "table" and char.completed or {}
    presentation(char.preferences)
    cleanSkips(char.preferences)
    char.pathPaused=char.pathPaused==true
    if not Q.Waypoints.Valid(char.waypoint) then char.waypoint=nil end
    if not char.waypoint or type(char.waypointReturn)~="table" then char.waypointReturn=nil end
    if not Q.Handbook.ValidGuide(char.activeGuide) or char.waypoint then char.activeGuide=nil end
    if not Q.Journeys.Valid(char.journey) or char.waypoint or char.activeGuide then char.journey=nil end
    char.activityMode=Q.Activity:Get(char)
    char.activityRoutes=type(char.activityRoutes)=="table" and char.activityRoutes or {}
    for mode,value in pairs(char.activityRoutes) do if not Q.Activity.valid[mode] or type(value)~="table" then char.activityRoutes[mode]=nil end end
    char.dungeonNotified=type(char.dungeonNotified)=="table" and char.dungeonNotified or {}
    char.layout=type(char.layout)=="table" and char.layout or {}
    for key,point in pairs(char.layout) do
        if not ({tracker=true,arrow=true})[key] or type(point)~="table" or not U.Number(point.x) or not U.Number(point.y)
            or point.x<0 or point.x>1 or point.y<0 or point.y>1 then char.layout[key]=nil end
    end
    return setmetatable({ root=root, char=char, key=key, revision=0 }, {__index=State})
end

function State:Change(action, id, value)
    local p = self.char.preferences
    if action ~= "option" and action ~= "all" and not U.ID(id) then return false end
    local before = U.Copy(p)
    if action == "skipChain" then
        if type(value)~="table" or #value<1 or #value>200 then return false end
        local ids={[id]=true}
        for key,qid in pairs(value) do
            if not U.ID(key) or key>#value or not U.ID(qid) then return false end
            ids[qid]=true
        end
        p.skippedChains=p.skippedChains or {};p.skippedChains[id]=ids
    elseif action == "restoreChain" then
        local found=false
        for root,ids in pairs(p.skippedChains or {}) do
            if ids[id] then p.skippedChains[root]=nil;found=true end
        end
        if not found then return false end
    elseif action == "pin" then p.pinned = (p.pinned == id) and false or id; p.excluded[id]=nil
    elseif action == "defer" then
        if not ({ unavailable=true, wrongPoint=true, difficult=true, manual=true })[value] then return false end
        p.deferred[id] = {reason=value, at=U.Timestamp()}
    elseif action == "restore" then p.deferred[id]=nil
    elseif action == "target" then
        if value==false then p.targets[id]=nil
        elseif type(value)=="table" and ({Npc=true,Object=true,Item=true})[value.entity] and U.ID(value.id) then p.targets[id]={entity=value.entity,id=value.id}
        else return false end
    elseif action == "exclude" then p.excluded[id] = not p.excluded[id] or nil
    elseif action == "all" then p.excluded={}
    elseif action == "option" then
        if id == "mode" and ({journal=true,balanced=true,speed=true})[value] then p.mode=value
        elseif id=="uiLocale" and (value=="auto" or value=="ruRU" or value=="enUS") then p.uiLocale=value
        elseif ({suggest=true,autoAccept=true,autoTurnin=true,record=true,compact=true,lockFrames=true,nameplateMarks=true,syncTracker=true,preparation=true,authored=true,dungeonNotices=true,pathFollow=true,progressSound=true})[id] and type(value)=="boolean" then p[id]=value
        elseif id=="arrowSize" and U.Number(value) and value>=48 and value<=160 then p.arrowSize=math.floor(value)
        elseif id=="selectedDungeon" and (value==false or Q.DungeonCatalog[value]) then p[id]=value; p.dungeonStage=1
        elseif id=="dungeonStage" and U.ID(value) and value<=100 then p[id]=value
        else return false end
    else return false end
    local history = self.char.history
    history[#history+1]=before
    while #history>20 do table.remove(history,1) end
    self.revision=self.revision+1
    return true
end

function State:Undo()
    local p=table.remove(self.char.history)
    if not p then return false end
    self.char.preferences=p
    presentation(p)
    cleanSkips(p)
    self.revision=self.revision+1
    return true
end

function State:SavePosition(key,x,y)
    if not ({tracker=true,arrow=true})[key] or not U.Number(x) or not U.Number(y) then return false end
    self.char.layout[key]={x=math.max(0,math.min(1,x)),y=math.max(0,math.min(1,y))}
    return true
end
