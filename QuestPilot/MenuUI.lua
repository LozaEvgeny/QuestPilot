local _,Q=...
local U,M=Q.Util,{offset=0,rows={}}
Q.MenuUI=M
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function label(parent,font,x,y,w,h)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    f:SetPoint("TOPLEFT",x,y); f:SetSize(w,h); f:SetJustifyH("LEFT"); f:SetJustifyV("TOP"); return f
end
local function button(parent,caption,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y); b:SetSize(w,28); b:SetText(caption); b:SetScript("OnClick",fn); Q.JournalTheme.Button(b); return b
end
local function backdrop(f)
    local bg=f:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.075,.056,.035,1)
    Q.JournalTheme.Panel(f)
end

function M:Build(parent)
    if self.header then return end
    local h=CreateFrame("Frame",nil,parent); h:SetPoint("TOPLEFT",4,-4); h:SetSize(872,103)
    h:SetFrameLevel(parent:GetFrameLevel()+2); h:EnableMouse(true); backdrop(h); self.header=h
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart",function() if not U.Call(_G.InCombatLockdown) then parent:StartMoving() end end)
    h:SetScript("OnDragStop",function() if not U.Call(_G.InCombatLockdown) then parent:StopMovingOrSizing() end end)
    local brand=label(h,"GameFontNormalLarge",19,-10,500,28)
    brand:SetText("|TInterface\\Icons\\INV_Misc_Book_09:24:24:0:0|t QuestPilot  |cFFb9a47b" .. Q.version.."|r")
    Q.JournalTheme.Font(brand,19)
    self.activity=label(h,"GameFontHighlightSmall",254,-41,590,22)
    self.activityButton=button(h,"",15,-35,228,function() self.modePicker:SetShown(not self.modePicker:IsShown()) end)
    self.activityButton:SetHeight(25)
    local picker=CreateFrame("Frame",nil,h);self.modePicker=picker
    picker:SetPoint("TOPLEFT",15,-62);picker:SetSize(228,140);picker:SetFrameStrata("FULLSCREEN_DIALOG");picker:EnableMouse(true);backdrop(picker);picker:Hide()
    self.modeButtons={}
    for i,mode in ipairs({"leveling","dungeons","class","farming"}) do
        local modeKey=mode
        self.modeButtons[modeKey]=button(picker,Q.Activity:Name(modeKey),6,-6-(i-1)*33,216,function()
            if Q.Activity:Select(modeKey) then picker:Hide();self:Open(({leveling="route",dungeons="dungeons",class="class",farming="farming"})[modeKey]) end
        end)
    end
    button(h,T("Вместе","Together"),537,-9,132,function() Q.PartySyncUI:Open() end)
    button(h,Q.L.options,677,-9,137,function() Q.UI.settings:Show() end)
    button(h,"×",823,-9,30,function() parent:Hide() end)
    self.tabs={}
    for i,key in ipairs({"route","class","dungeons","chains","professions","farming","bis","equipment"}) do
        self.tabs[key]=button(h,Q.L[key],14+(i-1)*105,-67,101,function() self:Open(key) end)
        local caption=self.tabs[key].GetFontString and self.tabs[key]:GetFontString()
        if caption then Q.JournalTheme.Font(caption,10) end
    end
    local f=CreateFrame("Frame",nil,parent); f:SetPoint("TOPLEFT",12,-112); f:SetSize(854,491)
    f:SetFrameLevel(parent:GetFrameLevel()+2); f:EnableMouse(true); backdrop(f); self.body=f
    self.heading=label(f,"GameFontNormalLarge",12,-5,830,28)
    self.intro=label(f,"GameFontHighlightSmall",12,-35,830,36)
    self.dungeonFilter=button(f,"",607,-32,225,function()
        self.nearby=not self.nearby; self.selected=nil; self.offset=0; self:Refresh()
    end)
    for i=1,9 do
        local row=CreateFrame("Button",nil,f); row:SetPoint("TOPLEFT",12,-78-(i-1)*37); row:SetSize(258,35)
        row.bg=row:CreateTexture(nil,"BACKGROUND"); row.bg:SetAllPoints()
        row.text=label(row,"GameFontHighlightSmall",8,-5,242,28)
        row.following=label(row,"GameFontHighlightSmall",205,-10,48,18)
        row:SetScript("OnClick",function(b)
            self.selected=b.entry and b.entry.key; self:Refresh()
            U.Call(self.scroll.SetVerticalScroll,self.scroll,0)
        end)
        self.rows[i]=row
    end
    button(f,"<",12,-416,54,function() self.offset=math.max(0,self.offset-9); self:Refresh() end)
    self.page=label(f,"GameFontHighlightSmall",79,-423,120,20)
    button(f,">",216,-416,54,function() self.offset=self.offset+9; self:Refresh() end)
    self.scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT",293,-78); self.scroll:SetSize(529,318)
    self.detailBody=CreateFrame("Frame",nil,self.scroll); self.detailBody:SetSize(521,318)
    self.scroll:SetScrollChild(self.detailBody)
    self.details=label(self.detailBody,"GameFontHighlight",0,0,521,0)
    self.start=button(f,"",293,-416,261,function() self:Start() end)
    self.stop=button(f,T("Вернуться к прокачке","Return to leveling"),565,-416,267,function() Q.Journeys.Stop(); self:Open("route") end)
    self.info=button(f,Q.L.details,293,-454,164,function() self:Details() end)
    self.undo=button(f,T("Отменить изменение","Undo last change"),12,-454,258,function() Q:Undo() end)
    self.map=button(f,Q.L.map,467,-454,164,function() if self.entry then Q.Map:Open(self.entry.task) end end)
    button(f,T("Своя точка на карте","Custom map point"),641,-454,191,function() Q.TravelUI:OpenWaypoint() end)
    local launcher=CreateFrame("Button","QuestPilotLauncher",_G.Minimap or UIParent)
    launcher:SetSize(30,30); launcher:SetFrameStrata("MEDIUM")
    if _G.Minimap then launcher:SetPoint("BOTTOMLEFT",Minimap,"BOTTOMLEFT",-3,-3)
    else launcher:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",-22,-180) end
    local icon=launcher:CreateTexture(nil,"ARTWORK"); icon:SetAllPoints(); icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    launcher:SetScript("OnClick",function() if parent:IsShown() then parent:Hide() else self:Open(Q.UI.tab) end end)
    launcher:SetScript("OnEnter",function(b)
        if _G.GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_LEFT"); GameTooltip:SetText("QuestPilot"); GameTooltip:AddLine(T("Открыть меню","Open menu"),1,1,1); GameTooltip:Show() end
    end)
    launcher:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    self.launcher=launcher
end

function M:Open(tab,selected,preview)
    local allowed={route=true,class=true,dungeons=true,chains=true,professions=true,farming=true,bis=true,equipment=true}
    tab=allowed[tab] and tab or "route"
    if tab~=Q.UI.tab then self.selected=nil; self.offset=0 end
    self.preview=preview
    self.previewSnapshot=Q.snapshot
    if selected then self.selected=selected; self.offset=0
        if tab=="dungeons" and Q.DungeonUI then Q.DungeonUI.catalog=false end
    end
    self.revealSelected=true
    Q.UI.advanced=false; Q.UI.tab=tab; Q.UI.settings:Hide(); Q.UI.frame:Show(); Q.UI:Refresh()
end

function M:ClassEntry(route,intent)
    local current=route.current
    local live=current and Q.snapshot.quests[current.id]
    local title=route.card and route.card.progression and route.title or live and U.Text(live.title) or route.title
    local status=live and (route.userPaused and T("В журнале - отложено","Accepted - deferred") or live.ready and T("Можно сдать","Ready to turn in") or T("В журнале — выполнить","Accepted — complete"))
        or route.done and T("Пройдено","Completed") or route.task and T("Можно начать","Ready to start")
        or T("Цепочка класса","Class chain")
    local levels=Q.Journeys.ClassLevelText(route.card,true)
    return {key=route.id,title=title .. "\n" .. (levels~="" and levels.." · " or "") .. status,route=route,task=route.task,intent=intent or {kind="class",id=route.id}}
end

function M:DatabaseMessage(inJournal)
    local message=T("База QuestieDB не загружена. Установи или включи QuestieDB и полностью перезапусти WoW.",
        "QuestieDB is not loaded. Install or enable QuestieDB and fully restart WoW.")
    if inJournal then message=message .. T(" Задание уже взято — получать его заново не нужно.",
        " This quest is already accepted; do not pick it up again.") end
    return message
end

function M:ClassActionLabel(route)
    if route.task and not U.Location(route.task.location) then return T("Отслеживать цели","Track objectives") end
    return route.inJournal and T("Вести по этому квесту","Follow this quest") or T("Начать маршрут","Start route")
end

