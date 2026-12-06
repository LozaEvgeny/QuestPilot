local _,Q=...
local U,H=Q.Util,Q.Handbook
local key="gnomeregan_teleport"
local function fixture(run)
    local saved={};for _,name in ipairs({"state","snapshot","knowledge","plan","journeyPlan","RequestPlan","game"}) do saved[name]=Q[name] end
    local globals={"InCombatLockdown","UnitIsDeadOrGhost","UnitGUID","GetRaidTargetIndex","IsInGroup","IsInRaid",
        "UnitIsGroupLeader","UnitIsGroupAssistant","RegisterStateDriver","TargetUnit","SetRaidTarget","DEFAULT_CHAT_FRAME"}
    local old={};for _,name in ipairs(globals) do old[name]=_G[name] end
    local c={marks={},found=3412,combat=false,group=false,raid=false,leader=false,models={}}
    local b=Q.HandbookUI
    local tab,chain,selected=Q.UI.tab,b.chain,Q.Map.selected
    local exportShown=Q.UI.exportFrame and Q.UI.exportFrame:IsShown()
    if Q.UI.exportFrame then Q.UI.exportFrame:Hide() end
    Q.state=Q.State.New({},"handbook-actors");Q.plan={actions={},problems={},warnings={}};Q.journeyPlan=nil
    Q.snapshot={level=55,classID=7,raceID=6,faction="Horde",quests={},completed={},items={},historyKnown=true,
        position={mapID=1454,x=.75,y=.25},professions={},offered={},locale="ruRU"}
    local s=Q.snapshot
    local k=Q.Knowledge.New();k:Connect(nil);k:Index();Q.knowledge=k
    local names={[3412]="Ногг",[3413]="Совик",[7853]="Скути"}
    local read=k.Read;k.Read=function(self,kind,id,field)
        if kind=="Npc" and field=="name" then return names[id] end
        return read(self,kind,id,field)
    end
    Q.RequestPlan=function() end;Q.game={Position=function() return s.position end}
    InCombatLockdown=function() return c.combat end;UnitIsDeadOrGhost=function() return c.dead or false end
    UnitGUID=function(unit) return unit=="target" and c.target and "Creature-0-0-0-0-"..c.target.."-001" end
    GetRaidTargetIndex=function() return c.marks[c.target] end
    IsInGroup=function() return c.group end;IsInRaid=function() return c.raid end
    UnitIsGroupLeader=function() return c.leader end;UnitIsGroupAssistant=function() return false end
    TargetUnit=function() error("No targeting from addon Lua") end
    SetRaidTarget=function() error("No marking from addon Lua") end
    DEFAULT_CHAT_FRAME={AddMessage=function(_,line) c.message=line end}
    local driven={}
    RegisterStateDriver=function(frame,attribute,rule)
        assert(not c.combat);frame.stateDriver={attribute,rule};driven[frame]=rule
        frame.shown=rule~="hide" and not c.combat
    end
    c.tick=function() for f,rule in pairs(driven) do f.shown=rule~="hide" and not c.combat end end
    b:Build(Q.UI.frame);b.targetRule=nil
    local left,top=b.frame.GetLeft,b.frame.GetTop
    b.frame.GetLeft=function() return 100 end;b.frame.GetTop=function() return 800 end
    local modelSaved={}
    for _,p in ipairs({Q.CreaturePreview,b.preview}) do
        local m=p.model;local methods={}
        for _,name in ipairs({"ClearModel","SetCreature","GetModelFileID"}) do methods[name]=m[name] end
        modelSaved[#modelSaved+1]={m=m,methods=methods}
        m.ClearModel=function() m.testFile=0 end
        m.SetCreature=function(_,id) c.models[#c.models+1]=id;m.testFile=1 end
        m.GetModelFileID=function() return m.testFile end
    end
    -- Simulate only the two secure dispatches, including a change between them.
    c.click=function(button,afterTarget,mouse)
        mouse=mouse or "LeftButton"
        button.scripts.PreClick(button,mouse,false)
        if not c.combat and button.attributes.type=="macro" then
            Eq(button.attributes.macrotext,Q.Automation.TargetMacro(button.clickExpected.name,button.markerName))
            c.target=c.found
            if afterTarget then afterTarget() end
            if c.target then
                local mark=button.targetMarker
                mark.scripts.PreClick(mark,"LeftButton",false)
                if mark.attributes.type=="raidtarget" and not c.marks[c.target] then
                    Eq(mark.attributes.action,"set-unmarked");c.marks[c.target]=mark.attributes.marker
                end
            end
        end
        button.scripts.PostClick(button,mouse,false)
    end
    b.chain=key;b:Open("chains");Q.UI.tracker:Show()
    local ok,err=pcall(run,s,Q.state.char,b,c,k,names)
    c.combat=false;Q.CreaturePreview:Close();b.preview:Close();b.frame:Hide();b:SyncTargetButton()
    for _,row in ipairs(modelSaved) do
        for _,name in ipairs({"ClearModel","SetCreature","GetModelFileID"}) do row.m[name]=row.methods[name] end
    end
    b.frame.GetLeft=left;b.frame.GetTop=top;b.targetRule=nil
    for name,value in pairs(saved) do Q[name]=value end
    Q.journeyPlan=saved.journeyPlan;Q.RequestPlan=saved.RequestPlan
    for _,name in ipairs(globals) do _G[name]=old[name] end
    Q.UI.tab=tab;b.chain=chain;Q.Map.selected=selected;Q.UI:Refresh()
    if Q.UI.exportFrame then Q.UI.exportFrame:SetShown(exportShown==true) end
    assert(ok,err)
end

Test("useful quest card previews and marks its NPC without starting or changing the route",function()
    fixture(function(s,char,b,c)
        Q.Waypoints.Set({mapID=1413,x=.5,y=.5,title="Existing route"})
        char.preferences.compact=true;Q.UI.tracker:Hide();b:Refresh()
        local before=U.JSON(char)
        assert(b.preview.eye:IsShown());b.preview:Open(true);Eq(c.models[#c.models],3412)
        b.preview:Loaded();assert(b.preview.loaded)
        assert(b.npcTargetButton:IsVisible());c.click(b.npcTargetButton);Eq(c.marks[3412],6)
        Eq(U.JSON(char),before)
        local destination=b.preview.destination
        assert(destination and destination.previewNPC==3412 and destination.guideID==key)
        assert(Q.Guide.RefreshPreviewDestination(destination,Q:CurrentTask(),Q.knowledge,s,char.preferences))
        s.quests[2841]={ready=false}
        Eq(Q.Guide.RefreshPreviewDestination(destination,Q:CurrentTask(),Q.knowledge,s,char.preferences),nil)
        b:Refresh();assert(not b.preview.frame:IsShown());Eq(b.npcTargetButton.displayedNPC.id,3413)
        b.preview:Open(true);Eq(c.models[#c.models],3413)
    end)
end)

Test("handbook HUD and card actors follow acceptance delivery calibration and completion",function()
    fixture(function(s,char,b,c)
        assert(H.Start(key))
        local function actor(id)
            Q.UI:Refresh();Eq(Q.UI:TargetNPC().id,id);assert(Q.UI.npcControls:IsShown())
            Eq(Q.UI.npcFind.targetMarker.attributes.marker,6)
            Eq(b.npcTargetButton.displayedNPC.id,id)
            assert(Q.CreaturePreview.eye:IsShown());Q.CreaturePreview:Open(true)
            Eq(c.models[#c.models],id);Q.CreaturePreview:Close()
            c.found=id;c.click(Q.UI.npcFind);Eq(c.marks[id],6)
        end
        actor(3412)
        local old=H.Target();s.quests[2841]={ready=false};Eq(H.NPC(old,Q.knowledge,s),nil);actor(3413)
        s.quests[2842]={ready=false};actor(7853)
        s.quests[2842].ready=true;actor(7853)
        s.quests[2842]=nil;s.completed[2842]=true;actor(7853)
        s.quests[2843]={ready=false};actor(7853)
        s.quests[2843].ready=true;actor(7853)
        s.quests[2843]=nil;s.completed[2843]=true;H.Reconcile(s);Q.UI:Refresh()
        Eq(char.activeGuide,nil);assert(not Q.UI.npcControls:IsShown())
        assert(not Q.CreaturePreview.eye:IsShown());assert(not b.preview.eye:IsShown())
        assert(not b.npcTargetButton:IsVisible());Eq(s.completed[2841],nil)
    end)
end)

Test("handbook sword rejects stale wrong unsafe unavailable combat and unauthorized targets",function()
    fixture(function(s,char,b,c,k,names)
        local button=b.npcTargetButton
        c.found=nil;c.click(button);Eq(next(c.marks),nil)
        c.found=999;c.click(button);Eq(next(c.marks),nil)
        c.found=3412;c.group=true;c.raid=true;c.click(button);Eq(next(c.marks),nil)
        c.leader=true;c.click(button);Eq(c.marks[3412],6)
        c.marks[3412]=8;c.click(button);Eq(c.marks[3412],8)
        c.marks={};c.combat=true;c.tick();b:Refresh();c.click(button);Eq(next(c.marks),nil)
        assert(not button:IsShown());c.combat=false;c.tick();b:Refresh()
        c.click(button,function() s.quests[2841]={ready=false} end);Eq(next(c.marks),nil)
        b:Refresh();Eq(button.displayedNPC.id,3413)
        s.quests[2842]={ready=false};c.found=3413;c.click(button);Eq(next(c.marks),nil)
        b:Refresh();Eq(button.displayedNPC.id,7853)
        names[7853]="Скути\n/cast Hearthstone";b:Refresh();Eq(button.displayedNPC,nil)
        names[7853]=nil;b:Refresh();Eq(button.displayedNPC.name,"Скути")
        s.locale="deDE";b:Refresh();Eq(button.displayedNPC,nil)
        s.locale="ruRU";s.faction="Alliance";b:Refresh();assert(not button:IsShown())
        Eq(H.NPC({guideID="invalid",id=2841,guideIndex=1,guideAction="accept"},k,s),nil)
    end)
end)

Test("handbook actor controls close with their card and never attach to arbitrary coordinates",function()
    fixture(function(s,char,b,c)
        b.preview:Open(true);assert(b.preview.frame:IsShown())
        b.cards[1].scripts.OnClick();assert(not b.preview.eye:IsShown());assert(not b.npcTargetButton:IsShown())
        b.cards[3].scripts.OnClick();assert(b.preview.eye:IsShown());assert(b.npcTargetButton:IsShown())
        b.preview:Open(true);Q.UI.settings:Show();c.click(b.npcTargetButton);Eq(next(c.marks),nil)
        b.frame.scripts.OnUpdate(b.frame,.3)
        assert(not b.preview.frame:IsShown());assert(not b.npcTargetButton:IsShown())
        Q.UI.settings:Hide();b:Refresh();assert(b.npcTargetButton:IsShown())
        b.preview:Open(true);Q.UI.frame:Hide()
        b.frame.scripts.OnUpdate(b.frame,.3);b.preview:Update(.3)
        assert(not b.preview.frame:IsShown());assert(not b.npcTargetButton:IsShown())
        Q.UI.frame:Show();b:Refresh();c.dead=true;b:Refresh();assert(not b.npcTargetButton:IsShown())
        c.dead=false;Q.Waypoints.Set({mapID=1454,x=.76,y=.254,title="Ногг"})
        Q.UI:Refresh();assert(not Q.UI.npcControls:IsShown());assert(not Q.CreaturePreview.eye:IsShown())
        b:Open("professions");assert(not b.preview.eye:IsShown());assert(not b.npcTargetButton:IsShown())
    end)
end)
