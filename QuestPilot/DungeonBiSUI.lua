local _,Q=...
local U,L=Q.Util,Q.DungeonBiS
local B={filter="all",neededOnly=false,buttons={}}
Q.DungeonBiSUI=B
local function label(parent,x,y,w,h,font)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetJustifyV("TOP");return f
end
local function button(parent,title,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,26);b:SetText(title);b:SetScript("OnClick",fn);Q.JournalTheme.Button(b);return b
end
local function scroll(parent,x,y,w,h)
    local f=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate");f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    local body=CreateFrame("Frame",nil,f);body:SetSize(w,h);f:SetScrollChild(body);return f,body
end
function B:Open(key)
    key=key or L.Current(Q.snapshot) or Q.DungeonUI.key or "brd"
    if not Q.DungeonCatalog[key] then return end
    Q.MenuUI.nearby=false;Q.MenuUI:Open("dungeons",key)
    Q.DungeonAtlasUI:Select("bis")
end
function B:Task()
    if not self.frame or not self.frame:IsVisible() or Q.UI.tab~="dungeons" or Q.UI.advanced
        or Q.DungeonUI.catalog or Q.DungeonAtlasUI.section~="bis" or self.key~=Q.DungeonUI.key
        or Q.HintUI.frame and Q.HintUI.frame:IsShown()
        or Q.UI.settings and Q.UI.settings:IsShown() or Q.UI.exportFrame and Q.UI.exportFrame:IsShown() then return end
    return L.Task(self.row,Q.knowledge,Q.snapshot,Q.state.char.preferences)
end
function B:TargetNPC()
    if U.Call(_G.UnitIsDeadOrGhost,"player") then return end
    local task=self:Task();local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if npc then npc.questID=task.id;npc.action=task.action end
    return npc
