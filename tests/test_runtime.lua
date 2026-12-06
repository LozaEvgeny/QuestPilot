local _,Q=...

Test("walking a short distance into quest range schedules a plan even after stopping",function()
    Q:Initialize()
    local saved={}
    for _,key in ipairs({"plan","game","snapshot","pending","job","jobGeneration","generation","lastPosition",
        "elapsed","mapElapsed","movementPending","hearthReady","RequestPlan"}) do saved[key]=Q[key] end
    local size=C_Map.GetMapWorldSize
    local from={mapID=1428,x=.5-90/6000,y=.5}
    local to={mapID=1428,x=.5-10/6000,y=.5}
    local ok,err=pcall(function()
        C_Map.GetMapWorldSize=function() return 6000,4000 end
        Q.plan={actions={},proximity={{locations={{mapID=1428,x=.5,y=.5}},near=false}}}
        Q.game=setmetatable({Position=function() return to end,Hearth=function() return nil end},{__index=saved.game})
        Q.lastPosition=from;Q.pending=nil;Q.job=nil;Q.jobGeneration=nil;Q.movementPending=nil;Q.hearthReady=false
        Q.elapsed=-100;Q.mapElapsed=0
        local requested={}
        Q.RequestPlan=function(_,reason) requested[#requested+1]=reason end
        Q:Tick(2)
        Eq(requested[#requested],"movement");Eq(Q.lastPosition,to)
        Q.plan.proximity[1].near=true
        local count=#requested;Q:Tick(2);Eq(#requested,count)
    end)
    C_Map.GetMapWorldSize=size
    for _,key in ipairs({"plan","game","snapshot","pending","job","jobGeneration","generation","lastPosition",
        "elapsed","mapElapsed","movementPending","hearthReady","RequestPlan"}) do Q[key]=saved[key] end
    assert(ok,err)
end)
Test("real module order initializes UI and frame-budgeted fallback plan",function()
    Q:Initialize()
    for i=1,150 do TEST_TIME=TEST_TIME+.016; Q:Tick(.016) end
    assert(Q.plan); Eq(Q.knowledge.problem,"providerMissing"); Eq(#Q.errors,0)
    for _,tab in ipairs({"route","journal","class","dungeons","problems"}) do Q.UI.tab=tab; Q.UI:Refresh() end
    Q.UI:Export(Q.observations:Export(),"test"); Q.UI:Checklist()
    Eq(Q.state.char.preferences.autoAccept,false)
end)
Test("quest events persist confirmed completion only",function()
    Q:Event("QUEST_ACCEPTED",901)
    Eq(Q.state.char.completed[901],nil)
    Q:Event("QUEST_REMOVED",901,false)
    Eq(Q.state.char.completed[901],nil)
    Q:Event("QUEST_TURNED_IN",902,100,0)
    Eq(Q.state.char.completed[902],true)
    Q:Event("PLAYER_LOGOUT"); assert(Q.state.char.lastLogout)
end)
Test("burst invalidates stale plan and publishes latest snapshot",function()
    Q:RequestPlan("first"); TEST_TIME=TEST_TIME+1; Q:Tick(.016)
    Q:Change("option","mode","journal")
    for i=1,100 do TEST_TIME=TEST_TIME+.016; Q:Tick(.016) end
    Eq(Q.plan.revision,Q.snapshot.revision); Eq(Q.pending,nil); Eq(#Q.errors,0)
end)
Test("protected item attributes never change during combat",function()
    local previous=InCombatLockdown
    InCombatLockdown=function() return true end
    Q.UI:Item(); Q.Map:Open({location={mapID=1411,x=.5,y=.5}})
    Q.UI:SetTrackerVisible(false); Eq(Q.UI.tracker:IsShown(),true)
    InCombatLockdown=previous
    Q.UI:ApplyVisibility(); Eq(Q.UI.tracker:IsShown(),false)
    Q.UI:SetTrackerVisible(true)
end)

Test("NPC notice stays separate from route works folded and clears after acceptance or close",function()
    local old=C_GossipInfo; local oldPlan=Q.plan; local compact=Q.state.char.preferences.compact
    C_GossipInfo={GetAvailableQuests=function() return {{questID=99801,title="Follow-up"},{questID=99802,title="Another"}} end}
    Q.state.char.preferences.compact=true; Q.UI:Refresh()
    local generation=Q.generation
    Q:Event("GOSSIP_SHOW")
    Eq(Q.generation,generation); Eq(Q.plan,oldPlan); assert(Q.UI.offers:IsShown())
    assert(Q.UI.offerText:GetText():find("Follow%-up")); Eq(Q.UI.tracker:GetHeight(),36)
    -- The explicit notice-only choice also holds after unrelated background work.
    Eq(next(Q.game:Snapshot().offered),nil)
    Q:RequestPlan("bag-update-with-dialog-open")
    for i=1,100 do TEST_TIME=TEST_TIME+.016; Q:Tick(.016) end
    for _,task in ipairs(Q.plan.actions) do assert(task.id~=99801 and task.id~=99802) end
    assert(Q.UI.offers:IsShown())
    Q:Event("QUEST_ACCEPTED",99801)
    assert(not Q.UI.offerText:GetText():find("Follow%-up")); assert(Q.UI.offers:IsShown())
    Q:Event("GOSSIP_CLOSED"); Eq(Q.UI.offers:IsShown(),false)
    Q:Event("GOSSIP_OPTIONS_REFRESHED"); Eq(Q.UI.offers:IsShown(),false)
    Q:Event("GOSSIP_SHOW"); Q:Event("QUEST_FINISHED"); Eq(Q.UI.offers:IsShown(),false)
    C_GossipInfo=old; Q.state.char.preferences.compact=compact; Q.UI:Refresh()
end)
