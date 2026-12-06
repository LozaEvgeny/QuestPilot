local _,Q=...
local function fixture()
    local s={quests={},completed={},historyKnown=true,offered={},level=10,classID=7,raceID=2,faction="Horde",
        position={mapID=1411,x=.5,y=.5},build="1.60.1.69977",revision=1,items={},spells={},reputations={},skills={}}
    local k=Q.Knowledge.New(); k.ready=true; k.index[1411]={}
    local st=Q.State.New({},"outing"); st.char.preferences.mode="journal"
    return k,s,st.char.preferences
end
local function point(x) return {mapID=1411,x=x,y=.5} end
local function add(k,s,id,x,finish,ready)
    k.cache[id]={locations={point(x)},pickupLocations={point(.4)},turninLocations=finish and {point(finish)},name="Q" .. id,xp=1000}
    k.index[1411][#k.index[1411]+1]=id
    s.quests[id]={title="Q" .. id,ready=ready,objectives={{finished=false,numRequired=2,numFulfilled=0}}}
end
local function index(plan,id,action)
    for i,node in ipairs(plan.actions) do if node.id==id and node.action==action then return i end end
end

Test("outing finishes field cluster before returning once to shared turn-in hub",function()
    local k,s,p=fixture()
    add(k,s,1,.4,.4,true); add(k,s,2,.65,.4,false); add(k,s,3,.66,.4,false)
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].action,"objective")
    assert(index(plan,2,"objective")<index(plan,1,"turnin"))
    assert(index(plan,3,"objective")<index(plan,1,"turnin"))
    assert(plan.trip.score<plan.trip.baselineScore)
    Eq(plan.actions[1].reason,"outing")
    Eq(s.quests[2].ready,false); Eq(s.completed[2],nil)
end)

Test("on-the-way turn-in is not blindly forbidden until every quest is done",function()
    local k,s,p=fixture()
    add(k,s,1,.5,.5,true); add(k,s,2,.8,.9,false)
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].id,1); Eq(plan.actions[1].action,"turnin")
end)

Test("unknown player position preserves journal planning and never indexes a fictitious start node",function()
    local k,s,p=fixture(); s.position=nil
    add(k,s,1,.7,.4,false)
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].id,1); Eq(plan.actions[1].action,"objective")
    Eq(plan.actions[1].quality,"unknown"); Eq(plan.actions[1].travel,600)
    s.hearth={ready=true,position=point(.7),name="Inn",seconds=30}
    plan=Q.Planner.Build(k,s,p); Eq(plan.actions[1].viaHearth,nil)
    s.inInstance=true; k.cache[1].locations=nil
    plan=Q.Planner.Build(k,s,p)
    Eq(#plan.actions,1); Eq(plan.actions[1].location,nil)
end)

Test("bounded outings keep action dependencies across many layouts without changing player state",function()
    for seed=1,12 do
        local k,s,p=fixture(); p.mode="balanced"; s.position=point((seed%8+1)/10)
        for id=1,12 do
            add(k,s,id,((id*13+seed*7)%80+10)/100,((id%3)*30+10)/100,id%4==0)
            if id%3==0 then s.quests[id]=nil end
        end
        local plan=Q.Planner.Build(k,s,p)
        assert(#plan.actions<=12); assert(not plan.actions[1].forecast)
        local seen={}
        for _,node in ipairs(plan.actions) do
            assert(not seen[node.key]); seen[node.key]=true
            if node.forecast and node.action=="turnin" then assert(seen[node.id .. ":objective"]) end
            if node.forecast and node.action=="objective" then assert(seen[node.id .. ":accept"]) end
        end
        Eq(next(s.completed),nil)
        assert(plan.trip.score<=plan.trip.baselineScore+math.max(2,plan.trip.baselineScore*.02))
    end
end)

Test("pickup batch precedes field work and forecast never unlocks real prerequisites",function()
    local k,s,p=fixture(); p.mode="balanced"
    add(k,s,1,.7,.4,false); add(k,s,2,.71,.4,false)
    s.quests={}; s.position=point(.4)
    k.cache[3]={preAll={1},pickupLocations={point(.4)},minLevel=1}
    k.index[1411][3]=3
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].action,"accept"); Eq(plan.actions[2].action,"accept")
    for id=1,2 do
        assert(index(plan,id,"accept")<index(plan,id,"objective"))
        Eq(index(plan,id,"turnin"),nil) -- New quest objectives are not yet confirmed by the journal.
        Eq(plan.actions[index(plan,id,"objective")].forecast,true)
    end
    Eq(plan.statuses[3].status,"blocked"); Eq(index(plan,3,"accept"),nil)
    Eq(next(s.completed),nil); Eq(next(s.quests),nil)
    assert(pcall(Q.Util.JSON,plan)) -- No self-referencing itinerary escapes.
