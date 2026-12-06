local _,Q=...
local U,T=Q.Util,{dungeonOffset=0,questOffset=0}
Q.TravelUI=T
local function text(parent,x,y,width,height,value)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    t:SetPoint("TOPLEFT",x,y); t:SetSize(width,height); t:SetJustifyH("LEFT"); t:SetJustifyV("TOP")
    t:SetText(value or ""); return t
end
local function button(parent,label,x,y,width,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y); b:SetSize(width,24); b:SetText(label); b:SetScript("OnClick",click); return b
end
local function window(name,title,w,h)
    local f=CreateFrame("Frame",name,UIParent,_G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(w,h); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true)
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function(frame) if not U.Call(_G.InCombatLockdown) then frame:StartMoving() end end)
    f:SetScript("OnDragStop",function(frame) frame:StopMovingOrSizing() end)
    if f.SetBackdrop then
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
        f:SetBackdropColor(.035,.065,.09,.98); f:SetBackdropBorderColor(.2,.6,.65,1)
    end
    text(f,18,-16,w-70,24,"|cFFFFCC44" .. title .. "|r")
    button(f,"×",w-42,-10,26,function() f:Hide() end)
    if _G.UISpecialFrames then table.insert(UISpecialFrames,name) end
    return f
end
local function edit(parent,x,y,width,max)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    e:SetPoint("TOPLEFT",x,y); e:SetSize(width,26); e:SetAutoFocus(false); e:SetMaxLetters(max)
    e:SetScript("OnEscapePressed",function() parent:Hide() end); return e
end
local function p() return Q.state.char.preferences end

function T:MapField(mapID)
    if not U.ID(mapID) then self.wayError:SetText(Q.L.wayMapError); return end
    self.mapInput:SetText(tostring(mapID)); self.mapLabel:SetText(Q.Map:Name(mapID))
end

function T:OpenWaypoint()
    if U.Call(_G.InCombatLockdown) then return end
    if not self.wayFrame then
        local f=window("QuestPilotWaypointWindow",Q.L.wayTitle,520,370); self.wayFrame=f
        text(f,20,-55,470,20,Q.L.wayMap)
        self.mapInput=edit(f,25,-80,260,120)
        button(f,Q.L.wayCurrent,298,-80,94,function() local pos=Q.game:Position(); self:MapField(pos and pos.mapID) end)
        button(f,Q.L.wayVisible,399,-80,100,function()
            local map=_G.WorldMapFrame
            self:MapField(map and map:IsShown() and U.Call(map.GetMapID,map))
        end)
        self.mapLabel=text(f,25,-110,470,18)
        self.mapInput:SetScript("OnTextChanged",function(_,userInput) if userInput then self.mapLabel:SetText("") end end)
        text(f,25,-140,180,18,"X (0–100)"); text(f,260,-140,180,18,"Y (0–100)")
        self.xInput=edit(f,25,-162,215,16); self.yInput=edit(f,260,-162,235,16)
        text(f,25,-198,470,18,Q.L.wayName); self.nameInput=edit(f,25,-219,470,120)
        self.wayError=text(f,25,-251,470,40)
        self.waySubmit=button(f,Q.L.wayGo,20,-297,225,function()
            local point,err=Q.Waypoints.Parse(self.mapInput:GetText(),self.xInput:GetText(),self.yInput:GetText(),self.nameInput:GetText())
            if not point then self.wayError:SetText(err); return end
            Q.Waypoints.Set(point); f:Hide()
        end)
        self.wayCancel=button(f,Q.L.wayStop,260,-297,240,function() Q.Waypoints.Clear(); f:Hide() end)
        text(f,20,-333,480,32,Q.L.wayHint)
        for _,e in ipairs({self.mapInput,self.xInput,self.yInput,self.nameInput}) do
            e:SetScript("OnEnterPressed",function() self.waySubmit:GetScript("OnClick")() end)
        end
    end
    local point=Q.state.char.waypoint
    if point and point.farmID then
        local task=Q.Waypoints.Target()
        point=task and U.Location(task.location) and U.Copy(task.location) or nil
        if point then point.title=task.title end
    end
    local pos=point or Q.game:Position()
    self:MapField(pos and pos.mapID)
    self.xInput:SetText(point and string.format("%.2f",point.x*100) or "")
    self.yInput:SetText(point and string.format("%.2f",point.y*100) or "")
    self.nameInput:SetText(point and point.title or ""); self.wayError:SetText("")
    self.wayFrame:Show()
end

