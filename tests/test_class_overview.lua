local _,Q=...
local function snapshot()
    return {classID=7,faction="Horde",level=50,quests={},completed={}}
end

Test("class overview counts alternative introductions once and keeps ready separate from done",function()
    local s=snapshot()
    s.quests[8410]={title="Покорение стихий",ready=true}
    local before=Q.Util.JSON(s)
    local model=Q.Journeys.ClassOverview(8410,s)
    Eq(model.count,3);Eq(model.completed,0);Eq(model.current,1);Eq(model.goal,8413)
    assert(not model.rows[1].done and model.rows[1].log.ready)
    Eq(Q.Util.JSON(s),before)
    s.quests={};s.completed={[8410]=true,[8411]=true}
    model=Q.Journeys.ClassOverview(8413,s)
    Eq(model.completed,1);Eq(model.current,2)
    s.quests[8412]={ready=false}
    model=Q.Journeys.ClassOverview(8412,s)
    Eq(model.current,2);Eq(model.count,3)
end)

Test("class overview shows all stages without inventing missing history",function()
    local s=snapshot();s.quests[8413]={ready=false}
    local model=Q.Journeys.ClassOverview(8413,s)
    Eq(#model.rows,3);Eq(model.current,3);Eq(model.completed,0)
    assert(not model.rows[1].done and not model.rows[2].done)
    Eq(next(s.completed),nil)
    s.quests={};s.completed={[8411]=true,[8412]=true,[8413]=true}
    model=Q.Journeys.ClassOverview(8413,s)
    Eq(model.completed,3);Eq(model.current,nil);assert(model.done)
    assert(Q.Journeys.ClassOverviewLabel(model):find("завершена",1,true))
    s.completed={[8413]=true}
    model=Q.Journeys.ClassOverview(8413,s)
    assert(model.done);Eq(model.current,nil);Eq(model.completed,1)
    assert(not model.rows[1].done and not model.rows[2].done)
end)

Test("class overview only matches the reviewed character and quest",function()
    local s=snapshot()
    Eq(Q.Journeys.ClassOverview(4291,s),nil)
    s.classID=1;Eq(Q.Journeys.ClassOverview(8410,s),nil)
    s.classID=7;s.faction="Alliance";Eq(Q.Journeys.ClassOverview(8410,s),nil)
    Eq(Q.Journeys.ClassOverview(nil,s),nil)
end)
