-- Read-only recommendations and ownership. Never roll, equip, buy or select rewards.
local _,Q=...
local U,L=Q.Util,{}
Q.DungeonBiS=L

function L.Supported(s) return s and s.class=="SHAMAN" and s.faction=="Horde" end
function L.Current(s)
    if not s or not s.inInstance or s.instanceType~="party" then return end
    for key,d in pairs(Q.DungeonCatalog) do if d.instanceID==s.instanceID then return key end end
end
function L.Membership(id,filter)
    local sets,slot,reason={}
    for i,set in ipairs(Q.Locale.Catalog("BiSData").sets) do
        for _,e in ipairs(set.entries) do if e.id==id and (not filter or filter=="all" or filter==set.key) then
            sets[#sets+1]={index=i,key=set.key,name=set.name};slot=slot or e.label;reason=reason or e.reason
        end end
    end
    return sets,slot,reason
end
function L.ReadInventory(s)
    s.bisItems={};s.equippedItems={}
    local equipped={}
    for slot=1,19 do
        local id=U.Call(_G.GetInventoryItemID,"player",slot)
        if U.ID(id) then equipped[id]=true;s.equippedItems[slot]=id end
    end
    local fn=_G.C_Item and C_Item.GetItemCount or _G.GetItemCount
    for id in pairs(Q.Locale.Catalog("BiSData").items) do
        local carried=U.Call(fn,id,false,false,false)
        local total=U.Call(fn,id,true,false,false)
        carried=U.Number(carried) and carried>=0 and carried or nil
        total=U.Number(total) and total>=0 and total or nil
        s.bisItems[id]={equipped=equipped[id]==true,carried=carried,total=total}
    end
end
function L.Status(id,s,quest)
    local x=s and s.bisItems and s.bisItems[id] or {}
    if x.equipped then return Q.Locale.Translate("Надето"),true,"equipped" end
    if x.carried and x.carried>0 then return Q.Locale.Translate("В сумке"),true,"bags" end
    if x.total and x.total>0 then return x.carried~=nil and Q.Locale.Translate("В банке") or Q.Locale.Translate("Уже есть"),true,x.carried~=nil and "bank" or "owned" end
    if s and Q.BiSRewards.Owned(id,s) then return Q.Locale.Translate("Уже есть"),true,"owned" end
    if quest and s and s.completed and s.completed[quest] and not (s.quests and s.quests[quest]) then
        return Q.Locale.Translate("Квест сдан — проверь награду"),false,"completed"
    end
    return x.carried~=nil and Q.Locale.Translate("Не найдено") or Q.Locale.Translate("Наличие неизвестно"),false,x.carried~=nil and "missing" or "unknown"
end
function L.Rows(key,s,filter,neededOnly)
    local out={}
    if not L.Supported(s) then return out end
    for index,source in ipairs(Q.Locale.Catalog("DungeonBiSSources")[key] or {}) do
        local sets,slot,reason=L.Membership(source.id,filter)
        local item=Q.Locale.Catalog("BiSData").items[source.id]
        local status,owned,state=L.Status(source.id,s,source.quest)
        if item and #sets>0 and (not neededOnly or not owned and state~="completed") then
            out[#out+1]={id=source.id,source=source,index=index,key=key,item=item,sets=sets,slot=slot,reason=reason,
                status=status,owned=owned,state=state,needed=not owned and state~="completed"}
        end
    end
    table.sort(out,function(a,b)
        if a.needed~=b.needed then return a.needed end
        if a.owned~=b.owned then return not a.owned end
        return a.index<b.index
    end)
    return out
end
function L.Task(row,k,s,p)
    if not row then return end
    local src=Q.Locale.Catalog("DungeonBiSSources")[row.key] and Q.Locale.Catalog("DungeonBiSSources")[row.key][row.index]
    if not src or src.id~=row.id then return end
    if src.kind=="quest" then
        if row.owned or row.state=="completed" then return end
        local route=Q.Locale.Catalog("BiSRewardData")[row.id] and Q.BiSRewards.Route(row.id,k,s,p)
            or Q.Journeys.Quest(src.quest,k,s,p,false,true)
        return route and route.task
    end
    if U.ID(src.npc) then return {id=row.id,action="loot:"..row.key..":"..row.index,dungeonBiS=row.key,sourceIndex=row.index,indoor=true} end
end
function L.Actor(task,k,s)
    if not task or not L.Supported(s) then return end
    local src=Q.Locale.Catalog("DungeonBiSSources")[task.dungeonBiS] and Q.Locale.Catalog("DungeonBiSSources")[task.dungeonBiS][task.sourceIndex]
    if not src or src.id~=task.id or not U.ID(src.npc) or src.kind=="quest"
        or task.action~="loot:"..task.dungeonBiS..":"..task.sourceIndex or #L.Membership(src.id)==0 then return end
    local name=k and k:Read("Npc",src.npc,"name")
    if type(name)~="string" or name=="" then
        local locale=Q.Locale.Game(s.locale)
        name=(locale=="ruRU" and src.ru or locale=="enUS" and src.en)
    end
    if not Q.Automation.TargetMacro(name) then return end
    return {id=src.npc,name=name,role=Q.Locale.Translate("Источник добычи: ")..Q.Locale.Catalog("BiSData").items[src.id].name,questID=task.id,action=task.action}
end
function L.QuestState(row,s,k)
    local src=row.source
    if src.kind~="quest" then return end
    if row.state=="completed" then return Q.Locale.Translate("Задание уже сдано. Если вещь не найдена, проверь банк или выбранную тогда награду: повторно пройти одноразовое задание нельзя.") end
    for _,id in ipairs(src.stages or {}) do
        local log=s.quests and s.quests[id]
        if log then return Q.Locale.Translate("Этап для этого данжа в журнале: ")..U.Text(log.title or k:Name(id,s))..(log.ready and Q.Locale.Translate(" — выполнен.") or Q.Locale.Translate(" — выполнить.")) end
    end
    local all=true
    for _,id in ipairs(src.stages or {}) do if not (s.completed and s.completed[id]) then all=false end end
    return all and Q.Locale.Translate("Этапы в этом данже уже пройдены. Осталось продолжить цепочку и забрать награду.")
        or Q.Locale.Translate("Нужный этап ещё не взят. Сначала проверь квест и предшествующие задания цепочки.")
end
