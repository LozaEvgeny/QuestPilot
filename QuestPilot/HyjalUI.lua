local _,Q=...
local U,S,B=Q.Util,Q.JournalTheme,{featured=true,hideDone=true,page=1,targetFrameName="QuestPilotHyjalTargetSquare"}
Q.HyjalUI=B
local function short(value)
    local chars={};for char in value:gmatch(".[\128-\191]*") do chars[#chars+1]=char end
    if #chars<=30 then return value end
    return table.concat(chars,"",1,29).."…"
end
local function stages(n)
    if Q.Locale.Get()=="enUS" then return n..(n==1 and " quest" or " quests") end
    local last=n%10;local teen=n%100
    return n.." "..(last==1 and teen~=11 and Q.Locale.Translate("задание") or last>=2 and last<=4 and (teen<12 or teen>14) and Q.Locale.Translate("задания") or Q.Locale.Translate("заданий"))
end
local function label(parent,font,x,y,w,h)
    local f=parent:CreateFontString(nil,"OVERLAY",font);f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    f:SetJustifyH("LEFT");f:SetJustifyV("TOP");return f
end
local function button(parent,title,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate");b:SetPoint("TOPLEFT",x,y);b:SetSize(w,26)
    b:SetText(title);b:SetScript("OnClick",fn);S.Button(b);return b
end
local function panel(parent,x,y,w,h)
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    f.fill=f:CreateTexture(nil,"BACKGROUND");f.fill:SetAllPoints();f.fill:SetColorTexture(.085,.075,.055,1)
    S.Border(f);return f
end
local function text(parent,x,y,w,h,size)
    local t=label(parent,"GameFontHighlight",x,y,w,h);S.Font(t,size or 12);return t
end
function B:Visible()
    return self.open and Q.UI.tab=="chains" and not Q.UI.advanced
        and not (Q.UI.settings and Q.UI.settings:IsShown()) and not (Q.UI.exportFrame and Q.UI.exportFrame:IsShown())
end
function B:Build()
    if self.frame then return end
    local f=CreateFrame("Frame",nil,Q.UI.frame);self.frame=f
    f:SetPoint("TOPLEFT",12,-112);f:SetSize(854,600);f:SetFrameLevel(Q.UI.frame:GetFrameLevel()+6);f:EnableMouse(true)
    local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.045,.04,.03,1)
    label(f,"GameFontNormalLarge",12,-10,730,26):SetText(Q.Locale.Translate("Хиджал — квесты и цепочки"))
    self.preview=Q.CreaturePreview:NewHandbook(self,f,"QuestPilotHyjalCreaturePreview")
    button(f,Q.Locale.Translate("< Полезные квесты"),12,-44,185,function() self.open=false;Q.UI:Refresh() end)
    self.featureButton=button(f,Q.Locale.Translate("Цепочки и награды"),205,-44,185,function() self.featured=true;self.page=1;self.selected=nil;self:Refresh() end)
    self.allButton=button(f,Q.Locale.Translate("Все задания"),398,-44,135,function() self.featured=false;self.page=1;self.selected=nil;self:Refresh() end)
    self.doneButton=button(f,"",541,-44,191,function() self.hideDone=not self.hideDone;self.page=1;self:Refresh() end)
    local search=CreateFrame("EditBox",nil,f,"InputBoxTemplate");self.search=search
    search:SetPoint("TOPLEFT",18,-84);search:SetSize(224,26);search:SetAutoFocus(false);search:SetMaxLetters(80)
    search:SetScript("OnTextChanged",function() self.query=search:GetText();self.page=1;self:Refresh() end)
    search:SetScript("OnEscapePressed",function() search:ClearFocus() end)
    search:SetScript("OnEnterPressed",function() search:ClearFocus() end)
    self.rows={}
    for i=1,7 do
        local b=CreateFrame("Button",nil,f);b:SetPoint("TOPLEFT",12,-118-(i-1)*54);b:SetSize(234,49)
        b.fill=b:CreateTexture(nil,"BACKGROUND");b.fill:SetAllPoints();S.Border(b)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        b.title=text(b,10,-9,216,16,12);b.subtitle=text(b,10,-29,216,14,11)
        b:SetScript("OnClick",function()
            local row=self.entries and self.entries[(self.page-1)*7+i]
            if row then self.selected=row.id;self.expanded=false;self.scroll:SetVerticalScroll(0);self:Refresh() end
        end)
        self.rows[i]=b
    end
    self.empty=label(f,"GameFontHighlight",12,-124,233,200)
    button(f,"<",12,-545,44,function() self.page=math.max(1,self.page-1);self:Refresh() end)
    button(f,">",202,-545,44,function() self.page=math.min(math.max(1,math.ceil(#(self.entries or {})/7)),self.page+1);self:Refresh() end)
    self.count=label(f,"GameFontHighlightSmall",65,-551,130,25)
    self.heading=text(f,266,-83,558,23,17)
    self.purpose=text(f,266,-111,558,24,11)
    self.progress=f:CreateTexture(nil,"ARTWORK");self.progress:SetPoint("TOPLEFT",266,-135);self.progress:SetHeight(2);self.progress:SetColorTexture(.65,.5,.24,1)
    self.stepPanel=panel(f,266,-140,324,390)
    local scroll=CreateFrame("ScrollFrame",nil,self.stepPanel,"UIPanelScrollFrameTemplate");self.scroll=scroll
    scroll:SetPoint("TOPLEFT",10,-10);scroll:SetSize(285,370)
    self.body=CreateFrame("Frame",nil,scroll);self.body:SetSize(279,370);scroll:SetScrollChild(self.body)
    self.body:SetHyperlinksEnabled(true)
    self.body:SetScript("OnHyperlinkClick",function(_,link,_,mouse) self:ClickLink(link,mouse) end)
    self.sections={};self.stageRows={}
    self.rewardPanel=panel(f,604,-140,220,390)
    self.rewardPanel:SetHyperlinksEnabled(true)
    self.rewardPanel:SetScript("OnHyperlinkClick",function(_,link,_,mouse) self:ClickLink(link,mouse) end)
    self.rewardHeading=text(self.rewardPanel,12,-10,196,18,13);self.rewardHeading:SetText(Q.Locale.Translate("Награда в финале"))
    self.rewardMode=text(self.rewardPanel,12,-30,196,15,11)
    self.rewardTiles={};self.requestedItems={};self.failedItems={}
    for i=1,5 do
        local tile=CreateFrame("Button",nil,self.rewardPanel);tile:SetPoint("TOPLEFT",8,-55-(i-1)*58);tile:SetSize(204,54)
        tile.fill=tile:CreateTexture(nil,"BACKGROUND");tile.fill:SetAllPoints();tile.fill:SetColorTexture(.16,.135,.09,.8)
        tile:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        tile.icon=tile:CreateTexture(nil,"ARTWORK");tile.icon:SetPoint("TOPLEFT",5,-8);tile.icon:SetSize(32,32)
        tile.name=text(tile,43,-4,157,30,12);tile.benefit=text(tile,43,-36,157,14,10)
        tile:SetScript("OnEnter",function() self:RewardTooltip(tile) end)
        tile:SetScript("OnLeave",function() self:HideRewardTooltip(tile) end)
        tile:SetScript("OnHide",function() self:HideRewardTooltip(tile) end)
        tile:SetScript("OnClick",function()
            if self:ValidRewardTile(tile) then Q.UI:Export(Q.Guide.WowheadURL("item",tile.item.id),Q.Locale.Translate("Предмет / Wowhead")) end
        end)
        self.rewardTiles[i]=tile
    end
    self.rewardEmpty=text(self.rewardPanel,12,-54,196,120,12)
    self.rewardHelp=text(self.rewardPanel,12,-352,196,30,10)
    self.rewardHelp:SetText(Q.Locale.Translate("Наведи — свойства предмета.\nНажми — ссылка на Wowhead."))
    self.go=button(f,Q.Locale.Translate("Вести по цепочке"),266,-545,267,function() self:Follow() end)
    self.hint=button(f,Q.Locale.Translate("Подробно о текущем этапе"),545,-545,279,function()
        local r=self:Route();if r and r.current then Q.HintUI:Open(r.current.id) end
    end)
    text(f,12,-582,820,18,10):SetText(Q.Locale.Translate("Координаты: ЛКМ — путь, ПКМ — карта. Нажми этап цепочки, чтобы открыть его подсказку."))
    f:SetScript("OnHide",function() self:HideRewardTooltip();self.preview:Close();self:SyncTargetButton() end)
    f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    f:SetScript("OnEvent",function(_,_,id,success)
        if self:Visible() and self.requestedItems[id] then
            self.failedItems[id]=success==false or nil
            self:UpdateRewardTiles()
            if self.hoveredReward then self:RewardTooltip(self.hoveredReward) end
        end
    end)
    f:SetScript("OnUpdate",function(_,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed;if self.elapsed<.2 then return end;self.elapsed=0
        if not self:Visible() or self.renderSnapshot~=Q.snapshot then self:Refresh() end
        self.preview:Refresh();self:SyncTargetButton()
    end)
    f:Hide()
end
function B:Open(id)
    if id then self.selected=id;self.focusSelected=true;self.query="";self.hideDone=false;self.featured=Q.Hyjal.Feature(id)~=nil end
    self.open=true;Q.HandbookUI:Open("chains");self:Refresh()
end
function B:Route()
    if not self.selected or not Q.snapshot then return end
    return Q.Hyjal.Route(self.selected,Q.knowledge,Q.snapshot,Q.state.char.preferences)
end
function B:Task()
    if not self:Visible() or not self.frame or not self.frame:IsVisible() then return end
    local r=self:Route();return r and r.task
end
function B:TargetNPC()
    if U.Call(_G.UnitIsDeadOrGhost,"player") then return end
    local task=self:Task();local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if npc then npc.questID=task.id;npc.action=task.action end;return npc
end
function B:SyncTargetButton() return Q.HandbookUI.SyncTargetButton(self) end
function B:ValidRewardTile(tile)
    return self:Visible() and self.frame:IsVisible() and tile and tile:IsShown()
        and tile.item and tile.questID==self.selected
        and type(tile.item.id)=="number" and tile.item.id>0 and tile.item.id==math.floor(tile.item.id)
end
function B:HideRewardTooltip(tile)
    if self.hoveredReward and (not tile or self.hoveredReward==tile) then
        if _G.GameTooltip then GameTooltip:Hide() end
        self.hoveredReward=nil
    end
end
function B:RewardTooltip(tile)
    if not self:ValidRewardTile(tile) or not _G.GameTooltip then return end
    self.hoveredReward=tile
    GameTooltip:SetOwner(tile,"ANCHOR_RIGHT");GameTooltip:SetHyperlink("item:"..tile.item.id)
    if not tile.cached then
        GameTooltip:SetText(tile.item.name)
        GameTooltip:AddLine(self.failedItems[tile.item.id] and Q.Locale.Translate("Свойства пока недоступны. Нажми предмет, чтобы открыть ссылку.") or Q.Locale.Translate("Загружаются свойства предмета…"),.9,.8,.6,true)
    end
    GameTooltip:Show()
end
function B:UpdateRewardTiles()
    for _,tile in ipairs(self.rewardTiles) do if self:ValidRewardTile(tile) then
        local item=tile.item
        local name,_,quality=U.Call(_G.GetItemInfo or _G.C_Item and C_Item.GetItemInfo,item.id)
        tile.cached=name~=nil
        tile.name:SetText(U.Text(name or item.name))
        local r,g,b=U.Call(_G.GetItemQualityColor,quality)
        tile.name:SetTextColor(r or .94,g or .87,b or .71)
        local icon=U.Call(_G.GetItemIcon or _G.C_Item and C_Item.GetItemIconByID,item.id)
        tile.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        tile.benefit:SetText(item.benefit)
        if not name and not self.requestedItems[item.id] then
            self.requestedItems[item.id]=true
            U.Call(_G.C_Item and C_Item.RequestLoadItemDataByID,item.id)
        end
    end end
end
function B:Rewards()
    if self.hoveredReward and self.hoveredReward.questID~=self.selected then self:HideRewardTooltip() end
    local reward=Q.Locale.Catalog("HyjalData").rewards[self.selected]
    for i,tile in ipairs(self.rewardTiles) do
        tile.item=reward and reward.items[i];tile.questID=self.selected;tile:SetShown(tile.item~=nil)
    end
    self.rewardPanel:SetShown(self.selected~=nil)
    self.rewardMode:SetText(reward and (reward.mode=="choice" and Q.Locale.Translate("Выбери ОДИН предмет") or
        reward.mode=="reputation" and Q.Locale.Translate("За финальное задание") or #reward.items>1 and Q.Locale.Translate("Получишь ОБА предмета") or Q.Locale.Translate("Получишь этот предмет")) or "")
    self.rewardEmpty:SetShown(not reward or #reward.items==0)
    self.rewardEmpty:SetText(reward and reward.reputation and
        "|cFF80D6A0+"..reward.reputation..Q.Locale.Translate(" к репутации|r\n\n")..reward.faction..Q.Locale.Translate("\n\nПредметов в финальной награде нет.") or
        Q.Locale.Translate("Награды этого задания ещё не проверены.\n\n")..(self.selected and self:Link(Q.Locale.Translate("Проверить награды"),{source=Q.Guide.WowheadURL("quest",self.selected)}) or ""))
    self.rewardHelp:SetShown(reward~=nil and #reward.items>0)
    self:UpdateRewardTiles()
    if self.hoveredReward then self:RewardTooltip(self.hoveredReward) end
end
function B:Link(title,data)
    local link="qphyjal:"..self.linkSession..":"..(#self.linkList+1)
    self.linkList[#self.linkList+1]=link;self.links[link]=data
    return "|cFF66DDFF|H"..link.."|h["..U.Text(title).."]|h|r"
end
function B:ClickLink(link,mouse)
    if not self:Visible() or not self.frame:IsVisible() or U.Call(_G.InCombatLockdown)
        or (mouse~="LeftButton" and mouse~="RightButton") then return false end
    if self.renderSnapshot~=Q.snapshot or self.linkSelected~=self.selected then self:Refresh();return false end
    local data=type(link)=="string" and #link<80 and self.links and self.links[link]
    if not data then return false end
    if data.expand then self.expanded=not self.expanded;self:Refresh();return true end
    if data.quest then Q.HintUI:Open(data.quest);return true end
    if data.source then Q.UI:Export(data.source,Q.Locale.Translate("Источник — скопируй ссылку"));return true end
    if not U.Location(data.point) then return false end
    local task={action="waypoint",title=data.title,location=U.Copy(data.point)}
    if mouse=="RightButton" then Q.Map:Open(task);return true end
    local ok,reason=Q.PathBridge:Navigate(task,false)
    if not ok then Q:Error(Q.PathBridge:Message(reason)) end
    return ok==true
end
function B:Place(group)
    local k=Q.knowledge;local names={}
    for index,entity in ipairs({"Npc","Object","Item"}) do for _,id in ipairs(group and group[index] or {}) do
        names[#names+1]=U.Text(k:Read(entity,id,"name") or entity.." #"..id)
    end end
    local text=table.concat(names,", ");if text=="" then text=Q.Locale.Translate("Источник в базе не указан") end
    local points=k:Givers(group or {});local seen,n={},0
    for _,point in ipairs(points) do if U.Location(point) then
        local key=point.mapID..":"..point.x..":"..point.y
        if not seen[key] and n<4 then
            seen[key]=true;n=n+1
            text=text.."\n"..U.Text(Q.Map:Name(point.mapID)).." "..self:Link(string.format("%.1f, %.1f",point.x*100,point.y*100),{point=U.Copy(point),title=text})
        end
    end end
    if n==0 then text=text..Q.Locale.Translate("\nПодтверждённых координат нет.") end
    return text
end
function B:Detail(route)
    local k,s,p=Q.knowledge,Q.snapshot,Q.state.char.preferences
    local card=Q.Hyjal.Feature(self.selected)
    for _,section in ipairs(self.sections) do section:Hide() end
    for _,row in ipairs(self.stageRows) do row:Hide() end
    local y,count,laterTask=0,0,nil
    local function section(title,value)
        count=count+1
        local f=self.sections[count]
        if not f then
            f=CreateFrame("Frame",nil,self.body);self.sections[count]=f
            f:SetHyperlinksEnabled(true);f:SetScript("OnHyperlinkClick",function(_,link,_,mouse) self:ClickLink(link,mouse) end)
            f.title=text(f,0,0,279,17,10);f.title:SetTextColor(.82,.65,.36)
            f.content=text(f,0,-21,279,0,12)
        end
        f:ClearAllPoints();f:SetPoint("TOPLEFT",0,-y);f:SetWidth(279)
        f.title:SetText(title);f.content:SetText(value)
        local h=21+f.content:GetStringHeight()+15;f:SetHeight(h);f:Show();y=y+h
    end
    if not route then
        section(Q.Locale.Translate("ВЫБЕРИ ЦЕПОЧКУ"),self.selected and Q.Locale.Translate("Для загрузки этапов включи QuestieDB.") or Q.Locale.Translate("Выбери цепочку или задание в списке слева."))
        self.body:SetHeight(math.max(370,y));return
    end
    local all=Q.Hyjal.Sequence(self.selected,k,s,p,true)
    local current=route.current
    if current then
        local stage=1;for i,row in ipairs(all) do if row.id==current.id then stage=i;break end end
        section(Q.Locale.Translate("СЕЙЧАС · ЭТАП ")..stage..Q.Locale.Translate(" ИЗ ")..#all,
            "|cFFFFD879"..U.Text(Q.L[current.action] or current.action)..": "..U.Text(current.title).."|r")
        if route.task and route.task.verifyAtNPC then
            section(Q.Locale.Translate("ПРОВЕРЬ У КВЕСТГИВЕРА"),Q.Locale.Translate("В базе спорное ограничение по расе. Маршрут ведёт к NPC: открой диалог и проверь предложение задания."))
        end
        if route.message then section(Q.Locale.Translate("ЧТО МЕШАЕТ ПРОДОЛЖИТЬ"),U.Text(route.message)) end
        if current.fact then
            section(Q.Locale.Translate("ГДЕ ВЗЯТЬ"),self:Place(current.fact.starters))
            section(Q.Locale.Translate("ГДЕ СДАТЬ"),self:Place(current.fact.finishers))
            local note=Q.Locale.Catalog("HyjalData").notes[current.id]
            local goals={}
            if note and note.text then goals[#goals+1]=U.Text(note.text)
            else for _,line in ipairs(current.fact.texts or {}) do goals[#goals+1]=Q.Hyjal.Text(line) end end
            local log=s.quests[current.id]
            if log and current.action=="objective" then
                for _,o in ipairs(log.objectives or {}) do goals[#goals+1]=(o.finished and "|cFF80D6A0[+] " or "[ ] ")..Q.Hyjal.Text(o.text or "").."|r" end
            end
            if #goals>0 then
                if current.action=="accept" then laterTask=table.concat(goals,"\n")
                else section(Q.Locale.Translate("ЗАДАЧА"),table.concat(goals,"\n")) end
            end
            local task=route.task
            if task and task.action=="objective" and U.Location(task.location) then
                section(Q.Locale.Translate("ТЕКУЩАЯ ЦЕЛЬ"),U.Text(Q.Map:Name(task.location.mapID)).." "..self:Link(string.format("%.1f, %.1f",task.location.x*100,task.location.y*100),{point=U.Copy(task.location),title=current.title}))
            elseif task and task.action=="objective" then section(Q.Locale.Translate("ТЕКУЩАЯ ЦЕЛЬ"),Q.Locale.Translate("Точка не подтверждена. Ориентируйся по описанию задания.")) end
        end
    elseif route.message then section(route.done and Q.Locale.Translate("ЦЕПОЧКА ЗАВЕРШЕНА") or Q.Locale.Translate("СОСТОЯНИЕ"),U.Text(route.message)) end
    section(Q.Locale.Translate("ЭТАПЫ ЦЕПОЧКИ"), Q.Locale.Translate("Нажми этап — откроется его подсказка."))
    for i,row in ipairs(all) do
        local log=s.quests[row.id]
        local now=current and current.id==row.id
        local state=log and (log.ready and Q.Locale.Translate("Можно сдавать") or Q.Locale.Translate("В журнале")) or row.done and Q.Locale.Translate("Сдано") or now and Q.Locale.Translate("Следующий шаг") or Q.Locale.Translate("Впереди")
        if not log and not row.done and not s.historyKnown then state=Q.Locale.Translate("История неизвестна") end
        local f=self.stageRows[i]
        if not f then
            f=panel(self.body,0,0,279,46);self.stageRows[i]=f
            f:SetHyperlinksEnabled(true);f:SetScript("OnHyperlinkClick",function(_,link,_,mouse) self:ClickLink(link,mouse) end)
            f.number=text(f,8,-9,24,20,14);f.name=text(f,35,-6,235,0,12);f.state=text(f,35,-28,235,14,10)
        end
        f:ClearAllPoints();f:SetPoint("TOPLEFT",0,-y)
        f.fill:SetColorTexture(now and .23 or .11,now and .18 or .095,now and .09 or .07,1)
        f.number:SetText(row.done and "|cFF80D6A0+|r" or tostring(i))
        f.name:SetText(self:Link(row.title,{quest=row.id}))
        local h=f.name:GetStringHeight();f.state:ClearAllPoints();f.state:SetPoint("TOPLEFT",35,-h-10)
        f.state:SetText(state);f:SetHeight(h+29);f:Show();y=y+h+34
    end
    if laterTask then section(Q.Locale.Translate("ЗАДАЧА"),laterTask) end
    section(Q.Locale.Translate("ПОДРОБНОСТИ"),(card and self:Link(self.expanded and Q.Locale.Translate("Свернуть описание") or Q.Locale.Translate("О цепочке и условиях"),{expand=true}).."\n" or "")..
        self:Link(Q.Locale.Translate("Источник"),{source=card and card.source or Q.Guide.WowheadURL("quest",self.selected)}))
    if self.expanded and card then section(Q.Locale.Translate("О ЦЕПОЧКЕ"),U.Text(card.summary)..(card.warning and "\n\n"..U.Text(card.warning) or "")) end
    self.body:SetHeight(math.max(370,y))
end
function B:Follow()
    if not self:Visible() or U.Call(_G.InCombatLockdown) then return false end
    if not Q.Journeys.Start({kind="hyjal",id=self.selected}) then self:Refresh();return false end
    Q.PathBridge:Stop();Q.PathBridge:SetEnabled(true)
    local task=Q:CurrentTask()
    if U.Location(task and task.location) then Q.PathBridge:Navigate(task,true) end
    return true
end
function B:Refresh()
    self:Build();self.frame:SetShown(self:Visible()==true)
    if not self:Visible() then self:HideRewardTooltip();self.preview:Close();self:SyncTargetButton();return end
    if Q.HandbookUI.frame then Q.HandbookUI.frame:Hide() end
    local k,s,p=Q.knowledge,Q.snapshot,Q.state.char.preferences
    if (self.search:GetText() or "")~=(self.query or "") then self.search:SetText(self.query or "") end
    self.entries=Q.Hyjal.Catalog(k,s,p,self.featured,self.query,self.hideDone)
    self.page=math.min(self.page,math.max(1,math.ceil(#self.entries/7)))
    local exists=false;for _,row in ipairs(self.entries) do if row.id==self.selected then exists=true end end
    if not exists then self.selected=self.entries[(self.page-1)*7+1] and self.entries[(self.page-1)*7+1].id end
    if self.focusSelected then
        for i,row in ipairs(self.entries) do if row.id==self.selected then self.page=math.ceil(i/7);break end end
        self.focusSelected=nil
    end
    self.featureButton:SetText((self.featured and "> " or "")..Q.Locale.Translate("Цепочки и награды"))
    self.allButton:SetText((not self.featured and "> " or "")..Q.Locale.Translate("Все задания"))
    self.doneButton:SetText(self.hideDone and Q.Locale.Translate("Сданные: скрыты") or Q.Locale.Translate("Сданные: показаны"))
    for i,b in ipairs(self.rows) do
        local row=self.entries[(self.page-1)*7+i];b:SetShown(row~=nil)
        if row then
            local reward=self.featured and Q.Locale.Catalog("HyjalData").rewards[row.id]
            local selected=row.id==self.selected
            local live=Q.Hyjal.Route(row.id,k,s,p)
            local state=row.done and Q.Locale.Translate("Сдано") or live and live.current and s.quests[live.current.id] and Q.Locale.Translate("В процессе") or live and not live.task and Q.Locale.Translate("Есть условия") or Q.Locale.Translate("Можно начать")
            b.title:SetText(U.Text(short(reward and reward.title or row.title)))
            b.title:SetTextColor(selected and 1 or .94,selected and .82 or .87,selected and .42 or .71)
            local length=reward and #Q.Hyjal.Sequence(row.id,k,s,p,true)
            b.subtitle:SetText((row.level and Q.Locale.Translate("С ")..row.level..Q.Locale.Translate(" ур. · ") or "")..(length and length>1 and stages(length) or state))
            b.fill:SetColorTexture(selected and .26 or .11,selected and .20 or .095,selected and .09 or .07,1)
        end
    end
    self.empty:SetShown(#self.entries==0);self.empty:SetText(Q.Locale.Translate("Совпадений нет. Очисти поиск, покажи сданные или открой все задания."))
    self.count:SetText(self.page.." / "..math.max(1,math.ceil(#self.entries/7)).."  ("..#self.entries..")")
    self.links={};self.linkList={};self.linkSession=(self.linkSession or 0)+1
    self.renderSnapshot=s;self.linkSelected=self.selected
    local route=self:Route();local reward=Q.Locale.Catalog("HyjalData").rewards[self.selected];local card=Q.Hyjal.Feature(self.selected)
    self.heading:SetText(reward and reward.title or card and card.title or self.selected and Q.Journeys.Name(self.selected,k,s) or Q.Locale.Translate("Хиджал"))
    self.purpose:SetText(reward and reward.purpose or Q.Locale.Translate("Выдача, выполнение и сдача — по твоему текущему этапу."))
    local all=self.selected and Q.Hyjal.Sequence(self.selected,k,s,p,true) or {};local done=0
    for _,row in ipairs(all) do if row.done then done=done+1 end end
    self.progress:SetShown(done>0);self.progress:SetWidth(math.max(1,558*done/math.max(1,#all)))
    if self.shownQuest~=self.selected then self.scroll:SetVerticalScroll(0);self.expanded=false;self.shownQuest=self.selected end
    self:Detail(route);self:Rewards()
    self.go:SetShown(route~=nil and route.task~=nil);self.hint:SetShown(route~=nil and route.current~=nil)
    self.preview:Refresh();self:SyncTargetButton()
end
