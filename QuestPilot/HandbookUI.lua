local _,Q=...
local U,B=Q.Util,{profession=1,trainer=1,chain="sleeping_bag"}
Q.HandbookUI=B
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function text(parent,font,x,y,width,height)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    f:SetPoint("TOPLEFT",x,y); f:SetSize(width,height); f:SetJustifyH("LEFT"); f:SetJustifyV("TOP"); return f
end
local function button(parent,label,x,y,width,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y); b:SetSize(width,26); b:SetText(label); b:SetScript("OnClick",fn); return b
end

function B:Build(parent)
    if self.frame then return end
    local f=CreateFrame("Frame",nil,parent)
    f:SetPoint("TOPLEFT",12,-112); f:SetSize(854,479); f:SetFrameLevel(parent:GetFrameLevel()+5); f:EnableMouse(true)
    local bg=f:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.025,.055,.07,1)
    self.frame=f
    text(f,"GameFontNormal",12,-12,229,24):SetText(T("Путеводитель","Handbook"))
    self.heading=text(f,"GameFontNormalLarge",308,-8,424,34)
    self.preview=Q.CreaturePreview:NewHandbook(self,f)
    self.cards={}
    for i=1,6 do
        local b=button(f,"",12,-49-(i-1)*36,234,function()
            self.profession=i; self.trainer=1; self:Refresh()
        end)
        self.cards[i]=b
    end
    self.note=text(f,"GameFontHighlightSmall",12,-222,229,190)
    self.camp=button(f,"",12,-430,234,function()
        if self.chain=="undercity" then
            Q.state.char.undercityMode=Q.Undercity.Mode(false)%#Q.UndercityData.modes+1
            self:Refresh();return
        end
        local ci=Q.Handbook.TimbermawOptions(Q.snapshot)
        Q.state.char.timbermawCamp=ci%#Q.HandbookData.timbermaw.camps+1
        self:Refresh();Q:RequestPlan("timbermaw-camp")
    end)
    self.repMap=button(f,T("Карта / точка","Map / point"),545,-391,135,function()
        local task=self:Task();if task then Q.Map:Open(task) end
    end)
    self.icon=f:CreateTexture(nil,"ARTWORK"); self.icon:SetSize(32,32); self.icon:SetPoint("TOPLEFT",266,-8)
    local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",266,-49); scroll:SetSize(558,327)
    self.scroll=scroll
    self.body=CreateFrame("Frame",nil,scroll); self.body:SetSize(550,327); scroll:SetScrollChild(self.body)
    self.body:SetHyperlinksEnabled(true)
    self.body:SetScript("OnHyperlinkClick",function(_,link,_,mouse) self:TravelReputationPoint(link,mouse) end)
    self.details=text(self.body,"GameFontHighlight",0,0,550,0)
    self.go=button(f,"",266,-391,267,function()
        if Q.UI.tab=="chains" then
            if self.chain=="gnomeregan_teleport" and Q.Handbook.Progress(Q.snapshot,self.chain).status=="done" then
                local point=U.Copy(Q.HandbookData.gnomeregan.points.scooty)
                point.title=T("Скути — телепорт в Гномреган","Scooty — Gnomeregan teleporter")
                Q.Activity:Activate("leveling");Q.Waypoints.Set(point)
            else Q.Handbook.Start(self.chain) end
        else
            local trainer=self.trainers and self.trainers[self.trainer]
            if trainer then
                local point=U.Copy(trainer); point.title=T("Учитель: ","Trainer: ") .. trainer.name
                Q.Waypoints.Set(point)
            end
        end
    end)
    self.stop=button(f,Q.L.wayStop,545,-391,279,function() Q.Waypoints.Clear() end)
    self.prev=button(f,"<",266,-430,44,function() self:CycleTrainer(-1) end)
    self.next=button(f,">",315,-430,44,function() self:CycleTrainer(1) end)
    self.trainerLabel=text(f,"GameFontHighlightSmall",365,-435,245,26)
    self.ucDefer=button(f,T("Отложить текущее задание","Defer current quest"),266,-430,344,function()
        local task=Q.Handbook.Target("undercity",true)
        if task then Q:Change("defer",task.id,"manual");self:Refresh() end
    end)
    self.ucDefer:Hide()
    self.ucXP=button(f,"",12,-391,234,function()
        Q.state.char.undercityXPFilter=not Q.Undercity.FilterEnabled()
        Q.Handbook.Reconcile(Q.snapshot)
        self:Refresh();Q:RequestPlan("undercity-xp-filter")
    end)
    self.ucXP:Hide()
    self.source=button(f,Q.L.details,625,-430,199,function()
        local source=Q.UI.tab=="chains" and (self.chain=="timbermaw" and Q.HandbookData.timbermaw
            or self.chain=="undercity" and Q.UndercityData
            or self.chain=="gnomeregan_teleport" and Q.HandbookData.gnomeregan or Q.HandbookData.bag) or Q.HandbookData.professions[self.profession]
        Q.UI:Export(Q.Handbook.SourceLabel(source) .. "\n\n" .. source.source,Q.L.details)
    end)
    f:SetScript("OnHide",function() self.preview:Close();self:SyncTargetButton() end)
    f:SetScript("OnUpdate",function(_,elapsed)
        self.actorElapsed=(self.actorElapsed or 0)+elapsed
        if self.actorElapsed<.2 then return end
        self.actorElapsed=0;self.preview:Refresh();self:SyncTargetButton()
    end)
    f:Hide()
