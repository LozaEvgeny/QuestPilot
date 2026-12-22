local _,Q=...
local A,S,D,M=Q.DungeonAtlas,Q.JournalTheme,Q.DungeonUI,Q.MenuUI
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function label(parent,x,y,w,h,size,ink)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetPoint("TOPLEFT",x,y);t:SetSize(w,h);t:SetJustifyH("LEFT");t:SetJustifyV("TOP");S.Font(t,size or 12,ink);return t
end
local function place(f,x,y,w,h) f:ClearAllPoints();f:SetPoint("TOPLEFT",x,y);if w then f:SetSize(w,h) end end
local function button(parent,title,x,y,w,fn,primary)
    local b=CreateFrame("Button",nil,parent);b:SetSize(w,29);b:SetPoint("TOPLEFT",x,y)
    b.text=label(b,8,-7,w-16,18,12);b.text:SetJustifyH("CENTER")
    function b:SetText(v) self.text:SetText(v) end
    function b:GetText() return self.text:GetText() end
    b:SetText(title);b:SetScript("OnClick",fn);S.Button(b,primary);return b
end
local function scroller(parent,x,y,w,h)
    local f=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate");place(f,x,y,w,h)
    local body=CreateFrame("Frame",nil,f);body:SetSize(w-8,h);f:SetScrollChild(body);return f,body
end
local function paint(f,r,g,b,a)
    if not f.qpFill then f.qpFill=f:CreateTexture(nil,"BACKGROUND",nil,-5);f.qpFill:SetAllPoints() end
    f.qpFill:SetColorTexture(r,g,b,a or 1)
end
local function hide(rows) for _,f in ipairs(rows) do f:Hide() end end
local function tooltip(owner,title,body)
    if not _G.GameTooltip then return end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:SetText(title)
    if body then GameTooltip:AddLine(body,1,.9,.7,true) end;GameTooltip:Show()
end
local function leave() if _G.GameTooltip then GameTooltip:Hide() end end

local X={section="quests",bossRows={},lootRows={},pins={},mapTiles={},wing=1,floor=1}
Q.DungeonAtlasUI=X
function X:Select(section)
    self.section=section;self.menu:Hide();self.lootScroll:SetVerticalScroll(0);M:Refresh()
end
function X:Boss(boss)
    self.bossKey=boss.key;self.section="bosses";self.menu:Hide();self.lootScroll:SetVerticalScroll(0);M:Refresh()
end
function X:Map(boss)
    if boss and boss.pin then self.floor=boss.pin.floor;self.bossKey=boss.key end
    self.section="map";self.menu:Hide();M:Refresh()
