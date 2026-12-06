local _,Q=...
local function fixture(run)
    local saved={state=Q.state,snapshot=Q.snapshot,current=Q.CurrentTask,plan=Q.plan,journey=Q.journeyPlan,
        count=GetItemCount,driver=RegisterStateDriver,combat=InCombatLockdown,dead=UnitIsDeadOrGhost,onQuest=C_QuestLog.IsOnQuest,hearth=Q.game.Hearth}
    local c={items={[17008]=1,[5880]=1,[6684]=1,[5897]=1},combat=false,dead=false,onQuest=false}
    Q.state=Q.State.New({},"item-actions-test");Q.plan={actions={}};Q.journeyPlan=nil
    Q.snapshot={quests={},items=c.items,completed={},level=30,classID=7,faction="Horde",inInstance=true,instanceID=47,
        position={mapID=1413,x=.43,y=.9},locale="ruRU"}
    c.head={id=6522,action="accept",fromBag=true,journey=true,title="Свиток",instruction="Открой предмет"}
    Q.CurrentTask=function() return c.head end
    GetItemCount=function(id) return c.items[id] end
    InCombatLockdown=function() return c.combat end
    UnitIsDeadOrGhost=function() return c.dead end
    C_QuestLog.IsOnQuest=function() return c.onQuest end
    Q.game.Hearth=function() return {ready=c.hearth==true} end
    RegisterStateDriver=function(b,key,value)
        assert(not c.combat,"state driver updated in combat");Eq(key,"visibility");b.driver=value
    end
    Q.UI.tracker:Show()
    local originals={}
    for i,b in ipairs(Q.UI.itemButtons) do
        originals[i]={}
        for _,key in ipairs({"SetAttribute","SetPoint","ClearAllPoints","SetSize","Show","Hide","SetText"}) do
            local fn=b[key];originals[i][key]=fn
            b[key]=function(self,...) assert(not c.combat,"protected item change in combat: "..key);return fn(self,...) end
        end
    end
    local ok,err=pcall(run,c,Q.UI,Q.snapshot)
    for i,b in ipairs(Q.UI.itemButtons) do for key,fn in pairs(originals[i]) do b[key]=fn end end
    Q.state=saved.state;Q.snapshot=saved.snapshot;Q.CurrentTask=saved.current;Q.plan=saved.plan;Q.journeyPlan=saved.journey
    GetItemCount=saved.count;RegisterStateDriver=saved.driver;InCombatLockdown=saved.combat;UnitIsDeadOrGhost=saved.dead
    C_QuestLog.IsOnQuest=saved.onQuest;Q.game.Hearth=saved.hearth;Q.UI.tracker:Show();Q.UI:Refresh()
    if not ok then error(err) end
end

Test("quest starter is a secure inline click with clear instructions and no fake travel",function()
    fixture(function(c,ui,s)
        ui:RenderTracker();local b=ui.item
        Eq(b:IsShown(),true);Eq(b.attributes.type1,"item");Eq(b.attributes.item,"item:17008")
        assert(b.template:find("SecureActionButtonTemplate",1,true));Eq(b.scripts.OnClick,nil)
        Eq(b.attributes.type,nil);Eq(b.attributes.type2,nil);Eq(b.attributes.macrotext,nil)
        Eq(b:GetText(),"Использовать свиток");Eq(b.driver,"[combat] hide; show")
        assert(ui.instruction:GetText():find("Принять",1,true));Eq(ui.destination:GetText(),"")
        Eq(ui.pathButton:IsShown(),false);Eq(ui.pathStatus:IsShown(),false)
        assert(-b.point[5]>=-ui.instruction.point[5]+ui.instruction.height,"button overlaps instructions")
        assert(-b.point[5]+b.height<=-ui.objectives.point[5],"button overlaps objectives")
        assert(-b.point[5]+b.height<ui.tracker.height,"button outside card")
        c.items[17008]=0;b.scripts.PreClick(b,"LeftButton",true)
        Eq(b.attributes.type1,nil);Eq(b.attributes.item,nil)
        ui:Item();Eq(b:IsShown(),false)
        c.items[17008]=1;c.onQuest=true;ui:Item();Eq(b:IsShown(),false)
        c.onQuest=false;s.quests[6522]={ready=false};ui:Item();Eq(b:IsShown(),false)
        s.quests[6522]=nil;s.completed[6522]=true;ui:Item();Eq(b:IsShown(),false)
        Eq(s.completed[6522],true)
    end)
end)

