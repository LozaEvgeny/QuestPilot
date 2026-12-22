local _,Q=...
local U,B=Q.Util,{owner="QuestPilot",mapOwner="QuestPilot-map"}
Q.PathBridge=B

-- Optional public API only. Never change another addon's settings or private state.
function B:API()
    local addon=_G.ShortestPathForever
    if not U.Safe(addon) or type(addon)~="table" then return end
    local api=addon.API
    -- API 2 removed peer sharing, but kept the navigation contract used here.
    -- Accept both documented versions; future major versions still need review.
    if not U.Safe(api) or type(api)~="table" or not U.Number(api.version)
        or (api.version~=1 and api.version~=2) then return end
    for _,key in ipairs({"NavigateRoute","CurrentStop","Cancel","Active"}) do
        if type(api[key])~="function" then return end
    end
    return api
end

function B:Active()
    local api=self:API()
    local active=api and U.Call(api.Active)
    return U.Safe(active) and active==true
end

-- Estimate is read-only: it does not claim a route or change navigation settings.
-- Only the frame-budgeted planner refreshes it. Synchronous menu/start calls
-- can reuse a short-lived answer, never run several expensive estimates at once.
function B:TravelEstimate(from,to,refresh)
    if not U.Location(from) or not U.Location(to) then return end
    local api=self:API()
    if not api or type(api.Estimate)~="function" then return end
    local origin=string.format("%d:%.8f:%.8f",from.mapID,from.x,from.y)
    local key=origin..">"..string.format("%d:%.8f:%.8f",to.mapID,to.x,to.y)
    if self.estimateAPI~=api then
        self.estimateAPI=api
        self.estimateRows={};self.estimateCount=0
    end
    self.estimateOrigin=origin
    local now=U.Now()
    local cached=self.estimateRows[key]
    if cached and now>=cached.at and now-cached.at<5 then return cached.seconds end
    if refresh and not U.Call(_G.InCombatLockdown) and not U.Call(_G.UnitIsDeadOrGhost,"player") then
        local seconds=U.Call(api.Estimate,from.mapID,from.x,from.y,to.mapID,to.x,to.y)
        if not U.Number(seconds) or seconds<0 then seconds=nil end
        if self.estimateCount>=128 then self.estimateRows={};self.estimateCount=0 end
        if not self.estimateRows[key] then self.estimateCount=self.estimateCount+1 end
        self.estimateRows[key]={seconds=seconds,at=now}
        return seconds,nil,true
    end
end

-- When installed, Shortest Path is the only renderer, including while paused or
-- waiting for coordinates. Never replace it with our straight-line directions.
function B:External()
    return self:API()~=nil
end

function B:Enabled()
    return Q.state and Q.state.char.preferences.pathFollow==true
end

function B:SetEnabled(enabled)
    if Q.state and self:Enabled()~=enabled then Q.state:Change("option","pathFollow",enabled) end
end

function B:Paused()
    return Q.state and Q.state.char.pathPaused==true
end

function B:Owns(api)
    return api and U.ID(U.Call(api.CurrentStop,self.owner)) or false
end

function B:OwnsMap(api)
    return api and U.ID(U.Call(api.CurrentStop,self.mapOwner)) or false
end

function B:Observe(api)
    if self.observedAPI==api then return end
    U.Call(self.unsubscribe)
    self.observedAPI,self.unsubscribe=api,nil
    -- Allow restored journeys to settle after login before our first automatic start.
    self.autoAt=U.Now()+3
    if type(api.Subscribe)=="function" then
        self.unsubscribe=U.Call(api.Subscribe,function(changes)
            if type(changes)~="table" or U.Call(_G.UnitIsDeadOrGhost,"player") then return end
            if self:Owns(api) then
                -- SPF does not restore API-owned journeys after reload. Remember its
                -- inactive state so our auto-start cannot undo the player's pause.
                if Q.state then Q.state.char.pathPaused=not self:Active() end
                return
            end
            if self.follow or changes.started or changes.changed then
                -- Includes a foreign journey paused before the next Sync tick.
                self:SetEnabled(false); self.follow,self.key=nil,nil
            end
        end)
    end
end