end
function X:Build()
    if self.frame then return end
    local f=CreateFrame("Frame",nil,D.frame);place(f,12,-143,822,384);self.frame=f
    S.Panel(f);paint(f,.055,.046,.033)
    self.nav={}
    for i,v in ipairs({{"quests",T("Задания","Quests")},{"bosses",T("Боссы и добыча","Bosses & loot")},{"map",T("Карта","Map")},{"bis",T("Мой BiS","My BiS")}}) do
        local key=v[1];self.nav[key]=button(D.frame,v[2],312+(i-1)*130,-101,124,function() self:Select(key) end)
    end
    self.wingButton=button(f,"",8,-6,200,function()
        self.wing=self.wing%math.max(1,#self.data.names)+1;self.floor=1;self.bossKey=nil;self.bossScroll:SetVerticalScroll(0);M:Refresh()
    end)
    self.bossScroll,self.bossBody=scroller(f,8,-43,200,328)
    self.detail=CreateFrame("Frame",nil,f);place(self.detail,236,-7,578,370)
    self.portrait=self.detail:CreateTexture(nil,"ARTWORK");place(self.portrait,0,0,52,52)
    self.bossTitle=label(self.detail,64,-2,310,44,18)
    self.bossMeta=label(self.detail,64,-45,500,20,11)
    self.toMap=button(self.detail,T("Босс на карте","Boss on map"),384,0,185,function() self:Map(self.selectedBoss) end)
    self.specButton=button(self.detail,"",0,-75,568,function() self.menu:SetShown(not self.menu:IsShown()) end)
    self.lootScroll,self.lootBody=scroller(self.detail,0,-112,550,249)
    self.empty=label(f,247,-146,548,120,14)
    self.menu=CreateFrame("Frame",nil,self.detail);place(self.menu,0,-106,568,190)
    self.menu:SetFrameLevel(self.detail:GetFrameLevel()+20);self.menu:EnableMouse(true);paint(self.menu,.065,.05,.03);S.Border(self.menu,true)
    self.options={};self.menu:Hide()
    self.mapFrame=CreateFrame("Frame",nil,f);place(self.mapFrame,250,-8,560,373);S.Paper(self.mapFrame)
    self.floorButton=button(f,"",8,-6,200,function()
        self.floor=self.floor%math.max(1,#self.data.floors)+1;M:Refresh()
    end)
    self.mapHelp=label(self.mapFrame,22,-18,515,100,14,true)
    f:RegisterEvent("GET_ITEM_INFO_RECEIVED");pcall(f.RegisterEvent,f,"PLAYER_TALENT_UPDATE");pcall(f.RegisterEvent,f,"TRAIT_CONFIG_UPDATED")
    f:SetScript("OnEvent",function() if f:IsVisible() then self.dirty=true end end)
    f:SetScript("OnUpdate",function(_,elapsed)
        if not self.dirty then return end
        self.delay=(self.delay or 0)+elapsed
        if self.delay>.25 then self.dirty=nil;self.delay=0
            if self.section=="bosses" and self.selectedBoss then self:Loot(self.selectedBoss) end
        end
    end)
    f:Hide()
end
function X:Loot(boss)
    hide(self.lootRows)
    local pref=Q.state.char.preferences;local spec=A.Spec(pref.journalLootSpec or "all")
    local options=A.Specs()
    for i,value in ipairs(options) do
        local b=self.options[i]
        if not b then b=button(self.menu,"",7,-7-(i-1)*31,554,function(row)
            Q.state.char.preferences.journalLootSpec=row.value;self.menu:Hide();self.lootScroll:SetVerticalScroll(0);self:Loot(self.selectedBoss)
        end);self.options[i]=b end
        b.value=value.id;b:SetText((value.id==spec.id and "> " or "")..value.name);b:Show()
    end
    for i=#options+1,#self.options do self.options[i]:Hide() end
    self.menu:SetHeight(14+#options*31)
    local n,pending=0,0
    for _,item in ipairs(boss.loot) do
        local info=A.Item(item);local relevant,reason=A.Relevant(info,spec)
        if relevant then
            n=n+1;if reason=="pending" then pending=pending+1 end
            local b=self.lootRows[n]
            if not b then
                b=CreateFrame("Button",nil,self.lootBody);b:SetSize(533,57);S.Border(b);paint(b,.105,.078,.045)
                b.icon=b:CreateTexture(nil,"ARTWORK");place(b.icon,8,-8,40,40)
                b.title=label(b,60,-8,460,22,13);b.kind=label(b,60,-32,460,18,11)
                b:SetScript("OnEnter",function(row)
                    if _G.GameTooltip and row.item then GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:SetHyperlink("item:"..row.item.id);GameTooltip:Show() end
                end);b:SetScript("OnLeave",leave)
                b:SetScript("OnClick",function(row)
                    if row.item and _G.IsModifiedClick and IsModifiedClick("CHATLINK") and _G.HandleModifiedItemClick and row.item.link then HandleModifiedItemClick(row.item.link) end
                end)
                self.lootRows[n]=b
            end
            place(b,0,-(n-1)*63);b.item=info;b.icon:SetTexture(info.icon)
            local colors={[0]="aaaaaa",[1]="f2e6cc",[2]="4fe64f",[3]="5cb2ff",[4]="bd87ff",[5]="ff9b42"}
            b.title:SetText("|cff"..(colors[info.quality] or "f2e6cc")..info.name.."|r")
            b.kind:SetText(info.kind..(not info.loaded and T(" · загрузка данных…"," · loading data…") or ""));b:Show()
        end
    end
    self.lootBody:SetHeight(math.max(249,n*63))
    self.specButton:SetText(T("Добыча: ","Loot: ")..spec.name.."   ·   "..n.." / "..#boss.loot.."   v")
    self.specButton:SetScript("OnEnter",function(b)
        tooltip(b,T("Фильтр специализации","Specialization filter"),
            spec.id=="auto" and not spec.role and T("Ведущая ветка талантов не определена. Показаны все предметы; выбери ветку вручную.","No dominant talent tree detected. All items are shown; choose a tree manually.")
            or T("Отбор по типу экипировки и характеристикам. Неизвестные и смешанные характеристики остаются видимыми. Это не рейтинг лучшей экипировки.","Filters by equipment type and stats. Unknown and mixed stats remain visible. This is not a best-in-slot ranking."))
    end);self.specButton:SetScript("OnLeave",leave)
    self.empty:SetShown(n==0)
    self.empty:SetText(#boss.loot==0 and T("Добыча этой встречи пока не описана в источнике.","No loot is documented for this encounter yet.")
        or T("Нет предметов под выбранную специализацию. Выбери «Вся добыча», чтобы увидеть полный список.","No items match this specialization. Choose All loot to see the full list."))
end
function X:BossList()
    hide(self.bossRows)
    for i,boss in ipairs(self.data.bosses) do
        local b=self.bossRows[i]
        if not b then
            b=CreateFrame("Button",nil,self.bossBody);b:SetSize(188,65);S.Border(b)
            b.icon=b:CreateTexture(nil,"ARTWORK");place(b.icon,8,-13,36,36)
            b.title=label(b,52,-9,129,33,12);b.order=label(b,52,-45,129,17,10)
            b:SetScript("OnClick",function(row) self:Boss(row.boss) end)
            self.bossRows[i]=b
        end
        b.boss=boss;place(b,0,-(i-1)*71);A.Portrait(b.icon,boss);b.title:SetText(boss.name)
        b.order:SetText(boss.order and T("Встреча ","Encounter ")..boss.order or T("Без отметки на карте","Not placed on map"))
        paint(b,boss.key==self.bossKey and .28 or .12,boss.key==self.bossKey and .19 or .085,.045);b:Show()
    end
    self.bossBody:SetHeight(math.max(328,#self.data.bosses*71))
end
function X:Pin(index,x,y,caption,title,fn,selected)
    local b=self.pins[index]
    if not b then
        b=CreateFrame("Button",nil,self.mapFrame);b:SetSize(26,26)
        b.ring=b:CreateTexture(nil,"BACKGROUND");b.ring:SetAllPoints();b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        b.disc=b:CreateTexture(nil,"ARTWORK");b.disc:SetPoint("TOPLEFT",3,-3);b.disc:SetSize(20,20);b.disc:SetColorTexture(.10,.065,.025,.95)
        b.text=label(b,1,-5,24,20,12);b.text:SetJustifyH("CENTER")
        b:SetScript("OnLeave",leave);self.pins[index]=b
    end
    b:ClearAllPoints();b:SetPoint("CENTER",self.mapFrame,"TOPLEFT",x*560,-y*373)
    b.text:SetText(caption);b.text:SetTextColor(selected and .4 or 1,selected and 1 or .85,.35)
    b:SetScript("OnEnter",function(row) tooltip(row,title,T("Нажми, чтобы открыть","Click to open")) end)
    b:SetScript("OnClick",fn);b:Show()
end
function X:DrawMap()
    hide(self.mapTiles);hide(self.pins)
    local f=self.data.floors[self.floor];self.mapHelp:Hide()
    self.floorButton:SetText(T("Этаж ","Floor ")..self.floor.." / "..math.max(1,#self.data.floors)..(#self.data.floors>1 and "   >" or ""))
    self.floorButton:SetScript("OnEnter",function(b) tooltip(b,f and f.label~="" and f.label or T("Этаж подземелья","Dungeon floor")) end)
    self.floorButton:SetScript("OnLeave",leave)
    if not f or (not f.texture and not f.tiles and not f.copy) then
        self.mapHelp:SetText(T("Карта этого подземелья пока недоступна. «Вход и подготовка» покажет, как попасть внутрь.","This dungeon map is not available yet. Entrance & preparation shows how to get inside."));self.mapHelp:Show();return
    end
    local function tile(i,texture,x,y,w,h,right,bottom)
        local t=self.mapTiles[i]
        if not t then t=self.mapFrame:CreateTexture(nil,"ARTWORK",nil,-2);self.mapTiles[i]=t end
        place(t,x,-y,w,h);t:SetTexture(texture);t:SetTexCoord(0,right or 1,0,bottom or 1);t:Show()
    end
    if f.texture then tile(1,f.texture,0,0,560,373,f.right,f.bottom)
    elseif f.copy then tile(1,f.copy,0,0,560,373,1002/1024,668/1024)
    else
        -- The client map is 1002 x 668 visible pixels in a 4x3 256px tile grid.
        -- Crop the final row/column; pins use the same visible rectangle.
        local api=_G.C_Map or {}
        local layers=Q.Util.Call(api.GetMapArtLayers,f.uiMapID)
        local textures=Q.Util.Call(api.GetMapArtLayerTextures,f.uiMapID,1)
        local layer=type(layers)=="table" and layers[1]
        if type(layer)=="table" and type(textures)=="table" and #textures>0 and #textures<=64 then
            local lw,lh,tw,th=tonumber(layer.layerWidth),tonumber(layer.layerHeight),tonumber(layer.tileWidth),tonumber(layer.tileHeight)
            if lw and lh and tw and th and lw>0 and lh>0 and tw>0 and th>0 then
                local cols=math.ceil(lw/tw)
                for i,path in ipairs(textures) do
                    local col,row=(i-1)%cols,math.floor((i-1)/cols)
                    local w,h=math.min(tw,lw-col*tw),math.min(th,lh-row*th)
                    if w>0 and h>0 then tile(i,A.Texture(path),col*tw/lw*560,row*th/lh*373,w/lw*560,h/lh*373,w/tw,h/th) end
                end
            else textures=nil end
        else textures=nil end
        if not textures then for i=1,12 do
            local col,row=(i-1)%4,math.floor((i-1)/4)
            local w,h=math.min(256,1002-col*256),math.min(256,668-row*256)
            tile(i,f.tiles..i,col*256/1002*560,row*256/668*373,w/1002*560,h/668*373,w/256,h/256)
        end end
    end
    local n=0
    for _,pin in ipairs(self.data.pins) do if pin.floor==self.floor then
        n=n+1;local boss=pin.boss
        self:Pin(n,pin.x,pin.y,tostring(pin.order),boss.name,function() self:Boss(boss) end,boss.key==self.bossKey)
    end end
    local e=self.data.entrance
    if e and e.floor==self.floor then n=n+1;self:Pin(n,e.x,e.y,"E",T("Вход","Entrance"),function() X:Select("quests");D.overview=true;M:Refresh() end) end
    for _,v in ipairs(self.data.transitions) do if v.floor==self.floor then
        n=n+1;local target=v.to;self:Pin(n,v.x,v.y,">",T("На этаж ","Go to floor ")..target,function() self.floor=target;M:Refresh() end)
    end end
end
function X:Refresh()
    self:Build();local visible=not D.catalog
    for key,b in pairs(self.nav) do b:SetShown(visible);b.text:SetTextColor(unpack(key==self.section and {1,.81,.38} or S.ivory)) end
    if Q.DungeonBiSUI then Q.DungeonBiSUI:Refresh(visible and self.section=="bis") end
    self.frame:SetShown(visible and self.section~="quests" and self.section~="bis")
    if visible and self.section=="bis" then
        for _,f in ipairs({D.listScroll,D.readScroll,D.collect,D.follow,D.skip,D.hint,D.map,D.search,D.searchHint}) do f:Hide() end
        D.sourceNote:SetText(Q.Locale.Translate("Три комплекта энха с двуручкой до Barrow Deeps. Принадлежность к комплекту не означает, что вещь лучше надетой."))
        self.menu:Hide();return
    end
    if not visible or self.section=="quests" then self.menu:Hide();return end
    if self.key~=D.key then self.key=D.key;self.wing=1;self.floor=1;self.bossKey=nil end
    self.data=A.Data(D.key,self.wing)
    self.empty:Hide();self.menu:Hide()
    D.listScroll:Hide();D.readScroll:Hide();D.collect:Hide();D.follow:Hide();D.skip:Hide();D.hint:Hide();D.map:Hide();D.search:Hide();D.searchHint:Hide()
    self.wingButton:Show();self.floorButton:SetShown(self.section=="map")
    place(self.floorButton,8,-343,200,29)
    self.bossScroll:SetHeight(self.section=="map" and 291 or 328)
    self.wingButton:SetText(#self.data.names>1 and T("Крыло ","Wing ")..self.wing.." / "..#self.data.names.."  >" or T("Встречи · ","Encounters · ")..#self.data.bosses)
    self.wingButton:SetScript("OnEnter",function(b) tooltip(b,self.data.label or "",#self.data.names>1 and T("Нажми для следующего крыла","Click for the next wing") or nil) end)
    self.wingButton:SetScript("OnLeave",leave)
    self.detail:SetShown(self.section=="bosses");self.mapFrame:SetShown(self.section=="map")
    self.selectedBoss=nil
    for _,boss in ipairs(self.data.bosses) do if boss.key==self.bossKey then self.selectedBoss=boss end end
    self.selectedBoss=self.selectedBoss or self.data.bosses[1]
    if self.selectedBoss then self.bossKey=self.selectedBoss.key end
    self:BossList()
    if not self.data.available or not self.data.name then
        self.detail:Hide();self.mapFrame:Hide();self.empty:Show()
        self.empty:SetText(not self.data.available and T("Для карт и добычи включи установленный ForeverDungeonJournal и перезапусти WoW. Задания и маршруты QuestPilot доступны и без него.","Enable the installed ForeverDungeonJournal and restart WoW for maps and loot. QuestPilot quests and routes work without it.") or T("Источник пока не содержит данных для этого подземелья.","The source has no data for this dungeon yet."));return
    end
    if self.section=="map" then self:DrawMap()
    elseif self.selectedBoss then
        local boss=self.selectedBoss;A.Portrait(self.portrait,boss);self.bossTitle:SetText(boss.name)
        self.bossMeta:SetText((boss.order and T("Встреча ","Encounter ")..boss.order.."   ·   " or "")..(boss.level and T("Уровень ","Level ")..boss.level or self.data.label))
        self.toMap:SetShown(boss.pin~=nil);self:Loot(boss)
    else self.detail:Hide();self.empty:Show();self.empty:SetText(T("Список встреч пока не добавлен в источник.","Encounters have not been documented yet.")) end
    D.sourceNote:SetText(T("Карты и добыча: ForeverDungeonJournal. Номера — порядок встреч; нажми на босса для подробностей.","Maps and loot: ForeverDungeonJournal. Numbers indicate encounter order; click a boss for details."))
end

-- Adapt the existing journal view rather than replacing its quest model or
-- route actions. All read/advance/restore guards remain in DungeonUI.
local oldBuild=D.Build
function D:Build()
    oldBuild(self)
    if self.atlasStyled then return end;self.atlasStyled=true
    self.frame:SetHeight(591);self.frame.bg:SetColorTexture(.055,.045,.032,1);S.Panel(self.frame)
    self.hero=self.frame:CreateTexture(nil,"BACKGROUND",nil,1);place(self.hero,12,-1,820,86)
    self.hero:SetAlpha(.65)
    self.heroShade=self.frame:CreateTexture(nil,"BACKGROUND",nil,2);place(self.heroShade,12,-1,820,86);self.heroShade:SetColorTexture(.045,.027,.012,.72)
    place(self.back,18,-9,165,27);place(self.heading,207,-10,390,26);S.Font(self.heading,21)
    place(self.subheading,207,-43,390,38);S.Font(self.subheading,11)
    place(self.search,18,-104,264,23);place(self.searchHint,24,-109,250,16)
    place(self.entrance,607,-9,217,28);place(self.filter,607,-9,217,28);place(self.turnins,607,-49,217,28)
    place(self.catalogScroll,12,-143,810,384);place(self.listScroll,12,-143,270,384);place(self.readScroll,312,-143,510,384)
    place(self.collect,12,-541,270,29);place(self.follow,312,-541,160,29);place(self.skip,480,-541,164,29);place(self.hint,652,-541,100,29);place(self.map,760,-541,70,29)
    place(self.returnRoute,312,-541,230,29);place(self.sourceNote,12,-578,820,16)
    self.paper=CreateFrame("Frame",nil,self.frame);place(self.paper,306,-137,528,396);S.Paper(self.paper)
    -- The paper must be above the opaque journal surface and below the
    -- scrolling text, rather than sharing its parent's drawing level.
    self.paper:SetFrameLevel(self.frame:GetFrameLevel()+1);self.readScroll:SetFrameLevel(self.frame:GetFrameLevel()+2)
    for _,b in ipairs({self.back,self.entrance,self.filter,self.turnins,self.collect,self.follow,self.skip,self.hint,self.map,self.returnRoute}) do S.Button(b,b==self.collect or b==self.follow) end
    self.entrance:SetScript("OnClick",function()
        local wasQuest=X.section=="quests"
        X.section="quests";self.overview=not wasQuest or not self.overview;self.readScroll:SetVerticalScroll(0);M:Refresh()
    end)
    for _,v in ipairs({self.title,self.badge,self.chainHeading,self.stageInfo,self.overviewText}) do S.Font(v,v==self.title and 18 or 12,true) end
    X:Build()
end
local oldCard=D.Card
function D:Card(parent,index,isDungeon)
    local b=oldCard(self,parent,index,isDungeon)
    if not b.qpArtStyled then
        S.Border(b,true);b.qpArtStyled=true
        if isDungeon then
            b.art:SetAlpha(1)
            b.caption=b:CreateTexture(nil,"ARTWORK");place(b.caption,1,-110,390,35);b.caption:SetColorTexture(.025,.018,.01,.88)
            b.titleBand=b:CreateTexture(nil,"BACKGROUND",nil,2);place(b.titleBand,1,-1,390,37);b.titleBand:SetColorTexture(.025,.018,.01,.72)
            S.Font(b.title,17);S.Font(b.status,11);S.Font(b.progress,11)
            b:SetScript("OnEnter",function(row) row.titleBand:SetColorTexture(.12,.065,.015,.88) end)
            b:SetScript("OnLeave",function(row) row.titleBand:SetColorTexture(.025,.018,.01,.72) end)
        else S.Font(b.title,13);S.Font(b.status,11);S.Font(b.progress,11) end
    end
    return b
end
local oldCatalog=D.ShowCatalog
function D:ShowCatalog(entries)
    oldCatalog(self,entries)
    self.subheading:SetText(T("Атлас приключений\nЗадания · боссы · добыча · карты","Adventure atlas\nQuests · bosses · loot · maps"))
    local n=0
    for _,b in ipairs(self.tiles) do if b:IsShown() then
        n=n+1;b:SetSize(392,146);place(b,(n-1)%2*402,-math.floor((n-1)/2)*157);b.accent:SetHeight(146)
        place(b.title,13,-10,364,26);place(b.status,12,-118,155,18);place(b.progress,169,-118,211,18)
        b.progress:SetJustifyH("RIGHT")
        local art,crop=A.Art(b.entry.key);b.art:SetTexture(art);b.art:SetShown(art~=nil);b.art:SetTexCoord(unpack(crop))
        if not art then b.bg:SetColorTexture(.17,.12,.06,1) end
        local list=Q.DungeonBrowser.Journal(b.entry.route,Q.knowledge,Q.snapshot,Q.state.char.preferences)
        b.progress:SetText(T("Задания ","Quests ")..list.completed.." / "..#list.rows.."  "..S.Status(#list.rows>0 and list.completed==#list.rows))
    end end
    self.catalogBody:SetHeight(math.max(384,math.ceil(n/2)*157))
end
local oldQuest=D.ShowQuest
function D:ShowQuest(row)
    oldQuest(self,row)
    self.now.bg:SetColorTexture(.25,.18,.09,.13)
    for _,v in ipairs({self.nowLabel,self.nowName,self.nowText,self.extraHeading}) do if v then S.Font(v,v==self.nowName and 14 or 12,true) end end
    self.nowLabel:SetText(S.PaperText((self.nowLabel:GetText() or ""):gsub("✓",S.Status(true))))
    for _,v in ipairs({self.nowText,self.stageInfo}) do v:SetText(S.PaperText(v:GetText())) end
end
local oldRefresh=D.Refresh
function D:Refresh(menu,entries)
    local prior=self.key;oldRefresh(self,menu,entries)
    if prior~=self.key then
        X.section="quests";X.wing=1;X.floor=1;X.bossKey=nil
        X.bossScroll:SetVerticalScroll(0);X.lootScroll:SetVerticalScroll(0)
    end
    self.search:Show();self.searchHint:SetShown((self.query or "")=="")
    self.paper:SetShown(not self.catalog and X.section=="quests")
    self.overviewText:SetText(S.PaperText(self.overviewText:GetText()))
    local art,crop=A.Art(self.key or "rfc");self.hero:SetTexture(art);self.hero:SetTexCoord(unpack(crop));self.hero:SetShown(art~=nil)
    self.sourceNote:SetText(T("Значок цепи раскрывает этапы. Справа — условия и порядок действий выбранного задания.","The chain icon expands its steps. The selected quest's requirements and instructions appear on the right."))
    for _,b in ipairs(self.quests) do if b:IsShown() then
        local selected=b.entry.id==self.selectedID
        b.bg:SetColorTexture(selected and .28 or .12,selected and .18 or .085,.045,1)
        b.status:SetText((b.status:GetText() or ""):gsub("✓",S.Status(true)))
    end end
    X:Refresh()
end
