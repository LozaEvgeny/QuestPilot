local _,Q=...
local B=Q.PathBridge

local function fixture(fn,version)
    local names={"state","snapshot","knowledge","plan","game","CurrentTask"}
    local old={}; for _,name in ipairs(names) do old[name]=Q[name] end
    local oldAddon,oldCombat,oldDead,oldShift,oldSuper,oldMap=ShortestPathForever,InCombatLockdown,UnitIsDeadOrGhost,IsShiftKeyDown,C_SuperTrack,WorldMapFrame
    local oldFollow,oldKey,oldReason,oldSync=B.follow,B.key,B.lastReason,Q.HUD.syncID
    local oldObserved,oldUnsubscribe,oldAutoAt,oldTime=B.observedAPI,B.unsubscribe,B.autoAt,TEST_TIME
    local oldPins,oldSelected=Q.Map.pins,Q.Map.selected
    B.follow,B.key,B.lastReason=nil,nil,nil; Q.Map.pins={}; Q.Map.selected=nil
    B.observedAPI,B.unsubscribe,B.autoAt=nil,nil,nil
    local ctx={calls=0,cancels=0,active=false,task={id=94897,title="Goal",action="objective",location={mapID=2521,x=.57,y=.294}}}
    local api={version=version or 1}
    function api.NavigateRoute(owner,stops)
        ctx.calls=ctx.calls+1
        if ctx.throws then error("test provider failure") end
        if ctx.reject then return false end
        ctx.owner,ctx.stops,ctx.active=owner,Q.Util.Copy(stops),true
        return true
    end
    function api.CurrentStop(owner) return ctx.owner==owner and 1 or nil end
    function api.Cancel(owner)
        if ctx.owner~=owner then return false end
        ctx.cancels=ctx.cancels+1; ctx.owner=nil; ctx.active=false; return true
    end
    function api.Active() return ctx.active end
    function api.Subscribe(fn) ctx.notify=fn; return function() ctx.notify=nil end end
    ShortestPathForever={API=api}
    InCombatLockdown=function() return ctx.combat==true end
    UnitIsDeadOrGhost=function() return ctx.dead==true end
    IsShiftKeyDown=function() return ctx.shift==true end
    Q.state=Q.State.New({},"path-test")
    Q.state.char.preferences.pathFollow=false -- manual-mode fixtures opt in explicitly
    Q.game=Q.GameAdapter.New(Q.state)
    Q.knowledge=Q.Knowledge.New(); Q.knowledge:Connect(nil); Q.knowledge:Index()
    Q.snapshot=Q.game:Snapshot()
    Q.snapshot.quests[94897]={title="Goal",ready=false,objectives={}}
    Q.plan={actions={ctx.task},problems={}}
    Q.CurrentTask=function() return ctx.task end
    local ok,err=pcall(fn,ctx,api)
    ShortestPathForever,InCombatLockdown,UnitIsDeadOrGhost,IsShiftKeyDown,C_SuperTrack,WorldMapFrame=oldAddon,oldCombat,oldDead,oldShift,oldSuper,oldMap
    for _,name in ipairs(names) do Q[name]=old[name] end
    B.follow,B.key,B.lastReason,Q.HUD.syncID=oldFollow,oldKey,oldReason,oldSync
    B.observedAPI,B.unsubscribe,B.autoAt,TEST_TIME=oldObserved,oldUnsubscribe,oldAutoAt,oldTime
    Q.Map.pins,Q.Map.selected=oldPins,oldSelected
    if Q.UI.frame and Q.snapshot then Q.UI:Refresh() end
    assert(ok,err)
end

