local _,Q=...
local U,V=Q.Util,{}
Q.HintUI=V
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function label(parent,font,x,y,w,h)
    local f=parent:CreateFontString(nil,"OVERLAY",font)
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetJustifyV("TOP");return f
end
local function button(parent,caption,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,26);b:SetText(caption);b:SetScript("OnClick",fn);return b
end
local function panel(parent,x,y,w,h,r,g,b)
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(r,g,b,1);return f
end

function V:LinkText(text,points)
    return Q.Hints.CoordinateText(text,points or self.card and self.card.coordinatePoints,function(caption,point)
        local card=self.card
        if not card or not self.coordinateLinks then return caption end
        local key=table.concat({"qphint",self.linkSession or 0,card.id,card.action,point.mapID,
            string.format("%.8f",point.x),string.format("%.8f",point.y)},":")
        self.coordinateLinks[key]={point=U.Copy(point),id=card.id,action=card.action}
        return "|cFF66DDFF|H"..key.."|h["..caption.."]|h|r"
    end)
end

function V:CoordinateLink(link)
    if not U.Safe(link) or type(link)~="string" or #link>160 or not self.frame or not self.frame:IsShown() then return end
    local entry=self.coordinateLinks and self.coordinateLinks[link]
    if entry and self.card and self.id==entry.id and self.card.action==entry.action and U.Location(entry.point) then return entry end
end

function V:TravelCoordinate(link,mouse)
    if mouse~="LeftButton" and mouse~="RightButton" then return false end
    local entry=self:CoordinateLink(link)
    if not entry then return false end
    if U.Call(_G.InCombatLockdown) then
        self.message=Q.PathBridge:Message("combat");self:Refresh();return false
    end
    local card=self:CurrentCard()
    if not card or card.id~=entry.id or card.action~=entry.action or not Q.Hints.HasCoordinate(card,entry.point) then
        self.message=T("Этап задания изменился. Выбери координаты в обновлённой подсказке.","The quest stage changed. Choose a point in the refreshed hint.")
        self:Refresh();return false
    end
    local point=U.Copy(entry.point)
    local title=Q.Map:Name(point.mapID)..string.format(" / %.1f, %.1f",point.x*100,point.y*100)
    local task={id=card.id,action="waypoint",title=title,location=point,confidence="manualPoint"}
    if mouse=="RightButton" then Q.Map:Open(task)
    else
        -- A one-off route preserves the quest journey and never completes a step.
        local ok,reason=Q.PathBridge:Navigate(task,false)
        if not ok then self.message=Q.PathBridge:Message(reason);self:Refresh();return false end
        if Q.UI then Q.UI:Refresh() end
    end
    if _G.GameTooltip then GameTooltip:Hide() end
    self.frame:Hide();return true
end

