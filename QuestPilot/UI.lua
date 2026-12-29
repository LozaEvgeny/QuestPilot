local _, Q = ...
local U, UI = Q.Util, {tab="route",rows={},offset=0}
Q.UI=UI
local function text(parent,size,x,y,width,height)
    local t=parent:CreateFontString(nil,"OVERLAY",size or "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); t:SetSize(width,height)
    t:SetJustifyH("LEFT"); t:SetJustifyV("TOP"); return t
end
local function button(parent,label,x,y,width,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(width,24); b:SetPoint("TOPLEFT",x,y); b:SetText(label)
    b:SetScript("OnClick",fn); return b
end
local function window(name,width,height)
    local f=CreateFrame("Frame",name,UIParent,_G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(width,height); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function(frame) if not U.Call(_G.InCombatLockdown) then frame:StartMoving() end end)
    f:SetScript("OnDragStop",function(frame) if not U.Call(_G.InCombatLockdown) then frame:StopMovingOrSizing() end end)
    -- Blizzard's dialog texture has transparent areas; keep the tracker and
    -- window readable over bright scenery even when that texture fails.
    f.opaqueBase=f:CreateTexture(nil,"BACKGROUND",nil,-8)
    f.opaqueBase:SetPoint("TOPLEFT",7,-7);f.opaqueBase:SetPoint("BOTTOMRIGHT",-7,7)
    f.opaqueBase:SetColorTexture(.075,.056,.035,1)
    if f.SetBackdrop then
        f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=24,insets={left=7,right=7,top=7,bottom=7}})
        f:SetBackdropColor(.15,.115,.075,1); f:SetBackdropBorderColor(.72,.58,.36,1)
    end
    return f
end
local function pref() return Q.state.char.preferences end
local function questTitle(id) return U.Text(Q.knowledge:Name(id,Q.snapshot)) end

function UI:Build()
    if self.frame then return end
    local root=window("QuestPilotWindow",880,720); self.frame=root
    local f=CreateFrame("Frame",nil,root); f:SetAllPoints(root); self.legacy=f
    text(f,"GameFontNormalLarge",18,-15,650,24):SetText("QuestPilot  |cFF65D6CCFOREVER|r")
    self.status=text(f,nil,18,-43,840,34)
    button(f,Q.L.coordinates,340,-12,130,function() Q.TravelUI:OpenWaypoint() end)
    button(f,Q.L.dungeonPrepare,480,-12,214,function() Q.TravelUI:OpenDungeons() end)
    button(f,Q.L.currentGoal,704,-12,128,function() self:Current() end)
    self.legacyClose=button(f,"×",840,-12,25,function() root:Hide() end)
    for i,key in ipairs({"route","journal","class","dungeons","chains","professions","problems"}) do
        button(f,Q.L[key],18+(i-1)*101,-82,98,function() self.tab=key; self.offset=0; self:Refresh() end)
    end
    button(f,Q.L.options,730,-82,130,function() self.settings:SetShown(not self.settings:IsShown()) end)
    self.mode=button(f,"",18,-116,260,function()
        local nextMode={balanced="journal",journal="speed",speed="balanced"}
        Q:Change("option","mode",nextMode[pref().mode])
    end)
    button(f,Q.L.refresh,288,-116,150,function() Q:RequestPlan("manual") end)
    button(f,Q.L.undo,448,-116,192,function() Q:Undo() end)
    button(f,Q.L.all,650,-116,210,function() Q:Change("all") end)
    self.listTitle=text(f,"GameFontNormal",18,-155,375,25)
    for i=1,10 do
        local row=CreateFrame("Button",nil,f)
        row:SetSize(376,32); row:SetPoint("TOPLEFT",18,-184-(i-1)*33)
        row.bg=row:CreateTexture(nil,"BACKGROUND"); row.bg:SetAllPoints()
        row.label=text(row,nil,7,-4,360,26)
        row:SetScript("OnClick",function(r)
            if r.entry then self.selected=r.entry.id; self.selectedAction=r.entry.action; if r.entry.stage then Q:Change("option","dungeonStage",r.entry.stage) else self:Refresh() end end
        end)
        row:SetScript("OnMouseWheel",function(_,delta) self.offset=math.max(0,self.offset-delta*3); self:Refresh() end)
        row:EnableMouseWheel(true); self.rows[i]=row
    end
    button(f,Q.L.previous,18,-521,115,function() self.offset=math.max(0,self.offset-10); self:Refresh() end)
    self.page=text(f,nil,142,-526,125,20)
    button(f,Q.L.forward,278,-521,115,function() self.offset=self.offset+10; self:Refresh() end)
    local detailScroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    detailScroll:SetPoint("TOPLEFT",414,-154); detailScroll:SetSize(422,265)
    self.detailBody=CreateFrame("Frame",nil,detailScroll); self.detailBody:SetSize(418,295)
    detailScroll:SetScrollChild(self.detailBody)
    self.detail=text(self.detailBody,"GameFontHighlight",0,0,413,0)
    self.targetButton=button(f,Q.L.targetChoice,414,-428,422,function()
        if not self.selected then return end
        local choices=Q.knowledge:TargetDetails(self.selected)
        local selected=pref().targets[self.selected]; local at=0
        for i,target in ipairs(choices) do if selected and target.entity==selected.entity and target.id==selected.id then at=i end end
        Q:Change("target",self.selected,choices[at+1] or false)
    end)
    self.pin=button(f,Q.L.pin,414,-460,142,function() if self.selected then Q:Change("pin",self.selected) end end)
    self.exclude=button(f,Q.L.exclude,566,-460,142,function() if self.selected then Q:Change("exclude",self.selected) end end)
    button(f,Q.L.map,718,-460,142,function() Q.Map:Open(self:SelectedTask()) end)
    button(f,Q.L.unavailable,414,-491,218,function() if self.selected then Q:Change("defer",self.selected,"unavailable") end end)
    button(f,Q.L.wrongPoint,642,-491,218,function() if self.selected then Q:Change("defer",self.selected,"wrongPoint") end end)
    button(f,Q.L.difficult,414,-522,218,function() if self.selected then Q:Change("defer",self.selected,"difficult") end end)
    button(f,Q.L.restore,642,-522,218,function() if self.selected then Q:Change("restore",self.selected) end end)
    self.dungeonButton=button(f,"",18,-561,264,function()
        local keys=U.Keys(Q.DungeonCatalog); local at=0
        for i,key in ipairs(keys) do if key==pref().selectedDungeon then at=i end end
        Q:Change("option","selectedDungeon",keys[at+1] or false)
    end)
    self.prep=button(f,Q.L.prep,292,-561,125,function() self.tab="route"; Q:RequestPlan("dungeon"); self:Refresh() end)
    self.entrance=button(f,Q.L.entry,427,-561,90,function() Q.Map:Open(Q.Dungeons:Entry(pref().selectedDungeon,Q.knowledge)) end)
    self.leave=button(f,Q.L.leave,527,-561,135,function() self:Checklist() end)
    self.resume=button(f,Q.L.resume,672,-561,188,function() self.tab="route"; Q:Change("option","selectedDungeon",false) end)
    self.footer=text(f,nil,18,-598,840,18)
    self.settings=CreateFrame("Frame",nil,root,_G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    local settings=self.settings
    settings:SetAllPoints(root); settings:SetFrameLevel(root:GetFrameLevel()+20); settings:EnableMouse(true)
    if settings.SetBackdrop then settings:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); settings:SetBackdropColor(0.04,0.07,0.1,1) end
    text(settings,"GameFontNormalLarge",24,-22,700,30):SetText(Q.L.options)
    button(settings,Q.L.close,720,-20,130,function() settings:Hide() end)
    self.languageButton=button(settings,"",30,-57,390,function()
        local nextLocale=({auto="ru",ruRU="en",enUS="auto"})[pref().uiLocale] or "auto"
        Q:SetLanguage(nextLocale)
        self:RefreshLanguage()
    end)
    self.languageHelp=text(settings,"GameFontHighlightSmall",440,-64,380,22)
    settings:SetScript("OnShow",function() self:RefreshLanguage() end)
    self:RefreshLanguage()
    self.checks={}
    for i,key in ipairs({"suggest","autoAccept","autoTurnin","record","nameplateMarks","syncTracker","lockFrames","preparation","authored","progressSound"}) do
        local c=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
        c:SetPoint("TOPLEFT",24,-62-i*32); c:SetSize(26,26)
        text(c,"GameFontHighlight",36,-5,650,24):SetText(Q.L[key=="suggest" and "suggests" or key=="preparation" and "coachOff" or key])
        c:SetScript("OnClick",function(b) Q:Change("option",key,b:GetChecked()==true) end)
        self.checks[key]=c
    end
    text(settings,"GameFontHighlight",30,-435,790,30):SetText(Q.L.autoSafety)
    button(settings,Q.L.export,30,-470,300,function() self:Export(Q.observations:Export(),Q.L.export) end)
    button(settings,Q.L.diagnostic,350,-470,300,function() self:Export(U.JSON(Q.game:Diagnostics(Q.snapshot,Q.knowledge)),Q.L.diagnostic) end)
    button(settings,Q.L.resetUI,30,-511,420,function() Q.HUD:Reset() end)
    button(settings,Q.Handbook.Text("Расширенные инструменты","Advanced tools"),475,-511,345,function()
        self.advanced=true; settings:Hide(); self:Refresh()
    end)
    button(f,Q.Handbook.Text("Назад в меню","Back to menu"),18,-12,205,function() Q.MenuUI:Open("route") end)
    settings:Hide()
    Q.HandbookUI:Build(root); Q.MenuUI:Build(root)
    self:BuildTracker()
    f:Hide(); root:Hide()
    if _G.UISpecialFrames then table.insert(UISpecialFrames,"QuestPilotWindow") end
