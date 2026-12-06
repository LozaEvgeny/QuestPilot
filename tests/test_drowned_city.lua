local _,Q=...
local function fixture()
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local s={level=34,classID=7,raceID=6,faction="Horde",locale="ruRU",quests={},completed={},items={},historyKnown=true,
        position={mapID=1434,x=.32,y=.28}}
    return k,s,Q.State.New({},"drowned-tests").char.preferences
end
local function active(s,id,ready) s.quests[id]={title="Live " .. id,ready=ready==true,objectives={}} end
local function row(r,id)
    for _,p in ipairs(r.catalog) do if p.id==id then return p end end
    error("missing row " .. id)
end

Test("Drowned City has five Horde preparations without provider, with one post-run reward chain",function()
    local k,s,p=fixture();local r=Q.Journeys.Dungeon("drowned",k,s,p)
    Eq(#r.catalog,5);Eq(r.checklist.outside,5);Eq(r.checklist.missing,5)
    Eq(row(r,96078).task.id,629);Eq(row(r,95776).task.id,629)
    s.completed={[629]=true,[95748]=true,[95770]=true,[95773]=true}
    for _,id in ipairs({95775,95776,96774,95789,95791}) do active(s,id) end
    r=Q.Journeys.Dungeon("drowned",k,s,p)
    Eq(r.checklist.collected,5);Eq(r.checklist.missing,0);Eq(r.task.dungeonEntry,true)
    Eq(r.task.location.mapID,1434);Eq(r.task.location.x,.214)
    Eq(s.quests[96078],nil);Eq(s.completed[96078],nil)
end)

Test("Drowned City handles both Brinescale prerequisites, live continuation and explicit pauses",function()
    local k,s,p=fixture()
    s.completed={[629]=true,[95748]=true,[95773]=true}
    Eq(Q.Journeys.Quest(95776,k,s,p,nil,true).task.id,95770)
    s.completed[95773]=nil;s.completed[95770]=true
    Eq(Q.Journeys.Quest(95776,k,s,p,nil,true).task.id,95773)
    s.completed={};active(s,95776)
    local t=Q.Journeys.Quest(95776,k,s,p,nil,true).task
    Eq(t.id,95776);Eq(t.indoor,true);Eq(t.location,nil)
    p.deferred[95776]={reason="manual"};Eq(Q.Journeys.Quest(95776,k,s,p,nil,true).task,nil)
    p.deferred={};p.excluded[95776]=true;Eq(Q.Journeys.Quest(95776,k,s,p,nil,true).task,nil)
    p.excluded={};s.quests={};p.deferred[95748]={reason="manual"}
    Eq(Q.Journeys.Quest(95776,k,s,p,nil,true).task,nil)
end)

Test("Drowned City gates levels and faction while retaining both neutral Krazek quests",function()
    local k,s,p=fixture();s.level=29
    Eq(Q.Journeys.Quest(96078,k,s,p,nil,true).task,nil)
    s.level=30;assert(Q.Journeys.Quest(96078,k,s,p,nil,true).task)
    Eq(Q.Journeys.Quest(95789,k,s,p,nil,true).task,nil)
    Eq(Q.Journeys.Quest(95791,k,s,p,nil,true).task,nil)
    s.level=34;s.faction="Alliance";s.raceID=1
    local r=Q.Journeys.Dungeon("drowned",k,s,p)
    Eq(r.guide,nil);Eq(#r.catalog,2)
    assert(row(r,95789).task and row(r,95791).task)
    Eq(Q.Journeys.Quest(96078,k,s,p,nil,true).task,nil)
end)

Test("Drowned City recognizes the actual instance, finishes inside before external hand-ins",function()
    local k,s,p=fixture()
    for _,id in ipairs({95775,95776,96774,95789,95791}) do active(s,id) end
    s.inInstance=true;s.instanceID=2970
    local r=Q.Journeys.Dungeon("drowned",k,s,p)
    assert(r.task.indoor and not r.task.location and not r.task.dungeonEntry)
    active(s,95775,true)
    r=Q.Journeys.Dungeon("drowned",k,s,p,nil,nil,96078)
    assert(r.task.indoor and r.task.id~=95775,"focused hand-in pulled player out early")
    s.instanceID=2999
    s.quests={};active(s,95789)
    r=Q.Journeys.Dungeon("drowned",k,s,p,{95789})
    Eq(r.task.dungeonEntry,true)
    s.inInstance=false;s.instanceID=0
    s.quests={};s.completed={[95775]=true}
    local t=Q.Journeys.Quest(96078,k,s,p,nil,true).task
    Eq(t.id,96078);Eq(t.action,"accept");Eq(t.location.entityID,2519)
    active(s,96078)
    t=Q.Journeys.Quest(96078,k,s,p,nil,true).task
    Eq(t.action,"objective");Eq(t.location.mapID,1411);Eq(t.location.entityID,3188)
    active(s,96078,true)
    t=Q.Journeys.Quest(96078,k,s,p,nil,true).task
    Eq(t.action,"turnin");Eq(t.location.entityID,3188)
    s.quests={};s.completed[96078]=true
    Eq(Q.Journeys.Quest(96078,k,s,p,nil,true).done,true)
end)
