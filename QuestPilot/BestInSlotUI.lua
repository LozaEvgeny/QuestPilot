-- Browsing is read-only. Only the explicit acquisition button starts a route;
-- dressing-room calls never equip or buy an item.
local _,Q=...
local U,B=Q.Util,{setIndex=1,selected=15,rows={}}
Q.BiSUI=B
local left={1,2,3,4,5,6,13}
local right={7,8,9,10,11,12,14}
local visibleSlots={head=true,shoulder=true,back=true,chest=true,wrist=true,hands=true,waist=true,legs=true,feet=true,weapon=true}
local function label(parent,font,x,y,w,h)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetJustifyV("TOP");return f
end
local function button(parent,title,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,26);b:SetText(title);b:SetScript("OnClick",fn);Q.JournalTheme.Button(b);return b
end
local function price(p)
    if not p then return Q.Locale.Translate("Нет цены в скане") end
    return math.floor(p.copper/10000)..Q.Locale.Translate(" з. ")..math.floor(p.copper/100)%100 ..Q.Locale.Translate(" с. (")..tostring(p.date)..")"
end
local function itemInfo(id)
    local fn=_G.GetItemInfo or _G.C_Item and C_Item.GetItemInfo
    return U.Call(fn,id)
end
function B:Open() Q.MenuUI:Open("bis") end
function B:OpenReward(id)
    self.setIndex=3
    for i,e in ipairs(Q.Locale.Catalog("BiSData").sets[3].entries) do if e.id==id then self.selected=i;break end end
    self:Open()
end
function B:Acquisition()
    local entry=Q.Locale.Catalog("BiSData").sets[self.setIndex].entries[self.selected]
    if not Q.snapshot or not Q.Locale.Catalog("BiSRewardData")[entry.id] then return end
    if self.rewardSnapshot~=Q.snapshot or self.rewardGeneration~=Q.generation or self.rewardID~=entry.id then
        self.rewardSnapshot=Q.snapshot;self.rewardGeneration=Q.generation;self.rewardID=entry.id
        self.rewardRoute=Q.BiSRewards.Route(entry.id,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    end
    return self.rewardRoute
end
function B:Task()
    if not self.frame or not self.frame:IsVisible() or Q.UI.tab~="bis" or Q.UI.advanced
        or Q.UI.settings and Q.UI.settings:IsShown() or Q.UI.exportFrame and Q.UI.exportFrame:IsShown() then return end
    local route=self:Acquisition();return route and route.task
end
function B:TargetNPC()
    if U.Call(_G.UnitIsDeadOrGhost,"player") then return end
    local task=self:Task();local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if npc then npc.questID=task.id;npc.action=task.action end
    return npc
end
function B:SyncTargetButton()
    if U.Call(_G.InCombatLockdown) then return end
    if not self.npcTargetButton then
        local b=Q.Automation.CreateTargetButton(UIParent,"QuestPilotBiSTargetSquare",function() return self:TargetNPC() end)
        self.npcTargetButton=b;b:Hide();b:SetFrameStrata("FULLSCREEN_DIALOG")
        b.icon=b:CreateTexture(nil,"OVERLAY");b.icon:SetPoint("CENTER");b.icon:SetTexture("Interface\\Icons\\Ability_MeleeDamage")
        b:SetScript("OnEnter",function()
            if _G.GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(U.Text(b.displayedNPC and b.displayedNPC.name or "NPC"));GameTooltip:AddLine(Q.L.npcFindHint,1,1,1,true);GameTooltip:Show() end
        end)
        b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    end
    local b=self.npcTargetButton;Q.Automation.ConfigureTargetButton(b,self:TargetNPC(),6)
    local l,t=U.Call(self.frame.GetLeft,self.frame),U.Call(self.frame.GetTop,self.frame)
    local scale,base=U.Call(self.frame.GetEffectiveScale,self.frame),U.Call(UIParent.GetEffectiveScale,UIParent)
    local visible=b.displayedNPC~=nil and U.Number(l) and U.Number(t) and U.Number(scale) and scale>0 and U.Number(base) and base>0
    if visible then
        local ratio=scale/base;local x,y=(l+770)*ratio,(t-8)*ratio
        if self.targetX~=x or self.targetY~=y or self.targetScale~=ratio then
            b:ClearAllPoints();b:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y);b:SetSize(32*ratio,28*ratio);b.icon:SetSize(18*ratio,18*ratio)
            self.targetX=x;self.targetY=y;self.targetScale=ratio
        end
        b:SetFrameLevel(self.frame:GetFrameLevel()+5)
    end
    local rule=visible and "[combat] hide; show" or "hide"
    if self.targetRule~=rule then
        local ok=type(_G.RegisterStateDriver)=="function" and pcall(_G.RegisterStateDriver,b,"visibility",rule)
        self.targetRule=ok and rule or nil;if not ok then b:Hide() end
    end