end

function UI:RefreshLanguage()
    if not self.languageButton then return end
    local selected=({ruRU="Русский",enUS="English"})[pref().uiLocale] or Q.L.languageAuto
    self.languageButton:SetText(Q.L.language..": "..selected)
    self.languageHelp:SetText(Q.L.languageReload)
end

function UI:BuildTracker()
    local f=window("QuestPilotTracker",420,360); self.tracker=f; f:SetFrameStrata("MEDIUM")
    Q.HUD:Bind(f,"tracker")
    self.trackerBrand=text(f,"GameFontNormalSmall",16,-13,90,20); self.trackerBrand:SetText("QuestPilot")
    self.trackerWeb=button(f,"Wowhead",264,-8,70,function() self:WebLinks() end)
    self.trackerOpen=button(f,Q.Handbook.Text("Меню","Menu"),338,-8,46,function() Q.MenuUI:Open(self.tab) end)
    self.fold=button(f,"-",386,-8,22,function() Q:Change("option","compact",not pref().compact) end)
    self.fold:SetHeight(20)
    self.compactTitle=text(f,"GameFontNormal",14,-11,352,18)
    if self.compactTitle.SetWordWrap then self.compactTitle:SetWordWrap(false) end
    f:SetScript("OnEnter",function(frame)
        if not self.renderedCompact or not _G.GameTooltip then return end
        GameTooltip:SetOwner(frame,"ANCHOR_BOTTOM")
        GameTooltip:SetText(self.compactTitle:GetText()); GameTooltip:AddLine(Q.L.expandHint,1,1,1,true); GameTooltip:Show()
    end)
    f:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.fold:SetScript("OnEnter",function(b)
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT"); GameTooltip:SetText(self.renderedCompact and Q.L.expandCard or Q.L.compact)
        if U.Call(_G.InCombatLockdown) then GameTooltip:AddLine(Q.L.combat,1,1,1,true) end
        GameTooltip:Show()
    end)
    self.fold:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.now=text(f,"GameFontNormalSmall",106,-13,156,20)
    self.currentButton=CreateFrame("Button",nil,f)
    self.currentButton:SetPoint("TOPLEFT",14,-40); self.currentButton:SetSize(392,48)
    self.currentAccent=self.currentButton:CreateTexture(nil,"BACKGROUND")
    self.currentAccent:SetAllPoints(); self.currentAccent:SetColorTexture(.32,.24,.07,.6)
    self.actionIcon=self.currentButton:CreateTexture(nil,"ARTWORK")
    self.actionIcon:SetSize(24,24); self.actionIcon:SetPoint("TOPLEFT",8,-8)
    self.current=text(self.currentButton,"GameFontNormalLarge",42,-8,302,0)
    Q.CreaturePreview:Build(f,self.currentButton)
    self.currentButton:SetScript("OnClick",function() self:Current() end)
    self.currentButton:SetScript("OnEnter",function(b)
        if not _G.GameTooltip or not self.currentStep then return end
        local step=self.currentStep
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT"); GameTooltip:SetText(step.title)
        GameTooltip:AddLine(step.instruction or "",1,1,1,true)
        if step.caution then GameTooltip:AddLine(step.caution,1,.7,.3,true) end
        GameTooltip:AddLine(Q.Handbook.Text("Нажми: открыть квесты и выбрать другой шаг.","Click: open quests and choose another step."),.4,.85,.8,true)
        GameTooltip:Show()
    end)
    self.currentButton:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.trackerWeb:SetScript("OnEnter",function(b)
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT"); GameTooltip:SetText("Wowhead · Forever")
        GameTooltip:AddLine(Q.Handbook.Text("Скопировать ссылку на квест, цель или предмет: Ctrl+C, затем вставить в браузер.",
            "Copy a quest, target or item link: Ctrl+C, then paste in your browser."),1,1,1,true); GameTooltip:Show()
    end)
    self.trackerWeb:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.instruction=text(f,"GameFontHighlight",16,-123,388,0)
    self.questStage=text(f,"GameFontHighlightSmall",16,-123,388,0)
    self.questStage:SetTextColor(.45,.85,1)
    self.objectives=text(f,"GameFontHighlight",16,-175,388,0)
    self.destination=text(f,nil,16,-220,388,0)
    self.explanation=text(f,nil,16,-260,388,0)
    self.advice=text(f,"GameFontHighlight",16,-275,388,0)
    self.nextStep=text(f,"GameFontNormal",16,-290,388,0)
    self.mapButton=button(f,Q.L.map,16,-320,118,function() Q.Map:Open(Q.Map:NavigationTarget()) end)
    self.hintButton=button(f,Q.Handbook.Text("Подсказка: как выполнить","Hint: how to complete"),16,-352,388,function()
        local task=Q:CurrentTask()
        if task and U.ID(task.id) then Q.HintUI:Open(task.id) end
    end)
    self.chainButton=button(f,"",16,-384,388,function()
        local task=Q:CurrentTask()
        if task then Q.MenuUI:OpenClassOverview(task.id) end
    end)
    self.chainButton:Hide()
    self.pathStatus=text(f,"GameFontHighlight",16,-352,388,40)
    self.pathButton=button(f,Q.Handbook.Text("Вести к цели","Guide to goal"),16,-396,254,function() Q.PathBridge:Resume() end)
    self.pathStop=button(f,Q.Handbook.Text("Остановить","Stop"),278,-396,126,function()
        local ok,reason=Q.PathBridge:Stop()
        if not ok then Q:Error(Q.PathBridge:Message(reason)) end
        self:Refresh()
    end)
    self.pathButton:SetScript("OnEnter",function(b)
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT"); GameTooltip:SetText("Shortest Path Forever")
        GameTooltip:AddLine(Q.Handbook.Text("Заново построить путь к цели на этой карточке и включить автоматическую смену маршрута вместе с этапами квеста. Если на карте другой маршрут, он будет заменён. Кнопка «Остановить» отдельно отключает сопровождение.",
            "Rebuild the path to this card's current goal and follow quest steps automatically. This replaces any other route on the map. Stop disables guidance separately."),1,1,1,true)
        if Q.PathBridge.lastReason then GameTooltip:AddLine(Q.PathBridge:Message(Q.PathBridge.lastReason),1,.7,.3,true) end
        GameTooltip:Show()
    end)
    self.pathButton:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.laterButton=button(f,Q.L.later,144,-320,118,function()
        if Q.Farming.Active() then Q.FarmingUI:Open(Q.Farming.Active().id); return end
        if Q.state.char.activeGuide then Q.HandbookUI:Open("chains"); return end
        if Q.Waypoints.Target() then Q.TravelUI:OpenWaypoint(); return end
        local head=Q:CurrentTask(); if head and head.id then Q:Change("defer",head.id,"manual") end
    end)
    self.currentPin=button(f,Q.L.pin,272,-320,132,function()
        if Q.Farming.Active() then Q.Farming.Stop(); return end
        if Q.state.char.journey and (Q.state.char.journey.kind=="dungeon" or Q.state.char.journey.kind=="turnins") then self:Current(); return end
        if Q.Waypoints.Target() or Q.state.char.journey then Q.Journeys.Stop(); return end
        Q.MenuUI:Details(Q:CurrentTask())
    end)
    self.trackerStatus=text(f,nil,16,-348,388,30)
    self.trackerHint=text(f,nil,16,-382,388,30); self.trackerHint:SetText(Q.L.guideHint)
    self.coordinateButton=button(f,Q.L.coordinates,16,-352,176,function() Q.TravelUI:OpenWaypoint() end)
    self.dungeonPrepButton=button(f,Q.L.dungeonPrepare,202,-352,202,function() Q.TravelUI:OpenDungeons() end)
    self.trackerDetails={self.trackerBrand,self.trackerOpen,self.trackerWeb,self.now,self.currentButton,self.questStage,self.instruction,self.objectives,
        self.destination,self.explanation,self.advice,self.nextStep,self.mapButton,self.laterButton,self.currentPin,self.trackerStatus,self.trackerHint,
        self.coordinateButton,self.dungeonPrepButton,self.pathStatus,self.pathButton,self.pathStop,self.hintButton,self.chainButton}
    self.npcControls=CreateFrame("Frame",nil,f); self.npcControls:SetSize(388,24); self.npcControls:Hide()
    self.npcFind,self.npcFindMark=Q.Automation.CreateTargetButton(self.npcControls,"QuestPilotTargetSquare",function()
        if self.npcControls:IsVisible() then return self:TargetNPC() end
    end)
    self.npcFind:SetSize(388,24);self.npcFind:SetPoint("TOPLEFT",0,0)
    self.npcFind:SetScript("OnEnter",function(b)
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:SetText(U.Text(self.npcTarget and self.npcTarget.name or "NPC"))
        GameTooltip:AddLine(Q.L.npcFindHint,1,1,1,true);GameTooltip:Show()
    end)
    self.npcFind:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    -- No backdrop, border, title or large invisible hit area around the arrow.
    local a=CreateFrame("Frame","QuestPilotArrow",UIParent); self.arrowFrame=a
    a:SetSize(112,162); a:SetFrameStrata("MEDIUM"); a:SetClampedToScreen(true)
    a:EnableMouse(true); a:SetMovable(true); a:RegisterForDrag("LeftButton")
    Q.HUD:Bind(a,"arrow")
    self.arrow=Q.HUD:CreateArrow(a); self.arrow:SetPoint("TOP",a,"TOP",0,-27); self.arrow:SetSize(96,96)
    self.arrowStatus=CreateFrame("Button",nil,a); self.arrowStatus:SetPoint("CENTER",self.arrow,"CENTER",0,0); self.arrowStatus:SetSize(48,48)
    text(self.arrowStatus,"GameFontNormalLarge",14,-10,34,30):SetText("?")
    self.arrowStatus:SetScript("OnClick",function() Q.TravelUI:OpenWaypoint() end); self.arrowStatus:Hide()
    self.distance=text(a,"GameFontNormal",0,-124,112,34); self.distance:SetJustifyH("CENTER")
    self.minus=button(a,"-",4,-2,22,function() self:ResizeArrow(-16) end)
    self.plus=button(a,"+",28,-2,22,function() self:ResizeArrow(16) end)
    self.lock=button(a,"",52,-2,56,function() Q:Change("option","lockFrames",not pref().lockFrames) end)
    for _,control in ipairs({self.minus,self.plus,self.lock}) do control:SetHeight(20) end
    local function arrowTip(owner)
        if not _G.GameTooltip then return end
        local head=Q.Map:NavigationTarget()
        GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
        GameTooltip:SetText(head and U.Text(head.title) or "QuestPilot")
        GameTooltip:AddLine(Q.L.arrowHint,1,1,1,true)
        GameTooltip:AddLine(Q.L.arrowMissingHint,1,1,1,true)
        GameTooltip:AddLine(Q.L.lockFrames .. ": " .. (pref().lockFrames and Q.L.locked or Q.L.unlocked),1,1,1,true)
        GameTooltip:AddLine(Q.L.straight,1,.8,.3,true); GameTooltip:Show()
    end
    a:SetScript("OnMouseUp",function(_,mouse) if mouse=="RightButton" then Q.TravelUI:OpenWaypoint() end end)
    for _,control in ipairs({a,self.minus,self.plus,self.lock,self.arrowStatus}) do
        control:SetScript("OnEnter",arrowTip)
        control:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    end
    -- Item use belongs only to a real secure click, never addon OnClick Lua.
    self.itemButtons={}
    for i=1,2 do
        local b=CreateFrame("Button",i==1 and "QuestPilotItemButton" or "QuestPilotItemButton2",f,"UIPanelButtonTemplate,SecureActionButtonTemplate")
        b:SetSize(388,28); b:SetPoint("TOPLEFT",f,"TOPLEFT",16,-158-(i-1)*34)
        b:RegisterForClicks("LeftButtonUp","LeftButtonDown")
        b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetSize(20,20); b.icon:SetPoint("LEFT",b,"LEFT",6,0)
        b.cooldown=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate")
        b.cooldown:SetAllPoints(b.icon); b.cooldown:EnableMouse(false)
        b.quantity=text(b,"GameFontHighlightSmall",5,-14,24,12); b.quantity:SetJustifyH("RIGHT")
        b:SetScript("PreClick",function(button)
            if U.Call(_G.InCombatLockdown) then return end
            local valid=false
            for _,action in ipairs(self:ItemActions()) do
                if action.id==button.itemID and action.questID==button.questID and action.kind==button.itemKind then valid=true end
            end
            if not valid then button:SetAttribute("type1",nil); button:SetAttribute("item",nil) end
        end)
        b:SetScript("OnEnter",function(button)
            if not _G.GameTooltip then return end
            GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
            if button.itemID and GameTooltip.SetHyperlink then GameTooltip:SetHyperlink("item:" .. button.itemID)
            else GameTooltip:SetText(button:GetText() or Q.L.useItem) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
        b:Hide(); self.itemButtons[i]=b
    end
    self.item=self.itemButtons[1]
    f:SetScript("OnUpdate",function(_,elapsed)
        self.feedbackElapsed=(self.feedbackElapsed or 0)+elapsed
        if self.feedbackElapsed<.25 then return end
        self.feedbackElapsed=0; self:RefreshItemFeedback()
    end)
    self.offers=CreateFrame("Frame",nil,f,_G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    self.offers:SetWidth(420)
    if self.offers.SetBackdrop then
        self.offers:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
        self.offers:SetBackdropColor(.12,.09,.025,.94)
    end
    self.offerText=text(self.offers,"GameFontHighlight",12,-10,396,0)
    self.offers:Hide()
    self.coach=CreateFrame("Frame",nil,f)
    self.coach:SetWidth(420)
    self.coachText=text(self.coach,"GameFontHighlight",12,-8,300,0)
    self.coachDismiss=button(self.coach,Q.L.coachHide,321,-7,88,function()
        if self.coachRow then self.coachMemory.dismissed[self.coachRow.key]=true end
        self:RefreshPreparation()
    end)
    self.coach:Hide()
end

function UI:TargetNPC()
    local task=Q:CurrentTask()
    local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,pref())
    if npc then npc=U.Copy(npc);npc.questID=task.id;npc.action=task.guideAction or task.action;npc.guideID=task.guideID end
    return npc
end

function UI:RefreshNPC(y)
    if not self.npcFind or U.Call(_G.InCombatLockdown) then return end
    local npc=self:TargetNPC()
    local macro=npc and Q.Automation.TargetMacro(npc.name)
    local visible=macro~=nil and not pref().compact and self.tracker:IsShown() and (not Q.Waypoints.Target() or npc.guideID~=nil or npc.farmID~=nil)
        and not (Q.game.DeathNavigation and Q.game:DeathNavigation())
    self.npcTarget=visible and npc or nil
    self.npcFind:SetText("|TInterface\\Icons\\Ability_MeleeDamage:16:16|t "..Q.Handbook.Text("Выбрать цель","Target NPC"))
    Q.Automation.ConfigureTargetButton(self.npcFind,self.npcTarget,npc and not npc.guideID and npc.action=="objective" and 8 or 6)
    self.npcControls:SetShown(visible)
    if visible and y then
        self.npcControls:ClearAllPoints(); self.npcControls:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y)
        return 32
    end
    return 0