local function destination(task)
    if not U.Safe(task) or type(task)~="table" or not U.Safe(task.location) or not U.Location(task.location) then return end
    local p=task.location
    -- Keep a private value copy: the planner replaces tasks as real quest progress changes.
    return {map=p.mapID,x=p.x,y=p.y,title="QuestPilot: " .. U.Text(task.title):sub(1,240),hold=true},
        table.concat({U.ID(task.id) and tostring(task.id) or "",U.Text(task.action),U.Text(task.title):sub(1,240),
            p.mapID,string.format("%.8f",p.x),string.format("%.8f",p.y)},":")
end

function B:Message(reason)
    local messages={
        missing={"Включи Shortest Path Forever в списке аддонов и перезапусти игру.","Enable Shortest Path Forever and restart the game."},
        combat={"Построить или остановить маршрут можно после боя.","Start or stop the route after combat."},
        dead={"Сначала вернись к телу. Shortest Path ведёт к нему отдельно.","Return to your body first. Shortest Path handles corpse navigation separately."},
        location={"Для этой цели пока нет координат.","This goal has no known coordinates yet."},
        refused={"Shortest Path не принял маршрут. В /path проверь «Shift-click to plan journeys»; также может быть недоступна позиция персонажа.",
            "Shortest Path did not accept the route. Check 'Shift-click to plan journeys' in /path; your position may also be unavailable."},
    }
    local message=messages[reason] or messages.refused
    return Q.Handbook.Text(message[1],message[2])
end

function B:Navigate(task,follow)
    if U.Call(_G.InCombatLockdown) then return false,"combat" end
    if U.Call(_G.UnitIsDeadOrGhost,"player") then return false,"dead" end
    if type(task)=="table" and (task.previewNPC or task.previewObject) then
        task=Q.Guide.RefreshPreviewDestination(task,Q:CurrentTask(),Q.knowledge,Q.snapshot,Q.state.char.preferences)
        if not task then return false,"location" end
    end
    local stop,key=destination(task)
    if not stop then return false,"location" end
    local api=self:API()
    if not api then return false,"missing" end
    local owner=follow and self.owner or self.mapOwner
    stop.hold=follow==true
    local result=U.Call(api.NavigateRoute,owner,{stop})
    if not U.Safe(result) or result~=true then
        -- A failed API call can have claimed ownership before failing. Cancel only that owner.
        U.Call(api.Cancel,owner)
        self:SetEnabled(false)
        self.follow,self.key=nil,nil; self.lastReason="refused"
        return false,"refused"
    end
    self:SetEnabled(follow==true)
    if Q.state then Q.state.char.pathPaused=false end
    self.follow=follow==true; self.key=follow and key or nil; self.lastReason=nil
    self.mapTitle=not follow and stop.title or nil
    self.mapQuestID=not follow and (task.id or task.questID) or nil
    return true
end

function B:Stop(preserveSettings)
    if U.Call(_G.InCombatLockdown) then return false,"combat" end
    if not preserveSettings then
        self:SetEnabled(false)
        if Q.state then Q.state.char.pathPaused=false end
    end
    self.follow,self.key=nil,nil
    local api=self:API()
    if api and self:Owns(api) then U.Call(api.Cancel,self.owner) end
    if api and self:OwnsMap(api) then U.Call(api.Cancel,self.mapOwner) end
    self.mapTitle=nil;self.mapQuestID=nil
    return true
end

function B:Toggle()
    local ok,reason
    if self:Enabled() and not self:Paused() then ok,reason=self:Stop()
    else ok,reason=self:Navigate(Q:CurrentTask(),true) end
    if not ok then Q:Error(self:Message(reason)) end
    Q.UI:Refresh()
end

function B:MapClick(task)
    local ok,reason=self:Navigate(task,false)
    if not ok then Q:Error(self:Message(reason)) end
    Q.UI:Refresh()
end

-- Explicit recovery always resubmits the CURRENT task, even if its coordinates
-- have not changed. Automatic sync still yields to manual/other-addon routes.
function B:Resume()
    local ok,reason=self:Navigate(Q:CurrentTask(),true)
    if not ok then Q:Error(self:Message(reason)) end
    Q.UI:Refresh()
    return ok,reason
end

