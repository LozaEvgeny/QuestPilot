local _,Q=...
local function fixture()
    local fact={finishers={{2988},{}},starters={{2988},{}}}
    local k={Get=function(_,id) return (id==751 or id==749) and fact end,
        Read=function() return "Morin Cloudstalker" end,Name=function() return "Разграбленный караван" end}
    local s={locale="ruRU",quests={[751]={ready=true,objectives={}}}}
    return k,s,fact,{uiLocale="ruRU"}
end

Test("patrol advice is quest ID and stage scoped and preserves original facts",function()
    local k,s,f,p=fixture()
    local step=Q.Guide.Step({id=751,action="turnin",location={mapID=1412,x=.5,y=.625}},s,k,p)
    assert(step.advice:find("по дороге",1,true)); assert(step.adviceStatus:find("не проверен",1,true))
    assert(step.instruction:find("Морин",1,true)); assert(step.adviceSource:find("npc=2988",1,true))
    Eq(f.source,nil); Eq(f.confidence,nil); Eq(f.safeTurnin,nil)
    Eq(Q.Guide.Advice({id=749,action="turnin"},k),nil)
    Eq(Q.Guide.Advice({id=751,action="objective"},k),nil)
    f.finishers={{999},{}}; Eq(Q.Guide.Advice({id=751,action="turnin"},k),nil)
end)

Test("NPC resolution refuses ambiguous givers and objects while localizing names by client",function()
    local k,s,f,p=fixture()
    local task={id=751,action="turnin"}
    Eq(Q.Guide.NPC(task,k,s).name,"Морин Ловец Облаков")
    s.locale="enUS"; Eq(Q.Guide.NPC(task,k,s).name,"Morin Cloudstalker")
    f.finishers={{2988,999},{}}; Eq(Q.Guide.NPC(task,k,s),nil)
    f.finishers={{},{2908}}; Eq(Q.Guide.NPC(task,k,s),nil)
    Eq(Q.Guide.NPC({id=751,action="objective"},k,s),nil)
end)

Test("NPC instruction never suppresses a planned hearth step",function()
    local k,s,f,p=fixture()
    local step=Q.Guide.Step({id=751,action="turnin",viaHearth={name="Inn"}},s,k,p)
    assert(step.instruction:find("Inn",1,true)); assert(step.instruction:find("Морин",1,true))
end)

Test("target macro accepts localized NPC names and rejects command and markup injection",function()
    local a=Q.Automation
    assert(a.TargetMacro("Морин Ловец Облаков"):find("/stopmacro [combat]",1,true))
    assert(a.TargetMacro("O'Brian the Brave"))
    for _,name in ipairs({"", "   ","Bad\n/cast Fire", "Bad\r/quit", "[target=player]", "A;B", "|Hfoo|h", "A/B", "A\\B",string.rep("x",161)}) do
        Eq(a.TargetMacro(name),nil)
    end
    local old=issecretvalue; issecretvalue=function(v) return v=="Secret" end
    Eq(a.TargetMacro("Secret"),nil); issecretvalue=old
end)

Test("square marking validates NPC identity permissions combat and existing markers",function()
    local names={"UnitGUID","GetRaidTargetIndex","SetRaidTarget","IsInGroup","IsInRaid","UnitIsGroupLeader","UnitIsGroupAssistant","InCombatLockdown"}
    local old={}; for _,name in ipairs(names) do old[name]=_G[name] end
    local calls,mark,npc,group,leader,combat=0,nil,2988,false,false,false
    UnitGUID=function() return "Creature-0-0-0-0-" .. npc .. "-00001" end
    GetRaidTargetIndex=function() return mark end
    SetRaidTarget=function(unit,index) Eq(unit,"target"); Eq(index,6); calls=calls+1; mark=index end
    IsInGroup=function() return group end; UnitIsGroupLeader=function() return leader end; UnitIsGroupAssistant=function() return false end
    IsInRaid=function() return true end
    InCombatLockdown=function() return combat end
    local ok,err=pcall(function()
        local a=Q.Automation
        npc=123; Eq(a.MarkPermission({id=2988}),Q.L.npcNotFound); Eq(calls,0)
        npc=2988; combat=true; Eq(a.MarkPermission({id=2988}),Q.L.combat); Eq(calls,0)
        combat=false; group=true; Eq(a.MarkPermission({id=2988}),Q.L.npcMarkDenied); Eq(calls,0)
        IsInRaid=function() return false end; Eq(a.MarkPermission({id=2988}),nil); Eq(calls,0)
        IsInRaid=function() return true end
        leader=true; mark=1; Eq(a.MarkPermission({id=2988}),Q.L.npcMarked); Eq(calls,0)
        mark=nil; Eq(a.MarkPermission({id=2988}),nil); Eq(calls,0); Eq(mark,nil)
        mark=nil; group=nil; Eq(a.MarkPermission({id=2988}),Q.L.npcMarkDenied); Eq(calls,0)
        group=false; GetRaidTargetIndex=nil; Eq(a.MarkPermission({id=2988}),Q.L.npcMarkDenied); Eq(calls,0)
    end)
    for _,name in ipairs(names) do _G[name]=old[name] end
    assert(ok,err)
end)
