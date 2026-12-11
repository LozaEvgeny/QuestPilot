local _,Q=...
local U=Q.Util
local function fixture(run)
    local saved={state=Q.state,snapshot=Q.snapshot,knowledge=Q.knowledge,game=Q.game,current=Q.CurrentTask}
    local globals={"C_QuestLog","C_Map","UnitGUID","IsInGroup","IsInRaid","UnitIsGroupLeader","UnitIsGroupAssistant",
        "GetRaidTargetIndex","SetRaidTarget","TargetUnit","InCombatLockdown","RegisterStateDriver","DEFAULT_CHAT_FRAME"}
    local old={};for _,name in ipairs(globals) do old[name]=_G[name] end
    local c={target=9999,found=7358,marks={},calls=0,combat=false,group=false,raid=false,leader=false}
    local s={quests={[3341]={title="Да сгинет Хладовей",ready=false,objectives={
        {type="item",text="Череп Холодоноса: 0/1",finished=false,numFulfilled=0,numRequired=1}}}},
        completed={},items={},level=40,classID=7,raceID=2,faction="Horde",historyKnown=true,position={mapID=1413,x=.5,y=.9}}
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    k.cache[3341]={id=3341,name="Bring the End",targets={[3]={{10420}}},finishers={{2308}}}
    k.cache[800102]={id=800102,name="Two bosses",targets={{{7358},{9999}}}}
    local data={Npc={[7358]={name="Амненнар Хладовей",minLevel=41,maxLevel=41},[9999]={name="Другой противник"}},
        Item={[10420]={name="Череп Холодоноса",npcDrops={7358}}}}
    local read=k.Read;k.Read=function(self,kind,id,key)
        local row=(data[kind] or {})[id];if row then return row[key] end;return read(self,kind,id,key)
    end
    Q.state=Q.State.New({},"target-skull");Q.snapshot=s;Q.knowledge=k;Q.game={}
    c.task={id=3341,action="objective",location={mapID=1413,x=.5,y=.9,entity="Npc",entityID=7358}}
    Q.CurrentTask=function() return c.task end
    C_QuestLog={};C_Map={}
    UnitGUID=function(unit) return unit=="target" and c.target and "Creature-0-0-0-0-"..c.target.."-001" end
    IsInGroup=function() return c.group end;IsInRaid=function() return c.raid end
    UnitIsGroupLeader=function() return c.leader end;UnitIsGroupAssistant=function() return false end
    GetRaidTargetIndex=function() return c.marks[c.target] end
    InCombatLockdown=function() return c.combat end
    SetRaidTarget=function() error("No protected mark calls from addon Lua") end
    TargetUnit=function() error("No protected target calls from addon Lua") end
    DEFAULT_CHAT_FRAME={AddMessage=function(_,line) c.message=line end}
    local driven={}
    RegisterStateDriver=function(frame,attribute,rule)
        assert(not c.combat,"state-driver write in combat")
        frame.stateDriver={attribute,rule};driven[frame]=rule
        frame.shown=rule~="hide" and not c.combat
    end
    local v=Q.HintUI;v:Build();v:ClearCreature();v.targetRule=nil
    local getLeft,getTop=v.npcPanel.GetLeft,v.npcPanel.GetTop
    v.npcPanel.GetLeft=function() return 800 end;v.npcPanel.GetTop=function() return 600 end
    c.driverTick=function() for f,rule in pairs(driven) do f.shown=rule~="hide" and not c.combat end end
    -- Emulate only the documented secure commands and native set-unmarked
    -- dispatch, never interpret addon data as Lua or call protected APIs.
    c.click=function(button,afterTarget,mouse)
        mouse=mouse or "LeftButton"
        button.scripts.PreClick(button,mouse,false)
        if button.attributes.type=="macro" then
            for line in button.attributes.macrotext:gmatch("[^\n]+") do
                if line=="/stopmacro [combat]" then if c.combat then break end
                elseif line=="/cleartarget" then c.target=nil
                elseif line:match("^/targetexact ") then c.target=c.found;if afterTarget then afterTarget() end
                elseif line=="/stopmacro [noexists]" then if not c.target then break end
                elseif line:match("^/click ") then
                    local mark=button.targetMarker
                    Eq(line,"/click "..button.markerName.." LeftButton")
                    mark.scripts.PreClick(mark,"LeftButton",false)
                    if mark.attributes.type=="raidtarget" and not c.marks[c.target] then
                        Eq(mark.attributes.unit,"target");Eq(mark.attributes.action,"set-unmarked")
                        c.marks[c.target]=mark.attributes.marker;c.calls=c.calls+1
                    end
                else error("Unexpected target macro command") end
            end
        end
        button.scripts.PostClick(button,mouse,false)
        Eq(button.targetMarker.attributes.type,nil);Eq(button.clickExpected,nil)
    end
    local before=U.JSON(Q.state.char)
    local ok,err=pcall(run,v,s,k,c,data)
    local after=U.JSON(Q.state.char)
    c.combat=false;v:ClearCreature();v.frame:Hide();v.targetRule=nil
    v.npcPanel.GetLeft=getLeft;v.npcPanel.GetTop=getTop
    Q.state=saved.state;Q.snapshot=saved.snapshot;Q.knowledge=saved.knowledge;Q.game=saved.game;Q.CurrentTask=saved.current
    for _,name in ipairs(globals) do _G[name]=old[name] end
    Q.UI:Refresh()
    assert(ok,err);Eq(after,before,"Target click changed quest route or preferences")