Test("SPF API 2 restores navigation controls and follows the live card without stealing manual routes",function()
    fixture(function(c,api)
        Eq(B:API(),api)
        Q.UI:RenderTracker()
        Eq(Q.UI.pathButton:IsShown(),true);Eq(Q.UI.pathStatus:IsShown(),true)
        Eq(Q.UI.arrowFrame:IsShown(),false)
        Q.UI.pathButton.scripts.OnClick()
        Eq(c.calls,1);Eq(c.owner,"QuestPilot");Eq(c.stops[1].map,2521);Eq(c.stops[1].hold,true)
        Eq(Q.UI.pathButton:GetText(),"Перестроить путь")
        Q.UI.pathButton.scripts.OnClick();Eq(c.calls,2)
        c.task.action="turnin";c.task.location={mapID=1413,x=.631,y=.376}
        B:Sync();Eq(c.calls,3);Eq(c.stops[1].map,1413);Eq(c.stops[1].x,.631)
        for _=1,20 do B:Sync() end
        Eq(c.calls,3)
        c.active=false;c.notify({active=true});B:Sync()
        Eq(B:Paused(),true);Eq(c.calls,3)
        Q.UI.pathButton.scripts.OnClick();Eq(c.calls,4);Eq(B:Paused(),false)
        c.owner="manual";c.active=true;c.notify({changed=true,stop=true})
        B:Sync();Eq(c.calls,4);Eq(B:Enabled(),false)
        Q.UI.pathStop.scripts.OnClick();Eq(c.owner,"manual");Eq(c.cancels,0)
        Q.UI.pathButton.scripts.OnClick();Eq(c.calls,5);Eq(c.owner,"QuestPilot")
        c.combat=true;local ok,reason=B:Resume();Eq(ok,false);Eq(reason,"combat");Eq(c.calls,5)
        c.combat=false;c.task.location=nil;ok,reason=B:Resume();Eq(ok,false);Eq(reason,"location");Eq(c.calls,5)
        c.task.location={mapID=1413,x=.631,y=.376};Q.UI.pathStop.scripts.OnClick()
        Eq(c.cancels,1);Eq(B:Enabled(),false)
        Eq(Q.state.char.completed[94897],nil)
        -- Known version alone is insufficient: required methods must exist.
        api.NavigateRoute=nil;Eq(B:API(),nil)
        Q.UI:RenderTracker();Eq(Q.UI.pathButton:IsShown(),false)
        Eq(c.calls,5)
    end,2)
end)

Test("path bridge validates coordinates availability and combat before touching guidance",function()
    fixture(function(c,api)
        ShortestPathForever=nil; local ok,reason=B:Navigate(c.task,true); Eq(ok,false); Eq(reason,"missing")
        ShortestPathForever={API=api}; api.version=99; Eq(B:API(),nil); api.version=1
        c.combat=true; ok,reason=B:Navigate(c.task,true); Eq(ok,false); Eq(reason,"combat"); c.combat=false
        c.dead=true; ok,reason=B:Navigate(c.task,true); Eq(ok,false); Eq(reason,"dead"); c.dead=false
        for _,location in ipairs({{}, {mapID=0,x=.5,y=.5}, {mapID=2521,x=57,y=.5}, {mapID=2521,x=.5,y=0/0}, {mapID=2521,x=".5",y=.5}}) do
            ok,reason=B:Navigate({location=location},true); Eq(ok,false); Eq(reason,"location")
        end
        Eq(c.calls,0); Eq(c.cancels,0)
    end)
end)

Test("path follows changing live goals once and preserves real quest completion",function()
    fixture(function(c)
        Eq(B:Navigate(c.task,true),true); Eq(c.owner,"QuestPilot")
        Eq(c.stops[1].map,2521); Eq(c.stops[1].x,.57); Eq(c.stops[1].hold,true)
        for _=1,100 do B:Sync() end
        Eq(c.calls,1)
        c.task.location.x=.60; B:Sync(); Eq(c.calls,2); Eq(c.stops[1].x,.60)
        c.task.action="turnin"; B:Sync(); Eq(c.calls,3)
        c.combat=true; c.task.location.x=.70; B:Sync(); Eq(c.calls,3)
        c.combat=false; B:Sync(); Eq(c.calls,4)
        c.dead=true; c.task.location.x=.80; B:Sync(); Eq(c.calls,4)
        c.dead=false; B:Sync(); Eq(c.calls,5)
        Eq(Q.state.char.completed[94897],nil)
        c.task=nil; B:Sync(); Eq(c.cancels,1); Eq(B.follow,nil)
    end)
end)