Test("reviewed Blueleaf tools give two local actions and stop at hand-in or outside",function()
    fixture(function(c,ui,s)
        c.head={id=1221,action="objective",journey=true,indoor=true,title="Корни",instruction="Full guide"}
        s.quests[1221]={ready=false,objectives={{type="item",text="Корни: 0/6",finished=false}}}
        ui:RenderTracker()
        Eq(ui.itemButtons[1].attributes.item,"item:5880");Eq(ui.itemButtons[2].attributes.item,"item:6684")
        assert(ui.instruction:GetText():find("СВОЕГО",1,true));assert(ui.instruction:GetText():find("6/6",1,true))
        assert(-ui.itemButtons[1].point[5]+28<=-ui.itemButtons[2].point[5],"buttons overlap")
        ui:SetTrackerVisible(false);ui:Refresh();ui:SetTrackerVisible(true)
        assert(ui.itemButtons[1]:IsShown() and ui.itemButtons[2]:IsShown(),"show did not restore tools")
        assert(-ui.itemButtons[2].point[5]+28<=-ui.objectives.point[5],"show after hidden refresh overlaps objectives")
        s.inInstance=false;ui:Item();Eq(ui.item:IsShown(),false);Eq(ui.itemButtons[2]:IsShown(),false)
        s.inInstance=true;s.instanceID=129;ui:Item();Eq(ui.item:IsShown(),false)
        s.instanceID=47;c.head.objectivesCollected=true;ui:Item();Eq(ui.item:IsShown(),false)
        c.head.objectivesCollected=nil;s.quests[1221].ready=true;ui:Item();Eq(ui.item:IsShown(),false)
        s.quests[1221].ready=false;c.dead=true;ui:Item();Eq(ui.item:IsShown(),false)
    end)
end)

Test("item actions defer protected updates in combat and clear on goal visibility changes",function()
    fixture(function(c,ui,s)
        ui:RenderTracker();local b=ui.item
        c.combat=true;b.shown=false -- secure [combat] visibility driver, not addon Lua
        c.head={id=959595,action="objective",title="Other quest"};s.quests[959595]={ready=false,itemID=123,objectives={}}
        c.items[123]=1;ui:RenderTracker();Eq(b.attributes.item,"item:17008");Eq(b:IsShown(),false)
        c.combat=false;ui:RenderTracker();Eq(b.attributes.item,"item:123");Eq(b.driver,"show")
        c.head.viaHearth=true;c.hearth=true;c.items[6948]=1;ui:Item()
        Eq(b.attributes.item,"item:6948");Eq(b:GetText(),"Использовать камень возвращения")
        c.head.viaHearth=nil;c.hearth=false;ui:Item();Eq(b.attributes.item,"item:123")
        c.combat=true;ui:Item();Eq(b:IsShown(),true);Eq(b.attributes.item,"item:123")
        c.combat=false;Q.state.char.preferences.compact=true;ui:RenderTracker();Eq(b:IsShown(),false);Eq(b.attributes.item,nil)
        Q.state.char.preferences.compact=false;ui:RenderTracker();ui:SetTrackerVisible(false);Eq(b:IsShown(),false)
        ui:Refresh();ui:SetTrackerVisible(true);Eq(b:IsShown(),true)
        assert(-b.point[5]+b.height<=-ui.objectives.point[5],"show did not rebuild item row")
        RegisterStateDriver=nil;ui:Item();Eq(b:IsShown(),false);Eq(b.attributes.item,nil)
    end)
end)

