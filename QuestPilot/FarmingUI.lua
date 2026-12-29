local _,Q=...
local U,B=Q.Util,{offset=0,rows={},all=true,query="",targetFrameName="QuestPilotFarmTargetSquare"}
Q.FarmingUI=B
-- Reuse the handbook's detached secure sword, including combat visibility.
B.SyncTargetButton=Q.HandbookUI.SyncTargetButton
function B:TargetNPC()
    if not self.card or not self.frame or not self.frame:IsVisible() or Q.UI.tab~="farming" or Q.UI.advanced
        or U.Call(_G.UnitIsDeadOrGhost,"player") or Q.UI.settings and Q.UI.settings:IsShown()
        or Q.UI.exportFrame and Q.UI.exportFrame:IsShown() or Q.HintUI.frame and Q.HintUI.frame:IsShown() then return end
    return Q.Guide.ActionNPC(Q.Farming.PreviewTask(self.card.id,true),Q.knowledge,Q.snapshot,Q.state.char.preferences)
end
local function text(parent,font,x,y,w,h)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetJustifyV("TOP");return f
end
local function button(parent,label,x,y,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,28);b:SetText(label);b:SetScript("OnClick",fn);return b
end
local function background(f)
    local t=f:CreateTexture(nil,"BACKGROUND");t:SetAllPoints();t:SetColorTexture(.025,.055,.07,1)
end
function B:Open(id)
    if id then self.selected=id;self.all=true;self.query="";self.category=nil;self.offset=0;self.recommendationContext=nil
        if self.search then self.search:SetText("") end
    end
    Q.MenuUI:Open("farming")