end

function B:Task()
    if not self.frame or not self.frame:IsVisible() or Q.UI.tab~="chains" or not Q.snapshot then return end
    if Q.UI.advanced or Q.UI.settings and Q.UI.settings:IsShown()
        or Q.UI.exportFrame and Q.UI.exportFrame:IsShown() then return end
    return Q.Handbook.Target(self.chain,true)
end

function B:TargetNPC()
    if U.Call(_G.UnitIsDeadOrGhost,"player") then return end
    local task=self:Task()
    local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    if npc then npc.questID=task.id;npc.action=task.guideAction end
    return npc
end

-- As in HintUI, keep the secure control detached so it cannot protect the
-- scrollable menu's parent/anchor tree. Refresh its absolute position out of combat.
function B:SyncTargetButton()
    if U.Call(_G.InCombatLockdown) then return end
    if not self.npcTargetButton then
        local b=Q.Automation.CreateTargetButton(UIParent,self.targetFrameName or "QuestPilotHandbookTargetSquare",function() return self:TargetNPC() end)
        self.npcTargetButton=b;b:Hide();b:SetFrameStrata("FULLSCREEN_DIALOG")
        b.icon=b:CreateTexture(nil,"OVERLAY");b.icon:SetPoint("CENTER");b.icon:SetTexture("Interface\\Icons\\Ability_MeleeDamage")
        b:SetScript("OnEnter",function()
            if not _G.GameTooltip then return end
            GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(U.Text(b.displayedNPC and b.displayedNPC.name or "NPC"))
            GameTooltip:AddLine(Q.L.npcFindHint,1,1,1,true);GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() if _G.GameTooltip then GameTooltip:Hide() end end)
    end
    local b=self.npcTargetButton
    Q.Automation.ConfigureTargetButton(b,self:TargetNPC(),6)
    local left,top=U.Call(self.frame.GetLeft,self.frame),U.Call(self.frame.GetTop,self.frame)
    local scale,parentScale=U.Call(self.frame.GetEffectiveScale,self.frame),U.Call(UIParent.GetEffectiveScale,UIParent)
    local visible=b.displayedNPC~=nil and U.Number(left) and U.Number(top) and U.Number(scale) and scale>0 and U.Number(parentScale) and parentScale>0
    if visible then
        local ratio=scale/parentScale;local x,y=(left+770)*ratio,(top-8)*ratio
        if self.targetX~=x or self.targetY~=y or self.targetScale~=ratio then
            b:ClearAllPoints();b:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
            b:SetSize(32*ratio,28*ratio);b.icon:SetSize(18*ratio,18*ratio)
            self.targetX=x;self.targetY=y;self.targetScale=ratio
        end
        b:SetFrameLevel(self.frame:GetFrameLevel()+5)
    end
    local rule=visible and "[combat] hide; show" or "hide"
    if self.targetRule~=rule then
        local ok=type(_G.RegisterStateDriver)=="function" and pcall(_G.RegisterStateDriver,b,"visibility",rule)
        self.targetRule=ok and rule or nil
        if not ok then b:Hide() end
    end
end

function B:Open(tab)
    if tab~="professions" and Q.state and Q.Handbook.ValidGuide(Q.state.char.activeGuide) then self.chain=Q.state.char.activeGuide end
    Q.MenuUI:Open(tab=="professions" and "professions" or "chains")
end

function B:CycleTrainer(delta)
    if Q.UI.tab=="chains" and self.chain=="timbermaw" then
        local _,gi=Q.Handbook.TimbermawOptions(Q.snapshot)
        Q.state.char.timbermawGoal=(gi-1+delta)%#Q.HandbookData.timbermaw.goals+1
        self:Refresh();Q:RequestPlan("timbermaw-goal");return
    end
    local n=#(self.trainers or {})
    if n>0 then self.trainer=(self.trainer-1+delta)%n+1 end
    self:Refresh()
end

