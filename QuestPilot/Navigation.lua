local _, Q = ...
local U, N = Q.Util, {}
Q.Navigation=N

function N.Distance(a,b)
    if not U.Location(a) or not U.Location(b) or a.mapID~=b.mapID then return nil end
    local width,height
    if _G.C_Map and _G.C_Map.GetMapWorldSize then width,height=U.Call(_G.C_Map.GetMapWorldSize,a.mapID) end
    if not U.Number(width) or not U.Number(height) or width<=0 or height<=0 then return nil end
    return math.sqrt(((a.x-b.x)*width)^2+((a.y-b.y)*height)^2)
end

function N.Cost(a,b,worldFallback)
    if not U.Location(b) then return 900,"unknown" end
    if not U.Location(a) then return 600,"unknown" end
    local distance=N.Distance(a,b)
    if distance then return distance/7,"straight" end
    if a.mapID==b.mapID then
        return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)*900,"approx"
    end
    if N.context then
        local _,seconds=N.Travel(a,b,N.context)
        if seconds then return seconds,"path" end
    end
    -- Preparation ranks unknown trips separately. Keep the legacy planner's
    -- cost scale unchanged until it can also compare unknown travel explicitly.
    local worldDistance=worldFallback and Q.Map and Q.Map.WorldDistance(a,b)
    if worldDistance then return worldDistance/7,"straight" end
    return 900,"unknown"
end

function N.Travel(a,b,snapshot)
    if not U.Location(a) or not U.Location(b) then return end
    local best,bestCost
    for _,graph in ipairs(Q.TravelGraphs or {}) do
        if graph.confidence=="verified" and graph.build==snapshot.build then
            for startID,start in pairs(graph.nodes or {}) do
                if start.mapID==a.mapID then
                    for endID,dest in pairs(graph.nodes) do
                        if dest.mapID==b.mapID then
                            local path,seconds=N.Path(graph,startID,endID,snapshot)
                            if path then
                                local cost=seconds+N.Cost(a,start)+N.Cost(dest,b)
                                if not bestCost or cost<bestCost then best,bestCost=path,cost end
                            end
                        end
                    end
                end
            end
        end
    end
    return best,bestCost
end

function N.Nearest(locations, from)
    local best,cost,quality
    for _, p in ipairs(locations or {}) do
        if U.Location(p) then
            local c,q=N.Cost(from,p)
            if not cost or c<cost then best,cost,quality=p,c,q end
        end
    end
    return best,cost,quality
end

-- Small verified transit graphs can be supplied by a content pack. No terrain path is invented.
function N.Path(graph, startID, endID, snapshot)
    local dist,prev,open={[startID]=0},{},{[startID]=true}
    while next(open) do
        local current
        for id in pairs(open) do if not current or dist[id]<dist[current] then current=id end end
        open[current]=nil
        if current==endID then
            local out={}
            while prev[current] do table.insert(out,1,prev[current]); current=prev[current].from end
            return out,dist[endID]
        end
        for _,edge in ipairs(graph.edges or {}) do
            local available=edge.verified and edge.from==current and U.Number(edge.seconds) and edge.seconds>=0
            if edge.flightID and not (snapshot.flights or {})[edge.flightID] then available=false end
            if edge.spellID and not (snapshot.spells or {})[edge.spellID] then available=false end
            if edge.hearth and (not snapshot.hearthReady or snapshot.hearthNode~=edge.to) then available=false end
            if available then
                local d=dist[current]+edge.seconds
                if not dist[edge.to] or d<dist[edge.to] then dist[edge.to]=d; prev[edge.to]=edge; open[edge.to]=true end
            end
        end
    end
    return nil
end
