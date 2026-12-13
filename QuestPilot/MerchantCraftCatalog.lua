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

-- Ordinary vendor supplies, checked against QuestieDB 1.1.13 vendor membership.
-- Do not infer this from vendor sell value: almost every reagent has one.
local supplies={
 [2320]=true,[2321]=true,[4291]=true,[8343]=true,[14341]=true, -- thread
 [2324]=true,[2325]=true,[2604]=true,[2605]=true,[4340]=true,[4341]=true,[4342]=true,
 [6260]=true,[6261]=true,[10290]=true, -- bleach and dyes
 [4289]=true,[4399]=true,[4400]=true,[4470]=true,[11291]=true, -- salt, stocks, wood
 [2880]=true,[3466]=true,[3857]=true,[3371]=true,[3372]=true,[8925]=true, -- flux, coal, vials
}
local function importName(name)
 if not U.Safe(name) or type(name)~="string" or #name>250 or name:find('[%z\1-\31\127%^;"|]') then return end
 name=name:match("^%s*(.-)%s*$")
 return name~="" and name or nil
end
local function nativeName(id)
 local api=_G.C_Item or {}
 local name=U.Call(api.GetItemInfo or _G.GetItemInfo,id)
 if name==nil then U.Call(api.RequestLoadItemDataByID,id) end
 return importName(name)
end
local function ownedReagent(id)
 local n=U.Call((_G.C_Item or {}).GetItemCount or _G.GetItemCount,id,true,false,true)
 return U.Number(n) and n>=0 and n<=1000000000 and math.floor(n) or 0
end
local function searchTerm(name,count)
 local a=_G.Auctionator
 local api=type(a)=="table" and a.API and a.API.v1
 if type(api)=="table" and type(api.ConvertToSearchString)=="function" and type(api.ConvertFromSearchString)=="function" then
  local encoded=U.Call(api.ConvertToSearchString,"QuestPilot",{searchString=name,isExact=true,quantity=count,categoryKey=""})
  if not U.Safe(encoded) or type(encoded)~="string" or #encoded>1000 or encoded:find("[%z\1-\31\127%^|]") then return end
  local decoded=U.Call(api.ConvertFromSearchString,"QuestPilot",encoded)
  if not U.Safe(decoded) or type(decoded)~="table" or decoded.searchString~=name or decoded.isExact~=true or decoded.quantity~=count then return end
  return encoded
 end
 -- Auctionator 359 / 8.3+ batch format: exact name, 12 filter fields, quantity.
 -- '#' is the provider's unspecified reagent tier. This is data, never Lua.
 return table.concat({'"'..name..'"',"","","","","","","","","","","#","",tostring(count)},";")
end

-- Read-only preparation. No Auctionator list writes, AH searches or purchases.
function M.Shopping(row,crafts,subtractOwned)
 if not row or not row.merchantCraft or not U.ID(row.id) or not U.ID(row.spellID) then return nil,"selection" end
 if not U.ID(crafts) or crafts>99 then return nil,"quantity" end
 M.Materials(row)
 if row.materialsPending then return nil,"materials" end
 local result={market={},vendor={},covered=0,crafts=crafts}
 local byID,ordered={},{}
 for _,r in ipairs(row.reagents) do
  if not byID[r.id] then byID[r.id]={id=r.id,count=0};ordered[#ordered+1]=byID[r.id] end
  byID[r.id].count=byID[r.id].count+r.count*crafts
  if byID[r.id].count>1000000 then return nil,"quantity" end
 end
 local pending=false
 for _,r in ipairs(ordered) do
  local have=subtractOwned and ownedReagent(r.id) or 0
  r.required=r.count;r.owned=have;r.count=math.max(0,r.count-have)
  if r.count>0 then
   r.name=nativeName(r.id)
   if not r.name then pending=true;r.name=T("Предмет #","Item #")..r.id end
   local list=supplies[r.id] and result.vendor or result.market;list[#list+1]=r
  else result.covered=result.covered+1 end
 end
 if pending then return result,"names" end
 if #result.market==0 then return result,"empty" end
 local name=nativeName(row.id) or importName(row.name) or (T("Предмет #","Item #")..row.id)
 local parts={"QuestPilot: "..name.." x"..crafts}
 for _,r in ipairs(result.market) do
  local term=searchTerm(r.name,r.count)
  if not term then return result,"format" end
  parts[#parts+1]=term
 end
 result.import=table.concat(parts,"^")
 return result,"ready"
end
