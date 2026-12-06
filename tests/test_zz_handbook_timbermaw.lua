local _,Q=...
local H,U=Q.Handbook,Q.Util
local function fixture(fn)
    local keys={"state","snapshot","knowledge","plan","journeyPlan","RequestPlan","game","pending"}
    local saved={};for _,name in ipairs(keys) do saved[name]=Q[name] end
    local b=Q.HandbookUI
    local tab,chain,selected=Q.UI.tab,b.chain,Q.Map.selected
    local hidden=Q.UI.exportFrame and Q.UI.exportFrame:IsShown()
    if Q.UI.exportFrame then Q.UI.exportFrame:Hide() end
    Q.state=Q.State.New({},"timbermaw-test")
    Q.snapshot={level=55,classID=7,raceID=6,faction="Horde",quests={},completed={},items={[21377]=0,[21383]=0},
        reputations={[576]=-3500},historyKnown=true,position={mapID=1448,x=.5,y=.85},professions={},offered={},locale="ruRU"}
    Q.knowledge=Q.Knowledge.New();Q.knowledge:Connect(nil);Q.knowledge:Index()
    Q.plan={actions={},problems={},warnings={}};Q.journeyPlan=nil;Q.RequestPlan=function() end
    Q.game={Position=function() return Q.snapshot.position end}
    local ok,err=pcall(fn,Q.snapshot,Q.state.char,b)
    b.preview:Close();Q.CreaturePreview:Close()
    for _,name in ipairs(keys) do Q[name]=saved[name] end
    Q.UI.tab=tab;b.chain=chain;Q.Map.selected=selected;Q.UI:Refresh()
    if Q.UI.exportFrame then Q.UI.exportFrame:SetShown(hidden==true) end
    assert(ok,err)
end

Test("timbermaw passage uses actual standing and never invents rep or requires neutral",function()
    fixture(function(s,c)
        local p=H.Progress(s,"timbermaw");Eq(p.remaining,500);Eq(p.step.id,8460)
        s.reputations[576]=-42000;Eq(H.Progress(s,"timbermaw").remaining,39000)
        s.reputations[576]=nil;Eq(H.Progress(s,"timbermaw").status,"unknown");assert(not H.Start("timbermaw"))
        s.reputations[576]=-3000;Eq(H.Progress(s,"timbermaw").status,"done");assert(not H.Start("timbermaw"))
        s.reputations[576]=-3001;s.level=44;Eq(H.Progress(s,"timbermaw").status,"level")
        s.level=55;c.timbermawCamp=3;Eq(H.Progress(s,"timbermaw").status,"tunnel")
        c.timbermawGoal=2;s.reputations[576]=-3000;Eq(H.Progress(s,"timbermaw").step.id,8464)
        c.timbermawCamp={};c.timbermawGoal=math.huge
        local ci,gi=H.TimbermawOptions(s);Eq(ci,1);Eq(gi,1)
        s.faction="Alliance";c.timbermawGoal=2;Eq(H.Progress(s,"timbermaw").status,"next")
    end)
end)

