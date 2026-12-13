local _,Q=...
local E,U,S=Q.EquipmentCatalog,Q.Util,Q.JournalTheme
local V={section="raids",categoryRows={},itemRows={},reagentRows={},offset=0,categoryOffset=0}
Q.EquipmentUI=V
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function place(f,x,y,w,h) f:ClearAllPoints();f:SetPoint("TOPLEFT",x,y);if w then f:SetSize(w,h) end end
local function label(p,x,y,w,h,size,ink)
 local f=p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");place(f,x,y,w,h)
 f:SetJustifyH("LEFT");f:SetJustifyV("TOP");S.Font(f,size or 12,ink);return f
end
local function button(p,title,x,y,w,fn)
 local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate");place(b,x,y,w,26);b:SetText(title);b:SetScript("OnClick",fn);S.Button(b);return b
end
local function fill(f,r,g,b)
 if not f.fill then f.fill=f:CreateTexture(nil,"BACKGROUND");f.fill:SetAllPoints() end
 f.fill:SetColorTexture(r,g,b,1)
end
local function leave() if _G.GameTooltip then GameTooltip:Hide() end end
local function tip(owner,row)
 if not row or not _G.GameTooltip then return end
 GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
 if U.ID(row.id) then GameTooltip:SetHyperlink("item:"..row.id)
 elseif U.ID(row.spellID) then GameTooltip:SetHyperlink("spell:"..row.spellID)
 else GameTooltip:SetText(row.name or "");if row.source then GameTooltip:AddLine(row.source,1,1,1,true) end end
 GameTooltip:Show()
end
function V:Filters()
 local char=Q.state.char
 if type(char.equipmentFilters)~="table" then char.equipmentFilters={} end
 local f=char.equipmentFilters
 if not f.class then f.class=select(2,U.Call(_G.UnitClass,"player")) or "all" end
 local valid=false;for _,c in ipairs(E.Classes()) do if c.id==f.class then valid=true end end
 if not valid then f.class="all" end
 f.spec=E.Spec(f.class,f.spec).id
 f.search=type(f.search)=="string" and f.search:sub(1,100) or ""
 f.level=f.level==true;f.hideOwned=f.hideOwned==true
 if not ({all=true,weapon=true,armor=true,trinket=true})[f.slot] then f.slot="all" end
 return f
end
function V:Invalidate()
 self.entry=nil;self.selected=nil;self.offset=0
 if self.shoppingFrame then self.shoppingFrame:Hide() end
 if self.detailScroll then self.detailScroll:SetVerticalScroll(0) end
 if self.preview then self.preview:Close() end
 leave();self:SyncTargetButton()
end
function V:Open(section)
 if ({raids=true,pvp=true,rewards=true,craft=true})[section] then self.section=section;self.categoryKey=nil;self.categoryOffset=0 end
 if self.section=="craft" and not self.categoryKey then self.categoryKey=Q.MerchantCraftCatalog.Default(self:Filters().class) end
 self:Invalidate();Q.MenuUI:Open("equipment")
end
function V:Task()
 if not self.frame or not self.frame:IsVisible() or Q.UI.tab~="equipment" or Q.UI.advanced
  or Q.UI.settings and Q.UI.settings:IsShown() or Q.UI.exportFrame and Q.UI.exportFrame:IsShown()
  or self.shoppingFrame and self.shoppingFrame:IsShown() then return end
 local e=self.entry
 if not e or not e.npc then return end
 return {id=e.id or e.spellID or e.key,action="waypoint",catalogKey=e.key,catalogCategory=self.categoryKey,
  catalogSection=self.section,title=e.name,location=e.npc.location}