function T:OpenDungeons()
    if U.Call(_G.InCombatLockdown) then return end
    if not self.dungeonFrame then
        local f=window("QuestPilotDungeonPreparation",Q.L.dungeonPrepare,940,660); self.dungeonFrame=f
        text(f,18,-48,900,36,Q.L.dungeonSources)
        self.dungeonRows={}; self.questRows={}
        for i=1,10 do
            local b=CreateFrame("Button",nil,f); b:SetPoint("TOPLEFT",18,-100-(i-1)*42); b:SetSize(253,40)
            b.bg=b:CreateTexture(nil,"BACKGROUND"); b.bg:SetAllPoints(); b.label=text(b,7,-4,239,33)
            b:SetScript("OnClick",function(row)
                self.dungeonKey=row.key; self.prerequisiteID=nil; self.prerequisiteRootID=nil
                self.questID=nil; self.questOffset=0; self:RefreshDungeons()
            end)
            self.dungeonRows[i]=b
        end
        button(f,Q.L.previous,18,-527,117,function() self.dungeonOffset=math.max(0,self.dungeonOffset-10); self:RefreshDungeons() end)
        button(f,Q.L.forward,147,-527,124,function() self.dungeonOffset=self.dungeonOffset+10; self:RefreshDungeons() end)
        self.dungeonPage=text(f,18,-562,253,22)
        self.dungeonSummary=text(f,290,-91,628,36)
        for i=1,6 do
            local b=CreateFrame("Button",nil,f); b:SetPoint("TOPLEFT",290,-135-(i-1)*46); b:SetSize(628,43)
            b.bg=b:CreateTexture(nil,"BACKGROUND"); b.bg:SetAllPoints(); b.label=text(b,7,-3,614,38)
            b:SetScript("OnClick",function(row) self.questID=row.entry.id; self:RefreshDungeons() end)
            self.questRows[i]=b
        end
        button(f,Q.L.previous,290,-416,95,function() self.questOffset=math.max(0,self.questOffset-6); self:RefreshDungeons() end)
        self.questPage=text(f,397,-422,95,20)
        button(f,Q.L.forward,502,-416,95,function() self.questOffset=self.questOffset+6; self:RefreshDungeons() end)
        self.pickupBack=button(f,Q.L.dungeonBack,614,-416,304,function()
            self.questID=self.prerequisiteRootID or self.prerequisiteID or self.questID
            self.prerequisiteID=nil; self.prerequisiteRootID=nil; self.questOffset=0; self:RefreshDungeons()
        end)
        local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",290,-452); scroll:SetSize(610,97)
        self.pickupBody=CreateFrame("Frame",nil,scroll); self.pickupBody:SetSize(600,97); scroll:SetScrollChild(self.pickupBody)
        self.pickupDetail=text(self.pickupBody,0,0,594,0)
        self.pickupGo=button(f,Q.L.dungeonGo,290,-561,195,function()
            local row=self.questID and Q.Dungeons:Pickup(self.questID,Q.knowledge,Q.snapshot,p())
            local ok,err=Q.Dungeons:Navigate(row)
            if not ok then self.pickupMessage:SetText(err or Q.L.dungeonNoPoint) end
        end)
        self.pickupPre=button(f,Q.L.dungeonPrereq,495,-561,225,function()
            if not self.questID then return end
            if not self.prerequisiteID then self.prerequisiteRootID=self.questID end
            self.prerequisiteID=self.questID; self.questID=nil; self.questOffset=0; self:RefreshDungeons()
        end)
        button(f,Q.L.map,730,-561,188,function()
            local row=self.questID and Q.Dungeons:Pickup(self.questID,Q.knowledge,Q.snapshot,p())
            if row and row.location then Q.Map:Open({id=row.id,action="accept",title=row.title,location=row.location,confidence=row.confidence}) end
        end)
        button(f,Q.L.coordinates,18,-598,253,function() self:OpenWaypoint() end)
        button(f,Q.L.wayStop,290,-598,240,function() Q.Waypoints.Clear() end)
        self.pickupMessage=text(f,543,-598,375,48)
        self.notices=CreateFrame("CheckButton",nil,f,"UICheckButtonTemplate")
        self.notices:SetPoint("TOPLEFT",18,-625); self.notices:SetSize(22,22)
        text(self.notices,28,-3,485,18,Q.L.dungeonNotices)
        self.notices:SetScript("OnClick",function(b) Q:Change("option","dungeonNotices",b:GetChecked()==true) end)
    end
    if not self.dungeonKey then
        local level=Q.snapshot.level or 1
        for _,key in ipairs(Q.Dungeons:Keys()) do
            local d=Q.DungeonCatalog[key]
            if level<=(d.high or 60) and #Q.Dungeons:Pickups(key,Q.knowledge,Q.snapshot,p())>0 then self.dungeonKey=key; break end
        end
    end
    self.dungeonKey=self.dungeonKey or "rfc"
    self.dungeonFrame:Show(); self:RefreshDungeons()