end
function B:Build(parent)
    if self.frame then return end
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",12,-112);f:SetSize(854,491)
    f:SetFrameLevel(parent:GetFrameLevel()+5);f:EnableMouse(true);Q.JournalTheme.Panel(f);self.frame=f
    label(f,"GameFontNormalLarge",12,-6,820,25):SetText(Q.Locale.Translate("Best in Slot — энх, двуручка, Barrow Deeps"))
    self.preview=Q.CreaturePreview:NewHandbook(self,f,"QuestPilotBiSCreaturePreview")
    self.tabs={}
    for i,spec in ipairs(Q.Locale.Catalog("BiSData").sets) do
        local index=i
        self.tabs[i]=button(f,spec.name,12+(i-1)*176,-38,169,function()
            self.setIndex=index;self.current=false;self:Refresh();self:Preview(true)
        end)
    end
    self.summary=label(f,nil,12,-73,522,35)
    local function row(index,x,y,w)
        local b=CreateFrame("Button",nil,f);b:SetPoint("TOPLEFT",x,y);b:SetSize(w,38)
        b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",4,-5);b.icon:SetSize(28,28)
        b.slot=label(b,"GameFontDisableSmall",37,-3,w-41,12)
        b.title=label(b,nil,37,-15,w-41,22)
        b:SetScript("OnClick",function() self.selected=index;self:Refresh();self.scroll:SetVerticalScroll(0) end)
        b:SetScript("OnEnter",function()
            local spec=Q.Locale.Catalog("BiSData").sets[self.setIndex];local entry=spec.entries[index]
            if _G.GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetHyperlink("item:"..entry.id);GameTooltip:Show() end
        end)
        b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
        self.rows[index]=b
    end
    for i,index in ipairs(left) do row(index,12,-120-(i-1)*40,161) end
    for i,index in ipairs(right) do row(index,372,-120-(i-1)*40,161) end
    row(15,12,-408,258);row(16,278,-408,255)
    self.modelStatus=label(f,nil,181,-365,180,37)
    local ok,model=pcall(CreateFrame,"DressUpModel",nil,f)
    if ok and model and model.SetUnit and model.TryOn and model.Undress then
        self.model=model;model:SetPoint("TOPLEFT",176,-116);model:SetSize(191,245)
        model:EnableMouse(true);model:EnableMouseWheel(true)
        model:SetScript("OnModelLoaded",function() if self.waitingBase then self.baseReady=true end end)
        model:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" then self.dragX=U.Call(_G.GetCursorPosition) end end)
        model:SetScript("OnMouseUp",function() self.dragX=nil end)
        model:SetScript("OnMouseWheel",function(_,delta)
            if self.baseReady then
                self.zoom=math.max(-.7,math.min(1.3,(self.zoom or 0)+delta*.12))
                U.Call(model.SetPosition,model,self.zoom,0,0)
            end
        end)
    end
    self.currentButton=button(f,Q.Locale.Translate("Надето сейчас"),181,-111,180,function() self.current=not self.current;self:Preview(true) end)
    self.currentButton:SetPoint("TOPLEFT",181,-339)
    self.stats=label(f,nil,12,-454,522,32)
    self.scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT",553,-72);self.scroll:SetSize(271,326)
    self.detailBody=CreateFrame("Frame",nil,self.scroll);self.detailBody:SetSize(262,368);self.scroll:SetScrollChild(self.detailBody)
    self.details=label(self.detailBody,"GameFontHighlight",0,0,262,0)
    self.detailTitle=label(f,"GameFontNormal",553,-40,273,27)
    self.acquire=button(f,Q.Locale.Translate("Получить вещь"),551,-410,177,function()
        local entry=Q.Locale.Catalog("BiSData").sets[self.setIndex].entries[self.selected]
        if Q.Locale.Catalog("BiSRewardData")[entry.id] then
            if Q.BiSRewards.Start(entry.id) then Q.PathBridge:SetEnabled(true);local task=Q:CurrentTask();if U.Location(task and task.location) then Q.PathBridge:Navigate(task,true) end end
            self.rewardSnapshot=nil;self:Refresh()
        else Q.UI:Export(Q.Locale.Catalog("BiSData").items[entry.id].name,Q.Locale.Translate("Имя вещи для поиска")) end
    end)
    self.rewardMap=button(f,Q.Locale.Translate("Карта"),737,-410,94,function() local task=self:Task();if task then Q.Map:Open(task) end end)
    button(f,Q.Locale.Translate("Ссылка на вещь"),551,-452,137,function()
        local entry=Q.Locale.Catalog("BiSData").sets[self.setIndex].entries[self.selected]
        Q.UI:Export(Q.Locale.Catalog("BiSData").items[entry.id].url,Q.Locale.Translate("Предмет / Wowhead"))
    end)
    button(f,Q.Locale.Translate("Весь комплект"),697,-452,134,function() self:Export() end)
    f:SetScript("OnHide",function() self:CancelPreview();self.preview:Close();self:SyncTargetButton();if _G.GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnUpdate",function(_,elapsed) self:Tick(elapsed) end)
    f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    f:SetScript("OnEvent",function(_,_,id)
        if self.pending and self.pending[id] then self.nextRetry=0 end
    end)
    f:Hide()
end
function B:CancelPreview()
    self.previewKey=nil;self.pending=nil;self.waitingBase=nil;self.baseReady=nil;self.dragX=nil;self.age=nil
end
function B:Preview(force)
    if not self.frame or not self.frame:IsVisible() then return end
    local key=tostring(self.setIndex)..":"..tostring(self.current==true)
    if not force and self.previewKey==key then return end
    self:CancelPreview();self.previewKey=key
    self.currentButton:SetText(self.current and Q.Locale.Translate("Примерить комплект") or Q.Locale.Translate("Надето сейчас"))
    if not self.model then self.modelStatus:SetText(Q.Locale.Translate("3D-примерка недоступна в этом клиенте. Предметы и источники — по бокам."));return end
    self.waitingBase=true;self.baseReady=false;self.age=0;self.nextRetry=0;self.facing=0;self.zoom=0
    self.modelStatus:SetText(Q.Locale.Translate("Загружаю модель и экипировку…"))
    local ok=pcall(self.model.SetUnit,self.model,"player")
    if not ok then self.waitingBase=nil;self.modelStatus:SetText(Q.Locale.Translate("Клиент не загрузил модель. Переключи комплект для повтора."));return end
    U.Call(self.model.SetFacing,self.model,0);U.Call(self.model.SetPosition,self.model,0,0,0)
    self.pending={}
    if not self.current then
        for _,e in ipairs(Q.Locale.Catalog("BiSData").sets[self.setIndex].entries) do
            if visibleSlots[e.key] then
                self.pending[e.id]=true
                if _G.C_Item and C_Item.RequestLoadItemDataByID then U.Call(C_Item.RequestLoadItemDataByID,e.id) end
                itemInfo(e.id)
            end
        end
    end
end
function B:Tick(elapsed)
    if self.frame and self.frame:IsVisible() then
        self.actorElapsed=(self.actorElapsed or 0)+elapsed
        if self.actorElapsed>=.2 then self.actorElapsed=0;self.preview:Refresh();self:SyncTargetButton() end
    end
    if not self.model or not self.frame:IsVisible() then return end
    if self.dragX then
        local x=U.Call(_G.GetCursorPosition)
        if x then self.facing=(self.facing or 0)+(x-self.dragX)*.012;self.dragX=x;U.Call(self.model.SetFacing,self.model,self.facing) end
    end
    if not self.age then return end
    self.age=self.age+elapsed
    if self.waitingBase then
        if not self.baseReady then
            -- OnModelLoaded is primary; a cached player model can omit the event.
            local file=U.Call(self.model.GetModelFileID,self.model)
            if self.age>=.5 and type(file)=="number" and file>0 then self.baseReady=true end
        end
        if self.baseReady then
            self.waitingBase=nil
            if not self.current then U.Call(self.model.Undress,self.model) end
        elseif self.age<10 then return
        else self.waitingBase=nil;self.age=nil;self.modelStatus:SetText(Q.Locale.Translate("Модель пока не загрузилась. Переключи комплект для повтора."));return end
    end
    self.nextRetry=(self.nextRetry or 0)-elapsed
    if self.nextRetry>0 then return end
    self.nextRetry=.4
    local missing=0
    for id in pairs(self.pending or {}) do
        if itemInfo(id) then
            local ok=pcall(self.model.TryOn,self.model,"item:"..id)
            if ok then self.pending[id]=nil else missing=missing+1 end
        else missing=missing+1 end
    end
    if missing==0 then
        self.age=nil;self.modelStatus:SetText(self.current and Q.Locale.Translate("Сейчас надето на тебе.\nМышь — поворот, колесо — масштаб.") or Q.Locale.Translate("Примерка выбранного набора.\nМышь — поворот, колесо — масштаб."))
    elseif self.age>15 then
        self.age=nil;self.modelStatus:SetText(Q.Locale.Translate("Не загружено моделей вещей: ")..missing..Q.Locale.Translate(". Переключи комплект для повтора."))
    end
end
function B:Refresh()
    -- Do not allocate a model or request item data while other sections are active.
    local visible=Q.UI.tab=="bis" and not Q.UI.advanced
    if not visible then if self.frame then self.frame:Hide();self:CancelPreview() end;return end
    self:Build(Q.UI.frame);self.frame:Show()
    local spec=Q.Locale.Catalog("BiSData").sets[self.setIndex]
    for i,b in ipairs(self.tabs) do b:SetText((i==self.setIndex and "> " or "")..Q.Locale.Catalog("BiSData").sets[i].name) end
    self.summary:SetText(Q.Locale.Translate("60-й уровень · ")..spec.effort)
    for i,b in ipairs(self.rows) do
        local e=spec.entries[i];local x=Q.Locale.Catalog("BiSData").items[e.id]
        b.icon:SetTexture(x.icon);b.slot:SetText(e.label)
        b.title:SetText((x.quality==4 and "|cffa986e8" or x.quality==2 and "|cff77d879" or "|cff79afff")..U.Text(x.name).."|r")
        b.bg:SetColorTexture(i==self.selected and .24 or .06,i==self.selected and .21 or .10,.11,1)
    end
    local e=spec.entries[self.selected];local x=Q.Locale.Catalog("BiSData").items[e.id]
    local reward=self:Acquisition()
    self.acquire:SetText(reward and (reward.done and Q.Locale.Translate("Уже получено / сдано") or Q.Locale.Translate("Получить вещь")) or Q.Locale.Translate("Имя для поиска"))
    if not reward or reward.task then self.acquire:Enable() else self.acquire:Disable() end
    self.rewardMap:SetShown(reward~=nil)
    if U.Location(reward and reward.task and reward.task.location) then self.rewardMap:Enable() else self.rewardMap:Disable() end
    self.detailTitle:SetText(e.label)
    local lines={"|cffffd36f"..U.Text(x.name).."|r",e.reason,"",x.statsText,"",x.statusText}
    if x.weapon then lines[#lines+1]=string.format(Q.Locale.Translate("Оружие: %.2f DPS · %.1f сек."),x.weapon.dps,x.weapon.speed) end
    for _,source in ipairs(x.sources) do lines[#lines+1]=source.label end
    if x.price then lines[#lines+1]=Q.Locale.Translate("\nЦена в скане: ")..price(x.price) end
    for _,note in ipairs(x.notes) do lines[#lines+1]="\n"..note end
    if reward then
        lines[#lines+1]=""
        for _,line in ipairs(Q.BiSRewards.Describe(e.id,reward,Q.knowledge,Q.snapshot)) do lines[#lines+1]=line end
    end
    lines[#lines+1]=Q.Locale.Translate("\nКвестовые вещи простого комплекта:")
    for _,entry in ipairs(Q.Locale.Catalog("BiSData").sets[3].entries) do
        local data=Q.Locale.Catalog("BiSRewardData")[entry.id]
        if data then
            local status=Q.BiSRewards.Owned(entry.id,Q.snapshot) and Q.Locale.Translate("есть") or Q.snapshot.completed[data.quest] and Q.Locale.Translate("квест сдан") or Q.Locale.Translate("получить")
            lines[#lines+1]="• "..Q.Locale.Catalog("BiSData").items[entry.id].name.." — "..status
        end
    end
    lines[#lines+1]=Q.Locale.Translate("\nКомплект: ")..spec.summary
    for _,bonus in ipairs(spec.bonuses) do lines[#lines+1]=bonus end
    lines[#lines+1]=Q.Locale.Translate("\nПорядок сбора:")
    for i,step in ipairs(spec.plan) do lines[#lines+1]=i..". "..step end
    lines[#lines+1]="\n"..spec.priceSummary
    lines[#lines+1]="\n"..Q.Locale.Catalog("BiSHotfix").text
    self.details:SetText(table.concat(lines,"\n"));self.detailBody:SetHeight(math.max(368,self.details:GetStringHeight()+16))
    local s=spec.stats
    self.stats:SetText(string.format(Q.Locale.Translate("Вещи: меткость %.1f%% · сила %d · ловкость %d · интеллект %d\nБез базовых статов, чар и бафов. Все 16 боевых слотов заполнены."),spec.hit,s["0"] or 0,s["1"] or 0,s["3"] or 0))
    self:Preview(false)
    self.preview:Refresh();self:SyncTargetButton()
end
function B:Export()
    local spec=Q.Locale.Catalog("BiSData").sets[self.setIndex];local lines={spec.name,Q.Locale.Catalog("BiSData").scope,spec.summary,""}
    for _,e in ipairs(spec.entries) do
        local x=Q.Locale.Catalog("BiSData").items[e.id]
        lines[#lines+1]=e.label..": "..x.name;lines[#lines+1]=x.url
        for _,source in ipairs(x.sources) do lines[#lines+1]=source.label.." — "..source.url end
        if x.price then lines[#lines+1]=price(x.price) end
        lines[#lines+1]=""
    end
    lines[#lines+1]=spec.priceSummary
    Q.UI:Export(table.concat(lines,"\n"),Q.Locale.Translate("Best in Slot — комплект"))
end