function B:Status()
    local T=Q.Handbook.Text
    if U.Call(_G.UnitIsDeadOrGhost,"player") then
        return T("Shortest Path: возвращение к телу.","Shortest Path: return to your corpse.")
    end
    if self:OwnsMap(self:API()) then
        return (self:Active() and T("Маршрут: ","Route: ") or T("Маршрут приостановлен: ","Route paused: "))
            .. (self.mapTitle or T("точка на карте","map location"))
            .. "\n" .. T("«Вести к цели» вернёт маршрут текущего квеста.","Guide to goal returns to the current quest route.")
    end
    local stop,key=destination(Q:CurrentTask())
    if not stop then
        if self:Enabled() and not self:Paused() then
            return T("У текущего шага нет координат.\nМаршрут появится, когда будет известна точка.","This step has no coordinates.\nRouting will resume when a location is known.")
        end
        return T("У текущего шага нет координат.\nСейчас построить путь к нему нельзя.","This step has no coordinates.\nA path to it cannot be built yet.")
    end
    local linked=self.follow and self:Owns(self:API()) and self:Active() and key==self.key
    if U.Call(_G.InCombatLockdown) and not linked then
        if self:Enabled() and not self:Paused() then
            return T("Цель маршрута обновится после боя.","The route destination will update after combat.")
        end
        return T("Сейчас идёт бой.\nВести к цели можно после боя.","You are in combat.\nGuidance can start after combat.")
    end
    if not self:Enabled() then
        if self.lastReason=="refused" then
            return T("Shortest Path не принял маршрут.\nНажми «Вести к цели», чтобы повторить.","Shortest Path did not accept the route.\nClick Guide to goal to retry.")
        end
        return T("Маршрут не связан с текущим шагом.\nНажми «Вести к цели», чтобы продолжить.","The route is not linked to this step.\nClick Guide to goal to continue.")
    end
    if self:Paused() then
        return T("Сопровождение Shortest Path остановлено.\nНажми «Вести к цели», чтобы продолжить.","Shortest Path guidance has stopped.\nClick Guide to goal to continue.")
    end
    if linked then
        return T("Shortest Path связан с текущим шагом.\nЕсли путь сбился, нажми «Перестроить путь».","Shortest Path is linked to this step.\nIf the path is wrong, click Rebuild path.")
    end
    return T("Передаю текущую цель в Shortest Path…","Sending the current goal to Shortest Path…")
end

function B:Sync()
    local api=self:API()
    if not api or not Q.state then return end
    self:Observe(api)
    if not self:Enabled() then
        if self.follow then self:Stop() end
        return
    end
    if self.follow and not self:Owns(api) then
        -- A manual map click, RestedXP or Clear journey wins. Never reclaim it on the next tick.
        self:SetEnabled(false); self.follow,self.key=nil,nil; return
    end
    if U.Call(_G.InCombatLockdown) or U.Call(_G.UnitIsDeadOrGhost,"player") then return end
    if self.follow then
        Q.state.char.pathPaused=not self:Active()
        if self:Paused() then return end -- respect the user's pause, also after reload
    else
        if self:Active() then self:SetEnabled(false); return end
        if self:Paused() then return end
        if U.Now()<self.autoAt then return end
        -- The API also needs a known player position, which may arrive after login.
        if not Q.game or not U.Location(Q.game:Position()) then return end
    end
    local task=Q:CurrentTask()
    local stop,key=destination(task)
    if not stop then
        if self:Owns(api) then U.Call(api.Cancel,self.owner) end
        -- Keep following enabled: a later real objective/turn-in can have coordinates.
        self.follow,self.key=nil,nil; self.lastReason="location"
        return
    end
    if key~=self.key then
        local ok,reason=self:Navigate(task,true)
        if not ok then Q:Error(self:Message(reason)) end
    end
end

function B:RefreshButton()
    local button=Q.UI and Q.UI.pathButton
    if not button then return end
    local following=self:Enabled() and not self:Paused()
    button:SetText(following and Q.Handbook.Text("Перестроить путь","Rebuild path")
        or Q.Handbook.Text("Вести к цели","Guide to goal"))
    if Q.UI.pathStatus then Q.UI.pathStatus:SetText(self:Status()) end
    if Q.UI.pathStop then
        Q.UI.pathStop:SetText(Q.Handbook.Text("Остановить","Stop"))
        if self:Enabled() or self:Owns(self:API()) or self:OwnsMap(self:API()) then Q.UI.pathStop:Enable() else Q.UI.pathStop:Disable() end
    end
end