end

function UI:RefreshPreparation()
    if not self.coach or not Q.game or not Q.game.Preparation then return end
    self.coachMemory=self.coachMemory or {}
    local status=Q.game:Preparation()
    local row=Q.Guide.Preparation(status,self.coachMemory,Q.snapshot.level)
    local dead=U.Call(_G.UnitIsDeadOrGhost,"player")
    local combat=U.Call(_G.InCombatLockdown)
    self.coachRow=row
    self.coach:SetShown(row~=nil and pref().preparation and dead~=true and combat~=true)
    if not row then return end
    self.coachText:SetText("|cFFFFCC44" .. Q.L.coachHeading .. ":|r " .. row.text)
    self.coachText:SetHeight(0); self.coach:SetHeight(math.max(36,self.coachText:GetStringHeight()+16))
    self.coach:ClearAllPoints()
    if self.offers:IsShown() then self.coach:SetPoint("TOPLEFT",self.offers,"BOTTOMLEFT",0,-4)
    else self.coach:SetPoint("TOPLEFT",self.tracker,"BOTTOMLEFT",0,-8) end
end

-- The native details frame owns the selected ID. Never reuse an earlier row or
-- alter Blizzard's buttons, selection, quest acceptance, or completion state.
function UI:JournalQuestID()
    local details=self.questLogDetails
    if not details or not details:IsVisible() or not U.ID(details.questID) then return end
    local id=details.questID
    local api=_G.C_QuestLog or {}
    if U.Call(api.IsOnQuest,id)==true then return id end
