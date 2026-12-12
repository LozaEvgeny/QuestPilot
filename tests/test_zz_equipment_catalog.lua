local _,Q=...
local E=Q.EquipmentCatalog
Test("equipment catalogue filters all classes, specs, source search and owned items",function()
 local oldSnapshot,oldItem,oldCount=Q.snapshot,C_Item,GetItemCount
 Q.snapshot={level=20,faction="Horde"};C_Item=nil;GetItemCount=function(id) return id==900101 and 1 or 0 end
 local row={id=900101,name="Сапоги мага",source="Награда за репутацию",class="MAGE"}
 local info={name=row.name,loaded=true,classID=4,subID=1,equip="INVTYPE_FEET",level=18,stats={ITEM_MOD_INTELLECT_SHORT=7}}
 Eq(#E.Classes(),10);Eq(#E.Specs("MAGE"),4)
 Eq(E.Matches(row,info,{class="MAGE",spec="3",search="САПОГИ"}),true)
 Eq(E.Matches(row,info,{class="PALADIN"}),false)
 Eq(E.Matches(row,info,{class="all",search="репутацию"}),true)
 Eq(E.Matches(row,info,{class="MAGE",hideOwned=true}),false)
 Eq(E.Matches(row,info,{slot="weapon"}),false)
 info.level=30;Eq(E.Matches(row,info,{level=true}),false)
 row.class=nil;info.subID=4;Eq(E.Matches(row,info,{class="MAGE"}),false)
 info.loaded=false;Eq(E.Matches(row,info,{class="MAGE"}),true)
 row.faction="Alliance";Eq(E.Matches(row,info,{}),false)
 Q.snapshot,C_Item,GetItemCount=oldSnapshot,oldItem,oldCount
end)
Test("equipment catalogue UI switches tabs and filters without changing route",function()
 local oldCategories,oldItems=E.Categories,E.Items
 local oldInfo=E.Info
 E.Categories=function() return {{key="test",title="Тест",subtitle="Источник"}},"ready" end
 E.Items=function() return {{key="row1",id=900201,name="Награда",source="Босс",requirements="Уровень 10",reagents={{id=900202,count=2}}}},"ready" end
 E.Info=function(row) return {id=row.id,name=row.name or "Реагент",quality=2,icon=123,loaded=false} end
 Q:Initialize();local journey=Q.state.char.journey;local waypoint=Q.state.char.waypoint
 Q.EquipmentUI:Open("craft");local ui=Q.EquipmentUI
 Eq(Q.UI.tab,"equipment");Eq(ui.frame:IsShown(),true);Eq(ui.entry.id,900201)
 Eq(ui.itemRows[1].entry.id,900201);Eq(ui.reagentRows[1].item.id,900202)
 Eq(ui.reagentRows[1].title:GetText(),"2 × Реагент")
 ui.offset=100;ui:Refresh();Eq(ui.offset,0)
 ui:Filters().search="ничего";ui:Refresh();Eq(ui.entry,nil);Eq(ui.empty:IsShown(),true)
 ui:Filters().search="";ui:Refresh();Eq(ui.entry.id,900201)
 ui:Open("pvp");Eq(ui.section,"pvp");Eq(Q.state.char.journey,journey);Eq(Q.state.char.waypoint,waypoint)
 Q.MenuUI:Open("route");Eq(ui.frame:IsShown(),false)
 E.Categories,E.Items,E.Info=oldCategories,oldItems,oldInfo
end)
Test("equipment catalogue NPC preview uses confirmed source and discards stale card",function()
 local oldCategories,oldItems=E.Categories,E.Items
 E.Categories=function() return {{key="raid",title="Рейд"}},"ready" end
 E.Items=function() return {{key="boss",name="Босс",source="Рейд",npc={id=900301,npcNames={ruRU="Тестовый босс",enUS="Test boss"}}}},"ready" end
 Q:Initialize();Q.EquipmentUI:Open("raids");local ui=Q.EquipmentUI
 if Q.UI.exportFrame then Q.UI.exportFrame:Hide() end
 local task=ui:Task();assert(task)
 Eq(ui.preview.referenceOnly,true);Eq(ui.preview.routeButton:IsShown(),false)
 local oldNavigate=Q.PathBridge.Navigate;local routed=false
 Q.PathBridge.Navigate=function() routed=true end
 ui.preview:Travel(false);Eq(routed,false);Q.PathBridge.Navigate=oldNavigate
 local npc=Q.Guide.ActionNPC(task,Q.knowledge,Q.snapshot,Q.state.char.preferences)
 Eq(npc.id,900301);Eq(Q.Guide.PreviewTargets(task,Q.knowledge,Q.snapshot,{})[1].id,npc.id)
 ui.entry={key="another",npc={id=900302}};Eq(E.Actor(task,Q.knowledge,Q.snapshot),nil)
 Q.MenuUI:Open("route");Eq(ui:Task(),nil);Eq(E.Actor(task,Q.knowledge,Q.snapshot),nil)
 E.Categories,E.Items=oldCategories,oldItems
end)
