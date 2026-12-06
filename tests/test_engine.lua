local _,Q=...
local U=Q.Util
local function snapshot()
    return {quests={},completed={},historyKnown=true,offered={},level=10,classID=7,raceID=2,faction="Horde",
        position={mapID=1411,x=0.5,y=0.5},build="1.60.1.69977",revision=1,items={},spells={},reputations={},skills={}}
end
local function state() return Q.State.New({},"test") end
local function knowledge(facts)
    local k=Q.Knowledge.New(); k.ready=true; k.areaIndex={}
    for id,f in pairs(facts or {}) do k.cache[id]=f; k.ids[#k.ids+1]=id end
    k.index[1411]=U.Keys(facts or {})
    return k
end
local function fact(x,extra)
    local f={name="Quest",minLevel=1,confidence="transferred",locations={{mapID=1411,x=x or .5,y=.5}},pickupLocations={{mapID=1411,x=x or .5,y=.5}}}
    for k,v in pairs(extra or {}) do f[k]=v end
    return f
end
local function run(k,s,st,old) return Q.Planner.Build(k,s,st.char.preferences,old) end

Test("manual defer never completes or unlocks chain",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact(.51),[2]=fact(.52,{preAll={1}}),[3]=fact(.53)})
    assert(st:Change("defer",1,"unavailable"))
    local p=run(k,s,st)
    Eq(p.statuses[1].status,"deferred"); Eq(p.statuses[2].status,"blocked"); Eq(p.actions[1].id,3)
    Eq(st.char.completed[1],nil); Eq(s.completed[1],nil)
end)
Test("blocked pin keeps independent goals",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact(.51,{minLevel=90}),[2]=fact(.6)})
    st:Change("pin",1); local p=run(k,s,st)
    Eq(p.actions[1].id,2); Eq(p.warnings[1],"pinnedBlocked")
end)
Test("OR chain expands one branch and stops after an alternative is done",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact(.51),[2]=fact(.6),[3]=fact(.7,{preAny={1,2}})})
    k.index={}; st:Change("pin",3); st:Change("defer",1,"unavailable")
    local p=run(k,s,st); Eq(p.actions[1].id,2); Eq(p.statuses[1],nil)
    s.completed[2]=true; p=run(k,s,st); Eq(p.actions[1].id,3)
    for _,task in ipairs(p.actions) do Eq(task.id,3) end
end)
Test("missing prerequisites are planned before chosen chain",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact(.51),[2]=fact(.52,{preAll={1}})})
    k.index={}; st:Change("pin",2); local p=run(k,s,st)
    Eq(p.actions[1].id,1); Eq(p.statuses[2].status,"blocked")
    s.completed[1]=true; p=run(k,s,st); Eq(p.actions[1].id,2)
