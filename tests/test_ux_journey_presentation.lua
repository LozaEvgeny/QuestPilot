local _,Q=...
local U=Q.Util
local function fixture(run)
    local saved={state=Q.state,snapshot=Q.snapshot,knowledge=Q.knowledge,plan=Q.plan,journey=Q.journeyPlan,current=Q.CurrentTask,
        count=GetItemCount,cooldown=GetItemCooldown,combat=InCombatLockdown,dead=UnitIsDeadOrGhost}
    local k=Q.Knowledge.New(); k:Connect(nil); k:Index()
    local read=k.Read
    k.Read=function(self,entity,id,field)
        if entity=="Npc" and field=="name" and id==259013 then return "Останки Ресаана" end
        return read(self,entity,id,field)
    end
    local s={quests={[94897]={title="Участь любимого",ready=false,objectives={
        {text="Наследие Ресаана: 0/1",type="item",finished=false,numFulfilled=0,numRequired=1}}}},
        items={[17008]=3},completed={},locale="ruRU",level=30,classID=7,faction="Horde",position={mapID=2521,x=.57,y=.3}}
    local c={head={id=94897,action="objective",location={mapID=2521,x=.57,y=.294}},combat=false}
    Q.state=Q.State.New({},"presentation-test");Q.snapshot=s;Q.knowledge=k;Q.plan={actions={c.head},problems={}};Q.journeyPlan=nil
    Q.CurrentTask=function() return c.head end
    GetItemCount=function(id) return s.items[id] or 0 end
    InCombatLockdown=function() return c.combat end;UnitIsDeadOrGhost=function() return false end
    Q.UI.tracker:Show()
    local ok,err=pcall(run,c,Q.UI,s,k)
    Q.state=saved.state;Q.snapshot=saved.snapshot;Q.knowledge=saved.knowledge;Q.plan=saved.plan;Q.journeyPlan=saved.journey;Q.CurrentTask=saved.current
    GetItemCount=saved.count;GetItemCooldown=saved.cooldown;InCombatLockdown=saved.combat;UnitIsDeadOrGhost=saved.dead
    if Q.UI.webFrame then Q.UI.webFrame:Hide() end
    Q.UI:Refresh()
    if not ok then error(err) end
end

