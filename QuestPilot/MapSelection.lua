local _,Q=...
local U,S=Q.Util,{hooks={},frames=setmetatable({},{__mode="k"})}
Q.MapSelection=S

function S:Allowed()
    if not Q.state or not Q.snapshot or Q.Activity:Get()~="leveling"
        or U.Call(_G.InCombatLockdown) or U.Call(_G.UnitIsDeadOrGhost,"player") then return false end
    local c=Q.state.char
    if Q.snapshot.inInstance or U.Call(_G.IsInInstance)==true or c.activeGuide
        or c.journey and c.journey.kind~="quest"
        or c.waypoint and c.waypoint.farmID
        or c.waypointReturn and c.waypointReturn.activityMode~="leveling" then return false end
    return true
end

function S:Click(id,button)
    local map=_G.WorldMapFrame
    if button~="LeftButton" or not U.ID(id) or not map or U.Call(map.IsShown,map)~=true
        or U.Call(_G.IsModifierKeyDown) or U.Call(_G.IsShiftKeyDown) or U.Call(_G.IsControlKeyDown) or U.Call(_G.IsAltKeyDown)
        or U.Call(_G.ChatEdit_GetActiveWindow) or not self:Allowed() then return false end
    local api=_G.C_QuestLog or {}
    local on=U.Call(api.IsOnQuest,id)
    if on==false or on~=true and not Q.snapshot.quests[id] or U.Call(api.IsFailed,id)==true
        or Q.snapshot.quests[id] and Q.snapshot.quests[id].failed then return false end
    -- Some client skins dispatch both the global POI and a frame callback.
    -- Repeated clicks later remain explicit requests to resume this quest.
    if self.lastID==id and self.lastAt==U.Now() then return true end
    local ok=Q.Journeys.FollowJournalQuest(id,true)
    if ok then self.lastID=id;self.lastAt=U.Now() end
    return ok
end

function S:NativeClick(frame,button)
    if not frame or U.Call(frame.IsForbidden,frame)==true then return end
    local id=U.Call(frame.GetQuestID,frame) or frame.questID
    return self:Click(id,button)
end

function S:AttachQuestieFrame(frame)
    if not frame or self.frames[frame] or type(frame.HookScript)~="function" then return end
    self.frames[frame]=true
    frame:HookScript("OnClick",function(pin,button)
        if pin.miniMapIcon or U.Call(pin.IsShown,pin)~=true then return end
        -- Questie reuses pooled frames. Resolve its current data on the click.
        local data=pin.data
        if type(data)~="table" or not U.ID(data.Id) or data.Type=="manual" then return end
        if type(data.QuestData)=="table" and data.QuestData.Id and data.QuestData.Id~=data.Id then return end
        self:Click(data.Id,button)
    end)
end

function S:Attach()
    if type(_G.hooksecurefunc)~="function" or U.Call(_G.InCombatLockdown) then return end
    -- Hook actual clicks only. Quest selection APIs and supertracking events
    -- also run during addon scans, login and automatic watch-list updates.
    for _,name in ipairs({"QuestPOIButton_OnClick","QuestMapLogTitleButton_OnClick"}) do
        if not self.hooks[name] and type(_G[name])=="function" then
            self.hooks[name]=pcall(hooksecurefunc,name,function(frame,button) self:NativeClick(frame,button) end)
        end
    end
    if not self.hooks.poiMixin and type(_G.POIButtonMixin)=="table" and type(POIButtonMixin.OnClick)=="function" then
        self.hooks.poiMixin=pcall(hooksecurefunc,POIButtonMixin,"OnClick",function(frame,button) self:NativeClick(frame,button) end)
    end
    local loader=_G.QuestieLoader
    local module=type(loader)=="table" and type(loader._modules)=="table" and loader._modules.QuestieFrame
    if not self.hooks.questie and type(module)=="table" and type(module.CreateIconFrame)=="function" then
        self.hooks.questie=pcall(hooksecurefunc,module,"CreateIconFrame",function(id)
            if U.Number(id) and id>=0 and id%1==0 and id<=20000 then self:AttachQuestieFrame(_G["QuestieFrame"..id]) end
        end)
        self:AttachQuestieFrame(_G.QuestieFrame0)
        for i=1,20000 do
            local frame=_G["QuestieFrame"..i]
            if not frame then break end
            self:AttachQuestieFrame(frame)
        end
    end
end
