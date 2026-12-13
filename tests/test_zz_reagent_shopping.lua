local _,Q=...
local M=Q.MerchantCraftCatalog
local function fixture(fn)
 local oldAPI,oldAuction=C_Item,Auctionator;local oldTrade=C_TradeSkillUI
 local names={[2319]="Жесткая кожа",[4233]="Обработанная средняя шкура",[2321]="Тонкая нить",[900501]="Тестовый мундир"}
 local counts={[2319]=3,[2321]=2};local requested={}
 local slots={{quantityRequired=10,reagents={{itemID=2319}}},{quantityRequired=3,reagents={{itemID=4233}}},
  {quantityRequired=3,reagents={{itemID=2321}}},{quantityRequired=2,reagents={{itemID=2319}}}}
 C_Item={GetItemInfo=function(id) return names[id] end,
  RequestLoadItemDataByID=function(id) requested[id]=true end,
  GetItemCount=function(id,bank,uses,reagents) Eq(bank,true);Eq(uses,false);Eq(reagents,true);return counts[id] or 0 end}
 C_TradeSkillUI={GetRecipeSchematic=function() return {outputItemID=900501,quantityMin=1,reagentSlotSchematics=slots} end}
 Auctionator=nil
 local row={id=900501,spellID=900502,recipeItemID=900503,key="merchant:900503",merchantCraft=true,name="Тестовый мундир"}
 local ok,err=pcall(fn,row,names,counts,slots,requested)
 C_Item,Auctionator,C_TradeSkillUI=oldAPI,oldAuction,oldTrade
 assert(ok,err)
end
Test("shopping combines duplicate reagents before multiplying and deducting stock",function()
 fixture(function(row,names,counts)
  local r,status=M.Shopping(row,2,true);Eq(status,"ready");Eq(#r.market,2);Eq(#r.vendor,1)
  Eq(r.market[1].id,2319);Eq(r.market[1].required,24);Eq(r.market[1].count,21)
  Eq(r.market[2].count,6);Eq(r.vendor[1].count,4)
  assert(r.import:find('"Жесткая кожа";;;;;;;;;;;#;;21',1,true))
  assert(not r.import:find("Тонкая нить",1,true))
  r=M.Shopping(row,1,false);Eq(r.market[1].count,12);Eq(r.vendor[1].count,3)
  counts[2319]=100;counts[4233]=100
  r,status=M.Shopping(row,1,true);Eq(status,"empty");Eq(r.import,nil);Eq(#r.market,0);Eq(r.covered,2);Eq(r.vendor[1].count,1)
 end)
end)
Test("shopping refuses unknown materials names and delimiter injection without partial export",function()
 fixture(function(row,names,counts,slots,requested)
  names[4233]=nil
  local r,status=M.Shopping(row,1,false);Eq(status,"names");Eq(r.import,nil);Eq(requested[4233],true)
  for _,bad in ipairs({'Hide^Another list','Hide;10','Hide\nOther','Hide"','|Hitem:1|hHide|h'}) do
   names[4233]=bad;r,status=M.Shopping(row,1,false);Eq(status,"names");Eq(r.import,nil)
  end
  C_TradeSkillUI.GetRecipeSchematic=function() return nil end
  r,status=M.Shopping(row,1,false);Eq(r,nil);Eq(status,"materials")
 end)
end)
Test("shopping bounds craft amounts and never fabricates a list from malformed materials",function()
 fixture(function(row,names,counts,slots)
  for _,n in ipairs({0,-1,1.5,100,math.huge,"2"}) do local r,status=M.Shopping(row,n,true);Eq(r,nil);Eq(status,"quantity") end
  slots[1].quantityRequired=-1
  local r,status=M.Shopping(row,1,false);Eq(r,nil);Eq(status,"materials")
  slots[1].quantityRequired=100000
  r,status=M.Shopping(row,99,false);Eq(r,nil);Eq(status,"quantity")
  row.merchantCraft=false;r,status=M.Shopping(row,1,false);Eq(status,"selection")
 end)
end)
Test("shopping checks optional Auctionator conversion and never calls mutating APIs",function()
 fixture(function(row)
  local writes=0
  Auctionator={API={v1={CreateShoppingList=function() writes=writes+1 end,
   ConvertToSearchString=function(_,t) return '"'..t.searchString..'";;;;;;;;;;;#;;'..t.quantity end,
   ConvertFromSearchString=function(_,s) return {searchString=s:match('^"(.-)"'),quantity=tonumber(s:match(';;(%d+)$')),isExact=true} end}}}
  local r,status=M.Shopping(row,1,false);Eq(status,"ready");assert(r.import);Eq(writes,0)
  Auctionator.API.v1.ConvertFromSearchString=function() return {searchString="wrong",quantity=999,isExact=true} end
  r,status=M.Shopping(row,1,false);Eq(status,"format");Eq(r.import,nil);Eq(writes,0)
 end)
end)
Test("shopping popup updates quantities clears invalid strings and retires on card change",function()
 fixture(function(row,names)
  Q:Initialize();local ui=Q.EquipmentUI
  local oldCats,oldItems=Q.EquipmentCatalog.Categories,Q.EquipmentCatalog.Items
  local oldFilters=Q.Util.Copy(Q.state.char.equipmentFilters)
  Q.EquipmentCatalog.Categories=function() return {{key="tailoring",title="Test"}} end
  Q.EquipmentCatalog.Items=function() return {row} end
  Q.state.char.equipmentFilters={class="all"};ui:Open("craft")
  local ok,err=pcall(function()
   ui.shopping:GetScript("OnClick")();local f=ui.shoppingFrame
   Eq(f:IsShown(),true);Eq(f.status,"ready");Eq(ui:Task(),nil);Eq(f.result.market[1].count,9)
   f.crafts:SetText("2");f.crafts:GetScript("OnTextChanged")();Eq(f.result.market[1].count,21)
   f.owned:SetChecked(false);f.owned:GetScript("OnClick")();Eq(f.result.market[1].count,24)
   f.crafts:SetText("");f.crafts:GetScript("OnTextChanged")();Eq(f.code:GetText(),"");Eq(f.copy:IsEnabled(),false)
   f.crafts:SetText("1");names[4233]=nil;ui:ShoppingRefresh();Eq(f.status,"names");Eq(f.code:GetText(),"")
   names[4233]="Обработанная средняя шкура";f:GetScript("OnEvent")();f:GetScript("OnUpdate")(f,1)
   Eq(f.status,"ready");assert(f.code:GetText()~="")
   ui.entry={key="different"};ui:ShoppingRefresh();Eq(f:IsShown(),false)
   ui:Open("craft");ui:OpenShopping();Eq(f:IsShown(),true)
   ui:Invalidate();Eq(f:IsShown(),false)
  end)
  Q.EquipmentCatalog.Categories,Q.EquipmentCatalog.Items=oldCats,oldItems
  Q.MenuUI:Open("route");Q.state.char.equipmentFilters=oldFilters
  assert(ok,err)
 end)
end)
