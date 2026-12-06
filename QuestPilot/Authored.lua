local _,Q=...
local U,A=Q.Util,{}
Q.Authored=A
local classes={[1]="WARRIOR",[2]="PALADIN",[3]="HUNTER",[4]="ROGUE",[5]="PRIEST",[7]="SHAMAN",[8]="MAGE",[9]="WARLOCK",[11]="DRUID"}
local races={[1]="Human",[2]="Orc",[3]="Dwarf",[4]="NightElf",[5]="Scourge",[6]="Tauren",[7]="Gnome",[8]="Troll"}
local classTokens={Warrior=true,Paladin=true,Hunter=true,Rogue=true,Priest=true,Shaman=true,Mage=true,Warlock=true,Druid=true}
local raceTokens={Human=true,Orc=true,Dwarf=true,NightElf=true,Undead=true,Scourge=true,Tauren=true,Gnome=true,Troll=true,Skyborne=true}

-- Small declarative AND / OR / NOT grammar; no Lua or other expressions.
function A.Condition(expression,s)
    if not expression or expression=="" then return true end
    local unknown=false
    for group in expression:gmatch("[^/]+") do
        local no,maybe=false,false
        for token in group:gmatch("%S+") do
            local negate=token:sub(1,1)=="!"
            if negate then token=token:sub(2) end
            local value
            if token=="skip" then value=false
            elseif token=="Alliance" or token=="Horde" then
                if s.faction then value=s.faction==token end
            elseif classTokens[token] then
                local class=s.class or classes[s.classID]
                if class then value=class:upper()==token:upper() end
            elseif raceTokens[token] then
                local race=s.race or races[s.raceID]
                if race then
                    if token=="Undead" then token="Scourge" end
                    if race=="Undead" then race="Scourge" end
                    value=race==token
                end
            end
            if value~=nil and negate then value=not value end
            if value==false then no=true elseif value==nil then maybe=true end
        end
        if not no and not maybe then return true end
        if not no then unknown=true end
    end
    if unknown then return nil end
    return false
end

local function conditions(rows,s)
    for _,expression in ipairs(rows or {}) do if A.Condition(expression,s)~=true then return false end end
    return true
end

function A.StepAllowed(row,s)
    if #(row.unsupported or {})>0 or not conditions(row.conditions,s) then return false end
    for _,guard in ipairs(row.guards or {}) do
        local applies=A.Condition(guard.condition,s)
        if applies==nil then return false end
        if applies then
            local log=s.quests[guard.id]; local done=s.completed[guard.id]
            if guard.kind=="isOnQuest" and not log or guard.kind=="isNotOnQuest" and log then return false end
            if guard.kind=="isQuestComplete" and not (log and log.ready) then return false end
            if guard.kind=="isQuestNotComplete" and log and log.ready then return false end
            if guard.kind=="isQuestTurnedIn" and done~=true then return false end
            if guard.kind=="isQuestAvailable" and (done~=false and not s.historyKnown) then return false end
            if guard.kind=="isQuestAvailable" and done then return false end
        end
    end
    return true
end

local function relevant(action,s,p)
    local id=action.questID
    if p.excluded[id] or p.deferred[id] or s.completed[id] then return false end
    if A.Condition(action.condition,s)~=true then return false end
    local log=s.quests[id]
    if action.action=="accept" then return not log end
    if not log then return false end
    if action.action=="turnin" then return log.ready==true end
    -- Objective indices here are from a Forever-authored route, not an entity DB.
    -- A missing index is unknown, never proof of completion or a guessed target.
    local objective=log.objectives and log.objectives[action.objective]
    return not log.ready and objective and objective.finished==false
end

local function packAllowed(pack,s)
    return s.interface==16001 and not s.inInstance and s.level>=pack.minLevel and s.level<=pack.maxLevel+2
        and conditions(pack.conditions,s)
end

