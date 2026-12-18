local _,Q=...
local R,U=Q.Undercity,Q.Util
local function scenario(fn)
    local saved={};for _,key in ipairs({"state","snapshot","knowledge","RequestPlan","game","plan","journeyPlan"}) do saved[key]=Q[key] end
    local data=Q.UndercityData
    local b=Q.HandbookUI;local tab,chain,selected=Q.UI.tab,b.chain,Q.Map.selected
    local k=Q.Knowledge.New();k.ready=true;k.revision=1
    k.Read=function(_,entity,id,key) if key=="name" then return "NPC "..id end end
    k.Spawns=function(_,entity,id) return {{mapID=1424,x=.62,y=.20,entity=entity,entityID=id}} end
    local function fact(id,level,pre)
        k.cache[id]={id=id,name="Quest "..id,minLevel=level,level=level,raceMask=8589934770,classMask=0,
            starters={{100}},finishers={{101}},targets={},preAll=pre,confidence="verified"}
    end
    fact(910001,29);fact(910002,30,{910001});fact(910003,10);fact(910004,29)
    Q.UndercityData=U.Copy(data)
    Q.UndercityData.chapters={
        {key="field",min=29,ru="Поле",en="Field",ruHint="Поле",enHint="Field",ids={910002}},
        {key="old",min=29,early=true,ru="Добор",en="Catch-up",ids={910003}},
        {key="group",min=29,group=true,ru="Группа",en="Group",ids={910004}},
    }
    Q.state=Q.State.New({},"uc-test");Q.knowledge=k;Q.RequestPlan=function() end
    local s={level=29,classID=3,raceID=96,faction="Horde",interface=16001,locale="ruRU",quests={},completed={},historyKnown=true,
        reputations={[68]=4613},items={},professions={},position={mapID=1424,x=.62,y=.20},offered={},dialogOffers={}}
    Q.snapshot=s;Q.game={Position=function() return s.position end};Q.plan={actions={},problems={},warnings={}};Q.journeyPlan=nil
    R.provider=nil
    local ok,err=pcall(fn,s,k,Q.state.char,b,fact)
    Q.UndercityData=data;R.provider=nil
    for key,value in pairs(saved) do Q[key]=value end
    Q.UI.tab=tab;b.chain=chain;Q.Map.selected=selected;Q.UI:Refresh()
    assert(ok,err)