end

function UI:RefreshQuestLog()
    local b=self.questLogFollow
    if not b then return end
    b:SetText(Q.Handbook.Text("Вести в QuestPilot","Follow in QuestPilot"))
    if self:JournalQuestID() and not U.Call(_G.InCombatLockdown) then b:Enable() else b:Disable() end
    if self.questLogHint then
        self.questLogHint:SetText(Q.Handbook.Text("Подсказка","Hint"))
        if self:JournalQuestID() then self.questLogHint:Enable() else self.questLogHint:Disable() end
    end
end

function UI:AttachQuestLog()
    if self.questLogFollow or not Q.state or U.Call(_G.InCombatLockdown) then return end
    local map=_G.QuestMapFrame
    local details=map and (map.DetailsFrame or map.QuestsFrame and map.QuestsFrame.DetailsFrame)
    if not details then return end
    self.questLogDetails=details
    local b=CreateFrame("Button","QuestPilotQuestLogFollow",details,"UIPanelButtonTemplate")
    self.questLogFollow=b
    b:SetSize(180,20)
    b:SetPoint("TOPRIGHT",details,"BOTTOMRIGHT",-4,0)
    -- Map skins can put an opaque HIGH-strata coordinates footer here.
    -- Raise only our button; it still inherits the quest details' visibility.
    b:SetFrameStrata("DIALOG")
    b:SetClampedToScreen(true)
    b:SetScript("OnClick",function()
        local id=self:JournalQuestID()
        if id then Q.Journeys.FollowJournalQuest(id) end
        self:RefreshQuestLog()
    end)
    b:SetScript("OnShow",function() self:RefreshQuestLog() end)
    b:SetScript("OnUpdate",function(_,elapsed)
        b.elapsed=(b.elapsed or 0)+elapsed
        if b.elapsed>=.15 then b.elapsed=0; self:RefreshQuestLog() end
    end)
    b:SetScript("OnEnter",function()
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT"); GameTooltip:SetText("QuestPilot")
        GameTooltip:AddLine(Q.Handbook.Text("Сделать выбранный квест текущим: показать задачу, цели и доступный маршрут на карте. В бою недоступно.",
            "Follow this quest: show its instructions, objectives and available map route. Unavailable in combat."),1,1,1,true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    local hint=CreateFrame("Button","QuestPilotQuestLogHint",details,"UIPanelButtonTemplate")
    self.questLogHint=hint;hint:SetSize(104,20)
    hint:SetPoint("TOPRIGHT",details,"BOTTOMRIGHT",-190,0)
    hint:SetFrameStrata("DIALOG");hint:SetClampedToScreen(true)
    hint:SetScript("OnClick",function()
        local id=self:JournalQuestID()
        if id then Q.HintUI:Open(id) end
    end)
    self:RefreshQuestLog()
end

function UI:RefreshOffers()
    if not self.offers or not Q.game or not Q.game.VisibleOffers then return end
    local rows=Q.game:VisibleOffers(Q.snapshot,pref())
    local lines={"|cFFFFCC44" .. Q.L.npcOffers .. "|r"}
    for i=1,math.min(3,#rows) do
        local row=rows[i]
        lines[#lines+1]="+ " .. U.Text(row.title or Q.knowledge:Name(row.id,Q.snapshot))
    end
    if #rows>3 then lines[#lines+1]=Q.L.moreOffers .. ": " .. (#rows-3) end
    lines[#lines+1]=Q.L.offerManual
    self.offerText:SetText(table.concat(lines,"\n")); self.offerText:SetHeight(0)
    self.offers:SetHeight(self.offerText:GetStringHeight()+20)
    self.offers:ClearAllPoints()
    self.offers:SetPoint("TOPLEFT",self.tracker,"BOTTOMLEFT",0,-8)
    self.offers:SetShown(#rows>0)
    self:RefreshPreparation()
end

function UI:ResizeArrow(delta)
    if U.Call(_G.InCombatLockdown) then return end
    Q:Change("option","arrowSize",math.max(48,math.min(160,pref().arrowSize+delta)))
end

function UI:Current()
    if Q.Farming.Active() then Q.FarmingUI:Open(Q.Farming.Active().id); return end
    if Q.state.char.activeGuide then Q.HandbookUI:Open("chains"); return end
    if Q.Waypoints.Target() then Q.TravelUI:OpenWaypoint(); return end
    if Q.state.char.journey then
        local intent=Q.state.char.journey
        if intent.kind=="turnins" then Q.DungeonCircuit:Open(); return end
        if intent.kind=="reward" then Q.BiSUI:OpenReward(intent.id); return end
        if intent.kind=="hyjal" then Q.HyjalUI:Open(intent.id); return end
        if intent.kind=="quest" then Q.MenuUI:Details(Q:CurrentTask()); return end
        Q.MenuUI:Open(intent.kind=="class" and "class" or "dungeons",intent.id or intent.key); return
    end
    local head=Q:CurrentTask()
    self.selected=head and head.id or nil; self.selectedAction=head and head.action; self.tab="route"; self.offset=0
    Q.MenuUI:Open("route",head and (head.id .. ":" .. head.action))
end

function UI:RenderTracker()
    Q.PathBridge:Sync(); Q.PathBridge:RefreshButton()
    local manual=Q.Waypoints.Target()
    local head=Q:CurrentTask()
    local p=pref()
    local dungeon=Q.state.char.journey and Q.state.char.journey.kind=="dungeon" and Q.journeyPlan
    local circuit=Q.state.char.journey and Q.state.char.journey.kind=="turnins" and Q.journeyPlan
    local step=Q.Guide.Brief(head,Q.snapshot,Q.knowledge,p)
    if not head and Q.state.char.journey then
        step.title=Q.Handbook.Text("Маршрут приостановлен","Route paused")
        step.instruction=Q.Handbook.Text("Для следующего этапа пока нет готового пути. Открой меню или вернись к прокачке.","The next stage has no prepared path yet. Open the menu or return to leveling.")
        if Q.state.char.journey.kind=="class" or Q.state.char.journey.kind=="quest" or Q.state.char.journey.kind=="reward" or Q.state.char.journey.kind=="hyjal" then
            step.title=Q.journeyPlan and Q.journeyPlan.title or Q.Handbook.Text("Обновление цепочки","Updating chain")
            if Q.state.char.journey.kind=="hyjal" and Q.journeyPlan and Q.journeyPlan.current then
                step.title=Q.journeyPlan.current.title or step.title
            end
            step.instruction=Q.Journeys.PauseText(Q.journeyPlan,Q.knowledge,Q.snapshot)
        end
        if dungeon then
            step.title=dungeon.title
            step.instruction=Q.Handbook.Text("Нажми «Квесты данжа», чтобы увидеть все задания, места получения и предквесты.","Click Dungeon quests to see all quests, pickup locations and prerequisites.")
        end
    end
    local activityName=Q.Activity:Name()
    if not head and Q.Activity:Get()~="leveling" then
        local done=Q.journeyPlan and Q.journeyPlan.done
        step.title=done and Q.Handbook.Text("Маршрут завершён","Route completed") or Q.state.char.journey and step.title or activityName
        if done or not Q.state.char.journey then
            step.instruction=Q.Handbook.Text("Режим сохранён. Выбери следующую цель в меню или явно смени режим.","Mode retained. Choose the next goal in the menu or change mode explicitly.")
        end
    end
    self.now:SetText(activityName .. (head and ("  /  " .. Q.L[head.guideAction or head.action]) or ""))
    local readyLog=head and Q.snapshot.quests[head.id]
    if head and head.action=="turnin" and readyLog and readyLog.ready and not readyLog.failed then
        self.now:SetText(activityName.."  /  |cFF67E8A5"..Q.Handbook.Text("Можно сдать","Ready to turn in").."|r")
    end
    self.trackerBrand:SetText("QuestPilot")
    self.current:SetText(step.title)
    self.currentStep=step
    self.compactTitle:SetText((head and (Q.L[head.guideAction or head.action] .. ": ") or "") .. step.title)
    self.currentPin:SetText((manual or Q.state.char.journey) and Q.L.wayStopShort or Q.L.details)
    if dungeon then self.currentPin:SetText(Q.Handbook.Text("Квесты данжа","Dungeon quests")) end
    if circuit then self.currentPin:SetText(Q.Handbook.Text("Маршрут сдачи","Turn-in route")) end
    self.laterButton:SetText(head and head.guideID and Q.L.chains or manual and Q.L.coordinates or Q.L.later)
    local combat=U.Call(_G.InCombatLockdown)
    local y=96
    if not combat then
        self.current:SetHeight(0)
        local height=math.max(24,self.current:GetStringHeight())
        self.current:SetHeight(height); self.currentButton:SetHeight(height+16); y=40+height+26
        local action=head and (head.guideAction or head.action)
        local texture=action=="accept" and "AvailableQuestIcon" or action=="turnin" and "ActiveQuestIcon"
        self.actionIcon:SetTexture(texture and ("Interface\\GossipFrame\\" .. texture) or "Interface\\Icons\\INV_Misc_Map_01")
        local r,g,b=1,.72,.22
        if action=="objective" then r,g,b=.25,.75,.82 elseif action=="turnin" then r,g,b=.35,.85,.45
        elseif not head then r,g,b=.55,.6,.65 end
        self.currentAccent:SetColorTexture(r*.32,g*.32,b*.32,.85)
        self.tracker:SetBackdropBorderColor(r,g,b,1)
    end
    local itemCount=self:Item() or 0
    local localAction=head and (head.fromBag or head.indoor or head.localAction) and not U.Location(head.location)
    if head and head.fromBag and itemCount>0 then
        step.instruction=Q.Handbook.Text("Нажми кнопку предмета ниже, затем «Принять» в окне задания.",
            "Click the item button below, then Accept in the quest window.")
    end
    local function block(font,value,gap)
        font:SetText(value)
        if not combat then
            font:ClearAllPoints(); font:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y); font:SetHeight(0)
            local height=value~="" and math.max(16,font:GetStringHeight()) or 0
            font:SetHeight(height); y=y+height+(height>0 and (gap or 9) or 0)
        end
    end
    local classOverview=head and Q.Journeys.ClassOverview(head.id,Q.snapshot)
    local classStage
    if classOverview and head.action=="objective" then
        for _,row in ipairs(classOverview.rows) do if row.id==head.id then classStage=row.stage;break end end
    end
    block(self.questStage,dungeon and Q.DungeonBrowser.TrackerStage(head,dungeon,Q.snapshot) or "")
    block(self.instruction,classStage and classStage.brief and Q.Handbook.Text(classStage.brief.ru,classStage.brief.en) or step.instruction)
    if not combat then
        for i=1,itemCount do
            local b=self.itemButtons[i]; b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y)
            y=y+34
        end
    end
    local goals={}
    local rows,done=Q.Guide.ObjectiveRows(head,Q.snapshot)
    if #rows>0 then
        goals[#goals+1]=dungeon and (#rows==1 and Q.Handbook.Text("Прогресс этого задания:","This quest's progress:")
            or Q.Handbook.Text("Выполнено целей задания: ","Quest objectives complete: ")..done.."/"..#rows)
            or Q.Handbook.Text("Цели: ","Objectives: ") .. done .. "/" .. #rows
        for i=1,math.min(4,#rows) do
            local row=rows[i]
            goals[#goals+1]=row.finished and ("|cFF93AC9B✓ " .. row.text .. "|r") or ("|cFFE8F3F2• " .. row.text .. "|r")
        end
        if #rows>4 then goals[#goals+1]="+ " .. (#rows-4) .. " | " .. Q.L.details end
    else
        for i,line in ipairs(step.objectives) do if i<=4 then goals[#goals+1]="• " .. line end end
        if #step.objectives>4 then goals[#goals+1]="+ " .. (#step.objectives-4) .. " | " .. Q.L.details end
    end
    block(self.objectives,table.concat(goals,"\n"))
    local destinationLabel=classStage and classStage.materials and classStage.materials[1].buyable and Q.Handbook.Text("Вариант фарма","Farming option") or Q.L.where
    block(self.destination,head and not localAction and step.destination~="" and (destinationLabel .. ": " .. step.destination) or "")
    block(self.explanation,"")
    -- English source prose and attribution belong in Details, not the action card.
    block(self.advice,step.advice and not head.authored and (Q.L.guidance .. ": " .. step.advice) or "")
    local nextTask=Q.Activity:Get()=="leveling" and not Q.state.char.journey and not Q.state.char.activeGuide and not (head and (head.guideID or head.journey))
        and Q.plan and Q.plan.actions[manual and 1 or 2]
    block(self.nextStep,circuit and Q.DungeonCircuit.Summary(circuit)
        or dungeon and Q.DungeonBrowser.TrackerSummary(dungeon,Q.knowledge,Q.snapshot,p,head)
        or Q.Activity:Get()=="farming" and Q.Activity:NearbyText()
        or nextTask and (Q.L.next .. ": " .. Q.L[nextTask.action] .. " — " .. U.Text(nextTask.title)) or "")
    self.lock:SetText(p.lockFrames and Q.L.unlockShort or Q.L.lockShort)
    self.arrowFrame:EnableMouse(not p.lockFrames)
    self.trackerStatus:SetText("")
    if not combat then
        y=y+(self:RefreshNPC(y) or 0)
        for i,b in ipairs({self.mapButton,self.laterButton,self.currentPin}) do
            b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16+(i-1)*128,-y)
        end
        for i,b in ipairs({self.coordinateButton,self.dungeonPrepButton}) do
            b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",i==1 and 16 or 202,-y-32)
        end
        self.renderedCompact=p.compact
        for _,part in ipairs(self.trackerDetails) do part:SetShown(not p.compact) end
        self.trackerWeb:SetShown(not p.compact and head~=nil and U.ID(head.id))
        if dungeon then
            local index=0
            for _,b in ipairs({self.mapButton,self.laterButton,self.currentPin}) do
                local visible=b==self.currentPin or b==self.mapButton and head and U.Location(head.location)
                    or b==self.laterButton and head and U.ID(head.id)
                b:SetShown(not p.compact and not not visible)
                if visible then b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16+index*128,-y); index=index+1 end
            end
        end
        local showHint=not p.compact and head and U.ID(head.id) and not head.dungeonEntry and not head.dungeonChecklist
        self.hintButton:SetShown(not not showHint)
        self.hintButton:SetText(Q.Handbook.Text("Подсказка: как выполнить","Hint: how to complete"))
        if showHint then
            self.hintButton:ClearAllPoints();self.hintButton:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y-32)
            y=y+32
        end
        local overview=head and Q.Journeys.ClassOverview(head.id,Q.snapshot)
        self.chainButton:SetShown(not p.compact and overview~=nil)
        if overview and not p.compact then
            self.chainButton:SetText(Q.Journeys.ClassOverviewLabel(overview))
            self.chainButton:ClearAllPoints();self.chainButton:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y-32)
            y=y+32
        end
        self.compactTitle:SetShown(p.compact); self.fold:SetText(p.compact and "+" or "-")
        for _,part in ipairs({self.coordinateButton,self.dungeonPrepButton,self.trackerHint,self.trackerStatus,self.explanation}) do part:Hide() end
        local showPath=Q.PathBridge:API()~=nil and not localAction
        for _,part in ipairs({self.pathStatus,self.pathButton,self.pathStop}) do part:SetShown(showPath and not p.compact) end
        self.pathStatus:SetHeight(0)
        local pathHeight=math.max(16,self.pathStatus:GetStringHeight())
        self.pathStatus:SetHeight(pathHeight)
        self.pathStatus:ClearAllPoints(); self.pathStatus:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y-32)
        self.pathButton:ClearAllPoints(); self.pathButton:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",16,-y-40-pathHeight)
        self.pathStop:ClearAllPoints(); self.pathStop:SetPoint("TOPLEFT",self.tracker,"TOPLEFT",278,-y-40-pathHeight)
        self.tracker:SetHeight(p.compact and 36 or y+43+(showPath and (40+pathHeight) or 0))
        local size=p.arrowSize
        local width=math.max(112,size+12)
        self.arrow:SetSize(size,size); self.arrowFrame:SetSize(width,size+66)
        self.distance:SetWidth(width)
        self.distance:ClearAllPoints(); self.distance:SetPoint("TOPLEFT",self.arrowFrame,"TOPLEFT",0,-size-28)
        for i,b in ipairs({self.minus,self.plus,self.lock}) do
            b:ClearAllPoints(); b:SetPoint("TOPLEFT",self.arrowFrame,"TOPLEFT",(width-104)/2+({0,24,48})[i],-2)
        end
    end
    Q.CreaturePreview:Refresh()
    Q.Map:Arrow(self.arrow,self.distance); Q.HUD:SyncQuest()
end

function UI:RefreshItemFeedback()
    -- Ordinary journal items remain usable in combat. Never reconfigure their
    -- secure action/layout here. SetCooldown itself may be protected on a child.
    for _,b in ipairs(self.itemButtons or {}) do
        if b.itemID and b:IsShown() then
            local count=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,b.itemID,false,false,false)
            b.quantity:SetText(U.Number(count) and count>1 and tostring(math.floor(count)) or "")
            local start,duration,enabled=U.Call(_G.C_Item and C_Item.GetItemCooldown or _G.GetItemCooldown,b.itemID)
            local active=U.Number(start) and U.Number(duration) and duration>0 and start+duration>U.Now()
                and U.Safe(enabled) and (enabled==true or enabled==1)
            local canSetCooldown=not U.Call(_G.InCombatLockdown) or U.Call(b.cooldown.IsProtected,b.cooldown)==false
            if canSetCooldown and b.cooldown.SetCooldown then b.cooldown:SetCooldown(active and start or 0,active and duration or 0) end
            if b.icon.SetDesaturated then b.icon:SetDesaturated(not not active) end
        end
    end
end

-- WoW cannot launch a browser. Offer selected, copyable public links only.
function UI:WebLinks()
    local task=Q:CurrentTask()
    local links={}
    local function add(kind,id,caption)
        local url=Q.Guide.WowheadURL(kind,id)
        if url and #links<4 then links[#links+1]={url=url,caption=caption} end
    end
    if not task or not U.ID(task.id) then return end
    add("quest",task.id,Q.Handbook.Text("Квест","Quest"))
    local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,pref())
    if npc then add("npc",npc.id,Q.Handbook.Text("Цель","Target")) end
    for i,action in ipairs(self:ItemActions()) do add("item",action.id,Q.Handbook.Text("Предмет ","Item ") .. i) end
    if not self.webFrame then
        local f=window("QuestPilotWebLinks",460,188); self.webFrame=f; f:SetFrameStrata("FULLSCREEN_DIALOG")
        text(f,"GameFontNormal",16,-16,370,24):SetText("Wowhead · Forever")
        button(f,"×",416,-10,28,function() f:Hide() end)
        text(f,"GameFontHighlightSmall",16,-47,428,38):SetText(Q.Handbook.Text("Выбери ссылку → Ctrl+C → вставь в браузер.\nКвест и выбранный маршрут останутся прежними.",
            "Choose a link → Ctrl+C → paste in your browser.\nYour quest and route stay selected."))
        local edit=CreateFrame("EditBox",nil,f,"InputBoxTemplate"); self.webEdit=edit
        edit:SetPoint("TOPLEFT",20,-132); edit:SetSize(420,28); edit:SetAutoFocus(false); edit:SetMaxLetters(512)
        edit:SetFontObject("ChatFontNormal"); edit:SetScript("OnEscapePressed",function() f:Hide() end)
        self.webChoices={}
        for i=1,4 do
            self.webChoices[i]=button(f,"",16+(i-1)*109,-94,102,function(b)
                if b.url then edit:SetText(b.url); edit:SetFocus(); edit:HighlightText() end
            end)
        end
        if _G.UISpecialFrames then table.insert(UISpecialFrames,"QuestPilotWebLinks") end
    end
    for i,b in ipairs(self.webChoices) do
        b.url=links[i] and links[i].url; b:SetShown(b.url~=nil); b:SetText(links[i] and links[i].caption or "")
    end
    self.webFrame:Show(); self.webEdit:SetText(links[1].url); self.webEdit:SetFocus(); self.webEdit:HighlightText()
end

function UI:ItemActions()
    local actions={}
    local head=Q:CurrentTask()
    if not head or Q.Waypoints.Target() or U.Call(_G.UnitIsDeadOrGhost,"player") then return actions end
    local id=head.id
    local log=id and Q.snapshot.quests[id]
    local step=id and Q.DungeonSteps[id]
    local function add(itemID,kind,label)
        if not U.ID(itemID) then return end
        local count=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,itemID,false,false,false)
        if not U.Number(count) then count=(Q.snapshot.items or {})[itemID] end
        if not U.Number(count) or count<=0 then return end
        actions[#actions+1]={id=itemID,questID=id,kind=kind,label=label or Q.L.useItem}
    end
    -- Travel's immediate action must win over a quest item at the destination.
    if head.viaHearth then
        local hearth=Q.game:Hearth()
        if hearth and hearth.ready then
            add(6948,"hearth",Q.Handbook.Text("Использовать камень возвращения","Use Hearthstone"))
            return actions
        end
    end
    if head.fromBag and head.action=="accept" and not log and not (Q.snapshot.completed or {})[id]
        and U.Call(_G.C_QuestLog and C_QuestLog.IsOnQuest,id)~=true then
        add(step and step.startItem,"start",Q.Handbook.Text("Открыть задание из предмета","Open quest from item"))
        if actions[1] and actions[1].id==17008 then actions[1].label=Q.Handbook.Text("Использовать свиток","Use scroll") end
    elseif log and not log.ready and not log.failed and head.action=="objective" and not head.objectivesCollected then
        if id==96018 then
            -- Guidance describes prerequisites; it must not remove an owned
            -- quest item's secure action. Let the game check range/reagents.
            add(271882,"quest",Q.Handbook.Text("Использовать детали пилона","Use pylon parts"))
            if log.itemID~=271882 then add(log.itemID,"quest",Q.L.useItem) end
        elseif id==93606 then
            -- Re-read bag counts for the secure click, including PreClick.
            local live={quests={[id]=log},items={}}
            Q.Walkthroughs:TrackItems(id,live)
            local current=Q.Walkthroughs:Current(id,live)
            if current and current.stage=="combine" then
                add(260245,"tool",Q.Handbook.Text("Собрать букет","Combine bouquet"))
            end
        elseif step and step.useItems then
            local d=Q.DungeonCatalog[step.useItems.dungeon]
            if Q.snapshot.inInstance and d and Q.snapshot.instanceID==d.instanceID then
                for _,item in ipairs(step.useItems) do add(item.id,"tool",Q.Handbook.Text(item.ru,item.en)) end
            end
        else
            add(log.itemID,"quest",Q.L.useItem)
            local note=Q.Locale.Catalog("HyjalData").notes[id]
            if note and note.item and note.item~=log.itemID then add(note.item,"quest",Q.L.useItem) end
        end
    end
    return actions
end

function UI:Item()
    if U.Call(_G.InCombatLockdown) or not self.itemButtons then return 0 end
    local actions=self:ItemActions()
    local visible=self.tracker:IsShown() and not pref().compact
    local count=0
    for i,b in ipairs(self.itemButtons) do
        local action=visible and actions[i]
        -- Quest starters/tools must not retain a stale clickable action in combat.
        -- Ordinary journal items retain their existing in-combat usability.
        local condition=action and (action.kind=="quest" and "show" or "[combat] hide; show") or "hide"
        local driver=type(_G.RegisterStateDriver)=="function" and pcall(_G.RegisterStateDriver,b,"visibility",condition)
        if not driver then action=nil end
        b:SetAttribute("type1",action and "item" or nil); b:SetAttribute("item",action and ("item:" .. action.id) or nil)
        b.itemID=action and action.id; b.questID=action and action.questID; b.itemKind=action and action.kind
        if action then
            b:SetText(action.label)
            local icon=U.Call(_G.C_Item and C_Item.GetItemIconByID or _G.GetItemIcon,action.id)
            b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            b:Show(); count=count+1
        else b:Hide() end
    end
    self:RefreshItemFeedback()
    return count
end

function UI:Entries()
    local list={}; local p=pref(); local k,s=Q.knowledge,Q.snapshot
    local function add(id,extra)
        local row=extra or {}; row.id=id; row.title=row.title or questTitle(id); list[#list+1]=row
    end
    if self.tab=="route" then for _,task in ipairs(Q.plan and Q.plan.actions or {}) do add(task.id,{action=task.action,title=(task.forecast and "~ " or "") .. Q.L[task.action] .. ": " .. U.Text(task.title)}) end
    elseif self.tab=="journal" then for _,id in ipairs(U.Keys(s.quests)) do add(id) end
    elseif self.tab=="class" then
        for _,id in ipairs(k.classIDs) do
            local f=k:Get(id)
            if f and U.MaskMatches(f.classMask,s.classID)==true then add(id) end
        end
    elseif self.tab=="problems" then
        local seen={}
        for _,r in ipairs(Q.plan and Q.plan.problems or {}) do add(r.id); seen[r.id]=true end
        for _,id in ipairs(U.Keys(p.deferred)) do if not seen[id] then add(id) end end
    elseif self.tab=="dungeons" then
        self.stages=Q.Dungeons:Stages(p.selectedDungeon,k,s,p)
        for i,stage in ipairs(self.stages) do add(stage.id,{title=(stage.done and "✓ " or "○ ") .. U.Text(stage.text or stage.title),stage=i}) end
    end
    return list
end

function UI:SelectedTask()
    if self.tab=="dungeons" then
        local stage=(self.stages or {})[pref().dungeonStage]
        if stage and stage.id==self.selected and U.Location(stage.location) then return stage end
    end
    for _,task in ipairs(Q.plan and Q.plan.actions or {}) do
        if task.id==self.selected and (not self.selectedAction or task.action==self.selectedAction) then return task end
    end
    if not self.selected then return end
    local s=Q.Availability.Evaluate(self.selected,Q.knowledge:Get(self.selected),Q.snapshot,pref())
    local action=s.status=="ready" and "turnin" or s.status=="active" and "objective" or "accept"
    local locations=Q.knowledge:Locations(self.selected,action,Q.snapshot,pref())
    local point=Q.Navigation.Nearest(locations,Q.snapshot.position)
    return {id=self.selected,action=action,location=point,title=Q.knowledge:Name(self.selected,Q.snapshot),
        source=point and point.source,confidence=point and point.confidence}
end

function UI:Select(id,action)
    self.selected=id; self.selectedAction=action
    if not self.advanced then
        local task=self:SelectedTask()
        local intent=Q.state.char.journey
        if intent and Q.journeyPlan then
            for _,row in ipairs(Q.journeyPlan.rows or {}) do
                if row.id==id then
                    if intent.kind=="reward" then Q.BiSUI:OpenReward(intent.id)
                    elseif intent.kind=="hyjal" then Q.HyjalUI:Open(intent.id)
                    elseif intent.kind=="quest" then Q.MenuUI:Details(Q:CurrentTask())
                    else Q.MenuUI:Open(intent.kind=="class" and "class" or "dungeons",intent.id or intent.key) end
                    return
                end
            end
        end
        Q.MenuUI:Open("route",id .. ":" .. (action or task and task.action or "objective"),task)
    else self.frame:Show(); self:Refresh() end
end

function UI:Refresh()
    if not self.frame or not Q.snapshot then return end
    local k,s,p=Q.knowledge,Q.snapshot,pref()
    local lines={Q.L.beta}
    if k.problem then lines[#lines+1]=Q.L[k.problem] elseif not k.ready then lines[#lines+1]=Q.L.scanning end
    self.status:SetText(table.concat(lines,"  ·  "))
    Q.HandbookUI:Refresh()
    if self.tab=="chains" or self.tab=="professions" then
        self:RenderTracker(); self:Item(); self:RefreshOffers(); Q.Map:Refresh(); Q.Nameplates:Refresh()
        if Q.TravelUI then Q.TravelUI:RefreshDungeons() end
        Q.MenuUI:Refresh()
        return
    end
    self.mode:SetText(Q.L[p.mode=="journal" and "journalMode" or p.mode])
    for key,b in pairs(self.checks) do b:SetChecked(p[key]) end
    self.dungeonButton:SetText(p.selectedDungeon and Q.Dungeons:Name(p.selectedDungeon) or Q.L.dungeons .. ": —")
    for _,b in ipairs({self.dungeonButton,self.prep,self.entrance,self.leave,self.resume}) do b:SetShown(self.tab=="dungeons") end
    self.listTitle:SetText(Q.L[self.tab] .. (self.tab=="dungeons" and (" · " .. Q.L.schematic) or ""))
    local entries=self:Entries()
    self.offset=math.max(0,math.min(self.offset,math.max(0,#entries-10)))
    if not self.selected and entries[1] then self.selected=entries[1].id end
    for i,row in ipairs(self.rows) do
        local entry=entries[self.offset+i]; row.entry=entry; row:SetShown(entry~=nil)
        if entry then
            local head=Q.plan and Q.plan.actions[1]
            local current=head and head.id==entry.id and (not entry.action or head.action==entry.action)
            row.label:SetText((current and ("|cFFFFCC44> " .. Q.L.goalNow .. ": ") or (p.excluded[entry.id] and "− " or "")) .. entry.title .. (current and "|r" or ""))
            local selected=entry.id==self.selected and (not entry.action or not self.selectedAction or self.selectedAction==entry.action)
            row.bg:SetColorTexture(current and .3 or selected and .12 or .07,current and .23 or selected and .28 or .11,current and .07 or selected and .32 or .15,1)
        end
    end
    self.page:SetText(#entries>0 and (tostring(self.offset+1) .. "–" .. math.min(self.offset+10,#entries) .. " / " .. #entries) or "0")
    local id=self.selected; local details={}
    if id then
        local fact=k:Get(id); local status=Q.Availability.Evaluate(id,fact,s,p)
        details={"|cFF65D6CC" .. questTitle(id) .. "|r  #" .. id,Q.Availability.Describe(status)}
        local task=self:SelectedTask()
        if task then
            if task.forecast then details[#details+1]=Q.L.forecast end
            local step=Q.Guide.Step(task,s,k,p)
            details[#details+1]=Q.L.what .. ": " .. step.instruction
            details[#details+1]=Q.L.where .. ": " .. step.destination
            if step.caution then details[#details+1]=step.caution end
            if step.route then details[#details+1]=step.route end
            if step.advice then
                details[#details+1]=step.adviceFull or step.advice
                details[#details+1]=step.adviceStatus .. "\n" .. U.Text(step.adviceSource)
            end
        end
        if task and task.location then
            local point=task.location
            details[#details+1]=Q.Map:Name(point.mapID) .. string.format(" · %.1f, %.1f",point.x*100,point.y*100)
            details[#details+1]=Q.L.straight
        else details[#details+1]=Q.L.noLocation end
        if task and task.reason then details[#details+1]=Q.L.why .. ": " .. Q.L[task.reason] end
        if task and task.ambiguous then details[#details+1]=Q.L.ambiguous end
        details[#details+1]=Q.L.source .. ": " .. U.Text(task and task.source or fact and (fact.sourceURL or fact.source) or "client")
        details[#details+1]=Q.L[task and task.confidence or fact and fact.confidence or "live"]
        if fact and fact.build then details[#details+1]=Q.L.dataBuild .. ": " .. fact.build end
        if fact and fact.hint then details[#details+1]=U.Text(fact.hint) end
        if self.tab=="class" then details[#details+1]=Q.L.classUnknown end
        if fact then
            for _,field in ipairs({"preAll","preAny"}) do
                if fact[field] and #fact[field]>0 then
                    details[#details+1]=Q.L[field=="preAll" and "prerequisite" or "alternatives"] .. ": " .. table.concat(fact[field],", ")
                end
            end
        end
        for _,o in ipairs(s.quests[id] and s.quests[id].objectives or {}) do details[#details+1]=(o.finished and "✓ " or "○ ") .. U.Text(o.text) end
        if self.tab=="dungeons" then
            local stage=(self.stages or {})[p.dungeonStage]
            if stage then details[#details+1]=Q.L.floor .. " " .. p.dungeonStage .. ": " .. U.Text(stage.text or "") end
            details[#details+1]=Q.L.dungeonUnknown
            for _,target in ipairs(k:TargetDetails(id)) do
                details[#details+1]=target.entity .. ": " .. U.Text(target.name) .. " #" .. target.id
            end
        end
    else details={self.tab=="dungeons" and Q.L.noDungeonData or Q.L.noPlan} end
    self.detail:SetText(table.concat(details,"\n\n"))
    self.detailBody:SetHeight(math.max(295,self.detail:GetStringHeight()+15))
    local targets=id and k:TargetDetails(id) or {}
    self.targetButton:SetShown(#targets>0)
    local target=id and p.targets[id]
    self.targetButton:SetText(Q.L.targetChoice .. ": " .. (target and (target.entity .. " #" .. target.id) or Q.L.auto))
    self.pin:SetText(p.pinned==id and Q.L.unpin or Q.L.pin)
    self.exclude:SetText(id and p.excluded[id] and Q.L.include or Q.L.exclude)
    self:RenderTracker()
    local warnings={}
    for _,key in ipairs(Q.plan and Q.plan.warnings or {}) do warnings[#warnings+1]=Q.L[key] end
    self.footer:SetText(warnings[1] or Q.L.straight)
    self:Item(); self:RefreshOffers(); Q.Map:Refresh(); Q.Nameplates:Refresh()
    if Q.TravelUI then Q.TravelUI:RefreshDungeons() end
    Q.MenuUI:Refresh()
end

function UI:SetTrackerVisible(visible)
    self.pendingVisibility=visible
    self:ApplyVisibility()
end

function UI:ApplyVisibility()
    if U.Call(_G.InCombatLockdown) or self.pendingVisibility==nil then return end
    self.tracker:SetShown(self.pendingVisibility)
    self.arrowFrame:SetShown(self.pendingVisibility and not Q.PathBridge:External())
    self.pendingVisibility=nil
    -- Hidden replans omit inline actions; showing must rebuild their row space.
    self:RenderTracker()
end

function UI:Checklist()
    local c=Q.Dungeons:Checklist(pref().selectedDungeon,Q.knowledge,Q.snapshot,pref())
    local lines={Q.L.leave,"",Q.L.remaining .. ": " .. #c.remaining}
    for _,id in ipairs(c.remaining) do lines[#lines+1]=Q.knowledge:Name(id,Q.snapshot) end
    lines[#lines+1]="\n" .. Q.L.ready .. ": " .. #c.ready
    for _,id in ipairs(c.ready) do lines[#lines+1]=Q.knowledge:Name(id,Q.snapshot) end
    lines[#lines+1]="\n" .. Q.L.required .. ": " .. #c.missing
    for _,r in ipairs(c.missing) do lines[#lines+1]=Q.knowledge:Name(r.id,Q.snapshot) .. " — " .. Q.Availability.Describe(r.status) end
    self:Export(table.concat(lines,"\n"),Q.L.leave)
end

function UI:Export(value,title)
    if not self.exportFrame then
        local f=window("QuestPilotExport",790,530); self.exportFrame=f
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        self.exportTitle=text(f,"GameFontNormal",18,-17,620,26)
        button(f,Q.L.close,648,-12,123,function() f:Hide() end)
        text(f,nil,18,-49,744,33):SetText(Q.L.copied)
        local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",18,-91); scroll:SetSize(729,415)
        local edit=CreateFrame("EditBox",nil,scroll); edit:SetMultiLine(true); edit:SetAutoFocus(false)
        edit:SetFontObject("ChatFontNormal"); edit:SetWidth(716); edit:SetMaxLetters(0)
        edit:SetScript("OnEscapePressed",function() f:Hide() end)
        scroll:SetScrollChild(edit); self.exportEdit=edit
        if _G.UISpecialFrames then table.insert(UISpecialFrames,"QuestPilotExport") end
    end
    self.exportTitle:SetText(title); self.exportEdit:SetText(value)
    self.exportFrame:Show(); self.exportEdit:SetFocus(); self.exportEdit:HighlightText()
end