end

function T:RefreshDungeons()
    if not self.dungeonFrame or not self.dungeonFrame:IsShown() then return end
    local k,s=Q.knowledge,Q.snapshot
    local keys=Q.Dungeons:Keys()
    self.dungeonOffset=math.max(0,math.min(self.dungeonOffset,math.max(0,#keys-10)))
    for i,b in ipairs(self.dungeonRows) do
        local key=keys[self.dungeonOffset+i]; b.key=key; b:SetShown(key~=nil)
        if key then
            local d=Q.DungeonCatalog[key]; local selected=key==self.dungeonKey
            b.label:SetText(Q.Dungeons:Name(key) .. "\n" .. Q.L.dungeonRange .. ": " .. d.low .. "–" .. d.high)
            b.bg:SetColorTexture(selected and .25 or .06,selected and .22 or .10,.12,1)
        end
    end
    self.dungeonPage:SetText((self.dungeonOffset+1) .. "–" .. math.min(#keys,self.dungeonOffset+10) .. " / " .. #keys)
    local rows=self.prerequisiteID and Q.Dungeons:Prerequisites(self.prerequisiteID,k,s,p()) or Q.Dungeons:Pickups(self.dungeonKey,k,s,p())
    -- An empty prerequisite list must never discard the quest the player chose.
    -- Also covers a list becoming empty after completing the last prerequisite.
    local noPrerequisites=self.prerequisiteID and #rows==0
    if noPrerequisites then rows={Q.Dungeons:Pickup(self.prerequisiteID,k,s,p())} end
    local found=false; for _,row in ipairs(rows) do if row.id==self.questID then found=true end end
    if not found then self.questID=rows[1] and rows[1].id end
    self.questOffset=math.max(0,math.min(self.questOffset,math.max(0,#rows-6)))
    self.dungeonSummary:SetText(Q.Dungeons:Name(self.dungeonKey) .. "\n" .. (noPrerequisites and Q.L.dungeonOriginalQuest
        or self.prerequisiteID and (Q.L.dungeonPrereqOf .. " #" .. self.prerequisiteID) or Q.L.dungeonDataPartial))
    local current
    for _,row in ipairs(rows) do if row.id==self.questID then current=row end end
    for i,b in ipairs(self.questRows) do
        local row=rows[self.questOffset+i]; b.entry=row; b:SetShown(row~=nil)
        if row then
            local selected=row.id==self.questID
            b.label:SetText(U.Text(row.title) .. " | " .. (row.level and (Q.L.dungeonLevel .. " " .. row.level) or Q.L.unknown)
                .. "\n" .. Q.L[row.status.status] .. (p().excluded[row.id] and " · " .. Q.L.exclude or ""))
            b.bg:SetColorTexture(selected and .25 or .06,selected and .22 or .10,.12,1)
        end
    end
    self.questPage:SetText(#rows>0 and ((self.questOffset+1) .. "–" .. math.min(#rows,self.questOffset+6) .. "/" .. #rows) or "0")
    local details={}
    if current then
        details={"|cFFFFCC44" .. U.Text(current.title) .. "|r  #" .. current.id}
        if current.pickupConflict then details[#details+1]=Q.L.dungeonPickupConflict end
        details[#details+1]=Q.L.dungeonWhere .. ": " .. U.Text(current.where)
        if noPrerequisites then details[#details+1]=Q.L.dungeonNoPre end
        details[#details+1]=Q.Availability.Describe(current.status)
        details[#details+1]=Q.L[current.confidence or "unknown"]
        details[#details+1]=Q.L.source .. ": " .. U.Text(current.source or "QuestieDB")
        if current.conflictSource then details[#details+1]=Q.L.source .. ": " .. U.Text(current.conflictSource) end
        if not current.location then details[#details+1]=Q.L.dungeonNoPoint end
    else details={self.prerequisiteID and Q.L.dungeonNoPre or Q.L.dungeonDataMissing} end
    self.pickupDetail:SetText(table.concat(details,"\n\n")); self.pickupBody:SetHeight(math.max(97,self.pickupDetail:GetStringHeight()+10))
    self.pickupGo:SetAlpha(current and current.canGo and 1 or .45)
    self.pickupGo:SetText(current and current.pickupConflict and Q.L.dungeonCheckNPC or Q.L.dungeonGo)
    self.pickupPre:SetAlpha(current and 1 or .45)
    self.notices:SetChecked(p().dungeonNotices)
    self.pickupMessage:SetText(Q.Waypoints.Target() and Q.L.wayActive or Q.L.wayNone)
end
