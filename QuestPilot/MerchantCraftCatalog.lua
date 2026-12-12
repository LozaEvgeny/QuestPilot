-- Equipment whose recipe is sold for Merchant's Favor at the trading camps.
-- Reviewed game facts supply the scope; only the current client supplies materials.
local _,Q=...
local M,U={},Q.Util
Q.MerchantCraftCatalog=M
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local order={"tailoring","leatherworking","blacksmithing","enchanting","engineering"}
local titles={tailoring={"Портняжная экипировка","Tailored equipment"},leatherworking={"Кожаная экипировка","Leatherworked equipment"},blacksmithing={"Кованая экипировка","Smithed equipment"},
 enchanting={"Оружие и реликвии","Weapons & relics"},engineering={"Инженерная экипировка","Engineered equipment"}}
function M.Default(class)
 if class=="MAGE" or class=="PRIEST" or class=="WARLOCK" then return "tailoring" end
 if class=="WARRIOR" or class=="PALADIN" then return "blacksmithing" end
 return "leatherworking"
end
function M.Categories()
 local out={}
 for _,key in ipairs(order) do
  local count=0;for _,r in ipairs(Q.MerchantCraftData.recipes) do if r.profession==key then count=count+1 end end
  out[#out+1]={key=key,title=T(unpack(titles[key])),subtitle=(key=="enchanting" and T("Наложение чар · ","Enchanting · ") or T("Вещей: ","Equipment: "))..count,
   description=T("Экипировка по рецептам за торговые обязательства. Выбери вещь: справа указаны продавец, цена и материалы.","Equipment made from Merchant's Favor recipes. Select an item to see its recipe vendor, cost and materials.")}
 end
 return out,"ready"
end
local function vendor(profession)
 local side=Q.snapshot and Q.snapshot.faction or U.Call(_G.UnitFactionGroup,"player")
 local p=Q.MerchantCraftData.professions[profession]
 local v=p and p.vendors[side]
 if not v then return end
 local out=U.Copy(v)
 out.name=Q.knowledge and Q.knowledge:Read("Npc",v.id,"name") or v.npcNames[Q.Locale.Get()]
 return out
end
function M.Items(key)
 if not titles[key] then return {},"unknown_category" end
 local observed={}
 for _,r in ipairs(Q.CraftingCatalog.Items(key)) do if r.spellID then observed[r.spellID]=r end end
 local rows={};local actor=vendor(key)
 for _,fact in ipairs(Q.MerchantCraftData.recipes) do if fact.profession==key then
  local live=observed[fact.spellID]
  local row={key="merchant:"..fact.recipeItemID,id=fact.outputID,spellID=fact.spellID,recipeItemID=fact.recipeItemID,
   kind="recipe",merchantCraft=true,profession=key,name=live and live.name or T(fact.nameRU or ("Предмет #"..fact.outputID),fact.nameEN),
   classes=fact.classes,
   skill=fact.skill,cost=fact.cost,currencyID=3402,requiredLevel=fact.level,
   itemFacts={classID=fact.classID,subID=fact.subClass,equip=fact.equip},
   reagents={},materialsPending=true,
   learned=live and live.learned,npc=actor and U.Copy(actor),quality=fact.quality}
  local camp=Q.snapshot and Q.snapshot.faction=="Alliance" and T("Красногорье, Три Угла","Redridge Mountains, Three Corners")
   or T("Степи, торговый лагерь к западу от Перекрёстка","The Barrens, trading camp west of the Crossroads")
  row.source=(actor and actor.name or T("Торговец профессии","Profession vendor")).." — "..camp
  if actor and actor.location then row.source=row.source..string.format("\n%.1f, %.1f",actor.location.x*100,actor.location.y*100) end
  row.source=row.source..T("\nЗа валюту покупается рецепт. Саму вещь нужно изготовить.","\nThe currency buys the recipe. Craft the equipment separately.")
  row.requirements=T("Навык профессии: ","Profession skill: ")..tostring(fact.skill or "?")
  row.sourceURL="https://www.wowhead.com/forever/item="..fact.recipeItemID
  rows[#rows+1]=row
 end end
 table.sort(rows,function(a,b)
  local al,bl=a.requiredLevel or 1000,b.requiredLevel or 1000
  if al~=bl then return al<bl end
  if a.skill~=b.skill then return (a.skill or 1000)<(b.skill or 1000) end
  return a.name<b.name
 end)
 return rows,"ready"
end

-- Ask the current client, not pre-hotfix saved observations. This does not open
-- a profession, learn a recipe, buy an item or perform a crafting action.
function M.Materials(row)
 if not row or not row.merchantCraft or not U.ID(row.spellID) then return end
 row.reagents={};row.outputCount=nil;row.materialsPending=true
 local api=_G.C_TradeSkillUI
 local s=U.Call(type(api)=="table" and api.GetRecipeSchematic,row.spellID,false)
 if not U.Safe(s) or type(s)~="table" or not U.ID(s.outputItemID) or s.outputItemID~=row.id
  or not U.Safe(s.reagentSlotSchematics) or type(s.reagentSlotSchematics)~="table" then return end
 local slots=s.reagentSlotSchematics
 if #slots>32 then return end
 local out={}
 for _,slot in ipairs(slots) do
  if not U.Safe(slot) or type(slot)~="table" then return end
  local basic=_G.Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 0
  if not U.Safe(slot.reagentType) then return end
  if slot.reagentType==nil or slot.reagentType==basic then
   local options=slot.reagents
   if not U.Safe(options) or type(options)~="table" or #options~=1 then return end
   local item=options[1]
   if not U.Safe(item) or type(item)~="table"
    or not U.ID(item.itemID) or not U.ID(slot.quantityRequired) or slot.quantityRequired>100000 then return end
   out[#out+1]={id=item.itemID,count=slot.quantityRequired}
  end
 end
 row.reagents=out;row.outputCount=U.ID(s.quantityMin) and s.quantityMin or 1;row.materialsPending=false
end
