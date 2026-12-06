local _,Q=...
local B,N=Q.PathBridge,Q.Navigation
local function fixture(fn)
    local oldAPI,oldVector,oldAddon=C_Map,CreateVector2D,ShortestPathForever
    local oldCombat,oldDead,oldSecret,oldTime=InCombatLockdown,UnitIsDeadOrGhost,issecretvalue,TEST_TIME
    local context=N.context
    local fields={"estimateAPI","estimateOrigin","estimateRows","estimateCount"}
    local old={};for _,key in ipairs(fields) do old[key]=B[key];B[key]=nil end
    local function vector(x,y) return {GetXY=function() return x,y end} end
    CreateVector2D=vector
    C_Map={GetMapWorldSize=function() return 1000,1000 end,
        GetWorldPosFromMapPos=function(id,p)
            local x,y=p:GetXY()
            -- A city and its surrounding zone, plus another continent.
            return id==3 and 0 or 1,vector(x*1000+(id==2 and 40 or 0),y*1000)
        end}
    N.context=nil
    local c={calls=0,mutations=0}
    local api={version=1,Estimate=function() c.calls=c.calls+1;return c.seconds end,
        NavigateRoute=function() c.mutations=c.mutations+1 end,
        Cancel=function() c.mutations=c.mutations+1 end,
        CurrentStop=function() end,Active=function() return false end}
    ShortestPathForever={API=api}
    InCombatLockdown=function() return c.combat==true end
    UnitIsDeadOrGhost=function() return c.dead==true end
    local ok,err=pcall(fn,c,api)
    C_Map,CreateVector2D,ShortestPathForever=oldAPI,oldVector,oldAddon
    InCombatLockdown,UnitIsDeadOrGhost,issecretvalue,TEST_TIME=oldCombat,oldDead,oldSecret,oldTime
    N.context=context
    for _,key in ipairs(fields) do B[key]=old[key] end
    assert(ok,err)
end

Test("dungeon distance fallback recognizes a nearby city across a map boundary",function()
    fixture(function()
        local here={mapID=1,x=.5,y=.5}
        local city={mapID=2,x=.5,y=.5}
        local far={mapID=1,x=.9,y=.5}
        local legacy,legacyQuality=N.Cost(here,city)
        Eq(legacy,900);Eq(legacyQuality,"unknown")
        local cost,quality=N.Cost(here,city,true)
        Eq(quality,"straight");assert(cost<N.Cost(here,far))
        local _,unknown=N.Cost(here,{mapID=3,x=.5,y=.5},true);Eq(unknown,"unknown")
        C_Map.GetMapGroupID=function() return 8 end
        _,unknown=N.Cost(here,city,true);Eq(unknown,"unknown")
        C_Map.GetMapGroupID=nil
        C_Map.GetWorldPosFromMapPos=function() error("not available") end
        _,unknown=N.Cost(here,city,true);Eq(unknown,"unknown")
    end)
end)

Test("travel estimates are read only with bounded short lived origin specific caching",function()
    fixture(function(c,api)
        local here={mapID=1,x=.5,y=.5};local to={mapID=2,x=.5,y=.5}
        c.seconds=0
        Eq(B:TravelEstimate(here,to),nil);Eq(c.calls,0)
        local cost,_,queried=B:TravelEstimate(here,to,true)
        Eq(cost,0);Eq(queried,true);Eq(c.calls,1)
        Eq(B:TravelEstimate(here,to),0);Eq(c.calls,1)
        TEST_TIME=TEST_TIME+5;Eq(B:TravelEstimate(here,to),nil)
        c.seconds=17;Eq(B:TravelEstimate(here,to,true),17)
        here.x=.6;Eq(B:TravelEstimate(here,to),nil)
        for i=1,140 do to.x=i/200;B:TravelEstimate(here,to,true) end
        assert(B.estimateCount<=128)
        local count=c.calls
        c.combat=true;B:TravelEstimate(here,to,true);Eq(c.calls,count)
        c.combat=false;c.dead=true;B:TravelEstimate(here,to,true);Eq(c.calls,count)
        c.dead=false;api.version=99;Eq(B:TravelEstimate(here,to,true),nil)
        Eq(c.mutations,0)
    end)
end)

Test("invalid failed and missing travel estimates stay unknown without navigation",function()
    fixture(function(c,api)
        local here={mapID=1,x=.5,y=.5};local to={mapID=2,x=.5,y=.5}
        local secret={};issecretvalue=function(v) return v==secret end
        for _,value in ipairs({-1,math.huge,0/0,"20",true,secret}) do
            c.seconds=value;Eq(B:TravelEstimate(here,to,true),nil)
        end
        api.Estimate=function() error("unavailable") end
        Eq(B:TravelEstimate(here,to,true),nil)
        api.Estimate=nil;Eq(B:TravelEstimate(here,to,true),nil)
        Eq(B:TravelEstimate(nil,to,true),nil)
        Eq(B:TravelEstimate(here,{mapID=2,x=2,y=.5},true),nil)
        Eq(c.mutations,0)
    end)
end)

Test("dungeon pickup order uses travel time within a zone and reuses shared destinations",function()
    fixture(function(c,api)
        local k=Q.Knowledge.New();k:Index()
        local s={level=25,classID=7,raceID=6,faction="Horde",historyKnown=true,completed={},quests={},
            position={mapID=1,x=.5,y=.5}}
        local p=Q.State.New({},"travel-order").char.preferences
        local key="travel_test"
        Q.DungeonCatalog[key]={id=key,areaID=99801,name={enUS="Travel",ruRU="Путь"}}
        k.areaIndex[99801]={701,702,703}
        for _,id in ipairs(k.areaIndex[99801]) do
            k.cache[id]={id=id,name="Quest "..id,minLevel=1,confidence="published",
                pickupLocations={{mapID=1,x=id==701 and .51 or .8,y=.5}}}
        end
        api.Estimate=function(_,_,_,_,x) c.calls=c.calls+1;return x==.51 and 600 or 60 end
        local yields=0
        local function yieldFn(reason) Eq(reason,"frame");yields=yields+1 end
        local ok,err=pcall(function()
            local r=Q.Journeys.Dungeon(key,k,s,p,nil,true,nil,yieldFn)
            Eq(r.task.id,702);Eq(c.calls,2);Eq(yields,2)
            local preview=Q.Journeys.Dungeon(key,k,s,p)
            Eq(preview.task.id,702);Eq(c.calls,2)
            r=Q.Journeys.Dungeon(key,k,s,p,nil,true,701,yieldFn);Eq(r.task.id,701)
            p.deferred[701]={reason="manual"};p.excluded[702]=true
            r=Q.Journeys.Dungeon(key,k,s,p,nil,true,nil,yieldFn);Eq(r.task.id,703)
            api.Estimate=nil
            p.deferred[701]=nil;p.excluded[702]=nil
            r=Q.Journeys.Dungeon(key,k,s,p);Eq(r.task.id,701)
            Eq(c.mutations,0);Eq(next(s.completed),nil)
        end)
        Q.DungeonCatalog[key]=nil
        assert(ok,err)
    end)
end)
