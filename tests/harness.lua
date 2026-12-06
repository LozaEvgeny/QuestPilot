local tests={}
function Test(name,fn) tests[#tests+1]={name,fn} end
function Eq(actual,expected,message) assert(actual==expected,(message or "") .. " expected=" .. tostring(expected) .. " actual=" .. tostring(actual)) end
function RunTests()
    local failed=0
    for _,t in ipairs(tests) do
        local ok,err=pcall(t[2])
        print((ok and "PASS " or "FAIL ") .. t[1] .. (ok and "" or (": " .. tostring(err))))
        if not ok then failed=failed+1 end
    end
    print(#tests .. " tests, " .. failed .. " failures")
    assert(failed==0,"Tests failed")
end
TEST_TIME=0
function GetTime() return TEST_TIME end
function time() return 1700000000+TEST_TIME end
function GetLocale() return "ruRU" end
function SetRaidTargetIconTexture(texture,index) texture.raidIndex=index end
function GetBuildInfo() return "1.60.1","69977","",16001 end
function InCombatLockdown() return false end
function RegisterStateDriver(frame,attribute,driver) frame.stateDriver={attribute,driver} end
function UnitIsDeadOrGhost() return false end
function UnitGUID(unit) return unit=="player" and "Player-TEST-1" or "Creature-0-0-0-0-12345-000000" end
function UnitName() return "Test" end
function GetRealmName() return "TestRealm" end
function UnitClass() return "Shaman","SHAMAN",7 end
function UnitClassBase() return "SHAMAN",7 end
function UnitRace() return "Orc","Orc",2 end
function UnitFactionGroup() return "Horde" end
function UnitLevel() return 10 end
function IsInInstance() return false,"none" end
function GetInstanceInfo() return "", "none",0,0,0,0,0,0 end
function GetPlayerFacing() return 0 end
function GetItemCount() return 0 end
function IsPlayerSpell() return false end
function GetQuestLogSpecialItemInfo() return nil end
function debugprofilestop() return os.clock()*1000 end
C_Map={GetMapWorldSize=function() return 1000,1000 end,
    GetBestMapForUnit=function() return 1411 end,
    GetMapPlayerPosition=function() return nil end,
    GetPlayerMapPosition=function() return {GetXY=function() return 0.5,0.5 end} end,
    GetMapInfo=function(id) return {mapID=id} end}
C_QuestLog={GetNumQuestLogEntries=function() return 0 end,GetAllCompletedQuestIDs=function() return {} end,
    IsQuestFlaggedCompleted=function() return false end}
UISpecialFrames={}; SlashCmdList={}
-- A deliberately small widget model: unsupported methods fail instead of being silently accepted.
local W={}
function W:SetSize(w,h) self.width=w; self.height=h end
function W:SetWidth(w) self.width=w end
function W:SetHeight(h) self.height=h end
function W:SetScale(value) self.scale=value end
function W:GetStringHeight()
    local count=0
    -- Hyperlink destinations and color codes do not occupy rendered width.
    local visible=(self.text or ""):gsub("|H.-|h(.-)|h","%1"):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    for line in (visible .. "\n"):gmatch("(.-)\n") do
        -- Approximate Unicode glyph count for layout tests, not a font renderer.
        local _,continuations=line:gsub("[\128-\191]","")
        count=count+math.max(1,math.ceil((#line-continuations)*7/(self.width or 300)))
    end
    return count*16
end
function W:GetWidth() return self.width or 1000 end
function W:GetHeight() return self.height or 1000 end
function W:SetText(t,...)
    if self.kind=="Tooltip" then
        local color=select(1,...)
        assert(color==nil or type(color)=="table","Tooltip SetText color must not receive a numeric replacement count")
    end
    self.text=t
end
function W:GetText() return self.text end
function W:SetChecked(v) self.checked=v end
function W:Enable() self.enabled=true end
function W:Disable() self.enabled=false end
function W:IsEnabled() return self.enabled~=false end
function W:GetChecked() return self.checked end
function W:SetShown(v) self.shown=v==true end
function W:Show() self.shown=true end
function W:Hide() self.shown=false end
function W:IsShown() return self.shown~=false end
function W:IsVisible() return self:IsShown() and (not self.parent or self.parent:IsVisible()) end
function W:SetAlpha(value) self.alpha=value end
function W:GetEffectiveAlpha() return (self.alpha or 1)*(self.parent and self.parent:GetEffectiveAlpha() or 1) end
function W:SetScript(k,v) self.scripts[k]=v end
function W:SetHyperlinksEnabled(v) self.hyperlinksEnabled=v end
function W:GetScript(k) return self.scripts[k] end
function W:RegisterEvent(k) self.events[k]=true end
function W:SetAttribute(k,v) assert(not InCombatLockdown(),"protected write in combat"); self.attributes[k]=v end
function W:GetFrameLevel() return self.frameLevel or 10 end
function W:GetFrameStrata() return self.strata or "MEDIUM" end
function W:SetParent(p) self.parent=p end
function W:CreateTexture() return CreateFrame("Texture",nil,self) end
function W:CreateFontString() return CreateFrame("FontString",nil,self) end
function W:CreateLine() return CreateFrame("Line",nil,self) end
function W:SetStartPoint(...) self.start={...} end
function W:SetEndPoint(...) self.finish={...} end
function W:SetThickness(v) self.thickness=v end
function W:GetCenter() return self.centerX or 500,self.centerY or 500 end
function W:SetScrollChild(c) self.child=c end
function W:SetVerticalScroll(v) self.scroll=v end
for _,method in ipairs({"SetPoint","ClearAllPoints","SetAllPoints","SetFrameStrata","SetClampedToScreen","EnableMouse","EnableMouseWheel",
    "SetMovable","RegisterForDrag","StartMoving","StopMovingOrSizing","SetBackdrop","SetBackdropColor","SetBackdropBorderColor",
    "SetJustifyH","SetJustifyV","SetColorTexture","SetTexture","SetRotation","SetFrameLevel","RegisterForClicks",
    "SetMultiLine","SetAutoFocus","SetFontObject","SetMaxLetters","SetFocus","ClearFocus","HighlightText","SetOwner","AddLine"}) do W[method]=function() end end
function W:SetPoint(...) self.point={...} end
function W:SetFrameLevel(value) self.frameLevel=value end
function W:SetFrameStrata(value) self.strata=value end
function W:SetJustifyH(value) self.justifyH=value end
function W:ClearAllPoints() self.point=nil end
function W:SetColorTexture(...) self.color={...} end
function W:SetTexCoord(...) self.texCoords={...} end
function W:SetTextColor(...) self.textColor={...} end
function W:SetFont(path,size,flags) self.font={path,size,flags} end
function W:SetShadowColor(...) self.shadowColor={...} end
function W:SetShadowOffset(...) self.shadowOffset={...} end
function W:SetVertexColor(...) self.vertexColor={...} end
function W:SetNormalTexture(v) self.normalTexture=self.normalTexture or self:CreateTexture();self.normalTexture.texture=v end
function W:GetNormalTexture() return self.normalTexture end
function W:SetPushedTexture(v) self.pushedTexture=self.pushedTexture or self:CreateTexture();self.pushedTexture.texture=v end
function W:GetPushedTexture() return self.pushedTexture end
function W:SetHighlightTexture(v,blend) self.highlightTexture=v;self.highlightBlend=blend end
function W:SetHyperlink(v) self.hyperlink=v end
function W:SetCooldown(start,duration) self.cooldownStart=start; self.cooldownDuration=duration end
function W:SetDesaturated(value) self.desaturated=value end
function W:EnableMouse(value) self.mouseEnabled=value end
function W:SetBackdrop(value) self.backdrop=value end
function W:SetAllPoints(value) self.allPoints=value end
function W:SetWordWrap(value) self.wordWrap=value end
function W:GetEffectiveScale() return self.scale or 1 end
function W:StartMoving() self.moving=true end
function W:StopMovingOrSizing() self.moving=false end
function CreateFrame(kind,name,parent,template)
    local f=setmetatable({scripts={},events={},attributes={},kind=kind,name=name,parent=parent,template=template},{__index=W})
    if name then _G[name]=f end
    return f
end
UIParent=CreateFrame("Frame"); GameTooltip=CreateFrame("Tooltip")
BackdropTemplateMixin={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) print(s) end}
