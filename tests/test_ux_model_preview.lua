local _,Q=...
local U=Q.Util
local function fixture(run)
    local P=Q.CreaturePreview
    local saved={state=Q.state,snapshot=Q.snapshot,knowledge=Q.knowledge,plan=Q.plan,journey=Q.journeyPlan,current=Q.CurrentTask,
        combat=InCombatLockdown,dead=UnitIsDeadOrGhost,time=TEST_TIME,cursor=GetCursorPosition,target=TargetUnit,center=P.owner.centerX,
        addon=ShortestPathForever,mapOpen=Q.Map.Open,map=WorldMapFrame,shift=IsShiftKeyDown,mapSelected=Q.Map.selected,mapPins=Q.Map.pins,bridge={},
        itemAPI=C_Item,itemIcon=GetItemIcon}
    local bridgeKeys={"follow","key","lastReason","observedAPI","unsubscribe","autoAt","mapTitle"}
    for _,key in ipairs(bridgeKeys) do saved.bridge[key]=Q.PathBridge[key];Q.PathBridge[key]=nil end
    local c={head={id=800001,action="objective"},file=0,calls=0,clears=0,combat=false,x=100}
    c.originalMapOpen=saved.mapOpen;Q.Map.selected=nil;Q.Map.pins={}
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local fact={name="Проверка модели",starters={{2988,4000},{}},finishers={{9000},{}},targets={{{4421},{4422}},{},{}}}
    local names={[2988]="Первый собеседник",[4000]="Второй собеседник",[9000]="Сдать здесь",[4421]="Чарлга",[4422]="Другой босс"}
    local oldGet,oldRead=k.Get,k.Read
    k.Get=function(self,id) return id==800001 and fact or oldGet(self,id) end
    k.Read=function(self,entity,id,field) if entity=="Npc" and field=="name" and names[id] then return names[id] end;return oldRead(self,entity,id,field) end
    Q.state=Q.State.New({},"model-preview-test");Q.plan={actions={},problems={}};Q.journeyPlan=nil;Q.knowledge=k
    local s={quests={[800001]={title="Проверка модели",ready=false,objectives={
        {type="monster",text="Чарлга: 0/1",finished=false,numRequired=1,numFulfilled=0},
        {type="monster",text="Другой босс: 0/1",finished=false,numRequired=1,numFulfilled=0}}}},
        items={},completed={},locale="ruRU",level=30,classID=7,faction="Horde",position={mapID=1413,x=.43,y=.9}}
    Q.snapshot=s;Q.CurrentTask=function() return c.head end
    Q.Map.Open=function(_,task) c.mapOpened=U.Copy(task) end
    ShortestPathForever={API={version=1,
        NavigateRoute=function(owner,stops) c.routes=(c.routes or 0)+1;if c.rejectRoute then return false end;c.owner=owner;c.stop=U.Copy(stops[1]);return true end,
        CurrentStop=function(owner) return c.owner==owner and 1 end,
        Cancel=function(owner) if c.owner==owner then c.owner=nil;c.cancelled=true;return true end end,
        Active=function() return c.owner~=nil end}}
    InCombatLockdown=function() return c.combat end;UnitIsDeadOrGhost=function() return c.dead or false end
    GetCursorPosition=function() return c.x,100 end;TargetUnit=function() error("hover must not target a unit") end
    local m=P.model
    local methods={ClearModel=function() c.file=0;c.clears=c.clears+1 end,
        SetModel=function(_,id) assert(U.ID(id));c.modelFile=id;c.modelCalls=(c.modelCalls or 0)+1;if c.throw then error("client refused") end end,
        SetCreature=function(_,id) assert(U.ID(id));c.id=id;c.calls=c.calls+1;if c.throw then error("client refused") end end,
        GetModelFileID=function() return c.file end,SetAnimation=function(_,id) c.animation=id end,
        SetFacing=function(_,v) c.facing=v end,SetCamDistanceScale=function(_,v) c.zoom=v end,
        SetPosition=function() end,SetPortraitZoom=function() end,RefreshCamera=function() end,
        SetUnit=function() error("preview must not borrow the current target") end,IsMouseOver=function() return c.overModel or false end}
    local originals={};for name,fn in pairs(methods) do originals[name]=m[name];m[name]=fn end
    local overFrame,overEye=P.frame.IsMouseOver,P.eye.IsMouseOver
    P.frame.IsMouseOver=function() return c.overFrame or false end;P.eye.IsMouseOver=function() return c.overEye or false end
    P:Close();Q.UI.tracker:Show();Q.UI:RenderTracker()
    local ok,err=pcall(run,c,P,s,k,fact,names)
    c.combat=false;P:Close()
    for name in pairs(methods) do m[name]=originals[name] end
    P.frame.IsMouseOver=overFrame;P.eye.IsMouseOver=overEye;P.owner.centerX=saved.center
    Q.state=saved.state;Q.snapshot=saved.snapshot;Q.knowledge=saved.knowledge;Q.plan=saved.plan;Q.journeyPlan=saved.journey;Q.CurrentTask=saved.current
    InCombatLockdown=saved.combat;UnitIsDeadOrGhost=saved.dead;TEST_TIME=saved.time;GetCursorPosition=saved.cursor;TargetUnit=saved.target
    ShortestPathForever=saved.addon;Q.Map.Open=saved.mapOpen
    WorldMapFrame=saved.map;IsShiftKeyDown=saved.shift;Q.Map.selected=saved.mapSelected;Q.Map.pins=saved.mapPins
    C_Item=saved.itemAPI;GetItemIcon=saved.itemIcon
    for _,key in ipairs(bridgeKeys) do Q.PathBridge[key]=saved.bridge[key] end
    Q.UI:Refresh()
    if not ok then error(err) end
