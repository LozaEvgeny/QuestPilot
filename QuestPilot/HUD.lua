local _,Q=...
local U,H=Q.Util,{}
Q.HUD=H

-- Compare committed client snapshots, never route changes or UI refreshes.
-- One cue covers any number of objectives completed in the same update.
function H:Progress(previous,current)
    if self.muteProgressOnce then self.muteProgressOnce=nil; return false end
    if not previous or not current or not Q.state.char.preferences.progressSound then return false end
    local completed=false
    local function identity(o)
        return U.Text(o.text or ""):gsub("%d+%s*/%s*%d+","")
    end
    for id,now in pairs(current.quests or {}) do
        local before=(previous.quests or {})[id]
        if before and not before.failed and not now.failed then
            if before.ready==false and now.ready==true then completed=true end
            if #(before.objectives or {})==#(now.objectives or {}) then
                for i,o in ipairs(now.objectives or {}) do
                    local old=before.objectives[i]
                    if old.finished==false and o.finished==true and old.type==o.type
                        and old.numRequired==o.numRequired and identity(old)~="" and identity(old)==identity(o) then completed=true end
                end
            end
        end
    end
    if completed and (not self.lastProgressSound or U.Now()-self.lastProgressSound>=1.5) then
        self.lastProgressSound=U.Now()
        U.Call(_G.PlaySound,6199,"SFX")
        return true
    end
    return false
end

function H:Place(frame,key)
    local p=Q.state.char.layout[key]
    frame:ClearAllPoints()
    if p then frame:SetPoint("CENTER",UIParent,"BOTTOMLEFT",p.x*UIParent:GetWidth(),p.y*UIParent:GetHeight())
    elseif key=="arrow" then frame:SetPoint("TOP",UIParent,"TOP",0,-130)
    else frame:SetPoint("RIGHT",UIParent,"RIGHT",-60,10) end
end

function H:Bind(frame,key)
    self:Place(frame,key)
    frame:SetScript("OnDragStart",function(f)
        if not Q.state.char.preferences.lockFrames and not U.Call(_G.InCombatLockdown) then f:StartMoving(); f.qpMoving=true end
    end)
    frame:SetScript("OnDragStop",function(f)
        if not f.qpMoving then return end
        f:StopMovingOrSizing(); f.qpMoving=nil
        local x,y=f:GetCenter()
        local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        if U.Number(x) and U.Number(y) and w>0 and h>0 then Q.state:SavePosition(key,x/w,y/h) end
    end)
end

function H:Reset()
    if U.Call(_G.InCombatLockdown) then return end
    Q.state.char.layout={}
    Q.state.char.preferences.arrowSize=96
    Q.state.char.preferences.lockFrames=false
    self:Place(Q.UI.tracker,"tracker"); self:Place(Q.UI.arrowFrame,"arrow")
    Q.UI:SetTrackerVisible(true)
    Q.UI:Refresh()
end

-- A native vector arrow: no tiny padded minimap artwork, extra assets or imported textures.
function H:CreateArrow(parent)
    local frame=CreateFrame("Frame",nil,parent)
    frame:EnableMouse(false)
    frame.lines={}
    if frame.CreateLine then
        for i=1,3 do
            local line=frame:CreateLine(nil,"ARTWORK")
            line:SetColorTexture(1,.79,.22,1)
            frame.lines[i]=line
        end
    else
        frame.fallback=frame:CreateTexture(nil,"ARTWORK")
        frame.fallback:SetAllPoints(); frame.fallback:SetTexture("Interface\\Minimap\\MinimapArrow")
    end
    frame.SetRotation=function(f,angle)
        f.angle=angle
        local scale=f:GetWidth()/96
        local c,s=math.cos(angle),math.sin(angle)
        local segments={{0,-32,0,32},{0,32,-23,8},{0,32,23,8}}
        for i,ends in ipairs(segments) do
            local line=f.lines[i]
            if line then
                local x1,y1,x2,y2=unpack(ends)
                line:SetThickness(8*scale)
                line:SetStartPoint("CENTER",f,(x1*c-y1*s)*scale,(x1*s+y1*c)*scale)
                line:SetEndPoint("CENTER",f,(x2*c-y2*s)*scale,(x2*s+y2*c)*scale)
            end
        end
        if f.fallback then f.fallback:SetRotation(angle) end
    end
    return frame