function V:BindCoordinates(frame)
    -- Native Frame hyperlinks keep normal FontString wrapping and scrolling.
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkClick",function(_,link,_,mouse) self:TravelCoordinate(link,mouse) end)
    frame:SetScript("OnHyperlinkEnter",function(owner,link)
        local entry=self:CoordinateLink(link)
        if not entry or not _G.GameTooltip then return end
        GameTooltip:SetOwner(owner,"ANCHOR_CURSOR")
        GameTooltip:SetText(Q.Map:Name(entry.point.mapID)..string.format(" / %.1f, %.1f",entry.point.x*100,entry.point.y*100))
        GameTooltip:AddLine(T("ЛКМ — маршрут сюда.\nПКМ — показать на карте.","Left-click: route here.\nRight-click: show on map."),1,1,1,true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnHyperlinkLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
end

function V:Snapshot()
    -- Refresh only relevant live journal records into a private copy. The full
    -- game adapter Snapshot reconciles saved history; hint browsing must not.
    local s=U.Copy(Q.snapshot)
    if not s then return end
    local api=_G.C_QuestLog or {}
    if type(api.IsOnQuest)~="function" then return s end
    local ids={[self.id or 0]=true}
    for id in pairs(Q.QuestHints) do ids[id]=true end
    s.position=Q.game and U.Call(Q.game.Position,Q.game) or s.position
    local cache={maps={},count=0}
    for id in pairs(ids) do if U.ID(id) then
        local on=U.Call(api.IsOnQuest,id)
        if U.Safe(on) and on==false then s.quests[id]=nil
        elseif U.Safe(on) and on==true then
            local old=s.quests[id] or {}
            local ready=U.Call(api.IsComplete,id)
            if ready==nil then ready=U.Call(_G.IsQuestComplete,id) end
            local failed=U.Call(api.IsFailed,id)
            local raw=U.Call(api.GetQuestObjectives,id)
            local objectives=old.objectives or {}
            if type(raw)=="table" then
                objectives={}
                for i,o in ipairs(raw) do
                    if i>50 then break end
                    objectives[#objectives+1]={text=U.Safe(o.text) and o.text or "",type=U.Safe(o.type) and o.type or "",
                        finished=U.Safe(o.finished) and o.finished==true,
                        numFulfilled=U.Number(o.numFulfilled) and o.numFulfilled or nil,
                        numRequired=U.Number(o.numRequired) and o.numRequired or nil}
                end
            end
            local location=Q.game and U.Call(Q.game.QuestLocation,Q.game,id,s.position,cache)
            local title=U.Call(api.GetTitleForQuestID,id)
            s.quests[id]={id=id,title=U.Safe(title) and type(title)=="string" and title or old.title,
                ready=ready==nil and old.ready or U.Safe(ready) and ready==true,
                failed=failed==nil and old.failed or U.Safe(failed) and failed==true,
                objectives=objectives,location=U.Location(location) and location or nil,itemID=old.itemID}
        end
        local completed=U.Call(api.IsQuestFlaggedCompleted,id)
        if U.Safe(completed) and type(completed)=="boolean" then s.completed[id]=completed end
        if s.quests[id] and Q.Walkthroughs then Q.Walkthroughs:TrackItems(id,s) end
    end end
    return s
end

function V:Build()
    if self.frame then return end
    local f=CreateFrame("Frame","QuestPilotHints",UIParent,_G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    self.frame=f;f:SetSize(850,610);f:SetPoint("CENTER");f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function() if not U.Call(_G.InCombatLockdown) then self.dragging=true;self:SyncTargetButton();f:StartMoving() end end)
    f:SetScript("OnDragStop",function() f:StopMovingOrSizing();self.dragging=false;self:SyncTargetButton() end)
    if f.SetBackdrop then
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
        f:SetBackdropColor(.025,.045,.06,.99);f:SetBackdropBorderColor(.24,.65,.65,1)
    end
    self.title=label(f,"GameFontNormalLarge",20,-17,766,28)
    self.stage=label(f,"GameFontHighlightSmall",20,-51,790,20)
    button(f,"×",805,-12,28,function() f:Hide() end)
    self.hintTab=button(f,T("Подсказка","Hint"),20,-76,160,function() self.tab="hint";self:Refresh() end)
    self.goalsTab=button(f,T("Цели задания","Quest objectives"),188,-76,160,function() self.tab="goals";self:Refresh() end)
    self.body=CreateFrame("Frame",nil,f);self.body:SetPoint("TOPLEFT",20,-115);self.body:SetSize(810,407)
    local b=self.body
    self.readScroll=CreateFrame("ScrollFrame",nil,b,"UIPanelScrollFrameTemplate")
    self.readScroll:SetPoint("TOPLEFT",0,0);self.readScroll:SetSize(364,407)
    self.readBody=CreateFrame("Frame",nil,self.readScroll);self.readBody:SetSize(354,407)
    self.readScroll:SetScrollChild(self.readBody)
    local left=self.readBody
    self:BindCoordinates(left)
    label(left,"GameFontNormal",0,0,346,20):SetText(T("КРАТКО","OVERVIEW"))
    self.summary=label(left,"GameFontHighlight",0,-29,346,76)
    local action=panel(left,0,-116,352,139,.06,.17,.17);self.actionPanel=action
    self:BindCoordinates(action)
    label(action,"GameFontNormal",14,-12,324,22):SetText(T("ЧТО СДЕЛАТЬ","WHAT TO DO"))
    self.answer=label(action,"GameFontNormalLarge",14,-44,324,83)
    self.where=label(left,"GameFontHighlight",0,-269,346,50)
    self.tip=label(left,"GameFontHighlightSmall",0,-331,346,70)
    self.expanded=label(left,"GameFontHighlight",0,-415,346,0)
    self.visual=panel(b,400,0,410,407,.06,.08,.095)
    self:BindCoordinates(self.visual)
    self.visualHeading=label(self.visual,"GameFontNormal",12,-10,386,20)
    self.mapCanvas=CreateFrame("Frame",nil,self.visual);self.mapCanvas:SetPoint("TOPLEFT",12,-39);self.mapCanvas:SetSize(386,244)
    self.tiles={}
    self.pin=CreateFrame("Frame",nil,self.mapCanvas);self.pin:SetSize(24,24)
    self.pin:SetFrameLevel(self.mapCanvas:GetFrameLevel()+3)
    local marker=self.pin:CreateTexture(nil,"OVERLAY");marker:SetAllPoints();marker:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_6")
    self.pin.label=label(self.pin,"GameFontNormalSmall",-38,-25,100,18)
    self.pin.label:SetJustifyH("CENTER");self.pin.label:SetText(T("Цель","Target"))
    self.locationCaption=label(self.visual,"GameFontHighlightSmall",12,-288,386,22)
    self.mapNote=label(self.visual,"GameFontHighlightSmall",12,-316,386,72)
    self.nodes={}
    for i=1,3 do
        local n=panel(self.visual,12,-40-(i-1)*111,386,96,.10,.13,.15)
        self:BindCoordinates(n)
        n.number=label(n,"GameFontNormalLarge",10,-12,28,28)
        n.icon=n:CreateTexture(nil,"ARTWORK");n.icon:SetPoint("TOPLEFT",45,-16);n.icon:SetSize(48,48)
        n.title=label(n,"GameFontNormal",105,-12,266,23)
        n.body=label(n,"GameFontHighlightSmall",105,-40,266,45)
        n.arrow=label(self.visual,"GameFontNormal",191,-136-(i-1)*111,25,18);n.arrow:SetText("v")
        self.nodes[i]=n
    end
    self.diagramCaption=label(self.visual,"GameFontHighlightSmall",12,-378,386,20)
    self.npcPanel=panel(self.visual,12,-284,386,120,.075,.14,.16)
    self.npcHeading=label(self.npcPanel,"GameFontNormalSmall",122,-5,148,18)
    self.npcName=label(self.npcPanel,"GameFontNormal",122,-24,252,34)
    self.npcInfo=label(self.npcPanel,"GameFontHighlightSmall",122,-60,252,18)
    self.npcLoot=label(self.npcPanel,"GameFontHighlightSmall",122,-80,252,36)
    self.npcPrevious=button(self.npcPanel,"<",308,-3,28,function() self:CycleCreature(-1) end)
    self.npcNext=button(self.npcPanel,">",342,-3,28,function() self:CycleCreature(1) end)
    self.npcPrevious:SetHeight(20);self.npcNext:SetHeight(20)
    local ok,model=pcall(CreateFrame,"PlayerModel",nil,self.npcPanel)
    if ok and model then
        self.npcModel=model;model:SetSize(112,112);model:SetPoint("TOPLEFT",4,-4)
        model:EnableMouse(false)
        model:SetScript("OnModelLoaded",function() self:CreatureLoaded() end)
    end
    self.npcModelStatus=label(self.npcPanel,"GameFontHighlightSmall",8,-42,104,60)
    self.npcModelStatus:SetJustifyH("CENTER")
    self.npcPanel:EnableMouse(true)
    self.npcPanel:SetScript("OnEnter",function(f)
        if not _G.GameTooltip or not self.npcTooltip then return end
        GameTooltip:SetOwner(f,"ANCHOR_RIGHT");GameTooltip:SetText(self.npcName:GetText())
        GameTooltip:AddLine(self.npcTooltip,1,1,1,true);GameTooltip:Show()
    end)
    self.npcPanel:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.npcPanel:Hide()
    self.goals=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    self.goals:SetPoint("TOPLEFT",20,-115);self.goals:SetSize(790,407)
    self.goalsBody=CreateFrame("Frame",nil,self.goals);self.goalsBody:SetSize(778,407);self.goals:SetScrollChild(self.goalsBody)
    self:BindCoordinates(self.goalsBody)
    self.goalsText=label(self.goalsBody,"GameFontHighlight",0,0,778,0)
    self.previous=button(f,"<",20,-542,40,function() self:Cycle(-1) end)
    self.page=label(f,"GameFontHighlightSmall",72,-549,100,20)
    self.next=button(f,">",174,-542,40,function() self:Cycle(1) end)
    self.mapButton=button(f,T("Карта","Map"),280,-542,112,function() self:Map() end)
    self.follow=button(f,T("Вести по квесту","Follow quest"),400,-542,190,function() self:Follow() end)
    self.source=button(f,T("Источники / Wowhead","Sources / Wowhead"),600,-542,230,function()
        local card=self:CurrentCard()
        if card then Q.UI:Export((card.source or Q.Guide.WowheadURL("quest",card.id) or "") .. "\n\n"
            .. T("Описание ориентиров: QuestPilot. Данные целей: журнал и QuestieDB. Схемы не являются планом помещений в масштабе.",
                "Landmark descriptions: QuestPilot. Objectives: your journal and QuestieDB. Diagrams are not floor plans to scale."),T("Источники подсказки","Hint sources")) end
    end)
    self.feedback=label(f,"GameFontHighlightSmall",20,-582,810,20)
    f:SetScript("OnUpdate",function(_,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed
        self:UpdateCreature()
        self:PositionTargetButton()
        if self.pin:IsShown() then self.pin:SetAlpha(.8+.2*math.sin(U.Now()*3)) end
        if self.elapsed>=1 then self.elapsed=0;self:Refresh() end
    end)
    f:SetScript("OnHide",function() f:StopMovingOrSizing();self.dragging=false;self.pin:Hide();self.card=nil;self.coordinateLinks=nil;self:ClearCreature()
        if _G.GameTooltip then GameTooltip:Hide() end
    end)
    if _G.UISpecialFrames then table.insert(UISpecialFrames,"QuestPilotHints") end
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent",function() self:SyncTargetButton() end)
    f:Hide()
end

function V:TargetNPC(card)
    if not self.frame or not self.frame:IsVisible() or self.tab=="goals" or self.dragging
        or not self.npcPanel:IsVisible() or self.npcQuest~=self.id then return end
    card=card or self:CurrentCard()
    if not card or card.id~=self.id or card.action~="objective" or card.failed or not card.inJournal then return end
    for _,row in ipairs(card.creatures or {}) do if row.id==self.npcID then
        return {id=row.id,name=row.name,questID=card.id,action=card.action}
    end end
end

-- Keep the secure button separate from the hint's parent/anchor tree. Making
-- it a child would protect the entire live, scrollable hint window in combat.
function V:BuildTargetButton()
    if self.npcTargetButton or U.Call(_G.InCombatLockdown) then return end
    local b=Q.Automation.CreateTargetButton(UIParent,"QuestPilotHintTargetSkull",function() return self:TargetNPC() end)
    self.npcTargetButton=b;b:Hide()
    b:SetFrameStrata("FULLSCREEN_DIALOG")
    b.icon=b:CreateTexture(nil,"OVERLAY");b.icon:SetPoint("CENTER");b.icon:SetTexture("Interface\\Icons\\Ability_MeleeDamage")
    b:SetScript("OnEnter",function()
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(T("Выбрать цель и поставить череп","Target and mark with a skull"))
        GameTooltip:AddLine(U.Text(b.displayedNPC and b.displayedNPC.name or ""),1,1,1,true)
        GameTooltip:AddLine(T("Нажми, если NPC поблизости. Уже стоящая метка сохраняется. Доступно вне боя.",
            "Click when the NPC is nearby. Existing marks are kept. Available out of combat."),1,1,1,true);GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
end

function V:PositionTargetButton()
    local b=self.npcTargetButton
    if not b or not b.displayedNPC or U.Call(_G.InCombatLockdown) then return false end
    local left,top=U.Call(self.npcPanel.GetLeft,self.npcPanel),U.Call(self.npcPanel.GetTop,self.npcPanel)
    local parentScale=U.Call(UIParent.GetEffectiveScale,UIParent)
    local scale=U.Call(self.npcPanel.GetEffectiveScale,self.npcPanel)
    if not U.Number(left) or not U.Number(top) or not U.Number(scale) or not U.Number(parentScale) or scale<=0 or parentScale<=0 then return false end
    local ratio=scale/parentScale;local x,y=(left+276)*ratio,(top-3)*ratio
    if self.targetX~=x or self.targetY~=y or self.targetScale~=ratio then
        b:ClearAllPoints();b:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
        b:SetSize(28*ratio,20*ratio);b.icon:SetSize(16*ratio,16*ratio)
        self.targetX=x;self.targetY=y;self.targetScale=ratio
    end
    return true
end

function V:SyncTargetButton()
    if U.Call(_G.InCombatLockdown) then return end
    self:BuildTargetButton()
    local b=self.npcTargetButton;if not b then return end
    local npc=self:TargetNPC(self.card)
    Q.Automation.ConfigureTargetButton(b,npc,8)
    local visible=b.displayedNPC~=nil and self:PositionTargetButton()
    b:SetFrameLevel(self.npcPanel:GetFrameLevel()+5)
    local rule=visible and "[combat] hide; show" or "hide"
    if self.targetRule~=rule then
        local ok=type(_G.RegisterStateDriver)=="function" and pcall(_G.RegisterStateDriver,b,"visibility",rule)
        self.targetRule=ok and rule or nil
        if not ok then b:Hide() end
    end
end

function V:ClearCreature()
    if _G.GameTooltip and U.Call(GameTooltip.GetOwner,GameTooltip)==self.npcPanel then GameTooltip:Hide() end
    self.npcID=nil;self.npcQuest=nil;self.npcModelKey=nil;self.npcLoading=false;self.npcRetry=nil;self.npcTooltip=nil
    if self.npcModel then self.npcModel:SetAlpha(0);U.Call(self.npcModel.ClearModel,self.npcModel) end
    if self.npcPanel then self.npcPanel:Hide() end
    self:SyncTargetButton()
end

function V:CreatureLoaded()
    if not self.npcLoading or not self.npcPanel:IsVisible() or not self.npcModel then return end
    if not U.ID(U.Call(self.npcModel.GetModelFileID,self.npcModel)) then return end
    self.npcLoading=false;self.npcRetry=nil
    U.Call(self.npcModel.SetPosition,self.npcModel,0,0,0)
    U.Call(self.npcModel.SetPortraitZoom,self.npcModel,.65)
    U.Call(self.npcModel.SetCamDistanceScale,self.npcModel,1)
    U.Call(self.npcModel.SetFacing,self.npcModel,.25)
    U.Call(self.npcModel.RefreshCamera,self.npcModel)
    U.Call(self.npcModel.SetAnimation,self.npcModel,0)
    self.npcModel:SetAlpha(1);self.npcModelStatus:Hide()
end

function V:RequestCreature()
    if not self.npcLoading or not U.ID(self.npcID) then return end
    self.npcRequests=self.npcRequests+1
    self.npcRetry=U.Now()+math.min(4,.5*2^(self.npcRequests-1))
    if not pcall(self.npcModel.SetCreature,self.npcModel,self.npcID) then
        self.npcLoading=false;self.npcRetry=nil
        self.npcModelStatus:SetText(T("Модель недоступна","Model unavailable"));return
    end
    self:CreatureLoaded()
end

function V:UpdateCreature()
    if not self.npcLoading or not self.npcPanel:IsVisible() then return end
    self:CreatureLoaded()
    if self.npcLoading and U.Now()>=self.npcDeadline then
        self.npcLoading=false;self.npcRetry=nil
        self.npcModelStatus:SetText(T("Модель недоступна","Model unavailable"))
    elseif self.npcLoading and self.npcRequests<5 and self.npcRetry and U.Now()>=self.npcRetry then self:RequestCreature() end
end

function V:DrawCreature(card)
    local rows=card and card.creatures or {}
    if self.tab=="goals" or #rows==0 then
        if self.npcID then self:ClearCreature() else self.npcPanel:Hide() end
        return false
    end
    local index=1
    if self.npcQuest==card.id then for i,row in ipairs(rows) do if row.id==self.npcID then index=i end end end
    local row=rows[index]
    local modelKey=card.id..":"..row.id
    local changed=self.npcModelKey~=modelKey
    self.npcPanel:Show();self.npcPrevious:SetShown(#rows>1);self.npcNext:SetShown(#rows>1)
    self.npcHeading:SetText(T("КОГО ИСКАТЬ","WHO TO FIND") .. (#rows>1 and ("  "..index.."/"..#rows) or ""))
    self.npcName:SetText(U.Text(row.name))
    local d=row.details or {loot={}}
    local level=d.minLevel and (d.minLevel==d.maxLevel and tostring(d.minLevel) or d.minLevel.."–"..d.maxLevel)
    self.npcInfo:SetText(T("Уровень: ","Level: ") .. (level or T("нет данных","unknown")))
    local loot={}
    for _,item in ipairs(d.loot) do
        loot[#loot+1]=U.Text(item.name) .. (item.required and (" "..item.count.."/"..item.required) or "")
    end
    local description=#loot>0 and (T("Добыча: ","Loot: ")..table.concat(loot,", ")) or row.role
    self.npcLoot:SetText(description or "")
    self.npcTooltip=self.npcInfo:GetText() .. "\n" .. (description or "")
    if changed then
        if self.npcModel then self.npcModel:SetAlpha(0);U.Call(self.npcModel.ClearModel,self.npcModel) end
        self.npcID=row.id;self.npcQuest=card.id;self.npcModelKey=modelKey
        self.npcRequests=0;self.npcLoading=false;self.npcRetry=nil
        self.npcModelStatus:SetText(T("Загрузка модели…","Loading model…"));self.npcModelStatus:Show()
        if self.npcModel and type(self.npcModel.SetCreature)=="function" and type(self.npcModel.ClearModel)=="function" then
            self.npcLoading=true;self.npcDeadline=U.Now()+12;self:RequestCreature()
        else self.npcModelStatus:SetText(T("Модель недоступна","Model unavailable")) end
    end
    return true
end

function V:CycleCreature(delta)
    local card=self:CurrentCard();local rows=card and card.creatures or {}
    if #rows<2 then self:Refresh();return end
    local index=1;for i,row in ipairs(rows) do if row.id==self.npcID then index=i end end
    local row=rows[((index-1+delta)%#rows)+1]
    self.npcID=row.id;self.npcQuest=card.id
    self:Refresh()
end

function V:CurrentCard()
    if not self.id or not Q.state then return end
    return Q.Hints.Card(self.id,Q.knowledge,self:Snapshot(),Q.state.char.preferences)
end

function V:Open(id)
    if not U.ID(id) or not Q.state then return false end
    self.linkSession=(self.linkSession or 0)+1
    self:Build();self.id=id;self.tab="hint";self.message=nil;self.frame:Show();self:Refresh();return true
end

function V:Cycle(delta)
    local at=1
    for i,id in ipairs(self.ids or {}) do if id==self.id then at=i end end
    local count=#(self.ids or {})
    if count>1 then self.linkSession=(self.linkSession or 0)+1;self.id=self.ids[((at-1+delta)%count)+1];self.message=nil;self:Refresh() end
end

function V:DrawVisual(card)
    for _,t in ipairs(self.tiles) do t:Hide() end
    self.pin:Hide();self.mapCanvas:Hide();self.locationCaption:Hide();self.mapNote:Hide()
    local layout=Q.Hints.MapTiles(card.location,386,244)
    local creature=self:DrawCreature(card)
    for _,n in ipairs(self.nodes) do n:Hide();n.arrow:Hide() end
    self.diagramCaption:Hide()
    if layout then
        self.visualHeading:SetText(T("ГДЕ ИСКАТЬ","WHERE TO LOOK"));self.mapCanvas:Show()
        self.mapCanvas:SetSize(layout.width,layout.height)
        for i,tile in ipairs(layout.tiles) do
            local t=self.tiles[i] or self.mapCanvas:CreateTexture(nil,"ARTWORK");self.tiles[i]=t
            t:ClearAllPoints();t:SetPoint("TOPLEFT",tile.x,-tile.y);t:SetSize(tile.w,tile.h)
            t:SetTexture(tile.file);t:SetTexCoord(0,tile.u,0,tile.v);t:Show()
        end
        self.pin:ClearAllPoints();self.pin:SetPoint("CENTER",self.mapCanvas,"TOPLEFT",card.location.x*layout.width,-card.location.y*layout.height);self.pin:Show()
        self.locationCaption:SetText(self:LinkText(Q.Map:Name(card.location.mapID) .. string.format(" / %.1f, %.1f",card.location.x*100,card.location.y*100),{card.location}))
        self.locationCaption:SetShown(not creature)
        self.mapNote:SetText(self:LinkText(card.where));self.mapNote:SetShown(not creature)
        self.npcPanel:ClearAllPoints();self.npcPanel:SetPoint("TOPLEFT",self.visual,"TOPLEFT",12,-284)
    else
        self.visualHeading:SetText(creature and T("ОРИЕНТИРЫ / СХЕМА БЕЗ МАСШТАБА","LANDMARKS / NOT TO SCALE") or T("ОРИЕНТИРЫ","LANDMARKS"))
        self.npcPanel:ClearAllPoints();self.npcPanel:SetPoint("TOPLEFT",self.visual,"TOPLEFT",12,-39)
        for i,data in ipairs(card.nodes or {}) do
            local n=self.nodes[i];if not n then break end
            local top=(creature and 168 or 40)+(i-1)*(creature and 76 or 111)
            n:ClearAllPoints();n:SetPoint("TOPLEFT",self.visual,"TOPLEFT",12,-top);n:SetHeight(creature and 64 or 96)
            n.number:ClearAllPoints();n.number:SetPoint("TOPLEFT",10,creature and -6 or -12)
            n.icon:ClearAllPoints();n.icon:SetPoint("TOPLEFT",45,creature and -8 or -16)
            n.title:ClearAllPoints();n.title:SetPoint("TOPLEFT",105,creature and -3 or -12)
            n.body:ClearAllPoints();n.body:SetPoint("TOPLEFT",105,creature and -28 or -40);n.body:SetHeight(creature and 34 or 45)
            n.arrow:ClearAllPoints();n.arrow:SetPoint("TOPLEFT",self.visual,"TOPLEFT",191,-top-(creature and 62 or 96))
            n:Show();n.number:SetText(tostring(i));n.icon:SetTexture(data.icon)
            n.title:SetText(self:LinkText(T(data.title.ru,data.title.en)));n.body:SetText(self:LinkText(T(data.body.ru,data.body.en)))
            n.arrow:SetShown(i<math.min(3,#card.nodes))
            if card.itemID and i==#card.nodes then
                local icon=U.Call(_G.C_Item and C_Item.GetItemIconByID,card.itemID)
                if icon then n.icon:SetTexture(icon) end
            end
        end
        self.diagramCaption:SetText(T("Последовательность ориентиров / не масштаб","Landmark sequence / not to scale"));self.diagramCaption:SetShown(not creature)
    end
end

function V:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    local s=self:Snapshot()
    local card=Q.Hints.Card(self.id,Q.knowledge,s,Q.state.char.preferences);self.card=card
    self.coordinateLinks={}
    self.ids={};local seen={}
    for id in pairs(s and s.quests or {}) do self.ids[#self.ids+1]=id;seen[id]=true end
    if not seen[self.id] then self.ids[#self.ids+1]=self.id end
    table.sort(self.ids)
    local at=1;for i,id in ipairs(self.ids) do if id==self.id then at=i end end
    self.page:SetText(at .. " / " .. #self.ids)
    self.previous:SetShown(#self.ids>1);self.next:SetShown(#self.ids>1)
    self.body:SetShown(card~=nil and self.tab~="goals");self.goals:SetShown(card~=nil and self.tab=="goals")
    self.title:SetText(card and U.Text(card.title) or T("Нет данных о задании","Quest data unavailable"))
    self.stage:SetText(card and ("QuestPilot / " .. card.stage) or "QuestPilot")
    self.hintTab:SetText((self.tab~="goals" and "> " or "") .. T("Подсказка","Hint"))
    self.goalsTab:SetText((self.tab=="goals" and "> " or "") .. T("Цели задания","Quest objectives"))
    local combat=U.Call(_G.InCombatLockdown)
    if card and U.Location(card.location) and not combat then self.mapButton:Enable() else self.mapButton:Disable() end
    if card and card.inJournal and not card.failed and not combat then self.follow:Enable() else self.follow:Disable() end
    self.feedback:SetText(self.message or combat and T("Карта и смена маршрута будут доступны после боя.","Map and route changes are available after combat.")
        or card and card.curated and T("Подсказка меняется вместе с этапом задания.","The hint follows the current quest stage.")
        or T("Для этого задания показаны доступные данные журнала и базы.","Showing available journal and database information for this quest."))
    if not card then self:ClearCreature();return end
    self.summary:SetText(self:LinkText(card.summary));self.answer:SetText(self:LinkText(card.answer))
    self.where:SetText(self:LinkText(card.where and card.where~="" and (T("Где: ","Where: ") .. card.where) or ""))
    self.tip:SetText(self:LinkText(card.tip))
    local detailLines={}
    for _,section in ipairs(card.sections or {}) do
        detailLines[#detailLines+1]="|cFFFFD260"..U.Text(section.title).."|r\n"..self:LinkText(section.text,section.coordinatePoints)
    end
    self.expanded:SetText(table.concat(detailLines,"\n\n"))
    local function fit(label,minimum)
        label:SetHeight(0);local height=math.max(minimum or 0,label:GetStringHeight()+4);label:SetHeight(height);return height
    end
    local top=29+fit(self.summary,18)+12
    self.actionPanel:ClearAllPoints();self.actionPanel:SetPoint("TOPLEFT",self.readBody,"TOPLEFT",0,-top)
    local actionHeight=fit(self.answer,24)+56;self.actionPanel:SetHeight(actionHeight);top=top+actionHeight+12
    for _,label in ipairs({self.where,self.tip,self.expanded}) do
        label:ClearAllPoints();label:SetPoint("TOPLEFT",self.readBody,"TOPLEFT",0,-top)
        top=top+fit(label)+12
    end
    self.readBody:SetHeight(math.max(407,top))
    local readKey=card.id..":"..card.action
    if self.readKey~=readKey then self.readScroll:SetVerticalScroll(0);self.readKey=readKey end
    local lines={"|cFFFFD260" .. self:LinkText(card.answer) .. "|r",""}
    for _,row in ipairs(card.rows) do lines[#lines+1]=(row.finished and "|cFF80DD90✓ " or "• ") .. row.text .. (row.finished and "|r" or "") end
    if #card.rows==0 then lines[#lines+1]=card.inJournal and T("Открой описание задания в журнале.","Read the quest description in your journal.")
        or card.action=="completed" and T("Задание уже сдано.","Quest already turned in.") or T("Задания пока нет в журнале.","The quest is not in your journal yet.") end
    self.goalsText:SetText(table.concat(lines,"\n"));self.goalsBody:SetHeight(math.max(407,self.goalsText:GetStringHeight()+16))
    self:DrawVisual(card)
    self:SyncTargetButton()
end

function V:Map()
    local card=self:CurrentCard()
    if U.Call(_G.InCombatLockdown) or not card or not U.Location(card.location) then return false end
    Q.Map:Open(card.task);self.frame:Hide();return true
end

function V:Follow()
    local card=self:CurrentCard()
    if U.Call(_G.InCombatLockdown) or not card or not card.inJournal or card.failed then return false end
    if Q.Journeys.FollowJournalQuest(card.id) then self.frame:Hide();return true end
    self.message=T("Не удалось включить маршрут. Проверь задание в журнале.","Could not start guidance. Check the quest in your journal.")
    self:Refresh();return false
end
