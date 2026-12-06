local _, Q = ...
local U, P, N = Q.Util, {}, Q.Navigation
Q.Planner=P

local function remaining(log)
    local count=0
    for _,objective in ipairs(log and log.objectives or {}) do
        if not objective.finished then count=count+math.max(1,(objective.numRequired or 1)-(objective.numFulfilled or 0)) end
    end
    return math.max(1,count)
end

local function nearPlayer(locations,position)
    for _,location in ipairs(locations or {}) do
        local distance=N.Distance(position,location)
        if U.Number(distance) and distance<=80 then return true end
    end
    return false
end

function P.NearbyChanged(plan,position)
    for _,entry in ipairs(plan and plan.proximity or {}) do
        if entry.near~=nearPlayer(entry.locations,position) then return true end
    end
    return false
end

-- Optimize the whole known outing, not XP credited at every intermediate click.
-- Forecast nodes are not completion flags: every rebuild starts with the real log.
function P.OrderTrip(tasks,snapshot,previous,yieldFn)
    local nodes,firsts={},{}
    for _,task in ipairs(tasks) do
        local prior
        for _,node in ipairs(task.itinerary or {task}) do
            nodes[#nodes+1]=node; node.node=#nodes; node.requires=prior; prior=node.node
            if not node.forecast then firsts[#firsts+1]=node.node end
        end
    end
    local n=#nodes
    if n==0 then return {},{} end
    local matrix,qualities,hearthCosts={},{},{}
    local hearth=snapshot.hearth
    if hearth and hearth.ready and U.Location(hearth.position) and U.Number(hearth.seconds) and hearth.seconds>=0 then
        for j,node in ipairs(nodes) do
            if U.Location(node.location) and node.location.mapID==hearth.position.mapID then
                hearthCosts[j]=hearth.seconds+N.Cost(hearth.position,node.location)
            end
        end
    end
    for i=0,n do
        matrix[i]={}; qualities[i]={}
        local origin=snapshot.position
        if i>0 then origin=nodes[i].location end
        for j=1,n do matrix[i][j],qualities[i][j]=N.Cost(origin,nodes[j].location) end
        if yieldFn then yieldFn() end
    end
    local maxPriority=-math.huge
    for _,i in ipairs(firsts) do maxPriority=math.max(maxPriority,nodes[i].priority) end
    local nearbyFirst=false
    for _,i in ipairs(firsts) do
        if nodes[i].priority==maxPriority and nodes[i].nearPlayer then nearbyFirst=true; break end
    end
    local function valid(order)
        if nodes[order[1]].priority<maxPriority then return false end
        if nearbyFirst and not nodes[order[1]].nearPlayer then return false end
        local seen={}; local routeRank=0
        for _,i in ipairs(order) do
            if nodes[i].requires and not seen[nodes[i].requires] then return false end
            if nodes[i].priority==1 and nodes[i].routeOrder then
                if nodes[i].routeOrder<routeRank then return false end
                routeRank=nodes[i].routeOrder
            end
            seen[i]=true
        end
        return true
    end
    local function score(order)
        local elapsed,latency,from,turnins=0,0,0,0
        for _,i in ipairs(order) do if nodes[i].action=="turnin" then turnins=turnins+1 end end
        local saving,savedSeconds,hearthAt=0,0,nil
        for at,i in ipairs(order) do
            if hearthCosts[i] and qualities[from][i]~="unknown" then
                local seconds=matrix[from][i]-hearthCosts[i]
                local gain=seconds*(1+.03*turnins)
                if seconds>20 and gain>saving then saving,savedSeconds,hearthAt=gain,seconds,at end
            end
            elapsed=elapsed+matrix[from][i]+nodes[i].work
            -- Small preference for receiving XP sooner; travel dominates batching.
            if nodes[i].action=="turnin" then latency=latency+elapsed; turnins=turnins-1 end
            from=i
        end
        return elapsed+latency*.03-saving,elapsed-savedSeconds,hearthAt
    end
    local order,seen,from={},{},0
    for step=1,n do
        local best,cost
        local nextRank=math.huge
        for i,node in ipairs(nodes) do
            if not seen[i] and node.priority==1 and node.routeOrder then nextRank=math.min(nextRank,node.routeOrder) end
        end
        for i,node in ipairs(nodes) do
            if not seen[i] and (not node.requires or seen[node.requires])
                and (step>1 or node.priority==maxPriority and (not nearbyFirst or node.nearPlayer))
                and (node.priority~=1 or not node.routeOrder or node.routeOrder==nextRank) then
                local c=matrix[from][i]
                if not cost or c<cost then best,cost=i,c end
            end
        end
        order[#order+1]=best; seen[best]=true; from=best
    end
    local baseline=score(order)
    local bestScore=baseline
    -- Bounded precedence-preserving insertion search; costs are cached and work yields.
    for pass=1,3 do
        local improved=false
        for index=1,n do
            local selected,bestOrder=order[index],nil
            local reduced={}
            for i,node in ipairs(order) do if i~=index then reduced[#reduced+1]=node end end
            for destination=1,n do
                local candidate={}
                for i=1,n do candidate[i]=i==destination and selected or reduced[i<destination and i or i-1] end
                if valid(candidate) then
                    local cost=score(candidate)
                    if cost<bestScore-.01 then bestOrder,bestScore=candidate,cost end
                end
                if yieldFn then yieldFn() end
            end
            if bestOrder then order=bestOrder; improved=true end
        end
        if not improved then break end
    end
    local old=previous and previous.actions and previous.actions[1]
    if old and nodes[order[1]].key~=old.key then
        for at,index in ipairs(order) do
            if nodes[index].key==old.key and not nodes[index].forecast then
                local stable={index}
                for i,node in ipairs(order) do if i~=at then stable[#stable+1]=node end end
                if valid(stable) and score(stable)<=bestScore+math.max(2,bestScore*.02) then order=stable end
                break
            end
        end
    end
    local value,seconds,hearthAt=score(order)
    local out={}
    for at,index in ipairs(order) do
        local node=nodes[index]
        node.viaHearth=at==hearthAt and hearth or nil
        node.itinerary=nil
        out[#out+1]=node
    end
    return out,{estimatedSeconds=seconds,baselineScore=baseline,score=value,forecast=true,hearthAt=hearthAt}
end

function P.Build(knowledge,snapshot,preferences,previous,yieldFn,candidates)
    local plan={actions={},problems={},statuses={},warnings={},proximity={},revision=snapshot.revision,createdAt=U.Now()}
    candidates=candidates or knowledge:Candidates(snapshot,preferences,yieldFn)
    local tasks={}
    local intent={}
    local function markChain(id,depth,seen)
        if not U.ID(id) or depth>24 or seen[id] then return end
        seen[id]=true; intent[id]=true
        local f=knowledge:Get(id)
        if not f then return end
        for _,qid in ipairs(knowledge:Needed(f,snapshot,preferences)) do markChain(math.abs(qid),depth+1,seen) end
    end
    if preferences.pinned then markChain(preferences.pinned,0,{}) end
    if preferences.selectedDungeon and Q.Dungeons then
        for _,id in ipairs(Q.Dungeons:QuestIDs(preferences.selectedDungeon,knowledge)) do markChain(id,0,{}) end
    end
    for _,id in ipairs(candidates) do
        local f=knowledge:Get(id)
        local status=Q.Availability.Evaluate(id,f,snapshot,preferences)
        plan.statuses[id]=status
        if status.status=="blocked" or status.status=="unknown" or status.status=="deferred" then
            plan.problems[#plan.problems+1]={id=id,status=status}
            if id==preferences.pinned then plan.warnings[#plan.warnings+1]="pinnedBlocked" end
        elseif status.status~="completed" and not preferences.excluded[id] then
            local action=(status.status=="ready" and "turnin") or (status.status=="active" and "objective") or "accept"
            if action~="accept" or preferences.mode~="journal" or intent[id] then
                local locations,ambiguous=knowledge:Locations(id,action,snapshot,preferences)
                local location,cost,quality=N.Nearest(locations,snapshot.position)
                local log=snapshot.quests[id]
                local work=action=="objective" and remaining(log)*18 or 15
                local xp=(log and log.xp) or (f and f.xp)
                local estimated=not (U.Number(xp) and xp>0)
                if estimated then xp=math.max(100,(snapshot.level or 1)*70) end
                local priority=0
                if intent[id] then priority=3
                elseif preferences.mode=="balanced" and f and f.important and f.confidence=="verified" and f.build==snapshot.build then priority=2 end
                if not location then
                    if id==preferences.pinned then plan.warnings[#plan.warnings+1]="noLocation" end
                    priority=-1
                end
                if log and log.suggestedGroup and log.suggestedGroup>1 and not snapshot.inInstance then work=work*log.suggestedGroup end
                local task={id=id,key=id .. ":" .. action,action=action,location=location,locations=locations,
                    travel=cost or 900,quality=quality or "unknown",work=work,xp=xp,xpEstimated=estimated,
                    priority=priority,reason=priority==3 and "pinned" or priority==2 and "unlock" or "efficient",
                    source=(location and location.confidence=="live" and "client") or (location and location.source) or (f and f.source) or "client",
                    confidence=(location and location.confidence) or (f and f.confidence) or "live",
                    title=knowledge:Name(id,snapshot),cluster={},ambiguous=ambiguous}
                local bonus,segment,seconds=Q.Routes.Bonus(task,snapshot,preferences)
                task.routeBonus=bonus; task.segment=segment
                if seconds then task.work=seconds end
                Q.Authored.Decorate(task,snapshot)
                -- In free leveling, do accepted work already within reach before
                -- optimizing a long outing. Never override a pin/authored route,
                -- infer proximity across maps, or promote an unearned forecast.
                if log and action~="accept" and not ambiguous and not snapshot.inInstance and task.priority==0 then
                    local nearby=nearPlayer(locations,snapshot.position)
                    task.nearPlayer=nearby or nil
                    -- Keep only location records, not tasks with cyclic itineraries.
                    -- Include tasks below the shortlist so walking up to one can
                    -- trigger a fresh plan before the ordinary movement threshold.
                    plan.proximity[#plan.proximity+1]={locations=locations,near=nearby}
                end
                task.itinerary={task}
                local unfinished=0
                for _,objective in ipairs(log and log.objectives or {}) do if not objective.finished then unfinished=unfinished+1 end end
                local completionCovered=action=="objective" and unfinished==1 and not ambiguous
                -- Only publish future stages when their coordinates are known. Do not
                -- turn an incomplete objective or a manual skip into a completed quest.
                local before=task
                for _,futureAction in ipairs(action=="accept" and {"objective","turnin"} or action=="objective" and {"turnin"} or {}) do
                    -- Future authored steps can have different predicates/transport.
                    -- Until evaluated from live state, do not insert an unranked
                    -- forecast hand-in in the middle of an authored field sequence.
                    if task.authored then break end
                    -- A next waypoint is not evidence that every remaining target
                    -- is here. Newly accepted or multi-objective quests need a live
                    -- progress refresh before we forecast their full completion.
                    if futureAction=="turnin" and not completionCovered then break end
                    local points,uncertain=knowledge:Locations(id,futureAction,snapshot,preferences)
                    local point=N.Nearest(points,before.location)
                    if not point or uncertain or not task.location then break end
                    local future={id=id,key=id .. ":" .. futureAction,action=futureAction,location=point,locations=points,
                        work=futureAction=="objective" and 120 or 15,xp=xp,xpEstimated=estimated,priority=priority,
                        reason="outing",title=task.title,source=point.source or task.source,confidence=point.confidence or task.confidence,
                        cluster={},forecast=true}
                    task.itinerary[#task.itinerary+1]=future; before=future
                end
                local cycle=task.travel+task.work+30
                for i=2,#task.itinerary do
                    local node=task.itinerary[i]
                    cycle=cycle+N.Cost(task.itinerary[i-1].location,node.location)+node.work
                end
                -- Pickup-only data cannot imply instant XP. Leave unknown work explicit.
                if before.action~="turnin" then cycle=cycle+300 end
                task.cycle=cycle; task.cycleKnown=before.action=="turnin"
                -- Unknown locations stay visible, but do not repeatedly win over navigable alternatives.
                tasks[#tasks+1]=task
            end
        end
        if yieldFn then yieldFn() end
    end
    -- Bound lookahead work; the full status/problem list remains available in the UI.
    table.sort(tasks,function(a,b)
        if a.priority==1 and b.priority==1 and a.routeOrder and b.routeOrder and a.routeOrder~=b.routeOrder then
            return a.routeOrder<b.routeOrder
        end
        if a.priority==b.priority and a.nearPlayer~=b.nearPlayer then return a.nearPlayer==true end
        local sa=a.priority*100000+a.xp/a.cycle*(1+(a.routeBonus or 0))
        local sb=b.priority*100000+b.xp/b.cycle*(1+(b.routeBonus or 0))
        return sa==sb and a.id<b.id or sa>sb
    end)
    while #tasks>12 do table.remove(tasks) end
    local ordered,trip=P.OrderTrip(tasks,snapshot,previous,yieldFn)
    plan.trip=trip
    plan.authored=Q.Authored.Report(snapshot)
    local position=snapshot.position
    for i,task in ipairs(ordered) do
        if i>12 then break end
        task.travel,task.quality=N.Cost(position,task.location)
        if task.viaHearth then task.travel=task.viaHearth.seconds+N.Cost(task.viaHearth.position,task.location); task.quality="hearth-estimate" end
        if task.location then position=task.location end
        plan.actions[#plan.actions+1]=task
    end
    local head=plan.actions[1]
    if head and head.location then
        for i=2,#plan.actions do
            local other=plan.actions[i]
            if other.location and head.location.mapID==other.location.mapID and N.Cost(head.location,other.location)<45 then
                head.cluster[#head.cluster+1]=other.id
            end
        end
        if #head.cluster>0 and head.priority==0 then head.reason="nearby" end
        for _,task in ipairs(ordered) do
            if task.forecast and task.action=="turnin" and head.action=="objective" and head.priority==0 then head.reason="outing"; break end
        end
    end
    if preferences.mode=="speed" then plan.warnings[#plan.warnings+1]="speedWarning" end
    return plan
end