function A.Prepare(s,p,yieldFn)
    s.authored=nil
    if p.authored==false or p.mode=="journal" or not Q.OpenRoutePacks then return end
    local best,bestScore
    for _,pack in ipairs(Q.OpenRoutePacks) do
        if packAllowed(pack,s) then
            local matches,seen,localMap=0,{},false
            for _,row in ipairs(pack.steps) do
                if A.StepAllowed(row,s) then
                    for _,point in ipairs(row.points) do
                        if s.position and point.mapID==s.position.mapID and A.Condition(point.condition,s)==true then localMap=true end
                    end
                    for _,action in ipairs(row.actions) do
                        if s.quests[action.questID] and relevant(action,s,p) and not seen[action.questID] then
                            matches=matches+1; seen[action.questID]=true
                        end
                    end
                end
                if yieldFn then yieldFn() end
            end
            -- No matching live quest => don't inject an unrelated starter route.
            if matches>0 then
                local score=matches*100+(localMap and 20 or 0)+(A.Condition(pack.defaultFor,s)==true and 1 or 0)
                if not bestScore or score>bestScore then best,bestScore=pack,score end
            end
        end
    end
    if not best then return end
    local context={pack=best,actions={},ids={},skipped=0,matched=0}
    local labels={}
    for _,row in ipairs(best.steps) do
        if type(row.label)=="string" and conditions(row.conditions,s) then
            if labels[row.label]==nil then labels[row.label]=row.index else labels[row.label]=false end
        end
    end
    local seen={}
    for _,row in ipairs(best.steps) do
        if A.StepAllowed(row,s) then
            for ai,action in ipairs(row.actions) do
                if relevant(action,s,p) then
                    local key=action.questID .. ":" .. action.action
                    -- Background work is due by the labelled step, not necessarily
                    -- immediately when its early "completewith" reminder appears.
                    local rank=row.index
                    if row.completewith then rank=row.completewith=="next" and row.index+1 or labels[row.completewith] end
                    if rank then
                        local existing=context.actions[key]
                        if not existing or rank<existing.rank then
                            context.actions[key]={row=row,action=action,rank=rank,subrank=ai,pack=best}
                        end
                    end
                    if not seen[action.questID] then
                        context.ids[#context.ids+1]=action.questID; seen[action.questID]=true
                    end
                end
            end
        elseif #row.actions>0 then context.skipped=context.skipped+1 end
        if yieldFn then yieldFn() end
    end
    -- Resume around real journal work, not the first unaccepted quest from level 1.
    -- Missing old quests do not prove completion and stay available in Problems.
    local frontier=math.huge
    for _,entry in pairs(context.actions) do
        if s.quests[entry.action.questID] then frontier=math.min(frontier,entry.rank) end
    end
    context.ids={}; seen={}
    for key,entry in pairs(context.actions) do
        local id=entry.action.questID
        if entry.action.action=="accept" and (entry.rank<frontier-2 or entry.rank>frontier+12) then
            context.actions[key]=nil
        elseif not seen[id] then context.ids[#context.ids+1]=id; seen[id]=true end
    end
    table.sort(context.ids)
    for _ in pairs(context.actions) do context.matched=context.matched+1 end
    s.authored=context
end

function A.Match(id,action,s)
    return s.authored and s.authored.actions[id .. ":" .. action]
end

function A.Locations(id,action,s)
    local entry=A.Match(id,action,s)
    if not entry then return {} end
    local row=entry.row
    -- Multi-action steps can visit different NPCs. Only a single point is safe;
    -- objective patrols remain the provider's responsibility in this first release.
    local points={}
    for _,point in ipairs(row.points) do
        local validMap=not (_G.C_Map and C_Map.GetMapInfo) or U.Call(C_Map.GetMapInfo,point.mapID)
        if validMap and A.Condition(point.condition,s)==true and U.Location(point) then points[#points+1]=point end
    end
    if #points~=1 or row.unmapped then return {} end
    if action=="objective" then
        local count=0
        for _,a in ipairs(row.actions) do if A.Condition(a.condition,s)==true and a.action=="objective" then count=count+1 end end
        if count~=1 then return {} end
    end
    local p=U.Copy(points[1]); p.condition=nil; p.confidence="published"; p.source=entry.pack.source
    return {p}
end

function A.Decorate(task,s)
    local entry=A.Match(task.id,task.action,s)
    if not entry then return end
    task.authored={name=entry.pack.name,source=entry.pack.source,rank=entry.rank,step=entry.row.index,
        total=#entry.pack.steps,partial=true,license=entry.pack.license}
    task.routeOrder=entry.rank*100 -- Actions in one NPC/camp step may be batched.
    local hints,seen={},{}
    for _,hint in ipairs(entry.row.hints) do
        if A.Condition(hint.condition,s)==true and not seen[hint.text] and #hints<3 then
            hints[#hints+1]=hint.text; seen[hint.text]=true
        end
    end
    if #hints==0 and entry.action.hint then hints[1]=entry.action.hint end
    task.authored.hint=table.concat(hints," ")
    if task.priority==0 and task.location then task.priority=1; task.reason="authored" end
end

function A.Report(s)
    local c=s.authored
    return c and {name=c.pack.name,source=c.pack.source,license=c.pack.license,matched=c.matched,
        skipped=c.skipped,partial=true} or {matched=0,partial=true}
end
