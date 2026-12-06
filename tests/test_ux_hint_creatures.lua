local _,Q=...
local U=Q.Util
local function fixture(run)
    local saved={state=Q.state,snapshot=Q.snapshot,knowledge=Q.knowledge,game=Q.game,current=Q.CurrentTask,
        quest=C_QuestLog,map=C_Map,time=TEST_TIME,target=TargetUnit}
    local s={quests={[3341]={title="Да сгинет Хладовей",ready=false,objectives={
        {type="item",text="Череп Холодоноса: 0/1",finished=false,numFulfilled=0,numRequired=1}}}},
        completed={},items={},level=38,classID=7,raceID=2,faction="Horde",historyKnown=true,position={mapID=1413,x=.5,y=.9}}
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    k.cache[3341]={id=3341,name="Bring the End",targets={[3]={{10420}}},finishers={{2308}},
        locations={{mapID=1413,x=.491,y=.903}}}
    k.cache[800102]={id=800102,name="Other quest",targets={{{9999}}},locations={{mapID=1413,x=.2,y=.3}}}
    local data={Npc={[7358]={name="Амненнар Хладовей",minLevel=42,maxLevel=42},[9999]={name="Другой противник",minLevel=40,maxLevel=41}},
        Item={[10420]={name="Череп Холодоноса",npcDrops={7358}}}}
    local read=k.Read;k.Read=function(self,kind,id,key)
        local row=(data[kind] or {})[id]
        if row then return row[key] end
        return read(self,kind,id,key)
    end
    Q.state=Q.State.New({},"hint-creature-test");Q.state.char.preferences.deferred[3341]="manual"
    Q.snapshot=s;Q.knowledge=k;Q.game={}
    Q.CurrentTask=function() return {id=800102,action="objective"} end
    C_QuestLog={};C_Map={}
    TargetUnit=function() error("A hint must not select an NPC") end
    local v=Q.HintUI;v:Build();v:ClearCreature()
    local model=v.npcModel;local old={};local c={requests=0,file=0,clears=0}
    local methods={ClearModel=function() c.file=0;c.clears=c.clears+1 end,
        SetCreature=function(_,id) c.requests=c.requests+1;c.id=id;if c.fail then error("client unavailable") end end,
        GetModelFileID=function() return c.file end,
        SetPosition=function() end,SetPortraitZoom=function() end,SetCamDistanceScale=function() end,
        SetFacing=function() end,RefreshCamera=function() end,SetAnimation=function() end,
        SetUnit=function() error("Do not borrow the current target") end}
    for name,fn in pairs(methods) do old[name]=model[name];model[name]=fn end
    local before=U.JSON(Q.state.char)
    local ok,err=pcall(run,v,s,k,c,data)
    local after=U.JSON(Q.state.char)
    v:ClearCreature();v.frame:Hide()
    for name in pairs(methods) do model[name]=old[name] end
    Q.state=saved.state;Q.snapshot=saved.snapshot;Q.knowledge=saved.knowledge;Q.game=saved.game;Q.CurrentTask=saved.current
    C_QuestLog=saved.quest;C_Map=saved.map;TEST_TIME=saved.time;TargetUnit=saved.target
    assert(ok,err);Eq(after,before,"Hint browsing changed player state")
end

