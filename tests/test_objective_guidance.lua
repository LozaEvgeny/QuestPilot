local _,Q=...

local function fixture()
    local k=Q.Knowledge.New()
    k.cache[42]={id=42,name="Collect two items",targets={[3]={{201},{202}}},source="QuestieDB"}
    local names={Npc={[101]="First source",[102]="Second source"},Item={[201]="First item",[202]="Second item"},Object={[101]="Chest"}}
    function k:Read(entity,id,key)
        if key=="name" then return names[entity] and names[entity][id] end
        if entity=="Item" and key=="npcDrops" then return id==201 and {101} or {102} end
    end
    local s={quests={[42]={ready=false,objectives={
        {type="item",text="First item: 0/1",finished=false},{type="item",text="Second item: 0/1",finished=false}}}}}
    return k,s,{uiLocale="ruRU"},names
end

Test("provider loot guidance explains the selected source and retains live objectives",function()
    local k,s,p=fixture()
    local task={id=42,action="objective",location={mapID=1413,x=.5,y=.5,entity="Npc",entityID=102}}
    local step=Q.Guide.Brief(task,s,k,p)
    assert(step.instruction:find("Источник: Second source",1,true)); assert(step.instruction:find("Нужен предмет: Second item",1,true))
    assert(not step.instruction:find("First source",1,true)); Eq(step.unknownMechanic,true); Eq(step.caution,Q.L.mechanicUnknown)
    Eq(#step.objectives,2); Eq(step.instructionSource,"QuestieDB")
    p.uiLocale="enUS"; step=Q.Guide.Step(task,s,k,p); assert(step.instruction:find("Source:",1,true)); assert(not step.instruction:find("Defeat:",1,true))
    s.quests[42].objectives[2].finished=true
    step=Q.Guide.Step(task,s,k,p); Eq(step.unknownMechanic,true) -- stale source is not reused
end)

Test("objective guidance refuses unlinked pins ambiguous progress and wrong source entity types",function()
    local k,s,p=fixture()
    local task={id=42,action="objective",location={mapID=1413,x=.5,y=.5,entity="Npc",entityID=999}}
    Eq(Q.Guide.ObjectiveInstruction(task,s.quests[42],k,p),nil)
    task.location.entityID=101; task.location.entity="Object"
    Eq(Q.Guide.ObjectiveInstruction(task,s.quests[42],k,p),nil) -- NPC ID collision is not an object drop
    task.location.entity="Npc"; s.quests[42].objectives[2].finished=true
    s.quests[42].objectives[1].text="Unrecognized objective"
    Eq(Q.Guide.ObjectiveInstruction(task,s.quests[42],k,p),nil)
    s.quests[42].ready=true; Eq(Q.Guide.ObjectiveInstruction(task,s.quests[42],k,p),nil)
end)

Test("provider kill object and loot names are escaped before rendering",function()
    local k,s,p,names=fixture()
    names.Npc[101]="Target |cffff0000\1"
    local task={id=42,action="objective",location={mapID=1413,x=.5,y=.5,entity="Npc",entityID=101}}
    assert(Q.Guide.Step(task,s,k,p).instruction:find("Target ||cffff0000",1,true))
    k.cache[42].targets={{{101}}}; s.quests[42].objectives={{type="monster",text="Kill",finished=false}}
    local step=Q.Guide.Step(task,s,k,p)
    assert(step.instruction:find("Цель задания:",1,true)); Eq(step.unknownMechanic,true)
    k.cache[42].targets={[2]={{101}}}; s.quests[42].objectives={{type="object",text="Open",finished=false}}
    task.location.entity="Object"
    assert(Q.Guide.Step(task,s,k,p).instruction:find("Цель задания: Chest",1,true))
end)

Test("Corma alias is limited to the reviewed quest and handles reordered partially completed objectives",function()
    local k=Q.Knowledge.New()
    function k:Read(entity,id,key) if key=="name" then return id==6312 and "Сердце Далина" or "Сердце Комера" end end
    local log={objectives={{type="item",text="Сердце Кормы: 0/1",finished=false},{type="item",text="Сердце Далина: 1/1",finished=true}}}
    local rows={{6312},{6313}}
    local done,ambiguous=k:TargetState(log,3,rows[2],rows,1476); Eq(done,false); Eq(ambiguous,false)
    done,ambiguous=k:TargetState(log,3,rows[2],rows,42); Eq(done,nil); Eq(ambiguous,true)
    log.objectives[1].finished=true; log.objectives[2].finished=false
    done,ambiguous=k:TargetState(log,3,rows[2],rows,1476); Eq(done,true); Eq(ambiguous,false)
end)

Test("Dogran delivery instructions are ID scoped and require the expected finisher",function()
    local k=Q.Knowledge.New()
    k.cache[1510]={id=1510,name="Вести о Догране",finishers={{4197}}}
    local s={quests={[1510]={ready=true,objectives={}}}}
    local task={id=1510,action="turnin"}
    local step=Q.Guide.Step(task,s,k,{uiLocale="ruRU"})
    assert(step.instruction:find("Малака'джине",1,true)); assert(step.instruction:find("по тропе слева",1,true))
    k.cache[1510].finishers={{999}}
    step=Q.Guide.Step(task,s,k,{uiLocale="ruRU"})
    assert(not step.instruction:find("Кен'зиглой",1,true))
end)
