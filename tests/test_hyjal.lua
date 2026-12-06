local _,Q=...
local H,U=Q.Hyjal,Q.Util
local function fixture()
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local st=Q.State.New({},"hyjal-test")
    local s={level=60,classID=7,raceID=6,faction="Horde",quests={},completed={},offered={},items={},historyKnown=true,
        position={mapID=2482,x=.7,y=.5},locale="ruRU"}
    for _,id in ipairs({93197,93406,93269,90647,93848,92169}) do
        k.cache[id]={id=id,name="Задание "..id,minLevel=54,starters={{100}},finishers={{200}},targets={},
            pickupLocations={{mapID=2482,x=.7,y=.5}},locations={{mapID=1452,x=.6,y=.7}},turninLocations={{mapID=1452,x=.61,y=.38}}}
    end
    k.cache[93406].preAll={93197};k.cache[93269].preAll={93406}
    k.Givers=function(_,group) return {{entity="Npc",entityID=group[1][1],mapID=1452,x=.61,y=.38}} end
    k.Read=function(_,kind,id,field) if kind=="Npc" and field=="name" then return "NPC "..id end end
    return k,s,st.char.preferences
end
Test("Hyjal postal route follows real acceptance objective and turn-in without inventing completion",function()
    local k,s,p=fixture()
    for _,id in ipairs({93197,93406,93269}) do
        local r=H.Route(93269,k,s,p);Eq(r.task.id,id);Eq(r.task.action,"accept")
        s.quests[id]={ready=false,objectives={{text="Цель: 0/1",type="event",finished=false}}}
        r=H.Route(93269,k,s,p);Eq(r.task.id,id);Eq(r.task.action,"objective");Eq(s.completed[id],nil)
        if id~=93406 then
            Eq(r.task.location.mapID,1452);Eq(Q.Guide.ActionNPC(r.task,k,s,p).id,200)
            Eq(Q.Guide.PreviewNPCs(r.task,k,s,p)[1].id,200)
        end
        s.quests[id].ready=true;r=H.Route(93269,k,s,p);Eq(r.task.action,"turnin");Eq(s.completed[id],nil)
        s.quests[id]=nil;s.completed[id]=true
    end
    Eq(H.Route(93269,k,s,p).done,true);Eq(H.Route(93269,k,s,p).task,nil)
end)
Test("Hyjal full dependency display preserves AND branches but live progress does not revisit ancestors",function()
    local k,s,p=fixture();k.cache[93848].preAll={93269,90647}
    local rows=H.Sequence(93848,k,s,p,true);Eq(#rows,5)
    k.cache[90647].raceMask=77
    Eq(H.Route(93848,k,s,p).task.id,93197) -- future race metadata does not hide early work
    for _,id in ipairs({93197,93406,93269}) do s.completed[id]=true end
    Eq(H.Route(93848,k,s,p).task,nil) -- actual current restriction is enforced
    s.offered[90647]=true;Eq(H.Route(93848,k,s,p).task.id,90647)
    s.offered={};s.completed={};s.quests[93848]={ready=false,objectives={}}
    local r=H.Route(93848,k,s,p);Eq(r.task.id,93848);Eq(#r.rows,1)
    Eq(#H.Sequence(93848,k,s,p,true),5)
end)
Test("Hyjal gates unknown history level pauses failures and malformed chains",function()
    local k,s,p=fixture();s.level=50;Eq(H.Route(93269,k,s,p).task,nil)
    s.level=60;s.historyKnown=false;Eq(H.Route(93269,k,s,p).task,nil)
    s.historyKnown=true;p.excluded[93197]=true;Eq(H.Route(93269,k,s,p).task,nil)
    p.excluded={};p.deferred[93197]={reason="manual"};Eq(H.Route(93269,k,s,p).task,nil)
    p.deferred={};s.quests[93197]={failed=true};Eq(H.Route(93269,k,s,p).task,nil)
    s.quests={};k.cache[93197].preAll={93269};Eq(H.Route(93269,k,s,p).issue,"cycle")
    Eq(H.Route(9999999,k,s,p),nil)
end)
Test("Hyjal delivery actor retires on new targets ready failed or removed quest and never marks an object",function()
    local k,s,p=fixture();local task={id=93197,action="objective"}
    s.quests[93197]={ready=false,objectives={}}
    Eq(H.Actor(task,k,s).id,200)
    s.quests[93197].ready=true;Eq(H.Actor(task,k,s),nil)
    s.quests[93197].ready=false;s.quests[93197].failed=true;Eq(H.Actor(task,k,s),nil)
    s.quests[93197].failed=false;k.cache[93197].targets={{ {300} }};Eq(H.Actor(task,k,s),nil)
    k.cache[93197].targets={};k.cache[93197].finishers={{},{200}};Eq(H.Actor(task,k,s),nil)
    s.quests={};Eq(H.Actor(task,k,s),nil)
end)
Test("Hyjal missing coordinates are explained without borrowing the pickup and missing facts remain unknown",function()
    local k,s,p=fixture();s.quests[93406]={ready=false,objectives={{text="Посылки 0/4",finished=false}}}
    k.Locations=function() return {} end
    local r=H.Route(93269,k,s,p);Eq(r.task.id,93406);Eq(r.task.location,nil)
    assert(r.task.instruction:find("Точная точка не подтверждена",1,true))
    k.cache[93269]=nil;s.quests={};r=H.Route(93269,k,s,p);Eq(r.issue,"missing");Eq(r.task,nil)
end)
Test("Hyjal search is Russian case insensitive and quest text cannot introduce links",function()
    local k,s,p=fixture();k.cache[93197].name="Почта Себелии"
    local rows=H.Catalog(k,s,p,false,"ПОЧТА СЕБЕЛИИ",false);Eq(#rows,1);Eq(rows[1].id,93197)
    s.completed[93197]=true;Eq(#H.Catalog(k,s,p,false,"почта себелии",true),0)
    local text=H.Text("5 |4мех:меха:мехов; |Hfake|hClick|h")
    assert(text:find("5 мехов",1,true));assert(not text:find("|4",1,true));assert(text:find("||Hfake",1,true))
end)
Test("Hyjal repeatables can be followed again and saved dependencies survive initialization without provider",function()
    local k,s,p=fixture();k.cache[93197].repeatable=true;s.completed[93197]=true;s.offered[93197]=true
    local r=H.Route(93197,k,s,p);assert(not r.done);Eq(r.task.action,"accept")
    local old=Q.knowledge;Q.knowledge=nil
    local state=Q.State.New({},"hyjal-save");state.char.journey={kind="hyjal",id=96209}
    local rebuilt=Q.State.New(state.root,"hyjal-save")
    assert(rebuilt.char.journey and rebuilt.char.journey.id==96209)
    assert(Q.Journeys.Valid({kind="hyjal",id=96209}));assert(not Q.Journeys.Valid({kind="hyjal",id=9999999}))
    Q.knowledge=old
end)

Test("Hyjal disputed race metadata guides to verification without bypassing other requirements",function()
    local k,s,p=fixture()
    for _,id in ipairs({92612,96930,92171,90647}) do
        local f=Q.Util.Copy(k.cache[93197]);f.id=id;f.raceMask=4294967373;k.cache[id]=f
        local r=H.Route(id,k,s,p)
        assert(r.task and r.task.action=="accept" and r.task.verifyAtNPC)
        assert(Q.Util.Location(r.task.location));Eq(f.raceMask,4294967373)
        Eq(Q.Availability.Evaluate(id,f,s,p).status,"blocked") -- ambient planner unchanged
        f.minLevel=61;Eq(H.Route(id,k,s,p).task,nil);f.minLevel=54
        f.classMask=1;Eq(H.Route(id,k,s,p).task,nil);f.classMask=nil
        f.preAll={93406};Eq(H.Availability(id,f,s,p).status,"blocked");f.preAll=nil
        f.minRep={576,3000};s.reputations={[576]=0};Eq(H.Route(id,k,s,p).task,nil);f.minRep=nil
        p.deferred[id]={reason="manual"};Eq(H.Route(id,k,s,p).task,nil);p.deferred[id]=nil
        p.excluded[id]=true;Eq(H.Route(id,k,s,p).task,nil);p.excluded[id]=nil
        s.historyKnown=false;Eq(H.Route(id,k,s,p).task,nil);s.historyKnown=true
        f.raceMask=77;Eq(H.Route(id,k,s,p).task,nil) -- new/other provider mask is not silently overridden
        f.raceMask=0;assert(not H.Route(id,k,s,p).task.verifyAtNPC)
    end
    k.cache[93197].raceMask=4294967373;Eq(H.Route(93197,k,s,p).task,nil) -- no wildcard override
end)

Test("Hyjal explicit dialog offer confirms only its quest and never fakes prerequisite completion",function()
    local k,s,p=fixture();local f=Q.Util.Copy(k.cache[93197]);f.id=92612;f.raceMask=4294967373;f.preAll={93197};k.cache[92612]=f
    s.dialogOffers={[92612]=true,[999999]=true}
    local before=Q.Util.JSON(s)
    local r=H.Route(92612,k,s,p);Eq(r.task.id,92612);Eq(r.task.action,"accept");assert(not r.task.verifyAtNPC)
    Eq(r.current.status.status,"available");Eq(#H.Sequence(92612,k,s,p,true),2)
    Eq(s.completed[93197],nil);Eq(Q.Util.JSON(s),before)
    Eq(Q.Availability.Evaluate(92612,f,s,p).status,"blocked")
    p.deferred[92612]={reason="manual"};Eq(H.Route(92612,k,s,p).task,nil);p.deferred={}
    p.excluded[92612]=true;Eq(H.Route(92612,k,s,p).task,nil);p.excluded={}
    s.dialogOffers={};Eq(H.Route(92612,k,s,p).task.id,93197)
    s.completed[93197]=true;assert(H.Route(92612,k,s,p).task.verifyAtNPC)
    s.quests[92612]={ready=false,objectives={}};Eq(H.Route(92612,k,s,p).task.action,"objective")
    s.quests[92612].ready=true;Eq(H.Route(92612,k,s,p).task.action,"turnin")
    s.quests[92612]=nil;s.completed[92612]=true;assert(H.Route(92612,k,s,p).done)
end)