end)

Test("one live waypoint never completes two unfinished objective groups in the forecast",function()
    local k,s,p=fixture(); add(k,s,1,.6,.4,false)
    s.quests[1].location=point(.6)
    s.quests[1].objectives={{type="monster",text="Alpha",finished=false},{type="monster",text="Beta",finished=false}}
    local plan=Q.Planner.Build(k,s,p)
    Eq(#plan.actions,1); Eq(plan.actions[1].cycleKnown,false)
    s.quests[1].objectives[2].finished=true
    plan=Q.Planner.Build(k,s,p)
    Eq(index(plan,1,"turnin"),2); Eq(plan.actions[1].cycleKnown,true)
end)

Test("missing coordinates never fabricate a future turn-in and skip keeps blockers",function()
    local k,s,p=fixture()
    add(k,s,1,.7,nil,false); add(k,s,2,.8,.4,false)
    p.deferred[2]={reason="manual"}
    local plan=Q.Planner.Build(k,s,p)
    Eq(#plan.actions,1); Eq(plan.actions[1].id,1); Eq(index(plan,1,"turnin"),nil)
    Eq(s.completed[2],nil)
end)

Test("out-of-order play replaces forecasts with real progress without stale turn-in",function()
    local k,s,p=fixture()
    add(k,s,1,.65,.4,false); add(k,s,2,.66,.4,false)
    local plan=Q.Planner.Build(k,s,p)
    s.quests[2]=nil; s.completed[2]=true; s.quests[1].ready=true
    plan=Q.Planner.Build(k,s,p,plan)
    Eq(#plan.actions,1); Eq(plan.actions[1].id,1); Eq(plan.actions[1].action,"turnin")
    Eq(plan.actions[1].forecast,nil)
end)

Test("ready known hearth is used at most once and never guessed or awaited",function()
    local k,s,p=fixture()
    s.position=point(.9); add(k,s,1,.94,.05,false); add(k,s,2,.95,.06,false)
    s.hearth={ready=true,position=point(.05),name="Inn",seconds=30}
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].action,"objective")
    local count=0
    for _,node in ipairs(plan.actions) do if node.viaHearth then count=count+1; Eq(node.action,"turnin") end end
    Eq(count,1)
    s.hearth.ready=false; plan=Q.Planner.Build(k,s,p)
    for _,node in ipairs(plan.actions) do Eq(node.viaHearth,nil) end
    s.hearth={ready=true,name="Unknown",seconds=30}; plan=Q.Planner.Build(k,s,p)
    for _,node in ipairs(plan.actions) do Eq(node.viaHearth,nil) end
end)

Test("pinned next action survives trip optimization and work is frame-yielded",function()
    local k,s,p=fixture()
    add(k,s,1,.4,.4,true); add(k,s,2,.65,.4,false); p.pinned=1
    local yields=0
    local plan=Q.Planner.Build(k,s,p,nil,function() yields=yields+1 end)
    Eq(plan.actions[1].id,1); assert(yields>10)
end)

Test("nearby accepted objective survives a full outing and stale distant first step",function()
    local k,s,p=fixture(); p.mode="balanced"
    add(k,s,1,.1,.3,false); add(k,s,2,.52,.9,false)
    for id=3,10 do add(k,s,id,.3,.3,true) end
    local previous={actions={{key="1:objective"}}}
    local plan=Q.Planner.Build(k,s,p,previous)
    Eq(plan.actions[1].id,2); Eq(plan.actions[1].action,"objective")
    Eq(s.quests[2].ready,false); Eq(s.completed[2],nil)
    p.pinned=1
    Eq(Q.Planner.Build(k,s,p,plan).actions[1].id,1)
end)

Test("nearby low XP journal work is not dropped by the twelve-task shortlist",function()
    local k,s,p=fixture()
    add(k,s,1,.5,.9,false); k.cache[1].xp=1
    for id=2,20 do add(k,s,id,.7+id*.005,.9,false); k.cache[id].xp=50000 end
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].id,1); assert(#plan.actions<=12)
    s.quests[1]=nil;s.completed[1]=true
    plan=Q.Planner.Build(k,s,p,plan)
    assert(plan.actions[1].id~=1);Eq(index(plan,1,"objective"),nil)
end)

