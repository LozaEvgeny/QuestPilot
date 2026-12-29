local _, Q = ...
local U,A=Q.Util,{}
Q.Automation=A

-- Names enter a macro interpreter: reject controls, conditional syntax, slash
-- commands and WoW markup, rather than trying to escape them as display text.
local markerButtons={QuestPilotTargetSquare=true,QuestPilotHintTargetSkull=true,QuestPilotHandbookTargetSquare=true,QuestPilotHyjalTargetSquare=true,QuestPilotBiSTargetSquare=true,QuestPilotDungeonBiSTarget=true,QuestPilotClassTargetSquare=true,QuestPilotEquipmentTargetSquare=true,QuestPilotFarmTargetSquare=true}
function A.TargetMacro(name,markerButton)
    markerButton=markerButton or "QuestPilotTargetSquare"
    if not markerButtons[markerButton] then return end
    if not U.Safe(name) or type(name)~="string" or #name==0 or #name>160
        or name:find("[%z\1-\31\127%[%]/;|\\]") or not name:find("[^ ]") then return end
    return "/stopmacro [combat]\n/cleartarget\n/targetexact " .. name
        .. "\n/stopmacro [noexists]\n/click "..markerButton.." LeftButton"
end

local function sameNPC(a,b)
    return a and b and a.id==b.id and a.name==b.name and a.questID==b.questID and a.action==b.action and a.farmID==b.farmID
end

-- One hardware click: exact-name targeting followed by the native marking
-- action. Revalidate the quest and resulting NPC ID at both dispatch points.
function A.CreateTargetButton(parent,markerName,resolve)
    assert(markerButtons[markerName],"Unknown target marker button")
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate,SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp","AnyDown");b:SetAttribute("useOnKeyDown",false)
    local mark=CreateFrame("Button",markerName,parent,"SecureActionButtonTemplate")
    b.targetMarker=mark;b.markerName=markerName
    mark:RegisterForClicks("LeftButtonUp");mark:SetAttribute("useOnKeyDown",false)
    mark:SetAttribute("unit","target");mark:SetAttribute("action","set-unmarked");mark:Hide()
    b:SetScript("PreClick",function(_,mouse,down)
        if down or U.Call(_G.InCombatLockdown) then return end
        b.clickExpected=nil;b:SetAttribute("type",nil);b:SetAttribute("macrotext",nil);mark:SetAttribute("type",nil)
        local npc=mouse=="LeftButton" and b:IsVisible() and resolve()
        local macro=npc and A.TargetMacro(npc.name,markerName)
        if sameNPC(npc,b.displayedNPC) and macro then
            b.clickExpected=npc;b:SetAttribute("type","macro");b:SetAttribute("macrotext",macro)
        end
    end)
    mark:SetScript("PreClick",function(_,mouse,down)
        if down or U.Call(_G.InCombatLockdown) then return end
        mark:SetAttribute("type",nil)
        local expected=b.clickExpected
        if mouse~="LeftButton" or not expected or not b:IsVisible() then return end
        if sameNPC(resolve(),expected) and not A.MarkPermission(expected,"target") then mark:SetAttribute("type","raidtarget") end
    end)
    b:SetScript("PostClick",function(_,mouse,down)
        if down or U.Call(_G.InCombatLockdown) then return end
        local expected=b.clickExpected
        b.clickExpected=nil;mark:SetAttribute("type",nil)
        if expected and sameNPC(resolve(),expected) then
            local message=A.MarkPermission(expected,"target")
            if message and message~=Q.L.npcMarked and _G.DEFAULT_CHAT_FRAME then
                DEFAULT_CHAT_FRAME:AddMessage("QuestPilot: "..U.Text(expected.name)..": "..message)
            end
        end
    end)
    return b,mark
end

function A.ConfigureTargetButton(button,npc,marker)
    if U.Call(_G.InCombatLockdown) then return end
    local macro=npc and A.TargetMacro(npc.name,button.markerName)
    button.displayedNPC=macro and U.Copy(npc) or nil;button.clickExpected=nil
    button:SetAttribute("type",macro and "macro" or nil);button:SetAttribute("macrotext",macro)
    button.targetMarker:SetAttribute("type",nil)
    button.targetMarker:SetAttribute("marker",marker==8 and 8 or 6)
end

local function npcUnit(unit)
    if not U.Safe(unit) or type(unit)~="string" then return false end
    if unit=="target" or unit=="npc" or unit=="mouseover" then return true end
    local number=tonumber(unit:match("^nameplate(%d+)$"))
    return number and number>=1 and number<=80 and unit=="nameplate" .. number or false