end)
Test("out of order and after-dungeon snapshot replaces route",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact(.51),[2]=fact(.7)})
    s.quests[1]={title="A",ready=false,objectives={}}; s.quests[2]={title="B",ready=false,objectives={}}
    local p=run(k,s,st); s.quests[1]=nil; s.completed[1]=true; s.quests[2].ready=true; s.level=12
    p=run(k,s,st,p); Eq(#p.actions,1); Eq(p.actions[1].id,2); Eq(p.actions[1].action,"turnin")
end)
Test("journal mode never proposes new quests",function()
    local st,s=state(),snapshot(); st:Change("option","mode","journal")
    s.quests[5]={title="Existing",objectives={}}
    local p=run(knowledge({[6]=fact()}),s,st); Eq(#p.actions,1); Eq(p.actions[1].id,5)
end)
Test("missing provider retains live journal navigation",function()
    local st,s=state(),snapshot(); local k=knowledge(); k:Connect(nil)
    s.quests[8]={title="Русское имя",location={mapID=1411,x=.7,y=.7},objectives={}}
    local p=run(k,s,st); Eq(p.actions[1].title,"Русское имя"); Eq(p.actions[1].source,"client")
end)
Test("new race and missing history stay unknown",function()
    local st,s=state(),snapshot(); s.raceID=91
    Eq(Q.Availability.Evaluate(1,fact(.5,{raceMask=511}),s,st.char.preferences).status,"unknown")
    s.historyKnown=false
    Eq(Q.Availability.Evaluate(2,fact(),s,st.char.preferences).status,"unknown")
    s.offered[2]=true; Eq(Q.Availability.Evaluate(2,fact(),s,st.char.preferences).status,"available")
end)
Test("live accepted state beats wrong database constraints",function()
    local st,s=state(),snapshot(); s.quests[1]={ready=true}
    Eq(Q.Availability.Evaluate(1,fact(.5,{minLevel=90}),s,st.char.preferences).status,"ready")
end)
Test("AND OR and negative active prerequisites",function()
    local st,s=state(),snapshot(); local p=st.char.preferences
    s.completed[1]=true
    Eq(Q.Availability.Evaluate(5,fact(.5,{preAll={1,2}}),s,p).status,"blocked")
    Eq(Q.Availability.Evaluate(5,fact(.5,{preAny={1,2}}),s,p).status,"candidate")
    s.quests[3]={}
    Eq(Q.Availability.Evaluate(5,fact(.5,{preAll={-3}}),s,p).status,"candidate")
    Eq(Q.Availability.Evaluate(5,fact(.5,{preAny={-3}}),s,p).status,"candidate")
end)
Test("exclusive branch, item, skill, reputation gates",function()
    local st,s=state(),snapshot(); local p=st.char.preferences
    s.completed[2]=true; Eq(Q.Availability.Evaluate(1,fact(.5,{exclusive={2}}),s,p).status,"blocked")
    Eq(Q.Availability.Evaluate(1,fact(.5,{requiredItems={10}}),s,p).status,"unknown")
    s.items[10]=0; Eq(Q.Availability.Evaluate(1,fact(.5,{requiredItems={10}}),s,p).status,"blocked")
    s.items[10]=1; Eq(Q.Availability.Evaluate(1,fact(.5,{requiredItems={10}}),s,p).status,"candidate")
    s.skills[10]=10; Eq(Q.Availability.Evaluate(1,fact(.5,{skill={10,20}}),s,p).status,"blocked")
    s.reputations[20]=300; Eq(Q.Availability.Evaluate(1,fact(.5,{minRep={20,400}}),s,p).status,"blocked")
end)
Test("repeatable completion is not terminal",function()
    local st,s=state(),snapshot(); s.completed[1]=true
    Eq(Q.Availability.Evaluate(1,fact(.5,{repeatable=true}),s,st.char.preferences).status,"candidate")
end)
Test("undo and per-character persistence",function()
    local root={}; local a=Q.State.New(root,"a"); a:Change("defer",1,"wrongPoint"); a:Change("pin",2)
    local again=Q.State.New(root,"a"); Eq(again.char.preferences.pinned,2); assert(again:Undo()); Eq(again.char.preferences.pinned,false)
    Eq(Q.State.New(root,"b").char.preferences.deferred[1],nil)
    Eq(Q.State.New({schema=99},"x"),nil)
end)
Test("selection, restore and bounded undo",function()
    local st=state(); assert(not st:Change("defer",1,"evil")); assert(not st:Change("pin",-1))
    st:Change("defer",1,"manual"); st:Change("restore",1); Eq(st.char.preferences.deferred[1],nil)
    for i=1,30 do st:Change("exclude",i) end
    Eq(#st.char.history,20); st:Change("all"); Eq(next(st.char.preferences.excluded),nil)
end)
Test("nearby goal clustering reduces returning across zone",function()
    local st,s=state(),snapshot(); st:Change("option","mode","journal")
    local k=knowledge({[1]=fact(.51),[2]=fact(.52),[3]=fact(.95)})
    for id=1,3 do s.quests[id]={title=tostring(id),objectives={}} end
    local p=run(k,s,st); Eq(p.actions[1].id,1); Eq(p.actions[2].id,2); Eq(p.actions[3].id,3)
    assert(#p.actions[1].cluster>=1)
end)
Test("hysteresis keeps nearly equal current target",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact(.52),[2]=fact(.521)})
    local previous={actions={{key="2:accept"}}}; Eq(run(k,s,st,previous).actions[1].id,2)
end)
Test("provider support mapping is parsed, never executed",function()
    local map=U.NumberMap("return { -- hello\n [14] = 1411, [15]=1413, }")
    Eq(map[14],1411); Eq(map[15],1413)
    Eq(U.NumberMap("return { [14]= (function() error('run') end)() }"),nil)
    Eq(U.NumberMap("return {[14]=1411}; EVIL=true"),nil); Eq(_G.EVIL,nil)
end)
Test("transit graph excludes unknown flights and unverified paths",function()
    local graph={edges={{from="A",to="B",seconds=10,verified=true,flightID=1},{from="A",to="B",seconds=1}}}
    Eq(Q.Navigation.Path(graph,"A","B",{flights={}}),nil)
    local route,seconds=Q.Navigation.Path(graph,"A","B",{flights={[1]=true}}); Eq(seconds,10); Eq(#route,1)
end)
Test("dungeon checklist and manual stages need no player coordinates",function()
    local st,s=state(),snapshot(); local k=knowledge({[1]=fact()}); k.areaIndex[2437]={1}
    s.position=nil; s.quests[1]={title="Dungeon quest",objectives={{text="Find object",finished=false}}}
    local stages=Q.Dungeons:Stages("rfc",k,s,st.char.preferences)
    -- RFC now also has a small built-in pickup list, independent of this fake provider.
    assert(#stages>=1); Eq(stages[1].id,1); Eq(stages[1].text,"Find object")
    local c=Q.Dungeons:Checklist("rfc",k,s,st.char.preferences); Eq(#c.remaining,1)
end)
Test("observations deduplicate and do not export character identity",function()
    local st,s=state(),snapshot(); local o=Q.Observations.New(st)
    o:Record("accepted",1,s,{npcID=123}); o:Record("accepted",1,s,{npcID=123}); Eq(#st.char.observations,1)
    local exported=o:Export(); assert(exported:find('"position"')); assert(not exported:find('Player%-TEST'))
    st.char.preferences.record=false; o:Record("turnedIn",1,s,{}); Eq(#st.char.observations,1)
end)
Test("JSON escapes, rejects cycles and non-finite values",function()
    Eq(U.JSON({a='a"b\n'}),'{"a":"a\\"b\\n"}')
    local c={}; c.x=c; assert(not pcall(U.JSON,c))
    assert(not pcall(U.JSON,0/0))
end)
Test("automation is opt-in and refuses rewards branches costs combat",function()
    local st=state(); local p=st.char.preferences; local plan={actions={{id=1,action="turnin"},{id=1,action="accept"}}}
    local f={safeAccept=true,safeTurnin=true,confidence="verified",build="test"}
    local ctx={complete=true,choices=0,costs=0,build="test",offered=true}
    assert(not Q.Automation.Allowed("turnin",1,p,plan,f,ctx))
    p.autoTurnin=true; assert(Q.Automation.Allowed("turnin",1,p,plan,f,ctx))
    for key,value in pairs({choices=1,costs=1,combat=true,modifier=true}) do
        local c=U.Copy(ctx); c[key]=value; assert(not Q.Automation.Allowed("turnin",1,p,plan,f,c))
    end
    p.autoAccept=true; f.exclusive={2}; assert(not Q.Automation.Allowed("accept",1,p,plan,f,ctx))
    f.exclusive={}; f.build="old"; assert(not Q.Automation.Allowed("accept",1,p,plan,f,ctx))
end)