Test("manual routes cancellations and pause cannot be overwritten by automatic sync",function()
    fixture(function(c)
        B:Navigate(c.task,true); c.owner="RestedXP"; c.task.action="turnin"
        B:Sync(); Eq(c.calls,1); Eq(B.follow,nil); Eq(c.owner,"RestedXP")
        B:Stop(); Eq(c.cancels,0); Eq(c.owner,"RestedXP")
        B:Navigate(c.task,true); c.active=false; c.task.action="objective"; B:Sync(); Eq(c.calls,2)
        c.active=true; B:Sync(); Eq(c.calls,3)
        c.owner=nil; c.active=false; B:Sync(); Eq(B.follow,nil); Eq(c.calls,3)
        B:Navigate(c.task,true); c.combat=true; Eq(B:Stop(),false); Eq(B.follow,true)
        c.combat=false; B:Stop(); Eq(c.cancels,1); Eq(B.follow,nil)
    end)
end)

Test("provider rejection and exceptions stop retry loops and leave foreign routes intact",function()
    fixture(function(c)
        c.owner="other"; c.active=true; c.reject=true
        Eq(B:Navigate(c.task,true),false); Eq(c.owner,"other"); Eq(c.cancels,0)
        B:Sync(); Eq(c.calls,1)
        c.reject=false; c.throws=true
        Eq(B:Navigate(c.task,true),false); Eq(c.owner,"other"); B:Sync(); Eq(c.calls,2)
        c.throws=false; B:Navigate(c.task,true)
        c.reject=true; c.task.location.y=.7; B:Sync()
        Eq(B.follow,nil); Eq(c.owner,nil); local calls=c.calls; B:Sync(); Eq(c.calls,calls)
    end)
end)

Test("installed external renderer hides QuestPilot arrow even while stopped or paused",function()
    fixture(function(c)
        local count=0; C_SuperTrack={SetSuperTrackedQuestID=function() count=count+1 end}
        Q.HUD.syncID=nil; c.owner="manual"; c.active=true
        Q.UI:RenderTracker(); Eq(Q.UI.arrowFrame:IsShown(),false); Eq(count,0)
        Q.Map:UpdateRoute(); Eq(Q.Map.routeReason,"shortest_path")
        c.active=false; Q.UI:RenderTracker(); Eq(Q.UI.arrowFrame:IsShown(),false)
        Q.UI:SetTrackerVisible(false); Q.UI:SetTrackerVisible(true); Eq(Q.UI.arrowFrame:IsShown(),false)
        Q.Map:UpdateRoute(); Eq(Q.Map.routeReason,"shortest_path")
        Eq(count,0) -- finishing the external route does not immediately steal its focus
        Eq(Q.UI.pathButton:IsShown(),true)
        local height=Q.UI.tracker:GetHeight()
        local pathHeight=40+Q.UI.pathStatus:GetHeight()
        ShortestPathForever=nil; Q.UI:RenderTracker(); Eq(Q.UI.pathButton:IsShown(),false)
        Eq(Q.UI.arrowFrame:IsShown(),true)
        Eq(Q.UI.pathStatus:IsShown(),false); Eq(Q.UI.pathStop:IsShown(),false)
        Eq(Q.UI.tracker:GetHeight(),height-pathHeight)
    end)
end)

Test("route recovery uses the latest card and rebuilds even an unchanged goal",function()
    fixture(function(c)
        B:Navigate(c.task,true); B:Sync()
        c.owner="manual"; c.active=true; c.notify({changed=true,stop=true})
        c.task={id=959,title="Docks",action="accept",location={mapID=1413,x=.631,y=.376}}
        B:Sync(); Eq(B:Enabled(),false); Eq(c.calls,1)
        Q.UI:RenderTracker()
        Eq(Q.UI.pathButton:GetText(),"Вести к цели")
        Eq(Q.UI.pathStop:IsEnabled(),false)
        assert(Q.UI.pathStatus:GetText():find("не связан",1,true))
        Q.UI.pathButton.scripts.OnClick()
        Eq(c.calls,2); Eq(c.owner,"QuestPilot"); Eq(c.stops[1].map,1413)
        Eq(c.stops[1].x,.631); Eq(c.stops[1].y,.376); Eq(c.stops[1].hold,true)
        Eq(B:Enabled(),true); Eq(Q.UI.pathButton:GetText(),"Перестроить путь")
        Eq(Q.UI.pathStop:IsEnabled(),true)
        Q.UI.pathButton.scripts.OnClick(); Eq(c.calls,3)
        for _=1,100 do B:Sync() end
        Eq(c.calls,3) -- only an explicit click retries the unchanged path
        c.task.action="objective"; c.task.location={mapID=1413,x=.465,y=.355}
        B:Sync(); Eq(c.calls,4); Eq(c.stops[1].x,.465)
        Eq(Q.state.char.completed[959],nil)
        Q.UI.pathStop.scripts.OnClick(); Eq(B:Enabled(),false); Eq(c.cancels,1)
        Eq(Q.UI.pathButton:GetText(),"Вести к цели")
        Q.UI.pathButton.scripts.OnClick(); Eq(B:Enabled(),true); Eq(c.calls,5)
    end)
end)