end
function B:SyncTargetButton()
    if U.Call(_G.InCombatLockdown) then return end
    if not self.targetButton then
        local b=Q.Automation.CreateTargetButton(UIParent,"QuestPilotDungeonBiSTarget",function() return self:TargetNPC() end)
        self.targetButton=b;b:Hide();b:SetFrameStrata("FULLSCREEN_DIALOG")
        b.icon=b:CreateTexture(nil,"OVERLAY");b.icon:SetPoint("CENTER");b.icon:SetTexture("Interface\\Icons\\Ability_MeleeDamage")
        b:SetScript("OnEnter",function()
            if _G.GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(U.Text(b.displayedNPC and b.displayedNPC.name or "NPC"));GameTooltip:AddLine(Q.L.npcFindHint,1,1,1,true);GameTooltip:Show() end
        end)
        b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    end
    local b=self.targetButton;Q.Automation.ConfigureTargetButton(b,self:TargetNPC(),8)
    local l,t=U.Call(self.frame.GetLeft,self.frame),U.Call(self.frame.GetTop,self.frame)
    local scale,base=U.Call(self.frame.GetEffectiveScale,self.frame),U.Call(UIParent.GetEffectiveScale,UIParent)
    local visible=b.displayedNPC~=nil and U.Number(l) and U.Number(t) and U.Number(scale) and scale>0 and U.Number(base) and base>0
    if visible then
        local ratio=scale/base;local x,y=(l+736)*ratio,(t-8)*ratio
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
function B:Build()
    if self.frame then return end
    local f=CreateFrame("Frame",nil,Q.DungeonUI.frame);f:SetPoint("TOPLEFT",12,-143);f:SetSize(822,384)
    f:SetFrameLevel(Q.DungeonUI.frame:GetFrameLevel()+4);f:EnableMouse(true);Q.JournalTheme.Panel(f);self.frame=f
    self.preview=Q.CreaturePreview:NewHandbook(self,f,"QuestPilotDungeonBiSCreaturePreview")
    self.filterButton=button(f,"",8,-8,212,function()
        local keys={"all","ideal","alternative","easy"};local i=1
        for n,key in ipairs(keys) do if key==self.filter then i=n;break end end
        self.filter=keys[i%#keys+1];self.selected=nil;self:Refresh(true)
    end)
    self.neededButton=button(f,"",228,-8,182,function() self.neededOnly=not self.neededOnly;self.selected=nil;self:Refresh(true) end)
    self.count=label(f,8,-43,324,30)
    self.list,self.listBody=scroll(f,8,-77,300,293)
    self.title=label(f,345,-45,455,40,"GameFontNormalLarge")
    self.details,self.detailBody=scroll(f,345,-94,444,230)
    self.text=label(self.detailBody,0,0,435,0)
    self.acquire=button(f,"",345,-340,219,function() self:Acquire() end)
    self.setButton=button(f,Q.Locale.Translate("В комплекте"),572,-340,226,function()
        local row=self.row;if not row then return end
        Q.BiSUI.setIndex=row.sets[1].index
        for i,e in ipairs(Q.Locale.Catalog("BiSData").sets[Q.BiSUI.setIndex].entries) do if e.id==row.id then Q.BiSUI.selected=i;break end end
        Q.BiSUI:Open()
    end)
    self.empty=label(f,18,-125,295,150)
    f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    f:SetScript("OnEvent",function(_,_,id) if self.row and id==self.row.id then self.dirty=true end end)
    f:SetScript("OnUpdate",function(_,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed
        if self.elapsed>.3 then self.elapsed=0
            if self.dirty then self.dirty=nil;self:Detail() end
            self.preview:Refresh();self:SyncTargetButton()
        end
    end)
    f:SetScript("OnHide",function() self.preview:Close();self:SyncTargetButton() end)
    f:Hide()
end
function B:Detail()
    local row=self.row
    self.title:SetText(row and row.item.name or "")
    self.acquire:SetShown(row~=nil);self.setButton:SetShown(row~=nil)
    if not row then self.text:SetText("");self.preview:Refresh();self:SyncTargetButton();return end
    local src=row.source;local names={}
    for _,set in ipairs(row.sets) do names[#names+1]=set.name end
    local lines={"|cffffd36f"..row.slot.." · "..row.status.."|r",table.concat(names," / "),"",
        src.kind=="quest" and Q.Locale.Translate("|cffffd36fКвестовая награда — не добыча босса|r") or src.kind=="trash" and Q.Locale.Translate("|cffffd36fДобыча обычных противников (BoE)|r") or Q.Locale.Translate("|cffffd36fДобыча босса|r"),src.where,""}
    if src.kind=="quest" then
        lines[#lines+1]=L.QuestState(row,Q.snapshot,Q.knowledge);lines[#lines+1]=""
        if not Q.Locale.Catalog("BiSRewardData")[row.id] then
            local chain=Q.Journeys.Sequence(src.quest,Q.knowledge,Q.snapshot,Q.state.char.preferences,false,true)
            lines[#lines+1]=Q.Locale.Translate("Цепочка:")
            for i,step in ipairs(chain) do
                local log=Q.snapshot.quests[step.id]
                lines[#lines+1]=i..". "..Q.knowledge:Name(step.id,Q.snapshot).." — "..(log and Q.Locale.Translate("В журнале") or Q.snapshot.completed[step.id] and Q.Locale.Translate("Сдано") or Q.Locale.Translate("Не взято"))
            end
            local fact=Q.knowledge:Get(src.quest)
            if fact and fact.minLevel then lines[#lines+1]=Q.Locale.Translate("Финальное задание: с уровня ")..fact.minLevel end
            lines[#lines+1]=""
        end
    end
    lines[#lines+1]=row.item.statsText;lines[#lines+1]="";lines[#lines+1]=row.reason
    lines[#lines+1]=Q.Locale.Translate("\nНаличие: экипировка и сумки этого персонажа, плюс банк по данным клиента. Если банк ещё не открывался, его данные могут быть неполными. «Не найдено» не означает подтверждённое отсутствие в банке.")
    self.text:SetText(table.concat(lines,"\n"));self.detailBody:SetHeight(math.max(230,self.text:GetStringHeight()+12))
    self.acquire:SetText(src.kind=="quest" and (Q.Locale.Catalog("BiSRewardData")[row.id] and Q.Locale.Translate("Квестовая цепочка") or Q.Locale.Translate("Подсказка квеста")) or Q.Locale.Translate("Источник / Wowhead"))
    self.preview:Refresh();self:SyncTargetButton()
end
function B:Acquire()
    local row=self.row;if not row then return end
    if row.source.kind=="quest" then
        if Q.Locale.Catalog("BiSRewardData")[row.id] then Q.BiSUI:OpenReward(row.id)
        else Q.HintUI:Open(row.source.quest) end
    else
        local source=row.item.sources[1]
        Q.UI:Export(row.item.name.."\n"..row.source.where.."\n"..(source and source.url or row.item.url),Q.Locale.Translate("Источник вещи"))
    end
end
function B:Refresh(visible)
    if not visible then
        if self.frame then self.frame:Hide();self.preview:Close();self:SyncTargetButton() end
        return
    end
    self:Build();self.frame:Show()
    local key=Q.DungeonUI.key
    if self.key~=key then self.key=key;self.selected=nil;self.list:SetVerticalScroll(0) end
    self.rows=L.Rows(key,Q.snapshot,self.filter,self.neededOnly)
    local all=L.Rows(key,Q.snapshot,self.filter,false);local need=0
    for _,r in ipairs(all) do if r.needed then need=need+1 end end
    local filterName=Q.Locale.Translate("Все три комплекта")
    for _,set in ipairs(Q.Locale.Catalog("BiSData").sets) do if set.key==self.filter then filterName=set.name end end
    self.filterButton:SetText(filterName.."  >");self.neededButton:SetText(self.neededOnly and Q.Locale.Translate("Только недостающие") or Q.Locale.Translate("Включая собранные"))
    self.count:SetText(Q.Locale.Translate("Энх · двуручка · Искать: ")..need.." / "..#all)
    self.row=nil
    for i,row in ipairs(self.rows) do
        local b=self.buttons[i]
        if not b then
            b=CreateFrame("Button",nil,self.listBody);b:SetSize(296,65);Q.JournalTheme.Border(b)
            b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
            b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",6,-7);b.icon:SetSize(29,29)
            b.title=label(b,42,-5,246,30);b.status=label(b,42,-40,246,20)
            b:SetScript("OnClick",function(owner) self.selected=owner.row.id;self.details:SetVerticalScroll(0);self:Refresh(true) end)
            b:SetScript("OnEnter",function(owner)
                if _G.GameTooltip and owner.row then GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:SetHyperlink("item:"..owner.row.id);GameTooltip:AddLine(owner.row.source.where,1,.85,.5,true);GameTooltip:AddLine(owner.row.status,.6,1,.6,true);GameTooltip:Show() end
            end)
            b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
            self.buttons[i]=b
        end
        b.row=row;b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(i-1)*71)
        b.icon:SetTexture(row.item.icon);b.title:SetText(row.item.name);b.status:SetText(row.status)
        if row.id==self.selected then self.row=row end
        b:Show()
    end
    self.row=self.row or self.rows[1];self.selected=self.row and self.row.id
    for i,b in ipairs(self.buttons) do
        b:SetShown(i<=#self.rows)
        local selected=b.row and b.row.id==self.selected
        b.bg:SetColorTexture(selected and .25 or .07,selected and .20 or .10,.09,1)
    end
    self.listBody:SetHeight(math.max(293,#self.rows*71));self.empty:SetShown(#self.rows==0)
    self.empty:SetText(not L.Supported(Q.snapshot) and Q.Locale.Translate("Эта подборка подготовлена для шамана Орды «Совершенствование» с двуручкой. Для других классов и фракций рейтинг пока не составлен.")
        or #all>0 and Q.Locale.Translate("Недостающих вещей по этому фильтру нет. Переключи на «Включая собранные», чтобы увидеть весь список.")
        or Q.Locale.Translate("В выбранных комплектах нет вещей из этого подземелья. Это не полный список его добычи: остальные вещи смотри в «Боссы и добыча»."))
    self:Detail()
end
function B:UpdateNotice()
    if not Q.snapshot or not Q.state then return end
    local key=L.Current(Q.snapshot)
    local inside,kind=U.Call(_G.IsInInstance)
    local _,_,_,_,_,_,_,instance=U.Call(_G.GetInstanceInfo)
    -- Do not keep a cached banner for a dungeon the player has already left.
    if inside~=true or kind~="party" or instance~=Q.snapshot.instanceID then key=nil end
    if self.visit~=key then self.visit=key;self.dismissed=nil end
    local rows=key and L.Rows(key,Q.snapshot,"all",false) or {}
    if not key or #rows==0 or self.dismissed or Q.UI.frame and Q.UI.frame:IsShown() then
        if self.notice then self.notice:Hide() end;return
    end
    if not self.notice then
        local f=CreateFrame("Frame","QuestPilotDungeonBiSNotice",UIParent);f:SetSize(370,58);f:SetPoint("TOP",UIParent,"TOP",0,-120)
        f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true);Q.JournalTheme.Panel(f);self.notice=f
        self.noticeText=button(f,"",8,-7,318,function() self:Open(self.visit) end);self.noticeText:SetHeight(44)
        self.dismiss=button(f,"x",335,-8,27,function() self.dismissed=true;f:Hide() end)
    end
    local needed=0;for _,r in ipairs(rows) do if r.needed then needed=needed+1 end end
    self.noticeText:SetText(Q.Dungeons:Name(key)..Q.Locale.Translate("\nМой BiS: искать ")..needed..Q.Locale.Translate(" из ")..#rows..Q.Locale.Translate(" · открыть"))
    self.notice:Show()
end