end

-- Read only the client-exposed nearby units. Never target or mark from a timer.
function A.FindNPC(npc)
    if not npc or not U.ID(npc.id) then return end
    local function matches(unit)
        return Q.Nameplates.NPC(U.Call(_G.UnitGUID,unit))==npc.id
    end
    -- Interacting does not necessarily select a target. The dialogue NPC is a
    -- separate native unit, available even with friendly nameplates disabled.
    for _,unit in ipairs({"target","npc","mouseover"}) do if matches(unit) then return unit end end
    for index=1,80 do
        local unit="nameplate" .. index
        if matches(unit) then return unit end
    end
end

function A.MarkPermission(npc,unit)
    unit=unit or "target"
    if U.Call(_G.InCombatLockdown) then return Q.L.combat end
    if type(_G.GetRaidTargetIndex)~="function" then return Q.L.npcMarkDenied end
    if not npc or not U.ID(npc.id) or not npcUnit(unit)
        or Q.Nameplates.NPC(U.Call(_G.UnitGUID,unit))~=npc.id then return Q.L.npcNotFound end
    local mark=U.Call(_G.GetRaidTargetIndex,unit)
    if not U.Safe(mark) then return Q.L.npcMarkDenied end
    if U.Number(mark) and mark>0 then return Q.L.npcMarked end
    local grouped=U.Call(_G.IsInGroup)
    if not U.Safe(grouped) or type(grouped)~="boolean" then return Q.L.npcMarkDenied end
    if grouped then
        local raid=U.Call(_G.IsInRaid)
        if not U.Safe(raid) or type(raid)~="boolean" then return Q.L.npcMarkDenied end
        local leader,assistant=U.Call(_G.UnitIsGroupLeader,"player"),U.Call(_G.UnitIsGroupAssistant,"player")
        if raid and not (U.Safe(leader) and leader==true or U.Safe(assistant) and assistant==true) then return Q.L.npcMarkDenied end
    end
    -- Actual marking belongs to the secure hardware-click action. Forever's
    -- native set-unmarked action rechecks the mark before applying it.
end

function A.Allowed(action,id,preferences,plan,fact,context)
    if not U.ID(id) or not plan or context.combat or context.modifier then return false end
    if preferences.excluded[id] or preferences.deferred[id] then return false end
    if action=="accept" then
        if not preferences.autoAccept or not context.offered then return false end
        -- A complete reviewed eligibility record is required for automatically selecting a branch.
        if not fact or not fact.safeAccept or fact.confidence~="verified" or fact.build~=context.build then return false end
        if fact.exclusive and #fact.exclusive>0 then return false end
    elseif action=="turnin" then
        if not preferences.autoTurnin or not context.complete or context.choices~=0 or context.costs~=0 then return false end
        if not fact or not fact.safeTurnin or fact.confidence~="verified" or fact.build~=context.build then return false end
    else return false end
    for _,task in ipairs(plan.actions) do if task.id==id and task.action==action then return true end end
    return false
end

function A:OnEvent(event)
    if not Q.state or not Q.snapshot then return end
    local id=U.Call(_G.GetQuestID)
    local context={combat=U.Call(_G.InCombatLockdown),modifier=U.Call(_G.IsShiftKeyDown) or U.Call(_G.IsControlKeyDown) or U.Call(_G.IsAltKeyDown),
        offered=event=="QUEST_DETAIL",complete=U.Call(_G.IsQuestCompletable),choices=U.Call(_G.GetNumQuestChoices),
        costs=U.Call(_G.GetQuestMoneyToGet),build=Q.snapshot.build}
    local action=event=="QUEST_DETAIL" and "accept" or event=="QUEST_COMPLETE" and "turnin"
    local plan=Q.plan
    if Q.Activity:Get()~="leveling" or Q.state.char.journey or Q.Waypoints.Target() then
        local current=Q:CurrentTask();plan={actions=current and {current} or {}}
    end
    if action and A.Allowed(action,id,Q.state.char.preferences,plan,Q.knowledge:Get(id),context) then
        self.last=self.last or {}
        local key=action .. id
        if self.last[key] and U.Now()-self.last[key]<2 then return end
        self.last[key]=U.Now()
        if action=="accept" then U.Call(_G.AcceptQuest) else U.Call(_G.GetQuestReward,0) end
    end
end