Test("bouquet combines five flowers with a secure local action and rejects stale bag counts",function()
    fixture(function(c,ui,s)
        local id=93606
        c.head={id=id,action="objective",journey=true,title="Ни хрюка друг другу",localAction=true}
        s.inInstance=false;s.instanceID=nil
        s.quests[id]={ready=false,objectives={{type="item",text="Щедрый букет: 0/1",finished=false}}}
        c.items[260244]=0;c.items[260245]=4
        ui:Item();Eq(ui.item:IsShown(),false)
        c.items[260245]=5
        c.head.instruction=Q.Walkthroughs:Current(id,s).instruction
        ui:RenderTracker()
        local b=ui.item
        Eq(b:IsShown(),true);Eq(b.attributes.type1,"item");Eq(b.attributes.item,"item:260245")
        Eq(b:GetText(),"Собрать букет");Eq(b.driver,"[combat] hide; show")
        Eq(b.attributes.macrotext,nil);Eq(b.scripts.OnClick,nil)
        Eq(ui.destination:GetText(),"");Eq(ui.pathButton:IsShown(),false);Eq(ui.pathStatus:IsShown(),false)
        assert(ui.instruction:GetText():find("Собрать букет",1,true))
        c.combat=true;ui:Item();c.combat=false
        -- A displayed button must recheck the count at click time.
        c.items[260245]=4;b.scripts.PreClick(b,"LeftButton",true)
        Eq(b.attributes.type1,nil);Eq(b.attributes.item,nil)
        c.items[260245]=5;ui:Item();Eq(b:IsShown(),true)
        c.items[260244]=1;b.scripts.PreClick(b,"LeftButton",true)
        Eq(b.attributes.type1,nil)
        ui:Item();Eq(b:IsShown(),false)
        c.items[260244]=0;c.items[260245]=nil;ui:Item();Eq(b:IsShown(),false)
        c.items[260245]=5;s.quests[id].ready=true;ui:Item();Eq(b:IsShown(),false)
        s.quests[id].ready=false;s.quests[id].failed=true;ui:Item();Eq(b:IsShown(),false)
        s.quests[id].failed=false;c.head.action="turnin";ui:Item();Eq(b:IsShown(),false)
        c.head.action="objective";s.quests[id]=nil;ui:Item();Eq(b:IsShown(),false)
    end)
end)

Test("pylon item stays clickable before sieve and at zero four or eight crystals without duplicate journal buttons",function()
    fixture(function(c,ui,s)
        c.head={id=96018,action="objective",journey=true,title="Насыщение столпов силой"}
        s.inInstance=false;s.instanceID=nil;s.position={mapID=2652,x=.435,y=.342}
        s.quests[96018]={ready=false,itemID=271882,objectives={
            {text="Почините западный пилон: 0/1",finished=false},
            {text="Почините восточный пилон: 0/1",finished=false}}}
        c.items[271882]=1
        for _,sieve in ipairs({0,1}) do
            c.items[255662]=sieve
            for _,crystals in ipairs({0,3,4,7,8}) do
                c.items[255667]=crystals
                ui:RenderTracker();local b=ui.item
                Eq(#ui:ItemActions(),1);assert(b:IsShown(),"owned pylon item hidden by guide substage")
                Eq(b.attributes.item,"item:271882");Eq(b.attributes.type1,"item");Eq(b.driver,"show")
                Eq(b:GetText(),"Использовать детали пилона")
                b.scripts.PreClick(b,"LeftButton",true);Eq(b.attributes.item,"item:271882")
                assert(-b.point[5]+b.height<=-ui.objectives.point[5],"restored button overlaps objectives")
                Eq(s.quests[96018].ready,false);Eq(s.quests[96018].objectives[1].finished,false)
            end
        end
        c.items[255667]=nil;ui:Item();assert(ui.item:IsShown(),"unknown reagent count hid the owned item")
        c.combat=true;ui:RenderTracker();ui.item.scripts.PreClick(ui.item,"LeftButton",true)
        assert(ui.item:IsShown());Eq(ui.item.attributes.item,"item:271882")
        c.combat=false
        c.items[271882]=0;ui.item.scripts.PreClick(ui.item,"LeftButton",true)
        Eq(ui.item.attributes.type1,nil);Eq(ui.item.attributes.item,nil)
        ui:Item();Eq(ui.item:IsShown(),false)
        c.items[271882]=1;s.quests[96018].ready=true;ui:Item();Eq(ui.item:IsShown(),false)
        s.quests[96018].ready=false;s.quests[96018].failed=true;ui:Item();Eq(ui.item:IsShown(),false)
        s.quests[96018]=nil;ui:Item();Eq(ui.item:IsShown(),false)
    end)
end)

Test("pylon guidance preserves a different quest item supplied by the live journal",function()
    fixture(function(c,ui,s)
        c.head={id=96018,action="objective",title="Пилоны"}
        s.quests[96018]={ready=false,itemID=123,objectives={}}
        c.items[123]=1;c.items[271882]=1
        ui:Item();Eq(ui.item.attributes.item,"item:271882");Eq(ui.itemButtons[2].attributes.item,"item:123")
        c.items[271882]=0;ui:Item();Eq(ui.item.attributes.item,"item:123");Eq(ui.itemButtons[2]:IsShown(),false)
    end)
end)