Test("hint identifies skull source with model level and loot independently of active or deferred route",function()
    fixture(function(v,s,k,c)
        v:Open(3341)
        Eq(v.npcPanel:IsShown(),true);Eq(c.id,7358)
        Eq(v.npcName:GetText(),"Амненнар Хладовей")
        assert(v.npcInfo:GetText():find("42",1,true));assert(v.npcLoot:GetText():find("Череп Холодоноса 0/1",1,true))
        assert(v.answer:GetText():find("забери череп",1,true))
        Eq(v.card.location,nil);Eq(v.card.task.indoor,true)
        assert(v.nodes[3].body:GetStringHeight()<=v.nodes[3].body:GetHeight())
        c.file=12345;v.npcModel.scripts.OnModelLoaded()
        Eq(v.npcModel:GetEffectiveAlpha(),1);Eq(v.npcModelStatus:IsShown(),false)
        for _=1,5 do v:Refresh() end
        Eq(c.requests,1,"refresh reloaded model every second")
        s.quests[3341].objectives[1].finished=true;s.quests[3341].objectives[1].numFulfilled=1
        v:Refresh();Eq(v.npcPanel:IsShown(),false);Eq(v.card.action,"objective")
        s.quests[3341].ready=true;v:Refresh();Eq(v.card.action,"turnin");Eq(v.npcID,nil)
    end)
end)

Test("hint creature choices follow only unfinished targets of the selected quest and retain both map and names",function()
    fixture(function(v,s,k,c)
        k.cache[800102].targets={{{7358},{9999}}}
        s.quests[800102]={title="Two bosses",ready=false,objectives={
            {type="monster",text="Амненнар Хладовей: 0/1",finished=false},
            {type="monster",text="Другой противник: 0/1",finished=false}}}
        C_Map={GetMapArtLayers=function() return {{layerWidth=1000,layerHeight=600,tileWidth=1000,tileHeight=600}} end,
            GetMapArtLayerTextures=function() return {1234} end}
        v:Open(800102);Eq(#v.card.creatures,2);Eq(v.mapCanvas:IsShown(),true);Eq(v.npcPanel:IsShown(),true)
        Eq(v.npcNext:IsShown(),true);Eq(v.npcID,7358)
        v.npcNext.scripts.OnClick();Eq(v.npcID,9999);Eq(c.id,9999);Eq(c.requests,2)
        v:Refresh();Eq(v.npcID,9999);Eq(c.requests,2)
        s.quests[800102].objectives[2].finished=true
        v:Refresh();Eq(v.npcID,7358);Eq(v.npcNext:IsShown(),false)
        v.goalsTab.scripts.OnClick();Eq(v.npcID,nil);Eq(v.npcLoading,false)
        v.hintTab.scripts.OnClick();Eq(v.npcID,7358)
        s.quests[800102].failed=true;v:Refresh();Eq(v.npcPanel:IsShown(),false)
        s.quests[800102]=nil;v:Refresh();Eq(v.npcPanel:IsShown(),false)
    end)
end)

Test("hint model retries are bounded and stale callbacks or failure never show the previous creature",function()
    fixture(function(v,s,k,c)
        v:Open(3341);Eq(c.requests,1)
        for _=1,30 do TEST_TIME=TEST_TIME+1;v:UpdateCreature();v:Refresh() end
        assert(c.requests<=5);Eq(v.npcLoading,false);Eq(v.npcModel:GetEffectiveAlpha(),0)
        assert(v.npcModelStatus:GetText():find("недоступна",1,true));Eq(v.npcName:GetText(),"Амненнар Хладовей")
        v.frame:Hide();v.frame.scripts.OnHide()
        c.file=123;v.npcModel.scripts.OnModelLoaded();Eq(v.npcModel:GetEffectiveAlpha(),0)
        c.fail=true;v:Open(3341);Eq(v.npcLoading,false)
        assert(v.npcModelStatus:GetText():find("недоступна",1,true))
    end)
end)

Test("hint NPC names are escaped and object loot never invents a creature",function()
    fixture(function(v,s,k,c,data)
        data.Npc[7358].name="|Tbad:200|tNPC"
        v:Open(3341);assert(v.npcName:GetText():find("||Tbad",1,true))
        data.Item[10420].npcDrops=nil;data.Item[10420].objectDrops={555}
        v:Refresh();Eq(v.npcPanel:IsShown(),false)
        s.completed[3341]=true;s.quests[3341]=nil;v:Refresh()
        Eq(v.card.action,"completed");Eq(v.npcPanel:IsShown(),false)
    end)
end)
