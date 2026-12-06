local _,Q=...
local function fixture(fn)
    local oldState,oldSnapshot,oldK,oldPlan,oldGame=Q.state,Q.snapshot,Q.knowledge,Q.plan,Q.game
    local oldMemory,oldSelected=Q.UI.coachMemory,Q.UI.selected
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    k.cache[751]={id=751,name="The Ravaged Caravan",finishers={{2988},{}}}
    local state=Q.State.New({},"helper-ui")
    Q.state=state; Q.knowledge=k; Q.game=Q.GameAdapter.New(state)
    Q.snapshot={build="1.60.1.69977",locale="ruRU",level=12,classID=7,raceID=91,faction="Horde",
        position={mapID=1412,x=.5,y=.62},completed={},historyKnown=true,offered={},
        quests={[751]={title="Разграбленный караван",ready=true,objectives={}}}}
    Q.plan={actions={{id=751,action="turnin",title="Разграбленный караван",location={mapID=1412,x=.5,y=.625}}},problems={}}
    Q.UI.selected=751; Q.UI.coachMemory={}; Q.UI.tracker:Show()
    local ok,err=pcall(fn,state)
    Q.state,Q.snapshot,Q.knowledge,Q.plan,Q.game=oldState,oldSnapshot,oldK,oldPlan,oldGame
    Q.UI.coachMemory,Q.UI.selected=oldMemory,oldSelected
    Q.UI:Refresh()
    assert(ok,err)
end

Test("NPC search row uses a secure sanitized button follows fold hide and route changes",function()
    fixture(function(state)
        local ui=Q.UI; ui:Refresh()
        Eq(ui.npcControls:IsShown(),true); assert(ui.npcFind.template:find("SecureActionButtonTemplate",1,true))
        Eq(ui.npcMark,nil);Eq(ui.npcFind:GetWidth(),ui.npcControls:GetWidth())
        Eq(ui.npcFind.attributes.type,"macro")
        assert(ui.npcFind.attributes.macrotext:find("Морин Ловец Облаков",1,true))
        assert(ui.advice.text:find("по дороге",1,true)); Eq(ui.explanation.text,"")
        assert(ui.detail.text:find("wowhead.com",1,true)); Eq(ui.trackerStatus.text,"")
        Eq(ui.trackerHint:IsShown(),false); Eq(ui.trackerStatus:IsShown(),false)
        state.char.preferences.compact=true; ui:RenderTracker(); Eq(ui.npcControls:IsShown(),false)
        Eq(ui.npcFind.attributes.type,nil)
        state.char.preferences.compact=false; ui:RenderTracker(); Eq(ui.npcControls:IsShown(),true)
        ui:SetTrackerVisible(false); Eq(ui.npcControls:IsShown(),false); Eq(ui.npcFind.attributes.type,nil)
        ui:SetTrackerVisible(true); ui:RenderTracker(); Eq(ui.npcControls:IsShown(),true)
        Q.plan.actions={}; ui:RenderTracker(); Eq(ui.npcControls:IsShown(),false); Eq(ui.npcFind.attributes.macrotext,nil)
    end)
end)


