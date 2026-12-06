local _,Q=...
local U=Q.Util

Test("text sanitization returns exactly one string while preserving escaping",function()
    Eq(select("#",U.Text("Обычный квест")),1)
    Eq(select("#",U.Text("Квест |cffff0000\1\2")),1)
    Eq(U.Text("Квест |cffff0000\1\2"),"Квест ||cffff0000")
    Eq(select("#",U.Text(nil)),1); Eq(U.Text({}),"")
    local old=issecretvalue
    issecretvalue=function(value) return value=="secret" end
    local count,value=select("#",U.Text("secret")),U.Text("secret")
    issecretvalue=old
    Eq(count,1); Eq(value,"")
end)

Test("hovering real map pin passes only sanitized title to native-style tooltip",function()
    local oldMap,oldPlan,oldSelected,oldPins=WorldMapFrame,Q.plan,Q.Map.selected,Q.Map.pins
    local ok,err=pcall(function()
        WorldMapFrame=CreateFrame("Frame")
        WorldMapFrame.ScrollContainer={Child=CreateFrame("Frame")}
        WorldMapFrame.GetMapID=function() return 1411 end
        WorldMapFrame.GetCanvas=function(self) return self.ScrollContainer.Child end
        Q.Map.selected=nil; Q.Map.pins={}
        for _,test in ipairs({{title="Освобождение мертвеней"},{title="Quest |color\1",forecast=true},{}}) do
            Q.plan={actions={{id=99001,action="turnin",confidence="live",title=test.title,forecast=test.forecast,
                location={mapID=1411,x=.5,y=.5}}}}
            Q.Map:Refresh()
            local pin=Q.Map.pins[1]
            pin.scripts.OnEnter(pin)
            Eq(GameTooltip:GetText(),U.Text(test.title)); Eq(GameTooltip:IsShown(),true)
            pin.scripts.OnLeave(pin); Eq(GameTooltip:IsShown(),false)
        end
    end)
    for _,pin in ipairs(Q.Map.pins) do pin:Hide() end
    WorldMapFrame,Q.plan,Q.Map.selected,Q.Map.pins=oldMap,oldPlan,oldSelected,oldPins
    assert(ok,err)
end)