Test("nearby preference never promotes a forecast, deferred task or unknown-distance objective",function()
    local k,s,p=fixture();p.mode="balanced"
    add(k,s,1,.5,.9,false);s.quests[1]=nil
    add(k,s,2,.8,.9,false)
    local plan=Q.Planner.Build(k,s,p)
    for _,task in ipairs(plan.actions) do if task.id==1 then assert(not task.nearPlayer) end end
    s.quests[1]={ready=false,objectives={{finished=false}}};p.deferred[1]={reason="manual"}
    plan=Q.Planner.Build(k,s,p);Eq(index(plan,1,"objective"),nil)
    p.deferred[1]=nil;s.position=nil
    plan=Q.Planner.Build(k,s,p)
    for _,task in ipairs(plan.actions) do assert(not task.nearPlayer) end
end)

Test("indoor and ambiguous objectives with valid coordinates stay plannable without local priority",function()
    local k,s,p=fixture();add(k,s,1,.5,.9,false)
    s.inInstance=true
    local plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].id,1);Eq(plan.actions[1].nearPlayer,nil)
    s.inInstance=false
    local locations=k.Locations
    function k:Locations(id,action,snapshot,pref)
        local points=locations(self,id,action,snapshot,pref)
        return points,true
    end
    plan=Q.Planner.Build(k,s,p)
    Eq(plan.actions[1].id,1);Eq(plan.actions[1].nearPlayer,nil)
end)

Test("entering nearby range is detected for multiple spawn points and below-shortlist quests",function()
    local k,s,p=fixture()
    s.position=point(.4)
    add(k,s,1,.5,.9,false);k.cache[1].xp=1
    k.cache[1].locations[#k.cache[1].locations+1]=point(.7)
    for id=2,20 do add(k,s,id,.8+id*.004,.9,false);k.cache[id].xp=50000 end
    local plan=Q.Planner.Build(k,s,p)
    Eq(index(plan,1,"objective"),nil)
    Eq(Q.Planner.NearbyChanged(plan,point(.4)),false)
    Eq(Q.Planner.NearbyChanged(plan,point(.69)),true)
    Eq(Q.Planner.NearbyChanged(plan,{mapID=999,x=.69,y=.5}),false)
    assert(pcall(Q.Util.JSON,plan))
end)

Test("hearth evidence is character and build scoped and cooldown item combat gated",function()
    local oldName,oldCooldown,oldCount,oldCombat=GetBindLocation,GetItemCooldown,GetItemCount,InCombatLockdown
    local ok,err=pcall(function()
        GetBindLocation=function() return "Inn" end
        GetItemCooldown=function() return 0,0,1 end
        GetItemCount=function() return 1 end
        local state=Q.State.New({},"home"); local g=Q.GameAdapter.New(state)
        Eq(g:Hearth(),nil); g:RememberHearth(); Eq(g:Hearth().ready,true)
        local reloaded=Q.GameAdapter.New(Q.State.New(state.root,"home")); Eq(reloaded:Hearth().ready,true)
        Eq(Q.GameAdapter.New(Q.State.New(state.root,"other")):Hearth(),nil)
        GetItemCooldown=function() return 1,3600,1 end; Eq(g:Hearth().ready,false)
        GetItemCooldown=function() return 0,0,1 end
        InCombatLockdown=function() return true end; Eq(g:Hearth().ready,false); InCombatLockdown=oldCombat
        GetItemCount=function() return 0 end; Eq(g:Hearth().ready,false)
        GetBindLocation=function() return "Other" end; Eq(g:Hearth(),nil)
        GetBindLocation=function() return "Inn" end; state.char.hearth.build="old"; Eq(g:Hearth(),nil)
    end)
    GetBindLocation,GetItemCooldown,GetItemCount,InCombatLockdown=oldName,oldCooldown,oldCount,oldCombat
    assert(ok,err)
end)