end

function H:SyncQuest()
    local ui=Q.UI
    local p=Q.state.char.preferences
    if not p.syncTracker or not ui.tracker:IsShown() or Q.Waypoints.Target() then self.syncID=nil; return end
    local head=Q:CurrentTask()
    local id=head and head.id
    -- Native supertracking is also Shortest Path's arrow. Do not replace its waypoint.
    if Q.PathBridge:External() then self.syncID=id; return end
    if not id or not Q.snapshot.quests[id] then self.syncID=nil; return end
    if self.syncID==id or U.Call(_G.InCombatLockdown) then return end
    -- Only once per new goal. A manual focus choice in Blizzard's tracker is not fought every frame.
    self.syncID=id
    local fn=_G.C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID
    if type(fn)~="function" then return end
    U.Call(_G.C_QuestLog and C_QuestLog.AddQuestWatch,id)
    U.Call(fn,id)
end

-- A detached, unprotected visual viewer: hovering never targets or uses an item.
local P={}
Q.CreaturePreview=P
local function caption(parent,font,x,y,w,h)
    local t=parent:CreateFontString(nil,"OVERLAY",font)
    t:SetPoint("TOPLEFT",x,y);t:SetSize(w,h);t:SetJustifyH("LEFT");t:SetJustifyV("TOP")
    return t
end
local function previewText(ru,en) return Q.Handbook.Text(ru,en) end

function P:Task()
    if self.handbookBrowser then return self.handbookBrowser:Task() end
    if self.farmBrowser then
        local b=self.farmBrowser
        if b.card and b.frame and b.frame:IsShown() and self.owner:IsShown() and Q.UI.tab=="farming" then
            return Q.Farming.PreviewTask(b.card.id,true)
        end
        return
    end
    return Q:CurrentTask()
end