Test("timbermaw accepts kills turns in and repeats without completing from arrival or saved repeat flags",function()
    fixture(function(s,c)
        assert(H.Start("timbermaw"));local task=H.Target();Eq(task.guideAction,"accept")
        Eq(H.NPC(task,Q.knowledge,s).id,11554)
        s.position=U.Copy(task.location);H.Reconcile(s);Eq(H.Target().guideAction,"accept")
        s.quests[8460]={ready=false,objectives={{text="Воин: 6/6",finished=true},{text="Землепроходец: 2/6",finished=false},{text="Садовник: 0/6",finished=false}}}
        Eq(H.NPC(task,Q.knowledge,s),nil)
        task=H.Target();Eq(task.location.entityID,7155);Eq(task.guideAction,"objective")
        local step=Q.Guide.Step(task,s,Q.knowledge,c.preferences);Eq(#step.objectives,2);Eq(step.objectives[1],"Землепроходец: 2/6")
        s.quests[8460].objectives[2].finished=true;Eq(H.NPC(task,Q.knowledge,s),nil)
        task=H.Target();Eq(task.location.entityID,7154)
        s.quests[8460].objectives[3].finished=true
        Eq(H.Target().location.entityID,11554,"all kills complete before the ready flag refreshes")
        s.quests[8460].ready=true;Eq(H.Target().location.entityID,11554)
        s.quests[8460]=nil;s.completed[8460]=true;s.items[21377]=10
        task=H.Target();Eq(task.id,8466);Eq(task.guideAction,"turnin")
        s.completed[8466]=true;s.items[21377]=5;Eq(H.Target().guideAction,"turnin")
        s.items[21377]=0;Eq(H.Target().guideAction,"objective");Eq(H.Target().location.entityID,7153)
        Eq(next(c.completed),nil)
        s.reputations[576]=-3000;H.Reconcile(s);Eq(c.activeGuide,nil);Eq(H.Target(),nil)
    end)
end)

Test("timbermaw retains selected camp after turn-in reload and independent handbook browsing",function()
    fixture(function(s,c,b)
        s.quests[8461]={ready=true};assert(H.Start("timbermaw"));Eq(c.timbermawActiveCamp,2)
        s.quests[8461]=nil;s.completed[8461]=true
        Eq(H.Target().location.entityID,7156)
        Q.state=Q.State.New(Q.state.root,"timbermaw-test");c=Q.state.char
        Eq(c.activeGuide,"timbermaw");Eq(H.Target().location.entityID,7156)
        b:Open("chains");b.cards[4].scripts.OnClick();b.camp.scripts.OnClick()
        Eq(H.Progress(s,"timbermaw").status,"tunnel");Eq(H.Target().location.entityID,7156)
        Eq(c.activeGuide,"timbermaw")
        c.timbermawGoal=6;s.reputations[576]=-3000
        H.Reconcile(s);Eq(c.activeGuide,nil) -- active goal is still passage, not the browsed Exalted goal
    end)
end)

Test("timbermaw further goals preserve completed introductions and repeatable level gates",function()
    fixture(function(s,c)
        c.timbermawGoal=6;c.timbermawCamp=3;s.level=49;s.reputations[576]=21000
        s.completed[8464]=true;s.completed[8469]=true;s.items[21383]=10
        local p=H.Progress(s,"timbermaw");Eq(p.index,2);Eq(p.action,"objective")
        assert(H.TimbermawInstruction(p,s):find("50",1,true))
        assert(H.TimbermawInstruction(p,s):find("уже не дают",1,true))
        s.level=50;Eq(H.Progress(s,"timbermaw").action,"turnin")
        s.items[21383]=nil;s.quests[8469]={ready=true};Eq(H.Progress(s,"timbermaw").action,"turnin")
        s.quests={};s.items[21383]=0;s.reputations[576]=42000;Eq(H.Progress(s,"timbermaw").status,"done")
        c.timbermawCamp=1;c.timbermawGoal=2;s.reputations[576]=-2000;s.historyKnown=false
        assert(H.Progress(s,"timbermaw").uncertain)
        s.quests[8466]={ready=false};Eq(H.Progress(s,"timbermaw").index,2)
    end)
end)

Test("timbermaw card and HUD share actors and clear obsolete preview and targeting macros",function()
    fixture(function(s,c,b)
        b:Open("chains");local before=U.JSON(c);b.cards[4].scripts.OnClick();Eq(U.JSON(c),before)
        Eq(b:TargetNPC().id,11554);Eq(b.preview:Choices()[1].id,11554);assert(b.preview.eye:IsShown())
        local model=b.preview.model;local old,clear=model.SetCreature,model.ClearModel;local shown
        model.ClearModel=function() end
        model.SetCreature=function(_,id) shown=id end
        b.preview:Open(true);model.SetCreature=old;model.ClearModel=clear;Eq(shown,11554,"model request")
        assert(H.Start("timbermaw"));Eq(Q.UI:TargetNPC().id,11554)
        local target=b.npcTargetButton;target:Show() -- emulate the visibility driver's out-of-combat result
        target.scripts.PreClick(target,"LeftButton",false);assert(target.attributes.macrotext)
        local previous=H.Target("timbermaw",true)
        local point=Q.Guide.PreviewDestination(previous,11554,Q.knowledge,s,c.preferences)
        assert(point and point.location.mapID==1448)
        s.quests[8460]={ready=false,objectives={{finished=false}}}
        target.scripts.PreClick(target,"LeftButton",false);Eq(target.attributes.type,nil)
        Eq(Q.Guide.RefreshPreviewDestination(point,previous,Q.knowledge,s,c.preferences),nil)
        b:Refresh();assert(not b.preview.frame:IsShown());Eq(b:TargetNPC().id,7153)
        Eq(b.preview:Choices()[1].id,7153);Eq(Q.UI:TargetNPC().id,7153)
        b.cards[1].scripts.OnClick();assert(not b.preview.eye:IsShown());Eq(b:TargetNPC(),nil)
        Eq(c.activeGuide,"timbermaw")
        b:Open("professions");assert(not b.cards[4]:IsShown());assert(not b.camp:IsShown())
    end)
end)

Test("timbermaw coordinate links whitelist destinations preserve routes and reject stale hostile or combat clicks",function()
    fixture(function(s,c,b)
        local oldNavigate,oldMap,oldCombat=Q.PathBridge.Navigate,Q.Map.Open,InCombatLockdown
        local walked,mapped
        Q.PathBridge.Navigate=function(_,task,follow) assert(not follow);walked=task;return true end
        Q.Map.Open=function(_,task) mapped=task end
        local ok,err=pcall(function()
            b:Open("chains");b.cards[4].scripts.OnClick()
            local key=b.repLinkList[1];local before=U.JSON(c)
            assert(b:TravelReputationPoint(key,"LeftButton"));Eq(walked.location.entityID,11554);Eq(U.JSON(c),before)
            assert(b:TravelReputationPoint(key,"RightButton"));Eq(mapped.location.mapID,1448)
            assert(not b:TravelReputationPoint("qprep:999:999","LeftButton"))
            assert(not b:TravelReputationPoint(key,"MiddleButton"))
            local winter
            for link,p in pairs(b.repLinks) do if p.mapID==1452 then winter=link end end
            assert(winter);assert(not b:TravelReputationPoint(winter,"LeftButton"))
            InCombatLockdown=function() return true end;assert(not b:TravelReputationPoint(key,"LeftButton"))
            InCombatLockdown=oldCombat
            s.quests[8460]={ready=false};assert(not b:TravelReputationPoint(key,"LeftButton"))
            assert(not b:TravelReputationPoint(key,"LeftButton")) -- old render's token was invalidated
            s.reputations[576]=-3000;b:Refresh()
            for link,p in pairs(b.repLinks) do if p.mapID==1452 then winter=link end end
            assert(b:TravelReputationPoint(winter,"LeftButton"));Eq(walked.location.mapID,1452)
        end)
        Q.PathBridge.Navigate=oldNavigate;Q.Map.Open=oldMap;InCombatLockdown=oldCombat
        assert(ok,err)
    end)
end)

Test("timbermaw reputation snapshot uses cumulative standing with legacy fallback and bag-only counts",function()
    local modern,legacy,item=C_Reputation,GetFactionInfoByID,C_Item
    local ok,err=pcall(function()
        local game=Q.GameAdapter.New(Q.State.New({},"rep-api"))
        C_Reputation={GetFactionDataByID=function(id) Eq(id,576);return {currentStanding=-3500,reaction=2} end}
        GetFactionInfoByID=function() return "Timbermaw","",2,-6000,-3000,-3800 end
        C_Item={GetItemCount=function(id,bank) assert(bank==false);return id==21377 and 9 or 0 end}
        local s=game:Snapshot();Eq(s.reputations[576],-3500);Eq(s.items[21377],9);Eq(s.items[21383],0)
        C_Reputation=nil;Eq(game:Reputation(576),-3800)
        GetFactionInfoByID=nil;Eq(game:Reputation(576),nil)
        C_Reputation={GetFactionDataByID=function() return {currentStanding=0/0} end};Eq(game:Reputation(576),nil)
    end)
    C_Reputation=modern;GetFactionInfoByID=legacy;C_Item=item
    assert(ok,err)
end)
