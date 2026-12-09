local _,Q=...
local U,V=Q.Util,{rows={}}
Q.PartySyncUI=V
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function label(parent,x,y,w,h,size)
    local t=parent:CreateFontString(nil,"OVERLAY",size or "GameFontHighlight")
    t:SetPoint("TOPLEFT",x,y);t:SetSize(w,h);t:SetJustifyH("LEFT");t:SetJustifyV("TOP");return t
end
local function button(parent,x,y,w,text,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate");b:SetPoint("TOPLEFT",x,y);b:SetSize(w,30)
    b:SetText(text);b:SetScript("OnClick",fn);return b
end
local descriptions={
    off={"Совместный режим выключен.","Party sync is off."},
    leader={"Ты ведущий. Выбери принятый квест на карте или в QuestPilot. Друг должен выбрать тебя в этом окне.","You are leading. Select an accepted quest on the map or in QuestPilot. Your friend must choose you in this window."},
    waiting={"Ожидаем ведущего. У него должен быть включён режим «Вести группу».","Waiting for the leader. They must enable Lead party."},
    following={"Выбор квеста синхронизирован. Маршрут и сдача следуют твоему собственному прогрессу.","Quest selection is synced. Routing and turn-in follow your own progress."},
    missing={"У тебя нет выбранного квеста. Возьми его, затем нажми «Обновить».","You do not have this quest. Accept it, then click Refresh."},
    done={"Ты уже сдал выбранный квест. Ожидаем следующего задания ведущего.","You have already turned in this quest. Waiting for the leader's next selection."},
    busy={"Синхронизация ждёт режима «Прокачка» вне подземелья. Текущий специальный маршрут сохраняется.","Sync is waiting for Leveling mode outside instances. Your current special route is preserved."},
    combat={"Сейчас идёт бой. Свежий выбор ведущего применится после боя.","In combat. The leader's recent selection will apply after combat."},
    paused={"Этот квест у тебя отложен или исключён. Верни его в маршрут, затем нажми «Обновить».","You deferred or excluded this quest. Restore it, then click Refresh."},
    failed={"Не удалось включить выбранный квест. Проверь его состояние в журнале.","Could not follow this quest. Check its state in your quest log."},
    idle={"Ведущий пока не выбрал принятый квест для совместной прокачки.","The leader has not selected an accepted quest for shared leveling yet."},
    mismatch={"Версии QuestPilot различаются. Установите одинаковое обновление и включите совместный режим заново.","QuestPilot versions differ. Install the same update and enable party sync again."},
    unavailable={"Обмен сообщениями аддона недоступен в этом клиенте.","Addon messaging is unavailable in this client."},
    nogroup={"Сначала вступите в одну обычную группу. Рейды не поддерживаются.","Join the same normal party first. Raids are not supported."},
    leader_left={"Синхронизация отключена: группа распущена или ведущий вышел из неё.","Sync stopped: the party disbanded or the leader left."},
    leader_off={"Ведущий отключил синхронизацию. Текущий квест остаётся выбранным.","The leader stopped sync. Your current quest remains selected."},
    manual={"Ты изменил или остановил маршрут вручную — следование за другом отключено.","You changed or stopped your route manually, so following your friend has stopped."},
    send_error={"Клиент не отправил сообщение. Проверь соединение и нажми «Обновить».","The client could not send the message. Check the connection and click Refresh."},
    no_reply={"Нет ответа. Проверьте одинаковую версию аддона и включённый режим ведущего.","No reply. Check that both players have the same addon version and the leader has enabled sync."},
    offline={"Ведущий не в сети. Твой текущий маршрут сохраняется.","The leader is offline. Your current route is preserved."},
}
function V:Status(code)
    local words=descriptions[code] or descriptions.off;return T(words[1],words[2])
end
function V:Build()
    if self.frame then return end
    local f=CreateFrame("Frame","QuestPilotPartySync",UIParent,_G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    self.frame=f;f:SetSize(620,500);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true);f:EnableMouse(true)
    Q.JournalTheme.Panel(f)
    label(f,20,-18,540,28,"GameFontNormalLarge"):SetText(T("Вместе — синхронизация квестов","Together — quest sync"))
    button(f,568,-12,32,"×",function()f:Hide()end)
    label(f,20,-56,580,40):SetText(T("Вступите в одну группу. Один включает «Вести группу», второй выбирает его имя ниже.","Join the same party. One player chooses Lead party; the other selects their name below."))
    self.lead=button(f,20,-108,280,T("Вести группу","Lead party"),function()Q.PartySync:SetLead();self:Refresh()end)
    button(f,310,-108,290,T("Отключить синхронизацию","Stop sync"),function()Q.PartySync:Stop();self:Refresh()end)
    self.role=label(f,20,-151,580,28,"GameFontNormal")
    for i=1,4 do
        local b=button(f,20,-190-(i-1)*38,580,"",function()
            local row=self.rows[i].member
            if row then Q.PartySync:SetFollow(row.guid);self:Refresh() end
        end)
        self.rows[i]=b
    end
    self.empty=label(f,20,-194,580,80)
    self.status=label(f,20,-350,580,65)
    self.quest=label(f,20,-416,440,34,"GameFontHighlightSmall")
    button(f,470,-423,130,T("Обновить","Refresh"),function()
        Q.PartySync.lastAck=nil;Q.PartySync:Request();self:Refresh()
    end)
    label(f,20,-466,580,23,"GameFontHighlightSmall"):SetText(T("Только прокачка. После перезапуска игры включите роли снова.","Leveling only. Enable your roles again after restarting or reloading."))
    f:SetScript("OnUpdate",function(_,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed
        if self.elapsed>=.5 then self.elapsed=0;self:Refresh() end
    end)
    if _G.UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="QuestPilotPartySync" end
    f:Hide()
end
function V:Open() self:Build();self.frame:Show();self:Refresh() end
function V:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    local sync=Q.PartySync
    local role=sync.role=="lead" and T("Ведущий","Leading") or sync.role=="follow" and (T("Следую за: ","Following: ")..U.Text(sync.leader.name)) or T("Выключено","Off")
    self.role:SetText(role)
    local members=sync:Members();self.empty:SetShown(#members==0);self.empty:SetText(self:Status("nogroup"))
    for i,b in ipairs(self.rows) do
        local member=members[i];b.member=member;b:SetShown(member~=nil)
        if member then
            local peer=sync.peers[member.guid]
            local code=peer and peer.status
            local status=not member.online and T("не в сети","offline") or code=="following" and T("квест выбран","quest selected")
                or code=="missing" and T("нет квеста","quest missing") or code=="done" and T("уже сдал","already done")
                or code=="combat" and T("в бою","in combat") or code=="busy" and T("другой режим","other mode")
                or code=="paused" and T("отложено","deferred") or code=="mismatch" and T("другая версия","different version")
                or peer and T("ждём ответа","waiting") or ""
            b:SetText(T("Следовать: ","Follow: ")..U.Text(member.destination)..(status~="" and "  ·  "..status or ""))
            if member.online and not U.Call(_G.InCombatLockdown) then b:Enable() else b:Disable() end
        end
    end
    self.status:SetText(self:Status(sync.status))
    local id=sync.received and sync.received.id or sync.role=="lead" and sync.quest
    self.quest:SetText(U.ID(id) and (T("Квест: ","Quest: ")..U.Text(Q.knowledge:Name(id,Q.snapshot)).." (#"..id..")") or "")
end
function V:Notice()
    local sync=Q.PartySync
    local important={missing=true,done=true,mismatch=true,leader_left=true,leader_off=true,manual=true,send_error=true,no_reply=true,paused=true}
    local key=sync.status..":"..tostring(sync.received and sync.received.id)
    if self.noticeKey~=key then
        self.noticeKey=key
        if important[sync.status] then
            if not self.notice then
                local b=CreateFrame("Button",nil,UIParent);self.notice=b;b:SetSize(560,70);b:SetPoint("TOP",UIParent,"TOP",0,-145)
                b:SetFrameStrata("DIALOG");Q.JournalTheme.Panel(b)
                b.text=label(b,14,-10,532,52)
                b:SetScript("OnClick",function()b:Hide();self:Open()end)
            end
            self.notice.text:SetText("QuestPilot: "..self:Status(sync.status));self.notice:Show();self.noticeUntil=U.Now()+10
        elseif self.notice then self.notice:Hide() end
    end
    if self.notice and U.Now()>=(self.noticeUntil or 0) then self.notice:Hide() end
end