end
function B:Build(parent)
    if self.frame then return end
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",12,-112);f:SetSize(854,491)
    f:SetFrameLevel(parent:GetFrameLevel()+5);f:EnableMouse(true);background(f);self.frame=f
    text(f,"GameFontNormalLarge",12,-6,600,25):SetText(Q.Locale.Translate("Рекомендуемые места фарма"))
    self.preview=Q.CreaturePreview:NewFarm(self,parent,f)
    self.modelNotice=text(f,"GameFontHighlightSmall",620,-12,175,20)
    self.version=text(f,"GameFontHighlightSmall",12,-34,820,22)
    self.search=CreateFrame("EditBox",nil,f,"InputBoxTemplate");self.search:SetPoint("TOPLEFT",18,-63);self.search:SetSize(246,26)
    self.search:SetAutoFocus(false);self.search:SetMaxLetters(100)
    self.search:SetScript("OnTextChanged",function(b)
        local query=b:GetText() or ""
        if self.query~=query then self.selected=nil end
        self.query=query;self.offset=0;self:Refresh()
    end)
    self.search:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    self.filter=button(f,"",284,-61,182,function() self.all=not self.all;self.offset=0;self.selected=nil;self:Refresh() end)
    self.categoryButton=button(f,"",474,-61,201,function()
        local categories={false,"Прокачка","Материалы","Редкая добыча","Подземелья","Рыбалка","Кулинария","Снятие шкур","Ресурсы"}
        local at=1;for i,v in ipairs(categories) do if v==self.category then at=i end end
        self.category=categories[at%#categories+1];self.selected=nil;self.offset=0;self:Refresh()
    end)
    self.reset=button(f,Q.Locale.Translate("Сбросить"),683,-61,147,function() self.all=true;self.category=nil;self.query="";self.selected=nil;self.offset=0;self.search:SetText("");self:Refresh() end)
    text(f,"GameFontHighlightSmall",12,-94,253,18):SetText(Q.Locale.Translate("Поиск: место, предмет, RU / EN"))
    for i=1,7 do
        local r=CreateFrame("Button",nil,f);r:SetPoint("TOPLEFT",12,-118-(i-1)*43);r:SetSize(253,41)
        r.bg=r:CreateTexture(nil,"BACKGROUND");r.bg:SetAllPoints()
        r.title=text(r,"GameFontHighlightSmall",7,-4,239,22);r.status=text(r,"GameFontHighlightSmall",7,-25,239,14)
        r:SetScript("OnClick",function(row) self.selected=row.card.id;self:Refresh();self.scroll:SetVerticalScroll(0) end)
        self.rows[i]=r
    end
    self.prev=button(f,"<",12,-424,47,function() self.offset=math.max(0,self.offset-7);self.selected=nil;self:Refresh() end)
    self.count=text(f,"GameFontHighlightSmall",68,-432,138,20)
    self.next=button(f,">",218,-424,47,function() self.offset=self.offset+7;self.selected=nil;self:Refresh() end)
    self.empty=text(f,"GameFontHighlight",20,-125,236,250)
    self.destination=button(f,"",283,-102,546,function()
        if not self.card or #(self.card.destinations or {})<2 then return end
        self.pointIndex=(self.pointIndex or 1)%#self.card.destinations+1;self:Refresh()
    end)
    self.scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate");self.scroll:SetPoint("TOPLEFT",285,-137);self.scroll:SetSize(530,277)
    self.body=CreateFrame("Frame",nil,self.scroll);self.body:SetSize(522,311);self.scroll:SetScrollChild(self.body)
    self.details=text(self.body,"GameFontHighlight",0,0,522,0)
    self.go=button(f,"",283,-424,190,function() if self.card then Q.Farming.Start(self.card.id,self.pointIndex) end end)
    self.map=button(f,Q.Locale.Translate("Карта игры"),480,-424,120,function() if self.card then Q.Map:Open(Q.Farming.Task(self.card,self.pointIndex)) end end)
    self.images=button(f,Q.Locale.Translate("Карты и иллюстрации"),607,-424,222,function() self:ShowImage(1) end)
    self.back=button(f,Q.Locale.Translate("Вернуться к квестам"),12,-460,253,function() if Q.Farming.Stop() then Q.MenuUI:Open("route") end end)
    button(f,Q.Locale.Translate("Открыть гайд / источник"),283,-460,260,function()
        if self.card then Q.UI:Export(Q.Farming.SourceText(self.card),Q.Locale.Translate("Источник места фарма")) end
    end)
    button(f,Q.Locale.Translate("Своя точка на карте"),551,-460,278,function() Q.TravelUI:OpenWaypoint() end)
    f:SetScript("OnHide",function() if self.viewer then self.viewer:Hide() end;if self.preview then self.preview:Close() end;self:SyncTargetButton() end)
    f:SetScript("OnUpdate",function(_,elapsed)
        self.actorElapsed=(self.actorElapsed or 0)+elapsed
        if self.actorElapsed<.2 then return end
        self.actorElapsed=0;self.preview:Refresh();self:SyncTargetButton()
    end)
    f:Hide()
end

function B:ShowImage(index)
    if not self.card or #self.card.images==0 then return end
    if not self.viewer then
        local f=CreateFrame("Frame",nil,UIParent);f:SetSize(660,650);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:EnableMouse(true);background(f)
        self.viewer=f;self.imageTitle=text(f,"GameFontNormal",18,-12,594,43)
        button(f,"×",615,-10,28,function() f:Hide() end)
        self.picture=f:CreateTexture(nil,"ARTWORK")
        self.caption=text(f,"GameFontHighlightSmall",78,-609,505,28)
        button(f,"<",18,-604,47,function() self:ShowImage(self.imageIndex-1) end)
        button(f,">",595,-604,47,function() self:ShowImage(self.imageIndex+1) end)
    end
    self.imageIndex=(index-1)%#self.card.images+1
    local im=self.card.images[self.imageIndex];local scale=math.min(620/im.width,535/im.height)
    self.picture:ClearAllPoints();self.picture:SetPoint("TOP",self.viewer,"TOP",0,-60)
    self.picture:SetSize(im.width*scale,im.height*scale);self.picture:SetTexture(im.path)
    self.picture:SetTexCoord(0,im.width/512,0,im.height/512)
    self.imageTitle:SetText(U.Text(self.card.title))
    self.caption:SetText(Q.Locale.Translate("Иллюстрация ")..self.imageIndex.." / "..#self.card.images..Q.Locale.Translate(" · стр. ")..im.page.." · V"..Q.FarmingData.version)
    self.viewer:Show()
end

function B:Refresh()
    self:Build(Q.UI.frame)
    local visible=Q.UI.tab=="farming" and not Q.UI.advanced
    self.frame:SetShown(visible);if not visible then self.preview:Close();self:SyncTargetButton();return end
    local s=Q.snapshot or {}
    local searching=type(self.query)=="string" and self.query:find("%S")~=nil
    local context=table.concat({tostring(s.level),tostring(s.faction),tostring(s.position and s.position.mapID)},":")
    local recommendationsChanged=not searching and self.recommendationContext~=nil and self.recommendationContext~=context
    if recommendationsChanged then
        self.selected=nil;self.offset=0
    end
    self.recommendationContext=context
    local cards=Q.Farming.List(s,self.query,self.all,self.category)
    self.version:SetText(Q.Handbook.Text("Публичная сборка · собственные точки доступны", "Public build · custom waypoints available"))
    self.filter:SetText(searching and Q.Locale.Translate("Поиск: все уровни") or self.all and Q.Locale.Translate("Все уровни") or Q.Locale.Translate("Для моего уровня"))
    if searching then self.filter:Disable() else self.filter:Enable() end
    self.categoryButton:SetText(Q.Locale.Translate(self.category) or Q.Locale.Translate("Все способы"))
    self.offset=math.max(0,math.min(self.offset,math.max(0,math.floor((#cards-1)/7)*7)))
    local selected
    for i,c in ipairs(cards) do if c.id==self.selected then selected=c;self.offset=math.floor((i-1)/7)*7;break end end
    selected=selected or cards[self.offset+1]
    if self.card~=selected or recommendationsChanged then
        local _,nearest
        if selected then _,nearest=Q.Farming.LocalDestination(selected,s) end
        self.pointIndex=nearest or 1
        local activePoint=Q.state and Q.state.char.waypoint
        if selected and activePoint and activePoint.farmID==selected.id then self.pointIndex=activePoint.farmPointIndex or 1 end
        self.scroll:SetVerticalScroll(0);if self.viewer then self.viewer:Hide() end
    end
    self.card=selected;self.selected=selected and selected.id
    self.preview:Refresh()
    self:SyncTargetButton()
    self.modelNotice:SetText(selected and #(selected.creatures or {})==0 and Q.Locale.Translate("Вид существа не указан") or "")
    local active=Q.Farming.Active()
    for i,r in ipairs(self.rows) do
        local card=cards[self.offset+i];r.card=card;r:SetShown(card~=nil)
        if card then
            local band=Q.Farming.Band(card,s)
            local label=({now="По уровню",soon="Чуть сложнее",later="На будущее",lower="Проще",unknown="Уровень не указан"})[band]
            local here=Q.Farming.InCurrentZone(card,s)
            local place=not U.Location(s.position) and "Зона неизвестна" or here and (#(card.destinations or {})==0 and "Здесь, по карте" or "Здесь") or #(card.destinations or {})==0 and "По карте" or "Другая зона"
            r.title:SetText(U.Text(card.title));r.status:SetText((card.level and (card.level.."+ | ") or "")..Q.Locale.Translate(active==card and "Веду" or label).." | "..Q.Locale.Translate(place))
            r.bg:SetColorTexture(card==selected and .25 or .05,card==selected and .20 or .11,.10,1)
        end
    end
    self.count:SetText(#cards>0 and ((self.offset+1).."–"..math.min(self.offset+7,#cards).." / "..#cards) or Q.Locale.Translate("0 мест"))
    local empty=""
    if #cards==0 then
        if Q.FarmingData.publicUnavailable then
            empty=Q.Handbook.Text("Каталог платного гайда не входит в публичную сборку.\n\nДля своего маршрута нажми «Своя точка на карте».", "The paid guide catalog is not included in this public build.\n\nUse Custom map waypoint to navigate to your own destination.")
        elseif not self.all and #Q.Farming.List(s,self.query,true,self.category)>0 then
            empty=Q.Locale.Translate("По этим фильтрам мест нет.\n\nСовпадения есть вне фильтра твоего уровня. Нажми «Все уровни», чтобы увидеть их и требования.")
        elseif self.category and #Q.Farming.List(s,self.query,true)>0 then
            empty=Q.Locale.Translate("По этим фильтрам мест нет.\n\nСовпадения скрыты фильтрами. Нажми «Сбросить», чтобы показать все способы и уровни.")
        elseif type(self.query)=="string" and self.query:find("%S") then
            empty=Q.Locale.Translate("По запросу мест нет.\n\nПопробуй название зоны, моба или добычи. Можно писать без апострофов и дефисов. Очисти поиск или нажми «Сбросить».")
        else
            empty=Q.Locale.Translate("По этим фильтрам мест нет.\n\nНажми «Сбросить», чтобы показать все места из гайда.")
        end
    end
    self.empty:SetText(empty)
    self.details:SetText(selected and Q.Farming.Details(selected,s) or Q.Locale.Translate("Выбери место в списке слева."))
    self.body:SetHeight(math.max(311,self.details:GetStringHeight()+18))
    local dest,index=Q.Farming.Destination(selected,self.pointIndex)
    if not dest then self.pointIndex=1;dest,index=Q.Farming.Destination(selected,1) end
    local task=Q.Farming.Task(selected,self.pointIndex);self.go:SetShown(task~=nil);self.map:SetShown(task~=nil)
    self.destination:SetText(dest and (Q.Locale.Translate("Участок ")..index.."/"..#selected.destinations..": "..U.Text(dest.name)) or Q.Locale.Translate("Нет подтверждённой точки — смотри карту и пояснение"))
    if dest and #selected.destinations>1 then self.destination:Enable() else self.destination:Disable() end
    self.go:SetText(dest and dest.kind=="entrance" and Q.Locale.Translate("Вести ко входу") or Q.Locale.Translate("Вести к месту"))
    self.images:SetShown(selected~=nil and #selected.images>0)
    self.back:SetShown(active~=nil)
end