Test("recovery does not route during combat death or unknown coordinates",function()
    fixture(function(c)
        c.owner="manual"; c.active=true
        c.combat=true; local ok,reason=B:Resume(); Eq(ok,false); Eq(reason,"combat")
        assert(Q.UI.pathStatus:GetText():find("после боя",1,true))
        c.combat=false; c.dead=true; ok,reason=B:Resume(); Eq(ok,false); Eq(reason,"dead")
        c.dead=false; c.task.location=nil; ok,reason=B:Resume(); Eq(ok,false); Eq(reason,"location")
        assert(Q.UI.pathStatus:GetText():find("нет координат",1,true))
        assert(not Q.UI.pathStatus:GetText():find("Маршрут появится",1,true))
        Eq(c.calls,0); Eq(c.cancels,0); Eq(c.owner,"manual"); Eq(B:Enabled(),false)
        c.task.location={mapID=1413,x=.631,y=.376}; c.reject=true
        ok,reason=B:Resume(); Eq(ok,false); Eq(reason,"refused"); Eq(c.calls,1)
        assert(Q.UI.pathStatus:GetText():find("не принял",1,true))
        for _=1,100 do B:Sync() end
        Eq(c.calls,1); Eq(c.owner,"manual")
        c.reject=false; B:Resume(); Eq(c.calls,2); Eq(B.lastReason,nil)
    end)
end)

Test("route status exposes pause missing coordinates and combat-delayed goals",function()
    fixture(function(c)
        B:Navigate(c.task,true); B:Sync()
        c.active=false; c.notify({active=true}); B:RefreshButton()
        assert(Q.UI.pathStatus:GetText():find("остановлено",1,true))
        Eq(Q.UI.pathButton:GetText(),"Вести к цели")
        Q.UI.pathButton.scripts.OnClick(); Eq(c.calls,2); Eq(B:Paused(),false)
        c.combat=true; c.task.action="turnin"; B:Sync(); B:RefreshButton()
        assert(Q.UI.pathStatus:GetText():find("после боя",1,true)); Eq(c.calls,2)
        c.combat=false; c.task.location=nil; B:Sync(); B:RefreshButton()
        assert(Q.UI.pathStatus:GetText():find("нет координат",1,true))
        Eq(c.cancels,1); Eq(B:Enabled(),true)
        Q.state.char.preferences.compact=true; Q.UI:RenderTracker()
        Eq(Q.UI.pathStatus:IsShown(),false); Eq(Q.UI.pathStop:IsShown(),false); Eq(Q.UI.pathButton:IsShown(),false)
    end)
end)

Test("Shortest Path starts automatically after login and resumes after a coordinate gap",function()
    fixture(function(c)
        local fresh=Q.State.New({},"fresh")
        Eq(fresh.char.preferences.pathFollow,true)
        B:SetEnabled(true); B:Sync(); Eq(c.calls,0)
        TEST_TIME=TEST_TIME+3.1; B:Sync(); Eq(c.calls,1); Eq(B.follow,true)
        c.task.location=nil; B:Sync(); Eq(c.cancels,1); Eq(B.follow,nil); Eq(B:Enabled(),true)
        c.notify({ended=true,stop=true,active=true}); Eq(B:Enabled(),true)
        for _=1,20 do B:Sync() end
        Eq(c.calls,1); Eq(c.cancels,1)
        c.task.action="turnin"; c.task.location={mapID=2521,x=.61,y=.3}
        B:Sync(); Eq(c.calls,2); Eq(c.stops[1].x,.61)
        Eq(Q.state.char.completed[94897],nil)
    end)
end)

