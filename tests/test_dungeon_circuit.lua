local _,Q=...
local C=Q.DungeonCircuit
local function fixture(fn)
    local keys={"circuit_one","circuit_two"}
    for i,key in ipairs(keys) do Q.DungeonCatalog[key]={id=key,areaID=99000+i,instanceID=99000+i,low=1,high=60,name={enUS=key,ruRU=key}} end
    local k=Q.Knowledge.New();k:Index()
    local s={level=44,classID=7,raceID=6,faction="Horde",historyKnown=true,quests={},completed={},position={mapID=1454,x=.1,y=.5}}
    local p=Q.State.New({},"circuit-tests").char.preferences
    k.areaIndex[99001]={990011,990012};k.areaIndex[99002]={990013,990014}
    for id,map in pairs({[990011]=1454,[990012]=1458,[990013]=1454,[990014]=1456}) do
        k.cache[id]={id=id,name="Quest "..id,minLevel=1,confidence="published",
            pickupLocations={{mapID=map,x=id==990013 and .9 or .2,y=.5}},
            turninLocations={{mapID=map,x=id==990013 and .9 or .2,y=.5}}}
        s.quests[id]={title="Quest "..id,ready=true,objectives={}}
    end
    local old=ShortestPathForever;ShortestPathForever=nil
    local ok,err=pcall(fn,k,s,p)
    for _,key in ipairs(keys) do Q.DungeonCatalog[key]=nil end
    for _,id in ipairs({990011,990012,990013,990014}) do Q.DungeonSteps[id]=nil end
    ShortestPathForever=old
    assert(ok,err)
end

