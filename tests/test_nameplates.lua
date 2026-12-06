local _,Q=...
local N=Q.Nameplates

local function fixture()
    local state=Q.State.New({},"nameplate-test")
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local s={quests={
        [94897]={title="Участь любимого",objectives={{type="item",text="Наследие Ресаана: 0/1",finished=false,numFulfilled=0,numRequired=1}}},
        [93736]={title="Незваные духи",objectives={{type="item",text="Сущности: 3/10",finished=false,numFulfilled=3,numRequired=10}}},
    }}
    return k,s,state.char.preferences
end

Test("nameplate captions show live localized item counts and interaction without QP jargon",function()
    local k,s,p=fixture()
    local targets=N.Targets(k,s,p,{id=93736,action="objective"})
    Eq(targets[251676].caption,"Добыть: Сущности · 3/10")
    Eq(targets[251676].subtitle,"Незваные духи")
    Eq(targets[259013].caption,"Осмотреть: Наследие Ресаана · 0/1")
    Eq(targets[259013].subtitle,"")
    s.quests[93736].objectives[1].numFulfilled=4 -- Numeric progress wins over an older text counter.
    Eq(N.Targets(k,s,p)[251676].caption,"Добыть: Сущности · 4/10")
    s.quests[93736].objectives[1].finished=true
    Eq(N.Targets(k,s,p)[251676],nil)
    s.quests[94897].ready=true; Eq(next(N.Targets(k,s,p)),nil)
end)

Test("nameplate text is short UTF8 safe escapes markup and never fabricates counters",function()
    local title="Очень длинное название задания для проверки"
    local caption,subtitle=N.Caption({action="loot",current=true,title=title,
        objective={text=string.rep("Ж",50) .. ": 3/10",numFulfilled=3,numRequired=10}})
    Eq(caption,"Добыть: " .. string.rep("Ж",17) .. "… · 3/10")
    Eq(subtitle,"Очень длинное название зада…")
    caption=N.Caption({action="loot",targetName="|cFF000000\nРеликвия"})
    assert(caption:find("||cFF000000 Реликвия",1,true)); assert(not caption:find("\n",1,true))
    Eq(N.Caption({action="loot"}),Q.L.markQuestLoot)
    Eq(N.Caption({action="objective",objective={text="Волк: 2/8",numFulfilled=2,numRequired=8}}),"Победить · 2/8")
    Eq(N.Caption({action="objective",objective={numFulfilled=0/0,numRequired=8}}),"Победить")
    Eq(N.Caption({action="objective",objective={numFulfilled=9,numRequired=8}}),"Победить")
    local secret=issecretvalue
    issecretvalue=function(value) return value==title end
    Eq(N.Caption({action="loot",objective={text=title,numFulfilled=0,numRequired=0}}),Q.L.markQuestLoot)
    issecretvalue=secret
    local state=Q.state; Q.state=Q.State.New({},"nameplate-en"); Q.state.char.preferences.uiLocale="enUS"
    Eq(N.Caption({action="loot",objective={text="Meat: 2/6"}}),"Collect: Meat · 2/6")
    Q.state=state
end)

Test("provider item counter binds by unique names never multi-objective array order",function()
    local k,s,p=fixture(); s.quests={}
    local items={ [201]="Клык",[202]="Шкура" }
    local facts={ [1]={targets={{},{},{{201},{202}}}} }
    k.Get=function(_,id) return facts[id] end
    k.Read=function(_,entity,id,field)
        if entity=="Item" and field=="npcDrops" then return {id+1000} end
        if entity=="Item" and field=="name" then return items[id] end
    end
    s.quests[1]={title="Охота",objectives={
        {type="item",text="Шкура: 2/8",finished=false,numFulfilled=2,numRequired=8},
        {type="item",text="Клык: 1/4",finished=false,numFulfilled=1,numRequired=4},
    }}
    local t=N.Targets(k,s,p)
    Eq(t[1201].caption,"Добыть: Клык · 1/4"); Eq(t[1202].caption,"Добыть: Шкура · 2/8")
    items[201]="Fang"; items[202]="Pelt" -- No reliable RU binding to English provider names.
    t=N.Targets(k,s,p)
    Eq(t[1201].caption,"Добыть: Fang"); Eq(t[1202].caption,"Добыть: Pelt")
    items[201]="Клык"; items[202]="Шкура"
    s.quests[1].objectives[1].finished=true
    t=N.Targets(k,s,p); Eq(t[1202],nil); Eq(t[1201].caption,"Добыть: Клык · 1/4")
    s.quests[1].objectives[1]={type="item",text="Клык и Шкура",finished=false}
    t=N.Targets(k,s,p); Eq(t[1201].objective,nil); Eq(t[1202].objective,nil)
    s.quests[1].objectives={{type="item",text="Добыча: 3/8",finished=false,numFulfilled=3,numRequired=8}}
    t=N.Targets(k,s,p); Eq(t[1201].objective,nil); Eq(t[1202].objective,nil)
    -- A genuinely single item maps even if translations differ.
    facts[1].targets[3]={{201}}
    Eq(N.Targets(k,s,p)[1201].caption,"Добыть: Добыча · 3/8")
end)

