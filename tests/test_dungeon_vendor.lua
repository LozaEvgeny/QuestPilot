local _,Q=...
local U=Q.Util
local function fixture(locale)
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    k.cache[97291]={id=97291,name="Unending Torment",minLevel=15,targets={[3]={{281246},{281245},{8923}}}}
    local s={level=18,classID=3,raceID=2,faction="Horde",locale=locale or "ruRU",quests={},completed={},items={},historyKnown=true,
        position={mapID=1458,x=.64,y=.5}}
    local names={ruRU="Ядовитая черепоганка",enUS="Toxic Skullcap",enGB="Toxic Skullcap"}
    s.quests[97291]={title="Unending Torment",ready=false,location={mapID=1458,x=.654,y=.448},objectives={
        {type="item",text="Blisterweed: 1/1",finished=true},
        {type="item",text=(names[s.locale] or "Unknown item")..": 0/1",finished=false,numFulfilled=0,numRequired=1},
        {type="item",text="Essence of Agony: 1/1",finished=true}}}
    return k,s,Q.State.New({},"skullcap-vendor").char.preferences
end

Test("Unending Torment routes the remaining skullcap to its vendor instead of the generic quest pin",function()
    for _,locale in ipairs({"ruRU","enUS","enGB"}) do
        local k,s,p=fixture(locale)
        local before=U.JSON(s)
        local task=Q.Journeys.Quest(97292,k,s,p).task
        Eq(task.id,97291);Eq(task.action,"objective");Eq(task.location.mapID,1458)
        Eq(task.location.entity,"Npc");Eq(task.location.entityID,4554)
        assert(math.abs(task.location.x-.652)<.000001);assert(math.abs(task.location.y-.498)<.000001)
        assert(task.instruction:find("65.2, 49.8",1,true));Eq(s.quests[97291].location.x,.654)
        local npc=Q.Guide.ActionNPC(task,k,s,p)
        Eq(npc.id,4554);Eq(npc.name,locale=="ruRU" and "Шатенн Гризетт" or "Tawny Grisette")
        local plan=Q.Planner.Build(k,s,p,nil,nil,{97291})
        Eq(plan.actions[1].location.entityID,4554)
        local previews=Q.Guide.PreviewTargets(task,k,s,p);Eq(previews[1].id,npc.id)
        local preview=Q.Guide.PreviewDestination(task,4554,k,s,p)
        Eq(preview.location.entityID,4554);Eq(preview.location.x,task.location.x)
        Eq(Q.Guide.RefreshPreviewDestination(preview,task,k,s,p).previewNPC,4554)
        Eq(U.JSON(s),before,"Guidance must not change live quest progress")
        s.quests[97291].objectives[2].finished=true
        Eq(Q.Guide.ActionNPC(task,k,s,p),nil);Eq(#Q.Guide.PreviewNPCs(task,k,s,p),0)
        Eq(Q.Guide.RefreshPreviewDestination(preview,task,k,s,p),nil)
        Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
        plan=Q.Planner.Build(k,s,p,nil,nil,{97291})
        Eq(plan.actions[1].location,s.quests[97291].location)
        s.quests[97291].ready=true
        local turnin=Q.Journeys.Quest(97292,k,s,p).task
        Eq(turnin.action,"turnin");assert(not turnin.location.entityID or turnin.location.entityID~=4554)
        s.quests[97291]=nil;s.completed[97291]=true
        Eq(Q.Journeys.Quest(97292,k,s,p).task.id,97292)
        Eq(Q.Guide.ActionNPC(task,k,s,p),nil)
    end
end)

Test("vendor routing binds by item identity and never by objective order or incomplete counts alone",function()
    local k,s,p=fixture()
    local log=s.quests[97291];local cap=log.objectives[2]
    log.objectives={log.objectives[3],log.objectives[1],cap}
    Eq(Q.Walkthroughs:VendorCurrent(97291,s,k).location.entityID,4554)
    log.objectives[1].finished=false;log.objectives[2].finished=false
    Eq(Q.Journeys.Quest(97292,k,s,p).task.location.entityID,4554)
    cap.finished=true;Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
    cap.finished=false;cap.numFulfilled=1;Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
    cap.numFulfilled=0;cap.finished=nil;Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
    cap.finished=false;cap.type="event";Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
    cap.type="item";log.objectives[#log.objectives+1]=U.Copy(cap)
    Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
    log.objectives={cap};cap.text="Another reagent: 0/1"
    Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
    log.objectives={};Eq(Q.Walkthroughs:VendorCurrent(97291,s,k),nil)
end)

Test("vendor target rejects failed abandoned forecast and unsafe names while honoring the client locale",function()
    local k,s,p=fixture();local task=Q.Journeys.Quest(97292,k,s,p).task
    s.quests[97291].failed=true;Eq(Q.Guide.ActionNPC(task,k,s,p),nil)
    s.quests[97291].failed=nil
    for _,flag in ipairs({"forecast","fromBag","viaHearth","needsSupplies","objectivesCollected","dungeonEntry","dungeonChecklist"}) do
        task[flag]=true;Eq(Q.Walkthroughs:VendorActor(task,k,s),nil);task[flag]=nil
    end
    s.locale="deDE";Eq(Q.Walkthroughs:VendorActor(task,k,s),nil)
    local read=k.Read;local name="Localized vendor"
    k.Read=function(self,kind,id,key) if kind=="Npc" and id==4554 and key=="name" then return name end;return read(self,kind,id,key) end
    Eq(Q.Walkthroughs:VendorActor(task,k,s).name,name)
    s.locale="ruRU";name="Bad\n/quit";Eq(Q.Walkthroughs:VendorActor(task,k,s),nil)
    s.quests[97291]=nil;Eq(Q.Walkthroughs:VendorActor(task,k,s),nil)
end)