end

Test("sword click targets and skull marks the hint NPC independently of HUD and preserves existing marks",function()
    fixture(function(v,s,k,c)
        c.task={id=800102,action="objective"}
        v:Open(3341);local b=v.npcTargetButton
        Eq(b:IsVisible(),true);Eq(b.displayedNPC.id,7358);Eq(b.targetMarker.attributes.marker,8)
        c.click(b);Eq(c.target,7358);Eq(c.marks[7358],8);Eq(c.calls,1)
        c.click(b);Eq(c.calls,1)
        c.marks[7358]=6;c.click(b);Eq(c.marks[7358],6);Eq(c.calls,1)
        c.found=nil;c.target=9999;c.click(b);Eq(c.target,nil);Eq(c.marks[9999],nil)
        assert(c.message:find("Амненнар Хладовей",1,true))
        c.found=9999;c.click(b);Eq(c.marks[9999],nil)
        c.found=7358;c.marks[7358]=nil;c.group=true;c.raid=true;c.click(b);Eq(c.marks[7358],nil)
        c.leader=true;c.click(b);Eq(c.marks[7358],8)
        c.marks[7358]=nil;c.target=9999;c.click(b,nil,"RightButton");Eq(c.target,9999);Eq(c.marks[7358],nil)
    end)
end)

Test("taming eye and sword share the beast and reject a completed goal between secure clicks",function()
    fixture(function(v,s,k,c,data)
        Q.game.Position=function() return s.position end
        local id=94978;local trial=Q.HunterTaming[id]
        k.cache[id]={id=id,classMask=4,area=-261,sourceItem=trial.itemID,targets={{{trial.npcID,nil,17}}}}
        data.Npc[trial.npcID]={name="Ветроозерный краб"}
        s.quests={[id]={title="Укрощение зверя",ready=false,objectives={
            {type="event",text="Приручите ползуна Песни Ветра",finished=false,numFulfilled=0,numRequired=1}}}}
        c.task={id=id,action="objective",location={mapID=2521,x=.517,y=.725}}
        Q.UI:RenderTracker();assert(Q.CreaturePreview.eye:IsShown());Eq(Q.UI:TargetNPC().id,trial.npcID)
        v:Open(id);Eq(v.npcID,trial.npcID);Eq(v.npcTargetButton.displayedNPC.id,trial.npcID)
        c.found=trial.npcID;c.click(Q.UI.npcFind);Eq(c.marks[trial.npcID],8)
        c.marks[trial.npcID]=nil
        c.click(v.npcTargetButton,function()s.quests[id].objectives[1].finished=true end)
        Eq(c.marks[trial.npcID],nil)
        Q.UI:RenderTracker();assert(not Q.CreaturePreview.eye:IsShown());assert(not Q.UI.npcControls:IsShown())
    end)
end)

Test("sword follows the selected portrait and refuses completed abandoned unsafe or stale quests",function()
    fixture(function(v,s,k,c,data)
        s.quests[800102]={title="Two bosses",ready=false,objectives={
            {type="monster",text="Амненнар Хладовей: 0/1",finished=false},
            {type="monster",text="Другой противник: 0/1",finished=false}}}
        v:Open(800102);v:CycleCreature(1);local b=v.npcTargetButton
        Eq(b.displayedNPC.id,9999);c.found=9999;c.click(b);Eq(c.marks[9999],8)
        c.marks[9999]=nil;s.quests[800102].objectives[2].finished=true
        c.click(b);Eq(c.marks[9999],nil) -- completed after rendering
        v:Refresh();Eq(b.displayedNPC.id,7358)
        c.found=7358;c.click(b,function() v.id=3341;v.npcQuest=3341 end)
        Eq(c.marks[7358],nil) -- different quest with the same NPC must not inherit the click
        v:Open(3341);s.quests[3341]=nil;c.click(b);Eq(c.marks[7358],nil)
        v:Refresh();Eq(b:IsShown(),false);Eq(b.attributes.type,nil)
        v:Open(800102);data.Npc[7358].name="Bad\n/quit";v:Refresh()
        Eq(b.displayedNPC,nil);Eq(b.attributes.macrotext,nil);Eq(b:IsShown(),false)
        Eq(Q.Automation.TargetMacro("Valid NPC","ArbitraryButton"),nil)
        Eq(Q.Automation.TargetMacro("Valid NPC","QuestPilotHintTargetSkull\n/quit"),nil)
    end)
end)

