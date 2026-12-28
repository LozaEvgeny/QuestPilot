local _, Q = ...
local U=Q.Util
Q.performance={plans=0,discarded=0,maxSliceMS=0,lastPlanMS=0}
local function milliseconds() return U.Call(_G.debugprofilestop) or U.Now()*1000 end

function Q:Error(message)
    self.errors[#self.errors+1]=tostring(message):sub(1,600)
    while #self.errors>20 do table.remove(self.errors,1) end
    if _G.DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cFFFFBC70QuestPilot:|r " .. U.Text(message)) end
end

function Q:RequestPlan(reason)
    if not self.state then return end
    if reason=="movement" and (self.job or self.pending) then self.movementPending=true; return end
    self.generation=(self.generation or 0)+1
    self.pending=self.pending or {first=U.Now()}
    self.pending.at=math.min(U.Now()+0.15,self.pending.first+0.6)
    self.pending.reason=reason
end

function Q:Change(action,id,value)
    if self.state:Change(action,id,value) then
        if not (action=="option" and ({arrowSize=true,lockFrames=true,nameplateMarks=true,syncTracker=true,compact=true,preparation=true,progressSound=true})[id]) then self:RequestPlan("preference") end
        self.UI:Refresh()
    end
end

function Q:Undo()
    if self.state:Undo() then self:RequestPlan("undo"); self.UI:Refresh() end
end

function Q:SetLanguage(value)
    local aliases={auto="auto",ru="ruRU",ruru="ruRU",en="enUS",enus="enUS",engb="enUS"}
    local selected=type(value)=="string" and aliases[value:lower()]
    if not selected or not self.state then return false end
    self:Change("option","uiLocale",selected)
    self.UI:RefreshLanguage()
    if _G.DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("QuestPilot: "..self.L.languageSaved) end
    return true
end

function Q:StartPlan()
    local generation=self.generation
    self.pending=nil
    self.job=coroutine.create(function()
        local start=milliseconds()
        local function yieldFn(reason) coroutine.yield(reason) end
        local snapshot=self.game:Snapshot()
        self.game:Enrich(snapshot,self.knowledge,self.Handbook.IDs(),yieldFn)
        local journeyIDs=self.Journeys.ClassIDs(self.knowledge,snapshot,yieldFn)
        for _,id in ipairs(self.Hyjal.IDs(self.knowledge)) do journeyIDs[#journeyIDs+1]=id end
        for _,id in ipairs(self.BiSRewards.IDs()) do journeyIDs[#journeyIDs+1]=id end
        -- Include editorial chains in history reads even before a journey starts;
        -- terminal follow-ups may not belong to the provider's dungeon area index.
        for _,guide in pairs(self.DungeonGuides) do
            for _,desc in ipairs(guide.quests) do
                for _,id in ipairs(desc.sequence) do journeyIDs[#journeyIDs+1]=id end
            end
        end
        local intent=self.state.char.journey
        if self.Journeys.Valid(intent) then
            if intent.kind=="class" or intent.kind=="quest" then journeyIDs[#journeyIDs+1]=intent.id
            elseif intent.kind=="dungeon" then for _,id in ipairs(self.Dungeons:QuestIDs(intent.key,self.knowledge)) do journeyIDs[#journeyIDs+1]=id end end
        end
        self.game:Enrich(snapshot,self.knowledge,journeyIDs,yieldFn)
        local preferences=U.Copy(self.state.char.preferences)
        self.Authored.Prepare(snapshot,preferences,yieldFn)
        local ids=self.knowledge:Candidates(snapshot,preferences,yieldFn)
        local corrected=self.game:Enrich(snapshot,self.knowledge,ids,yieldFn)
        if corrected then
            -- Re-expand chains after authoritative flags correct a saved or bulk-history value.
            ids=self.knowledge:Candidates(snapshot,preferences,yieldFn)
            self.game:Enrich(snapshot,self.knowledge,ids,yieldFn)
        end
        self.Authored.Prepare(snapshot,preferences,yieldFn)
        self.Navigation.context=snapshot
        local plan=self.Planner.Build(self.knowledge,snapshot,preferences,self.plan,yieldFn,ids)
        local journeyPlan=self.Journeys.Build(intent,self.knowledge,snapshot,preferences,yieldFn)
        local classJourneys=self.Journeys.ClassCatalog(self.knowledge,snapshot,preferences,yieldFn)
        local turninPreview
        if self.DungeonCircuit.frame and self.DungeonCircuit.frame:IsShown() and not (intent and intent.kind=="turnins") then
            turninPreview=self.DungeonCircuit.Build(self.knowledge,snapshot,preferences,yieldFn)
        end
        if generation~=self.generation then self.performance.discarded=self.performance.discarded+1; return end
        -- An unrelated plan may have yielded while a dialog opened/closed.
        -- Hyjal offer changes invalidate its active job via RequestPlan; other
        -- plans ignore offers, but must never publish an expired offer map.
        snapshot.dialogOffers=self.game:DialogOffers()
        self.observations:Diff(snapshot)
        self.HUD:Progress(self.snapshot,snapshot)
        self.snapshot=snapshot; self.plan=plan
        self.DungeonCircuit.preview=turninPreview;self.DungeonCircuit.previewSnapshot=snapshot
        self.journeyPlan=journeyPlan; self.classJourneys=classJourneys; self.classSnapshot=snapshot
        if intent and journeyPlan and (intent.kind=="dungeon" or intent.kind=="class") then
            intent.taskLock=self.Journeys.TaskLock(journeyPlan,snapshot,preferences)
        end
        if intent and intent.kind=="class" and journeyPlan and journeyPlan.redirectedFrom==intent.id then
            intent.id=journeyPlan.id
        end
        if intent and intent.kind=="dungeon" and journeyPlan and #journeyPlan.selectedGoals>0 then
            intent.goals=journeyPlan.selectedGoals
            intent.lockedGoal=journeyPlan.currentRoute and journeyPlan.currentRoute.id
            if intent.followCatalog then intent.focusGoal=journeyPlan.focusGoal end
        end
        local selected=self.Map.selected
        local current=journeyPlan and journeyPlan.task
        if selected and selected.journey and (not current or current.id~=selected.id or current.action~=selected.action) then self.Map.selected=nil end
        if journeyPlan and journeyPlan.done and intent.kind=="quest" then self.state.char.journey=nil; self.journeyPlan=nil end
        -- An old release could save a seasonal gift as a class journey. Remove
        -- only that invalid intent; never abandon or mark its real quest complete.
        if journeyPlan and journeyPlan.invalidClass then self.state.char.journey=nil; self.journeyPlan=nil end
        self.Waypoints.Reconcile(snapshot)
        self.Handbook.Reconcile(snapshot)
        self.performance.plans=self.performance.plans+1
        self.performance.lastPlanMS=milliseconds()-start
        self.UI:Refresh()
        self.DungeonCircuit:RefreshUI()
        self.DungeonBiSUI:UpdateNotice()
        -- Readiness is shown by the relevant menu tab, not slash-command chat notices.
    end)
    self.jobGeneration=generation
end

function Q:Tick(elapsed)
    if not self.state then return end
    if self.job and self.jobGeneration and self.jobGeneration~=self.generation then
        self.job=nil; self.performance.discarded=self.performance.discarded+1
    end
    if not self.job and self.pending and U.Now()>=self.pending.at then self:StartPlan() end
    if self.job then
        local start=milliseconds(); local resumes=0
        repeat
            local ok,err=coroutine.resume(self.job); resumes=resumes+1
            if not ok then self:Error(err); self.job=nil
            elseif coroutine.status(self.job)=="dead" then self.job=nil end
            if ok and err=="frame" then break end
        until not self.job or resumes>=256 or milliseconds()-start>=2
        self.performance.maxSliceMS=math.max(self.performance.maxSliceMS,milliseconds()-start)
    end
    if not self.job and not self.pending and self.movementPending then
        self.movementPending=nil; self:RequestPlan("movement")
    end
    self.elapsed=(self.elapsed or 0)+elapsed
    self.mapElapsed=(self.mapElapsed or 0)+elapsed
    if self.elapsed>=0.15 then
        self.elapsed=0
        self.PartySync:Tick();self.PartySyncUI:Notice()
        self.PathBridge:Sync(); self.PathBridge:RefreshButton()
        if self.UI.arrow then self.Map:Arrow(self.UI.arrow,self.UI.distance) end
        self.Map:UpdateRoute()
        self.Nameplates:Update()
    end
    if self.mapElapsed>=2 then
        self.mapElapsed=0; self.Map:Refresh(); self.UI:AttachQuestLog(); self.MapSelection:Attach()
        self.DungeonBiSUI:UpdateNotice()
        self.UI:RefreshPreparation()
        local hearth=self.game:Hearth()
        local ready=hearth and hearth.ready or false
        if self.hearthReady~=ready then self.hearthReady=ready; self:RequestPlan("hearth") end
        local position=self.game:Position(); local old=self.lastPosition
        if U.Location(position) and (not U.Location(old) or old.mapID~=position.mapID or
            math.abs(old.x-position.x)+math.abs(old.y-position.y)>0.015 or self.Planner.NearbyChanged(self.plan,position)) then
            self.lastPosition=position; self:RequestPlan("movement")
        end
    end
end

function Q:Initialize()
    if self.state then return end
    -- If loaded in combat, defer frame creation rather than trying to create a secure item button.
    if U.Call(_G.InCombatLockdown) then self.initializePending=true; return end
    local key=U.Call(_G.UnitGUID,"player")
    if type(key)~="string" or key=="" then
        local name=U.Call(_G.UnitName,"player")
        local realm=U.Call(_G.GetRealmName)
        if not name or not realm then return end
        key=name .. "-" .. realm
    end
    local state,err=self.State.New(_G.QuestPilotDB,key)
    if not state then self:Error(err); return end
    self.state=state; _G.QuestPilotDB=state.root
    state.char.lastLoad=U.Timestamp(); state.char.loadCount=(tonumber(state.char.loadCount) or 0)+1
    self.game=self.GameAdapter.New(state)
    self.knowledge=self.Knowledge.New()
    self.knowledge:Connect(_G.LibQuestieDB)
    self.observations=self.Observations.New(state)
    self.snapshot=self.game:Snapshot()
    self.HUD.muteProgressOnce=true
    self.UI:Build(); self.UI:Refresh(); self.UI:AttachQuestLog(); self.MapSelection:Attach();self.PartySync:Initialize()
    self.CraftingCatalog.Initialize()
    self.jobGeneration=nil
    self.job=coroutine.create(function()
        self.knowledge:Index(function() coroutine.yield() end)
        self:RequestPlan("indexed")
    end)
    self:RequestPlan("login")
    self.initializePending=nil
end

function Q:RefreshHyjalOffers()
    -- Always replace ephemeral evidence, including while Hyjal is hidden.
    -- Do not mutate a snapshot captured by a running planner or turn gossip
    -- into a request to change the player's current activity.
    if self.snapshot then
        local snapshot={};for key,value in pairs(self.snapshot) do snapshot[key]=value end
        snapshot.dialogOffers=self.game:DialogOffers();self.snapshot=snapshot
    end
    local intent=self.state and self.state.char.journey
    if self.state and self.state.char.activeGuide=="undercity"
        or intent and intent.kind=="hyjal" or self.HyjalUI and self.HyjalUI:Visible()
        and self.HyjalUI.frame and self.HyjalUI.frame:IsVisible() then
        self:RequestPlan("hyjal-offers")
    end
end

function Q:Event(event,...)
    local first,second=...
    if event=="ADDON_LOADED" then
        if first==self.name and U.Call(_G.IsLoggedIn) then self:Initialize() end
        if self.state then self.UI:AttachQuestLog();self.MapSelection:Attach() end
        return
    elseif event=="PLAYER_LOGIN" then self:Initialize(); return
    elseif event=="PLAYER_REGEN_ENABLED" and self.initializePending then self:Initialize(); return end
    if not self.state then return end
    if event=="CHAT_MSG_ADDON" then self.PartySync:Receive(...);return end
    if event=="GROUP_ROSTER_UPDATE" then self.PartySync.lastRoster=-100;self.PartySync:Tick();self.PartySyncUI:Refresh();return end
    if event=="UPDATE_INVENTORY_DURABILITY" or event=="CHARACTER_POINTS_CHANGED" or event=="PLAYER_UPDATE_RESTING"
        or event=="MERCHANT_SHOW" or event=="MERCHANT_CLOSED" or event=="PLAYER_TALENT_UPDATE" then
        self.UI:RefreshPreparation(); return
    end
    if event=="PLAYER_LEVEL_UP" and U.ID(first) and first<=100 then
        self.UI.coachMemory=self.UI.coachMemory or {}
        self.UI.coachMemory.trainerLevel=first
        if self.UI.coachMemory.dismissed then self.UI.coachMemory.dismissed.trainer=nil end
    end
    if event=="NAME_PLATE_UNIT_ADDED" or event=="NAME_PLATE_UNIT_REMOVED" then
        self.Nameplates:Unit(first,event=="NAME_PLATE_UNIT_REMOVED"); return
    end
    if event=="PLAYER_LOGOUT" then self.state.char.lastLogout=U.Timestamp(); return end
    if event=="GOSSIP_SHOW" or event=="QUEST_GREETING" or event=="GOSSIP_OPTIONS_REFRESHED" then
        if event=="GOSSIP_OPTIONS_REFRESHED" and self.game.dialogKind~="gossip" then return end
        self.game:Offers(event=="QUEST_GREETING" and "greeting" or "gossip")
        local snapshot=self.game:Snapshot()
        for id in pairs(self.game.offered) do self.observations:Record("offered",id,snapshot,{npcID=self.game:NPC()}) end
        self.UI:RefreshOffers(); self:RefreshHyjalOffers(); return -- Refresh the chosen chain, never select a new route.
    elseif event=="GOSSIP_CLOSED" or event=="QUEST_FINISHED" then
        self.game:ClearOffers(); self.UI:RefreshOffers(); self:RefreshHyjalOffers(); return
    elseif event=="QUEST_DETAIL" then
        self.game:Offers("detail"); self.UI:RefreshOffers(); self:RefreshHyjalOffers()
        self.Automation:OnEvent(event)
        return
    elseif event=="QUEST_COMPLETE" then self.Automation:OnEvent(event)
    elseif event=="QUEST_ACCEPTED" or event=="QUEST_TURNED_IN" or event=="QUEST_REMOVED" then
        local id=event=="QUEST_ACCEPTED" and U.ID(second) and second or first
        if U.ID(id) then
            self.Waypoints.QuestEvent(event,id)
            self.game:RemoveOffer(id); self.UI:RefreshOffers()
            if event=="QUEST_TURNED_IN" then
                self.state.char.completed[id]=true; self.game.completed[id]=true; self.game.historyDirty=true
                self.game.recent[id]=U.Now()
            end
            local kind=event=="QUEST_ACCEPTED" and "accepted" or event=="QUEST_TURNED_IN" and "turnedIn" or "removed"
            local snapshot=self.game:Snapshot()
            self.observations:Record(kind,id,snapshot,{npcID=self.game:NPC(),xp=event=="QUEST_TURNED_IN" and U.Number(second) and second or nil})
        end
    elseif event=="PLAYER_ENTERING_WORLD" then self.HUD.muteProgressOnce=true; self.game.historyDirty=true; self.game:ClearOffers(); self.UI:RefreshOffers()
    elseif event=="HEARTHSTONE_BOUND" then self.game:RememberHearth()
    elseif event=="PLAYER_DEAD" then self.game:RememberDeathMap()
    elseif event=="PLAYER_REGEN_ENABLED" then self.UI:ApplyVisibility(); self.UI:Refresh() end
    self:RequestPlan(event)
end

local events={"ADDON_LOADED","PLAYER_LOGIN","PLAYER_LOGOUT","PLAYER_ENTERING_WORLD","QUEST_LOG_UPDATE","CHAT_MSG_ADDON","GROUP_ROSTER_UPDATE",
    "PLAYER_EQUIPMENT_CHANGED","BANKFRAME_OPENED","BANKFRAME_CLOSED","PLAYERBANKSLOTS_CHANGED",
    "PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST",
    "QUEST_ACCEPTED","QUEST_TURNED_IN","QUEST_REMOVED","QUEST_WATCH_UPDATE","QUEST_POI_UPDATE",
    "PLAYER_LEVEL_UP","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED","BAG_UPDATE_DELAYED","SKILL_LINES_CHANGED",
    "UPDATE_FACTION","SPELLS_CHANGED","GOSSIP_SHOW","GOSSIP_CLOSED","GOSSIP_OPTIONS_REFRESHED","QUEST_GREETING","QUEST_DETAIL","QUEST_COMPLETE",
    "QUEST_FINISHED","HEARTHSTONE_BOUND","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","BAG_UPDATE_COOLDOWN","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED"}
for _,event in ipairs({"UPDATE_INVENTORY_DURABILITY","CHARACTER_POINTS_CHANGED","PLAYER_UPDATE_RESTING","MERCHANT_SHOW","MERCHANT_CLOSED","PLAYER_TALENT_UPDATE"}) do events[#events+1]=event end
if _G.CreateFrame then
    local f=CreateFrame("Frame"); Q.eventFrame=f
    for _,event in ipairs(events) do
        local ok,err=pcall(f.RegisterEvent,f,event)
        if not ok then Q.errors[#Q.errors+1]="Event unavailable: " .. event end
    end
    f:SetScript("OnEvent",function(_,event,...) Q:Event(event,...) end)
    f:SetScript("OnUpdate",function(_,elapsed) Q:Tick(elapsed) end)
    _G.SLASH_QUESTPILOT1="/qp"; _G.SLASH_QUESTPILOT2="/questpilot"
    -- Blizzard owns this table. Reassigning its global binding (even to itself)
    -- taints the shared chat parser and can block protected chat actions.
    SlashCmdList.QUESTPILOT=function(command)
        if not Q.state then Q:Initialize() end
        if not Q.state then return end
        command=(command or ""):match("^%s*(.-)%s*$")
        local verb,arguments=command:match("^(%S+)%s*(.-)$")
        verb=(verb or ""):lower()
        if verb=="language" or verb=="lang" then
            if not Q:SetLanguage(arguments) and _G.DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("QuestPilot: "..Q.L.languageUsage) end
            return
        elseif verb=="go" then
            local ok,err=Q.Waypoints.Command(arguments)
            if not ok and _G.DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("QuestPilot: " .. err) end
            return
        elseif verb=="party" or verb=="sync" then Q.PartySyncUI:Open();return
        elseif verb=="way" then Q.TravelUI:OpenWaypoint(); return
        elseif verb=="stop" then
            Q.PartySync:Selected(nil)
            if Q.Farming.Active() then Q.Farming.Stop() else Q.Waypoints.Clear() end
            return
        elseif verb=="dungeons" then Q.MenuUI:Open("dungeons"); return
        elseif verb=="farm" or verb=="farming" then Q.FarmingUI:Open(); return
        elseif verb=="bis" then Q.BiSUI:Open(); return
        elseif verb=="catalog" then Q.EquipmentUI:Open();return
        elseif verb=="raids" or verb=="pvp" or verb=="rewards" then Q.EquipmentUI:Open(verb);return
        elseif verb=="craft" then Q.EquipmentUI:Open("craft");return
        elseif verb=="loot" then Q.DungeonBiSUI:Open(); return
        elseif verb=="gear" then
            local ok,report,err=pcall(Q.game.ExportEquipment,Q.game)
            if not ok then Q:Error(Q.Locale.Translate("Не удалось создать снимок экипировки: ")..tostring(report));return end
            if not report and _G.DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("QuestPilot: "..U.Text(err)) end
            return
        elseif verb=="turnins" then Q.DungeonCircuit:Open(); return
        elseif verb=="hint" then
            local task=Q:CurrentTask()
            local id=arguments and arguments:match("^%s*(%d+)%s*$")
            id=id and tonumber(id) or (not arguments or arguments:match("^%s*$")) and task and task.id
            if U.ID(id) then Q.HintUI:Open(id) end
            return
        elseif verb=="hyjal" then Q.HyjalUI:Open(); return
        elseif verb=="undercity" then
            Q.HandbookUI:Open("chains");Q.HandbookUI.chain="undercity";Q.HandbookUI:Refresh();return
        elseif verb=="bag" then Q.HandbookUI:Open("chains"); return
        elseif verb=="professions" then Q.HandbookUI:Open("professions"); return end
        command=command:lower()
        if command=="diag" then Q.UI:Export(U.JSON(Q.game:Diagnostics(Q.snapshot,Q.knowledge)),Q.L.diagnostic)
        elseif command=="export" then Q.UI:Export(Q.observations:Export(),Q.L.export)
        elseif command=="undo" then Q:Undo()
        elseif command=="resetui" then Q.HUD:Reset()
        elseif command=="hide" then Q.UI.frame:Hide(); Q.UI:SetTrackerVisible(false)
        elseif command=="show" then Q.UI:SetTrackerVisible(true)
        else Q.UI.frame:SetShown(not Q.UI.frame:IsShown()); Q.UI:Refresh() end
    end
end
