local _,Q=...
local function fixture()
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local state=Q.State.New({},"ui-test")
    local snapshot={build="1.60.1.69977",revision=1,level=10,classID=7,raceID=91,faction="Horde",
        position={mapID=2521,x=.57,y=.30},quests={},completed={},offered={},historyKnown=true}
    snapshot.quests[94897]={title="Участь любимого",ready=false,objectives={{type="item",text="Наследие Ресаана: 0/1",finished=false,numFulfilled=0,numRequired=1}}}
    snapshot.quests[93736]={title="Незваные духи",ready=false,objectives={{type="item",text="Сущности: 3/10",finished=false,numFulfilled=3,numRequired=10}}}
    return k,snapshot,state
end

Test("guide explains interaction not killing and live remaining counts",function()
    local k,s,st=fixture()
    local task={id=94897,action="objective",location={mapID=2521,x=.57,y=.294},reason="nearby"}
    local step=Q.Guide.Step(task,s,k,st.char.preferences)
    Eq(step.title,"Участь любимого"); assert(step.instruction:find("останки",1,true))
    assert(step.objectives[1]:find("осталось 1",1,true)); assert(step.destination:find("Ban'aethal",1,true))
    s.quests[94897].objectives[1].finished=true; s.quests[94897].ready=true; task.action="turnin"
    step=Q.Guide.Step(task,s,k,st.char.preferences)
    assert(step.instruction:find("передай",1,true)); Eq(#step.objectives,0)
    step=Q.Guide.Step({id=93736,action="objective"},s,k,st.char.preferences)
    assert(step.objectives[1]:find("осталось 7",1,true)); assert(not step.objectives[1]:find("3/10  3/10",1,true))
    st.char.preferences.uiLocale="enUS"
    step=Q.Guide.Step({id=93736,action="objective"},s,k,st.char.preferences)
    assert(step.instruction:find("Wind Hollows",1,true)); Eq(step.title,"Незваные духи")
end)

Test("unknown and changed objectives do not borrow invented instructions",function()
    local k,s,st=fixture()
    s.quests[93737]={title="Сломанный голем",objectives={{text="Разговор",type="event",finished=true},{text="Гиросфероид",type="item",finished=false}}}
    local step=Q.Guide.Step({id=93737,action="objective"},s,k,st.char.preferences)
    Eq(#step.objectives,1); Eq(step.objectives[1],"Гиросфероид"); assert(step.caution)
    assert(not step.instruction:find("Riaani",1,true)); Eq(step.destination,Q.L.noLocation)
    table.insert(s.quests[94897].objectives,{type="item",text="Changed second item",finished=false})
    step=Q.Guide.Step({id=94897,action="objective"},s,k,st.char.preferences)
    assert(step.caution); assert(not step.instruction:find("останки",1,true))
end)

Test("window preferences migrate validate persist per character and survive undo",function()
    local root={characters={old={preferences={arrowSize=0/0},layout={arrow={x=2,y=1},tracker={x=.3,y=.4}}}}}
    local state=Q.State.New(root,"old")
    Eq(state.char.preferences.arrowSize,96); Eq(state.char.preferences.nameplateMarks,true)
    Eq(state.char.layout.arrow,nil); Eq(state.char.layout.tracker.x,.3)
    state:SavePosition("arrow",.7,.8); state:Change("option","arrowSize",144)
    Eq(Q.State.New(root,"old").char.preferences.arrowSize,144)
    state:Undo(); Eq(state.char.preferences.arrowSize,96); Eq(state.char.layout.arrow.x,.7)
    Eq(state:Change("option","arrowSize",math.huge),false); Eq(state:Change("option","arrowSize",1000),false)
    Eq(Q.State.New(root,"another").char.layout.arrow,nil)
end)

Test("HUD dragging locking resizing reset and combat guards",function()
    local oldState=Q.state
    Q.state=Q.State.New({},"hud-test")
    local ui=Q.UI; local frame=ui.arrowFrame
    frame.centerX=700; frame.centerY=400
    frame.scripts.OnDragStart(frame); Eq(frame.moving,true)
    frame.scripts.OnDragStop(frame); Eq(frame.moving,false)
    Eq(Q.state.char.layout.arrow.x,.7); Eq(Q.state.char.layout.arrow.y,.4)
    Q.state.char.preferences.lockFrames=true
    frame.scripts.OnDragStart(frame); Eq(frame.moving,false)
    Q.state.char.preferences.lockFrames=false
    local combat=InCombatLockdown; InCombatLockdown=function() return true end
    frame.scripts.OnDragStart(frame); Eq(frame.moving,false)
    ui:ResizeArrow(16); Eq(Q.state.char.preferences.arrowSize,96)
    InCombatLockdown=combat
    ui:ResizeArrow(16); Eq(frame.height,112+66); Eq(ui.arrow.width,112)
    Q.HUD:Reset(); Eq(Q.state.char.layout.arrow,nil); Eq(ui.arrow.width,96)
    Q.state=oldState; ui:Refresh()
end)

Test("arrow is background-free compact with top controls and click-through when locked",function()
    local ui=Q.UI; local p=Q.state.char.preferences
    local oldSize,oldLock=p.arrowSize,p.lockFrames
    Eq(ui.arrowFrame.backdrop,nil); Eq(ui.arrowFrame.template,nil)
    Eq(ui.arrowTitle,nil); Eq(ui.arrowHint,nil)
    for _,size in ipairs({48,96,160}) do
        p.arrowSize=size; p.lockFrames=false; ui:RenderTracker()
        Eq(ui.arrow.width,size); Eq(ui.arrowFrame.height,size+66)
        Eq(ui.arrowFrame.width,math.max(112,size+12)); Eq(ui.arrowFrame.mouseEnabled,true)
        for _,b in ipairs({ui.minus,ui.plus,ui.lock}) do
            Eq(b.height,20); Eq(b.point[5],-2)
            assert(b.point[4]>=0 and b.point[4]+b.width<=ui.arrowFrame.width)
        end
        Eq(ui.arrow.point[5],-27)
        assert(-ui.distance.point[5]+ui.distance.height<=ui.arrowFrame.height)
    end
    p.lockFrames=true; ui:RenderTracker(); Eq(ui.arrowFrame.mouseEnabled,false)
    ui.lock.scripts.OnClick(); Eq(p.lockFrames,false); Eq(ui.arrowFrame.mouseEnabled,true)
    p.arrowSize,p.lockFrames=oldSize,oldLock; ui:RenderTracker()
end)

Test("rendered tracker highlights and opens current quest instead of stale selection",function()
    local oldState,oldSnapshot,oldK,oldPlan=Q.state,Q.snapshot,Q.knowledge,Q.plan
    local k,s,st=fixture(); Q.state=st; Q.snapshot=s; Q.knowledge=k
    Q.plan={actions={{id=94897,title=s.quests[94897].title,action="objective",location={mapID=2521,x=.57,y=.294},reason="nearby"},
        {id=93736,title=s.quests[93736].title,action="objective"}},problems={}}
    Q.UI.selected=93736; Q.UI:Current(); Eq(Q.UI.selected,94897)
    Eq(Q.UI.current.text,"Участь любимого"); assert(Q.UI.instruction.text:find("останки",1,true))
    assert(Q.UI.rows[1].label.text:find("СЕЙЧАС",1,true)); assert(Q.UI.nextStep.text:find("Незваные духи",1,true))
    assert(Q.UI.tracker.height<380 and Q.UI.tracker.height>200)
    Eq(Q.UI.trackerHint:IsShown(),false); Eq(Q.UI.explanation:IsShown(),false)
    for _,font in ipairs({Q.UI.instruction,Q.UI.objectives,Q.UI.destination,Q.UI.nextStep}) do
        assert(font.height>=font:GetStringHeight())
    end
    Q.state,Q.snapshot,Q.knowledge,Q.plan=oldState,oldSnapshot,oldK,oldPlan; Q.UI.selected=nil; Q.UI:Refresh()
end)

Test("native arrow rotates north east south west and arrival never completes",function()
    local plan,game=Q.plan,Q.game
    local position={mapID=2521,x=.5,y=.5}
    Q.game={Position=function() return position end}
    local cases={{.5,.4,0},{.6,.5,-math.pi/2},{.5,.6,math.pi},{.4,.5,math.pi/2}}
    for _,row in ipairs(cases) do
        Q.plan={actions={{id=94897,location={mapID=2521,x=row[1],y=row[2]}}}}
        Q.Map:Arrow(Q.UI.arrow,Q.UI.distance)
        assert(math.abs(math.abs(Q.UI.arrow.angle)-math.abs(row[3]))<.0001)
        if row[3]~=-math.pi and row[3]~=math.pi then assert(math.abs(Q.UI.arrow.angle-row[3])<.0001) end
        Eq(#Q.UI.arrow.lines,3); assert(Q.UI.arrow.lines[1].thickness>0)
    end
    Q.plan.actions[1].location=position; Q.Map:Arrow(Q.UI.arrow,Q.UI.distance)
    Eq(Q.UI.distance.text,Q.L.nearPoint); Eq(Q.state.char.completed[94897],nil)
    Q.plan.actions[1].location={mapID=1,x=.5,y=.5}; Q.Map:Arrow(Q.UI.arrow,Q.UI.distance)
    Eq(Q.UI.arrow:IsShown(),false)
    Q.plan,Q.game=plan,game
end)

Test("quest card folds into one updating line and restores without touching the route",function()
    local ui=Q.UI; local p=Q.state.char.preferences
    local plan,compact=Q.plan,p.compact
    p.compact=false
    Q.plan={actions={{id=94897,title="First",action="turnin"}},problems={}}
    ui:Refresh(); local fullHeight=ui.tracker.height
    local generation=Q.generation
    ui.fold.scripts.OnClick(); Eq(p.compact,true); Eq(ui.tracker.height,36); Eq(Q.generation,generation)
    Eq(ui.fold.text,"+"); Eq(ui.compactTitle:IsShown(),true); Eq(ui.compactTitle.wordWrap,false)
    for _,part in ipairs(ui.trackerDetails) do Eq(part:IsShown(),false) end
    local first=ui.compactTitle.text
    Q.plan.actions[1]={id=93736,title="Next",action="objective"}; ui:Refresh()
    assert(ui.compactTitle.text~=first); Eq(ui.tracker.height,36)
    local reloaded=Q.State.New(Q.state.root,Q.state.key); Eq(reloaded.char.preferences.compact,true)
    ui.fold.scripts.OnClick(); Eq(p.compact,false); assert(ui.tracker.height>36)
    Eq(ui.compactTitle:IsShown(),false); Eq(ui.currentButton:IsShown(),true)
    Eq(ui.fold.text,"-"); assert(fullHeight>36)
    p.compact=compact; Q.plan=plan; ui:Refresh()
end)

Test("quest card defers geometry changes during combat then applies fold",function()
    local ui=Q.UI; local p=Q.state.char.preferences
    local compact=p.compact; p.compact=false; ui:RenderTracker()
    local fullHeight=ui.tracker.height; local combat=InCombatLockdown
    InCombatLockdown=function() return true end
    ui.fold.scripts.OnClick(); Eq(p.compact,true); Eq(ui.tracker.height,fullHeight)
    Eq(ui.currentButton:IsShown(),true)
    InCombatLockdown=combat
    Q:Event("PLAYER_REGEN_ENABLED"); Eq(ui.tracker.height,36); Eq(ui.currentButton:IsShown(),false)
    p.compact=compact; ui:Refresh()
end)

Test("supertracking happens once per new journal goal and respects combat and opt out",function()
    local oldState,oldSnapshot,oldPlan,oldSuper=Q.state,Q.snapshot,Q.plan,C_SuperTrack
    local k,s,st=fixture(); Q.state=st; Q.snapshot=s; Q.plan={actions={{id=94897}}}; Q.HUD.syncID=nil
    local called=0; C_SuperTrack={SetSuperTrackedQuestID=function(id) called=called+1; Eq(id,94897) end}
    local combat=InCombatLockdown; InCombatLockdown=function() return true end
    Q.HUD:SyncQuest(); Eq(called,0)
    InCombatLockdown=combat; Q.HUD:SyncQuest(); Q.HUD:SyncQuest(); Eq(called,1)
    st.char.preferences.syncTracker=false; Q.HUD:SyncQuest(); Eq(called,1)
    st.char.preferences.syncTracker=true; Q.plan.actions[1].id=123; Q.HUD:SyncQuest(); Eq(called,1)
    Q.state,Q.snapshot,Q.plan,C_SuperTrack=oldState,oldSnapshot,oldPlan,oldSuper; Q.HUD.syncID=nil
end)

Test("NPC markers require unfinished bound objectives and distinguish interaction from loot",function()
    local k,s,st=fixture(); local p=st.char.preferences
    local targets=Q.Nameplates.Targets(k,s,p,{id=94897,action="objective"})
    Eq(targets[259013].action,"interact"); Eq(targets[259013].current,true)
    Eq(targets[251676].action,"loot"); Eq(targets[251676].current,false)
    s.quests[94897].objectives[1].finished=true
    Eq(Q.Nameplates.Targets(k,s,p)[259013],nil)
    p.deferred[93736]={reason="manual"}; Eq(next(Q.Nameplates.Targets(k,s,p)),nil)
    p.deferred={}; p.excluded[93736]=true; Eq(next(Q.Nameplates.Targets(k,s,p)),nil)
    p.excluded={}; s.quests[93736].objectives[2]={type="item",finished=false}
    Eq(next(Q.Nameplates.Targets(k,s,p)),nil)
end)

Test("authored interaction marker beats generic provider drop or NPC target",function()
    local k,s,st=fixture()
    local fact=k:Get(94897); fact.targets={{}, {}, {{266434}}}
    local read=k.Read
    k.Read=function(self,entity,id,field)
        if entity=="Item" and id==266434 and field=="npcDrops" then return {259013} end
        return read(self,entity,id,field)
    end
    for _,head in ipairs({{id=94897,action="objective"},{id=93736,action="objective"}}) do
        local targets=Q.Nameplates.Targets(k,s,st.char.preferences,head)
        Eq(targets[259013].action,"interact"); Eq(targets[259013].authored,true)
    end
end)

Test("nameplate events are bounded overlays not replans and recycled GUIDs clear marks",function()
    local guid,plates,secret=UnitGUID,C_NamePlate,issecretvalue
    local plate=CreateFrame("Frame"); local current="Creature-0-0-0-0-259013-0001"
    UnitGUID=function() return current end
    C_NamePlate={GetNamePlateForUnit=function() return plate end}
    Q.Nameplates.targets={[259013]={current=true,action="interact"}}
    local generation=Q.generation
    Q:Event("NAME_PLATE_UNIT_ADDED","nameplate1"); Eq(Q.generation,generation)
    local mark=Q.Nameplates.marks.nameplate1; assert(mark and mark:IsShown()); assert(mark.label.text:find("Осмотреть",1,true))
    current="Player-0-259013"; Q:Event("NAME_PLATE_UNIT_ADDED","nameplate1"); Eq(mark:IsShown(),false)
    current="Creature-0-0-0-0-259013-0002"
    issecretvalue=function(value) return value==current end
    Q:Event("NAME_PLATE_UNIT_ADDED","nameplate1"); Eq(mark:IsShown(),false)
    issecretvalue=secret
    plate.IsForbidden=function() return true end
    Q:Event("NAME_PLATE_UNIT_ADDED","nameplate1"); Eq(mark:IsShown(),false)
    plate.IsForbidden=function() return false end
    Q:Event("NAME_PLATE_UNIT_ADDED","nameplate1"); Eq(mark:IsShown(),true)
    Q:Event("NAME_PLATE_UNIT_REMOVED","nameplate1"); Eq(mark:IsShown(),false); Eq(Q.Nameplates.units.nameplate1,nil)
    Q:Event("NAME_PLATE_UNIT_ADDED","nameplate99999"); Eq(Q.Nameplates.units.nameplate99999,nil)
    UnitGUID,C_NamePlate,issecretvalue=guid,plates,secret
end)