end

local function objectFixture(c,s,k,f)
    f.targets={{},{},{{6175}}}
    s.quests[c.head.id].objectives={{type="item",text="Артефакт Атал'ай: 3/10",finished=false,numFulfilled=3,numRequired=10}}
    local read=k.Read
    k.Read=function(self,kind,id,key)
        if kind=="Item" and id==6175 then
            if key=="objectDrops" then return {30854,30855,30856} end
            if key=="name" then return "Артефакт Атал'ай" end
        end
        if kind=="Object" and key=="name" then return "Артефакт Атал'ай" end
        return read(self,kind,id,key)
    end
    k.Spawns=function(_,kind,id)
        if kind=="Object" then return {{mapID=1435,x=.71+(id-30854)*.01,y=.52,entity="Object",entityID=id}} end
        return {}
    end
    C_Item={GetItemIconByID=function(id) return id==6175 and 133974 end}
end

Test("object eye shows each artifact world model and counters without targeting or changing the route",function()
    fixture(function(c,p,s,k,f)
        objectFixture(c,s,k,f)
        local before=U.JSON({Q.state.char,s})
        p:Refresh();assert(p.eye:IsShown());p:Open(true)
        Eq(#p.rows,3);Eq(p.rows[1].kind,"Object");Eq(c.modelFile,190341);Eq(c.calls,0)
        assert(p.details:GetText():find("3/10",1,true));assert(not p.details:GetText():find("Уровень",1,true))
        c.file=999;p.model.scripts.OnModelLoaded();Eq(p.loaded,false);Eq(p.model:GetEffectiveAlpha(),0)
        c.file=190341;p.model.scripts.OnModelLoaded();Eq(p.loaded,true)
        p.next.scripts.OnClick();Eq(c.modelFile,190358);Eq(p.model:GetEffectiveAlpha(),0)
        p.next.scripts.OnClick();Eq(c.modelFile,190354);Eq(c.calls,0)
        Eq(U.JSON({Q.state.char,s}),before)
        s.quests[c.head.id].objectives[1].finished=true;p:Refresh();Eq(p.eye:IsShown(),false);Eq(p.key,nil)
        c.file=190354;p.model.scripts.OnModelLoaded();Eq(p.model:GetEffectiveAlpha(),0)
    end)
end)

Test("object navigation uses the displayed object and rejects stale object map links",function()
    fixture(function(c,p,s,k,f)
        objectFixture(c,s,k,f)
        c.head.location={mapID=1418,x=.65,y=.23};Q.state.char.journey={kind="dungeon",id="st"}
        local before=U.JSON({Q.state.char.journey,Q.state.char.preferences.targets,s})
        p:Open(true);p.next.scripts.OnClick();p.mapButton.scripts.OnClick()
        Eq(c.mapOpened.previewObject,30855);Eq(c.mapOpened.previewNPC,nil);Eq(c.mapOpened.location.entity,"Object")
        local preview=U.Copy(c.mapOpened)
        p.routeButton.scripts.OnClick();Eq(c.routes,1);Eq(c.stop.map,1435);Eq(c.stop.x,.72)
        Eq(U.JSON({Q.state.char.journey,Q.state.char.preferences.targets,s}),before)
        s.quests[c.head.id].objectives[1].finished=true
        Eq(Q.Guide.RefreshPreviewDestination(preview,c.head,k,s,Q.state.char.preferences),nil)
        Eq(Q.PathBridge:Navigate(preview,false),false);Eq(c.routes,1)
        p.mapButton.scripts.OnClick();Eq(p.key,nil)
    end)
end)

Test("unknown object and item previews show labelled icons and clear preceding 3D models",function()
    fixture(function(c,p,s,k,f)
        local original=p.icon.SetTexture
        p.icon.SetTexture=function(_,texture) c.icon=texture end
        objectFixture(c,s,k,f);p:Open(true);c.file=190341;p.model.scripts.OnModelLoaded()
        local read=k.Read
        k.Read=function(self,kind,id,key)
            if kind=="Item" and key=="objectDrops" then return {99999} end
            return read(self,kind,id,key)
        end
        p:Refresh();p:Open(true);Eq(p.loaded,false);Eq(p.loading,false);assert(p.icon:IsShown())
        c.file=190341;p.model.scripts.OnModelLoaded();Eq(p.loaded,false);assert(p.icon:IsShown())
        Eq(c.icon,133974);Eq(p.model:GetEffectiveAlpha(),0)
        assert(p.status:GetText():find("Модель объекта пока не добавлена",1,true))
        k.Read=function(self,kind,id,key)
            if kind=="Item" and key=="objectDrops" then return {} end
            return read(self,kind,id,key)
        end
        p:Refresh();p:Open(true);Eq(p.rows[1].kind,"Item");assert(p.icon:IsShown());Eq(p.destination,nil)
        Eq(p.routeButton:IsEnabled(),false);Eq(p.mapButton:IsEnabled(),false)
        p:Close();Eq(p.icon:IsShown(),false)
        p.icon.SetTexture=original
    end)
end)

Test("object model failures retry finitely and fall back without showing an old model",function()
    fixture(function(c,p,s,k,f)
        objectFixture(c,s,k,f);p:Open(true)
        for i=1,150 do TEST_TIME=TEST_TIME+.1;p:Update(.1) end
        Eq(c.modelCalls,5);Eq(p.loading,false);Eq(p.model:GetEffectiveAlpha(),0);assert(p.icon:IsShown())
        p:Load(2);c.throw=true;p:Load(3);Eq(p.loading,false);assert(p.icon:IsShown());Eq(p.loadNPC,nil)
        p:Close();Eq(p.loadFile,nil)
    end)
end)

Test("object previews reject absent and ambiguous live objectives even when the database lists sources",function()
    fixture(function(c,p,s,k,f)
        objectFixture(c,s,k,f);p:Open(true)
        local preview=U.Copy(p.destination)
        s.quests[c.head.id].objectives={{type="monster",text="Other target",finished=false}}
        Eq(#Q.Guide.PreviewTargets(c.head,k,s,Q.state.char.preferences),0)
        Eq(Q.Guide.RefreshPreviewDestination(preview,c.head,k,s,Q.state.char.preferences),nil)
        s.quests[c.head.id].objectives={{type="item",text="Already done",finished=true},{type="item",text="Other item",finished=false}}
        Eq(#Q.Guide.PreviewTargets(c.head,k,s,Q.state.char.preferences),0)
        p:Refresh();Eq(p.key,nil);Eq(p.eye:IsShown(),false)
    end)
end)

local function spawnFixture(k)
    local spots={[4421]={{mapID=1445,x=.58,y=.16,entity="Npc",entityID=4421},{mapID=1413,x=.8,y=.9,entity="Npc",entityID=4421},
        {mapID=1413,x=.44,y=.9,entity="Npc",entityID=4421}},[4422]={{mapID=1445,x=.6,y=.2,entity="Npc",entityID=4422}}}
    k.Spawns=function(_,kind,id) Eq(kind,"Npc");return U.Copy(spots[id] or {}) end
    return spots
end

Test("model map and route use the displayed NPC spawn not the quest waypoint and preserve the journey",function()
    fixture(function(c,p,s,k)
        spawnFixture(k)
        c.head.location={mapID=1418,x=.659,y=.235};c.head.title="Shaman quest"
        Q.state.char.journey={kind="class",id=79442}
        local before=U.JSON({Q.state.char.journey,s,Q.state.char.preferences.targets})
        p:Open(true);Eq(p.destination.location.mapID,1413);Eq(p.destination.location.x,.44)
        assert(p.where:GetText():find("44.0, 90.0",1,true))
        p.mapButton.scripts.OnClick();Eq(c.mapOpened.location.entityID,4421);Eq(c.routes,nil)
        p.next.scripts.OnClick();Eq(p.destination.location.entityID,4422);Eq(p.travelFeedback,nil)
        p.mapButton.scripts.OnClick();Eq(c.mapOpened.location.mapID,1445);Eq(c.mapOpened.location.x,.6)
        p.routeButton.scripts.OnClick();Eq(c.owner,Q.PathBridge.mapOwner);Eq(c.stop.map,1445);Eq(c.stop.x,.6);Eq(c.stop.hold,false)
        for i=1,20 do Q.PathBridge:Sync() end;Eq(c.routes,1)
        Eq(U.JSON({Q.state.char.journey,s,Q.state.char.preferences.targets}),before)
        Eq(Q:CurrentTask(),c.head);Eq(Q.state.char.waypoint,nil)
        assert(Q.PathBridge:Status():find("Другой босс",1,true));Eq(Q.UI.pathStop:IsEnabled(),true)
        Q.PathBridge:Stop();Eq(c.owner,nil);assert(c.cancelled)
        p.routeButton.scripts.OnClick();Eq(c.stop.map,1445)
        assert(Q.PathBridge:Resume());Eq(c.owner,Q.PathBridge.owner);Eq(c.stop.map,1418);Eq(c.stop.x,.659)
    end)
end)

Test("model navigation refuses stale quest targets changed spawn records and combat actions",function()
    fixture(function(c,p,s,k)
        local spots=spawnFixture(k);p:Open(true)
        c.combat=true;p.mapButton.scripts.OnClick();p.routeButton.scripts.OnClick()
        Eq(c.mapOpened,nil);Eq(c.routes,nil);assert(p.travelFeedback:find("после боя",1,true))
        c.combat=false;spots[4421]={};p.routeButton.scripts.OnClick();Eq(c.routes,nil);Eq(p.destination,nil)
        Eq(p.mapButton:IsEnabled(),false);Eq(p.routeButton:IsEnabled(),false)
        spawnFixture(k);p:Load(1);s.quests[800001].objectives[1].finished=true
        p.routeButton.scripts.OnClick();Eq(c.routes,nil);Eq(p.frame:IsShown(),false)
        s.quests[800001].objectives[1].finished=false;p:Open(true);c.head={id=800001,action="turnin"}
        p.mapButton.scripts.OnClick();Eq(c.mapOpened,nil);Eq(p.frame:IsShown(),false)
    end)
end)

Test("model navigation explains unknown indoor and missing or rejected routing without clearing quest intent",function()
    fixture(function(c,p,s,k)
        spawnFixture(k);c.head.indoor=true;p:Open(true)
        Eq(p.destination,nil);assert(p.where:GetText():find("Внутри подземелья",1,true));Eq(p.routeButton:IsEnabled(),false)
        c.head.indoor=nil;p:Refresh();Eq(p.destination.location.entityID,4421)
        local addon=ShortestPathForever;ShortestPathForever=nil;p.routeButton.scripts.OnClick()
        assert(p.travelFeedback:find("Включи Shortest Path",1,true));Eq(Q.state.char.waypoint,nil);Eq(c.routes,nil)
        ShortestPathForever=addon;c.rejectRoute=true;p.routeButton.scripts.OnClick()
        assert(p.travelFeedback:find("не принял",1,true));Eq(Q.state.char.waypoint,nil);Eq(Q:CurrentTask(),c.head)
        local bad=Q.Guide.PreviewDestination(c.head,99999,k,s,Q.state.char.preferences)
        Eq(bad,nil)
    end)
end)

Test("obsolete model map pins disappear and cannot start stale trips while an existing manual trip is preserved",function()
    fixture(function(c,p,s,k)
        spawnFixture(k);Q.Map.Open=c.originalMapOpen
        local map=CreateFrame("Frame");local canvas=CreateFrame("Frame",nil,map);canvas:SetSize(800,600)
        map.ScrollContainer={Child=canvas};map.GetCanvas=function() return canvas end
        map.SetMapID=function(_,id) c.mapID=id end;map.GetMapID=function() return c.mapID end
        WorldMapFrame=map;IsShiftKeyDown=function() return true end
        c.head.location={mapID=1418,x=.659,y=.235};p:Open(true);p.mapButton.scripts.OnClick()
        Eq(c.mapID,1413);Eq(Q.Map.selected.previewNPC,4421)
        local pin=Q.Map.pins[1];local old=U.Copy(pin.task)
        pin.scripts.OnClick(pin,"LeftButton");Eq(c.routes,1);Eq(c.owner,Q.PathBridge.mapOwner)
        s.quests[800001].objectives[1].finished=true
        pin.scripts.OnClick(pin,"LeftButton");Eq(c.routes,1);Eq(Q.Map.selected,nil);Eq(c.owner,Q.PathBridge.mapOwner)
        Eq(Q.PathBridge:Navigate(old,false),false);Eq(c.routes,1)
        s.quests[800001].objectives[1].finished=false;p:Open(true);p.mapButton.scripts.OnClick()
        assert(Q.Map.selected);map:Hide();c.head={id=800001,action="turnin"};Q.Map:Refresh()
        Eq(Q.Map.selected,nil);Eq(c.owner,Q.PathBridge.mapOwner)
    end)
end)

Test("model eye previews verified givers and boss alternatives without changing quest selection",function()
    fixture(function(c,p,s,k,f)
        local before=U.JSON(Q.state.char)
        assert(p.eye:IsShown());p.eye.scripts.OnEnter();Eq(c.id,4421);Eq(c.calls,1)
        Eq(p.model.kind,"PlayerModel");Eq(p.frame.parent,UIParent);Eq(p.model.parent,p.frame)
        Eq(p.model:GetEffectiveAlpha(),0);assert(p.status:GetText():find("Загрузка",1,true))
        c.file=123456;p.model.scripts.OnModelLoaded();Eq(p.loaded,true);Eq(c.animation,0);Eq(p.model:GetEffectiveAlpha(),1)
        p.next.scripts.OnClick();Eq(c.id,4422);Eq(p.pinned,true);Eq(p.model:GetEffectiveAlpha(),0)
        Eq(U.JSON(Q.state.char),before);Eq(Q:CurrentTask(),c.head);Eq(Q.state.char.preferences.targets[800001],nil)
        c.head={id=800001,action="accept",location={entity="Npc",entityID=4000}}
        s.quests={};p:Refresh();Eq(p.frame:IsShown(),false);p.eye.scripts.OnEnter();Eq(c.id,4000)
        assert(p.role:GetText():find("возьми",1,true))
        c.head.action="turnin";p:Refresh();p.eye.scripts.OnEnter();Eq(c.id,9000)
        assert(p.role:GetText():find("сдай",1,true));Eq(p.next:IsShown(),false)
    end)
end)

Test("model viewer delays hover close supports pinning rotation zoom and cleans late loads",function()
    fixture(function(c,p)
        p.eye.scripts.OnEnter();c.file=123;p.model.scripts.OnModelLoaded()
        p.eye.scripts.OnLeave();TEST_TIME=TEST_TIME+.1;p:Update(.1);Eq(p.frame:IsShown(),true)
        c.overFrame=true;TEST_TIME=TEST_TIME+.3;p:Update(.1);Eq(p.frame:IsShown(),true)
        c.overFrame=false;p:Update(.1);Eq(p.frame:IsShown(),false);Eq(c.file,0)
        c.file=123;p.model.scripts.OnModelLoaded();Eq(p.model:GetEffectiveAlpha(),0);Eq(p.loaded,false)
        p.eye.scripts.OnEnter();p.eye.scripts.OnClick();Eq(p.pinned,true)
        p.eye.scripts.OnLeave();TEST_TIME=TEST_TIME+1;p:Update(.1);Eq(p.frame:IsShown(),true)
        c.file=123;p.model.scripts.OnModelLoaded();local facing=c.facing
        p:Update(.1);assert(c.facing>facing)
        c.overModel=true;p.model.scripts.OnMouseDown(p.model,"LeftButton");c.x=120;p:Update(.1)
        assert(c.facing>facing+.1);p.model.scripts.OnMouseUp();Eq(p.dragX,nil)
        for i=1,40 do p.model.scripts.OnMouseWheel(p.model,1) end;Eq(c.zoom,.5)
        for i=1,40 do p.model.scripts.OnMouseWheel(p.model,-1) end;Eq(c.zoom,2)
        p.close.scripts.OnClick();Eq(p.frame:IsShown(),false);Eq(c.file,0)
        local calls=c.calls;p:Update(1);Eq(c.calls,calls)
    end)
end)

Test("failed or unsupported model loading never displays the preceding creature",function()
    fixture(function(c,p)
        p:Open();c.file=123;p.model.scripts.OnModelLoaded();Eq(p.model:GetEffectiveAlpha(),1)
        c.throw=true;p.next.scripts.OnClick();Eq(p.model:GetEffectiveAlpha(),0);Eq(p.loading,false)
        assert(p.status:GetText():find("не смог",1,true));Eq(c.file,0)
        c.throw=false;p:Load(1);TEST_TIME=TEST_TIME+13;p:Update(.1)
        Eq(p.loading,false);Eq(p.model:GetEffectiveAlpha(),0);assert(p.status:GetText():find("пока недоступна",1,true))
        local calls=c.calls;for i=1,20 do p:Update(.1) end;Eq(c.calls,calls)
        p.eye.scripts.OnEnter();Eq(c.calls,calls+1);Eq(p.loading,true);Eq(p.pinned,true)
        c.file=123;p.model.scripts.OnModelLoaded();Eq(p.loaded,true)
        p.model.SetCreature=nil;p:Load(2);Eq(p.loaded,false);Eq(p.model:GetEffectiveAlpha(),0);assert(p.status:GetText():find("недоступен",1,true))
    end)
end)

Test("cold creature cache retries automatically without a second hover or clearing pending resources",function()
    fixture(function(c,p)
        p.model.SetCreature=function(_,id)
            Eq(id,4421);c.calls=c.calls+1
            if c.calls==2 then c.file=123 end
        end
        p.eye.scripts.OnEnter();Eq(c.calls,1);Eq(p.loading,true)
        local clears=c.clears
        TEST_TIME=TEST_TIME+.3;p:Update(.1);Eq(c.calls,1)
        TEST_TIME=TEST_TIME+.3;p:Update(.1)
        Eq(c.calls,2);Eq(p.loaded,true);Eq(p.status:IsShown(),false);Eq(c.clears,clears)
        for i=1,100 do TEST_TIME=TEST_TIME+.2;p:Update(.1) end
        Eq(c.calls,2);Eq(p.model:GetEffectiveAlpha(),1)
    end)
end)

Test("automatic model retries are bounded and cancel on close or replacement by another NPC",function()
    fixture(function(c,p)
        p:Open(true)
        for i=1,150 do TEST_TIME=TEST_TIME+.1;p:Update(.1) end
        Eq(c.calls,5);Eq(p.requests,5);Eq(p.loading,false)
        for i=1,100 do TEST_TIME=TEST_TIME+.1;p:Update(.1) end;Eq(c.calls,5)
        p.eye.scripts.OnEnter();Eq(c.calls,6);Eq(p.loading,true)
        p:Close();TEST_TIME=TEST_TIME+1;p:Update(.1);Eq(c.calls,6);Eq(p.loadNPC,nil)
        p:Open(true);p.next.scripts.OnClick();Eq(c.id,4422)
        TEST_TIME=TEST_TIME+.6;p:Update(.1);Eq(c.id,4422);Eq(p.requests,2)
        c.head={id=800001,action="turnin"};p:Refresh();local calls=c.calls
        TEST_TIME=TEST_TIME+2;p:Update(.1);Eq(c.calls,calls);Eq(p.retryAt,nil)
    end)
end)

Test("preview metadata joins exact NPC quest loot and live counters without mixing other items",function()
    fixture(function(c,p,s,k,f)
        local read=k.Read
        local names={[501]="Heart",[502]="Wing",[503]="Other item"}
        k.Read=function(self,entity,id,field)
            if entity=="Npc" and id==4421 then
                if field=="minLevel" then return 34 elseif field=="maxLevel" then return 35 end
            end
            if entity=="Item" and field=="name" then return names[id] end
            if entity=="Item" and field=="npcDrops" then return id==501 and {4421} or {4422} end
            return read(self,entity,id,field)
        end
        f.targets[3]={{501},{502},{503}}
        s.quests[800001].objectives={
            {type="item",text="Heart: 0/3",finished=false,numFulfilled=2,numRequired=3},
            {type="item",text="Wing: 1/1",finished=true,numFulfilled=1,numRequired=1},
        }
        local before=U.JSON(s)
        local d=Q.Guide.PreviewDetails(c.head,4421,k,s)
        Eq(d.minLevel,34);Eq(d.maxLevel,35);Eq(#d.loot,1);Eq(d.loot[1].id,501);Eq(d.loot[1].count,2);Eq(d.loot[1].required,3)
        p:Open();assert(p.details:GetText():find("34–35",1,true));assert(p.details:GetText():find("Heart — 2/3",1,true))
        assert(not p.details:GetText():find("Wing",1,true));Eq(U.JSON(s),before)
        s.quests[800001].objectives[1].numFulfilled=3;s.quests[800001].objectives[1].finished=true
        d=Q.Guide.PreviewDetails(c.head,4421,k,s);Eq(d.loot[1].finished,true);Eq(d.loot[1].count,3)
        c.head.action="accept";Eq(#Q.Guide.PreviewDetails(c.head,4421,k,s).loot,0)
    end)
end)

Test("preview metadata keeps unknown levels and ambiguous counters unknown and escapes item names",function()
    fixture(function(c,p,s,k,f)
        local read=k.Read
        k.Read=function(self,entity,id,field)
            if entity=="Npc" and field=="minLevel" then return 0/0 end
            if entity=="Npc" and field=="maxLevel" then return 999999 end
            if entity=="Item" and field=="name" then return id==501 and "|Hitem:999|h" or "Second" end
            if entity=="Item" and field=="npcDrops" then return {4421} end
            return read(self,entity,id,field)
        end
        f.targets[3]={{501},{502}};s.quests[800001].objectives={
            {type="item",text="Несопоставимая цель",finished=false,numFulfilled=2,numRequired=4}}
        local d=Q.Guide.PreviewDetails(c.head,4421,k,s)
        Eq(d.minLevel,nil);Eq(#d.loot,2);Eq(d.loot[1].count,nil);Eq(d.loot[2].count,nil)
        p:Open();assert(p.details:GetText():find("нет данных",1,true));assert(p.details:GetText():find("||Hitem:999||h",1,true))
        assert(p.details:GetText():find("см. журнал",1,true));assert(not p.details:GetText():find("2/4",1,true))
        assert(-p.model.point[3]>=-p.details.point[3]+p.details:GetHeight()+8)
        Eq(#Q.Guide.PreviewDetails(c.head,-1,k,s).loot,0)
    end)
end)

Test("model source honors live progress and suppresses item starts travel missing data and invalid IDs",function()
    fixture(function(c,p,s,k,f)
        local rows=Q.Guide.PreviewNPCs(c.head,k,s,Q.state.char.preferences);Eq(#rows,2)
        s.quests[800001].objectives[1].finished=true
        rows=Q.Guide.PreviewNPCs(c.head,k,s,Q.state.char.preferences);Eq(#rows,1);Eq(rows[1].id,4422)
        s.quests[800001].ready=true;p:Refresh();Eq(p.eye:IsShown(),false)
        s.quests[800001].ready=false;s.quests[800001].failed=true;p:Refresh();Eq(p.eye:IsShown(),false)
        s.quests[800001].failed=false
        for _,key in ipairs({"fromBag","viaHearth","needsSupplies","objectivesCollected","forecast","dungeonEntry"}) do
            c.head[key]=true;Eq(#Q.Guide.PreviewNPCs(c.head,k,s,Q.state.char.preferences),0);c.head[key]=nil
        end
        c.head={id=800001,action="accept"};f.starters={{"4421;evil",-1,0,1.5},{5000}}
        Eq(#Q.Guide.PreviewNPCs(c.head,k,s,Q.state.char.preferences),0)
        c.head={id=999998,action="objective"};p:Refresh();Eq(p.eye:IsShown(),false)
        c.head={id=1144,action="objective",indoor=true};s.quests[1144]={ready=false,objectives={}}
        rows=Q.Guide.PreviewNPCs(c.head,k,s,Q.state.char.preferences);Eq(rows[1].id,4508);assert(rows[1].role:find("защищай",1,true))
    end)
end)

Test("model closes on live goal change even in combat and never rewrites secure controls",function()
    fixture(function(c,p,s)
        p:Open(true);local key=p.key;assert(key)
        c.combat=true;c.head={id=800001,action="turnin"};Q.UI:RenderTracker()
        Eq(p.key,nil);Eq(p.frame:IsShown(),false)
        p.eye.scripts.OnEnter();Eq(c.id,9000);assert(p.key)
        c.dead=true;p:Refresh();Eq(p.frame:IsShown(),false)
        c.dead=false;c.combat=false;Q.state.char.preferences.compact=true;Q.UI:RenderTracker();Eq(p.eye:IsShown(),false)
        Q.state.char.preferences.compact=false;Q.UI:RenderTracker();p:Open(true)
        Q.UI:SetTrackerVisible(false);Eq(p.frame:IsShown(),false)
    end)
end)

Test("model popup fits long localized names and chooses the available side of the tracker",function()
    fixture(function(c,p,s,k,f,names)
        names[4421]=string.rep("Очень длинное имя ",6) .. "|Hbad|h"
        p.owner.centerX=900;p:Open();Eq(p.frame.point[1],"TOPRIGHT")
        assert(p.name:GetText():find("||Hbad||h",1,true));assert(p.name:GetHeight()>=p.name:GetStringHeight())
        assert(-p.model.point[3]>=-p.role.point[3]+p.role:GetHeight()+8)
        assert(-p.hint.point[3]>=-p.model.point[3]+p.model:GetHeight())
        p:Close();p.owner.centerX=100;p:Open();Eq(p.frame.point[1],"TOPLEFT")
    end)
end)
