local _,Q=...
local U,C=Q.Util,Q.DungeonCircuit
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function label(parent,font,x,y,w,h)
    local f=parent:CreateFontString(nil,"OVERLAY",font)
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetJustifyV("TOP")
    return f
end
local function button(parent,text,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,28);b:SetText(text);b:SetScript("OnClick",fn)
    return b
end

function C:BuildUI()
    if self.frame then return end
    local f=CreateFrame("Frame","QuestPilotDungeonCircuit",UIParent,"BackdropTemplate")
    self.frame=f;f:SetSize(740,520);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    f:SetBackdropColor(.025,.045,.055,.98);f:SetBackdropBorderColor(.32,.58,.60,1)
    f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function() f:StartMoving() end);f:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    label(f,"GameFontNormalLarge",20,-18,650,28):SetText(T("Сдача квестов всех данжей","All dungeon turn-ins"))
    button(f,"×",696,-12,28,function() f:Hide() end)
    self.status=label(f,"GameFontHighlight",20,-55,694,45)
    self.scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT",20,-110);self.scroll:SetSize(670,300)
    self.body=CreateFrame("Frame",nil,self.scroll);self.body:SetSize(660,300);self.scroll:SetScrollChild(self.body)
    self.text=label(self.body,"GameFontHighlight",0,0,650,0)
    self.note=label(f,"GameFontDisableSmall",20,-420,694,40)
    self.note:SetText(T("Сначала дела в текущем городе или зоне. Дальнейший порядок уточняется после каждой сдачи и перемещения. Учитываются только готовые квесты твоего журнала.",
        "Finish in the current city or zone first. Later stops update after each hand-in and movement. Only ready quests in your journal are included."))
    self.start=button(f,T("Вести по сдаче","Start turn-in route"),20,-474,220,function()
        if C.Start() then f:Hide() else C:RefreshUI() end
    end)
    self.refresh=button(f,T("Обновить список","Refresh list"),252,-474,220,function()
        Q:RequestPlan("turnin-preview");C:RefreshUI()
    end)
    self.stop=button(f,T("Завершить маршрут","End route"),484,-474,230,function()
        if Q.state.char.journey and Q.state.char.journey.kind=="turnins" then Q.Journeys.Stop() end
        C:RefreshUI()
    end)
    _G.UISpecialFrames=_G.UISpecialFrames or {};table.insert(UISpecialFrames,"QuestPilotDungeonCircuit")
    f:Hide()
end

function C:RefreshUI()
    if not self.frame or not self.frame:IsShown() or not Q.snapshot then return end
    local active=Q.state.char.journey and Q.state.char.journey.kind=="turnins"
    local route=active and Q.journeyPlan or self.previewSnapshot==Q.snapshot and self.preview
        or self.Build(Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if not route or route.kind~="turnins" then return end
    self.preview=route;self.previewSnapshot=Q.snapshot
    self.status:SetText((self.Summary(route):match("^[^\n]*") or "").."\n"..T("Остановок на карте: ","Map stops: ")..#route.stops)
    local lines={}
    if route.waiting then
        lines[#lines+1]="|cFFFFD260"..T("Сначала закончи задания внутри данжа. Сдача снаружи продолжится после выхода.",
            "Finish inside the dungeon first. Outdoor turn-ins resume after leaving.").."|r"
    end
    local grouped={}
    for _,stop in ipairs(route.stops) do
        lines[#lines+1]="|cFFFFD260"..U.Text(Q.Map:Name(stop.mapID)).."|r"
        for _,part in ipairs(stop.parts) do
            grouped[part.id]=true
            local point=part.task.location
            lines[#lines+1]="  |cFF67E8A5✓ "..U.Text(part.title).."|r"..string.format(" — %.1f, %.1f",point.x*100,point.y*100)
        end
        lines[#lines+1]=""
    end
    local inside={}
    for _,task in ipairs(route.actions) do if not grouped[task.id] then inside[#inside+1]="  • "..U.Text(task.title) end end
    if #inside>0 then
        table.insert(lines,1,"|cFFFFD260"..T("Сдать внутри данжа","Turn in inside the dungeon").."|r\n"..table.concat(inside,"\n").."\n")
    end
    if #route.blocked>0 then
        lines[#lines+1]="|cFFFFB078"..T("Нужно уточнить путь","Route unavailable").."|r"
        for _,part in ipairs(route.blocked) do lines[#lines+1]="• "..U.Text(part.title).."\n  "..part.reason end
    end
    if #lines==0 then lines[1]=T("Нет готовых к сдаче квестов данжей. Сначала выполни цели задания. Отложенные и исключённые квесты сюда не включаются.",
        "No dungeon quests are ready to turn in. Complete their objectives first. Deferred and excluded quests are not included.") end
    self.text:SetText(table.concat(lines,"\n"));self.body:SetHeight(math.max(300,self.text:GetStringHeight()+20))
    self.start:SetText(active and T("Продолжить сдачу","Continue turn-ins") or T("Вести по сдаче","Start turn-in route"))
    if route.task and not U.Call(_G.InCombatLockdown) then self.start:Enable() else self.start:Disable() end
    self.stop:SetShown(not not active)
end

function C:Open()
    self:BuildUI();self.preview=nil;self.previewSnapshot=nil
    self.frame:SetScale(math.min(1,(UIParent:GetWidth()-30)/740,(UIParent:GetHeight()-30)/520))
    self.frame:Show();self.scroll:SetVerticalScroll(0);self:RefreshUI()
    Q:RequestPlan("turnin-preview")
end
