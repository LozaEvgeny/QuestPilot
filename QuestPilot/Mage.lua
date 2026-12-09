local _,Q=...
local U,M=Q.Util,{}
Q.Mage=M
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function amount(s,id)
    local n=(s.items or {})[id]
    return U.Number(n) and n>=0 and n%1==0 and n or nil
end
local function contains(ids,id) for _,v in ipairs(ids or {}) do if v==id then return true end end return false end

-- Items of Power has a hidden intermediate reagent. Do not send a player to
-- arbitrary Jade-dropping creatures instead of the Witherbark/charging stage.
-- Bag counts change guidance only; quest readiness/history remain client-owned.
function M:Current(id,s,k)
    if id~=1948 then return end
    local log=s.quests[id]
    if not log or log.ready or log.failed then return end
    local f=k and k:Get(id)
    if not k or not k.IsClassQuest(f,8) or not contains(f.requiredItems,7273) then return end
    local rows=f.targets and f.targets[3] or {}
    if #rows~=2 or rows[1][1]~=1529 or rows[2][1]~=7272 then return end
    local out={stage="mage-wand-check",targets={},instruction=T(
        "Проверь предметы в сумках: 1 нефрит, 10 тотемных палочек Сухокожих для зарядки или уже заряженный молнией жезл. Подробный порядок — в подсказке.",
        "Check your bags: 1 Jade, 10 Witherbark Totem Sticks for charging, or the finished Bolt Charged Bramble. Open the hint for the full sequence.")}
    local function entity(kind,eid,role,itemID)
        local name=k:Read(kind,eid,"name")
        if type(name)~="string" or name=="" then return end
        out.targets[#out.targets+1]={kind=kind,id=eid,name=name,role=role,itemID=itemID,action="loot"}
    end
    local jade,sticks,bramble=amount(s,1529),amount(s,7273),amount(s,7272)
    local brambleDone,ambiguous=k:TargetState(log,3,rows[2],rows,id)
    local jadeDone,jadeAmbiguous=k:TargetState(log,3,rows[1],rows,id)
    if ambiguous or jadeAmbiguous then return out end
    -- Credited journal objectives retire their sources even before the ready flag.
    if brambleDone then bramble=1 end
    if jadeDone then jade=1 end
    if jade==nil or bramble==nil or bramble==0 and sticks==nil then return out end
    if bramble>0 then
        if jade<1 then
            out.stage="mage-wand-jade"
            out.instruction=T("Заряженный жезл уже в сумке. Осталось добыть 1 нефрит: можно купить на аукционе или у другого игрока. Затем отнеси оба предмета Табете.",
                "The bramble is in your bags. Obtain 1 Jade, for example from the auction house or another player, then return both items to Tabetha.")
            entity("Item",1529,T("Нефрит — можно купить","Jade — tradable"),1529)
        else
            out.stage="mage-wand-return"
            out.instruction=T("Нефрит и заряженный жезл собраны. Вернись к Табете, Пылевые топи 46.1, 57.1. Сдача подтвердится только в игре.",
                "Jade and the bramble are collected. Return to Tabetha, Dustwallow Marsh 46.1, 57.1. The game must confirm the turn-in.")
            out.location=Q.Navigation.Nearest(k:Givers(f.finishers),s.position)
        end
    elseif sticks>=10 then
        out.stage="mage-wand-charge";out.itemID=7273
        out.instruction=T("10 палочек собраны. В Нагорье Арати подойди к центральному камню Круга Внешнего Связывания, 52.0, 50.8. Используй палочки, затем подбери появившийся заряженный жезл кликом.",
            "You have 10 sticks. Go to the central stone in the Circle of Outer Binding, Arathi Highlands 52.0, 50.8. Use the sticks, then click to collect the bramble that appears.")
        if contains(k:Read("Item",7272,"objectDrops"),103662) then
            out.location=Q.Navigation.Nearest(k:Spawns("Object",103662),s.position)
            entity("Object",103662,T("После зарядки забери предмет","Collect after charging"),7272)
        end
    else
        out.stage="mage-wand-sticks"
        out.instruction=string.format(T("Собери тотемные палочки Сухокожих: %d/10. Убивай и обыскивай троллей Сухокожих в Нагорье Арати. После десятой палочки маршрут переключится на камень для зарядки.",
            "Collect Witherbark Totem Sticks: %d/10. Kill and loot Witherbark trolls in Arathi Highlands. After the tenth stick, guidance switches to the charging stone."),sticks)
        local points={}
        for i,npc in ipairs(k:Read("Item",7273,"npcDrops") or {}) do
            if i>40 then break end
            local found=false
            for _,point in ipairs(k:Spawns("Npc",npc)) do
                if point.mapID==1417 then points[#points+1]=point;found=true end
            end
            if found then entity("Npc",npc,T("Добыча: тотемные палочки Сухокожих","Loot: Witherbark Totem Sticks"),7273) end
        end
        out.location=Q.Navigation.Nearest(points,s.position)
    end
    return out
end

function M:Targets(task,k,s)
    if not task or task.action~="objective" or task.fromBag or task.objectivesCollected then return end
    local current=self:Current(task.id,s,k)
    return current and current.targets
end
