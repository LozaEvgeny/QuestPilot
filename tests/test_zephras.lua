local _,Q=...
local U=Q.Util

local function fixture()
    local state=Q.State.New({},"zephras-test")
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local snapshot={build="1.60.1.69977",revision=1,locale="ruRU",level=10,classID=7,raceID=91,faction="Horde",
        position={mapID=2521,x=.622,y=.730},quests={},completed={},historyKnown=true,offered={}}
    return k,snapshot,state
end

local function item(title,text,current,total)
    return {title=title,ready=false,objectives={{type="item",text=text,finished=false,numFulfilled=current,numRequired=total}}}
end

Test("Zephras pack is available without QuestieDB and indexed only on its map",function()
    local k,s,st=fixture()
    Eq(#k.index[2521],8); Eq(k.index[1454],nil)
    Eq(k:Get(93736).confidence,"published"); Eq(k:Get(93736).build,"1.60.1.69913")
    Eq(#k:Locations(93736,"accept",s,st.char.preferences),1)
    Eq(k:Locations(93736,"accept",s)[1].mapID,2521)
    -- No fabricated racial/prerequisite permissions, even with known history.
    Eq(Q.Availability.Evaluate(93736,k:Get(93736),s,st.char.preferences).status,"unknown")
    s.offered[93736]=true
    Eq(Q.Availability.Evaluate(93736,k:Get(93736),s,st.char.preferences).status,"available")
end)

Test("screenshot journal gets four navigable Skyborne goals without a provider",function()
    local k,s,st=fixture()
    s.quests[93317]=item("Сезон ловли крабов","Мясо: 3/6",3,6)
    s.quests[93736]=item("Незваные духи","Сущности: 0/10",0,10)
    s.quests[94897]=item("Участь любимого","Наследие: 0/1",0,1)
    s.quests[94896]=item("Помощь беженцам","Вещи: 0/8",0,8)
    s.quests[93737]=item("Сломанный голем","Гиросфероид: 0/1",0,1)
    s.quests[94484]={title="Тревожное молчание",ready=true,objectives={}}
    -- The class quest ID is not visible in the screenshot: explicitly synthetic unknown ID.
    s.quests[990001]={title="Unknown class quest fixture",ready=true}
    local c=k:JournalCoverage(s,st.char.preferences)
    Eq(c.total,7); Eq(c.located,4); Eq(c.published,6)
    local plan=Q.Planner.Build(k,s,st.char.preferences)
    Eq(plan.actions[1].confidence,"published")
    for i=1,4 do Eq(plan.actions[i].location.mapID,2521) end
    for _,task in ipairs(plan.actions) do
        if task.id==94484 then Eq(task.action,"turnin"); Eq(task.location.x,.616); Eq(task.location.y,.392) end
    end
    assert(plan.actions[1].source:find("60.tools",1,true))
    local first=plan.actions[1].id
    st:Change("defer",first,"wrongPoint")
    local replanned=Q.Planner.Build(k,s,st.char.preferences,plan)
    assert(replanned.actions[1].id~=first); assert(replanned.actions[1].location)
    Eq(s.completed[first],nil)
end)

Test("Zephras targets switch to the actual turn-in after objective completion",function()
    local k,s,st=fixture()
    s.quests[93736]=item("Незваные духи","Сущности: 0/10",0,10)
    Eq(#k:Locations(93736,"objective",s),12)
    s.quests[93736].objectives[1].finished=true
    Eq(#k:Locations(93736,"objective",s),0)
    s.quests[93736].ready=true
    local points=k:Locations(93736,"turnin",s)
    Eq(#points,1); Eq(points[1].y,.782)
    local plan=Q.Planner.Build(k,s,st.char.preferences)
    Eq(plan.actions[1].action,"turnin")
    s.quests[93736]=nil; s.completed[93736]=true
    Eq(Q.Availability.Evaluate(93736,k:Get(93736),s,st.char.preferences).status,"completed")
end)

Test("partial data never substitutes a giver for unfinished collect objectives",function()
    local k,s=fixture()
    for _,id in ipairs({93737,94896}) do
        s.quests[id]=item("Quest","Remaining item",0,1)
        Eq(#k:Locations(id,"objective",s),0)
        Eq(#k:Locations(id,"turnin",s),1)
    end
    -- Same localized title cannot conflate three distinct IDs.
    Eq(k:Locations(93735,"turnin",s)[1].y,.730)
    Eq(k:Locations(93738,"turnin",s)[1].y,.794)
end)

Test("single-objective pack coordinates do not target changed multi-objective stages",function()
    local k,s=fixture()
    s.quests[93736]=item("Quest","Unknown A",0,1)
    table.insert(s.quests[93736].objectives,{type="item",text="Unknown B",finished=true})
    local points,ambiguous=k:Locations(93736,"objective",s)
    Eq(#points,0); Eq(ambiguous,true)
    s.quests[93736].objectives={}
    points,ambiguous=k:Locations(93736,"objective",s)
    Eq(#points,0); Eq(ambiguous,true)
end)

Test("live waypoint outranks published coordinates and preserves the client's language",function()
    local k,s,st=fixture()
    s.quests[93736]=item("Client English name","Essence",0,10)
    s.quests[93736].location={mapID=2521,x=.6,y=.4,confidence="live"}
    Eq(k:Locations(93736,"objective",s)[1].y,.4)
    local plan=Q.Planner.Build(k,s,st.char.preferences)
    Eq(plan.actions[1].title,"Client English name"); Eq(plan.actions[1].source,"client")
    Eq(plan.actions[1].confidence,"live")
    Eq(k:Name(93736,{quests={}}),"Unwelcome Spirits")
end)

Test("map-specific waypoint fallback is validated without changing maps",function()
    local old=C_QuestLog
    local k,s,st=fixture(); local game=Q.GameAdapter.New(st)
    C_QuestLog={GetNextWaypointForMap=function(id,map)
        Eq(id,94896); Eq(map,2521); return .55,.30
    end}
    local point=game:QuestLocation(94896,s.position)
    Eq(point.mapID,2521); Eq(point.confidence,"live")
    C_QuestLog.GetNextWaypointForMap=function() return 55,30 end
    Eq(game:QuestLocation(94896,s.position),nil)
    C_QuestLog.GetNextWaypointForMap=function() error("unsupported API") end
    Eq(game:QuestLocation(94896,s.position),nil)
    C_QuestLog.GetNextWaypoint=function() return 1454,.4,.5 end
    point=game:QuestLocation(94896,s.position); Eq(point.mapID,1454)
    C_QuestLog={}; Eq(game:QuestLocation(94896,nil),nil)
    C_QuestLog=old
end)

Test("unrelated off-island class pickup is not suggested, but pin and journal still work",function()
    local k,s,st=fixture()
    k.classIDs={90001,90002}
    k.cache[90001]={id=90001,name="Synthetic distant holiday",classMask=64,confidence="transferred",
        pickupLocations={{mapID=1454,x=.5,y=.5}}}
    k.cache[90002]={id=90002,name="Synthetic nearby class quest",classMask=64,confidence="transferred",
        pickupLocations={{mapID=2521,x=.5,y=.5}}}
    local function contains(id)
        for _,candidate in ipairs(k:Candidates(s,st.char.preferences)) do if id==candidate then return true end end
        return false
    end
    Eq(contains(90001),false); Eq(contains(90002),true)
    st:Change("pin",90001); Eq(contains(90001),true)
    st:Change("pin",90001); s.quests[90001]={title="Accepted quest"}; Eq(contains(90001),true)
end)

Test("invalid map is ignored and published pack cannot authorize automation",function()
    local k,s,st=fixture(); local old=C_Map.GetMapInfo
    C_Map.GetMapInfo=function() return nil end
    Eq(#k:Locations(94484,"turnin",s),0)
    C_Map.GetMapInfo=old
    st.char.preferences.autoTurnin=true
    local f=U.Copy(k:Get(94484)); f.safeTurnin=true
    assert(not Q.Automation.Allowed("turnin",94484,st.char.preferences,{actions={{id=94484,action="turnin"}}},f,
        {complete=true,choices=0,costs=0,build=s.build}))
end)

Test("Zephras coverage and data survive a new knowledge instance without modifying preferences",function()
    local k,s,st=fixture()
    st:Change("defer",94896,"unavailable")
    local reopened=Q.State.New(st.root,"zephras-test")
    local new=Q.Knowledge.New(); new:Connect(nil); new:Index()
    Eq(new:Get(94896).sourceURL,k:Get(94896).sourceURL)
    Eq(reopened.char.preferences.deferred[94896].reason,"unavailable")
    Eq(reopened.char.completed[94896],nil)
    Eq(Q.Map:Name(2521),"Zephras Isle")
end)