function B:Bag()
    local H,bag,s=Q.Handbook,Q.HandbookData.bag,Q.snapshot
    local progress=H.Progress(s)
    self.heading:SetText(T("Полезные цепочки","Useful quest chains"))
    local icon=U.Call(_G.C_Item and C_Item.GetItemIconByID or _G.GetItemIcon,bag.itemID)
    self.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Bag_10")
    self.note:SetText(T("Отдельное путешествие, а не обязательный крюк в прокачке.\n\nМатерики, опасные зоны и прыжки. Стрелка показывает направление к этапу, не безопасную дорогу.\n\nПрогресс — по журналу и сдаче заданий. Можно остановиться и позже продолжить.",
        "An optional journey, not a mandatory leveling detour.\n\nContinents, hostile areas and jumps. The arrow points to the stage, not a safe road.\n\nProgress follows your journal and real turn-ins. Stop and resume whenever you wish."))
    local lines={"|cFFFFCF55" .. T("Уютный спальный мешок","Cozy Sleeping Bag") .. "|r",
        T("Награда: спальный мешок. Даёт до 3% бонуса к опыту на час: по 1% за каждую минуту отдыха, максимум за три минуты.",
            "Reward: a sleeping bag. Up to 3% bonus XP for one hour: 1% per minute of rest, up to three minutes.")}
    local status={level=T("Начало с 14-го уровня.","Starts at character level 14."),
        faction=T("Фракция неизвестна. Не выбираю за тебя начальную ветку.","Faction unknown: no starting branch selected."),
        done=T("Цепочка завершена. Обычный маршрут доступен.","Chain completed. Your normal route is available.")}
    if progress.status=="next" then
        local step=progress.step
        lines[#lines+1]=T("Сейчас: ","Now: ") .. Q.L[progress.action] .. " — " .. H.QuestName(step,s)
        if progress.uncertain then lines[#lines+1]=T("История недоступна: начальный этап предложен для проверки, не признан невыполненным.",
            "History unavailable: check the starting stage; it is not confirmed incomplete.") end
        lines[#lines+1]=T("Куда: ","Where: ") .. Q.Map:Name(progress.point.mapID)
            .. string.format(" %.1f, %.1f",progress.point.x*100,progress.point.y*100)
        lines[#lines+1]=progress.action=="turnin" and T(step.ru,step.en)
            or T("Взаимодействуй с квестовым объектом и возьми задание. После сдачи не пропусти следующее.",
                "Interact with the quest object and accept the quest. Check for a follow-up after turning in.")
    else lines[#lines+1]=status[progress.status] end
    for i,step in ipairs(progress.sequence or {}) do
        local status=s.completed[step.id] and T("Сдано","Turned in") or s.quests[step.id] and T("В журнале","In your log") or T("Не взято","Not accepted")
        lines[#lines+1]=i .. ". " .. H.QuestName(step,s) .. " - " .. status
    end
    lines[#lines+1]=T("У лагеря можно выполнить необязательное задание: разжечь огонь с помощью выданных дерева и кремня. Для получения мешка это не требуется.",
        "Optional at camp: rekindle the fire using the supplied wood and tinder. It is not required for the bag.")
    self.go:SetText(progress.status=="next" and T("Вести по цепочке","Follow this chain") or status[progress.status])
    self.go:SetShown(progress.status=="next")
    self.prev:Hide(); self.next:Hide(); self.trainerLabel:SetText("")
    return lines
end

function B:Teleport()
    local H,data,s=Q.Handbook,Q.HandbookData.gnomeregan,Q.snapshot
    local progress=H.Progress(s,"gnomeregan_teleport")
    self.heading:SetText(T("Гномреган: телепорт для Орды","Gnomeregan: Horde teleporter"))
    self.icon:SetTexture("Interface\\Icons\\Trade_Engineering")
    self.note:SetText(T("Доступ через Пиратскую Бухту.\n\n«Техновойны» достаточно взять — проходить данж заранее не нужно.\n\nСледующий этап определяется по журналу и сданным заданиям. Стрелка указывает к NPC; корабль описан в инструкции.",
        "Access through Booty Bay.\n\nOnly accept Rig Wars; no dungeon clear is needed first.\n\nThe next step follows your journal and turn-ins. The arrow points to the NPC; the instructions explain the boat trip."))
    local lines={"|cFFFFCF55" .. T("Награда: доступ к телепорту и Гоблинский импульсный повторитель.","Reward: teleporter access and the Goblin Transponder.") .. "|r"}
    if progress.status=="next" then
        local step=progress.step
        lines[#lines+1]=T("Сейчас: ","Now: ") .. Q.L[progress.action] .. " — " .. H.QuestName(step,s)
        lines[#lines+1]=T("Куда: ","Where: ") .. Q.Map:Name(progress.point.mapID)
            .. string.format(" %.1f, %.1f",progress.point.x*100,progress.point.y*100)
        lines[#lines+1]=progress.action=="accept" and step.acceptRU and T(step.acceptRU,step.acceptEN) or T(step.ru,step.en)
        if progress.uncertain then lines[#lines+1]=T("История заданий недоступна: проверь начало у Ногга. Уже взятые этапы будут учтены.",
            "Quest history is unavailable: check the start with Nogg. Accepted stages are still recognized.") end
    elseif progress.status=="done" then
        lines[#lines+1]=T("Цепочка завершена. Можно идти к телепорту у Скути.","Chain completed. You can visit Scooty's teleporter.")
    elseif progress.status=="level" then
        lines[#lines+1]=T("Начинай цепочку с 25-го уровня, взяв «Техновойны» у Ногга.","Start at level 25 by accepting Rig Wars from Nogg.")
    else lines[#lines+1]=T("Эта цепочка доступа предназначена для Орды.","This access chain is for the Horde.") end
    lines[#lines+1]=T("Весь путь:","Full route:")
    for i,step in ipairs(data.quests) do
        local state=s.completed[step.id] and T("Сдано","Turned in") or s.quests[step.id] and T("В журнале","In your log") or T("Не взято","Not accepted")
        lines[#lines+1]=i .. ". " .. H.QuestName(step,s) .. " — " .. state .. "\n"
            .. (step.acceptRU and (T(step.acceptRU,step.acceptEN) .. "\n") or "") .. T(step.ru,step.en)
    end
    lines[#lines+1]=T(data.useRU,data.useEN)
    self.go:SetShown(progress.status=="next" or progress.status=="done")
    self.go:SetText(progress.status=="done" and T("К телепорту у Скути","Go to Scooty's teleporter") or T("Вести по цепочке","Follow this chain"))
    self.prev:Hide();self.next:Hide();self.trainerLabel:SetText("")
    return lines
end

function B:ReputationPoint(point)
    local link="qprep:" .. self.repLinkSession .. ":" .. (#self.repLinkList+1)
    self.repLinkList[#self.repLinkList+1]=link
    self.repLinks[link]=U.Copy(point)
    return "|cFF66DDFF|H" .. link .. "|h[" .. string.format("%.1f, %.1f",point.x*100,point.y*100) .. "]|h|r"
end

function B:TravelReputationPoint(link,mouse)
    if mouse~="LeftButton" and mouse~="RightButton" then return false end
    if not U.Safe(link) or type(link)~="string" or #link>80 or not self.frame or not self.frame:IsVisible()
        or Q.UI.tab~="chains" or self.chain~="timbermaw" or U.Call(_G.InCombatLockdown) then return false end
    local point=self.repLinks and self.repLinks[link]
    if not U.Location(point) then return false end
    local p=Q.Handbook.Progress(Q.snapshot,"timbermaw")
    local key=table.concat({p.campIndex,p.goalIndex,p.status,p.signature or ""},":")
    if key~=self.repLinkState then self:Refresh();return false end
    if point.mapID==1452 and (not U.Number(p.rep) or p.rep < -3000) then return false end
    local task={action="waypoint",location=U.Copy(point),confidence="published",
        title=Q.Map:Name(point.mapID) .. string.format(" %.1f, %.1f",point.x*100,point.y*100)}
    if mouse=="RightButton" then Q.Map:Open(task)
    else
        -- One-off directions do not replace the player's chosen quest activity.
        local ok,reason=Q.PathBridge:Navigate(task,false)
        if not ok then Q:Error(Q.PathBridge:Message(reason));return false end
    end
    return true
end

function B:Timbermaw()
    local H,data,s=Q.Handbook,Q.HandbookData.timbermaw,Q.snapshot
    local p=H.Progress(s,"timbermaw")
    local camp=p.camp
    self.repLinks={};self.repLinkList={};self.repLinkSession=(self.repLinkSession or 0)+1
    self.repLinkState=table.concat({p.campIndex,p.goalIndex,p.status,p.signature or ""},":")
    self.heading:SetText(T("Древобрюхи: репутация","Timbermaw reputation"))
    self.icon:SetTexture("Interface\\Icons\\INV_Misc_MonsterClaw_04")
    self.note:SetText(T("Для прохода в Зимние Ключи достаточно «Неприязни».\n\nНа 55-м удобно начать на юге: мобы 48–50.\n\nСнизу выбери лагерь и цель репутации. Кнопка «Вести» включает маршрут. Глазик показывает текущего NPC; меч помогает выбрать его поблизости.",
        "Unfriendly is enough to pass into Winterspring.\n\nAt level 55, start in the south: level 48–50 mobs.\n\nChoose a camp and reputation goal below. Follow starts navigation. The eye previews the current NPC; the sword targets them nearby."))
    local lines={"|cFFFFCF55" .. T("Цель: ","Goal: ") .. T(p.goal.ru,p.goal.en) .. "|r",H.TimbermawStatus(p)}
    if p.status=="next" then
        local task=H.Target("timbermaw",true)
        lines[#lines+1]="|cFFFFCF55" .. T("Сейчас: ","Now: ") .. H.QuestName(p.step,s) .. "|r\n" .. task.instruction
        lines[#lines+1]=T("Текущая точка: ","Current point: ") .. Q.Map:Name(p.point.mapID)
            .. " " .. self:ReputationPoint(p.point)
        for _,o in ipairs(s.quests[p.step.id] and s.quests[p.step.id].objectives or {}) do
            lines[#lines+1]=(o.finished and "|cFF88CC88" or "|cFFFFCF55") .. U.Text(o.text) .. "|r"
        end
        if p.uncertain then lines[#lines+1]=T("История сдачи заданий пока неизвестна: проверь у NPC, доступно ли начало. Уже взятые задания учитываются.","Turn-in history is unavailable: check the start with the NPC. Accepted quests are recognized.") end
    elseif p.status=="done" then
        lines[#lines+1]=T("Цель достигнута. Для прохода качать дальше не нужно. Если хочешь продолжить ради наград, стрелками внизу выбери следующую цель.","Goal reached. No more grinding is needed for passage. To continue for rewards, select the next goal with the arrows below.")
    elseif p.status=="level" then lines[#lines+1]=T("Эти начальные задания доступны с 45-го уровня.","These introductory quests start at level 45.")
    elseif p.status=="tunnel" then lines[#lines+1]=T("Через туннель пока ведут враждебные Древобрюхи. Выбери юг или север Осквернённого леса и добей «Неприязнь» перед переходом в Зимние Ключи.","Timbermaw in the tunnel are still hostile. Choose a Felwood camp and reach Unfriendly before crossing to Winterspring.") end
    lines[#lines+1]="|cFFFFCF55" .. T("Как добраться в выбранный лагерь","Getting to the selected camp") .. "|r\n" .. T(camp.travelRU,camp.travelEN)
    lines[#lines+1]=T("Координаты: ЛКМ — маршрут, ПКМ — карта.\nNPC: ","Coordinates: left-click for directions, right-click for map.\nNPC: ")
        .. T(camp.giver.npcNames.ruRU,camp.giver.npcNames.enUS) .. " — " .. self:ReputationPoint(camp.giver)
    lines[#lines+1]=T("Порядок действий: возьми начальный квест у NPC → убей нужных фурболгов → сдай квест → собирай перья или бусы → сдавай пачками по 5 тому же NPC. Начальный квест открывает повторяемую сдачу. Перья: с 45-го уровня; бусы: с 50-го.",
        "Order: accept the introductory quest → kill the required furbolgs → turn in → collect feathers or beads → deliver batches of 5 to the same NPC. The introductory quest unlocks repeatable turn-ins. Feathers: level 45; beads: level 50.")
    lines[#lines+1]="|cFFFFCF55" .. T("Кого бить в этом лагере","Creatures in this camp") .. "|r"
    for _,mob in ipairs(camp.mobs) do lines[#lines+1]=T(mob.npcNames.ruRU,mob.npcNames.enUS) .. " — " .. self:ReputationPoint(mob) end
    lines[#lines+1]=T("Не бей Древобрюхов внутри туннеля. Для прохода после «Неприязни»: Нафиэн, Осквернённый лес ",
        "Do not attack Timbermaw inside the tunnel. After reaching Unfriendly, pass from Nafien in Felwood ")
        .. self:ReputationPoint(data.camps[2].giver) .. T(" → выход в Зимние Ключи, Сальфа "," → Winterspring exit, Salfa ") .. self:ReputationPoint(data.camps[3].giver)
    lines[#lines+1]="|cFFFFCF55" .. T("Если качаешь дальше","Continuing reputation") .. "|r\n"
        .. T("Обычные убийства дают репутацию до «Почтения»; перья и бусы — до «Превознесения». Для долгой прокачки выгодно приберечь сдачи на последний отрезок. Здесь маршрут предлагает сдачу, как только собраны 5: можешь пропустить её и продолжить фарм.",
            "Ordinary kills grant reputation up to Revered; feathers/beads work through Exalted. Saving turn-ins for the final stretch can help. This route offers a turn-in at 5 items; you may ignore it and keep farming.")
    lines[#lines+1]=T("С «Равнодушия» можно отнести Кернде ритуальные тотемы Мертвого Леса / Зимней Спячки, если они выпали. С «Превознесения» у Горна Одноглаза открывается «Корень всех зол»: Зандивиус, элита 62-го уровня, лучше с группой.",
        "At Neutral, bring any looted Deadwood / Winterfall Ritual Totems to Kernda. At Exalted, Gorn One Eye offers The Root of All Evil: Xandivious is a level 62 elite, best tackled with a group.")
    self.go:SetShown(p.status=="next");self.go:SetText(T("Вести до выбранной репутации","Follow to reputation goal"))
    self.camp:Show();self.camp:SetText(T("Лагерь ","Camp ") .. p.campIndex .. "/3: "
        .. T(({"юг леса","север леса","Зимние Ключи"})[p.campIndex],({"south Felwood","north Felwood","Winterspring"})[p.campIndex]))
    self.prev:Show();self.next:Show();self.trainerLabel:SetText(T("Цель: ","Goal: ") .. T(p.goal.ru,p.goal.en))
    self.repMap:SetShown(p.status=="next")
    return lines
end

function B:Undercity()
    local R,s=Q.Undercity,Q.snapshot
    local progress=R.Current(s,false)
    local mode=Q.UndercityData.modes[progress.mode]
    self.heading:SetText(T("Охотник: Подгород 29–60","Hunter: Undercity 29–60"))
    self.icon:SetTexture("Interface\\Icons\\Ability_Mount_Undeadhorse")
    self.note:SetHeight(116)
    self.note:SetText(T("Режим меняет просмотр; «Начать маршрут» включает его.\n\nФильтр опыта сразу меняет и текущий маршрут Подгорода. Для добора всей репутации выбери «все квесты».",
        "Mode changes the preview; Start route activates it.\n\nThe XP filter also updates the active Undercity route immediately. Choose all quests to collect every reputation reward."))
    local lines={"|cFFFFCF55"..T(mode.ru,mode.en).."|r",R.Status(progress)}
    if progress.mode~=4 then
        lines[#lines+1]=progress.xpFilter
            and T("Фильтр по уровню: задания от ","Level filter: quests from level ")..math.max(1,s.level-5)
                ..T(". Более слабые скрыты, кроме нужных предквестов и готовых к сдаче. Неизвестный уровень не скрывается. Это отбор по уровню, не расчёт точного опыта.",
                    ". Lower-level quests are hidden except needed prerequisites and completed turn-ins. Unknown levels remain visible. This filters levels, not exact XP rewards.")
            or T("Все квесты: включая серые задания ради репутации.","All quests: includes grey quests for reputation.")
        if progress.filtered>0 then lines[#lines+1]=T("Скрыто слабых заданий: ","Low-level quests hidden: ")..progress.filtered end
    end
    local messages={faction=T("Маршрут предназначен для Орды.","This route is for the Horde."),
        class=T("Маршрут рассчитан на охотника.","This route is designed for hunters."),
        level=T("Начало с 29-го уровня.","Starts at level 29."),
        provider=T("Для заданий, NPC и координат включи QuestieDB и перезапусти клиент.","Enable QuestieDB and restart the client for quests, NPCs and coordinates."),
        instance=T("Продолжи после выхода из подземелья. Для групповых заданий выбери отдельный режим.","Resume outside the instance. Use the separate mode for group quests."),
        done=T("Превознесение достигнуто. Можно переходить к покупке скакуна нежити.","Exalted reached. You can proceed to obtain an undead mount."),
        clothLevel=T("Следующее пожертвование требует уровня ","The next donation requires level ")..tostring(progress.cloth and progress.cloth.min or 50)..".",
        blocked=T("Пожертвование пока недоступно: проверь предыдущее, исключения и историю заданий.","Donation is unavailable: check earlier donations, exclusions and quest history."),
        missing=T("Точная точка NPC не найдена в базе. Не ставлю приблизительную метку.","The NPC's exact location is missing from the database."),
        waiting=T("Подходящих заданий выбранного режима сейчас нет. Для опыта выбери режим «Прокачка 29–60» или другие зоны Орды. Для добора репутации можно включить все квесты. Проверь также отложенные задания и историю сдач.",
            "No suitable quests are available in this mode. For XP choose Leveling 29–60 or other Horde zones. To catch up on reputation you can enable all quests. Also check deferred quests and completion history.")}
    if progress.status=="next" then
        lines[#lines+1]="|cFFFFCF55"..T("Сейчас: ","Now: ")..(Q.L[progress.action] or progress.action).." — "..U.Text(progress.task.title).."|r"
        if progress.chapter then lines[#lines+1]=T(progress.chapter.ruHint,progress.chapter.enHint) end
        local task=R.Target(true)
        local detail=task and Q.Guide.Step(task,s,Q.knowledge,Q.state.char.preferences)
        if detail and detail.instruction then lines[#lines+1]=detail.instruction end
        if detail and detail.destination then lines[#lines+1]=detail.destination end
    else lines[#lines+1]=messages[progress.status] or messages.waiting end
    if progress.mode~=4 then
        lines[#lines+1]=T("Сдано в выбранном маршруте: ","Completed in this route: ")..progress.completed.." / "..progress.total
        if progress.nextLevel then lines[#lines+1]=T("Ближайшая рекомендуемая веха: уровень ","Next recommended milestone: level ")..progress.nextLevel.."." end
        lines[#lines+1]="|cFFFFCF55"..T("Куда ведёт маршрут","Route overview").."|r"
        for _,chapter in ipairs(Q.UndercityData.chapters) do
            if progress.mode==3 and chapter.group or progress.mode==2 and chapter.early or progress.mode==1 and not chapter.group then
                lines[#lines+1]=chapter.min.."+: "..T(chapter.ru,chapter.en)
            end
        end
        lines[#lines+1]=T("Серые задания сохраняют полную репутацию. Дополнительный опыт между цепочками набирай в подходящих зонах Орды. Групповые задания включаются отдельно. Сданные задания и недоступные предквесты не предлагаются повторно.",
            "Grey quests retain full reputation. Fill leveling gaps with suitable Horde zones. Group quests use a separate mode. Completed quests and unavailable prerequisites are not offered again.")
    else
        lines[#lines+1]=T("Разовые пожертвования: 60 шерсти → 60 шёлка → 60 магической ткани → 60 рунической ткани. Затем по 20 рунической за 50 репутации с 50-го уровня. «Дипломат» 5/5 повышает награду до 55.",
            "Initial donations: 60 Wool → 60 Silk → 60 Mageweave → 60 Runecloth. Then 20 Runecloth for 50 reputation from level 50. Diplomat 5/5 raises this to 55.")
        if progress.remainingRep then lines[#lines+1]=T("С «Дипломатом» 5/5: ","With Diplomat 5/5: ")..math.ceil(progress.remainingRep/55)*20
            ..T(" ткани до вычета будущих наград. Это расчёт, а не список для немедленной покупки."," Runecloth before future rewards. This is a calculation, not an immediate shopping list.") end
    end
    self.go:SetShown(progress.status=="next");self.go:SetText(T("Начать маршрут Подгорода","Start Undercity route"))
    self.camp:Show();self.camp:SetText(T("Режим: ","Mode: ")..T(mode.ru,mode.en))
    self.ucXP:SetShown(progress.mode~=4)
    self.ucXP:SetText(R.FilterEnabled() and T("Опыт: по уровню","XP: level-appropriate") or T("Опыт: все квесты","XP: all quests"))
    self.prev:Hide();self.next:Hide();self.trainerLabel:SetText("")
    self.ucDefer:SetShown(progress.status=="next")
    return lines
end

function B:Chains()
    if not Q.Handbook.ValidGuide(self.chain) or self.chain=="gnomeregan_teleport" and Q.snapshot.faction~="Horde" then self.chain="sleeping_bag" end
    self.cards[1]:SetText((self.chain=="sleeping_bag" and "> " or "") .. T("Спальный мешок - с 14 ур.","Sleeping bag - level 14+"))
    self.cards[1]:SetScript("OnClick",function() self.chain="sleeping_bag";self:Refresh() end)
    self.cards[2]:SetShown(Q.snapshot.faction=="Horde")
    self.cards[2]:SetText(T("Ониксия: доступ — с 55 ур.","Onyxia attunement — level 55+"))
    self.cards[2]:SetScript("OnClick",function() Q.MenuUI:Open("dungeons","onyxia") end)
    self.cards[3]:SetShown(Q.snapshot.faction=="Horde")
    self.cards[3]:SetText((self.chain=="gnomeregan_teleport" and "> " or "") .. T("Гномреган: телепорт","Gnomeregan teleporter"))
    self.cards[3]:SetScript("OnClick",function() self.chain="gnomeregan_teleport";self:Refresh() end)
    self.cards[4]:Show();self.cards[4]:SetText((self.chain=="timbermaw" and "> " or "") .. T("Древобрюхи: репутация","Timbermaw reputation"))
    self.cards[4]:SetScript("OnClick",function() self.chain="timbermaw";self:Refresh() end)
    self.cards[5]:Show();self.cards[5]:SetText(Q.Locale.Translate("Хиджал: квесты и цепочки"))
    self.cards[5]:SetScript("OnClick",function() Q.HyjalUI:Open() end)
    self.cards[6]:SetShown(Q.snapshot.faction=="Horde" and Q.snapshot.classID==3)
    self.cards[6]:SetText((self.chain=="undercity" and "> " or "")..T("Охотник: Подгород 29–60","Hunter: Undercity 29–60"))
    self.cards[6]:SetScript("OnClick",function() self.chain="undercity";self:Refresh() end)
    if self.chain=="undercity" then return self:Undercity() end
    if self.chain=="timbermaw" then return self:Timbermaw() end
    return self.chain=="gnomeregan_teleport" and self:Teleport() or self:Bag()
end

function B:Profession()
    local data=Q.HandbookData.professions[self.profession]
    local s=Q.snapshot
    self.heading:SetText(T("Профессии - первые справочники","Professions - starter handbooks"))
    for i,b in ipairs(self.cards) do
        local prof=Q.HandbookData.professions[i]
        b:SetShown(prof~=nil)
        if prof then
            local index=i
            b:SetScript("OnClick",function() self.profession=index;self.trainer=1;self:Refresh() end)
            b:SetText((i==self.profession and "> " or "") .. T(prof.ru,prof.en))
        end
    end
    self.icon:SetTexture(data.icon)
    self.note:SetText(T("Пока: травничество и первая помощь.\n\nРазделы прокачки 1–300 в источниках ещё не готовы. Другие профессии и подробные маршруты добавим после проверки данных.\n\nЭто памятка: профессия не изучается и покупки не совершаются автоматически.",
        "Currently: Herbalism and First Aid.\n\nThe sources' 1–300 leveling sections are not ready. Other professions and detailed routes will follow reviewed data.\n\nThis handbook never learns skills or makes purchases automatically."))
    local skill=s.professions and s.professions[data.skillID]
    local rank=skill and string.format("%d / %d",skill.rank,skill.max) or T("неизвестен / не считан","unknown / not reported")
    local lines={"|cFFFFCF55" .. T(data.ru,data.en) .. "|r",T("Твой навык: ","Your skill: ") .. rank,
        T(data.ruText,data.enText)}
    if skill and skill.rank>=skill.max then
        lines[#lines+1]=T("Достигнут текущий предел навыка. Проверь следующий ранг у учителя или в описании выше.",
            "You reached your current skill cap. Check the next rank with a trainer or in the notes above.")
    end
    lines[#lines+1]=T("Затраты: подтверждённых цен и списка материалов на всю прокачку пока нет. Проверяй стоимость обучения у учителя; цены аукциона зависят от сервера. Не закупай материалы на 1–300 по старому Classic-гайду без проверки рецептов.",
        "Costs: no verified full-leveling bill or material list yet. Check training costs with the trainer; auction prices are realm-specific. Verify recipes before buying a Classic guide's 1–300 shopping list.")
    self.trainers=Q.Handbook.Trainers(data,s)
    self.trainer=math.max(1,math.min(self.trainer,#self.trainers))
    local trainer=self.trainers[self.trainer]
    if trainer then
        lines[#lines+1]=T("Выбранный учитель: ","Selected trainer: ") .. trainer.name .. "\n" .. Q.Map:Name(trainer.mapID)
            .. string.format(" %.1f, %.1f",trainer.x*100,trainer.y*100)
        lines[#lines+1]=T("Список неполный; сначала учителя текущей зоны. Стрелка — направление, не межконтинентальный маршрут.",
            "Partial list; current-zone trainers first. The arrow gives a direction, not an intercontinental itinerary.")
    end
    self.go:Show(); self.go:SetText(T("Идти к этому учителю","Go to this trainer"))
    self.prev:Show(); self.next:Show(); self.trainerLabel:SetText(T("Учитель ","Trainer ") .. self.trainer .. " / " .. #self.trainers)
    return lines
end

function B:Refresh()
    self:Build(Q.UI.frame)
    if Q.HyjalUI then
        Q.HyjalUI:Refresh()
        if Q.HyjalUI:Visible() then self.frame:Hide();return end
    end
    local visible=Q.UI.tab=="chains" or Q.UI.tab=="professions"
    self.frame:SetShown(visible)
    if not visible then self.preview:Close();self:SyncTargetButton();return end
    local page=Q.UI.tab .. ":" .. (Q.UI.tab=="chains" and self.chain or self.profession)
    if self.page~=page then U.Call(self.scroll.SetVerticalScroll,self.scroll,0); self.page=page end
    self.cards[1]:Show()
    self.camp:Hide();self.repMap:Hide();self.ucDefer:Hide();self.ucXP:Hide()
    self.note:ClearAllPoints();self.note:SetPoint("TOPLEFT",12,Q.UI.tab=="chains" and -264 or -180)
    self.note:SetSize(229,Q.UI.tab=="chains" and 150 or 230)
    local lines=Q.UI.tab=="chains" and self:Chains() or self:Profession()
    self.details:SetText(table.concat(lines,"\n\n"))
    self.body:SetHeight(math.max(327,self.details:GetStringHeight()+16))
    local timbermaw=Q.UI.tab=="chains" and self.chain=="timbermaw"
    self.stop:ClearAllPoints();self.stop:SetPoint("TOPLEFT",timbermaw and 689 or 545,-391)
    self.stop:SetWidth(timbermaw and 135 or 279)
    self.stop:SetShown(Q.Waypoints.Target()~=nil or Q.Handbook.ValidGuide(Q.state.char.activeGuide))
    self.preview:Refresh();self:SyncTargetButton()
end