function M:Entries()
    local entries={}; local s,k,p=Q.snapshot,Q.knowledge,Q.state.char.preferences
    if Q.UI.tab=="route" then
        if self.preview and self.previewSnapshot~=s then
            for _,task in ipairs(Q.plan and Q.plan.actions or {}) do
                if task.id==self.preview.id then self.selected=task.id .. ":" .. task.action; break end
            end
            self.preview=nil
        end
        for i,task in ipairs(Q.plan and Q.plan.actions or {}) do
            entries[#entries+1]={key=task.id .. ":" .. task.action,title=Q.L[task.action] .. ": " .. U.Text(task.title),task=task,index=i}
        end
        local intent=Q.state.char.journey
        local current=intent and intent.kind=="quest" and Q:CurrentTask()
        if current and U.ID(current.id) then
            local key=current.id .. ":" .. current.action
            local found=false;for _,entry in ipairs(entries) do if entry.key==key then found=true;break end end
            if not found then table.insert(entries,1,{key=key,title=Q.L[current.action] .. ": " .. U.Text(current.title),task=current}) end
        end
        if self.preview then
            local key=self.preview.id .. ":" .. self.preview.action
            local found=false; for _,e in ipairs(entries) do if e.key==key then found=true end end
            if not found then table.insert(entries,1,{key=key,title=U.Text(self.preview.title),task=self.preview,preview=true}) end
        end
    elseif Q.UI.tab=="class" then
        local routes=Q.classSnapshot==s and Q.classJourneys or Q.Journeys.ClassCatalog(k,s,p)
        for _,route in ipairs(routes or {}) do
            entries[#entries+1]=self:ClassEntry(route)
        end
    elseif Q.UI.tab=="dungeons" then
        if self.dungeonSnapshot~=s or self.dungeonPreferences~=Q.state.revision or self.dungeonKnowledge~=k or self.dungeonRevision~=k.revision then
            self.dungeonEntries={}
            for _,key in ipairs(Q.Dungeons:Keys()) do
                local d=Q.DungeonCatalog[key]
                    local intent=Q.state.char.journey
                    local route=intent and intent.kind=="dungeon" and intent.key==key and Q.journeyPlan or Q.Journeys.Dungeon(key,k,s,p)
                    self.dungeonEntries[#self.dungeonEntries+1]=Q.DungeonBrowser.Entry(key,route,s)
            end
            self.dungeonSnapshot=s; self.dungeonPreferences=Q.state.revision
            self.dungeonKnowledge=k; self.dungeonRevision=k.revision
        end
        for _,entry in ipairs(self.dungeonEntries) do
            if not self.nearby or entry.band=="now" or entry.band=="soon" or entry.key==self.selected then entries[#entries+1]=entry end
        end
    end
    local intent=Q.state.char.journey
    local active=Q.journeyPlan
    if intent and active and (Q.UI.tab=="class" and intent.kind=="class" or Q.UI.tab=="dungeons" and intent.kind=="dungeon") then
        local key=intent.id or intent.key; local entry={key=key,title=active.title,route=active,task=active.task,intent=intent}
        if intent.kind=="class" then entry=self:ClassEntry(active,intent) end
        if intent.kind=="dungeon" then entry=Q.DungeonBrowser.Entry(key,active,s) end
        local replaced=false
        for i,e in ipairs(entries) do if e.key==key then entries[i]=entry; replaced=true end end
        if not replaced then table.insert(entries,1,entry) end
    end
    return entries
end

function M:ClassText(route)
    local c=route.card
    local overview=Q.Journeys.ClassOverview(route.id,Q.snapshot)
    if overview then return self:ClassOverviewText(overview,route) end
    local current=route.current
    local log=current and Q.snapshot.quests[current.id]
    local lines={"|cFFFFD260" .. U.Text(log and log.title or route.title) .. "|r"}
    if route.journalOnly then
        lines[#lines+1]=self:DatabaseMessage(log~=nil)
        lines[#lines+1]=T("Цели из твоего журнала:","Objectives from your journal:")
        if log and log.ready then lines[#lines+1]=T("Все цели выполнены — задание можно сдать.","Objectives complete — ready to turn in.") end
        for _,o in ipairs(log and log.objectives or {}) do
            if not o.finished then lines[#lines+1]=U.Text(o.text) end
        end
        if route.task then
            if U.Location(route.task.location) then
                local step=Q.Guide.Brief(route.task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
                lines[#lines+1]=T("Куда идти:\n","Where to go:\n") .. step.destination
                lines[#lines+1]=T("«Вести по этому квесту» включит стрелку к точке из игры. Подробное руководство по цепочке появится после загрузки базы.",
                    "Follow this quest navigates to the location supplied by the game. Detailed chain directions require the database.")
            else
                lines[#lines+1]=T("«Отслеживать цели» покажет этот квест на экране. Стрелка и подробный маршрут появятся после загрузки базы.",
                    "Track objectives shows this quest on screen. Navigation and detailed directions require the database.")
            end
        end
    elseif route.done then lines[#lines+1]=T("Уже пройдено. Повторять цепочку не нужно.","Completed. No need to repeat this chain.")
    elseif (Q.snapshot.level or 0)<c.minLevel then lines[#lines+1]=T("Пока рано. Продолжай прокачку до уровня ","Not yet. Continue leveling to ") .. c.minLevel .. "."
    elseif route.task then
        local step=Q.Guide.Brief(route.task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
        lines[#lines+1]=T("Что сделать:\n","What to do:\n") .. step.instruction
        lines[#lines+1]=T("Куда идти:\n","Where to go:\n") .. step.destination
        for _,objective in ipairs(step.objectives) do lines[#lines+1]=objective end
        lines[#lines+1]=T("Кнопка внизу: «","Button below: ") .. self:ClassActionLabel(route) .. T("». После выполнения цели следующий шаг обновится автоматически.",
            ". The next step updates automatically as you progress.")
    elseif Q.knowledge.problem and (not current or not current.fact) then
        lines[#lines+1]=self:DatabaseMessage(log~=nil)
    else
        local status=route.current and route.current.status
        lines[#lines+1]=status and #status.reasons>0 and Q.Availability.Describe(status)
            or T("Следующий этап пока недоступен или его условия не подтверждены.","The next stage is unavailable or its requirements are unconfirmed.")
        lines[#lines+1]=T("Проверь продолжение у квестодателя или учителя своего класса. После принятия задания маршрут обновится.",
            "Check the follow-up with the quest giver or your class trainer. The route updates after you accept it.")
    end
    lines[#lines+1]=T("Цепочка: ","Chain: ") .. route.title .. "\n" .. T("Награда: ","Reward: ") .. T(c.rewardRU,c.rewardEN)
        .. "\n" .. T("Доступно с уровня ","Available from level ") .. c.minLevel .. "."
    if not log then lines[#lines+1]=T("Зачем делать: ","Why do it: ") .. T(c.whyRU,c.whyEN) end
    lines[#lines+1]=T("Как проходит цепочка: ","Chain overview: ") .. T(c.stepsRU,c.stepsEN)
    if c.reviewed then lines[#lines+1]=T("Сверено: ","Reviewed: ") .. c.reviewed end
    if route.task then
        local steps={T("Твои следующие этапы:","Your next stages:")}
        for i,row in ipairs(route.rows) do
            steps[#steps+1]=i .. ". " .. row.title .. " - " .. (row.done and T("Сдано","Turned in") or row.action and Q.L[row.action] or T("Позже","Later"))
        end
        lines[#lines+1]=table.concat(steps,"\n")
    end
    return table.concat(lines,"\n\n")
end

function M:OpenClassOverview(id)
    local model=Q.Journeys.ClassOverview(id,Q.snapshot)
    if not model then return false end
    self:Open("class",model.goal)
    U.Call(self.scroll.SetVerticalScroll,self.scroll,0)
    return true
end

function M:ClassOverviewText(model,route)
    local c=model.card
    local lines={"|cFFFFD260"..T(c.ru,c.en).."|r",
        T(c.preparation.ru,c.preparation.en),
        T("НАГРАДЫ В ФИНАЛЕ\n","FINAL REWARDS\n")..T(c.rewardRU,c.rewardEN),
        T("ЗАЧЕМ ИДТИ\n","WHY GO\n")..T(c.whyRU,c.whyEN),
        T("ПРОГРЕСС: сдано ","PROGRESS: turned in ")..model.completed.."/"..model.count}
    if route.task then
        local step=Q.Guide.Brief(route.task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
        lines[#lines+1]=T("СЕЙЧАС\n","NOW\n")..step.instruction.."\n"..step.destination
    elseif route.done or model.done then
        lines[#lines+1]=T("Цепочка завершена.","Chain completed.")
    elseif (Q.snapshot.level or 0)<c.minLevel then
        lines[#lines+1]=T("Начать можно с уровня ","Available from level ")..c.minLevel.."."
    else
        lines[#lines+1]=Q.Journeys.PauseText(route,Q.knowledge,Q.snapshot)
    end
    lines[#lines+1]=T("ВСЯ ЦЕПОЧКА ПО ПОРЯДКУ","FULL CHAIN IN ORDER")
    for _,row in ipairs(model.rows) do
        local stage=row.stage
        local current=row.index==model.current
        local status=row.done and T("Сдано","Turned in") or row.log and
            (row.log.ready and T("Можно сдать","Ready to turn in") or T("Выполняется","In progress"))
            or current and T("Следующий этап","Next stage")
            or (model.done or model.current and row.index<model.current) and T("Нет отметки о сдаче","No turn-in recorded") or T("Далее","Later")
        local color=current and "FF65BFFF" or row.done and "FF93AC9B" or "FFFFD260"
        lines[#lines+1]="|c"..color..row.index.."/"..model.count..". "..T(stage.ru,stage.en).." — "..status.."|r\n"
            ..T("Куда: ","Where: ")..T(stage.where.ru,stage.where.en).."\n"
            ..T("Что сделать: ","What to do: ")..T(stage.work.ru,stage.work.en).."\n"
            ..T("После: ","After: ")..T(stage.finish.ru,stage.finish.en)
    end
    lines[#lines+1]=T("ПОДРОБНЕЕ О НАГРАДАХ\n","REWARD DETAILS\n")..T(c.rewards.ru,c.rewards.en)
    lines[#lines+1]=T("Сверено: ","Reviewed: ")..c.reviewed
    return table.concat(lines,"\n\n")
end

function M:DungeonText(route)
    local s=Q.snapshot
    local guide=route.guide or Q.DungeonGuides[route.key]
    local lines={"|cFFFFD260" .. route.title .. "|r",
        T("Основных заданий: ","Main quests: ") .. #route.catalog .. T(". Взято или пройдено: ",". Accepted or completed: ") .. route.taken .. ".",
        guide.intro and T(guide.intro.ru,guide.intro.en) or T("Сначала сбор и предквесты, затем поход группой.","Prepare quests first, then enter with a group.")}
    if guide.preparation then lines[#lines+1]=T("Как подготовиться:\n","Preparation route:\n") .. T(guide.preparation.ru,guide.preparation.en) end
    if guide.entry then lines[#lines+1]=T("Как найти вход: ","Finding the entrance: ") .. T(guide.entry.ru,guide.entry.en) end
    local classNote=guide.classNotes and guide.classNotes[s.classID]
    if classNote then lines[#lines+1]=T(classNote.ru,classNote.en) end
    if route.partial then lines[#lines+1]=T("Маршрут включает доступную часть подготовки. Проверь остальные задания ниже: у них могут быть условия по уровню или месту получения.",
        "The route includes the available part of preparation. Check the other quests below for level or pickup conditions.") end
    if route.waitingLevel then lines[#lines+1]=T("Следующие задания добавятся в подготовку с уровня ","More quests join this preparation at level ") .. route.waitingLevel .. "." end
    if route.task then
        local brief=Q.Guide.Brief(route.task,s,Q.knowledge,Q.state.char.preferences)
        lines[#lines+1]=T("Следующий шаг: ","Next step: ") .. brief.title .. "\n" .. brief.instruction .. "\n" .. brief.destination
    elseif route.done then lines[#lines+1]=T("Выбранные цепочки завершены.","Selected chains completed.")
    else lines[#lines+1]=T("Автоматический путь пока не определён. Ниже показаны все задания и место начала, а не только готовая часть маршрута.",
        "Automatic navigation is not ready. All quests and starting locations are listed below, not just the routable subset.") end
    for i,part in ipairs(route.catalog) do
        local d=part.descriptor
        local log=s.quests[d.id]
        local status
        if part.done then status=T("Завершено","Completed")
        elseif log then status=log.ready and T("Уже взято — можно сдать","Accepted — ready to turn in") or T("Уже взято — выполнить по инструкции ниже","Accepted — follow the instructions below")
        elseif part.collected then status=T("Основной этап пройден; осталось продолжение и сдача.","Main stage completed; follow-up and turn-in remain.")
        elseif part.current and part.current.id~=d.id then
            status=T("Сначала: ","First: ") .. part.current.title .. " - " .. (s.quests[part.current.id] and (s.quests[part.current.id].ready and Q.L.turnin or Q.L.objective) or Q.L.accept)
        elseif d.minLevel and (s.level or 0)<d.minLevel then status=T("Доступно с уровня ","Available from level ") .. d.minLevel
        elseif d.drop then status=T("Задание берётся внутри подземелья","Quest starts inside the dungeon")
        else status=T("Нужно взять","Not yet accepted") end
        if part.issue=="deferred" then status=status .. T(". Отложено тобой.",". Deferred by you.") end
        if part.issue=="pickup" and not log then
            status=status .. T(". Место начала расходится в источниках; автоматический сбор этого квеста пока выключен.",
                ". Sources disagree about the starting point; automatic pickup guidance for this quest is disabled.")
        end
        lines[#lines+1]="|cFFFFD260" .. i .. ". " .. part.title .. "|r\n" .. status .. "\n" .. T(d.ruWhere,d.enWhere) .. "\n" .. T(d.ruSteps,d.enSteps)
        -- Keep the whole editorial sequence visible after accepting later quests;
        -- actual flags determine status, not a manually ticked checklist.
        if #d.sequence>1 then
            local stages={T("Этапы цепочки:","Chain stages:")}
            for n,id in ipairs(d.sequence) do
                local questLog=s.quests[id]
                local phase=s.completed[id] and T("Сдано","Turned in") or questLog and
                    (questLog.ready and T("Можно сдать","Ready to turn in") or T("В журнале","In your journal"))
                    or part.current and part.current.id==id and T("Следующий этап","Next stage") or T("Не взято","Not accepted")
                local title=Q.Journeys.Name(id,Q.knowledge,s)
                local action=questLog and (questLog.ready and "turnin" or "objective") or "accept"
                local instruction=Q.Dungeons:Instruction(id,action)
                stages[#stages+1]=n .. ". " .. title .. " — " .. phase .. (instruction and ("\n" .. instruction) or "")
            end
            lines[#lines+1]=table.concat(stages,"\n")
        else
            local instruction=Q.Dungeons:Instruction(d.id,log and (log.ready and "turnin" or "objective") or "objective")
            if instruction then lines[#lines+1]=T("Во время прохождения: ","During the run: ") .. instruction end
        end
    end
    return table.concat(lines,"\n\n")
end

function M:Text(entry)
    if not entry then
        if Q.UI.tab=="class" then return T("Сейчас нет подготовленного классового маршрута для твоего уровня и персонажа. Когда он станет доступен, вкладка подсветится. Уже взятые классовые задания остаются в обычном маршруте.",
            "No prepared class route is available for this character and level yet. This tab lights up when one is ready. Accepted class quests remain in your leveling route.") end
        if Q.UI.tab=="dungeons" then return T("На этом уровне пока нет подготовленных квестов подземелий. Новые маршруты появятся по мере заполнения базы.",
            "No prepared dungeon quests are available at this level. More routes will appear as coverage improves.") end
        return T("Возьми задание у ближайшего квестодателя. Помощник продолжит маршрут по твоему журналу.","Accept a nearby quest. Your guide will continue from your journal.")
    end
    if entry.route and entry.route.card then return self:ClassText(entry.route) end
    if entry.route and entry.route.guide then return self:DungeonText(entry.route) end
    if not entry.task then return U.Text(entry.title) .. "\n\n" .. T("Маршрут приостановлен. Для следующего этапа пока нет готового пути. Можно вернуться к прокачке и продолжить позже.","Route paused. The next stage has no prepared path yet. Return to leveling and continue later.") end
    local task=entry.task; local step=Q.Guide.Brief(task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
    local lines={"|cFFFFD260" .. (entry.route and U.Text(entry.route.title) or step.title) .. "|r",
        Q.L[task.guideAction or task.action] .. " — " .. step.title,step.instruction}
    for _,goal in ipairs(step.objectives) do lines[#lines+1]="- " .. goal end
    lines[#lines+1]=T("Куда: ","Where: ") .. step.destination
    if entry.route then
        if entry.route.kind=="dungeon" then
            table.insert(lines,2,T("В этом маршруте квестов: ","Quests in this route: ") .. #entry.route.routes ..
                (entry.route.partial and T(". Это часть заданий подземелья; остальные пока не включены.",". This is partial preparation; other dungeon quests are not included yet.") or ""))
        end
        lines[#lines+1]=T("Последовательность заданий:","Quest sequence:")
        for i,row in ipairs(entry.route.rows) do
            local mark=task.id==row.id and T("Сейчас: ","Now: ") or ""
            local phase=row.done and T("сдано","turned in") or row.action and Q.L[row.action] or T("взять → выполнить → сдать","accept → complete → turn in")
            if row.acceptOnly then phase=T("достаточно взять","acceptance required") end
            lines[#lines+1]=mark .. i .. ". " .. U.Text(row.title) .. "\n    " .. phase
        end
        if entry.route.missing and entry.route.missing>0 then
            lines[#lines+1]=T("Включены только задания с подготовленным следующим шагом. Остальные пока не входят в этот маршрут.",
                "Only quests with a prepared next step are included. Others are not part of this route yet.")
        end
    end
    return table.concat(lines,"\n\n")
end

function M:Start()
    local e=self.entry
    if not e then return end
    if Q.UI.tab=="dungeons" and e.route then
        Q.Journeys.Start({kind="dungeon",key=e.key}); return
    end
    if Q.UI.tab=="route" and e.task and U.ID(e.task.id) and Q.snapshot.quests[e.task.id] then
        if Q.Journeys.Start({kind="quest",id=e.task.id}) then
            local current=Q:CurrentTask()
            self.selected=current.id .. ":" .. current.action;self.preview=nil
            self:Refresh()
        end
        return
    end
    if e.intent then
        if Q.state.char.journey==e.intent then Q.UI:SetTrackerVisible(true); Q.UI:Refresh()
        else Q.Journeys.Start(e.intent) end
    else
        Q.Journeys.Stop()
        if Q.state.char.preferences.selectedDungeon then Q:Change("option","selectedDungeon",false) end
        if Q.state.char.preferences.mode=="journal" then Q:Change("option","mode","balanced") end
        Q.UI:SetTrackerVisible(true)
    end
end

function M:QuestChecklistText(row)
    local s,k,p=Q.snapshot,Q.knowledge,Q.state.char.preferences
    local d,part=row.descriptor,row.part
    local lines={Q.DungeonBrowser.LevelText(row),T("Где взять: ","Where to accept: ") .. U.Text(row.where)}
    if d.provider then lines[#lines+1]=T("Данные QuestieDB; условия Forever могут отличаться.","QuestieDB record; Forever requirements may differ.") end
    if row.reason then lines[#lines+1]="|cFFFFBB55" .. U.Text(row.reason) .. "|r" end
    if d.continuation then lines[#lines+1]=T("Это продолжение другого задания из списка. Сначала пройди предыдущий этап цепочки; получать все этапы одновременно не нужно.",
        "This follows another listed quest. Finish the previous chain step first; you do not need to accept every stage at once.") end
    if row.status=="completed" then lines[#lines+1]=T("Этот квест уже сдан.","This quest is already turned in.")
    elseif row.status=="inside" then
        lines[#lines+1]=T("До похода брать не нужно. ","No pickup before the run. ") .. (d.ruSteps and T(d.ruSteps,d.enSteps) or T("Ищи задание внутри данжа.","Look for the quest inside the dungeon."))
    elseif part.current then
        local current=part.current
        local action=current.action or "accept"
        local instruction=part.task and part.task.instruction or Q.Dungeons:Instruction(current.id,action)
        lines[#lines+1]=T("Что делать сейчас: ","What to do now: ") .. Q.L[action] .. " — " .. U.Text(current.title)
            .. (instruction and ("\n" .. instruction) or "")
    end
    if #d.sequence>1 then
        lines[#lines+1]=Q.DungeonBrowser.ChainText(d,k,s,p)
    elseif row.status~="inside" and row.status~="completed" then
        if d.ruSteps then lines[#lines+1]=T("Выполнение и сдача: ","Completion and turn-in: ") .. T(d.ruSteps,d.enSteps) end
    end
    if not row.location and row.status~="completed" then
        lines[#lines+1]=T("Точной метки для этого действия нет. Ориентируйся по описанию выше.","No exact map pin for this action. Follow the description above.")
    end
    return table.concat(lines,"\n\n")
end

function M:RefreshDungeonChecklist(route)
    local list=Q.Journeys.Checklist(route,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if not self.questList then
        local panel=CreateFrame("Frame",nil,self.detailBody); panel:SetPoint("TOPLEFT",0,0); panel:SetSize(521,318)
        self.questList=panel; self.questRows={}
        self.questSummary=label(panel,"GameFontNormal",0,0,521,32)
        self.questProgress=panel:CreateTexture(nil,"ARTWORK"); self.questProgress:SetPoint("TOPLEFT",0,-36)
        self.questProgress:SetColorTexture(.4,.8,.5,1); self.questProgress:SetSize(1,4)
        self.questNext=label(panel,"GameFontHighlight",0,-49,517,0)
        self.questHelp=label(panel,"GameFontHighlightSmall",0,-35,340,18)
        self.questHelp:SetText(T("Нажми на квест — где взять и что делать.","Click a quest for pickup and completion instructions."))
        self.questOverviewButton=button(panel,"",349,-33,170,function() self.questOverview=not self.questOverview; self:Refresh() end)
        self.questOverviewText=label(panel,"GameFontHighlightSmall",0,-65,517,0)
    end
    if self.questDungeon~=route.key then
        self.questDungeon=route.key; self.questSelected=nil; self.questOverview=false
        U.Call(self.scroll.SetVerticalScroll,self.scroll,0)
    end
    self.questList:Show(); self.details:Hide()
    self.questSummary:SetText(#list.rows>0 and Q.Journeys.ChecklistSummary(list) or T("Нет подходящих заданий в подключённой базе","No matching quests in the connected database"))
    self.questProgress:SetShown(list.outside>0)
    self.questProgress:SetWidth(math.max(1,517*list.collected/math.max(1,list.outside)))
    local nextText
    if route.task and not route.task.dungeonChecklist then
        local brief=Q.Guide.Brief(route.task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
        local action=Q.L[route.task.action]
        nextText=T("Сейчас: ","Now: ") .. (action and (action .. " — ") or "") .. brief.title .. "\n" .. brief.instruction
    elseif #list.rows==0 then nextText=Q.knowledge.ready and T("Это не означает, что квестов нет. Для этого данжа или персонажа ещё не хватает данных.","This does not mean there are no quests. Data for this dungeon or character is incomplete.") or self:DatabaseMessage(false)
    elseif route.done then nextText=T("Известные задания сданы. Можно выбрать следующий данж.","Known quests turned in. Choose your next dungeon.")
    else nextText=T("Раскрой недостающий квест ниже: там указаны место получения и причина остановки.",
        "Expand a missing quest below for its pickup location and the reason it is blocked.") end
    nextText=nextText .. "\n|cFF9CAED2" .. T("По известной базе; полный состав квестов Forever не подтверждён.","Known database only; the full Forever quest roster is unconfirmed.") .. "|r"
    if not Q.knowledge.ready and #list.rows>0 then nextText=nextText .. "\n" .. self:DatabaseMessage(false) end
    self.questNext:SetText(nextText); self.questNext:SetHeight(0)
    local controlsY=59+self.questNext:GetStringHeight()
    self.questHelp:ClearAllPoints(); self.questHelp:SetPoint("TOPLEFT",0,-controlsY)
    self.questOverviewButton:ClearAllPoints(); self.questOverviewButton:SetPoint("TOPLEFT",349,-controlsY+2)
    self.questHelp:SetText(T("Нажми на квест — где взять и что делать.","Click a quest for pickup and completion instructions."))
    self.questOverviewButton:SetText(self.questOverview and T("Скрыть вход","Hide entrance") or T("Вход и подготовка","Entrance & preparation"))
    local y=controlsY+31
    self.questOverviewText:ClearAllPoints(); self.questOverviewText:SetPoint("TOPLEFT",0,-y)
    self.questOverviewText:SetShown(self.questOverview==true)
    if self.questOverview then
        self.questOverviewText:SetText(Q.DungeonBrowser.Overview(route)); self.questOverviewText:SetHeight(0)
        y=y+self.questOverviewText:GetStringHeight()+14
    end
    for i,row in ipairs(self.questRows) do row:Hide() end
    for i,item in ipairs(list.rows) do
        local row=self.questRows[i]
        if not row then
            row=CreateFrame("Button",nil,self.questList); row:SetSize(521,48)
            row.bg=row:CreateTexture(nil,"BACKGROUND"); row.bg:SetAllPoints()
            row.status=label(row,"GameFontHighlightSmall",7,-5,121,19)
            row.title=label(row,"GameFontNormal",133,-5,379,20); row.title:SetWordWrap(false)
            row.where=label(row,"GameFontHighlightSmall",7,-27,505,18); row.where:SetWordWrap(false)
            row.detail=label(row,"GameFontHighlight",9,-54,503,0)
            row.go=button(row,T("Вести по квесту","Follow this quest"),8,-90,178,function(b)
                local data=b.entry
                if not data then return end
                local restore=not data.part.done and #data.restoreIDs>0
                if restore then
                    for _,id in ipairs(data.restoreIDs) do
                        local pref=Q.state.char.preferences
                        if pref.deferred[id] then Q:Change("restore",id) end
                        if pref.excluded[id] then Q:Change("exclude",id) end
                    end
                end
                if data.canFollow or restore then Q.Journeys.Start({kind="dungeon",key=self.questDungeon,focusGoal=data.goal}) end
            end)
            row.map=button(row,Q.L.map,196,-90,144,function(b)
                local data=b.entry
                if data and data.mapTask then Q.Map:Open(data.mapTask) end
            end)
            row.hint=button(row,T("Подсказка","Hint"),350,-90,156,function(b)
                local data=b.entry
                if data then Q.HintUI:Open(data.part.current and data.part.current.id or data.id) end
            end)
            row:SetScript("OnClick",function(b)
                self.questSelected=self.questSelected~=b.entry.id and b.entry.id or nil; self:Refresh()
            end)
            self.questRows[i]=row
        end
        row.entry=item; row.go.entry=item; row.map.entry=item;row.hint.entry=item
        row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-y); row:Show()
        local expanded=self.questSelected==item.id
        row.bg:SetColorTexture(expanded and .15 or .07,.12,.13,1)
        local green=item.status=="active" or item.status=="ready" or item.status=="completed"
        row.status:SetText((green and "|cFF80DD90" or item.status=="inside" and "|cFFFFD260" or "|cFFFF9B7A") .. item.label .. "|r")
        local title=item.title:match("^(.-) — ") or item.title
        row.title:SetText((expanded and "− " or "+ ") .. U.Text(title))
        local where=item.where
        if item.status=="prerequisite" and item.part.current then
            local current=item.part.current
            where=(Q.L[current.action or "accept"] or "") .. " - " .. current.title
        end
        row.where:SetText((item.level and (T("С ур. ","Level ") .. item.level .. " - ") or "") .. U.Text(where))
        local restore=not item.part.done and #item.restoreIDs>0
        row.go:SetText(restore and T("Вернуть к сбору","Restore to preparation") or T("Вести по квесту","Follow this quest"))
        row.detail:SetShown(expanded); row.go:SetShown(expanded and (item.canFollow or restore)); row.map:SetShown(expanded and U.Location(item.location) or false)
        row.hint:SetShown(expanded);row.hint:SetText(T("Подсказка","Hint"))
        local height=48
        if expanded then
            local controls=true
            row.go:ClearAllPoints(); row.go:SetPoint("TOPLEFT",8,-52)
            row.map:ClearAllPoints(); row.map:SetPoint("TOPLEFT",196,-52)
            row.hint:ClearAllPoints();row.hint:SetPoint("TOPLEFT",350,-52)
            row.detail:ClearAllPoints(); row.detail:SetPoint("TOPLEFT",9,controls and -91 or -54)
            row.detail:SetText(self:QuestChecklistText(item)); row.detail:SetHeight(0)
            height=(controls and 91 or 54)+row.detail:GetStringHeight()+10
        end
        row:SetHeight(height); y=y+height+4
    end
    self.questList:SetHeight(y); self.detailBody:SetHeight(math.max(318,y))
    self.checklist=list
end

function M:Details(task)
    local explicit=task~=nil
    task=task or self.entry and self.entry.task or not self.entry and Q:CurrentTask()
    if not task and not self.entry then return end
    local step=Q.Guide.Step(task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
    local lines={step.title,step.why or "",step.adviceFull or step.advice or "",step.adviceStatus or step.caution or "",
        step.instructionSource or step.adviceSource or task and task.source or ""}
    if not explicit and self.entry and self.entry.route then
        local r=self.entry.route
        if r.card and r.card.reviewed then
            lines[#lines+1]=r.card.reviewed
            lines[#lines+1]=T(r.card.stepsRU,r.card.stepsEN)
        end
        lines[#lines+1]=r.card and r.card.source or r.source or ""
        for _,row in ipairs(self.entry.route.rows) do
            lines[#lines+1]="#" .. row.id .. " " .. U.Text(row.title) .. "\n" .. U.Text(row.fact and row.fact.source or "client")
        end
    end
    Q.UI:Export(table.concat(lines,"\n\n"),Q.L.details)
end

function M:Refresh()
    if not self.header then return end
    self.activityButton:SetText(T("Режим: ","Mode: ")..Q.Activity:Name().."  v")
    if Q.ClassJournal then Q.ClassJournal:Header(self) end
    local advanced=Q.UI.advanced==true
    Q.UI.legacy:SetShown(advanced); self.header:SetShown(not advanced)
    local book=Q.UI.tab=="chains" or Q.UI.tab=="professions" or Q.UI.tab=="farming" or Q.UI.tab=="bis" or Q.UI.tab=="equipment"
    self.body:SetShown(not advanced and not book)
    if Q.DungeonUI and Q.DungeonUI.frame and (advanced or Q.UI.tab~="dungeons") then Q.DungeonUI.frame:Hide() end
    if Q.ClassJournal and Q.ClassJournal.frame then Q.ClassJournal.frame:Hide() end
    if Q.FarmingUI then Q.FarmingUI:Refresh() end
    if Q.BiSUI then Q.BiSUI:Refresh() end
    if Q.EquipmentUI then Q.EquipmentUI:Refresh() end
    if Q.DungeonBiSUI and (advanced or Q.UI.tab~="dungeons") then Q.DungeonBiSUI:Refresh(false) end
    if advanced then Q.HandbookUI.frame:Hide(); return end
    local ready=0
    if Q.classSnapshot==Q.snapshot then for _,r in ipairs(Q.classJourneys or {}) do if r.task then ready=ready+1 end end end
    for key,b in pairs(self.tabs) do
        b:SetText((key==Q.UI.tab and "> " or key=="class" and ready>0 and "! " or "") .. (key=="class" and T("Класс","Class") or Q.L[key]))
    end
    local char,s=Q.state.char,Q.snapshot
    self.activity:SetText(char.journey and (T("Сейчас: ","Now: ") .. (char.journey.kind=="class" and Q.L.class
        or char.journey.kind=="turnins" and T("Сдача квестов всех данжей","All dungeon turn-ins")
        or char.journey.kind=="reward" and (Q.Locale.Translate("Получить: ")..Q.Locale.Catalog("BiSData").items[char.journey.id].name)
        or (char.journey.kind=="quest" or char.journey.kind=="hyjal") and Q.Journeys.Name(char.journey.id,Q.knowledge,s) or Q.Dungeons:Name(char.journey.key)))
        or char.activeGuide and (T("Сейчас: ","Now: ") .. Q.Handbook.GuideName(char.activeGuide)) or Q.Farming.Active() and ("Сейчас: фарм — "..U.Text(Q.Farming.Active().title)) or char.waypoint and T("Сейчас: твоя точка на карте","Now: your map point")
        or T("Прокачка по текущему персонажу. Выбери другой раздел, когда понадобится.","Leveling from your current character. Choose another section when needed."))
    if book then return end
    if not Q.UI.frame:IsShown() then return end
    self.heading:SetText(Q.L[Q.UI.tab] or Q.L.route)
    if Q.UI.tab=="dungeons" and (s.faction=="Horde" or s.faction=="Alliance") then
        self.heading:SetText(Q.L.dungeons .. " — " .. (s.faction=="Horde" and T("Орда","Horde") or T("Альянс","Alliance")))
    end
    local intros={route=T("Ближайшие шаги прокачки. Чтобы выбрать взятый квест: нажми на строку, затем «Вести по этому квесту».",
            "Upcoming leveling steps. To follow an accepted quest, select its row, then click Follow this quest."),
        class=T("Сверху — твои взятые квесты. Выбери название как в журнале, прочитай шаг справа и нажми «Вести по этому квесту».",
            "Your accepted quests come first. Select the journal title, read the next step, then click Follow this quest."),
        dungeons=T("1. Выбери данж  2. Собери квесты  3. Иди с группой\nУровни слева — рекомендация для группы.","1. Choose a dungeon  2. Collect quests  3. Bring a group\nLevels on the left are recommended group levels.")}
    self.dungeonFilter:SetShown(Q.UI.tab=="dungeons")
    self.dungeonFilter:SetText(self.nearby and T("Показать все уровни","Show all levels") or T("Мой уровень и ближайшие","My level and soon"))
    self.intro:SetText(intros[Q.UI.tab] or "")
    local entries=self:Entries()
    self.offset=math.max(0,math.min(self.offset,math.max(0,#entries-9)))
    self.entry=nil
    for _,entry in ipairs(entries) do if entry.key==self.selected then self.entry=entry end end
    if not self.entry and Q.UI.tab=="dungeons" then
        for _,entry in ipairs(entries) do if entry.band=="now" then self.entry=entry; break end end
    end
    self.entry=self.entry or entries[1]; self.selected=self.entry and self.entry.key
    if self.revealSelected then
        for i,entry in ipairs(entries) do if entry==self.entry then self.offset=math.floor((i-1)/9)*9; break end end
        self.revealSelected=false
    end
    for i,row in ipairs(self.rows) do
        row.entry=entries[self.offset+i]; row:SetShown(row.entry~=nil)
        if row.entry then
            row.text:SetText(row.entry.title)
            local intent=row.entry.intent
            local following=intent and char.journey and intent.kind==char.journey.kind
                and intent.id==char.journey.id and intent.key==char.journey.key
            local current=Q:CurrentTask()
            if Q.UI.tab=="route" and (not char.journey or char.journey.kind=="quest") and not char.activeGuide and not char.waypoint then
                following=current and row.entry.task and current.id==row.entry.task.id and current.action==row.entry.task.action
            end
            row.following:SetText("|cFF65D6CC" .. T("Веду","Active") .. "|r"); row.following:SetShown(not not following)
            row.text:SetWidth(following and 191 or 242)
            row.bg:SetColorTexture(row.entry.key==self.selected and .27 or .05,.17,.08,.9)
        end
    end
    self.page:SetText(#entries>0 and ((self.offset+1) .. "–" .. math.min(#entries,self.offset+9) .. " / " .. #entries) or "")
    local checklist=Q.UI.tab=="dungeons" and self.entry and self.entry.route
    if checklist then self:RefreshDungeonChecklist(self.entry.route)
    else
        if self.questList then self.questList:Hide() end
        self.details:Show(); self.details:SetText(self:Text(self.entry)); self.detailBody:SetHeight(math.max(318,self.details:GetStringHeight()+12))
    end
    local active=char.journey or char.activeGuide or char.waypoint
    local same=self.entry and self.entry.intent and char.journey and self.entry.intent.kind==char.journey.kind
        and self.entry.intent.id==char.journey.id and self.entry.intent.key==char.journey.key
    local accepted=self.entry and self.entry.task and s.quests[self.entry.task.id]
    self.start:SetText(Q.UI.tab=="route" and (accepted and T("Вести по этому квесту","Follow this quest") or T("Продолжить прокачку","Continue leveling")) or same and T("Продолжить маршрут","Continue route")
        or Q.UI.tab=="class" and self.entry and self.entry.route.inJournal and T("Вести по этому квесту","Follow this quest") or T("Начать маршрут","Start route"))
    if Q.UI.tab=="class" and self.entry then
        self.start:SetText(self:ClassActionLabel(self.entry.route))
    end
    if checklist then self.start:SetText(self.checklist.missing>0 and T("Собрать недостающие квесты","Collect missing quests") or T("Вести по квестам данжа","Follow dungeon quests")) end
    self.start:SetShown(self.entry~=nil and (self.entry.task~=nil or checklist and self.checklist.missing>0) or false); self.stop:SetShown(active~=nil)
    self.undo:SetShown(#Q.state.char.history>0)
    self.info:SetShown(self.entry~=nil); self.map:SetShown(self.entry~=nil and self.entry.task~=nil and U.Location(self.entry.task.location))
    if Q.UI.tab=="dungeons" and Q.DungeonUI then
        self.body:Hide();Q.DungeonUI:Refresh(self,entries)
    end
    if Q.UI.tab=="class" and Q.ClassJournal then
        self.body:Hide();Q.ClassJournal:Refresh(self,entries)
    end
end

-- Dungeon journal presentation. All route changes still use Journeys and the
-- existing checklist guards; selecting cards and timeline steps is read-only.
local D={tiles={},quests={},stages={},guideSections={},expanded={},catalog=true}
Q.DungeonUI=D
local function surface(parent,x,y,w,h,r,g,b)
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    f.bg=f:CreateTexture(nil,"BACKGROUND");f.bg:SetAllPoints();f.bg:SetColorTexture(r,g,b,1)
    return f
end
local function control(parent,caption,x,y,w,fn,primary)
    local b=CreateFrame("Button",nil,parent);b:SetPoint("TOPLEFT",x,y);b:SetSize(w,28)
    b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
    local function paint(hover) b.bg:SetColorTexture(primary and .34 or hover and .20 or .12,primary and .25 or hover and .18 or .13,primary and .09 or .14,1) end
    paint(false)
    b.text=label(b,"GameFontHighlight",7,-7,w-14,18);b.text:SetJustifyH("CENTER");b.text:SetWordWrap(false)
    b.SetText=function(self,value) self.text:SetText(value) end
    b.GetText=function(self) return self.text:GetText() end
    b:SetText(caption);b:SetScript("OnClick",fn)
    b:SetScript("OnEnter",function() paint(true) end);b:SetScript("OnLeave",function() paint(false) end)
    return b
end
local function scroll(parent,x,y,w,h)
    local f=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate");f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    local body=CreateFrame("Frame",nil,f);body:SetSize(w-10,h);f:SetScrollChild(body)
    return f,body
end

function D:Build()
    if self.frame then return end
    local f=surface(Q.UI.frame,12,-112,854,491,.045,.052,.059);self.frame=f;f:SetFrameLevel(Q.MenuUI.body:GetFrameLevel()+2);f:EnableMouse(true)
    self.back=control(f,T("‹ Все подземелья","‹ All dungeons"),12,0,178,function() self.catalog=true;self.query="";self.search:SetText("");M:Refresh() end)
    self.heading=label(f,"GameFontNormalLarge",207,-2,390,25)
    self.subheading=label(f,"GameFontHighlightSmall",207,-28,390,42)
    self.filter=control(f,"",607,0,225,function() M.nearby=not M.nearby;M.selected=nil;M.offset=0;M:Refresh() end)
    self.search=CreateFrame("EditBox",nil,f,"InputBoxTemplate");self.search:SetPoint("TOPLEFT",18,-43);self.search:SetSize(171,23)
    self.search:SetAutoFocus(false);self.search:SetMaxLetters(80);self.search:SetFontObject("GameFontHighlightSmall")
    self.searchHint=label(f,"GameFontDisableSmall",24,-48,157,16)
    self.searchHint:SetText(T("Поиск по названию…","Search by name…"))
    self.search:SetScript("OnTextChanged",function(edit)
        self.query=edit:GetText() or "";self.searchHint:SetShown(self.query=="")
        if not self.resettingSearch and self.frame:IsShown() then self.listScroll:SetVerticalScroll(0);self.catalogScroll:SetVerticalScroll(0);M:Refresh() end
    end)
    self.search:SetScript("OnEscapePressed",function(edit) edit:ClearFocus() end)
    self.catalogScroll,self.catalogBody=scroll(f,12,-79,810,354)
    self.listScroll,self.listBody=scroll(f,12,-79,270,354)
    self.readScroll,self.readBody=scroll(f,312,-79,510,354)
    self.empty=label(self.catalogBody,"GameFontHighlight",14,-14,760,80)
    self.title=label(self.readBody,"GameFontNormalLarge",14,-10,472,0)
    self.badge=label(self.readBody,"GameFontHighlightSmall",14,-39,472,22)
    self.now=surface(self.readBody,8,-70,484,80,.10,.16,.16)
    self.nowLabel=label(self.now,"GameFontNormalSmall",12,-9,460,18)
    self.nowName=label(self.now,"GameFontHighlight",12,-30,460,0)
    self.nowText=label(self.now,"GameFontHighlightSmall",12,-56,460,0)
    self:BindCoordinates(self.now);self:BindCoordinates(self.readBody)
    self.chainHeading=label(self.readBody,"GameFontNormal",14,-165,470,22)
    self.stageInfo=label(self.readBody,"GameFontHighlightSmall",14,-196,470,0)
    self.sourceNote=label(f,"GameFontDisableSmall",12,-475,810,16)
    self.sourceNote:SetText(T("Прогресс — по журналу. Выбор карточки не меняет маршрут.","Progress comes from your journal. Browsing does not change your route."))
    self.collect=control(f,T("Собрать недостающие","Collect missing quests"),12,-441,270,function() M:Start() end,true)
    self.follow=control(f,"",312,-441,160,function() self:Follow() end,true)
    self.skip=control(f,"",480,-441,164,function() self:ToggleSkip() end)
    self.hint=control(f,T("Подсказка","Quest help"),652,-441,100,function()
        local row=self:CurrentRow();local card=row and self:SelectedCard(row,true)
        if card then Q.HintUI:Open(card.id) end
    end)
    self.map=control(f,T("Карта","Map"),760,-441,70,function()
        local row=self:CurrentRow();local card=row and self:SelectedCard(row,true)
        if card and U.Location(card.location) then Q.Map:Open(card.task) end
    end)
    self.entrance=control(f,T("Вход и подготовка","Entrance & preparation"),607,0,225,function()
        self.overview=not self.overview;self.readScroll:SetVerticalScroll(0);M:Refresh()
    end)
    self.turnins=control(f,T("Сдать квесты всех данжей","All dungeon turn-ins"),607,-39,225,function() Q.DungeonCircuit:Open() end)
    self.overviewText=label(self.readBody,"GameFontHighlight",14,-10,470,0)
    self.returnRoute=control(f,T("Вернуться к прокачке","Return to leveling"),312,-441,230,function() Q.Journeys.Stop();M:Open("route") end)
    f:Hide()
end

function D:CurrentRow()
    local entry=M.entry
    if not entry or entry.key~=self.key then return end
    local intent=Q.state.char.journey
    local active=intent and intent.kind=="dungeon" and intent.key==self.key and intent or nil
    local route=Q.Journeys.Dungeon(self.key,Q.knowledge,Q.snapshot,Q.state.char.preferences,
        active and active.goals,active and active.followCatalog,active and active.focusGoal)
    local list=Q.DungeonBrowser.Journal(route,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    for _,row in ipairs(list.rows) do if row.id==self.selectedID then return row,list end end
end

function D:SelectedCard(row,live)
    local id=row.part.current and row.part.current.id or row.id
    for _,step in ipairs(Q.DungeonBrowser.Timeline(row,Q.knowledge,Q.snapshot,Q.state.char.preferences).steps) do
        if step.id==self.stageID then id=step.id;break end
    end
    return Q.Hints.Card(id,Q.knowledge,live and Q.HintUI.Snapshot({id=id}) or Q.snapshot,Q.state.char.preferences)
end

function D:LinkText(value,card)
    return Q.Hints.CoordinateText(value,card and card.coordinatePoints,function(caption,point)
        local key=table.concat({"qpdungeon",card.id,card.action,point.mapID,string.format("%.8f",point.x),string.format("%.8f",point.y)},":")
        self.coordinateLinks[key]={id=card.id,action=card.action,point=U.Copy(point)}
        return "|cFF66DDFF|H"..key.."|h["..caption.."]|h|r"
    end)
end

function D:BindCoordinates(frame)
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkClick",function(_,link,_,mouse)
        if not self.frame:IsVisible() or not U.Safe(link) or type(link)~="string" or #link>160 then return end
        local value=self.coordinateLinks and self.coordinateLinks[link]
        if not value or (mouse~="LeftButton" and mouse~="RightButton") or U.Call(_G.InCombatLockdown) then return end
        local row=self:CurrentRow();if not row then return end
        local found=false;for _,step in ipairs(Q.DungeonBrowser.Timeline(row,Q.knowledge,Q.snapshot,Q.state.char.preferences).steps) do
            if step.id==value.id then found=true end
        end
        if not found then return end
        local card=Q.Hints.Card(value.id,Q.knowledge,Q.HintUI.Snapshot({id=value.id}),Q.state.char.preferences)
        if not card or card.action~=value.action or not Q.Hints.HasCoordinate(card,value.point) then M:Refresh();return end
        if Q.Dungeons:ChosenAlternative(value.id,Q.snapshot) then return end
        local task={id=value.id,action="waypoint",location=U.Copy(value.point),title=card.title}
        if mouse=="RightButton" then Q.Map:Open(task)
        else local ok,reason=Q.PathBridge:Navigate(task,false);if not ok then Q:Error(Q.PathBridge:Message(reason));return end end
        Q.UI.frame:Hide()
    end)
    frame:SetScript("OnHyperlinkEnter",function(owner,link)
        if not _G.GameTooltip or not self.coordinateLinks or not self.coordinateLinks[link] then return end
        local p=self.coordinateLinks[link].point;GameTooltip:SetOwner(owner,"ANCHOR_CURSOR")
        GameTooltip:SetText(Q.Map:Name(p.mapID)..string.format(" %.1f, %.1f",p.x*100,p.y*100))
        GameTooltip:AddLine(T("ЛКМ — маршрут. ПКМ — карта.","Left-click: route. Right-click: map."),1,1,1,true);GameTooltip:Show()
    end)
    frame:SetScript("OnHyperlinkLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
end

function D:Follow()
    local row=self:CurrentRow();if not row or U.Call(_G.InCombatLockdown) then return end
    for _,extra in ipairs(row.extraRows or {}) do if extra.id==self.stageID then row=extra;break end end
    if row.part.alternativeTo or row.part.skipped then return end
    local restore=not row.part.done and #row.restoreIDs>0
    if restore then
        for _,id in ipairs(row.restoreIDs) do
            local p=Q.state.char.preferences
            if p.deferred[id] then Q:Change("restore",id) end
            if p.excluded[id] then Q:Change("exclude",id) end
        end
    end
    if row.canFollow or restore then Q.Journeys.Start({kind="dungeon",key=self.key,focusGoal=row.goal}) end
end

function D:ToggleSkip()
    if not self.skip:IsVisible() or U.Call(_G.InCombatLockdown) then return end
    local row,list=self:CurrentRow();if not row then return end
    local restore=Q.State.IsSkipped(Q.state.char.preferences,row.id)
    if not restore and (row.part.done or row.part.skipped or row.part.alternativeTo) then return end
    local ids=not restore and Q.DungeonBrowser.SkipIDs(row,Q.knowledge,list) or nil
    if not restore and not ids then return end
    local before=Q:CurrentTask()
    if not Q.state:Change(restore and "restoreChain" or "skipChain",row.id,ids) then return end
    local p=Q.state.char.preferences
    -- Cancel the old destination immediately; don't wait for the background plan.
    local waypoint=Q.state.char.waypoint
    local skippedWaypoint=waypoint and Q.State.IsSkipped(p,waypoint.questID)
    local affected=skippedWaypoint or Q.State.IsSkipped(p,Q.PathBridge.mapQuestID)
        or before and (Q.State.IsSkipped(p,before.id) or before.dungeonChecklist
        or before.dungeonEntry and Q.state.char.journey and Q.state.char.journey.key==self.key)
    if affected then Q.PathBridge:Stop(true) end
    if skippedWaypoint then Q.Waypoints.Clear() end
    if Q.Map.selected and Q.State.IsSkipped(p,Q.Map.selected.id or Q.Map.selected.questID) then Q.Map.selected=nil end
    if Q.state.char.journey then Q.journeyPlan=Q.Journeys.Build(Q.state.char.journey,Q.knowledge,Q.snapshot,p) end
    if Q.plan then
        local actions={}
        for _,task in ipairs(Q.plan.actions or {}) do if not Q.State.IsSkipped(p,task.id) then actions[#actions+1]=task end end
        Q.plan.actions=actions
    end
    Q:RequestPlan("chain-skip");Q.UI:Refresh()
end

function D:Card(parent,index,isDungeon)
    local rows=isDungeon and self.tiles or self.quests
    if rows[index] then return rows[index] end
    local b=CreateFrame("Button",nil,parent);b:SetSize(isDungeon and 392 or 252,isDungeon and 106 or 78)
    b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
    b.accent=b:CreateTexture(nil,"ARTWORK");b.accent:SetPoint("TOPLEFT",0,0);b.accent:SetSize(3,isDungeon and 106 or 78)
    if isDungeon then
        b.art=b:CreateTexture(nil,"BACKGROUND",nil,1);b.art:SetAllPoints();b.art:SetTexCoord(.05,.95,.25,.8);b.art:SetAlpha(.22)
    end
    local width=isDungeon and 364 or 224
    b.title=label(b,"GameFontNormal",14,-10,width,35)
    b.status=label(b,"GameFontHighlightSmall",14,-48,width,18)
    b.progress=label(b,"GameFontHighlightSmall",14,isDungeon and -76 or -61,width,18)
    if not isDungeon then
        b.questIcon=b:CreateTexture(nil,"ARTWORK");b.questIcon:SetSize(18,18);b.questIcon:SetPoint("TOPLEFT",9,-10)
        b.chain=CreateFrame("Button",nil,b);b.chain:SetSize(32,28);b.chain:SetPoint("TOPRIGHT",-5,-6)
        b.chain.icon=b.chain:CreateTexture(nil,"ARTWORK");b.chain.icon:SetSize(22,22);b.chain.icon:SetPoint("LEFT",0,0)
        b.chain.icon:SetTexture("Interface\\AddOns\\QuestPilot\\Media\\Icons\\QuestChain")
        b.chain.sign=label(b.chain,"GameFontNormalSmall",23,-7,9,16)
        b.chain:SetScript("OnClick",function() if b.entry then self:ToggleChain(b.entry) end end)
        b.chain:SetScript("OnEnter",function(control)
            if not _G.GameTooltip then return end
            GameTooltip:SetOwner(control,"ANCHOR_RIGHT")
            GameTooltip:SetText(T("Раскрыть / свернуть цепочку","Expand / collapse chain"));GameTooltip:Show()
        end)
        b.chain:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    end
    b:SetScript("OnClick",function(row)
        if not row.entry then return end
        if isDungeon then
            M.selected=row.entry.key;M.questSelected=nil;self.catalog=false;self.overview=false
            self.query="";self.resettingSearch=true;self.search:SetText("");self.resettingSearch=nil;self.searchHint:Show()
            self.listScroll:SetVerticalScroll(0)
        elseif row.hasChain then self:ToggleChain(row.entry);return
        else M.questSelected=row.entry.id;self.stageID=nil;self.overview=false end
        self.readScroll:SetVerticalScroll(0);M:Refresh()
    end)
    rows[index]=b;return b
end

function D:ToggleChain(row)
    local expanded=self.expanded[self.key] or {};self.expanded[self.key]=expanded
    expanded[row.id]=not expanded[row.id]
    M.questSelected=row.id;self.overview=false
    self.readScroll:SetVerticalScroll(0);M:Refresh()
end

function D:ShowNestedSteps(row,model,y,offset)
    for i,step in ipairs(model.steps) do
        local index=offset+i
        local b=self.stages[index]
        if not b then
            b=CreateFrame("Button",nil,self.listBody);b:SetWidth(234)
            b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
            b.line=b:CreateTexture(nil,"BACKGROUND");b.line:SetPoint("TOPLEFT",-7,0);b.line:SetWidth(2);b.line:SetColorTexture(.48,.35,.17,1)
            b.number=label(b,"GameFontNormalSmall",5,-8,20,18);b.number:SetJustifyH("CENTER")
            b.title=label(b,"GameFontHighlightSmall",28,-7,196,0)
            b.state=label(b,"GameFontHighlightSmall",28,-27,196,0)
            Q.JournalTheme.Font(b.title,12);Q.JournalTheme.Font(b.state,11);Q.JournalTheme.Font(b.number,12)
            b:SetScript("OnClick",function(button)
                M.questSelected=button.ownerID;self.requestedStage=button.step.id;self.overview=false
                self.readScroll:SetVerticalScroll(0);M:Refresh()
            end)
            self.stages[index]=b
        end
        b.ownerID=row.id;b.step=step;b:ClearAllPoints();b:SetPoint("TOPLEFT",18,-y)
        b.title:SetText(step.title);b.title:SetHeight(0)
        local h=math.max(18,b.title:GetStringHeight());b.title:SetHeight(h)
        b.state:ClearAllPoints();b.state:SetPoint("TOPLEFT",28,-(11+h));b.state:SetHeight(0)
        local currentLabel=step.current and step.caption~=T("Сейчас","Now") and T("Сейчас · ","Now · ") or ""
        b.state:SetText("|cFF"..step.color..(step.extra and T("На выбор · ","Optional · ") or "")..currentLabel..step.caption.."|r")
        local sh=math.max(14,b.state:GetStringHeight());b.state:SetHeight(sh)
        local height=h+sh+19;b:SetHeight(height);b.line:SetHeight(height+4)
        b.number:SetText(step.state=="done" and Q.JournalTheme.Status(true) or step.state=="ready" and "|cFF67E8A5?|r" or step.extra and "—" or tostring(i))
        local picked=self.selectedID==row.id and self.stageID==step.id
        b.bg:SetColorTexture(picked and .25 or step.current and .08 or .09,picked and .19 or step.current and .20 or .065,picked and .10 or step.current and .27 or .035,1)
        b:Show();y=y+height+4
    end
    return y+4,offset+#model.steps
end

function D:ShowCatalog(entries)
    self.heading:SetText(T("Подземелья","Dungeons"))
    self.subheading:SetText(T("Выбери место — квесты и цепочки откроются отдельным списком.","Choose a dungeon to see its quests and chains."))
    local n=0
    for _,entry in ipairs(entries) do if Q.DungeonBrowser.Search(Q.Dungeons:Name(entry.key),self.query) then
        n=n+1;local b=self:Card(self.catalogBody,n,true);b.entry=entry
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(n-1)%2*402,-math.floor((n-1)/2)*116)
        local data=Q.DungeonCatalog[entry.key]
        local list=Q.DungeonBrowser.Journal(entry.route,Q.knowledge,Q.snapshot,Q.state.char.preferences)
        b.title:SetText(U.Text(Q.Dungeons:Name(entry.key)))
        local _,band,color=Q.DungeonBrowser.LevelBand(entry.key,Q.snapshot.level or 1)
        b.status:SetText("|cFF"..color..data.low.."–"..data.high.." / "..band.."|r")
        b.progress:SetText(#list.rows==0 and T("Пока нет заданий в базе","No quests in the database yet") or
            T("Задания: ","Quests: ")..#list.rows..T("  /  Завершено: ","  /  Finished: ")..list.completed)
        b.bg:SetColorTexture(.10,.12,.14,1)
        if (list.ready or 0)>0 then b.accent:SetColorTexture(.20,.84,.52,1) else b.accent:SetColorTexture(.48,.38,.18,1) end
        local art=Q.DungeonBrowser.Art[entry.key];b.art:SetTexture(art);b.art:SetShown(art~=nil);b:Show()
    end end
    self.empty:SetText(T("Ничего не найдено. Измени поиск или покажи все уровни.","Nothing found. Change the search or show all levels."));self.empty:SetShown(n==0)
    self.catalogBody:SetHeight(math.max(354,math.ceil(n/2)*116))
end

function D:ShowQuest(row)
    local k,s,p=Q.knowledge,Q.snapshot,Q.state.char.preferences
    local model=Q.DungeonBrowser.Timeline(row,k,s,p);self.timeline=model
    local current=row.part.current and row.part.current.id or row.id
    local selectedStep
    for _,step in ipairs(model.steps) do if step.id==self.stageID then selectedStep=step end end
    self.stageID=selectedStep and selectedStep.id or current
    local selectedIndex
    for i,step in ipairs(model.steps) do if step.id==self.stageID then selectedStep=step;selectedIndex=i;break end end
    local preview=self.stageID~=current
    local card=Q.Hints.Card(self.stageID,k,s,p)
    self.title:SetText(card and U.Text(card.title) or U.Text(row.title));self.title:SetHeight(0)
    local y=14+math.max(24,self.title:GetStringHeight())
    self.title:SetHeight(y-14)
    self.badge:ClearAllPoints();self.badge:SetPoint("TOPLEFT",14,-y)
    self.badge:SetText((selectedStep and selectedStep.extra and T("ВАРИАНТ СДАЧИ","TURN-IN OPTION") or model.count>1 and (T("ЭТАП ","STEP ")..(selectedIndex or 1).." / "..model.count) or T("ОДНО ЗАДАНИЕ","SINGLE QUEST"))..
        "   /   "..Q.DungeonBrowser.LevelText({level=selectedStep and selectedStep.level or row.level}));y=y+30
    self.now:ClearAllPoints();self.now:SetPoint("TOPLEFT",8,-y)
    local ready=not preview and row.ready
    self.nowLabel:SetText(row.part.skipped and T("ЦЕПОЧКА ПРОПУЩЕНА","CHAIN SKIPPED") or preview and T("ПРОСМОТР ЭТАПА","STEP PREVIEW") or ready and ("|cFF67E8A5✓ "..T("ГОТОВО К СДАЧЕ","READY TO TURN IN").."|r")
        or row.part.done and T("СДАНО","TURNED IN") or row.part.alternativeTo and T("ДРУГОЙ ВАРИАНТ","ALTERNATIVE OPTION") or T("СЕЙЧАС","NOW"))
    self.now.bg:SetColorTexture(ready and .06 or .10,ready and .23 or .16,.16,1)
    -- The selected quest is already the page title; spend the card's space on
    -- its instructions instead of repeating the same name a second time.
    self.nowName:SetText("");self.nowName:SetHeight(0);self.nowName:Hide()
    local nameHeight=0
    self.nowText:ClearAllPoints();self.nowText:SetPoint("TOPLEFT",12,-(36+nameHeight));self.nowText:SetHeight(0)
    -- The current prerequisite can start inside even when its final quest is
    -- an outside continuation. Show the selected action, not just coordinates.
    local bagTask=not preview and row.part.task and row.part.task.id==self.stageID and row.part.task.fromBag and row.part.task
    local text=bagTask and bagTask.instruction or card and card.answer or row.label
    -- Item drops without authored instructions have no NPC quest giver.
    -- Preserve the indoor explanation for the selected step in that case.
    if not bagTask and card and card.action=="accept" and text==Q.L.doAccept
        and (card.task.indoor or Q.Dungeons:StartsInside(self.key,self.stageID,k)) then
        text=T("Начинается внутри подземелья. Заранее брать не нужно.","Starts inside the dungeon. No advance pickup needed.")
    end
    if not bagTask and card and card.where and card.where~="" and card.where~=Q.L.noLocation and not text:find(card.where,1,true) then
        text=text.."\n"..card.where
    end
    if not preview then
        if row.part.done then text=T("Цепочка завершена. Повторять её не нужно.","The chain is finished. There is no need to repeat it.")
        elseif row.part.alternativeTo then text=row.reason
        elseif row.reason then text=row.reason.."\n\n"..text end
    end
    if selectedStep and selectedStep.state=="alternative" then
        text=T("Выбран другой получатель документов. Этот вариант не нужен для завершения цепочки.",
            "Another document recipient was selected. This option is not needed to finish the chain.")
    end
    if card and not row.part.alternativeTo and not (selectedStep and selectedStep.state=="alternative") and not row.part.done then
        local task=not preview and row.part.task or card.task
        local progress=Q.DungeonBrowser.TaskStatus(task,s)
        local place=Q.DungeonBrowser.TaskPlace(task)
        if progress~="" then text=progress..(place~="" and "\n"..place or "").."\n\n"..text end
    end
    if selectedStep and selectedStep.note~="" then text=text.."\n\n"..selectedStep.note end
    if row.part.skipped then text=row.reason end
    text=self:LinkText(text,card)
    if card and card.notice then text="|cFF173a56"..U.Text(T("Важно: ","Important: ")..card.notice).."|r\n\n"..text end
    self.nowText:SetText(text);local textHeight=math.max(18,self.nowText:GetStringHeight());self.nowText:SetHeight(textHeight)
    local nowHeight=48+nameHeight+textHeight;self.now:SetHeight(nowHeight);y=y+nowHeight+16
    if #(row.extraRows or {})>0 then
        if not self.extraHeading then
            self.extraHeading=label(self.readBody,"GameFontNormal",14,-y,472,0)
            Q.JournalTheme.Font(self.extraHeading,12,true)
        end
        self.extraHeading:ClearAllPoints();self.extraHeading:SetPoint("TOPLEFT",14,-y);self.extraHeading:SetHeight(0)
        self.extraHeading:SetText(T("После тайника: документы — выбери одного получателя","After the cache: documents — choose one recipient"))
        local h=self.extraHeading:GetStringHeight();self.extraHeading:SetHeight(h);self.extraHeading:Show();y=y+h+16
    end
    self.chainHeading:ClearAllPoints();self.chainHeading:SetPoint("TOPLEFT",14,-y)
    self.chainHeading:SetText(T("КАК ВЫПОЛНИТЬ","HOW TO COMPLETE"))
    local count=0
    for _,section in ipairs(card and card.sections or {}) do
        -- The chain is already visible on the left; keep this page focused on
        -- the selected quest's practical instructions and locations.
        if section.kind~="prerequisites" and section.kind~="notice" then
            if count==0 then y=y+28 end
            count=count+1
            local f=self.guideSections[count]
            if not f then
                f=CreateFrame("Frame",nil,self.readBody);f:SetWidth(472)
                self:BindCoordinates(f)
                f.heading=label(f,"GameFontNormal",0,0,472,0)
                f.body=label(f,"GameFontHighlight",0,-22,472,0)
                Q.JournalTheme.Font(f.heading,12,true);Q.JournalTheme.Font(f.body,13,true)
                self.guideSections[count]=f
            end
            f:ClearAllPoints();f:SetPoint("TOPLEFT",14,-y)
            f.heading:SetText(U.Text(section.title));f.heading:SetHeight(0)
            local hh=math.max(18,f.heading:GetStringHeight());f.heading:SetHeight(hh)
            f.body:ClearAllPoints();f.body:SetPoint("TOPLEFT",0,-(hh+5));f.body:SetHeight(0)
            local value=self:LinkText(section.text,{id=card.id,action=card.action,coordinatePoints=section.coordinatePoints})
            f.body:SetText(Q.JournalTheme.PaperText(value))
            local bh=math.max(18,f.body:GetStringHeight());f.body:SetHeight(bh)
            f:SetHeight(hh+bh+5);f:Show();y=y+f:GetHeight()+18
        end
    end
    self.chainHeading:SetShown(count>0)
    self.stageInfo:ClearAllPoints();self.stageInfo:SetPoint("TOPLEFT",14,-(y+4));self.stageInfo:SetHeight(0)
    local explanation=model.count>1 and T("Значок цепи слева раскрывает этапы. Выбери этап, чтобы прочитать его условия и порядок действий.",
        "The chain icon on the left expands its steps. Select a step to read its requirements and instructions.") or ""
    if preview then explanation=explanation..T("\nПросмотр этапа не меняет активный маршрут.","\nPreviewing a step does not change your active route.") end
    self.stageInfo:SetText(explanation);local infoHeight=self.stageInfo:GetStringHeight();self.stageInfo:SetHeight(infoHeight)
    self.readBody:SetHeight(math.max(354,y+infoHeight+24))
    local followRow=row
    for _,extra in ipairs(row.extraRows or {}) do if extra.id==self.stageID then followRow=extra;break end end
    local restore=not followRow.part.done and not followRow.part.alternativeTo and #followRow.restoreIDs>0
    self.follow:SetText(restore and T("Вернуть к сбору","Restore to preparation") or row.ready and T("Вести на сдачу","Go to turn-in")
        or selectedStep and selectedStep.extra and T("Выбрать получателя","Choose recipient")
        or model.count>1 and T("Вести по цепочке","Follow chain") or T("Вести по квесту","Follow quest"))
    self.follow:SetShown(not row.part.skipped and (followRow.canFollow or restore));self.hint:Show()
    local canRestore=Q.State.IsSkipped(p,row.id)
    self.skip:SetText(canRestore and T("Вернуть цепочку","Restore chain") or model.count>1 and T("Пропустить цепочку","Skip chain") or T("Пропустить квест","Skip quest"))
    self.skip:SetShown(canRestore or not row.part.done and not row.part.skipped and not row.part.alternativeTo)
    self.map:SetShown(not (selectedStep and selectedStep.state=="alternative") and card~=nil and U.Location(card.location)==true)
end

function D:Refresh(menu,entries)
    self:Build();self.frame:Show()
    self.coordinateLinks={}
    self.query=self.query or ""
    for _,rows in ipairs({self.tiles,self.quests,self.stages,self.guideSections}) do for _,row in ipairs(rows) do row:Hide() end end
    if self.extraHeading then self.extraHeading:Hide() end
    local catalog=self.catalog==true
    self.catalogScroll:SetShown(catalog);self.listScroll:SetShown(not catalog);self.readScroll:SetShown(not catalog)
    self.filter:SetShown(catalog);self.entrance:SetShown(not catalog);self.back:SetShown(not catalog)
    self.filter:SetText(M.nearby and T("Все уровни","All levels") or T("Мой уровень и рядом","My level and nearby"))
    self.collect:Hide();self.follow:Hide();self.skip:Hide();self.hint:Hide();self.map:Hide();self.returnRoute:SetShown(catalog and Q.state.char.journey~=nil)
    if catalog then self:ShowCatalog(entries);return end
    local entry=menu.entry
    if not entry then self.catalog=true;self:Refresh(menu,entries);return end
    if self.key~=entry.key then
        self.key=entry.key;self.stageID=nil;self.overview=false;self.query="";self.resettingSearch=true;self.search:SetText("");self.resettingSearch=nil;self.searchHint:Show()
        self.readScroll:SetVerticalScroll(0);self.listScroll:SetVerticalScroll(0)
    end
    self.heading:SetText(U.Text(Q.Dungeons:Name(entry.key)))
    local list=Q.DungeonBrowser.Journal(entry.route,Q.knowledge,Q.snapshot,Q.state.char.preferences);self.checklist=list
    self.subheading:SetText(Q.DungeonBrowser.Summary(list))
    self.collect:SetShown(#list.rows>0 and (entry.task~=nil or list.missing>0))
    self.collect:SetText(list.missing>0 and T("Собрать задания до входа","Collect pre-entry quests") or entry.route.phase=="enter" and T("Вести ко входу","Go to entrance") or T("Продолжить прохождение","Continue the run"))
    local selected
    for _,row in ipairs(list.rows) do if row.id==menu.questSelected or row.memberIDs[menu.questSelected] then selected=row;break end end
    selected=selected or list.rows[1]
    local currentID=selected and selected.part.current and selected.part.current.id
    if self.selectedID~=(selected and selected.id) or self.currentID~=currentID then self.stageID=nil end
    self.currentID=currentID
    if selected and menu.questSelected~=selected.id and selected.memberIDs[menu.questSelected] then
        self.stageID=menu.questSelected;menu.questSelected=selected.id
    end
    if selected and self.requestedStage and selected.memberIDs[self.requestedStage] then self.stageID=self.requestedStage end
    self.requestedStage=nil
    self.selectedID=selected and selected.id
    local expanded=self.expanded[self.key] or {};self.expanded[self.key]=expanded
    self.stageID=self.stageID or currentID
    local y,n,stageCount=0,0,0
    for _,row in ipairs(list.rows) do
        local matches=Q.DungeonBrowser.Search(row.title,self.query)
        if not matches then for id in pairs(row.memberIDs) do if Q.DungeonBrowser.Search(Q.Journeys.Name(id,Q.knowledge,Q.snapshot),self.query) then matches=true;break end end end
        if matches then
        n=n+1;local b=self:Card(self.listBody,n,false);b.entry=row
        b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-y)
        local model=Q.DungeonBrowser.Timeline(row,Q.knowledge,Q.snapshot,Q.state.char.preferences)
        b.hasChain=#model.steps>1;b.chain:SetShown(b.hasChain)
        b.chain.sign:SetText(expanded[row.id] and "−" or "+")
        b.questIcon:SetTexture(row.part.done and "Interface\\RaidFrame\\ReadyCheck-Ready" or
            row.ready and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\AvailableQuestIcon")
        b.title:ClearAllPoints();b.title:SetPoint("TOPLEFT",34,-10);b.title:SetWidth(b.hasChain and 171 or 204)
        b.title:SetText(U.Text(row.title));b.title:SetHeight(0)
        local titleHeight=math.max(20,b.title:GetStringHeight());b.title:SetHeight(titleHeight)
        local caption,color,r,g,blue=Q.DungeonBrowser.Status(row)
        b.status:ClearAllPoints();b.status:SetPoint("TOPLEFT",34,-(15+titleHeight));b.status:SetWidth(204);b.status:SetHeight(0);b.status:SetText("|cFF"..color..caption.."|r")
        local statusHeight=math.max(18,b.status:GetStringHeight());b.status:SetHeight(statusHeight)
        b.progress:ClearAllPoints();b.progress:SetPoint("TOPLEFT",34,-(16+titleHeight+statusHeight));b.progress:SetWidth(204)
        b.progress:SetText(b.hasChain and (T("Этапы: ","Steps: ")..model.completed.." / "..model.count) or Q.DungeonBrowser.LevelText(row))
        local active=selected==row
        b.bg:SetColorTexture(r+(active and .05 or 0),g+(active and .05 or 0),blue+(active and .05 or 0),1)
        if row.ready then b.accent:SetColorTexture(.20,.84,.52,1)
        else b.accent:SetColorTexture(active and .91 or .23,active and .70 or .28,active and .30 or .28,1) end
        local rowHeight=titleHeight+statusHeight+41;b:SetHeight(rowHeight);b.accent:SetHeight(rowHeight)
        b:Show();y=y+rowHeight+6
        if b.hasChain and expanded[row.id] then y,stageCount=self:ShowNestedSteps(row,model,y,stageCount) end
    end end
    self.listBody:SetHeight(math.max(354,y))
    self.overviewText:SetShown(self.overview==true or not selected)
    for _,f in ipairs({self.title,self.badge,self.now,self.chainHeading,self.stageInfo}) do f:SetShown(not self.overview and selected~=nil) end
    if self.overview or not selected then
        self.overviewText:SetText((not selected and T("В базе пока нет подходящих квестов.\n\n","No matching quests in the database yet.\n\n") or "")..Q.DungeonBrowser.Overview(entry.route))
        self.overviewText:SetHeight(0);local h=self.overviewText:GetStringHeight();self.overviewText:SetHeight(h);self.readBody:SetHeight(math.max(354,h+30))
    else self:ShowQuest(selected) end
end

-- Class journal: item cards and explicit shopping actions. Kept in this loaded
-- UI module so an existing character can update with /reload.
do
local C={entries={},rewardButtons={},stageButtons={},materialButtons={},requested={},targetFrameName="QuestPilotClassTargetSquare"}
Q.ClassJournal=C
local S={};Q.QuestShopping=S
local palette={bg={.045,.065,.085},panel={.075,.105,.135},tile={.10,.14,.18},
    ink={.93,.95,.97},muted={.62,.71,.78},accent={.30,.78,.91},gold={.94,.77,.43}}
local function flat(parent,x,y,w,h,color)
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h)
    f.bg=f:CreateTexture(nil,"BACKGROUND");f.bg:SetAllPoints();f.bg:SetColorTexture(unpack(color or palette.panel))
    return f
end
local function txt(parent,x,y,w,h,size,color)
    local t=label(parent,"GameFontHighlight",x,y,w,h)
    t:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size or 12,"")
    t:SetTextColor(unpack(color or palette.ink));t:SetShadowColor(0,0,0,0);return t
end
local function action(parent,caption,x,y,w,fn,primary)
    local b=CreateFrame("Button",nil,parent);b:SetPoint("TOPLEFT",x,y);b:SetSize(w,30)
    b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
    local function paint(hover)
        if b.selected then b.bg:SetColorTexture(.12,.26,.33,1)
        else b.bg:SetColorTexture(primary and .12 or hover and .18 or .12,primary and .39 or hover and .24 or .18,primary and .48 or hover and .30 or .23,1) end
    end
    paint(false);b.text=txt(b,8,-7,w-16,18,12);b.text:SetJustifyH("CENTER")
    b.SetText=function(self,v) self.text:SetText(v) end;b.GetText=function(self) return self.text:GetText() end
    b:SetText(caption);b:SetScript("OnClick",fn)
    b:SetScript("OnEnter",function() paint(true) end);b:SetScript("OnLeave",function() paint(false) end)
    return b
end

function S.Name(item)
    local name,link=U.Call(_G.C_Item and C_Item.GetItemInfo or _G.GetItemInfo,item.id)
    if not U.Safe(name) or type(name)~="string" or name=="" then
        name=Q.knowledge and Q.knowledge:Read("Item",item.id,"name")
    end
    if not U.Safe(name) or type(name)~="string" or name=="" then
        name=U.Call(_G.GetLocale)=="ruRU" and item.ru or item.en
    end
    return name,link
end

local function count(id,bank)
    local n=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,id,bank,false,false)
    if U.Number(n) and n>=0 and n<=100000000 then return math.floor(n) end
end

function S.Materials(row)
    local result={}
    for _,item in ipairs(row and row.stage.materials or {}) do
        local have,owned=count(item.id,false),count(item.id,true)
        local live=row.log
        -- A uniquely matched journal counter can still report collected quest
        -- loot when the item cache is unavailable. It never completes a quest.
        if live and Q.knowledge then
            local matches,progress=0,nil
            for _,o in ipairs(live.objectives or {}) do
                if o.type=="item" and Q.knowledge:TargetMatches(row.id,3,item.id,o.text) then
                    matches=matches+1;progress=o.finished and item.count or o.numFulfilled
                end
            end
            if matches==1 and U.Number(progress) then have=math.max(have or 0,math.min(item.count,progress)) end
        end
        local known=have~=nil or owned~=nil
        have=have or 0;owned=math.max(have,owned or 0)
        result[#result+1]={item=item,name=S.Name(item),have=have,bank=math.max(0,owned-have),known=known,
            missing=row.done and 0 or math.max(0,item.count-owned)}
    end
    return result
end

function S.Terms(row,onlyID)
    local terms={}
    for _,material in ipairs(S.Materials(row)) do
        local item,name=material.item,material.name
        if item.buyable and (not onlyID or onlyID==item.id) and material.missing>0 then
            if not material.known then return nil,"counts" end
            -- Auctionator's search/import delimiters are not item name syntax.
            if type(name)~="string" or #name==0 or #name>200 or name:find('[%z\1-\31\127|;^"\\]') then return nil,"name" end
            terms[#terms+1]={searchString=name,isExact=true,categoryKey="",quantity=material.missing}
        end
    end
    return terms
end

function S.IsOpen()
    return U.Call(_G.AuctionHouseFrame and AuctionHouseFrame.IsShown,_G.AuctionHouseFrame)==true
        or U.Call(_G.AuctionFrame and AuctionFrame.IsShown,_G.AuctionFrame)==true
end

function S.Search(row,onlyID)
    if U.Call(_G.InCombatLockdown) then return false,"combat" end
    local terms,reason=S.Terms(row,onlyID)
    if not terms then return false,reason end
    if #terms==0 then return false,"owned" end
    if not S.IsOpen() then return false,"closed" end
    local api=_G.Auctionator and Auctionator.API and Auctionator.API.v1
    if not api then return false,"addon" end
    local ok
    if type(api.MultiSearchAdvanced)=="function" then
        ok=pcall(api.MultiSearchAdvanced,"QuestPilot",terms)
    elseif type(api.MultiSearchExact)=="function" then
        local names={};for _,term in ipairs(terms) do names[#names+1]=term.searchString end
        ok=pcall(api.MultiSearchExact,"QuestPilot",names)
    else return false,"addon" end
    return ok,ok and "searching" or "failed"
end

function S.Export(row)
    local terms,reason=S.Terms(row)
    if not terms then return nil,reason end
    if #terms==0 then return nil,"owned" end
    local parts={"QuestPilot - "..row.id}
    local api=_G.Auctionator and Auctionator.API and Auctionator.API.v1
    for _,term in ipairs(terms) do
        local encoded=api and U.Call(api.ConvertToSearchString,"QuestPilot",term)
        if type(encoded)~="string" or encoded:find("[%z\1-\31\127^]") then encoded='"'..term.searchString..'"' end
        parts[#parts+1]=encoded
    end
    -- Installed Auctionator 353: list name^term^term (ImportExport.lua).
    return table.concat(parts,"^")
end

function C:Message(reason)
    local messages={
        closed=T("Открой аукцион у торговца или скопируй список через «Импорт».","Open the auction house, or copy the list with Import."),
        addon=T("Для поиска включи Auctionator. Можно скопировать список через «Импорт».","Enable Auctionator to search, or copy the list with Import."),
        owned=T("Всё уже есть. Проверь сумки и банк.","You already have everything. Check your bags and bank."),
        combat=T("Поиск доступен после боя.","Search is available after combat."),
        counts=T("Количество ещё не считано. Открой сумки и повтори.","Item counts are unavailable. Open your bags and retry."),
        name=T("Название предмета ещё загружается. Повтори поиск.","The item name is loading. Retry the search."),
        failed=T("Auctionator не принял поиск. Используй «Импорт».","Auctionator could not start the search. Use Import."),
        searching=T("Поиск открыт в Auctionator.","Search opened in Auctionator."),
    }
    if self.feedback then self.feedback:SetText(messages[reason] or "") end
end

function C:Search(onlyID)
    local ok,reason=S.Search(self.selectedRow,onlyID);self:Message(reason)
    -- Let the auction results occupy the screen after an explicit search.
    if ok then Q.UI.frame:Hide() end
    return ok
end

function C:Export()
    local value,reason=S.Export(self.selectedRow)
    if not value then self:Message(reason);return end
    Q.UI:Export(value,T("Auctionator: Покупки > Импорт. Ctrl+C здесь, Ctrl+V там.","Auctionator: Shopping > Import. Ctrl+C here, Ctrl+V there."))
end

function C:ItemInfo(button,item)
    button.item=item
    if item.kind=="spell" then
        local info=U.Call(_G.C_Spell and C_Spell.GetSpellInfo,item.id)
        local name,_,icon=U.Call(_G.GetSpellInfo,item.id)
        button.name:SetText(U.Text(info and info.name or name or T(item.ru,item.en)))
        button.icon:SetTexture(info and info.iconID or icon or "Interface\\Icons\\INV_Misc_Book_09")
        return
    end
    local name=S.Name(item)
    local icon=U.Call(_G.C_Item and C_Item.GetItemIconByID or _G.GetItemIcon,item.id)
    button.icon:SetTexture(icon or ("Interface\\Icons\\"..(item.icon or "INV_Misc_QuestionMark")))
    button.name:SetText(U.Text(name))
    if not self.requested[item.id] then
        self.requested[item.id]=true
        U.Call(_G.C_Item and C_Item.RequestLoadItemDataByID,item.id)
    end
end

function C:Tooltip(button)
    local item=button.item;if not item or not _G.GameTooltip then return end
    GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
    if item.kind=="spell" then
        GameTooltip:SetHyperlink("spell:"..item.id)
        GameTooltip:AddLine(T(item.benefit.ru,item.benefit.en),.8,.9,1,true)
        GameTooltip:Show();return
    end
    local name,link=S.Name(item)
    if type(link)=="string" then GameTooltip:SetHyperlink(link)
    else
        GameTooltip:SetText(U.Text(name))
        if item.benefit then GameTooltip:AddLine(T(item.benefit.ru,item.benefit.en),.8,.9,1,true) end
        if item.detail then GameTooltip:AddLine(T(item.detail.ru,item.detail.en),1,1,1,true) end
    end
    if item.buyable then GameTooltip:AddLine(T("Shift-клик: найти на открытом аукционе","Shift-click: search the open auction house"),.3,.8,.9,true)
    else GameTooltip:AddLine(T("Shift-клик: вставить ссылку на предмет","Shift-click: insert an item link"),.6,.7,.8,true) end
    GameTooltip:Show()
end

function C:ItemClick(button)
    local item=button.item;if not item then return end
    if item.kind=="spell" then
        U.Call(_G.SetItemRef,"spell:"..item.id,"spell:"..item.id,"LeftButton");return
    end
    local _,link=S.Name(item)
    if U.Call(_G.IsShiftKeyDown) and item.buyable then self:Search(item.id);return end
    if link and U.Call(_G.HandleModifiedItemClick,link) then return end
    U.Call(_G.SetItemRef,"item:"..item.id,link or "item:"..item.id,"LeftButton")
end

function C:ItemButton(parent,x,y,w,h)
    local b=CreateFrame("Button",nil,parent);b:SetPoint("TOPLEFT",x,y);b:SetSize(w,h)
    b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints();b.bg:SetColorTexture(unpack(palette.tile))
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",10,-10);b.icon:SetSize(36,36);b.icon:SetTexCoord(.07,.93,.07,.93)
    b.name=txt(b,55,-10,w-65,36,12)
    b:SetScript("OnEnter",function() self:Tooltip(b) end)
    b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick",function() self:ItemClick(b) end)
    return b
end

function C:Build()
    if self.frame then return end
    local f=flat(Q.UI.frame,12,-112,854,594,palette.bg);self.frame=f
    f:SetFrameLevel(Q.UI.frame:GetFrameLevel()+3);f:EnableMouse(true)
    self.sidebar=flat(f,0,0,224,594,palette.panel)
    txt(self.sidebar,14,-14,198,24,16):SetText(T("Классовые цепочки","Class adventures"))
    txt(self.sidebar,14,-41,198,28,11,palette.muted):SetText(T("Сначала задания из журнала","Accepted quests first"))
    self.listScroll=CreateFrame("ScrollFrame",nil,self.sidebar,"UIPanelScrollFrameTemplate")
    self.listScroll:SetPoint("TOPLEFT",8,-74);self.listScroll:SetSize(196,500)
    self.listBody=CreateFrame("Frame",nil,self.listScroll);self.listBody:SetSize(194,500);self.listScroll:SetScrollChild(self.listBody)
    self.empty=txt(f,254,-24,582,180,15,palette.muted)
    self.content=flat(f,238,0,616,594,palette.bg)
    self.title=txt(self.content,0,-4,518,34,18)
    self.preview=Q.CreaturePreview:NewHandbook(self,f,"QuestPilotClassCreaturePreview")
    self.rewardLabel=txt(self.content,0,-40,400,20,12,palette.gold)
    self.rewardNote=txt(self.content,402,-40,214,20,11,palette.muted);self.rewardNote:SetJustifyH("RIGHT")
    for i=1,3 do
        local b=self:ItemButton(self.content,(i-1)*208,-66,200,91)
        b.name:SetTextColor(.44,.72,1)
        b.benefit=txt(b,10,-57,180,28,11,palette.muted)
        self.rewardButtons[i]=b
    end
    self.fallback=txt(self.content,12,-74,590,76,14)
    self.progress=txt(self.content,0,-177,616,22,12,palette.muted)
    self.levelNote=txt(self.content,0,-209,616,42,12,palette.muted)
    for i=1,3 do
        local b=action(self.content,"",(i-1)*208,-204,200,function()
            self.selectedStage=i;self:Refresh(M,M:Entries())
        end)
        b:SetHeight(43);b.text:SetPoint("TOPLEFT",8,-6);b.text:SetSize(184,32);b.text:SetJustifyH("LEFT")
        b.bar=b:CreateTexture(nil,"OVERLAY");b.bar:SetPoint("BOTTOMLEFT");b.bar:SetSize(200,3)
        self.stageButtons[i]=b
    end
    self.stage=flat(self.content,0,-260,616,278,palette.panel)
    self.stageTitle=txt(self.stage,14,-12,588,22,15)
    self.stageSummary=txt(self.stage,14,-40,588,34,12,palette.muted)
    for i=1,4 do
        local b=self:ItemButton(self.stage,12,-(78+(i-1)*32),592,30)
        b.icon:SetPoint("TOPLEFT",5,-3);b.icon:SetSize(24,24)
        b.name:SetPoint("TOPLEFT",38,-6);b.name:SetSize(270,19)
        b.count=txt(b,308,-6,169,19,12,palette.muted);b.count:SetJustifyH("RIGHT")
        b.search=action(b,T("Поиск","Search"),486,-2,100,function() if b.item then self:Search(b.item.id) end end)
        b.search:SetHeight(26);b.search.text:SetPoint("TOPLEFT",6,-4)
        self.materialButtons[i]=b
    end
    self.searchAll=action(self.stage,T("Найти недостающее","Search missing items"),12,-214,246,function() self:Search() end,true)
    self.export=action(self.stage,T("Импорт Auctionator","Auctionator import"),266,-214,206,function() self:Export() end)
    self.feedback=txt(self.stage,14,-250,588,21,11,palette.muted)
    self.stageHint=txt(self.stage,14,-211,588,36,12,palette.muted)
    self.genericScroll=CreateFrame("ScrollFrame",nil,self.stage,"UIPanelScrollFrameTemplate")
    self.genericScroll:SetPoint("TOPLEFT",14,-78);self.genericScroll:SetSize(564,181)
    self.genericBody=CreateFrame("Frame",nil,self.genericScroll);self.genericBody:SetSize(560,181);self.genericScroll:SetScrollChild(self.genericBody)
    self.genericText=txt(self.genericBody,0,0,554,0,12,palette.muted)
    self.genericBody:SetHyperlinksEnabled(true)
    self.genericBody:SetScript("OnHyperlinkClick",function(_,link)
        local id=type(link)=="string" and tonumber(link:match("^qpclass:(%d+)$") or link:match("^qppaladin:(%d+)$"))
        local card=M.entry and M.entry.route.card
        if not id or not card or not card.progression then return end
        for _,qid in ipairs(card.ids) do if qid==id then Q.HintUI:Open(id);return end end
    end)
    self.follow=action(self.content,T("Вести по цепочке","Follow chain"),0,-554,242,function()
        if M.entry and M.entry.route.userPaused then
            local route=M.entry.route
            local ids=route.card and route.card.ids or {route.id}
            for _,id in ipairs(ids) do
                if Q.state.char.preferences.deferred[id] then Q.state:Change("restore",id) end
                if Q.state.char.preferences.excluded[id] then Q.state:Change("exclude",id) end
            end
            Q.Journeys.Start(M.entry.intent)
        else M:Start() end
    end,true)
    self.map=action(self.content,T("Карта этапа","Stage map"),250,-554,138,function()
        local row=self.selectedRow
        local card=row and Q.Hints.Card(row.id,Q.knowledge,Q.snapshot,Q.state.char.preferences)
        local task=card and card.task or M.entry and M.entry.task
        if task and U.Location(task.location) then Q.Map:Open(task) end
    end)
    self.more=action(self.content,T("Подробности этапа","Stage details"),396,-554,220,function()
        local row=self.selectedRow
        if row then Q.HintUI:Open(row.id) else M:Details() end
    end)
    self.events=CreateFrame("Frame")
    for _,event in ipairs({"GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT","BAG_UPDATE_DELAYED","AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED"}) do
        U.Call(self.events.RegisterEvent,self.events,event)
    end
    self.events:SetScript("OnEvent",function(_,event,id)
        if (event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT") and not self.requested[id] then return end
        if self.frame:IsVisible() then self:Refresh(M,M:Entries()) end
    end)
    f:SetScript("OnHide",function() self.preview:Close();self:SyncTargetButton() end)
    f:SetScript("OnUpdate",function(_,elapsed)
        self.actorElapsed=(self.actorElapsed or 0)+elapsed
        if self.actorElapsed<.2 then return end
        self.actorElapsed=0;self.preview:Refresh();self:SyncTargetButton()
    end)
end

function C:Task()
    if not self.frame or not self.frame:IsVisible() or Q.UI.tab~="class" or Q.UI.advanced or not M.entry
        or Q.UI.settings and Q.UI.settings:IsShown() or Q.UI.exportFrame and Q.UI.exportFrame:IsShown() then return end
    local model=Q.Journeys.ClassOverview(M.entry.route.id,Q.snapshot)
    local row=model and model.rows[self.selectedStage or model.current or model.count]
    if row then
        local hint=Q.Hints.Card(row.id,Q.knowledge,Q.snapshot,Q.state.char.preferences)
        if hint and hint.action~="completed" and not hint.failed then return hint.task end
        return
    end
    -- Re-read the current stage for every preview/click; never retain an old NPC.
    return Q.Journeys.ClassRoute(M.entry.route.id,Q.knowledge,Q.snapshot,Q.state.char.preferences).task
end

function C:TargetNPC()
    if U.Call(_G.UnitIsDeadOrGhost,"player") then return end
    local task=self:Task()
    local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if npc then npc.questID=task.id;npc.action=task.action end
    return npc
end

function C:SyncTargetButton() return Q.HandbookUI.SyncTargetButton(self) end

function C:Header(menu)
    local active=Q.UI.tab=="class" and not Q.UI.advanced
    local h=menu.header
    if not h.classSurface then
        h.classSurface=h:CreateTexture(nil,"BACKGROUND",nil,2);h.classSurface:SetAllPoints()
        h.classSurface:SetColorTexture(unpack(palette.bg))
    end
    h.classSurface:SetShown(active)
    for key,b in pairs(menu.tabs) do
        if not b.classSurface then
            b.classSurface=b:CreateTexture(nil,"BACKGROUND");b.classSurface:SetAllPoints()
        end
        b.classSurface:SetShown(active)
        b.classSurface:SetColorTexture(key=="class" and .13 or .075,key=="class" and .29 or .105,key=="class" and .36 or .135,1)
        for _,getter in ipairs({"GetNormalTexture","GetPushedTexture"}) do
            local texture=U.Call(b[getter],b);if texture then texture:SetAlpha(active and 0 or 1) end
        end
        for _,edge in ipairs(b.qpBorder or {}) do edge:SetShown(not active) end
        local font=U.Call(b.GetFontString,b)
        if font then font:SetTextColor(unpack(active and palette.ink or palette.gold)) end
    end
end

function C:Refresh(menu,entries)
    self:Build();self.frame:Show()
    local selected=menu.entry
    local y=0
    for i,entry in ipairs(entries) do
        local b=self.entries[i]
        if not b then
            b=action(self.listBody,"",0,-y,194,function() end);b:SetHeight(57)
            b.text:SetPoint("TOPLEFT",10,-9);b.text:SetSize(174,42);b.text:SetJustifyH("LEFT")
            b:SetScript("OnClick",function() menu.selected=b.entry.key;self.selectedStage=nil;menu:Refresh() end)
            self.entries[i]=b
        end
        local height=entry.route.card and entry.route.card.recommendedMin and 77 or 57
        b:SetHeight(height);b.text:SetHeight(height-15)
        b.entry=entry;b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-y);b:SetText(entry.title)
        b.selected=selected and entry.key==selected.key
        b.bg:SetColorTexture(b.selected and .12 or .075,b.selected and .26 or .105,b.selected and .33 or .135,1)
        b:Show();y=y+height+6
    end
    for i=#entries+1,#self.entries do self.entries[i]:Hide() end
    self.listBody:SetHeight(math.max(500,y))
    self.empty:SetShown(not selected)
    if not selected then
        self.content:Hide()
        self.empty:SetText(Q.knowledge.problem and M:DatabaseMessage(false)
            or not Q.knowledge.ready and T("База заданий ещё загружается. Список обновится автоматически.","The quest database is loading. This list will update automatically.")
            or T("В загруженных данных пока нет подходящих классовых цепочек для этого персонажа. Это не означает, что у класса нет квестов. Принятые задания проверяются по журналу.",
                "The loaded data has no matching class chains for this character yet. This does not mean the class has no quests. Accepted quests are checked against your journal."))
        return
    end
    self.content:Show()
    local model=Q.Journeys.ClassOverview(selected.route.id,Q.snapshot)
    local card=selected.route.card
    if self.key~=selected.key then self.key=selected.key;self.selectedStage=nil end
    self.model=model
    self.title:SetText(card and T(card.ru,card.en):gsub(" → "," / ") or U.Text(selected.route.title))
    self.rewardLabel:SetText(model and T("НАГРАДЫ ПОСЛЕ «ВУДУ»","REWARDS AFTER DA VOODOO") or T("НАГРАДА ЦЕПОЧКИ","CHAIN REWARD"))
    self.rewardNote:SetText(model and T("Все 3 предмета · наведи мышь","All 3 items · hover for stats")
        or card and T(card.rewardNoteRU,card.rewardNoteEN) or "")
    local rewards=card and card.rewardItems or {}
    self.fallback:SetShown(#rewards==0)
    self.fallback:SetText(card and T(card.rewardRU,card.rewardEN) or T("Награда этой цепочки пока не уточнена.","This chain's reward is not yet documented."))
    for i,b in ipairs(self.rewardButtons) do
        local item=rewards[i];b:SetShown(item~=nil)
        if item then self:ItemInfo(b,item);b.benefit:SetText(T(item.benefit.ru,item.benefit.en)) end
    end
    self.progress:SetText(model and (T("МАРШРУТ  ·  ","ROUTE  ·  ")..model.count..T(" этапа   /   Сдано "," stages   /   Turned in ")..model.completed.."/"..model.count)
        or T("СЛЕДУЮЩИЙ ШАГ","NEXT STEP"))
    self.levelNote:SetShown(card~=nil and card.recommendedMin~=nil)
    if card and card.recommendedMin then
        self.progress:SetText(Q.Journeys.ClassLevelText(card))
        self.levelNote:SetText(T(card.whyRU,card.whyEN))
    end
    self.selectedStage=model and math.min(model.count,self.selectedStage or model.current or model.count) or nil
    for i,b in ipairs(self.stageButtons) do
        local row=model and model.rows[i];b:SetShown(row~=nil)
        if row then
            b:SetText(i..". "..T(row.stage.ru,row.stage.en).."\n|cFF9EB6C7"..
                (row.done and T("Сдано","Turned in") or row.log and (row.log.ready and T("Можно сдать","Ready to turn in") or T("Сейчас","Current")) or T("Посмотреть","Preview")).."|r")
            b.bg:SetColorTexture(i==self.selectedStage and .12 or .09,i==self.selectedStage and .27 or .14,i==self.selectedStage and .35 or .19,1)
            b.bar:SetColorTexture(unpack(i==model.current and palette.accent or row.done and {.29,.68,.49} or palette.panel))
        end
    end
    local row=model and model.rows[self.selectedStage];self.selectedRow=row
    local materials=S.Materials(row)
    local generic=not row and selected.task and Q.Guide.Brief(selected.task,Q.snapshot,Q.knowledge,Q.state.char.preferences)
    self.genericScroll:SetShown(not row)
    if not row then
        local lines={}
        if generic then
            lines[#lines+1]=generic.instruction
            for _,objective in ipairs(generic.objectives or {}) do lines[#lines+1]=objective end
            lines[#lines+1]=generic.destination
        else lines[1]=selected.route.done and T("Цепочка пройдена.","Chain completed.") or Q.Journeys.PauseText(selected.route,Q.knowledge,Q.snapshot) end
        if card and card.progression then
            lines[#lines+1]=T(card.stepsRU,card.stepsEN)
            lines[#lines+1]=T("ЭТАПЫ · нажми для подробностей","STAGES · click for details")
            local main={}
            local function chapter(id,prefix)
                local name=Q.MageQuestNames and Q.MageQuestNames[id] or Q.PaladinQuestNames[id]
                local title=name and T(name.ru,name.en) or Q.Journeys.Name(id,Q.knowledge,Q.snapshot)
                local log=Q.snapshot.quests[id]
                local state=log and (log.ready and T(" · сдать"," · turn in") or T(" · в журнале"," · accepted"))
                    or Q.snapshot.completed[id] and T(" · сдано"," · done") or ""
                local tag=card.classID==8 and "qpclass:" or "qppaladin:"
                return prefix.."|cFF66DDFF|H"..tag..id.."|h["..U.Text(title).."]|h|r"..state
            end
            for i,id in ipairs(card.progression) do main[id]=true;lines[#lines+1]=chapter(id,i..". ") end
            local extras={}
            for _,id in ipairs(card.ids) do if not main[id] then extras[#extras+1]=chapter(id,"• ") end end
            if #extras>0 then lines[#lines+1]=T("ВСТУПЛЕНИЯ И ДОПОЛНИТЕЛЬНЫЕ ПОРУЧЕНИЯ","INTRODUCTIONS AND SUPPORTING QUESTS");lines[#lines+1]=table.concat(extras,"\n") end
        end
        self.genericText:SetText(table.concat(lines,"\n\n"));self.genericText:SetHeight(0)
        local height=self.genericText:GetStringHeight();self.genericText:SetHeight(height);self.genericBody:SetHeight(math.max(181,height+8))
    end
    self.stageTitle:SetText(row and (T(row.stage.ru,row.stage.en)..(self.selectedStage==3 and T("  ·  Группа","  ·  Party") or "")) or T("Что сделать","What to do"))
    self.stageSummary:SetText(row and T(row.stage.brief.ru,row.stage.brief.en) or generic and generic.title or card and T(card.whyRU,card.whyEN) or "")
    local buyable=false
    for i,b in ipairs(self.materialButtons) do
        local material=materials[i];b:SetShown(material~=nil)
        if material then
            local item=material.item;self:ItemInfo(b,item)
            b.count:SetText(row.done and T("Сдано","Turned in") or (material.known and (material.have.." / "..item.count) or ("? / "..item.count))
                ..(material.bank>0 and (T(" · банк "," · bank ")..material.bank) or ""))
            local search=item.buyable==true and not row.done
            buyable=buyable or search;b.search:SetShown(search)
            if material.missing>0 then b.search:Enable();b.search:SetAlpha(1) else b.search:Disable();b.search:SetAlpha(.4) end
            if not search and item.from then b.count:SetText(T(item.from.ru,item.from.en).."  "..(row.done and T("Сдано","Done") or material.have.."/"..item.count));b.count:SetWidth(278);b.count:SetPoint("TOPLEFT",308,-6);b.name:SetWidth(270)
            else b.count:SetWidth(169);b.count:SetPoint("TOPLEFT",308,-6);b.name:SetWidth(270) end
        end
    end
    self.searchAll:SetShown(buyable);self.export:SetShown(buyable)
    local terms,termReason=S.Terms(row);local hasMissing=terms and #terms>0
    if hasMissing then self.searchAll:Enable();self.export:Enable();self.searchAll:SetAlpha(1);self.export:SetAlpha(1)
    else self.searchAll:Disable();self.export:Disable();self.searchAll:SetAlpha(.4);self.export:SetAlpha(.4) end
    self.stageHint:SetShown(row~=nil and not buyable)
    self.stageHint:SetText(row and (self.selectedStage==3 and T("Верни все 6 перьев Бат'ре: Альтеракские горы 80.5, 66.9. Получишь все три награды сверху.","Return all 6 feathers to Bath'rah: Alterac Mountains 80.5, 66.9. Receive all three rewards above.")
        or self.selectedStage==2 and T("Это квестовая добыча. Сдай Бат'ре, затем возьми «Вуду» до похода в Храм.","Quest drops. Turn in to Bath'rah and take Da Voodoo before entering the Temple.")
        or T("Материалы сданы. Следующий этап — «Тотем духов» у Бат'ры.","Materials delivered. Next: Spirit Totem from Bath'rah."))
        or generic and (generic.instruction.."\n"..generic.destination) or card and T(card.whyRU,card.whyEN) or "")
    self.feedback:SetText(buyable and (hasMissing and T("Shift-клик по материалу — поиск. Учтены сумки и банк.","Shift-click a material to search. Bags and bank are counted.")
        or T("Все материалы есть: забери из банка и отнеси Бат'ре.","You have all materials: collect any banked items and visit Bath'rah."))
        or model and self.selectedStage<3 and T("Снаряжение выдаётся после третьего этапа.","Equipment is awarded after the third stage.") or "")
    if buyable and not terms then self:Message(termReason) end
    self.follow:SetShown(selected.task~=nil or selected.route.userPaused==true)
    self.follow:SetText(selected.route.userPaused and T("Возобновить цепочку","Resume chain") or selected.task and selected.task.action=="turnin" and T("Вести на сдачу","Go to turn-in") or T("Вести по цепочке","Follow chain"))
    local hint=row and Q.Hints.Card(row.id,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    self.map:SetShown(hint~=nil and U.Location(hint.location)==true or not row and selected.task~=nil and U.Location(selected.task.location)==true)
    self.preview:Refresh();self:SyncTargetButton()
end
end
