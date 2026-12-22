local _,Q=...
local U,C=Q.Util,{}
Q.DungeonCircuit=C
local function T(ru,en) return Q.Handbook.Text(ru,en) end

local function identity(part)
    return (part.task and part.task.id) or part.id or 0
end

local function visitRank(part)
    local action=part.task.action
    return (action=="accept" or action=="turnin") and 0 or 1
end

-- A bounded, read-only travel query. Only the coroutine planner can ask SPF
-- for fresh estimates, and every actual query yields a whole frame.
local function cost(from,to,yieldFn,budget)
    local seconds,quality=Q.Navigation.Cost(from,to,true)
    if Q.PathBridge and U.Location(from) and U.Location(to) then
        local estimate,_,queried=Q.PathBridge:TravelEstimate(from,to,yieldFn~=nil and budget.remaining>0)
        if queried then budget.remaining=budget.remaining-1;yieldFn("frame") end
        if estimate then return estimate,false end
    end
    return seconds,quality=="unknown"
end

local function metric(seconds,unknown)
    -- Unknown transport is not a fabricated fast connection.
    return (unknown and 1000000 or 0)+seconds
end

-- Group by zone/city, keep the current zone first, then improve the order of
-- the remaining stops. This is a bounded heuristic, not an optimal-tour claim.
-- No unavailable future quest action is put into the route.
function C.Order(parts,s,yieldFn,destination)
    local budget={remaining=72}
    local groups,byMap,unmapped={}, {}, {}
    local sorted={};for _,part in ipairs(parts) do sorted[#sorted+1]=part end
    table.sort(sorted,function(a,b) return identity(a)<identity(b) end)
    for _,part in ipairs(sorted) do
        local point=part.task.location
        local seconds,unknown=cost(s.position,point,yieldFn,budget)
        part.travelCost=seconds;part.travelUnknown=unknown
        if U.Location(point) then
            local group=byMap[point.mapID]
            if not group then
                group={mapID=point.mapID,parts={}}
                byMap[point.mapID]=group;groups[#groups+1]=group
            end
            group.parts[#group.parts+1]=part
            local value=metric(seconds,unknown)
            if not group.cost or value<group.cost then group.point=point;group.cost=value end
        else unmapped[#unmapped+1]=part end
    end
    local n=#groups
    local edges={}
    local function leg(a,b)
        edges[a]=edges[a] or {}
        if edges[a][b]==nil then
            local from,to
            if a==0 then from=s.position else from=groups[a].point end
            if b==n+1 then to=destination else to=groups[b].point end
            local seconds,unknown=cost(from,to,yieldFn,budget)
            edges[a][b]=metric(seconds,unknown)
        end
        return edges[a][b]
    end
    local order,used={},{}
    -- Finish local pickups/hand-ins before taking intercity transport.
    for i,g in ipairs(groups) do
        if U.Location(s.position) and g.mapID==s.position.mapID then order[1]=i;used[i]=true;break end
    end
    local locked=#order
    while #order<n do
        local best,value
        for i=1,n do if not used[i] then
            local c=leg(order[#order] or 0,i)
            if not value or c<value then best,value=i,c end
        end end
        order[#order+1]=best;used[best]=true
    end
    if n<=8 and n>2 then
        local function score(candidate)
            local total,from=0,0
            for _,i in ipairs(candidate) do total=total+leg(from,i);from=i end
            if U.Location(destination) then total=total+leg(from,n+1) end
            return total
        end
        local best=score(order)
        for _=1,2 do
            local improved=false
            for first=locked+1,n do for last=locked+1,n do
                local candidate={};for i,v in ipairs(order) do candidate[i]=v end
                table.insert(candidate,last,table.remove(candidate,first))
                local value=score(candidate)
                if value<best-.01 then order=candidate;best=value;improved=true end
            end end
            if not improved then break end
        end
    end
    local result,stops={},{}
    local origin=s.position
    for _,i in ipairs(order) do
        local group=groups[i]
        local pending={};for _,part in ipairs(group.parts) do pending[#pending+1]=part end
        local stop={mapID=group.mapID,parts={}};stops[#stops+1]=stop
        while #pending>0 do
            local best,value
            for j,part in ipairs(pending) do
                -- The first leg uses SPF; subsequent local legs use coordinate
                -- distance to avoid a quadratic number of per-frame API calls.
                local c,unknown
                if #result==0 then c,unknown=part.travelCost,part.travelUnknown
                else local quality;c,quality=Q.Navigation.Cost(origin,part.task.location,true);unknown=quality=="unknown" end
                c=metric(c,unknown)
                local old=best and pending[best]
                -- Collect and hand in the zone's available quests before starting
                -- its field objectives, even when a monster is nearer than an NPC.
                local rank,oldRank=visitRank(part),old and visitRank(old)
                if not value or rank<oldRank or rank==oldRank and (c<value-.01 or math.abs(c-value)<.01 and part.task.action=="turnin" and old.task.action~="turnin") then
                    best,value=j,c
                end
            end
            local part=table.remove(pending,best)
            result[#result+1]=part;stop.parts[#stop.parts+1]=part;origin=part.task.location
        end
    end
    for _,part in ipairs(unmapped) do result[#result+1]=part end
    return result,stops
end

-- Membership includes known prerequisite/follow-up stages, not just the final
-- quest indexed under the dungeon. Never execute or mutate provider data.
function C.Membership(k,s,p)
    if k.ready and C.memberKnowledge==k and C.memberRevision==k.revision then return C.membership end
    local membership={}
    local function add(id,key)
        if U.ID(id) then membership[id]=membership[id] or {};membership[id][key]=true end
    end
    for _,key in ipairs(Q.Dungeons:Keys()) do
        local seen={}
        local followed={}
        local function successors(id,depth)
            if not U.ID(id) or followed[id] or depth>24 then return end
            followed[id]=true;add(id,key)
            local fact=Q.Dungeons:Fact(id,k)
            -- Only explicit continuation links, never similar names, optional
            -- breadcrumbs or a guessed reverse relationship.
            if fact then successors(fact.nextQuest,depth+1) end
        end
        local function ancestors(id,depth)
            if not U.ID(id) or seen[id] or depth>24 then return end
            seen[id]=true;add(id,key)
            local fact=Q.Dungeons:Fact(id,k)
            if not fact then return end
            for _,ids in ipairs({fact.preAll or {},fact.preAny or {}}) do
                for _,pre in ipairs(ids) do if U.Number(pre) then ancestors(math.abs(pre),depth+1) end end
            end
            ancestors(fact.parent,depth+1);ancestors(fact.startsWith,depth+1)
        end
        for _,id in ipairs(Q.Dungeons:QuestIDs(key,k)) do
            ancestors(id,0);successors(id,0)
        end
        for _,desc in ipairs(Q.DungeonGuides[key] and Q.DungeonGuides[key].quests or {}) do
            for _,id in ipairs(desc.sequence) do add(id,key) end
        end
    end
    if k.ready then C.memberKnowledge=k;C.memberRevision=k.revision;C.membership=membership end
    return membership
end

local function insideNow(keys,s,task)
    if not s.inInstance then return false end
    local resolved=task and (task.classDungeon or task.startDungeon)
    if resolved then
        local d=Q.DungeonCatalog[resolved]
        return d~=nil and d.instanceID~=nil and d.instanceID==s.instanceID
    end
    for key in pairs(keys) do
        local d=Q.DungeonCatalog[key]
        if d and d.instanceID and d.instanceID==s.instanceID then return true end
    end
    return false
end

function C.Build(k,s,p,yieldFn)
    local out={kind="turnins",title=T("Сдача квестов всех данжей","All dungeon turn-ins"),rows={},actions={},blocked={},stops={},total=0}
    local membership=C.Membership(k,s,p)
    local outdoor,indoor={},{}
    local unfinished=false
    for _,id in ipairs(U.Keys(s.quests)) do
        local log=s.quests[id];local keys=membership[id]
        if keys and not log.failed and not p.excluded[id] and not p.deferred[id] and not Q.State.IsSkipped(p,id) then
            local route=Q.Journeys.JournalQuest(id,k,s,p)
            local task=route.task
            if task then Q.Dungeons:AdjustMixedObjective(task,k,s,p) end
            local atDungeon=insideNow(keys,s,task)
            local inside=task and task.indoor
            if not inside and not (task and task.fieldObjective) then
                for key in pairs(keys) do
                    if log.ready and Q.Dungeons:IsIndoor(id,"turnin",s)
                        or not log.ready and Q.Dungeons:TargetsInside(key,id,k) then inside=true end
                end
            end
            if log.ready then
                out.total=out.total+1
                local part={id=id,title=Q.Journeys.Name(id,k,s),task=task}
                out.rows[#out.rows+1]={id=id,title=part.title,action="turnin"}
                if inside then
                    if atDungeon and task then indoor[#indoor+1]=part
                    else part.reason=T("Сдаётся внутри подземелья.","Turn in inside the dungeon.");out.blocked[#out.blocked+1]=part end
                elseif task and task.action=="turnin" and U.Location(task.location) then outdoor[#outdoor+1]=part
                else part.reason=T("Нет подтверждённых координат сдачи. Проверь журнал или подсказку квеста.","No confirmed turn-in coordinates. Check the journal or quest hint.");out.blocked[#out.blocked+1]=part end
            elseif atDungeon and inside then unfinished=true end
        end
    end
    local ordered,stops=C.Order(outdoor,s,yieldFn)
    out.stops=stops
    for _,part in ipairs(indoor) do out.actions[#out.actions+1]=part.task end
    for _,part in ipairs(ordered) do out.actions[#out.actions+1]=part.task end
    out.waiting=unfinished
    if #indoor>0 then out.task=indoor[1].task
    elseif unfinished then
        out.task={action="waypoint",title=T("Сначала закончи дела внутри данжа","Finish inside the dungeon first"),journey=true,
            instruction=T("Внутри ещё есть невыполненные задания. Сдача в городах продолжится после выхода из подземелья.",
                "Unfinished dungeon quests remain. City turn-ins resume after you leave the instance.")}
    elseif #ordered>0 then out.task=ordered[1].task
    elseif out.total>0 then
        out.task={action="waypoint",title=T("Нужно уточнить место сдачи","Check the turn-in location"),journey=true,
            instruction=T("Открой «Маршрут сдачи»: там перечислены оставшиеся квесты без доступного пути.",
                "Open Turn-in route to see the remaining quests without a usable route.")}
    end
    out.done=out.total==0 and not unfinished
    return out
end

function C.Summary(route)
    local text=T("Готово к сдаче: ","Ready to turn in: ")..route.total
    if #route.blocked>0 then text=text..T(". Нужно уточнить путь: ",". Route unavailable: ")..#route.blocked end
    if route.actions[2] and not route.waiting then
        local nextTask=route.actions[2]
        text=text.."\n"..T("Далее: ","Next: ")..U.Text(nextTask.title)
    end
    return text
end

function C.Start()
    if U.Call(_G.InCombatLockdown) then return false end
    if not Q.Journeys.Start({kind="turnins"}) then return false end
    Q.PathBridge:Stop();Q.PathBridge:SetEnabled(true)
    local task=Q:CurrentTask()
    if U.Location(task and task.location) then Q.PathBridge:Navigate(task,true) end
    Q.UI:Refresh()
    return true
end