Test("global dungeon turn-ins finish current city across dungeons and advance from actual hand-ins",function()
    fixture(function(k,s,p)
        local before=Q.Util.JSON(s)
        local r=C.Build(k,s,p);Eq(r.total,4);Eq(r.task.id,990011)
        Eq(r.actions[2].id,990013);Eq(r.stops[1].mapID,1454);Eq(#r.stops,3)
        Eq(Q.Util.JSON(s),before)
        s.quests[990011]=nil;s.completed[990011]=true
        r=C.Build(k,s,p);Eq(r.task.id,990013);Eq(r.total,3)
        s.position.mapID=1458;r=C.Build(k,s,p);Eq(r.task.id,990012)
        s.quests={};r=C.Build(k,s,p);Eq(r.done,true);Eq(r.task,nil)
    end)
end)

Test("global turn-ins filter unfinished failed deferred excluded and unrelated quests",function()
    fixture(function(k,s,p)
        s.quests[990011].ready=false;s.quests[990012].failed=true
        p.deferred[990013]={reason="manual"};p.excluded[990014]=true
        s.quests[990099]={title="Unrelated",ready=true,objectives={}}
        local r=C.Build(k,s,p);Eq(r.total,0);Eq(r.done,true)
        p.deferred[990013]=nil;r=C.Build(k,s,p);Eq(r.total,1);Eq(r.task.id,990013)
    end)
end)

Test("global membership includes outdoor prerequisite and authored post-run follow-up",function()
    fixture(function(k,s,p)
        k.cache[990011].preAll={990021}
        k.cache[990021]={id=990021,name="Prerequisite",turninLocations={{mapID=1454,x=.15,y=.5}}}
        s.quests={[990021]={title="Ready prequest",ready=true,objectives={}},[3369]={title="Follow-up",ready=true,objectives={}}}
        local r=C.Build(k,s,p);Eq(r.total,2);Eq(r.task.id,990021)
        assert(C.Membership(k,s,p)[3369].wc)
    end)
end)

Test("missing turn-in coordinates stay visible and cannot finish or navigate a quest",function()
    fixture(function(k,s,p)
        k.cache[990011].turninLocations={};s.quests={[990011]=s.quests[990011]}
        local r=C.Build(k,s,p);Eq(r.done,false);Eq(r.total,1);Eq(#r.blocked,1)
        Eq(r.blocked[1].id,990011);Eq(r.task.action,"waypoint");Eq(r.task.location,nil)
        Eq(r.task.id,nil);Eq(s.completed[990011],nil)
    end)
end)

Test("missing player position keeps ready quests visible without crashing or estimating travel",function()
    fixture(function(k,s,p)
        s.position=nil
        local r=C.Build(k,s,p,function() error("Cannot estimate without an origin") end)
        Eq(r.total,4);assert(r.task);Eq(#r.actions,4);Eq(r.done,false)
        local prep=Q.Journeys.Dungeon("circuit_one",k,s,p);assert(prep.task)
    end)
end)

Test("city circuit uses transport for later stops while keeping all local work first",function()
    fixture(function(k,s,p)
        local calls=0
        ShortestPathForever={API={version=2,Estimate=function(a,ax,ay,b)
            calls=calls+1
            if a==1454 and b==1458 then return 1 end
            if a==1454 and b==1456 then return 200 end
            return a==b and 30 or 300
        end,NavigateRoute=function() error("Mutated navigation") end,Cancel=function() error("Mutated navigation") end,
            CurrentStop=function() end,Active=function() return false end}}
        local yields=0
        local r=C.Build(k,s,p,function(why) Eq(why,"frame");yields=yields+1 end)
        Eq(r.actions[1].id,990011);Eq(r.actions[2].id,990013)
        Eq(r.stops[2].mapID,1458);Eq(calls,yields);assert(calls>0 and calls<=72)
        C.Build(k,s,p);Eq(calls,yields)
    end)
end)

Test("preparation groups pickups and hand-ins locally without bypassing explicit quest focus",function()
    fixture(function(k,s,p)
        s.quests={[990011]=s.quests[990011]}
        k.areaIndex[99001]={990011,990012,990013}
        -- This nearby remote pickup must wait until both local actions are done.
        local r=Q.Journeys.Dungeon("circuit_one",k,s,p)
        Eq(r.task.id,990011);Eq(r.task.action,"turnin");Eq(#r.stops[1].parts,2)
        s.quests[990011]=nil;s.completed[990011]=true
        r=Q.Journeys.Dungeon("circuit_one",k,s,p);Eq(r.task.id,990013);Eq(r.task.action,"accept")
        r=Q.Journeys.Dungeon("circuit_one",k,s,p,nil,true,990012);Eq(r.task.id,990012)
    end)
end)

Test("global turn-ins claim temporary indoor rewards and wait before leaving unfinished dungeon work",function()
    fixture(function(k,s,p)
        s.inInstance=true;s.instanceID=99001
        Q.DungeonSteps[990011]={inside={objective=true}}
        Q.DungeonSteps[990012]={inside={turnin=true}}
        s.quests[990011].ready=false
        local r=C.Build(k,s,p);Eq(r.task.id,990012);Eq(r.waiting,true)
        s.quests[990012]=nil;s.completed[990012]=true
        r=C.Build(k,s,p);Eq(r.waiting,true);Eq(r.task.id,nil);Eq(r.done,false)
        s.inInstance=false;s.instanceID=nil
        r=C.Build(k,s,p);Eq(r.waiting,false);Eq(r.task.id,990013)
        s.quests[990012]={title="Inside reward",ready=true,objectives={}}
        r=C.Build(k,s,p);Eq(#r.blocked,1);Eq(r.blocked[1].id,990012)
    end)
end)

Test("local pickups and hand-ins precede a nearer outdoor objective in the same zone",function()
    fixture(function(k,s,p)
        s.quests={[990011]={title="Quest 990011",ready=false,objectives={{text="Pending",finished=false}}},
            [990014]={title="Quest 990014",ready=true,objectives={}}}
        k.areaIndex[99001]={990011,990012,990013,990014}
        k.cache[990011].locations={{mapID=1454,x=.1,y=.5}}
        k.cache[990014].turninLocations={{mapID=1454,x=.8,y=.5}}
        Q.DungeonSteps[990011]={inside={}}
        local r=Q.Journeys.Dungeon("circuit_one",k,s,p)
        Eq(r.task.id,990014);Eq(r.task.action,"turnin")
        s.completed[990014]=true;s.quests[990014]=nil
        r=Q.Journeys.Dungeon("circuit_one",k,s,p)
        Eq(r.task.id,990013);Eq(r.task.action,"accept")
        s.quests[990013]={title="Quest 990013",ready=false,objectives={{text="Pending",finished=false}}}
        r=Q.Journeys.Dungeon("circuit_one",k,s,p)
        Eq(r.task.id,990011);Eq(r.task.action,"objective")
        p.deferred[990011]={reason="manual"}
        r=Q.Journeys.Dungeon("circuit_one",k,s,p);Eq(r.task.id,990012)
    end)
end)

Test("new return intent is restored but does not mutate quest history or explicit journal selection",function()
    fixture(function(k,s,p)
        local st=Q.State.New({characters={saved={journey={kind="turnins"}}}},"saved")
        Eq(st.char.journey.kind,"turnins")
        local r=Q.Journeys.Build(st.char.journey,k,s,p);Eq(r.task.id,990011)
        r=Q.Journeys.Build({kind="quest",id=990012},k,s,p);Eq(r.task.id,990012)
        Eq(next(st.char.completed),nil)
    end)
end)

Test("circuit improves future stop order using directed travel costs with a bounded query budget",function()
    fixture(function(k,s,p)
        local calls=0
        local matrix={[1]={[2]=1,[3]=2,[4]=20},[2]={[3]=100,[4]=1},[3]={[2]=1,[4]=100},[4]={[2]=100,[3]=100}}
        ShortestPathForever={API={version=2,Estimate=function(a,ax,ay,b)
            calls=calls+1;return a==b and 0 or matrix[a] and matrix[a][b] or 500
        end,NavigateRoute=function() end,Cancel=function() end,CurrentStop=function() end,Active=function() return false end}}
        s.position={mapID=1,x=.5,y=.5}
        local parts={}
        for id=1,4 do parts[id]={id=id,task={id=id,action="turnin",location={mapID=id,x=.5,y=.5}}} end
        local result=C.Order(parts,s,function() end)
        Eq(result[1].id,1);Eq(result[2].id,3);Eq(result[3].id,2);Eq(result[4].id,4)
        calls=0;Q.PathBridge.estimateAPI=nil
        for id=5,40 do parts[id]={id=id,task={id=id,action="turnin",location={mapID=id,x=.5,y=.5}}} end
        result=C.Order(parts,s,function() end);Eq(#result,40);assert(calls<=72)
    end)
end)
