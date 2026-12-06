local _,Q=...
local function setup()
    local k=Q.Knowledge.New(); k:Index()
    local s={quests={},completed={},level=14,classID=7,raceID=2,faction="Horde",historyKnown=true,position={mapID=1454,x=.5,y=.5}}
    local st=Q.State.New({},"prep-test")
    return k,s,st.char.preferences
end

Test("dungeon catalog covers legacy aliases and is deduplicated per provider instance",function()
    local k,s,p=setup()
    assert(#Q.Dungeons:Keys()>=22)
    k.areaIndex[133]={12,12}; k.areaIndex[721]={12,13}
    local ids=Q.Dungeons:QuestIDs("gnomeregan",k); Eq(#ids,2)
    local other=Q.Knowledge.New(); other:Index(); other.areaIndex[133]={14}
    Eq(#Q.Dungeons:QuestIDs("gnomeregan",other),1)
    Eq(Q.Dungeons:QuestIDs("gnomeregan",other)[1],14)
    Eq(#Q.Dungeons:QuestIDs("not-a-dungeon",k),0)
end)

Test("RFC pickup fallback is useful without provider and does not become planner truth",function()
    local k,s,p=setup()
    local rows=Q.Dungeons:Pickups("rfc",k,s,p); Eq(#rows,6)
    local r=Q.Dungeons:Pickup(5761,k,s,p)
    Eq(r.location.mapID,1454); Eq(r.canGo,true); Eq(k:Get(5761),nil)
    s.level=8; Eq(Q.Dungeons:Pickup(5761,k,s,p).canGo,false)
    s.level=14; s.faction="Alliance"; Eq(#Q.Dungeons:Pickups("rfc",k,s,p),0)
    s.faction="Horde"; s.quests[5761]={title="Client title"}
    r=Q.Dungeons:Pickup(5761,k,s,p); Eq(r.title,"Client title"); Eq(r.canGo,false)
    r=Q.Dungeons:Pickup(5722,k,s,p)
    Eq(r.location.mapID,1456); Eq(r.canGo,true); Eq(r.pickupConflict,true); Eq(r.confidence,"transferred")
    assert(r.source:find("quest=5722",1,true)); assert(r.conflictSource)
    Eq(Q.Dungeons:Pickup(5724,k,s,p).location,nil)
    Eq(Q.Dungeons:Pickup(5724,k,s,p).inside,true)
end)

Test("disputed pickup keeps provider location without bypassing availability",function()
    local k,s,p=setup()
    local point={mapID=1454,x=.22,y=.33,confidence="transferred",source="provider point"}
    k.Locations=function() return {point} end
    k.cache[5722]={id=5722,name="Provider title",minLevel=9,raceMask=255,confidence="transferred"}
    s.raceID=99
    local r=Q.Dungeons:Pickup(5722,k,s,p)
    Eq(r.location,point); Eq(r.status.status,"candidate"); Eq(r.canGo,true); Eq(r.pickupConflict,true)
    -- This reviewed Horde chain is race-wide; arbitrary chains remain conservative.
    k.cache[999]={id=999,minLevel=9,raceMask=255}
    Eq(Q.Dungeons:Pickup(999,k,s,p).status.status,"unknown")
    Eq(r.source,"provider point"); Eq(#Q.Dungeons:Prerequisites(5722,k,s,p),0)
    s.level=8; Eq(Q.Dungeons:Pickup(5722,k,s,p).canGo,false)
    s.level=14; p.excluded[5722]=true; assert(not Q.Dungeons:Pickup(5722,k,s,p).canGo)
    p.excluded[5722]=nil; s.completed[5722]=true; Eq(Q.Dungeons:Pickup(5722,k,s,p).canGo,false)
    s.completed[5722]=nil; p.deferred[5722]={reason="manual"}; Eq(Q.Dungeons:Pickup(5722,k,s,p).canGo,false)
    p.deferred[5722]=nil; k.cache[5722].confidence="verified"
    Eq(Q.Dungeons:Pickup(5722,k,s,p).pickupConflict,true)
    point.confidence="verified"
    Eq(Q.Dungeons:Pickup(5722,k,s,p).pickupConflict,false)
    k.Locations=function() return {} end
    r=Q.Dungeons:Pickup(5722,k,s,p)
    Eq(r.pickupConflict,true); Eq(r.confidence,"transferred")
end)

Test("dungeon preparation explains real prerequisites and preserves class faction and defer gates",function()
    local k,s,p=setup()
    local rows=Q.Dungeons:Prerequisites(5728,k,s,p)
    Eq(#rows,2); Eq(rows[1].id,5726); Eq(rows[1].canGo,true); Eq(rows[2].id,5727); Eq(rows[2].canGo,false)
    s.completed[5726]=true
    rows=Q.Dungeons:Prerequisites(5728,k,s,p); Eq(#rows,1); Eq(rows[1].id,5727); Eq(rows[1].canGo,true)
    p.deferred[5727]={reason="manual"}; Eq(Q.Dungeons:Pickup(5727,k,s,p).canGo,false)
    k.cache[5761]={id=5761,name="Class quest",minLevel=9,classMask=1,confidence="transferred"}
    Eq(Q.Dungeons:Pickup(5761,k,s,p).canGo,false)
end)

Test("level notices are once per character opt out and never reroute",function()
    local k,s,p=setup()
    local oldState,oldChat,oldLevel=Q.state,DEFAULT_CHAT_FRAME,Q.Dungeons.notifiedLevel
    Q.state=Q.State.New({},"dungeon-notice-test"); Q.Dungeons.notifiedLevel=nil
    local count=0; DEFAULT_CHAT_FRAME={AddMessage=function() count=count+1 end}
    local plan=Q.plan
    p.dungeonNotices=false; Q.Dungeons:Notify(s,k,p); Eq(count,0)
    p.dungeonNotices=true; s.level=8; Q.Dungeons:Notify(s,k,p); Eq(count,0)
    s.level=9; Q.Dungeons:Notify(s,k,p); Eq(count,1); Eq(Q.plan,plan)
    Q.Dungeons:Notify(s,k,p); Eq(count,1)
    s.level=10; Q.Dungeons:Notify(s,k,p); Eq(count,1)
    Q.state,DEFAULT_CHAT_FRAME,Q.Dungeons.notifiedLevel=oldState,oldChat,oldLevel
end)

Test("preparation handles parent and startsWith gates without treating completion as active",function()
    local k,s,p=setup()
    k.cache[90001]={id=90001,name="Child",startsWith=90002,parent=90003}
    k.cache[90002]={id=90002,name="Start"}; k.cache[90003]={id=90003,name="Parent"}
    local rows=Q.Dungeons:Prerequisites(90001,k,s,p); Eq(#rows,2)
    s.completed[90002]=true; s.completed[90003]=true
    rows=Q.Dungeons:Prerequisites(90001,k,s,p); Eq(#rows,1); Eq(rows[1].id,90003)
    s.quests[90003]={}; Eq(#Q.Dungeons:Prerequisites(90001,k,s,p),0)
end)