end
Test("Undercity resolves prerequisites for a Skyborne hunter without overwriting completion",function()
    scenario(function(s,k,c)
        local progress=R.Current(s,false);Eq(progress.step.id,910001);Eq(progress.remainingRep,37387)
        assert(Q.Handbook.Start("undercity"));Eq(c.activeGuide,"undercity")
        s.quests[910001]={ready=false,objectives={{text="NPC 200",type="monster",finished=false}}}
        k.cache[910001].targets={{{200}}}
        Eq(Q.Handbook.Target().action,"objective");Eq(next(c.completed),nil)
        s.quests[910001].ready=true;Eq(Q.Handbook.Target().action,"turnin")
        s.quests[910001]=nil;s.completed[910001]=true
        Eq(R.Current(s,true).step.id,910003) -- level 30 continuation stays gated
        s.level=30;Eq(R.Current(s,true).step.id,910002)
        s.completed[910002]=true;s.completed[910003]=true
        Eq(R.Current(s,true).status,"waiting");Eq(c.activeGuide,"undercity")
        s.reputations[68]=42000;Q.Handbook.Reconcile(s);Eq(c.activeGuide,nil)
    end)
end)
Test("Undercity guards class faction level provider and unknown quest history",function()
    scenario(function(s,k,c)
        s.faction="Alliance";Eq(R.Current(s,false).status,"faction")
        s.faction="Horde";s.classID=8;Eq(R.Current(s,false).status,"class")
        s.classID=3;s.level=28;Eq(R.Current(s,false).status,"level")
        s.level=29;k.ready=false;Eq(R.Current(s,false).status,"provider")
        k.ready=true;s.historyKnown=false;Eq(R.Current(s,false).status,"waiting")
        s.dialogOffers[910001]=true;Eq(R.Current(s,false).step.id,910001)
        s.dialogOffers={};s.historyKnown=true;c.preferences.deferred[910001]={reason="manual"}
        Eq(R.Current(s,false).step.id,910003)
        c.preferences.excluded[910003]=true;Eq(R.Current(s,false).status,"waiting")
        c.preferences.deferred={};s.quests[910001]={ready=false,failed=true,objectives={}}
        Eq(R.Current(s,false).status,"waiting")
    end)
end)
Test("Undercity separates catch-up group and active mode from browsing",function()
    scenario(function(s,k,c,b)
        assert(Q.Handbook.Start("undercity"));Eq(c.undercityActiveMode,1)
        c.undercityMode=2;Eq(R.Target(true).id,910003);Eq(Q.Handbook.Target().id,910001)
        c.undercityMode=3;Eq(R.Target(true).id,910004);Eq(Q.Handbook.Target().id,910001)
        b:Open("chains");b.chain="undercity";b:Refresh()
        Eq(c.activeGuide,"undercity");Eq(c.undercityActiveMode,1)
        assert(b.details:GetText():find("37387",1,true));assert(b.cards[6]:IsShown())
        assert(Q.Handbook.Start("undercity"));Eq(c.undercityActiveMode,3)
        Q.Waypoints.Clear();Eq(c.activeGuide,nil)
    end)
end)
Test("Undercity models and targets follow unfinished goals and reject stale tasks",function()
    scenario(function(s,k,c)
        local accept=R.Target(true);Eq(Q.Guide.ActionNPC(accept,k,s,c.preferences).id,100)
        Eq(Q.Guide.PreviewNPCs(accept,k,s,c.preferences)[1].id,100)
        k.cache[910001].targets={{{200}}}
        s.quests[910001]={ready=false,objectives={{text="NPC 200",type="monster",finished=false}}}
        Eq(Q.Guide.ActionNPC(accept,k,s,c.preferences),nil)
        local work=R.Target(true);Eq(Q.Guide.ActionNPC(work,k,s,c.preferences).id,200)
        Eq(Q.Guide.PreviewNPCs(work,k,s,c.preferences)[1].id,200)
        s.quests[910001].ready=true
        Eq(Q.Guide.ActionNPC(work,k,s,c.preferences),nil)
        local ready=R.Target(true);Eq(Q.Guide.ActionNPC(ready,k,s,c.preferences).id,101)
        Q.Map.selected=ready;s.quests[910001]=nil;s.completed[910001]=true
        Q.Handbook.Reconcile(s);Eq(Q.Map.selected,nil)
    end)
end)
Test("Undercity object objectives never inherit the giver's creature target",function()
    scenario(function(s,k,c)
        k.cache[910001].targets={[2]={{300}}}
        s.quests[910001]={ready=false,objectives={{text="Object",type="object",finished=false}}}
        local task=R.Target(true)
        Eq(Q.Guide.ActionNPC(task,k,s,c.preferences),nil);Eq(#Q.Guide.PreviewNPCs(task,k,s,c.preferences),0)
    end)
end)
Test("Undercity item-use escort keeps the kitten as actor until the real turn-in",function()
    scenario(function(s,k,c,b,fact)
        fact(4506,49);k.cache[4506].sourceItem=12565;k.cache[4506].finishers={{9996}}
        Q.UndercityData.chapters={{key="cat",min=49,ids={4506}}};R.provider=nil
        s.level=54;s.quests[4506]={ready=false,objectives={{text="Return cat",type="event",finished=false}}}
        s.items[12565]=1
        local carrier=R.Target(true);Eq(carrier.location.mapID,1448);Eq(carrier.mechanicItem,12565)
        Eq(Q.Guide.ActionNPC(carrier,k,s,c.preferences),nil)
        s.items[12565]=0;Eq(Q.Guide.ActionNPC(carrier,k,s,c.preferences),nil)
        local escort=R.Target(true);Eq(Q.Guide.ActionNPC(escort,k,s,c.preferences).id,10042)
        Eq(Q.Guide.PreviewNPCs(escort,k,s,c.preferences)[1].id,10042)
        Eq(s.completed[4506],nil)
        s.quests[4506].ready=true;Eq(Q.Guide.ActionNPC(escort,k,s,c.preferences),nil)
        Eq(Q.Guide.ActionNPC(R.Target(true),k,s,c.preferences).id,9996)
    end)
end)
Test("Undercity cloth donations stop at level gates and never finish from inventory alone",function()
    scenario(function(s,k,c,b,fact)
        c.undercityMode=4
        for _,row in ipairs(Q.UndercityData.cloth) do
            fact(row.id,row.min);k.cache[row.id].finishers={{14729}}
            k.cache[row.id].preAll=row.id==7818 and {7813,7814,7817} or row.id==7819 and {7818} or nil
        end
        Eq(R.Target(true).id,7813)
        s.completed[7813]=true;s.completed[7814]=true;Eq(R.Current(s,false).status,"clothLevel")
        s.level=50;s.completed[7817]=true;Eq(R.Target(true).id,7818)
        s.completed[7818]=true;s.items[14047]=10000;Eq(R.Target(true).id,7819)
        Eq(R.Current(s,false).status,"next");Eq(s.reputations[68],4613)
        Eq(Q.Guide.ActionNPC(R.Target(true),k,s,c.preferences).id,14729)
        s.reputations[68]=42000;Eq(R.Current(s,false).status,"done")
    end)
end)
Test("Undercity missing objective locations stay unknown and rendering remains valid",function()
    scenario(function(s,k,c)
        k.Spawns=function() return {} end
        s.quests[910001]={ready=false,objectives={{text="Use the quest item",type="event",finished=false}}}
        local task=R.Target(true);Eq(task.location,nil)
        local step=Q.Guide.Step(task,s,k,c.preferences);assert(step.instruction)
        Eq(Q.Guide.ActionNPC(task,k,s,c.preferences),nil)
    end)
end)
Test("Undercity item starters navigate to verified drops then switch to the owned item",function()
    scenario(function(s,k,c)
        k.cache[910001].starters={[3]={400}}
        local read=k.Read
        k.Read=function(self,entity,id,key)
            if entity=="Item" and id==400 and key=="npcDrops" then return {500} end
            return read(self,entity,id,key)
        end
        s.items[400]=0
        local drop=R.Target(true);Eq(drop.id,910001);Eq(drop.undercityItemStage,"drop")
        Eq(drop.location.entityID,500);Eq(Q.Guide.ActionNPC(drop,k,s,c.preferences).id,500)
        Eq(Q.Guide.PreviewNPCs(drop,k,s,c.preferences)[1].id,500)
        assert(Q.Guide.PreviewNPCs(drop,k,s,c.preferences)[1].role:find("убей и обыщи",1,true))
        s.items[400]=1
        Eq(Q.Guide.ActionNPC(drop,k,s,c.preferences),nil)
        local bag=R.Target(true);Eq(bag.fromBag,true);Eq(bag.location,nil)
        assert(Q.Guide.Step(bag,s,k,c.preferences).instruction:find("правой кнопкой",1,true))
        Eq(Q.Guide.ActionNPC(bag,k,s,c.preferences),nil)
        Eq(s.completed[910001],nil)
        s.items[400]=nil;Eq(R.Target(true).undercityItemStage,"unknown")
    end)
end)
