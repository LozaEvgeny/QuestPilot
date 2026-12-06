local _,Q=...
local U,R=Q.Util,{}
Q.BiSRewards=R
function R.IDs()
    local out,seen={},{}
    for _,data in pairs(Q.Locale.Catalog("BiSRewardData")) do for _,id in ipairs(data.ids) do
        if not seen[id] then out[#out+1]=id;seen[id]=true end
    end end
    return out
end
function R.Owned(id,s) return U.Number((s.rewardItems or {})[id]) and s.rewardItems[id]>0 end
function R.Route(id,k,s,p)
    local data=Q.Locale.Catalog("BiSRewardData")[id];if not data or not s then return end
    local item=Q.Locale.Catalog("BiSData").items[id]
    local out={kind="reward",id=id,title=Q.Locale.Translate("Получить: ")..item.name,rows={},done=false}
    if R.Owned(id,s) then out.done=true;out.message=Q.Locale.Translate("Предмет уже есть: сумки, экипировка или известное содержимое банка.");return out end
    if s.completed[data.quest] and not s.quests[data.quest] then
        out.done=true;out.message=Q.Locale.Translate("Задание уже сдано. Эта награда одноразовая. Проверь банк и восстановление предметов; если выбрана другая награда, используй альтернативу. Повторять цепочку нельзя.");return out
    end
    if not k:Get(data.quest) then
        out.issue="missing";out.message=Q.Locale.Translate("Для проверки этой цепочки включи QuestieDB. Подсказка выше сохранена; маршрут появится после загрузки базы.");return out
    end
    local route=Q.Journeys.Quest(data.quest,k,s,p,false,true)
    for _,row in ipairs(route.rows) do
        if not k:Get(row.id) and not s.quests[row.id] and not s.completed[row.id] then
            out.issue="missing";out.message=Q.Locale.Translate("Не хватает данных о предквесте. Обнови или включи QuestieDB; неизвестное задание не считается выполненным.");return out
        end
    end
    out.rows=route.rows;out.current=route.current;out.task=route.task;out.issue=route.issue
    -- Take all three parallel Tirion quests first, then finish the unfinished
    -- objectives before turning in. A skipped prerequisite is never completion.
    if data.parallel and route.current then
        local early=false;for _,qid in ipairs(data.parallel) do if qid==route.current.id then early=true end end
        if early then
            local chosen
            for _,qid in ipairs(data.parallel) do if not s.completed[qid] and not s.quests[qid] then chosen=qid;break end end
            if not chosen then for _,qid in ipairs(data.parallel) do if s.quests[qid] and not s.quests[qid].ready then chosen=qid;break end end end
            if chosen then
                local part=Q.Journeys.Quest(chosen,k,s,p,false,true)
                -- Keep explicit deferrals and structural issues of the full chain.
                if route.issue~="deferred" and route.issue~="cycle" and route.issue~="missing" then
                    out.current=part.current;out.task=part.task;out.issue=part.issue
                end
            end
        end
    end
    local task=out.task
    if task then
        task.rewardItem=id
        if task.action=="turnin" and task.id==data.quest then
            task.instruction=(task.instruction or Q.Locale.Translate("Сдай задание."))..Q.Locale.Translate("\nНаграда: выбери «")..item.name..Q.Locale.Translate("». Выбор выполняется вручную, один раз.")
        elseif data.parallel and task.action=="accept" and (task.id==5542 or task.id==5543 or task.id==5544) then
            task.instruction=Q.Locale.Translate("У Тириона возьми сразу три задания: «Псы-демоны», «Окровавленные небеса» и «Мясо личинок-трупоедов».")
        end
        -- The escort moves: no static waypoint is presented as Taelan's position.
        if task.id==5944 and task.action=="objective" then task.location=nil end
        local dungeon=task.action=="objective" and task.startDungeon and Q.DungeonCatalog[task.startDungeon]
        if dungeon then
            if not (s.inInstance and s.instanceID==dungeon.instanceID) then
                local entry=Q.Dungeons:Entry(task.startDungeon,k)
                if entry then out.task={id=task.id,action="waypoint",title=Q.Dungeons:Name(task.startDungeon),location=entry.location,
                    journey=true,dungeonEntry=true,rewardItem=id,instruction=Q.Locale.Translate("Собери группу и войди в подземелье.\n")..(task.instruction or ""),source=task.source} end
            else task.location=nil end
        end
    end
    if not out.task then out.message=Q.Journeys.PauseText(route,k,s) end
    return out
end
function R.Actor(task,k,s)
    if not task or not Q.Locale.Catalog("BiSRewardData")[task.rewardItem] or task.action~="objective" then return end
    local log=s.quests[task.id];local actor=Q.BiSRewardActors[task.id]
    if not actor or not log or log.ready or log.failed then return end
    local member=false;for _,qid in ipairs(Q.Locale.Catalog("BiSRewardData")[task.rewardItem].ids) do if qid==task.id then member=true end end
    if not member then return end
    local name=k:Read("Npc",actor.entityID,"name") or actor.npcNames[Q.Locale.Game(s.locale)]
    if not Q.Automation.TargetMacro(name) then return end
    return {id=actor.entityID,name=name,role=task.id==5944 and Q.Locale.Translate("Сопровождай и защищай") or Q.Locale.Translate("Собеседник текущего этапа")}
end
function R.Start(id)
    if not Q.Locale.Catalog("BiSRewardData")[id] or U.Call(_G.InCombatLockdown) then return false end
    local s=Q.game:Snapshot();Q.game:Enrich(s,Q.knowledge,R.IDs());Q.snapshot=s
    return Q.Journeys.Start({kind="reward",id=id})
end
function R.Describe(id,route,k,s)
    local data=Q.Locale.Catalog("BiSRewardData")[id];if not data then return {} end
    local lines={Q.Locale.Translate("|cffffd36fПолучение вещи|r"),data.difficulty,data.summary,Q.Locale.Translate("Награда выбирается вручную. Не бери другой вариант, если собираешь этот комплект.")}
    if not route then return lines end
    if route.message then lines[#lines+1]=route.message end
    if route.current then
        lines[#lines+1]=Q.Locale.Translate("\nСейчас: ")..(Q.L[route.current.action] or "").." — "..route.current.title
        if route.task and route.task.instruction then lines[#lines+1]=route.task.instruction end
        local point=route.task and route.task.location
        if U.Location(point) then
            local map=U.Call(_G.C_Map and C_Map.GetMapInfo,point.mapID)
            lines[#lines+1]=string.format("%s: %.1f, %.1f",map and map.name or (Q.Locale.Translate("Карта ")..point.mapID),point.x*100,point.y*100)
        end
    end
    local rows=Q.Journeys.Sequence(data.quest,k,s,Q.state.char.preferences,false,true)
    lines[#lines+1]=Q.Locale.Translate("\nЦепочка:")
    for i,row in ipairs(rows) do
        local log=s.quests[row.id];local status=log and (log.ready and Q.Locale.Translate("Можно сдать") or Q.Locale.Translate("В журнале")) or s.completed[row.id] and Q.Locale.Translate("Сдано") or Q.Locale.Translate("Не взято")
        lines[#lines+1]=i..". "..Q.Journeys.Name(row.id,k,s).." — "..status
    end
    return lines
end