Test("objective presentation keeps unfinished work first and trusts live completion flags",function()
    fixture(function(c,ui,s,k)
        s.quests[94897].objectives={
            {text="Собрано: 0/2",type="item",finished=true,numFulfilled=2,numRequired=2},
            {text="|cFFFF0000Осталось: 1/4",type="monster",finished=false,numFulfilled=3,numRequired=4},
        }
        local rows,done=Q.Guide.ObjectiveRows(c.head,s)
        Eq(done,1);Eq(#rows,2);Eq(rows[1].index,2);assert(rows[1].text:find("3/4",1,true))
        assert(rows[1].text:find("||cFFFF0000",1,true));Eq(rows[2].finished,true)
        ui:RenderTracker();assert(ui.objectives:GetText():find("Цели: 1/2",1,true))
        assert(ui.objectives:GetText():find("✓",1,true));Eq(s.quests[94897].objectives[1].text,"Собрано: 0/2")
        Eq(#Q.Guide.Step(c.head,s,k,Q.state.char.preferences).objectives,1)
        c.head.action="turnin";Eq(#Q.Guide.ObjectiveRows(c.head,s),2)
        c.head.action="accept";Eq(#Q.Guide.ObjectiveRows(c.head,s),0)
    end)
end)

Test("dungeon task status distinguishes collection progress ready turn-in and confirmed completion",function()
    fixture(function(c,ui,s,k)
        local task={id=1445,action="objective",fieldObjective=true,location={mapID=1435,x=.76,y=.48}}
        s.quests[1445]={title="Храм Атал'Хаккара",ready=false,objectives={{type="item",text="Фетиш Хаккара: 0/20",finished=false,numFulfilled=0,numRequired=20}}}
        c.head=task
        local part={id=1445,title="Храм Атал'Хаккара",done=false,collected=true,current={id=1445},
            descriptor={id=1445,sequence={1424,1429,1444,1445}},task=task,rows={}}
        Q.state.char.journey={kind="dungeon",key="temple"}
        Q.journeyPlan={key="temple",catalog={part},routes={part},checklist={rows={{id=1445,goal=1445,title=part.title,
            part=part,descriptor=part.descriptor,index=1,rank=3,ready=false,restoreIDs={}}},outside=1,collected=1,missing=0,ready=0,completed=0}}
        local before=U.JSON({s,Q.state.char})
        ui:RenderTracker()
        assert(ui.questStage:GetText():find("этап 4/4",1,true))
        assert(ui.questStage:GetText():find("до портала или внутри",1,true))
        assert(ui.objectives:GetText():find("0/20",1,true));assert(not ui.objectives:GetText():find("0/1",1,true))
        assert(ui.nextStep:GetText():find("Полностью сданы цепочки: 0/1",1,true))
        Eq(U.JSON({s,Q.state.char}),before)
        -- Counters alone are not the server's ready flag.
        s.quests[1445].objectives[1].finished=true;s.quests[1445].objectives[1].numFulfilled=20
        assert(not Q.DungeonBrowser.TaskStatus(task,s):find("Цель выполнена",1,true))
        s.quests[1445].ready=true;task.action="turnin"
        ui:RenderTracker();assert(ui.questStage:GetText():find("Цель выполнена — осталось сдать",1,true))
        assert(ui.questStage:GetText():find("Сдать снаружи",1,true))
        s.quests[1445].failed=true;assert(Q.DungeonBrowser.TaskStatus(task,s):find("провалено",1,true))
        s.quests[1445]=nil;s.completed[1445]=true
        assert(Q.DungeonBrowser.TaskStatus(task,s):find("сдано — завершено",1,true))
        Q.state.char.preferences.uiLocale="enUS"
        assert(Q.DungeonBrowser.TaskStatus(task,s):find("turned in",1,true))
        Eq(Q.DungeonBrowser.TaskPlace({action="waypoint",dungeonEntry=true}),"")
    end)
end)

Test("preparation details name missing steps and supplies without mistaking accepted quests for finished chains",function()
    fixture(function(c,ui,s,k)
        local list={outside=8,collected=7,missing=1,rows={}}
        local row={title="Главная цепочка",label="Нужен предквест",status="prerequisite",restoreIDs={},descriptor={},
            part={done=false,collected=false,current={id=100,title="Древнее яйцо",action="turnin"},task={id=100,action="turnin"}}}
        list.rows={row}
        assert(Q.Journeys.ChecklistSummary(list):find("осталось 1 из 8",1,true))
        assert(Q.DungeonBrowser.PreparationNext(list):find("Сдать: Древнее яйцо",1,true))
        row.part.current.action="accept";assert(Q.DungeonBrowser.PreparationNext(list):find("Взять:",1,true))
        row.part.current.action="objective";assert(Q.DungeonBrowser.PreparationNext(list):find("Выполнить:",1,true))
        row.restoreIDs={100};assert(Q.DungeonBrowser.PreparationNext(list):find("отложено",1,true))
        row.restoreIDs={};row.status="locked";row.label="С уровня 52";assert(Q.DungeonBrowser.PreparationNext(list):find("52",1,true))
        row.part.collected=true;row.part.task.needsSupplies=true
        assert(Q.DungeonBrowser.PreparationNext(list):find("Подготовить предметы",1,true))
        row.part.done=true;Eq(Q.DungeonBrowser.PreparationNext(list),"")
        Q.state.char.preferences.uiLocale="enUS";assert(Q.Journeys.ChecklistSummary(list):find("1 of 8 chains remaining",1,true))
    end)
end)

Test("dungeon place labels respect supplies and completed-objective returns before static indoor notes",function()
    fixture(function()
        assert(Q.DungeonSteps[1221].inside.objective)
        local B=Q.DungeonBrowser
        assert(B.TaskPlace({id=1221,action="objective",needsSupplies=true,fieldObjective=true}):find("Подготовить предметы",1,true))
        assert(B.TaskPlace({id=1102,action="objective",objectivesCollected=true,fieldObjective=true}):find("вернуться",1,true))
        Eq(B.TaskPlace({id=1221,action="objective",fieldObjective=true}),"Выполнить вне подземелья")
        Eq(B.TaskPlace({id=1221,action="objective",indoor=true}),"Выполнить внутри подземелья")
        local place={mapID=1454,x=.4,y=.5}
        Eq(B.TaskPlace({id=5729,action="accept",location=place}),"Взять вне подземелья")
        assert(B.TaskPlace({id=96376,action="accept",location=place}):find("после подземелья",1,true))
    end)
end)

Test("tracker stage counter follows the selected chain instead of the first shared prerequisite",function()
    fixture(function(c,ui,s)
        local task={id=100,action="accept"}
        local short={current={id=100},descriptor={sequence={100,101}}}
        local long={current={id=100},descriptor={sequence={100,101,102,103,104,105,106}}}
        local route={catalog={short,long},currentRoute=long}
        assert(Q.DungeonBrowser.TrackerStage(task,route,s):find("этап 1/7",1,true))
        route.currentRoute=short;assert(Q.DungeonBrowser.TrackerStage(task,route,s):find("этап 1/2",1,true))
        route.currentRoute={current={id=100},descriptor={sequence={100}}}
        assert(not Q.DungeonBrowser.TrackerStage(task,route,s):find("Цепочка:",1,true))
        route.currentRoute=nil;assert(not Q.DungeonBrowser.TrackerStage(task,route,s):find("Цепочка:",1,true))
    end)
end)

Test("context target button uses validated current objectives and disarms stale clicks",function()
    fixture(function(c,ui,s,k)
        ui:RenderTracker();Eq(ui.npcTarget.id,259013);assert(ui.npcFind.attributes.macrotext:find("Останки Ресаана",1,true))
        Eq(ui.npcFind.scripts.OnClick,nil)
        s.quests[94897].objectives[1].finished=true
        ui.npcFind.scripts.PreClick(ui.npcFind);Eq(ui.npcFind.attributes.type,nil);Eq(ui.npcFind.attributes.macrotext,nil)
        ui:RenderTracker();Eq(ui.npcControls:IsShown(),false)
        s.quests[94897].objectives[1].finished=false
        c.head.location.entity="Npc";c.head.location.entityID=99999
        Eq(Q.Guide.ActionNPC(c.head,k,s,Q.state.char.preferences),nil)
        c.head.location.entityID=259013;assert(Q.Guide.ActionNPC(c.head,k,s,Q.state.char.preferences))
        c.head.viaHearth={name="Inn"};Eq(Q.Guide.ActionNPC(c.head,k,s,Q.state.char.preferences),nil)
        c.head.viaHearth=nil;ui:RenderTracker();local macro=ui.npcFind.attributes.macrotext
        c.combat=true;c.head={id=123,action="objective"};ui.npcFind.scripts.PreClick(ui.npcFind);ui:RenderTracker()
        Eq(ui.npcFind.attributes.macrotext,macro);assert(macro:find("/stopmacro [combat]",1,true))
    end)
end)

Test("Wowhead links copy exact Forever IDs without changing route or executing input",function()
    fixture(function(c,ui,s)
        local generation=Q.generation
        ui:WebLinks();Eq(ui.webEdit:GetText(),"https://www.wowhead.com/forever/quest=94897")
        ui.webChoices[2].scripts.OnClick(ui.webChoices[2]);Eq(ui.webEdit:GetText(),"https://www.wowhead.com/forever/npc=259013")
        Eq(Q:CurrentTask(),c.head);Eq(Q.generation,generation);Eq(Q.state.char.preferences.pinned,false)
        c.head={id=6522,action="accept",fromBag=true};ui:WebLinks()
        Eq(ui.webChoices[2].url,"https://www.wowhead.com/forever/item=17008")
        Eq(ui.webChoices[3]:IsShown(),false);ui.webEdit.scripts.OnEscapePressed();Eq(ui.webFrame:IsShown(),false)
        for _,id in ipairs({"1\n/quit",0,-1,1.5,math.huge}) do Eq(Q.Guide.WowheadURL("quest",id),nil) end
        Eq(Q.Guide.WowheadURL("javascript:alert",1),nil)
    end)
end)

Test("item feedback shows quantities and cooldown without changing protected actions in combat",function()
    fixture(function(c,ui,s)
        s.quests[94897].itemID=17008
        GetItemCooldown=function(id) Eq(id,17008);return U.Now(),30,true end
        ui:RenderTracker();Eq(ui.item.quantity:GetText(),"3");Eq(ui.item.cooldown.cooldownDuration,30);Eq(ui.item.icon.desaturated,true)
        local action=ui.item.attributes.item
        c.combat=true;s.items[17008]=2;ui:RefreshItemFeedback();Eq(ui.item.quantity:GetText(),"2");Eq(ui.item.attributes.item,action)
        GetItemCooldown=function() return 0,0,false end
        ui:RefreshItemFeedback();Eq(ui.item.quantity:GetText(),"2");Eq(ui.item.cooldown.cooldownDuration,30);Eq(ui.item.icon.desaturated,false)
        ui.item.cooldown.IsProtected=function() return true end
        ui:RefreshItemFeedback();Eq(ui.item.cooldown.cooldownDuration,30)
        ui.item.cooldown.IsProtected=function() return false end
        ui:RefreshItemFeedback();Eq(ui.item.cooldown.cooldownDuration,0)
        ui.item.cooldown.IsProtected=nil
        GetItemCooldown=function() return "secret","secret",true end
        ui:RefreshItemFeedback();Eq(ui.item.cooldown.cooldownDuration,0);Eq(ui.item.attributes.item,action)
        c.combat=false;GetItemCooldown=nil;ui:RefreshItemFeedback();Eq(ui.item.cooldown.cooldownDuration,0)
    end)
end)

Test("menu following badge stays on current goal when another row is only previewed",function()
    fixture(function(c,ui,s)
        Q.plan.actions={c.head,{id=93736,action="objective",title="Другое задание"}}
        Q.MenuUI:Open("route","93736:objective")
        Eq(Q.MenuUI.selected,"93736:objective")
        Eq(Q.MenuUI.rows[1].following:IsShown(),true);Eq(Q.MenuUI.rows[2].following:IsShown(),false)
        Eq(Q:CurrentTask(),c.head);Eq(Q.state.char.preferences.pinned,false)
    end)
end)

Test("long titles expand above actions and compact mode preserves readable navigation",function()
    fixture(function(c,ui,s)
        s.quests[94897].title=string.rep("Длинное название задания ",7)
        ui:RenderTracker()
        assert(ui.currentButton:GetHeight()>=ui.current:GetStringHeight()+16)
        assert(-ui.instruction.point[5]>=40+ui.currentButton:GetHeight()+10)
        assert(ui.trackerWeb:IsShown());Eq(ui.currentButton.scripts.OnEnter~=nil,true)
        c.combat=true;local height=ui.tracker:GetHeight();s.quests[94897].title="Коротко";ui:RenderTracker();Eq(ui.tracker:GetHeight(),height)
        c.combat=false;Q.state.char.preferences.compact=true;ui:RenderTracker()
        Eq(ui.tracker:GetHeight(),36);Eq(ui.trackerWeb:IsShown(),false)
        Q.state.char.preferences.compact=false;c.head={action="waypoint",title="Point",location={mapID=2521,x=.5,y=.5}}
        ui:RenderTracker();Eq(ui.trackerWeb:IsShown(),false)
    end)
end)

Test("progress audio requires a fresh client transition and is silent on load skip failure or browsing",function()
    local state,sound,time,last,mute=Q.state,PlaySound,TEST_TIME,Q.HUD.lastProgressSound,Q.HUD.muteProgressOnce
    Q.state=Q.State.New({},"sound-test");Q.HUD.lastProgressSound=nil;Q.HUD.muteProgressOnce=nil
    local count=0;PlaySound=function(id,channel) Eq(id,6199);Eq(channel,"SFX");count=count+1 end
    local function snapshot(done)
        return {quests={[1]={ready=false,objectives={{text="Корни: " .. (done and "6/6" or "0/6"),type="item",finished=done,numRequired=6}}}}}
    end
    local ok,err=pcall(function()
        local before,after=snapshot(false),snapshot(true)
        Eq(Q.HUD:Progress(nil,after),false);Eq(Q.HUD:Progress(after,after),false);Eq(count,0)
        Q.HUD.muteProgressOnce=true;Eq(Q.HUD:Progress(before,after),false)
        Eq(Q.HUD:Progress(before,after),true);Eq(count,1)
        Eq(Q.HUD:Progress(before,after),false);TEST_TIME=TEST_TIME+2
        Eq(Q.HUD:Progress(after,after),false);Eq(Q.HUD:Progress(before,{quests={}}),false)
        after.quests[1].failed=true;Eq(Q.HUD:Progress(before,after),false);after.quests[1].failed=false
        after.quests[1].objectives[1].text="Другая цель: 6/6";Eq(Q.HUD:Progress(before,after),false)
        after=snapshot(false);after.quests[1].ready=true
        Eq(Q.HUD:Progress(before,after),true);Eq(count,2)
        TEST_TIME=TEST_TIME+2;Q.state:Change("option","progressSound",false)
        Eq(Q.HUD:Progress(before,after),false);Eq(count,2)
        Eq(Q.state:Change("option","progressSound","yes"),false)
    end)
    Q.state=state;PlaySound=sound;TEST_TIME=time;Q.HUD.lastProgressSound=last;Q.HUD.muteProgressOnce=mute
    if not ok then error(err) end
end)
