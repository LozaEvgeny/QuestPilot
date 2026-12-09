local _,Q=...
local U,N=Q.Util,{units={},marks={},targets={}}
Q.Nameplates=N
local ringOpacity={.95,.38,.13}

local function plain(value)
    if not U.Safe(value) or type(value)~="string" then return "" end
    -- Lua 5.1's locale-dependent %s can match UTF-8 continuation bytes on Windows.
    return (value:gsub("[%z\1-\31]"," "):gsub(" +"," "):match("^ *(.-) *$"))
end

-- Clip whole UTF-8 characters before escaping WoW markup; keep the counter intact.
local function short(value,limit)
    local chars={}
    for c in plain(value):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        chars[#chars+1]=c
        if #chars>limit then chars[limit]="…"; chars[limit+1]=nil; break end
    end
    return U.Text(table.concat(chars))
end

local function count(a,b)
    if U.Number(a) and U.Number(b) and a>=0 and b>0 and a<=b and b<=99999
        and a==math.floor(a) and b==math.floor(b) then return string.format("%d/%d",a,b) end
end

function N.Caption(target)
    if target.action=="turnin" or target.action=="accept" then
        return Q.L[target.action],short(target.title,28)
    end
    local objective=target.objective
    local name=plain(objective and objective.text)
    local progress=objective and count(objective.numFulfilled,objective.numRequired)
    local stem,a,b=name:match("^(.-) *:? *(%d+) */ *(%d+) *$")
    if a and count(tonumber(a),tonumber(b)) then
        progress=progress or count(tonumber(a),tonumber(b))
        name=stem:gsub(" *: *$","")
    end
    if name=="" then name=plain(target.targetName) end
    local action=target.action=="tame" and Q.Handbook.Text("Приручить","Tame")
        or target.action=="resurrect" and Q.Handbook.Text("Воскресить","Resurrect")
        or target.action=="heal" and Q.Handbook.Text("Исцелить","Heal")
        or target.action=="protect" and Q.Handbook.Text("Защищать","Protect")
        or target.action=="watch" and Q.Handbook.Text("Дождаться","Wait")
        or Q.L[target.action=="interact" and "markInteract" or target.action=="loot" and "markObtain" or "markDefeat"]
    -- A monster's name is already on its plate. Items need their own name.
    local label=action
    if target.action=="loot" or target.action=="interact" then
        if name~="" then
            local budget=target.action=="interact" and 19 or 22
            label=action .. ": " .. short(name,budget-(progress and #progress or 0))
        elseif target.action=="loot" then label=Q.L.markQuestLoot end
    end
    if progress then label=label .. " · " .. progress end
    return label,target.current and short(target.title,28) or ""
end

-- TargetState can prove that ALL goals of a type are unfinished without linking
-- one particular goal. A counter needs the stronger, unique binding below.
function N.BoundObjective(knowledge,log,group,row,rows,questID)
    if group==1 then
        local objective,note=knowledge:TamingObjective(questID,log)
        if objective and row[1]==note.npcID then return objective end
    end
    local kind=group==1 and "monster" or "item"
    local entity=group==1 and "Npc" or "Item"
    local relevant={}
    for _,o in ipairs(log.objectives or {}) do if o.type==kind then relevant[#relevant+1]=o end end
    if #relevant==1 and #rows==1 then return relevant[1] end
    local name=plain(knowledge:Read(entity,row[1],"name"))
    if name=="" then return end
    local match
    for _,o in ipairs(relevant) do
        local text=plain(o.text)
        if text:find(name,1,true) then
            local alternatives=0
            for _,other in ipairs(rows) do
                local otherName=plain(knowledge:Read(entity,other[1],"name"))
                if otherName~="" and text:find(otherName,1,true) then alternatives=alternatives+1 end
            end
            if alternatives~=1 or match then return end
            match=o
        end
    end
    return match
end

-- Facts and live objective progress are required; names/coordinates alone never imply a kill target.
function N.Targets(knowledge,snapshot,p,head)
    local result={}
    local function add(npc,id,action,authored,objective,targetName)
        local old=result[npc]
        local current=head and head.id==id and head.action=="objective" or false
        if U.ID(npc) and (not old or current and not old.current or old.questID==id and authored and not old.authored) then
            local target={questID=id,action=action,current=current,authored=authored==true,
                title=knowledge:Name(id,snapshot),objective=objective,targetName=targetName}
            target.caption,target.subtitle=N.Caption(target)
            result[npc]=target
        end
    end
    for _,id in ipairs(U.Keys(snapshot.quests)) do
        local log=snapshot.quests[id]
        if not log.ready and not log.failed and not p.excluded[id] and not p.deferred[id] then
            local f=knowledge:Get(id)
            local mage=Q.Mage and Q.Mage:Current(id,snapshot,knowledge)
            if mage then
                for _,target in ipairs(mage.targets) do
                    if target.kind=="Npc" then add(target.id,id,target.action,true,nil,knowledge:Read("Item",target.itemID,"name")) end
                end
            else
            for _,target in ipairs(knowledge:ClassObjectives(id,log) or {}) do
                if not target.objective.finished then add(target.npcID,id,target.action,true,target.objective) end
            end
            if Q.Guide.SingleObjective(f,log) then
                local objective
                for _,o in ipairs(log.objectives) do if o.type==f.objectiveType then objective=o end end
                for _,row in ipairs(f.objectiveNpcs or {}) do add(row.id,id,row.action,true,objective) end
            end
            for _,group in ipairs({1,3}) do
                local rows=f and f.targets and f.targets[group] or {}
                for index,row in ipairs(rows) do
                    if index>40 then break end
                    local done,uncertain=knowledge:TargetState(log,group,row,rows,id)
                    if done==false and not uncertain and U.ID(row[1]) then
                        local objective=N.BoundObjective(knowledge,log,group,row,rows,id)
                        if group==1 then
                            -- Reviewed non-combat actors above must never fall back to kill labels.
                            if not (Q.PaladinActions and Q.PaladinActions[id] or Q.MageActions and Q.MageActions[id]) then
                                add(row[1],id,knowledge:TamingObjective(id,log) and "tame" or "objective",false,objective)
                            end
                        else
                            local name=knowledge:Read("Item",row[1],"name")
                            for i,npc in ipairs(knowledge:Read("Item",row[1],"npcDrops") or {}) do
                                if i>80 then break end
                                add(npc,id,"loot",false,objective,name)
                            end
                        end
                    end
                end
            end
            end
        end
    end
    if head and (head.action=="accept" or head.action=="turnin") and not head.forecast then
        local npc=Q.Guide.NPC(head,knowledge,snapshot)
        local log=snapshot.quests[head.id]
        if npc and not p.excluded[head.id] and not p.deferred[head.id]
            and (head.action=="accept" and not log or head.action=="turnin" and log and log.ready) then
            local target={questID=head.id,action=head.action,current=true,title=knowledge:Name(head.id,snapshot)}
            target.caption,target.subtitle=N.Caption(target)
            result[npc.id]=target
        end
    end
    return result
end

function N.NPC(guid)
    if not U.Safe(guid) or type(guid)~="string" then return nil end
    local kind,number=guid:match("^([^-]+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-")
    local id=tonumber(number)
    if (kind=="Creature" or kind=="Vehicle") and U.ID(id) then return id end
end

local function accessible(frame)
    if not U.Safe(frame) or not frame then return false end
    local forbidden=U.Call(frame.IsForbidden,frame)
    return U.Safe(forbidden) and not forbidden
end

local function visible(frame)
    if not accessible(frame) then return false end
    local shown=U.Call(frame.IsVisible,frame)
    return U.Safe(shown) and shown==true
end

local function createMark()
    local mark=CreateFrame("Frame",nil,UIParent)
    mark:EnableMouse(false); mark:SetFrameStrata("HIGH")
    mark.label=mark:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    mark.label:SetSize(230,16); mark.label:SetJustifyH("CENTER"); mark.label:SetWordWrap(false)
    mark.label:SetPoint("BOTTOM",mark,"TOP",0,22)
    mark.subtitle=mark:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    mark.subtitle:SetSize(230,14); mark.subtitle:SetJustifyH("CENTER"); mark.subtitle:SetWordWrap(false)
    mark.subtitle:SetPoint("BOTTOM",mark.label,"TOP",0,0)
    -- Local guidance only: this texture is not a raid marker and needs no target/click.
    mark.square=mark:CreateTexture(nil,"OVERLAY")
    mark.square:SetSize(28,28)
    mark.square:SetPoint("BOTTOM",mark.subtitle,"TOP",0,4)
    mark.square:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    if _G.SetRaidTargetIconTexture then SetRaidTargetIconTexture(mark.square,6)
    else mark.square:SetTexCoord(.25,.5,.25,.5) end
    mark.square:Hide()
    mark.edges={}
    -- Three feathered rings outside the health fill, no opaque panel or flashing.
    for layer=1,3 do
        local inset=layer*2
        for side=1,4 do
            local edge=mark:CreateTexture(nil,"OVERLAY")
            if side<=2 then
                local point=side==1 and "TOP" or "BOTTOM"
                local y=side==1 and inset or -inset
                edge:SetPoint(point .. "LEFT",mark,point .. "LEFT",-inset,y)
                edge:SetPoint(point .. "RIGHT",mark,point .. "RIGHT",inset,y)
                edge:SetHeight(2)
            else
                local point=side==3 and "LEFT" or "RIGHT"
                local x=side==3 and -inset or inset
                edge:SetPoint("TOP" .. point,mark,"TOP" .. point,x,inset)
                edge:SetPoint("BOTTOM" .. point,mark,"BOTTOM" .. point,x,-inset)
                edge:SetWidth(2)
            end
            mark.edges[#mark.edges+1]=edge
        end
    end
    return mark
end

function N:Unit(unit,removed)
    if not U.Safe(unit) or type(unit)~="string" or not unit:match("^nameplate%d+$") then return end
    local number=tonumber(unit:match("%d+$"))
    if not number or number<1 or number>80 then return end
    self.units[unit]=not removed or nil
    local mark=self.marks[unit]
    if mark then mark:Hide() end
    if removed or not Q.state.char.preferences.nameplateMarks then return end
    local npc=self.NPC(U.Call(_G.UnitGUID,unit))
    local target=npc and self.targets[npc]
    if not target then return end
    local plate=U.Call(_G.C_NamePlate and C_NamePlate.GetNamePlateForUnit,unit,false)
    -- Own mouse-transparent overlay only. Never modify a protected nameplate or raid target.
    local ok=pcall(function()
        if not visible(plate) then return end
        local frame=plate.UnitFrame
        if frame and not visible(frame) then return end
        local container=frame and frame.HealthBarsContainer
        if container and not accessible(container) then return end
        local bar=frame and (frame.healthBar or container and container.healthBar)
        if bar and not visible(bar) then
            -- Friendly name-only plates may deliberately hide health while keeping the name.
            if frame and visible(frame.name) then bar=nil else return end
        end
        local anchor=bar or plate
        local alpha=U.Call(anchor.GetEffectiveAlpha,anchor)
        if alpha==nil then alpha=1 end
        if not U.Number(alpha) or alpha<=0 then return end
        if not mark then mark=createMark(); self.marks[unit]=mark end
        mark.hasHealthBar=bar~=nil
        if mark.anchor~=anchor then
            mark:ClearAllPoints(); mark:SetAllPoints(anchor); mark.anchor=anchor
        end
        -- Draw above the native health textures/border, not at UIParent's level.
        -- A draw-layer name alone only orders textures INSIDE our own frame.
        local strata=U.Call(anchor.GetFrameStrata,anchor)
        if U.Safe(strata) and ({BACKGROUND=true,LOW=true,MEDIUM=true,HIGH=true,DIALOG=true,FULLSCREEN=true,
            FULLSCREEN_DIALOG=true,TOOLTIP=true})[strata] then mark:SetFrameStrata(strata) end
        local level=U.Call(anchor.GetFrameLevel,anchor)
        if U.Number(level) and level>=0 and level<65000 then mark:SetFrameLevel(level+10) end
        -- Leave the NPC's own name alone; center our caption ABOVE it when exposed.
        local name=frame and frame.name
        local labelAnchor=visible(name) and name or mark
        local offset=labelAnchor==name and 4 or 22
        if mark.labelAnchor~=labelAnchor or mark.labelOffset~=offset then
            mark.label:ClearAllPoints(); mark.label:SetPoint("BOTTOM",labelAnchor,"TOP",0,offset)
            mark.labelAnchor,mark.labelOffset=labelAnchor,offset
        end
        local caption,subtitle=target.caption,target.subtitle
        if not caption then caption,subtitle=N.Caption(target) end
        mark.label:SetText((target.current and "|cFFFFD56A" or "|cFF9ACCC7") .. caption .. "|r")
        mark.subtitle:SetText("|cFFCAC4AC" .. (subtitle or "") .. "|r")
        mark.subtitle:SetShown(subtitle~=nil and subtitle~="")
        local raidMark=U.Call(_G.GetRaidTargetIndex,unit)
        -- Let a real marker stay visually authoritative. Do not put a second symbol on it.
        mark.square:SetShown(target.current==true and U.Safe(raidMark) and raidMark==nil)
        for i,edge in ipairs(mark.edges) do
            local opacity=ringOpacity[math.ceil(i/4)]*(target.current and 1 or .8)
            if target.current then edge:SetColorTexture(1,.76,.22,opacity)
            else edge:SetColorTexture(.40,.75,.70,opacity) end
            edge:SetShown(bar~=nil)
        end
        mark:SetAlpha(math.min(1,alpha))
        mark:Show()
    end)
    if not ok and mark then mark:Hide() end
end

function N:Diagnostics()
    local result={visible=0,highlighted=0,labelOnly=0}
    for unit in pairs(self.units) do
        local mark=self.marks[unit]
        if mark and mark:IsShown() then
            result.visible=result.visible+1
            local field=mark.hasHealthBar and "highlighted" or "labelOnly"
            result[field]=result[field]+1
        end
    end
    return result
end

function N:Update()
    -- Follow native visibility/recycled plates, including changes without a quest event.
    -- Called by the existing 0.15s UI tick; no provider reads or route calculation here.
    for unit in pairs(self.units) do self:Unit(unit) end
end

function N:Refresh()
    if not Q.snapshot then return end
    self.targets=Q.state.char.preferences.nameplateMarks and self.Targets(Q.knowledge,Q.snapshot,Q.state.char.preferences,Q:CurrentTask()) or {}
    -- Also discover plates already present when the addon/option was enabled.
    local plates=U.Call(_G.C_NamePlate and C_NamePlate.GetNamePlates)
    if U.Safe(plates) and type(plates)=="table" then
        for index,plate in ipairs(plates) do
            if index>80 then break end
            if accessible(plate) then self:Unit(plate.namePlateUnitToken) end
        end
    end
    self:Update()
end
