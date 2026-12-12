-- Read-only catalogue policy. Provider data is normalized by the two adapters.
local _,Q=...
local E={}
Q.EquipmentCatalog=E
local U,A=Q.Util,Q.DungeonAtlas
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local classes={
 {"WARRIOR","Воин","Warrior",{"Оружие","Неистовство","Защита"},{"Arms","Fury","Protection"},{"str","str","tank"}},
 {"PALADIN","Паладин","Paladin",{"Свет","Защита","Воздаяние"},{"Holy","Protection","Retribution"},{"heal","tank","str"}},
 {"HUNTER","Охотник","Hunter",{"Повелитель зверей","Стрельба","Выживание"},{"Beast Mastery","Marksmanship","Survival"},{"agi","agi","agi"}},
 {"ROGUE","Разбойник","Rogue",{"Ликвидация","Бой","Скрытность"},{"Assassination","Combat","Subtlety"},{"agi","agi","agi"}},
 {"PRIEST","Жрец","Priest",{"Послушание","Свет","Тьма"},{"Discipline","Holy","Shadow"},{"heal","heal","caster"}},
 {"SHAMAN","Шаман","Shaman",{"Стихии","Совершенствование","Исцеление"},{"Elemental","Enhancement","Restoration"},{"caster","agi","heal"}},
 {"MAGE","Маг","Mage",{"Тайная магия","Огонь","Лёд"},{"Arcane","Fire","Frost"},{"caster","caster","caster"}},
 {"WARLOCK","Чернокнижник","Warlock",{"Колдовство","Демонология","Разрушение"},{"Affliction","Demonology","Destruction"},{"caster","caster","caster"}},
 {"DRUID","Друид","Druid",{"Баланс","Сила зверя","Исцеление"},{"Balance","Feral Combat","Restoration"},{"caster","feral","heal"}},
}
function E.Classes()
 local out={{id="all",name=T("Все классы","All classes")}}
 for _,c in ipairs(classes) do out[#out+1]={id=c[1],name=T(c[2],c[3])} end
 return out
end
function E.Specs(class)
 local out={{id="all",name=T("Все спеки","All specs"),class=class~="all" and class or nil,role=class~="all" and "any" or nil}}
 for _,c in ipairs(classes) do if c[1]==class then
  for i=1,3 do out[#out+1]={id=tostring(i),name=T(c[4][i],c[5][i]),class=class,role=c[6][i]} end
 end end
 return out
end
function E.Spec(class,id)
 local options=E.Specs(class)
 for _,v in ipairs(options) do if v.id==id then return v end end
 return options[1]
end
function E.Categories(section)
 if section=="craft" then return Q.MerchantCraftCatalog.Categories() end
 return Q.JournalCatalog.Categories(section)
end
function E.Items(section,key)
 if section=="craft" then return Q.MerchantCraftCatalog.Items(key) end
 return Q.JournalCatalog.Items(section,key)
end
function E.Owned(id)
 if not U.ID(id) then return 0 end
 local count=U.Call((_G.C_Item or {}).GetItemCount or _G.GetItemCount,id,true)
 return U.Number(count) and math.max(0,count) or 0
end
function E.Info(row)
 if U.ID(row.id) then
  local info=A.Item(row)
  if row.merchantCraft then
   if not info.loaded then info.name=row.name end
   if info.level==nil then info.level=row.requiredLevel end
   for k,v in pairs(row.itemFacts or {}) do if info[k]==nil then info[k]=v end end
   -- The checked item type remains usable before the client's tooltip is cached.
   if info.classID then info.loaded=true end
  end
  if info.name=="" then info.name=T("Предмет #","Item #")..row.id end
  return info
 end
 local spell=U.ID(row.spellID) and U.Call((_G.C_Spell or {}).GetSpellInfo,row.spellID)
 return {name=type(spell)=="table" and U.Text(spell.name) or row.name or T("Нет данных","No data"),
  icon=A.Texture(type(spell)=="table" and spell.iconID or row.icon) or "Interface\\Icons\\INV_Misc_QuestionMark",
  quality=row.quality or 1,loaded=true,kind=row.kind or ""}
end
function E.SearchText(value)
 local s=type(value)=="string" and value or ""
 -- Lua lower() is ASCII only; case-insensitive Russian search matches the game.
 s=s:gsub("Ё","ё"):gsub("[\208\209][\128-\191]",function(c)
  local a,b=c:byte(1,2)
  if a==208 and b>=144 and b<=159 then return string.char(208,b+32) end
  if a==208 and b>=160 and b<=175 then return string.char(209,b-32) end
  return c
 end)
 return s:lower():gsub("[’'`%-]","")
end
function E.Matches(row,info,filters)
 local f=filters or {};local spec=E.Spec(f.class or "all",f.spec or "all")
 if row.class and spec.class and row.class~=spec.class then return false end
 if row.classes and spec.class then
  local allowed=false;for _,class in ipairs(row.classes) do if class==spec.class then allowed=true end end
  if not allowed then return false end
 end
 if row.faction and Q.snapshot and Q.snapshot.faction and row.faction~=Q.snapshot.faction then return false end
 if f.hideOwned and E.Owned(row.id)>0 then return false end
 local required=info.level or row.requiredLevel or row.level
 if f.level and U.Number(required) and Q.snapshot and required>(Q.snapshot.level or 1) then return false end
 -- Class usability still applies when no specialization was selected.
 local policy={id=spec.class and "catalog" or "all",class=spec.class,role=spec.role}
 if not A.Relevant(info,policy) then return false end
 if f.slot and f.slot~="all" and info.loaded and info.classID then
  if f.slot=="weapon" and info.classID~=2 then return false end
  if f.slot=="armor" and info.classID~=4 then return false end
  if f.slot=="trinket" and info.equip~="INVTYPE_TRINKET" then return false end
 end
 local query=E.SearchText(f.search)
 if query~="" then
  local text=E.SearchText(table.concat({info.name or "",row.name or "",row.source or "",row.group or "",row.requirements or "",row.id and tostring(row.id) or ""}," "))
  if not text:find(query,1,true) then return false end
 end
 return true
end
function E.Actor(task,knowledge,snapshot)
 local ui=Q.EquipmentUI
 if not task or not task.catalogKey or not ui or not ui.frame or not ui.frame:IsVisible()
  or Q.UI.tab~="equipment" or Q.UI.advanced or not ui.entry or ui.entry.key~=task.catalogKey
  or ui.categoryKey~=task.catalogCategory or ui.section~=task.catalogSection then return end
 local npc=ui.entry.npc
 if type(npc)~="table" or not U.ID(npc.id) then return end
 local name=knowledge and knowledge:Read("Npc",npc.id,"name")
 if not name or name=="" then name=npc.npcNames and npc.npcNames[Q.Locale.Game(snapshot and snapshot.locale)] end
 if not Q.Automation.TargetMacro(name) then return end
 return {id=npc.id,name=name,role=ui.entry.source or "",displayID=npc.displayID,location=U.Copy(npc.location)}
end