Test("skullcap vendor eye and sword share the live purchase objective and stop after buying",function()
    fixture(function(v,s,k,c,data)
        Q.game.Position=function() return s.position end
        data.Npc[4554]={name="Шатенн Гризетт"}
        s.locale="ruRU";s.quests={[97291]={title="Неизбывные мучения",ready=false,objectives={
            {type="item",text="Ядовитая черепоганка: 0/1",finished=false},
            {type="item",text="Жгуч-трава: 1/1",finished=true},
            {type="item",text="Субстанция агонии: 1/1",finished=true}}}}
        c.task=Q.Journeys.Quest(97292,k,s,Q.state.char.preferences).task
        Q.UI:RenderTracker();assert(Q.CreaturePreview.eye:IsShown());Eq(Q.UI:TargetNPC().id,4554)
        v:Open(97291);Eq(v.npcID,4554);Eq(v.npcTargetButton.displayedNPC.id,4554)
        c.found=4554;c.click(Q.UI.npcFind);Eq(c.marks[4554],8)
        c.marks[4554]=nil;c.found=9999;c.click(v.npcTargetButton);Eq(c.marks[9999],nil)
        c.found=4554;c.click(v.npcTargetButton,function()s.quests[97291].objectives[1].finished=true end)
        Eq(c.marks[4554],nil)
        Q.UI:RenderTracker();assert(not Q.CreaturePreview.eye:IsShown());assert(not Q.UI.npcControls:IsShown())
        v:Refresh();assert(not v.npcTargetButton:IsShown())
    end)
end)

Test("hint sword is isolated from live hint layout and hides across combat tabs dragging and closing",function()
    fixture(function(v,s,k,c)
        v:Open(3341);local b=v.npcTargetButton
        Eq(b.parent,UIParent);Eq(b.targetMarker.parent,UIParent);Eq(b.point[2],UIParent)
        Eq(b.stateDriver[2],"[combat] hide; show")
        v.goalsTab.scripts.OnClick();Eq(b:IsShown(),false)
        v.hintTab.scripts.OnClick();Eq(b:IsShown(),true)
        v.frame.scripts.OnDragStart();Eq(b:IsShown(),false)
        v.frame.scripts.OnDragStop();Eq(b:IsShown(),true)
        v.frame.scripts.OnDragStart();v.frame:Hide();v.frame.scripts.OnHide()
        v:Open(3341);Eq(b:IsShown(),true);Eq(v.dragging,false)
        c.combat=true;c.driverTick();Eq(b:IsShown(),false)
        local mt=getmetatable(b).__index;local methods={}
        for _,name in ipairs({"SetPoint","ClearAllPoints","SetSize","SetFrameLevel","Show","Hide"}) do
            methods[name]=mt[name];mt[name]=function(self,...)
                assert(self~=b and self~=b.targetMarker,"protected layout write in combat")
                return methods[name](self,...)
            end
        end
        local ok,err=pcall(function()
            v:Refresh();v:PositionTargetButton();v.frame:Hide();v.frame.scripts.OnHide()
        end)
        for name,fn in pairs(methods) do mt[name]=fn end
        assert(ok,err)
        c.combat=false;c.driverTick();v.frame.scripts.OnEvent()
        Eq(b:IsShown(),false);Eq(b.attributes.type,nil)
        v:Open(3341);Eq(b:IsShown(),true)
    end)
end)

Test("main sword uses skull for objective and retains square for quest hand-in",function()
    fixture(function(v,s,k,c)
        local ui=Q.UI;ui.tracker:Show();ui:RefreshNPC(200)
        local b=ui.npcFind
        Eq(b.targetMarker.attributes.marker,8);c.click(b);Eq(c.marks[7358],8)
        c.task.action="turnin";s.quests[3341].ready=true
        ui:RefreshNPC(200);Eq(b.targetMarker.attributes.marker,6)
        -- A route change before clicking cannot use the stale configured macro.
        c.target=9999;c.task={id=800102,action="objective"};c.click(b);Eq(c.target,9999)
    end)
end)