end
function V:ShoppingRefresh()
 local f=self.shoppingFrame
 if not f or not f:IsShown() then return end
 local row=self.entry
 if not self.frame:IsVisible() or self.section~="craft" or not row or row.key~=f.entryKey then f:Hide();return end
 local input=f.crafts:GetText()
 local amount=type(input)=="string" and input:match("^%d+$") and tonumber(input) or nil
 local result,status=Q.MerchantCraftCatalog.Shopping(row,amount,f.owned:GetChecked())
 f.result=result;f.status=status;f.dirty=nil
 local lines={}
 local function list(title,entries)
  if #entries==0 then return end
  lines[#lines+1]=title
  for _,r in ipairs(entries) do lines[#lines+1]=r.count.." × "..r.name end
  lines[#lines+1]=""
 end
 if result then
  list(T("На аукционе","Auction House"),result.market)
  list(T("У торговца — не входят в строку","Vendor supplies — excluded from import"),result.vendor)
  if result.covered>0 then lines[#lines+1]=T("Уже хватает реагентов: ","Reagents already covered: ")..result.covered end
 end
 local messages={
  ready=T("Скопируй строку: Ctrl+A, Ctrl+C. В Auctionator открой «Покупка» → «Импорт» и вставь её.","Copy the string: Ctrl+A, Ctrl+C. In Auctionator open Shopping > Import and paste it."),
  quantity=T("Укажи число изготовлений от 1 до 99.","Enter between 1 and 99 crafts."),
  materials=T("Материалы ещё не загружены. Открой окно профессии и нажми «Обновить».","Materials have not loaded. Open the profession window and click Refresh."),
  names=T("Загружаются названия реагентов. Строка появится, когда клиент вернёт все названия.","Loading reagent names. The string appears when the client supplies every name."),
  empty=T("Для аукциона ничего не нужно. Проверь материалы от торговца выше.","Nothing needed from the Auction House. Check the vendor supplies above."),
  format=T("Не удалось подтвердить формат Auctionator. Обнови Auctionator и попробуй снова.","Could not validate Auctionator's format. Update Auctionator and try again."),
 }
 f.instructions:SetText(messages[status] or T("Выбери рецепт заново.","Select the recipe again."))
 f.summary:SetText(table.concat(lines,"\n"));f.summary:SetHeight(0)
 f.summaryBody:SetHeight(math.max(160,f.summary:GetStringHeight()+8))
 if status=="ready" then f.copy:Enable() else f.copy:Disable() end
 local value=result and result.import or ""
 if f.code:GetText()~=value then f.code:SetText(value) end
end
function V:OpenShopping()
 if not self.entry or not self.entry.merchantCraft or self.section~="craft" then return end
 if not self.shoppingFrame then
  local f=CreateFrame("Frame","QuestPilotReagentShopping",UIParent);self.shoppingFrame=f
  f:SetSize(650,485);f:SetPoint("CENTER");f:SetFrameStrata("FULLSCREEN_DIALOG");f:SetClampedToScreen(true)
  f:EnableMouse(true);S.Panel(f);fill(f,.055,.045,.03)
  label(f,18,-16,570,25,17):SetText(T("Реагенты для Auctionator","Reagents for Auctionator"))
  button(f,"×",602,-12,30,function() f:Hide() end)
  f.item=label(f,18,-47,610,32,12)
  label(f,18,-87,160,20,12):SetText(T("Изготовлений:","Number of crafts:"))
  f.crafts=CreateFrame("EditBox",nil,f,"InputBoxTemplate");place(f.crafts,183,-82,60,25)
  f.crafts:SetAutoFocus(false);f.crafts:SetMaxLetters(2)
  f.crafts:SetScript("OnTextChanged",function() if not f.setting then self:ShoppingRefresh() end end)
  f.crafts:SetScript("OnEnterPressed",function(b) b:ClearFocus();self:ShoppingRefresh() end)
  f.crafts:SetScript("OnEscapePressed",function() f:Hide() end)
  f.owned=CreateFrame("CheckButton",nil,f,"UICheckButtonTemplate");place(f.owned,270,-82,24,24)
  label(f,299,-87,330,22,12):SetText(T("Учесть мои реагенты: сумки и банк","Use my reagents: bags and bank"))
  f.owned:SetScript("OnClick",function() self:ShoppingRefresh() end)
  local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate");place(scroll,18,-119,585,170)
  f.summaryBody=CreateFrame("Frame",nil,scroll);f.summaryBody:SetSize(580,170);scroll:SetScrollChild(f.summaryBody)
  f.summary=label(f.summaryBody,0,0,577,0,12)
  local codePanel=CreateFrame("Frame",nil,f);place(codePanel,18,-302,612,66);fill(codePanel,.015,.015,.015);S.Border(codePanel)
  local codeScroll=CreateFrame("ScrollFrame",nil,codePanel,"UIPanelScrollFrameTemplate");place(codeScroll,8,-7,569,51)
  f.code=CreateFrame("EditBox",nil,codeScroll);f.code:SetWidth(562);f.code:SetMultiLine(true);f.code:SetAutoFocus(false)
  f.code:SetFontObject("ChatFontNormal");f.code:SetMaxLetters(0);codeScroll:SetScrollChild(f.code)
  f.code:SetScript("OnEscapePressed",function() f:Hide() end)
  f.code:SetScript("OnEnterPressed",function(b) b:ClearFocus() end)
  f.code:SetScript("OnTextChanged",function(b,userInput)
   if userInput then b:SetText(f.result and f.result.import or "") end
  end)
  f.instructions=label(f,18,-380,610,43,12)
  f.copy=button(f,T("Выделить строку","Select string"),18,-439,194,function()
   self:ShoppingRefresh();if f.status=="ready" then f.code:SetFocus();f.code:HighlightText() end
  end)
  button(f,T("Обновить","Refresh"),225,-439,194,function() self:ShoppingRefresh() end)
  button(f,T("Закрыть","Close"),432,-439,198,function() f:Hide() end)
  f:SetScript("OnHide",function() f.code:ClearFocus();f.crafts:ClearFocus();f.code:SetText("");f.result=nil;f.entryKey=nil;self:SyncTargetButton() end)
  for _,event in ipairs({"GET_ITEM_INFO_RECEIVED","BAG_UPDATE_DELAYED","PLAYERBANKSLOTS_CHANGED","TRADE_SKILL_LIST_UPDATE"}) do f:RegisterEvent(event) end
  f:SetScript("OnEvent",function() if f:IsShown() then f.dirty=true end end)
  f:SetScript("OnUpdate",function(_,dt)
   f.elapsed=(f.elapsed or 0)+dt;if f.elapsed<.35 then return end;f.elapsed=0
   if f.dirty then self:ShoppingRefresh() end
  end)
  if _G.UISpecialFrames then table.insert(UISpecialFrames,"QuestPilotReagentShopping") end
  f:Hide()
 end
 local f=self.shoppingFrame
 self.preview:Close();leave();f.setting=true;f.crafts:SetText("1");f.owned:SetChecked(true)
 f.entryKey=self.entry.key;f.item:SetText(E.Info(self.entry).name);f.setting=nil
 f:Show();self:ShoppingRefresh();self:SyncTargetButton()
 if f.status=="ready" then f.code:SetFocus();f.code:HighlightText() end
end
function V:TargetNPC()
 if U.Call(_G.UnitIsDeadOrGhost,"player") then return end
 return Q.Guide.ActionNPC(self:Task(),Q.knowledge,Q.snapshot,Q.state.char.preferences)
end
function V:SyncTargetButton()
 if self.frame and Q.HandbookUI then Q.HandbookUI.SyncTargetButton(self) end
end
function V:ChooseFilter(owner,key,options)
 self.filterMenu:Hide()
 for _,b in ipairs(self.filterOptions or {}) do b:Hide() end
 self.filterOptions=self.filterOptions or {}
 local menu=self.filterMenu;menu:ClearAllPoints();menu:SetPoint("TOPLEFT",owner,"BOTTOMLEFT",0,-3)
 menu:SetSize(245,10+#options*27)
 for i,o in ipairs(options) do
  local b=self.filterOptions[i]
  if not b then b=button(menu,"",5,-5-(i-1)*27,235,function(row)
   local f=self:Filters();f[key]=row.value;if key=="class" then f.spec="all" end
   menu:Hide();self:Invalidate();self:Refresh()
  end);self.filterOptions[i]=b end
  b.value=o.id;b:SetText(o.name);b:SetScript("OnClick",function(row)
   local f=self:Filters();f[key]=row.value;if key=="class" then f.spec="all" end
   menu:Hide();self:Invalidate();self:Refresh()
  end);b:Show()
 end
 menu:Show()
end
function V:Build()
 if self.frame then return end
 local f=CreateFrame("Frame",nil,Q.UI.frame);place(f,12,-112,854,491)
 f:SetFrameLevel(Q.UI.frame:GetFrameLevel()+5);f:EnableMouse(true);S.Panel(f);self.frame=f
 self.heading=label(f,12,-7,700,25,17)
 self.preview=Q.CreaturePreview:NewHandbook(self,f,"QuestPilotEquipmentCreaturePreview")
 self.preview.referenceOnly=true;self.preview.routeButton:Hide()
 self.targetFrameName="QuestPilotEquipmentTargetSquare"
 self.tabs={}
 for i,v in ipairs({{"raids",T("Рейды","Raids")},{"pvp","PvP"},{"rewards",T("Награды","Rewards")},{"craft",T("Крафт","Crafting")}}) do
  local key=v[1];self.tabs[key]=button(f,v[2],12+(i-1)*150,-38,144,function() self:Open(key) end)
 end
 self.reload=button(f,T("Обновить","Refresh"),620,-38,222,function()
  if self.section=="craft" then Q.CraftingCatalog.Scan() end
  self:Invalidate();self:Refresh()
 end)
 self.classButton=button(f,"",12,-73,188,function() self:ChooseFilter(self.classButton,"class",E.Classes()) end)
 self.specButton=button(f,"",208,-73,205,function() self:ChooseFilter(self.specButton,"spec",E.Specs(self:Filters().class)) end)
 self.slotButton=button(f,"",421,-73,135,function() self:ChooseFilter(self.slotButton,"slot",{
  {id="all",name=T("Все слоты","All slots")},{id="weapon",name=T("Оружие","Weapons")},
  {id="armor",name=T("Броня","Armor")},{id="trinket",name=T("Аксессуары","Trinkets")}}) end)
 self.levelButton=button(f,"",564,-73,136,function() local filters=self:Filters();filters.level=not filters.level;self:Invalidate();self:Refresh() end)
 self.ownedButton=button(f,"",708,-73,134,function() local filters=self:Filters();filters.hideOwned=not filters.hideOwned;self:Invalidate();self:Refresh() end)
 self.search=CreateFrame("EditBox",nil,f,"InputBoxTemplate");place(self.search,18,-108,346,25)
 self.search:SetAutoFocus(false);self.search:SetMaxLetters(100);self.search:SetText(self:Filters().search)
 self.search:SetScript("OnTextChanged",function(b) self:Filters().search=b:GetText();self:Invalidate();self.dirty=true end)
 self.search:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
 self.search:SetScript("OnEnterPressed",function(b) b:ClearFocus();self:Refresh() end)
 self.reset=button(f,T("Сбросить фильтры","Reset filters"),378,-108,178,function()
  local filters=self:Filters();filters.class="all";filters.spec="all";filters.slot="all";filters.level=false;filters.hideOwned=false
  self.search:SetText("");filters.search="";self:Invalidate();self:Refresh()
 end)
 self.count=label(f,568,-112,270,22,11)
 for i=1,5 do
  local b=CreateFrame("Button",nil,f);place(b,12,-145-(i-1)*56,188,51);S.Border(b)
  b.art=b:CreateTexture(nil,"ARTWORK");b.art:SetAllPoints();b.art:SetAlpha(.25)
  b.title=label(b,8,-7,172,26,12);b.meta=label(b,8,-33,172,15,10)
  b:SetScript("OnClick",function(row)
   self.categoryKey=row.category.key;self:Invalidate();self:Refresh()
  end)
  b:SetScript("OnEnter",function(row)
   if not row.category or not _G.GameTooltip then return end
   GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:SetText(row.category.title)
   GameTooltip:AddLine(row.category.description or row.category.subtitle or "",1,1,1,true);GameTooltip:Show()
  end);b:SetScript("OnLeave",leave);self.categoryRows[i]=b
 end
 button(f,"<",12,-435,38,function() self.categoryOffset=math.max(0,self.categoryOffset-5);self:Refresh() end)
 self.categoryPage=label(f,56,-441,94,18,10)
 button(f,">",162,-435,38,function() self.categoryOffset=self.categoryOffset+5;self:Refresh() end)
 for i=1,5 do
  local b=CreateFrame("Button",nil,f);place(b,208,-145-(i-1)*56,348,51);S.Border(b)
  b.icon=b:CreateTexture(nil,"ARTWORK");place(b.icon,7,-8,34,34)
  b.title=label(b,49,-6,292,26,12);b.meta=label(b,49,-33,292,16,10)
  b:SetScript("OnEnter",function(row) tip(row,row.entry) end);b:SetScript("OnLeave",leave)
  b:SetScript("OnClick",function(row)
   if _G.IsModifiedClick and IsModifiedClick("CHATLINK") and row.info.link and _G.HandleModifiedItemClick then HandleModifiedItemClick(row.info.link);return end
   self.preview:Close();if self.shoppingFrame then self.shoppingFrame:Hide() end
   self.detailScroll:SetVerticalScroll(0);self.selected=row.entry.key;self:Refresh()
  end);self.itemRows[i]=b
 end
 button(f,"<",208,-435,38,function() self.offset=math.max(0,self.offset-5);self:Refresh() end)
 self.itemPage=label(f,254,-441,256,18,11)
 button(f,">",518,-435,38,function() self.offset=self.offset+5;self:Refresh() end)
 self.detail=CreateFrame("Frame",nil,f);place(self.detail,568,-145,274,282);S.Paper(self.detail)
 self.detailScroll=CreateFrame("ScrollFrame",nil,self.detail,"UIPanelScrollFrameTemplate");place(self.detailScroll,9,-9,235,264)
 self.detailBody=CreateFrame("Frame",nil,self.detailScroll);self.detailBody:SetSize(235,264);self.detailScroll:SetScrollChild(self.detailBody)
 self.detailTitle=button(self.detailBody,"",0,0,234,function() if self.entry then tip(self.detailTitle,self.entry) end end)
 self.detailTitle:SetScript("OnEnter",function(b) tip(b,self.entry) end);self.detailTitle:SetScript("OnLeave",leave)
 self.recipeButton=button(self.detailBody,T("Рецепт у торговца","Vendor recipe"),0,-34,234,function(b)
  if self.entry and self.entry.recipeItemID then tip(b,{id=self.entry.recipeItemID}) end
 end)
 self.recipeButton:SetScript("OnEnter",function(b) if self.entry and self.entry.recipeItemID then tip(b,{id=self.entry.recipeItemID}) end end)
 self.recipeButton:SetScript("OnLeave",leave);self.recipeButton:Hide()
 self.detailText=label(self.detailBody,0,-36,234,0,12,true)
 self.link=button(f,T("Предмет / источник","Item / source"),568,-435,274,function()
  if self.category and self.category.external then
   if Q.JournalCatalog.OpenCategory(self.category.key) then Q.UI.frame:Hide() end
   return
  end
  local row=self.entry;if not row then return end
  local url=U.ID(row.id) and Q.Guide.WowheadURL("item",row.id) or U.ID(row.spellID) and Q.Guide.WowheadURL("spell",row.spellID)
  if url then Q.TravelUI:Copy(url,T("Предмет / источник","Item / source")) end
 end)
 self.shopping=button(f,T("Купить реагенты","Buy reagents"),682,-435,160,function() self:OpenShopping() end)
 self.shopping:Hide()
 self.note=label(f,12,-468,830,20,10)
 self.empty=label(f,218,-192,327,175,13)
 self.filterMenu=CreateFrame("Frame",nil,f);self.filterMenu:SetFrameLevel(f:GetFrameLevel()+30);self.filterMenu:EnableMouse(true)
 S.Panel(self.filterMenu);fill(self.filterMenu,.06,.05,.035);self.filterMenu:Hide()
 f:SetScript("OnHide",function() self.preview:Close();self.filterMenu:Hide();if self.shoppingFrame then self.shoppingFrame:Hide() end;leave();self:SyncTargetButton() end)
 f:RegisterEvent("GET_ITEM_INFO_RECEIVED");f:RegisterEvent("BAG_UPDATE_DELAYED");f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
 f:SetScript("OnEvent",function() if f:IsVisible() then self.dirty=true end end)
 f:SetScript("OnUpdate",function(_,dt)
  self.elapsed=(self.elapsed or 0)+dt;if self.elapsed<.35 then return end;self.elapsed=0
  if self.section=="craft" and self.craftRevision~=Q.CraftingCatalog.revision then
   self.craftRevision=Q.CraftingCatalog.revision;self.dirty=true
  end
  if self.dirty then self.dirty=nil;self:Refresh() end
  self.preview:Refresh();self:SyncTargetButton()
 end)
 f:Hide()
end
function V:Details()
 local row=self.entry
 if row and row.merchantCraft then Q.MerchantCraftCatalog.Materials(row) end
 for _,b in ipairs(self.reagentRows) do b:Hide() end
 local external=self.category and self.category.external
 local shopping=row and row.merchantCraft==true or false
 self.shopping:SetShown(shopping);place(self.link,568,-435,shopping and 108 or 274,26)
 local recipe=row and U.ID(row.recipeItemID)
 self.recipeButton:SetShown(recipe==true);place(self.detailText,0,recipe and -71 or -36,234,0)
 self.link:SetShown(external or row~=nil and (U.ID(row.id) or U.ID(row.spellID)))
 self.link:SetText(external and T("Открыть Dungeon Journal","Open Dungeon Journal") or shopping and T("Источник","Source") or T("Предмет / источник","Item / source"))
 if not row then self.detailTitle:Hide();self.detailText:SetText(external and self.category.description or T("Выбери предмет или рецепт слева.","Select an item or recipe on the left."));self.detailBody:SetHeight(264);return end
 local info=E.Info(row);self.detailTitle:SetText(info.name);self.detailTitle:Show()
 local lines={}
 if row.merchantCraft then
  lines[#lines+1]=T("ЦЕНА РЕЦЕПТА\n","RECIPE COST\n")..tostring(row.cost or "?")..T(" торговых обязательств"," Merchant's Favor")
 end
 if row.source and row.source~="" then lines[#lines+1]=T("ГДЕ ПОЛУЧИТЬ\n","SOURCE\n")..row.source end
 local requirements=row.requirements
 if row.merchantCraft and info.level then requirements=(requirements or "")..T("\nНосить с уровня: ","\nEquip at level: ")..info.level end
 if requirements and requirements~="" then lines[#lines+1]=T("УСЛОВИЯ\n","REQUIREMENTS\n")..requirements end
 if U.ID(row.id) then lines[#lines+1]=E.Owned(row.id)>0 and T("Уже есть: ","Owned: ")..E.Owned(row.id) or T("Этой вещи ещё нет в сумках или банке.","Not in your bags or bank.") end
 if row.learned~=nil then lines[#lines+1]=row.learned and T("Рецепт уже изучен.","Recipe already learned.") or T("Рецепт пока не изучен.","Recipe not learned yet.") end
 if row.outputCount then lines[#lines+1]=T("За изготовление: ","Per craft: ")..tostring(row.outputCount) end
 if row.reagents and #row.reagents>0 then lines[#lines+1]=T("РЕАГЕНТЫ НА ОДНО ИЗГОТОВЛЕНИЕ","REAGENTS PER CRAFT") end
 if row.materialsPending then lines[#lines+1]=T("МАТЕРИАЛЫ\nНаведи на «Рецепт у торговца», чтобы увидеть материалы в игровой подсказке. Для списка здесь открой окно профессии и нажми «Обновить материалы».","MATERIALS\nHover over Vendor recipe for the in-game materials tooltip. To load the list here, open the profession window and click Refresh materials.") end
 if #lines==0 then lines[1]=T("Подробности пока не указаны в источнике.","No further details supplied by the source.") end
 self.detailText:SetText(table.concat(lines,"\n\n"));self.detailText:SetHeight(0)
 local y=(recipe and 80 or 45)+self.detailText:GetStringHeight()
 for i,r in ipairs(row.reagents or {}) do if i>30 then break end
  local b=self.reagentRows[i]
  if not b then
   b=CreateFrame("Button",nil,self.detailBody);b:SetSize(234,35)
   b.icon=b:CreateTexture(nil,"ARTWORK");place(b.icon,0,-3,28,28);b.title=label(b,34,-4,197,29,11,true)
   b:SetScript("OnEnter",function(owner) tip(owner,owner.item) end);b:SetScript("OnLeave",leave)
   self.reagentRows[i]=b
  end
  local item=E.Info(r);place(b,0,-y);b.item=r;b.icon:SetTexture(item.icon);b.title:SetText(tostring(r.count or 1).." × "..item.name);b:Show();y=y+38
 end
 self.detailBody:SetHeight(math.max(264,y+12))
end
function V:Refresh()
 if not Q.state then return end
 local shown=Q.UI.tab=="equipment" and not Q.UI.advanced
 if not shown then if self.frame then self.frame:Hide() end;return end
 self:Build();self.frame:Show()
 self.heading:SetText(self.section=="craft" and T("Экипировка за торговые обязательства","Merchant's Favor crafted equipment") or T("Каталог экипировки и рецептов","Equipment & recipe journal"))
 self.reload:SetText(self.section=="craft" and T("Обновить материалы","Refresh materials") or T("Обновить","Refresh"))
 local f=self:Filters();local spec=E.Spec(f.class,f.spec)
 for _,c in ipairs(E.Classes()) do if c.id==f.class then self.classButton:SetText(c.name.."  v") end end
 self.specButton:SetText(spec.name.."  v")
 self.slotButton:SetText(({all=T("Все слоты","All slots"),weapon=T("Оружие","Weapons"),armor=T("Броня","Armor"),trinket=T("Аксессуары","Trinkets")})[f.slot].." v")
 self.levelButton:SetText((f.level and "> " or "")..T("Мой уровень","My level"))
 self.ownedButton:SetText((f.hideOwned and "> " or "")..T("Нет у меня","Not owned"))
 local titles={raids=T("Рейды","Raids"),pvp="PvP",rewards=T("Награды","Rewards"),craft=T("Крафт","Crafting")}
 for key,b in pairs(self.tabs) do b:SetText((key==self.section and "> " or "")..titles[key]) end
 local categories,status=E.Categories(self.section);self.categories=categories
 local category
 for _,c in ipairs(categories) do if c.key==self.categoryKey then category=c end end
 category=category or categories[1];self.category=category;self.categoryKey=category and category.key
 self.categoryOffset=math.min(math.max(0,self.categoryOffset),math.floor(math.max(0,#categories-1)/5)*5)
 for i,b in ipairs(self.categoryRows) do
  local c=categories[self.categoryOffset+i];b.category=c;b:SetShown(c~=nil)
  if c then b.title:SetText(c.title);b.meta:SetText(c.subtitle or "");b.art:SetTexture(Q.DungeonAtlas.Texture(c.art or c.icon));fill(b,c==category and .28 or .11,c==category and .18 or .075,.035) end
 end
 self.categoryPage:SetText(#categories>0 and (self.categoryOffset+1).."–"..math.min(self.categoryOffset+5,#categories).." / "..#categories or "0")
 local rows=category and E.Items(self.section,category.key) or {};local matches={};self.entry=nil
 for _,row in ipairs(rows) do
  local info=E.Info(row)
  if E.Matches(row,info,f) then matches[#matches+1]={row=row,info=info};if row.key==self.selected then self.entry=row end end
 end
 self.entry=self.entry or matches[1] and matches[1].row;self.selected=self.entry and self.entry.key
 self.offset=math.min(math.max(0,self.offset),math.floor(math.max(0,#matches-1)/5)*5)
 for i,b in ipairs(self.itemRows) do
  local value=matches[self.offset+i];b:SetShown(value~=nil)
  if value then
   b.entry,b.info=value.row,value.info;b.icon:SetTexture(value.info.icon);b.title:SetText(value.info.name)
   local color=({[2]={.25,1,.25},[3]={.35,.67,1},[4]={.78,.5,1},[5]={1,.65,.25}})[value.info.quality] or S.ivory
   b.title:SetTextColor(unpack(color))
   local meta=value.row.merchantCraft and (T("С ур. ","Level ")..tostring(value.info.level or "?").." · "..tostring(value.row.cost or "?")..T(" обязательств"," Favor")) or (value.row.group or value.row.profession or value.info.kind or "")
   b.meta:SetText((E.Owned(value.row.id)>0 and T("Есть · ","Owned · ") or "")..meta)
   fill(b,value.row.key==self.selected and .28 or .105,value.row.key==self.selected and .18 or .075,.035)
  end
 end
 self.itemPage:SetText(#matches>0 and (self.offset+1).."–"..math.min(self.offset+5,#matches).." / "..#matches or "0")
 self.count:SetText(T("Показано: ","Shown: ")..#matches.." / "..#rows)
 self.empty:SetShown(#matches==0)
 self.empty:SetText(category and category.external and category.title
  or status=="missing_provider" and T("Включи ForeverDungeonJournal, чтобы открыть его рейды, PvP и награды.","Enable ForeverDungeonJournal to browse its raids, PvP and rewards.")
  or self.section=="craft" and #rows==0 and T("В этой категории пока нет подтверждённых рецептов за торговые обязательства.","No confirmed Merchant's Favor equipment recipes in this category yet.")
  or #rows>0 and T("Ничего не подходит. Нажми «Сбросить фильтры», чтобы увидеть весь список.","No matches. Reset filters to see the full list.")
  or T("Этот раздел пока не заполнен в установленном источнике.","This section is not yet populated in the installed source."))
 self.note:SetText(self.section=="craft" and T("За обязательства покупается рецепт, затем вещь изготавливается. Наведи на вещь или рецепт — увидишь характеристики и требования.","Favor buys the recipe; craft the item separately. Hover over the item or recipe for its stats and requirements.")
  or T("Данные Dungeon Journal · Наведи на предмет: характеристики · Shift-клик: ссылка в чат","Dungeon Journal data · Hover: item stats · Shift-click: chat link"))
 self:Details();self.preview:Refresh();self:SyncTargetButton()
 if self.shoppingFrame and self.shoppingFrame:IsShown() then self:ShoppingRefresh() end
end