Test("partial objective progress excludes uniquely matched finished NPC",function()
    local k=Q.Knowledge.New()
    k.cache[42]={targets={{{101},{102}}}}
    function k:Read(entity,id,key) if key=="name" then return id==101 and "Alpha boar" or "Beta boar" end end
    function k:Spawns(entity,id) return {{mapID=1411,x=id==101 and .51 or .8,y=.5,entityID=id}} end
    local s={quests={[42]={objectives={{type="monster",text="Alpha boar: 5/5",finished=true},{type="monster",text="Beta boar: 0/5",finished=false}}}}}
    local locations,ambiguous=k:Locations(42,"objective",s)
    Eq(#locations,1); Eq(locations[1].entityID,102); Eq(ambiguous,false)
end)

Test("ambiguous partial targets require explicit selection",function()
    local k=Q.Knowledge.New(); k.cache[42]={targets={{{101},{102}}}}
    function k:Read() return nil end
    function k:Spawns(entity,id) return {{mapID=1411,x=.5,y=.5,entityID=id}} end
    local s={quests={[42]={objectives={{type="monster",text="Unknown A",finished=true},{type="monster",text="Unknown B",finished=false}}}}}
    local points,ambiguous=k:Locations(42,"objective",s)
    Eq(#points,0); Eq(ambiguous,true)
    local p={targets={[42]={id=102,entity="Npc"}}}
    points=k:Locations(42,"objective",s,p); Eq(#points,1); Eq(points[1].entityID,102)
end)

Test("completed item group is not targeted when monster group remains",function()
    local k=Q.Knowledge.New(); k.cache[42]={targets={{{101}},nil,{{201}}}}
    function k:Read() return {} end
    function k:Spawns(entity,id) return {{mapID=1411,x=.5,y=.5,entityID=id}} end
    local s={quests={[42]={objectives={{type="monster",text="Slay",finished=false},{type="item",text="Loot",finished=true}}}}}
    local points=k:Locations(42,"objective",s); Eq(#points,1); Eq(points[1].entityID,101)
end)

Test("live history overrides stale saved completion after reset",function()
    local state=Q.State.New({},"history"); state.char.completed[700]=true
    local adapter=Q.GameAdapter.New(state); local snapshot=adapter:Snapshot()
    Eq(snapshot.completed[700],nil); Eq(state.char.completed[700],nil)
    adapter:Enrich(snapshot,Q.Knowledge.New(),{700})
    Eq(snapshot.completed[700],false)
end)

Test("live flags override saved fallback if bulk history unavailable",function()
    local original=C_QuestLog.GetAllCompletedQuestIDs; C_QuestLog.GetAllCompletedQuestIDs=nil
    local state=Q.State.New({},"history"); state.char.completed[700]=true
    local adapter=Q.GameAdapter.New(state); local snapshot=adapter:Snapshot()
    adapter:Enrich(snapshot,Q.Knowledge.New(),{700})
    Eq(snapshot.completed[700],false)
    C_QuestLog.GetAllCompletedQuestIDs=original
end)

Test("corrected fallback history unlocks prerequisite planning immediately",function()
    local original=C_QuestLog.GetAllCompletedQuestIDs; C_QuestLog.GetAllCompletedQuestIDs=nil
    local state=Q.State.New({},"correct-chain"); state.char.completed[1]=true; state.char.preferences.pinned=2
    local game=Q.GameAdapter.New(state); local k=Q.Knowledge.New()
    k.cache[1]={pickupLocations={{mapID=1411,x=.5,y=.5}}}; k.cache[2]={preAll={1}}
    local snapshot=game:Snapshot(); local p=state.char.preferences
    local ids=k:Candidates(snapshot,p)
    local changed=game:Enrich(snapshot,k,ids)
    assert(changed); Eq(game.completed[1],false)
    ids=k:Candidates(snapshot,p); game:Enrich(snapshot,k,ids)
    local plan=Q.Planner.Build(k,snapshot,p,nil,nil,ids)
    Eq(plan.actions[1].id,1)
    C_QuestLog.GetAllCompletedQuestIDs=original
end)

Test("manual objective choice does not suppress live turn-in destination",function()
    local k=Q.Knowledge.New()
    local s={quests={[42]={ready=true,location={mapID=1411,x=.7,y=.7}}}}
    local p={targets={[42]={entity="Npc",id=123}}}
    local points=k:Locations(42,"turnin",s,p); Eq(#points,1); Eq(points[1].x,.7)
end)

Test("map retains requested entrance outside the active plan",function()
    local oldMap,oldPlan=WorldMapFrame,Q.plan
    WorldMapFrame=CreateFrame("Frame"); local canvas=CreateFrame("Frame"); canvas:SetSize(1000,1000)
    WorldMapFrame.ScrollContainer={Child=canvas}
    function WorldMapFrame:GetCanvas() return self.ScrollContainer.Child end
    function WorldMapFrame:SetMapID(id) self.mapID=id end
    function WorldMapFrame:GetMapID() return self.mapID end
    Q.plan={actions={}}
    Q.Map:Open({title="Entry",action="entry",confidence="transferred",location={mapID=1411,x=.5,y=.5}})
    Eq(WorldMapFrame.mapID,1411); Eq(Q.Map.pins[1]:IsShown(),true); Eq(Q.Map.pins[1].label.text,"★")
    WorldMapFrame,Q.plan=oldMap,oldPlan; Q.Map.selected=nil
end)

Test("authored route is soft and build-scoped",function()
    local old=Q.RoutePacks
    Q.RoutePacks={{name="synthetic",confidence="verified",build="test",steps={{questID=1,action="accept",seconds=8},{questID=2,action="objective",seconds=80}}}}
    local s={build="test",level=5,quests={},completed={}}
    local p={mode="speed",deferred={},excluded={}}
    Eq(Q.Routes.Bonus({id=1,action="accept"},s,p),.35)
    p.deferred[1]={}; Eq(Q.Routes.Bonus({id=2,action="objective"},s,p),.35)
    s.build="other"; Eq(Q.Routes.Bonus({id=2,action="objective"},s,p),0)
    Q.RoutePacks=old
end)

Test("Russian interface does not depend on quest language",function()
    local old,oldState=GetLocale,Q.state
    GetLocale=function() return "enUS" end
    Q.state={char={preferences={uiLocale="ruRU"}}}
    local value=Q.L.route
    GetLocale=old;Q.state=oldState
    Eq(value,"Прокачка")
end)