Test("automatic handoff waits for combat death and player position then starts once",function()
    fixture(function(c)
        B:SetEnabled(true); B:Sync(); TEST_TIME=TEST_TIME+4
        c.combat=true; B:Sync(); Eq(c.calls,0)
        c.combat=false; c.dead=true; B:Sync(); Eq(c.calls,0)
        c.dead=false
        local position=Q.game.Position; Q.game.Position=function() return nil end
        B:Sync(); Eq(c.calls,0); Eq(B:Enabled(),true)
        Q.game.Position=position
        for _=1,20 do B:Sync() end
        Eq(c.calls,1)
    end)
end)

Test("manual stop persists across reload and button explicitly resumes navigation",function()
    fixture(function(c)
        B:Navigate(c.task,true); B:Toggle(); Eq(B:Enabled(),false); Eq(c.cancels,1)
        Q.state=Q.State.New(Q.state.root,"path-test")
        B.follow,B.key,B.observedAPI=nil,nil,nil
        B:Sync(); TEST_TIME=TEST_TIME+4; B:Sync(); Eq(c.calls,1)
        B:Toggle(); Eq(B:Enabled(),true); Eq(c.calls,2)
    end)
end)

Test("pausing SPF itself survives reload until explicit resume",function()
    fixture(function(c)
        B:Navigate(c.task,true); B:Sync()
        c.active=false; c.notify({active=true})
        Eq(B:Paused(),true); Eq(c.cancels,0)
        c.task.action="turnin"; B:Sync(); Eq(c.calls,1)
        c.active=true; c.notify({active=true}); B:Sync()
        Eq(B:Paused(),false); Eq(c.calls,2)
        c.active=false; c.notify({active=true})
        Q.state=Q.State.New(Q.state.root,"path-test")
        B.follow,B.key,B.observedAPI=nil,nil,nil; c.owner=nil
        B:Sync(); TEST_TIME=TEST_TIME+4; B:Sync()
        Eq(c.calls,2); Eq(B:Paused(),true)
        B:Toggle(); Eq(c.calls,3); Eq(B:Paused(),false); Eq(B.follow,true)
    end)
end)

Test("restored and paused foreign journeys take priority over automatic startup",function()
    fixture(function(c)
        B:SetEnabled(true); B:Sync()
        c.owner="manual"; c.active=true; TEST_TIME=TEST_TIME+4
        B:Sync(); Eq(c.calls,0); Eq(B:Enabled(),false)
        c.active=false; B:Sync(); Eq(c.calls,0)
        B:SetEnabled(true)
        c.notify({started=true,stop=true,active=true})
        B:Sync(); Eq(c.calls,0); Eq(B:Enabled(),false); Eq(c.cancels,0)
    end)
end)

Test("automatic rejection reports once and never retries on every tick",function()
    fixture(function(c)
        B:SetEnabled(true); B:Sync(); TEST_TIME=TEST_TIME+4; c.reject=true
        B:Sync(); Eq(c.calls,1); Eq(B:Enabled(),false); Eq(B.lastReason,"refused")
        TEST_TIME=TEST_TIME+100
        for _=1,100 do B:Sync() end
        Eq(c.calls,1)
    end)
end)

Test("QuestPilot map pins forward shift clicks to a one-off route without selecting quests",function()
    fixture(function(c)
        local map=CreateFrame("Frame"); local canvas=CreateFrame("Frame",nil,map); canvas:SetSize(800,600)
        map.ScrollContainer={Child=canvas}; map.GetCanvas=function() return canvas end; map.GetMapID=function() return 2521 end
        WorldMapFrame=map
        Q.Map:Refresh(); local pin=Q.Map.pins[1]; assert(pin)
        local selected,select=0,Q.UI.Select
        Q.UI.Select=function() selected=selected+1 end
        local ok,err=pcall(function()
            c.shift=true; pin.scripts.OnClick(pin,"LeftButton")
            Eq(selected,0); Eq(c.owner,"QuestPilot-map"); Eq(c.stops[1].hold,false); Eq(B.follow,false)
            Eq(c.stops[1].map,2521); Eq(c.stops[1].x,.57)
            c.shift=false; pin.scripts.OnClick(pin,"LeftButton"); Eq(selected,1); Eq(c.calls,1)
        end)
        Q.UI.Select=select; assert(ok,err)
    end)
end)
