local _,Q=...
local M,E,U=Q.MerchantCraftCatalog,Q.EquipmentCatalog,Q.Util
local function find(rows,id) for _,r in ipairs(rows) do if r.recipeItemID==id then return r end end end
Test("merchant equipment is available without scans and excludes unrelated recipes",function()
 local oldItems=Q.CraftingCatalog.Items
 Q.CraftingCatalog.Items=function() return {{id=15872,spellID=19668,name="Arcanite Skeleton Key",reagents={{id=12360,count=1}}}} end
 Eq(#M.Categories(),5);Eq(M.Default("MAGE"),"tailoring");Eq(M.Default("HUNTER"),"leatherworking")
 local seen,count={},0
 for _,c in ipairs(M.Categories()) do for _,r in ipairs(M.Items(c.key)) do
  assert(not seen[r.recipeItemID]);seen[r.recipeItemID]=true;count=count+1
  assert(U.ID(r.recipeItemID) and U.ID(r.spellID) and U.ID(r.id) and U.ID(r.skill) and U.ID(r.cost))
  assert(r.itemFacts.classID==4 or r.itemFacts.classID==2);Eq(r.id==15872,false)
  Eq(#r.reagents,0);Eq(r.materialsPending,true);Eq(r.outputCount,nil)
 end end
 Eq(count,233);Eq(seen[285289],nil)
 local boots=find(M.Items("tailoring"),253892);assert(boots);Eq(boots.id,253891);Eq(boots.cost,30);Eq(boots.skill,60);Eq(boots.requiredLevel,12)
 local circlet=find(M.Items("tailoring"),253952);Eq(circlet.cost,30);Eq(circlet.skill,100);Eq(circlet.requiredLevel,20)
 Eq(#M.Items("alchemy"),0)
 Q.CraftingCatalog.Items=oldItems
end)
Test("merchant materials use current schematic and reject stale saved quantities",function()
 local oldItems,oldAPI,oldEnum=Q.CraftingCatalog.Items,C_TradeSkillUI,Enum
 Q.CraftingCatalog.Items=function() return {{spellID=1257401,reagents={{id=4305,count=10},{id=11082,count=2}},outputCount=9}} end
 local row=find(M.Items("tailoring"),253952);Eq(#row.reagents,0);Eq(row.outputCount,nil)
 Enum={CraftingReagentType={Basic=0,Optional=1}}
 C_TradeSkillUI={GetRecipeSchematic=function(id,recraft)
  Eq(id,1257401);Eq(recraft,false)
  return {outputItemID=253951,quantityMin=1,reagentSlotSchematics={
   {reagentType=0,quantityRequired=6,reagents={{itemID=4305}}},
   {reagentType=0,quantityRequired=2,reagents={{itemID=249409}}},
   {reagentType=1,quantityRequired=0,reagents={}}
  }}
 end}
 M.Materials(row);Eq(row.materialsPending,false);Eq(#row.reagents,2);Eq(row.reagents[1].count,6);Eq(row.reagents[2].id,249409);Eq(row.outputCount,1)
 C_TradeSkillUI.GetRecipeSchematic=function() return nil end
 M.Materials(row);Eq(row.materialsPending,true);Eq(#row.reagents,0);Eq(row.outputCount,nil)
 Q.CraftingCatalog.Items,C_TradeSkillUI,Enum=oldItems,oldAPI,oldEnum
end)
Test("merchant schematics reject mismatched outputs and partial or ambiguous materials",function()
 local oldAPI=C_TradeSkillUI
 local row=find(M.Items("tailoring"),253952)
 local s={outputItemID=900999,reagentSlotSchematics={{quantityRequired=6,reagents={{itemID=4305}}}}}
 C_TradeSkillUI={GetRecipeSchematic=function() return s end}
 M.Materials(row);Eq(row.materialsPending,true);Eq(#row.reagents,0)
 s.outputItemID=row.id;s.reagentSlotSchematics[2]={quantityRequired=-2,reagents={{itemID=249409}}}
 M.Materials(row);Eq(row.materialsPending,true);Eq(#row.reagents,0)
 s.reagentSlotSchematics[2].quantityRequired=2;s.reagentSlotSchematics[2].reagents[2]={itemID=11082}
 M.Materials(row);Eq(row.materialsPending,true);Eq(#row.reagents,0)
 C_TradeSkillUI.GetRecipeSchematic=function() error("not available") end
 M.Materials(row);Eq(row.materialsPending,true)
 C_TradeSkillUI=oldAPI
end)
Test("merchant cached type filters armor while current client level takes priority",function()
 local oldItem,oldSnapshot=Q.DungeonAtlas.Item,Q.snapshot
 Q.DungeonAtlas.Item=function(r) return {name=r.name,loaded=false} end
 Q.snapshot={level=20,faction="Horde"}
 local plate=M.Items("blacksmithing")[1];local info=E.Info(plate)
 Eq(E.Matches(plate,info,{class="MAGE"}),false)
 local circlet=find(M.Items("tailoring"),253952)
 Eq(E.Matches(circlet,E.Info(circlet),{class="MAGE",level=true}),true)
 Q.DungeonAtlas.Item=function(r) return {name="Current item",loaded=true,level=22,classID=4,subID=1} end
 Eq(E.Info(circlet).level,22);Eq(E.Matches(circlet,E.Info(circlet),{class="MAGE",level=true}),false)
 Q.DungeonAtlas.Item,Q.snapshot=oldItem,oldSnapshot
end)
Test("merchant enchanting and engineering include equipment with accurate class and slot filters",function()
 local oldItem=Q.DungeonAtlas.Item
 Q.DungeonAtlas.Item=function(r) return {name=r.name,loaded=false} end
 local staff=find(M.Items("enchanting"),249482);assert(staff);Eq(staff.cost,45);Eq(staff.skill,140)
 Eq(E.Matches(staff,E.Info(staff),{class="MAGE",slot="weapon"}),true)
 local idol=find(M.Items("enchanting"),249476);assert(idol)
 Eq(E.Matches(idol,E.Info(idol),{class="MAGE"}),false);Eq(E.Matches(idol,E.Info(idol),{class="DRUID"}),true)
 Eq(#M.Items("enchanting"),18);Eq(#M.Items("engineering"),10)
 for _,r in ipairs(M.Items("engineering")) do assert(r.itemFacts.equip and r.itemFacts.classID==4) end
 Q.DungeonAtlas.Item=oldItem
end)
Test("merchant UI defaults to mage tailoring and recipe hover uses recipe not output",function()
 Q:Initialize();local ui=Q.EquipmentUI
 local oldFilters=U.Copy(Q.state.char.equipmentFilters);local oldTip=GameTooltip
 Q.state.char.equipmentFilters={class="MAGE",spec="all",search="",slot="all"}
 ui:Open("craft");Eq(ui.categoryKey,"tailoring");assert(ui.entry.merchantCraft)
 Eq(ui.recipeButton:IsShown(),true)
 local linked
 GameTooltip={SetOwner=function() end,SetHyperlink=function(_,link) linked=link end,Show=function() end,Hide=function() end}
 ui.recipeButton:GetScript("OnEnter")(ui.recipeButton);Eq(linked,"item:"..ui.entry.recipeItemID)
 ui.detailTitle:GetScript("OnEnter")(ui.detailTitle);Eq(linked,"item:"..ui.entry.id)
 Q.MenuUI:Open("route");GameTooltip=oldTip;Q.state.char.equipmentFilters=oldFilters
end)
Test("merchant vendor preview uses faction identity and coordinates without routing",function()
 Q:Initialize();local ui=Q.EquipmentUI
 local oldSnapshot,oldFilters=Q.snapshot,U.Copy(Q.state.char.equipmentFilters)
 Q.snapshot=U.Copy(oldSnapshot);Q.snapshot.level=20;Q.snapshot.faction="Horde";Q.snapshot.locale="ruRU"
 Q.state.char.equipmentFilters={class="MAGE"}
 ui:Open("craft");if Q.UI.exportFrame then Q.UI.exportFrame:Hide() end
 local task=ui:Task();assert(task)
 local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,{})
 Eq(npc.id,248202);Eq(npc.name,"Джим'бек")
 local point=Q.Guide.PreviewDestination(task,npc.id,Q.knowledge,Q.snapshot,{},npc.location)
 assert(point);Eq(point.location.mapID,1413);Eq(point.location.x,.4961);Eq(ui.preview.referenceOnly,true)
 local wrong=U.Copy(npc.location);wrong.x=.75
 Eq(Q.Guide.PreviewDestination(task,npc.id,Q.knowledge,Q.snapshot,{},wrong),nil)
 ui:Filters().class="all";ui.categoryKey="leatherworking";ui:Invalidate();ui:Refresh()
 Eq(E.Actor(task,Q.knowledge,Q.snapshot),nil)
 Eq(ui:TargetNPC().id,248201)
 Q.snapshot.faction="Alliance";local other=M.Items("tailoring")[1]
 Eq(other.npc.id,256735);Eq(other.npc.location.mapID,1433);assert(other.source:find("Красногорье",1,true))
 Q.MenuUI:Open("route");Q.snapshot=oldSnapshot;Q.state.char.equipmentFilters=oldFilters
end)
Test("merchant model map pin survives refresh and cannot route or select an item as quest",function()
 Q:Initialize();local ui=Q.EquipmentUI
 local oldFilters=U.Copy(Q.state.char.equipmentFilters)
 Q.state.char.equipmentFilters={class="MAGE"};ui:Open("craft")
 if Q.UI.exportFrame then Q.UI.exportFrame:Hide() end
 local oldMap,oldSelected,oldPins,oldShift=WorldMapFrame,Q.Map.selected,Q.Map.pins,IsShiftKeyDown
 local oldSelect,oldClick,oldUpdate=Q.UI.Select,Q.PathBridge.MapClick,Q.Map.UpdateRoute
 local beforeJourney,beforeWaypoint=Q.state.char.journey,Q.state.char.waypoint
 local map=CreateFrame("Frame");local canvas=CreateFrame("Frame",nil,map);canvas:SetSize(800,600)
 map.ScrollContainer={Child=canvas};map.GetCanvas=function() return canvas end
 map.SetMapID=function(self,id) self.mapID=id end;map.GetMapID=function(self) return self.mapID end
 WorldMapFrame=map;Q.Map.pins={};Q.Map.selected=nil;IsShiftKeyDown=function() return true end
 local clicked=false
 Q.UI.Select=function() clicked=true end;Q.PathBridge.MapClick=function() clicked=true end
 Q.Map.UpdateRoute=function() end
 local ok,err=pcall(function()
  ui.preview:Open(true);ui.preview:Travel(true)
  Eq(map.mapID,1413);assert(Q.Map.selected);Eq(Q.Map.selected.catalogKey,ui.entry.key)
  Q.Map:Refresh();assert(Q.Map.selected)
  local pin=Q.Map.pins[1];Eq(pin.task.catalogKey,ui.entry.key)
  pin:GetScript("OnClick")(pin,"LeftButton");Eq(clicked,false)
  ui:Filters().class="all";ui.categoryKey="leatherworking";ui:Invalidate();ui:Refresh()
  pin:GetScript("OnClick")(pin,"LeftButton");Eq(clicked,false);Eq(Q.Map.selected,nil)
  Eq(Q.state.char.journey,beforeJourney);Eq(Q.state.char.waypoint,beforeWaypoint)
 end)
 for _,pin in ipairs(Q.Map.pins) do pin:Hide() end
 WorldMapFrame,Q.Map.selected,Q.Map.pins,IsShiftKeyDown=oldMap,oldSelected,oldPins,oldShift
 Q.UI.Select,Q.PathBridge.MapClick,Q.Map.UpdateRoute=oldSelect,oldClick,oldUpdate
 Q.MenuUI:Open("route");Q.state.char.equipmentFilters=oldFilters
 assert(ok,err)
end)