Test("shared creature labels prefer current quest and keep authored interaction semantics",function()
    local k,s,p=fixture()
    local read=k.Read
    k.Read=function(self,entity,id,field)
        if entity=="Item" and id==500 and field=="npcDrops" then return {259013} end
        return read(self,entity,id,field)
    end
    k:Get(93736).objectiveNpcs={{id=259013,action="loot"}}
    k:Get(94897).targets={{},{},{{500}}}
    local t=N.Targets(k,s,p,{id=94897,action="objective"})
    Eq(t[259013].caption,"Осмотреть: Наследие Ресаана · 0/1"); Eq(t[259013].authored,true)
    t=N.Targets(k,s,p,{id=93736,action="objective"})
    Eq(t[259013].caption,"Добыть: Сущности · 3/10"); Eq(t[259013].subtitle,"Незваные духи")
    p.deferred[93736]={reason="manual"}
    Eq(N.Targets(k,s,p,{id=93736,action="objective"})[259013].current,false)
    p.excluded[94897]=true; Eq(next(N.Targets(k,s,p)),nil)
end)

Test("nameplate glow anchors real health bar without mutating it or intercepting mouse in combat",function()
    local oldState,oldTargets,oldUnits,oldMarks=Q.state,N.targets,N.units,N.marks
    local guid,plates,combat=UnitGUID,C_NamePlate,InCombatLockdown
    Q.state=Q.State.New({},"glow-test"); N.units={}; N.marks={}
    local plate=CreateFrame("Frame",nil,UIParent)
    plate.UnitFrame=CreateFrame("Frame",nil,plate)
    local container=CreateFrame("Frame",nil,plate.UnitFrame)
    local bar=CreateFrame("StatusBar",nil,container); bar:SetSize(120,12)
    bar:SetFrameLevel(120); bar:SetFrameStrata("HIGH")
    plate.UnitFrame.name=bar:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    bar:SetColorTexture(1,0,0); bar:SetPoint("CENTER",plate,"CENTER")
    local originalPoint,originalColor=bar.point,bar.color
    container.healthBar=bar; plate.UnitFrame.HealthBarsContainer=container
    UnitGUID=function() return "Creature-0-0-0-0-259013-001" end
    C_NamePlate={GetNamePlateForUnit=function() return plate end}
    InCombatLockdown=function() return true end
    N.targets={[259013]={action="loot",caption="Добыть: Сущности · 3/10",subtitle="Незваные духи",current=true}}
    N:Unit("nameplate2")
    local mark=N.marks.nameplate2; assert(mark and mark:IsShown())
    Eq(mark.allPoints,bar); Eq(mark.mouseEnabled,false); Eq(mark.parent,UIParent)
    Eq(mark:GetFrameLevel(),130); Eq(mark:GetFrameStrata(),"HIGH")
    Eq(mark.label.point[1],"BOTTOM"); Eq(mark.label.point[2],plate.UnitFrame.name)
    Eq(mark.label.point[3],"TOP"); Eq(mark.label.point[4],0); Eq(mark.label.point[5],4)
    Eq(mark.label.justifyH,"CENTER"); Eq(mark.subtitle.point[1],"BOTTOM"); Eq(mark.subtitle.point[3],"TOP")
    Eq(#mark.edges,12); Eq(mark.backdrop,nil); Eq(mark.template,nil); Eq(mark.label.wordWrap,false)
    Eq(mark.edges[1].height,2); Eq(mark.edges[3].width,2); Eq(mark.edges[1].color[4],.95)
    Eq(mark.subtitle:IsShown(),true); Eq(mark.edges[1].color[1],1)
    Eq(bar.point,originalPoint); Eq(bar.color,originalColor); Eq(next(bar.scripts),nil)
    N.targets[259013].current=false; N.targets[259013].subtitle=""; N:Update()
    Eq(mark.subtitle:IsShown(),false); Eq(mark.edges[1].color[1],.40)
    bar:SetFrameLevel(250); N:Update(); Eq(mark:GetFrameLevel(),260)
    plate.UnitFrame.name:Hide(); N:Update(); Eq(mark.label.point[2],mark); Eq(mark.label.point[5],22)
    Eq(N:Diagnostics().highlighted,1); Eq(N:Diagnostics().labelOnly,0)
    Q.state.char.preferences.nameplateMarks=false; N:Update(); Eq(mark:IsShown(),false)
    Q.state.char.preferences.nameplateMarks=true; N:Update(); Eq(mark:IsShown(),true)
    Q.state,N.targets,N.units,N.marks=oldState,oldTargets,oldUnits,oldMarks
    UnitGUID,C_NamePlate,InCombatLockdown=guid,plates,combat
end)

Test("nameplate tick clears hidden secret recycled and removed frames with fallback for unknown layouts",function()
    local oldState,oldTargets,oldUnits,oldMarks=Q.state,N.targets,N.units,N.marks
    local guid,plates,secret=UnitGUID,C_NamePlate,issecretvalue
    Q.state=Q.State.New({},"glow-visibility"); N.units={}; N.marks={}
    local current="Creature-0-0-0-0-259013-001"
    UnitGUID=function() return current end
    local plate=CreateFrame("Frame",nil,UIParent)
    plate.UnitFrame=CreateFrame("Frame",nil,plate)
    local bar=CreateFrame("StatusBar",nil,plate.UnitFrame); plate.UnitFrame.healthBar=bar
    C_NamePlate={GetNamePlateForUnit=function() return plate end}
    N.targets={[259013]={action="interact"}}
    N:Unit("nameplate3"); local mark=N.marks.nameplate3; assert(mark:IsShown())
    bar:Hide(); N:Update(); Eq(mark:IsShown(),false)
    bar:Show(); N:Update(); Eq(mark:IsShown(),true)
    plate:Hide(); N:Update(); Eq(mark:IsShown(),false)
    plate:Show(); plate:SetAlpha(.3); N:Update(); Eq(mark.alpha,.3)
    plate:SetAlpha(0); N:Update(); Eq(mark:IsShown(),false)
    plate:SetAlpha(1)
    bar.IsForbidden=function() return true end; N:Update(); Eq(mark:IsShown(),false)
    bar.IsForbidden=nil
    issecretvalue=function(v) return v==current end; N:Update(); Eq(mark:IsShown(),false)
    issecretvalue=secret
    current="Creature-0-0-0-0-111-002"; N:Update(); Eq(mark:IsShown(),false)
    current="Creature-0-0-0-0-259013-002"; N:Update(); Eq(mark:IsShown(),true)
    plate.UnitFrame=nil; N:Update(); Eq(mark.allPoints,plate); Eq(mark:IsShown(),true)
    Eq(mark.label.point[1],"BOTTOM"); Eq(mark.label.point[2],mark); Eq(mark.label.point[3],"TOP")
    Eq(N:Diagnostics().highlighted,0); Eq(N:Diagnostics().labelOnly,1)
    for _,edge in ipairs(mark.edges) do Eq(edge:IsShown(),false) end
    N:Unit("nameplate3",true); N:Update(); Eq(mark:IsShown(),false); Eq(N.units.nameplate3,nil)
    N:Unit("nameplate81"); Eq(N.units.nameplate81,nil)
    Q.state,N.targets,N.units,N.marks=oldState,oldTargets,oldUnits,oldMarks
    UnitGUID,C_NamePlate,issecretvalue=guid,plates,secret
end)

Test("nearby current NPC gets an automatic local square without targeting or raid marking",function()
    local fields={"state","snapshot","knowledge","CurrentTask"}; local saved={}
    for _,key in ipairs(fields) do saved[key]=Q[key] end
    local globals={"UnitGUID","C_NamePlate","GetRaidTargetIndex","SetRaidTarget","TargetUnit","InCombatLockdown","issecretvalue"}
    local old={}; for _,key in ipairs(globals) do old[key]=_G[key] end
    local oldTargets,oldUnits,oldMarks=N.targets,N.units,N.marks
    local current=2988; local raidMark
    local guid="Creature-0-0-0-0-2988-001"
    UnitGUID=function(unit) return unit=="nameplate4" and guid or "Creature-0-0-0-0-999-001" end
    GetRaidTargetIndex=function() return raidMark end
    SetRaidTarget=function() error("automatic raid marking is forbidden") end
    TargetUnit=function() error("automatic targeting is forbidden") end
    InCombatLockdown=function() return true end
    Q.state=Q.State.New({},"auto-npc"); N.targets={}; N.units={}; N.marks={}
    Q.snapshot={locale="ruRU",quests={[751]={ready=true,objectives={}}}}
    Q.knowledge={Get=function() return {finishers={{2988},{}}} end,
        Read=function() return "Morin Cloudstalker" end,Name=function() return "Caravan" end}
    Q.CurrentTask=function() return current and {id=751,action="turnin"} end
    local plate=CreateFrame("Frame",nil,UIParent); plate.namePlateUnitToken="nameplate4"
    C_NamePlate={GetNamePlates=function() return {plate} end,GetNamePlateForUnit=function() return plate end}
    local ok,err=pcall(function()
        N:Refresh() -- cold discovery, without a NAME_PLATE_UNIT_ADDED event or selected NPC
        local mark=N.marks.nameplate4; assert(mark and mark.square:IsVisible())
        Eq(mark.square.raidIndex,6); Eq(mark.square:GetWidth(),28); Eq(mark.mouseEnabled,false)
        Eq(UnitGUID("target"),"Creature-0-0-0-0-999-001")
        raidMark=1; N:Update(); Eq(mark.square:IsShown(),false) -- keep real group marks distinct
        raidMark=nil; N:Update(); Eq(mark.square:IsVisible(),true)
        current=nil; N:Refresh(); Eq(mark:IsShown(),false)
        current=2988; N:Refresh(); Eq(mark.square:IsVisible(),true)
        guid="Creature-0-0-0-0-999-002"; N:Update(); Eq(mark:IsShown(),false)
        guid="Creature-0-0-0-0-2988-003"; N:Update(); Eq(mark.square:IsVisible(),true)
        issecretvalue=function(value) return value==guid end; N:Update(); Eq(mark:IsShown(),false)
        issecretvalue=old.issecretvalue; plate:Hide(); N:Update(); Eq(mark:IsShown(),false)
        plate:Show(); N:Update(); Eq(mark.square:IsVisible(),true)
        plate.UnitFrame=CreateFrame("Frame",nil,plate)
        plate.UnitFrame.name=plate.UnitFrame:CreateFontString(nil,"OVERLAY")
        plate.UnitFrame.healthBar=CreateFrame("StatusBar",nil,plate.UnitFrame)
        plate.UnitFrame.healthBar:Hide(); N:Update()
        Eq(mark.square:IsVisible(),true); Eq(mark.hasHealthBar,false)
        Eq(mark.label.point[2],plate.UnitFrame.name)
        plate.UnitFrame.name:Hide(); N:Update(); Eq(mark:IsShown(),false)
        plate.UnitFrame.name:Show(); N:Update(); Eq(mark.square:IsVisible(),true)
        Q.state.char.preferences.nameplateMarks=false; N:Refresh(); Eq(mark:IsShown(),false)
        Q.state.char.preferences.nameplateMarks=true; N:Refresh(); Eq(mark.square:IsVisible(),true)
        N:Unit("nameplate4",true); Eq(mark:IsShown(),false)
    end)
    for _,key in ipairs(fields) do Q[key]=saved[key] end
    for _,key in ipairs(globals) do _G[key]=old[key] end
    N.targets,N.units,N.marks=oldTargets,oldUnits,oldMarks
    assert(ok,err)
end)