Test("target click marks only the newly found quest NPC and preserves existing marks",function()
    fixture(function(state)
        local names={"UnitGUID","GetRaidTargetIndex","IsInGroup","SetRaidTarget","TargetUnit","InCombatLockdown"}
        local old={}; for _,key in ipairs(names) do old[key]=_G[key] end
        local target,found,combat=999,2988,false
        local marks,calls={},0
        UnitGUID=function(unit) return unit=="target" and target and "Creature-0-0-0-0-" .. target .. "-001" or nil end
        GetRaidTargetIndex=function() return marks[target] end
        IsInGroup=function() return false end; InCombatLockdown=function() return combat end
        SetRaidTarget=function() error("marking must be a native secure action") end
        TargetUnit=function() error("targeting must be a native secure action") end
        local ok,err=pcall(function()
            local ui=Q.UI; ui:RenderTracker()
            local find,marker=ui.npcFind,ui.npcFindMark
            Eq(find.attributes.useOnKeyDown,false); Eq(marker.name,"QuestPilotTargetSquare")
            Eq(marker.attributes.action,"set-unmarked"); Eq(marker.attributes.marker,6)
            Eq(marker.scripts.OnClick,nil); Eq(find.scripts.OnClick,nil)
            -- Replay only the documented secure macro commands and native action,
            -- never execute addon text as Lua or call protected APIs in the test.
            local function click(afterTarget)
                find.scripts.PreClick(find,"LeftButton",false)
                if find.attributes.type=="macro" then
                    for line in find.attributes.macrotext:gmatch("[^\n]+") do
                        if line=="/stopmacro [combat]" then if combat then break end
                        elseif line=="/cleartarget" then target=nil
                        elseif line:match("^/targetexact ") then
                            target=found; if afterTarget then afterTarget() end
                        elseif line=="/stopmacro [noexists]" then if not target then break end
                        elseif line=="/click QuestPilotTargetSquare LeftButton" then
                            marker.scripts.PreClick(marker,"LeftButton",false)
                            if marker.attributes.type=="raidtarget" and not marks[target] then marks[target]=6; calls=calls+1 end
                        else error("Unexpected macro command") end
                    end
                end
                find.scripts.PostClick(find,"LeftButton",false)
                Eq(marker.attributes.type,nil); Eq(ui.npcFindExpected,nil)
            end
            click(); Eq(target,2988); Eq(marks[2988],6); Eq(calls,1)
            click(); Eq(marks[2988],6); Eq(calls,1)
            marks[2988]=1; click(); Eq(marks[2988],1); Eq(calls,1)
            found=nil; target=999; click(); Eq(target,nil); Eq(marks[999],nil); Eq(calls,1)
            found=999; click(); Eq(marks[999],nil); Eq(calls,1)
            found=2988; marks[2988]=nil
            IsInGroup=function() return nil end; click(); Eq(calls,1)
            IsInGroup=function() return false end
            combat=true; target=999; click(); Eq(target,999); Eq(calls,1); combat=false
            -- A route change between targeting and marking must cancel the mark.
            click(function() Q.plan.actions={} end); Eq(calls,1)
            ui:RenderTracker(); Eq(marker.attributes.type,nil); Eq(ui.npcFindExpected,nil)
        end)
        for _,key in ipairs(names) do _G[key]=old[key] end
        assert(ok,err)
    end)
end)

Test("ready quest giver gets a turn-in nameplate not a kill label",function()
    fixture(function(state)
        local head=Q.plan.actions[1]
        local result=Q.Nameplates.Targets(Q.knowledge,Q.snapshot,state.char.preferences,head)
        Eq(result[2988].action,"turnin"); Eq(result[2988].caption,Q.L.turnin); Eq(result[2988].current,true)
        state.char.preferences.deferred[751]={}; Eq(Q.Nameplates.Targets(Q.knowledge,Q.snapshot,state.char.preferences,head)[2988],nil)
        state.char.preferences.deferred={}; Q.snapshot.quests[751].ready=false
        Eq(Q.Nameplates.Targets(Q.knowledge,Q.snapshot,state.char.preferences,head)[2988],nil)
    end)
end)

Test("preparation notice dismisses opts out and responds to new levels without rerouting",function()
    fixture(function(state)
        Q.game.Preparation=function() return {hub=true,mana=true,talents=0} end
        local ui=Q.UI; ui:RefreshPreparation(); Eq(ui.coach:IsShown(),true); Eq(ui.coachRow.key,"water")
        local generation=Q.generation
        ui.coachDismiss.scripts.OnClick(); Eq(ui.coach:IsShown(),false); Eq(Q.generation,generation)
        Q:Event("PLAYER_LEVEL_UP",12); ui:RefreshPreparation(); Eq(ui.coachRow.key,"trainer")
        state.char.preferences.preparation=false; ui:RefreshPreparation(); Eq(ui.coach:IsShown(),false)
        state.char.preferences.preparation=true; ui:RefreshPreparation(); Eq(ui.coach:IsShown(),true)
        local dead=UnitIsDeadOrGhost; UnitIsDeadOrGhost=function() return true end
        ui:RefreshPreparation(); Eq(ui.coach:IsShown(),false); UnitIsDeadOrGhost=dead
    end)
end)