function P:Choices()
    if not Q.state or not Q.snapshot or U.Call(_G.UnitIsDeadOrGhost,"player") then return {},"" end
    if not self.farmBrowser and not self.handbookBrowser and (not Q.UI.tracker:IsShown() or Q.state.char.preferences.compact) then return {},"" end
    local head=self:Task()
    if not head or not self.farmBrowser and not self.handbookBrowser and Q.Waypoints.Target() and not head.farmID and not head.guideID then return {},"" end
    local rows=Q.Guide.PreviewTargets(head,Q.knowledge,Q.snapshot,Q.state.char.preferences)
    local keys={head.farmID and ("farm:"..head.farmID) or tostring(head.id),head.action or "",head.guideID or "",head.guideAction or ""}
    for _,row in ipairs(rows) do keys[#keys+1]=(row.kind or "Npc")..row.id end
    return rows,table.concat(keys,":")
end

function P:Close()
    self.key=nil;self.loading=false;self.loaded=false;self.pinned=false;self.dragX=nil;self.closeAt=nil
    self.loadNPC=nil;self.loadFile=nil;self.retryAt=nil
    if self.icon then self.icon:Hide() end
    if self.frame then self.frame:Hide() end
    if self.model then self.model:SetAlpha(0);U.Call(self.model.ClearModel,self.model) end
end

function P:Refresh()
    local rows,key=self:Choices()
    if not U.Call(_G.InCombatLockdown) then self.eye:SetShown(#rows>0) end
    if self.key and (self.key~=key or #rows==0) then self:Close()
    elseif self.key then self.rows=rows;self:Layout() end
end

function P:Layout()
    local row=self.rows[self.index]
    self.name:SetText(U.Text(row.name));self.role:SetText(row.role)
    self.name:SetHeight(0);local nameHeight=math.max(20,self.name:GetStringHeight());self.name:SetHeight(nameHeight)
    self.role:ClearAllPoints();self.role:SetPoint("TOPLEFT",14,-22-nameHeight)
    self.role:SetHeight(0);local roleHeight=math.max(16,self.role:GetStringHeight());self.role:SetHeight(roleHeight)
    local task=self:Task()
    local details=Q.Guide.PreviewDetails(task,row.id,Q.knowledge,Q.snapshot,row.kind)
    local lines={}
    if not row.kind or row.kind=="Npc" then
        lines[1]=previewText("Уровень: ","Level: ") .. (details.minLevel and (details.minLevel==details.maxLevel and tostring(details.minLevel)
            or details.minLevel .. "–" .. details.maxLevel) or previewText("нет данных","unknown"))
    end
    if details.rankText then lines[#lines+1]=details.rankText end
    if details.farmingText then
        lines[#lines+1]="По гайду для места:\n"..U.Text(details.farmingText)
    elseif #details.loot>0 then
        lines[#lines+1]=previewText("Квестовая добыча:","Quest loot:")
        for i=1,math.min(4,#details.loot) do
            local item=details.loot[i]
            local progress=item.required and (" — " .. item.count .. "/" .. item.required)
                or item.finished and previewText(" — собрано"," — collected") or previewText(" — см. журнал"," — check journal")
            lines[#lines+1]=(item.finished and "✓ " or "• ") .. U.Text(item.name) .. progress
        end
        if #details.loot>4 then lines[#lines+1]=previewText("Ещё в журнале: ","More in journal: ") .. (#details.loot-4) end
    elseif task and task.action=="objective" and not row.kind then
        lines[#lines+1]=previewText("Добыча для этого квеста не указана.","No loot listed for this quest.")
    end
    self.details:SetText(table.concat(lines,"\n"));self.details:SetHeight(0)
    local detailHeight=math.max(16,self.details:GetStringHeight());self.details:SetHeight(detailHeight)
    self.details:ClearAllPoints();self.details:SetPoint("TOPLEFT",14,-30-nameHeight-roleHeight)
    local whereTop=38+nameHeight+roleHeight+detailHeight
    local reason
    self.destination,reason=Q.Guide.PreviewDestination(task,row.id,Q.knowledge,Q.snapshot,Q.state.char.preferences,nil,row.kind)
    local place=self.destination and self.destination.location
    local locationText=place and ((task and task.guideID and previewText("Место встречи:\n","Meeting point:\n")
        or row.kind=="Object" and previewText("Где искать (база):\n","Where to look (database):\n")
        or previewText("Место обитания (база):\n","Spawn location (database):\n")) .. Q.Map:Name(place.mapID)
        .. string.format(" %.1f, %.1f",place.x*100,place.y*100))
        or reason=="indoor" and previewText("Внутри подземелья — путь см. в карточке.","Inside a dungeon — see the quest card for guidance.")
        or reason=="item" and previewText("Способ получения — в подсказке к заданию.","See the quest hint for how to obtain it.")
        or row.kind=="Object" and previewText("Место сбора: нет координат.","Collection location: coordinates unavailable.")
        or previewText("Место обитания: нет координат.","Spawn location: coordinates unavailable.")
    if self.travelFeedback then locationText=locationText .. "\n" .. self.travelFeedback end
    self.where:SetText(locationText);self.where:SetHeight(0)
    local whereHeight=math.max(16,self.where:GetStringHeight());self.where:SetHeight(whereHeight)
    self.where:ClearAllPoints();self.where:SetPoint("TOPLEFT",14,-whereTop)
    local buttonTop=whereTop+whereHeight+6
    self.mapButton:ClearAllPoints();self.mapButton:SetPoint("TOPLEFT",14,-buttonTop)
    self.routeButton:ClearAllPoints();self.routeButton:SetPoint("TOPLEFT",126,-buttonTop)
    self.routeButton:SetShown(not self.referenceOnly)
    for _,button in ipairs({self.mapButton,self.routeButton}) do
        if place then button:Enable() else button:Disable() end
    end
    local modelTop=buttonTop+30
    if self.model then self.model:ClearAllPoints();self.model:SetPoint("TOPLEFT",14,-modelTop) end
    self.icon:ClearAllPoints();self.icon:SetPoint("TOPLEFT",87,-modelTop-16)
    self.status:ClearAllPoints();self.status:SetPoint("TOPLEFT",20,-modelTop-(self.icon:IsShown() and 122 or 70))
    self.hint:ClearAllPoints();self.hint:SetPoint("TOPLEFT",14,-modelTop-216)
    self.page:ClearAllPoints();self.page:SetPoint("TOPLEFT",105,-modelTop-258)
    self.previous:ClearAllPoints();self.previous:SetPoint("TOPLEFT",14,-modelTop-252)
    self.next:ClearAllPoints();self.next:SetPoint("TOPLEFT",214,-modelTop-252)
    self.frame:SetHeight(modelTop+286)
end

function P:Travel(mapOnly)
    if self.referenceOnly and not mapOnly then return end
    if not self.key or not self.frame:IsShown() then return end
    local rows,key=self:Choices()
    local row=self.rows[self.index]
    if key~=self.key or not row or not rows[self.index] or rows[self.index].id~=row.id
        or rows[self.index].kind~=row.kind then self:Close();return end
    self:SetPinned(true)
    if U.Call(_G.InCombatLockdown) then
        self.travelFeedback=Q.PathBridge:Message("combat");self:Layout();return
    end
    -- Revalidate the displayed point and quest relationship at click time.
    local task=Q.Guide.PreviewDestination(self:Task(),row.id,Q.knowledge,Q.snapshot,Q.state.char.preferences,
        self.destination and self.destination.location,row.kind)
    if not task then self.travelFeedback=Q.PathBridge:Message("location");self:Layout();return end
    if mapOnly then Q.Map:Open(task);self.travelFeedback=nil
    else
        local ok,reason=Q.PathBridge:Navigate(task,false)
        self.travelFeedback=ok and (row.kind=="Object" and previewText("Маршрут к этому объекту построен.","Route to this object started.")
            or previewText("Маршрут к этому существу построен.","Route to this creature started.")) or Q.PathBridge:Message(reason)
        Q.UI:Refresh()
    end
    if self.key then self:Layout() end
end

function P:Loaded()
    if not self.key or not self.frame:IsShown() or not self.model then return end
    if not U.ID(self.loadFile or self.loadNPC) then return end
    local file=U.Call(self.model.GetModelFileID,self.model)
    if not U.ID(file) or self.loadFile and file~=self.loadFile then return end
    self.loading=false;self.loaded=true;self.retryAt=nil
    U.Call(self.model.SetPosition,self.model,0,0,0)
    U.Call(self.model.SetPortraitZoom,self.model,0)
    U.Call(self.model.SetCamDistanceScale,self.model,self.zoom)
    U.Call(self.model.SetFacing,self.model,self.facing)
    U.Call(self.model.RefreshCamera,self.model)
    U.Call(self.model.SetAnimation,self.model,0)
    self.model:SetAlpha(1);self.icon:Hide();self.status:Hide()
end

function P:RequestModel()
    if not self.key or not U.ID(self.loadNPC or self.loadFile) or not self.loading then return end
    self.requests=self.requests+1
    self.retryAt=U.Now()+math.min(4,.5*2^(self.requests-1))
    -- Reissue the same ID after the client has filled its creature cache. Do not
    -- ClearModel here: that would restart resource loading on every attempt.
    local ok=pcall(self.loadFile and self.model.SetModel or self.model.SetCreature,self.model,self.loadFile or self.loadNPC)
    if not ok then
        self.loading=false;self.retryAt=nil
        self:Fallback(previewText("Клиент не смог показать эту модель.","The client could not display this model."));return
    end
    self:Loaded()
end

function P:Fallback(message)
    local row=self.rows and self.rows[self.index]
    self.icon:Hide()
    if row and row.kind then
        if self.model then self.model:SetAlpha(0) end
        local itemID=row.itemID
        local fn=_G.C_Item and C_Item.GetItemIconByID or _G.GetItemIcon
        local texture=U.ID(itemID) and U.Call(fn,itemID)
        if texture then
            self.icon:SetTexture(texture);self.icon:Show()
            message=message.."\n"..previewText("Иконка предмета в сумке.","Inventory item icon.")
        end
    end
    self.status:SetText(message);self.status:Show();self:Layout()
end

function P:Load(index)
    self.index=index;self.loaded=false;self.loading=false;self.dragX=nil;self.facing=.35;self.zoom=1
    self.travelFeedback=nil;self.destination=nil
    self.loadNPC=nil;self.loadFile=nil;self.retryAt=nil;self.requests=0;self.icon:Hide()
    local row=self.rows[index]
    self:SetPinned(self.pinned)
    if self.model then self.model:SetAlpha(0);U.Call(self.model.ClearModel,self.model) end
    self:Layout()
    self.page:SetText(index .. " / " .. #self.rows)
    self.previous:SetShown(#self.rows>1);self.next:SetShown(#self.rows>1)
    self.status:SetText(previewText("Загрузка модели…","Loading model…"));self.status:Show()
    if row.kind and not U.ID(row.modelFileID) then
        self:Fallback(row.kind=="Item" and previewText("Так предмет выглядит в сумке.","This is how the item looks in your bags.")
            or previewText("Модель объекта пока не добавлена.","This object's model is not available yet."));return
    end
    if not self.model or type(row.kind and self.model.SetModel or self.model.SetCreature)~="function" or type(self.model.ClearModel)~="function" then
        self:Fallback(previewText("3D-просмотр недоступен в этом клиенте.","3D preview is unavailable in this client."));return
    end
    self.loading=true
    if row.kind then self.loadFile=row.modelFileID else self.loadNPC=row.id end
    self.deadline=U.Now()+12
    self:RequestModel()
end

function P:Open(pin)
    local rows,key=self:Choices()
    if #rows==0 then self:Close();return end
    if self.key==key and self.frame:IsShown() then
        if pin then self:SetPinned(not self.pinned) end
        if not self.loaded and not self.loading then self:Load(self.index) end
        self.closeAt=nil;return
    end
    self.rows=rows;self.key=key;self:SetPinned(pin==true);self.closeAt=nil
    local x=U.Call(self.owner.GetCenter,self.owner)
    local left=U.Number(x) and x>UIParent:GetWidth()/2
    self.frame:ClearAllPoints()
    self.frame:SetPoint(left and "TOPRIGHT" or "TOPLEFT",self.owner,left and "TOPLEFT" or "TOPRIGHT",left and -6 or 6,0)
    self.frame:Show();self:Load(1)
end

function P:SetPinned(value)
    self.pinned=value==true
    local row=self.rows and self.rows[self.index or 1]
    if row and row.kind and not row.modelFileID then
        self.hint:SetText(previewText("< > — другие цели задания.\nКлик по глазику — закрепить; × — закрыть.",
            "< > — other quest targets.\nClick the eye to pin; × to close."));return
    end
    self.hint:SetText(self.pinned and previewText("Окно закреплено. × — закрыть.\nПотяни модель; колесо — масштаб.",
        "Kept open. × to close.\nDrag to rotate; scroll to zoom.")
        or previewText("Клик по глазику — закрепить.\nПотяни модель; колесо — масштаб.",
        "Click the eye to keep open.\nDrag to rotate; scroll to zoom."))
end

function P:Leave()
    if not self.pinned then self.closeAt=U.Now()+.25 end
end

function P:Update(elapsed)
    if not self.key then return end
    if not self.owner:IsVisible() or not self.farmBrowser and not self.handbookBrowser and Q.state.char.preferences.compact then self:Close();return end
    if self.closeAt and not self.pinned and U.Now()>=self.closeAt
        and not U.Call(self.frame.IsMouseOver,self.frame) and not U.Call(self.eye.IsMouseOver,self.eye) then self:Close();return end
    if self.loading then
        self:Loaded()
        if self.loading and U.Now()>=self.deadline then
            self.loading=false;self.retryAt=nil
            self:Fallback(previewText("Модель пока недоступна.\nНаведи на глазик ещё раз, чтобы повторить.",
                "Model not available yet.\nHover over the eye again to retry."))
        elseif self.loading and self.requests<5 and self.retryAt and U.Now()>=self.retryAt then
            self.status:SetText(previewText("Загрузка модели…","Loading model…"));self:RequestModel()
        end
    end
    if self.loaded then
        local x=U.Call(_G.GetCursorPosition)
        if self.dragX and U.Call(_G.IsMouseButtonDown,"LeftButton")==false then self.dragX=nil end
        if self.dragX and U.Number(x) then self.facing=self.facing+(x-self.dragX)*.012;self.dragX=x
        elseif not U.Call(self.model.IsMouseOver,self.model) then self.facing=self.facing+math.min(elapsed,.1)*.25 end
        U.Call(self.model.SetFacing,self.model,self.facing % (2*math.pi))
    end
end

function P:NewFarm(browser,owner,titleButton)
    local viewer={farmBrowser=browser}
    for key,value in pairs(self) do if type(value)=="function" then viewer[key]=value end end
    viewer:Build(owner,titleButton,"QuestPilotFarmCreaturePreview")
    return viewer
end

function P:NewHandbook(browser,owner,frameName)
    local viewer={handbookBrowser=browser}
    for key,value in pairs(self) do if type(value)=="function" then viewer[key]=value end end
    viewer:Build(owner,owner,frameName or "QuestPilotHandbookCreaturePreview")
    viewer.eye:ClearAllPoints();viewer.eye:SetPoint("TOPRIGHT",owner,"TOPRIGHT",-12,-8)
    return viewer
end

function P:Build(owner,titleButton,frameName)
    if self.eye then return end
    self.owner=owner
    local eye=CreateFrame("Button",nil,titleButton,"UIPanelButtonTemplate");self.eye=eye
    eye:SetSize(32,28);eye:SetPoint("TOPRIGHT",titleButton,"TOPRIGHT",-7,-6)
    if eye.CreateLine then
        local points={{-10,0},{-5,4},{0,6},{5,4},{10,0},{5,-4},{0,-6},{-5,-4},{-10,0}}
        for i=1,#points-1 do
            local line=eye:CreateLine(nil,"OVERLAY");line:SetThickness(1.5);line:SetColorTexture(1,.82,.35,1)
            line:SetStartPoint("CENTER",eye,points[i][1],points[i][2]);line:SetEndPoint("CENTER",eye,points[i+1][1],points[i+1][2])
        end
        local pupil=eye:CreateLine(nil,"OVERLAY");pupil:SetThickness(4);pupil:SetColorTexture(1,.82,.35,1)
        pupil:SetStartPoint("CENTER",eye,0,-2);pupil:SetEndPoint("CENTER",eye,0,2)
    else eye:SetText("3D") end
    eye:SetScript("OnEnter",function() if _G.GameTooltip then GameTooltip:Hide() end;self:Open(false) end)
    eye:SetScript("OnLeave",function() self:Leave() end)
    eye:SetScript("OnClick",function() self:Open(true) end)
    eye:Hide()
    frameName=frameName or "QuestPilotCreaturePreview"
    local f=CreateFrame("Frame",frameName,UIParent,_G.BackdropTemplateMixin and "BackdropTemplate" or nil);self.frame=f
    f:SetSize(270,368);f:SetFrameStrata("TOOLTIP");f:SetClampedToScreen(true);f:EnableMouse(true)
    if f.SetBackdrop then
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
        f:SetBackdropColor(.035,.065,.09,.98);f:SetBackdropBorderColor(.3,.7,.7,1)
    end
    self.name=caption(f,"GameFontNormal",14,-14,218,38)
    self.role=caption(f,"GameFontHighlightSmall",14,-56,242,34)
    self.details=caption(f,"GameFontHighlightSmall",14,-94,242,0)
    self.where=caption(f,"GameFontHighlightSmall",14,-110,242,0)
    self.hint=caption(f,"GameFontHighlightSmall",14,-304,242,29)
    self.hint:SetText(previewText("Клик по глазику — закрепить.\nПотяни модель; колесо — масштаб.","Click the eye to keep open.\nDrag to rotate; scroll to zoom."))
    self.page=caption(f,"GameFontHighlightSmall",105,-340,90,20)
    local function control(label,x,y,w,fn)
        local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate");b:SetPoint("TOPLEFT",x,y);b:SetSize(w,24);b:SetText(label)
        b:SetScript("OnClick",fn);return b
    end
    self.close=control("×",236,-8,24,function() self:Close() end)
    self.previous=control("<",14,-334,42,function() self:SetPinned(true);self:Load((self.index-2)%#self.rows+1) end)
    self.next=control(">",214,-334,42,function() self:SetPinned(true);self:Load(self.index%#self.rows+1) end)
    self.mapButton=control(previewText("На карте","Show map"),14,-130,106,function() self:Travel(true) end)
    self.routeButton=control(previewText("Маршрут сюда","Route here"),126,-130,130,function() self:Travel(false) end)
    local ok,model=pcall(CreateFrame,"PlayerModel",nil,f)
    if ok and model then
        self.model=model;model:SetSize(242,206);model:SetPoint("TOPLEFT",14,-94);model:EnableMouse(true);model:EnableMouseWheel(true)
        model:SetScript("OnModelLoaded",function() self:Loaded() end)
        model:SetScript("OnMouseDown",function(_,mouse)
            if mouse=="LeftButton" then self:SetPinned(true);local x=U.Call(_G.GetCursorPosition);self.dragX=U.Number(x) and x or nil end
        end)
        model:SetScript("OnMouseUp",function() self.dragX=nil end)
        model:SetScript("OnMouseWheel",function(_,delta)
            if not self.loaded then return end
            self:SetPinned(true);self.zoom=math.max(.5,math.min(2,self.zoom-delta*.1));U.Call(model.SetCamDistanceScale,model,self.zoom)
        end)
    end
    self.status=caption(f,"GameFontHighlight",20,-164,230,80)
    self.icon=f:CreateTexture(nil,"ARTWORK");self.icon:SetSize(96,96);self.icon:Hide()
    for _,part in ipairs({f,self.close,self.previous,self.next,self.mapButton,self.routeButton,self.model}) do
        part:SetScript("OnEnter",function() self.closeAt=nil end);part:SetScript("OnLeave",function() self:Leave() end)
    end
    f:SetScript("OnUpdate",function(_,elapsed) self:Update(elapsed) end)
    f:SetScript("OnHide",function() self.key=nil;self.loading=false;self.loaded=false;self.pinned=false;self.dragX=nil;self.loadNPC=nil;self.loadFile=nil;self.retryAt=nil
        self.icon:Hide()
        if self.model then self.model:SetAlpha(0);U.Call(self.model.ClearModel,self.model) end
    end)
    f:Hide()
    if _G.UISpecialFrames then table.insert(UISpecialFrames,frameName) end
end
