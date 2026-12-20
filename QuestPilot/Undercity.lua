local _,Q=...
local U,R=Q.Util,{}
Q.Undercity=R
local function T(ru,en) return Q.Handbook.Text(ru,en) end
function R.Mode(active)
    local c=Q.state and Q.state.char or {}
    local value=active and c.undercityActiveMode or c.undercityMode
    return U.ID(value) and Q.UndercityData.modes[value] and value or 1
end
function R.FilterEnabled()
    return not (Q.state and Q.state.char and Q.state.char.undercityXPFilter==false)
end
function R.InMode(chapter,mode)
    return mode==3 and chapter.group or mode==2 and chapter.early or mode==1 and not chapter.group
end
function R.QuestLevel(f,log)
    local level=log and log.level or f and f.level
    return U.ID(level) and level or nil
end
function R.LowLevel(f,log,s)
    local level=R.QuestLevel(f,log)
    -- A level-based recommendation, not a prediction of server XP rewards.
    -- Unknown/scaling levels are not silently classified as low-level quests.
    return level and level<s.level-5 or false
end
local function compatible(f,s)
    return f and (not f.classMask or U.MaskMatches(f.classMask,3)==true)
        and (not f.raceMask or U.RaceMatches(f.raceMask,s.raceID)==true)
end
local function recommended(entry,f)
    return math.max(entry.chapter.min,f and f.minLevel or 1,(f and f.level or 1)-2)
end
function R.Catalog(k)
    if R.provider==k and R.revision==(k and k.revision) and R.entries then return R.entries end
    local entries,seen={},{}
    local function add(id,chapter,depth)
        if not U.ID(id) or seen[id] or depth>24 or #entries>=500 then return end
        seen[id]=true
        local f=k and k:Get(id)
        if f then
            for _,list in ipairs({f.preAll or {},f.preAny or {}}) do
                for _,pre in ipairs(list) do add(math.abs(pre),chapter,depth+1) end
            end
            add(f.parent,chapter,depth+1);add(f.startsWith,chapter,depth+1)
        end
        entries[#entries+1]={id=id,chapter=chapter,index=#entries+1}
    end
    for _,chapter in ipairs(Q.UndercityData.chapters) do
        for _,id in ipairs(chapter.ids) do add(id,chapter,0) end
    end
    R.provider=k;R.revision=k and k.revision;R.entries=entries
    return entries
end
function R.IDs(k)
    local ids={}
    for _,entry in ipairs(R.Catalog(k)) do ids[#ids+1]=entry.id end
    for _,entry in ipairs(Q.UndercityData.cloth) do ids[#ids+1]=entry.id end
    return ids
end
function R.Availability(id,f,s,p)
    if (s.dialogOffers or {})[id] then
        local copy={};for key,value in pairs(s) do copy[key]=value end
        copy.offered={[id]=true};return Q.Availability.Evaluate(id,f,copy,p)
    end
    return Q.Availability.Evaluate(id,f,s,p)
end
local function allowed(status) return status=="active" or status=="ready" or status=="available" or status=="candidate" end
function R.NeededPrerequisites(s,k,p,mode)
    local needed,entries,path,calls={},{},{},0
    for _,entry in ipairs(R.Catalog(k)) do entries[entry.id]=entry end
    local function merge(into,from) for id in pairs(from) do into[id]=true end end
    -- Build each candidate chain transactionally: a blocked required branch
    -- must not leak its other, otherwise useless, low-level prerequisites.
    local function collect(id,activeRequired,depth)
        if not U.ID(id) then return {} end
        local log=s.quests[id]
        if activeRequired and log and not log.failed then return {} end
        if s.completed[id] then return not activeRequired and {} or nil end
        calls=calls+1
        if path[id] or depth>24 or calls>500 or p.excluded[id] or (p.deferred or {})[id] then return end
        local f=k:Get(id);local entry=entries[id]
        if not f or not entry or not compatible(f,s) and not log or log and log.failed then return end
        if not log and (f.repeatable or s.level<recommended(entry,f)) then return end
        local status=R.Availability(id,f,s,p)
        if not allowed(status.status) then
            if status.status~="blocked" and status.status~="unknown" then return end
            for _,reason in ipairs(status.reasons or {}) do
                if not ({prerequisite=true,alternatives=true,parent=true,historyUnknown=true})[reason.code] then return end
            end
        end
        local result={[id]=true}
        if log then return result end -- Already accepted: acquisition is done.
        path[id]=true
        local function finish(value) path[id]=nil;return value end
        for _,pre in ipairs(f.preAll or {}) do
            local branch=collect(math.abs(pre),pre<0,depth+1)
            if not branch then return finish(nil) end
            merge(result,branch)
        end
        local alternatives=f.preAny or {}
        if #alternatives>0 then
            local branch
            -- Prefer a satisfied alternative before considering any new work.
            for _,pre in ipairs(alternatives) do
                if pre<0 and s.quests[-pre] and not s.quests[-pre].failed or pre>0 and s.completed[pre] then branch={};break end
            end
            if not branch then
                for _,pre in ipairs(alternatives) do
                    branch=collect(math.abs(pre),pre<0,depth+1)
                    if branch then break end
                end
            end
            if not branch then return finish(nil) end
            merge(result,branch)
        end
        local parent=collect(f.parent,true,depth+1)
        if not parent then return finish(nil) end
        merge(result,parent)
        if f.startsWith and not (s.completed[f.startsWith] or s.quests[f.startsWith] and not s.quests[f.startsWith].failed) then
            local start=collect(f.startsWith,true,depth+1)
            if not start then return finish(nil) end
            merge(result,start)
        end
        return finish(result)
    end
    for _,entry in ipairs(R.Catalog(k)) do
        local id=entry.id;local f=k:Get(id);local log=s.quests[id]
        if R.InMode(entry.chapter,mode) and compatible(f,s) and not f.repeatable
            and not (s.completed[id] and not log) and not p.excluded[id] and not (log and log.failed)
            and (log or s.level>=recommended(entry,f)) and not R.LowLevel(f,log,s) then
            calls=0
            local branch=collect(id,false,0)
            if branch then merge(needed,branch) end
        end
    end
    return needed
end
function R.ItemStart(task,k,s)
    local f=task and k:Get(task.id);local group=f and f.starters
    if not task or task.action~="accept" or s.quests[task.id] or not group or #(group[1] or {})>0
        or #(group[2] or {})>0 or #(group[3] or {})~=1 or not U.ID(group[3][1]) then return end
    local item=group[3][1];local count=(s.items or {})[item]
    local out={item=item,name=U.Text(k:Read("Item",item,"name") or ("Item #"..item)),stage="unknown"}
    if not U.Number(count) then return out end
    if count>0 then out.stage="bag";return out end
    local points={}
    for _,pair in ipairs({{"Npc","npcDrops"},{"Object","objectDrops"}}) do
        for i,id in ipairs(k:Read("Item",item,pair[2]) or {}) do
            if i>80 then break end
            if U.ID(id) then for _,point in ipairs(k:Spawns(pair[1],id)) do
                if #points<160 then points[#points+1]=point end
            end end
        end
    end
    out.stage="drop";out.point=Q.Navigation.Nearest(points,s.position);return out
end
function R.AdjustItemStart(task,k,s)
    local start=R.ItemStart(task,k,s);if not start then return end
    task.undercityItemStage=start.stage;task.location=start.point
    if start.stage=="bag" then
        task.fromBag=true
        task.instruction=T("В сумке есть ","Your bags contain ")..start.name..T(". Нажми предмет правой кнопкой и прими задание.",". Right-click the item to accept the quest.")
    elseif start.stage=="drop" then
        task.instruction=T("Задание начинается из предмета: ","This quest starts from an item: ")..start.name..". "
            ..(start.point and start.point.entity=="Npc" and T("Убей и обыщи указанного противника; после получения предмета нажми его правой кнопкой.","Kill and loot the indicated creature, then right-click the item.")
                or start.point and T("Собери предмет из указанного объекта, затем нажми его правой кнопкой.","Loot the indicated object, then right-click the item.")
                or T("Подтверждённое место добычи не найдено; проверь источник задания или отложи его.","No confirmed acquisition location was found; check the quest source or defer it."))
    else
        task.instruction=T("Задание начинается из предмета: ","This quest starts from an item: ")..start.name
            ..T(". Содержимое сумки пока не считано. Проверь предмет в сумке; квестгивер здесь не нужен.",". Bag contents are not available yet. Check for the item in your bags; no quest giver is needed.")
    end
end
function R.Saber(task,k,s)
    local data=Q.UndercityData.saber
    local log=task and s.quests[task.id];local f=task and k:Get(task.id)
    if not task or task.id~=data.id or task.action~="objective" or not log or log.ready or log.failed
        or not f or f.sourceItem~=data.item then return end
    local count=(s.items or {})[data.item]
    if not U.Number(count) then return "unknown" end
    if count>0 then return "carrier" end
    return "escort"
end
function R.AdjustSaber(task,k,s)
    local stage=R.Saber(task,k,s)
    if not stage then return end
    task.undercityStage=stage
    if stage=="carrier" then
        task.location=U.Copy(Q.UndercityData.saber.point)
        task.mechanicItem=12565;task.mechanicStage="undercity-kitten"
        task.instruction=T("У осквернённого лунного колодца в руинах Констеллас используй переноску Винны. Дождись превращения котёнка, затем отведи его к Винне. Не меняй слой.",
            "Use Winna's Kitten Carrier at the corrupted moonwell in the Ruins of Constellas. Wait for the transformation, then escort the cat to Winna. Stay on the same layer.")
    elseif stage=="escort" then
        task.location=Q.Navigation.Nearest(k:Givers(k:Get(task.id).finishers),s.position)
        if task.location then task.location=U.Copy(task.location);task.location.entity=nil;task.location.entityID=nil end
        task.instruction=T("Сопроводи осквернённого саблезуба к Винне. У Винны сначала поговори с котом, затем сдай задание. Если кот исчез, проверь журнал и возможность повторить: отсутствие переноски не означает завершение.",
            "Escort the Corrupted Saber to Winna. Speak to the cat there before turning in. If the cat disappeared, check the journal and how to retry: a missing carrier does not mean completion.")
    else
        task.location=nil
        task.instruction=T("Проверь переноску Винны в сумке. С переноской иди к колодцу в руинах Констеллас; после выпуска кота сопроводи его обратно и поговори с ним у Винны.",
            "Check for Winna's carrier in your bags. With it, go to the moonwell in the Ruins of Constellas; after releasing the cat, escort it back and speak to it by Winna.")
    end
end
function R.Progress(s,k,p,mode)
    local out={status="waiting",mode=mode,completed=0,total=0,available=0,missing=0,remainingRep=nil,
        xpFilter=R.FilterEnabled() and mode~=4,filtered=0}
    local rep=(s.reputations or {})[68]
    if U.Number(rep) then out.rep=rep;out.remainingRep=math.max(0,42000-rep) end
    if s.faction~="Horde" then out.status="faction";return out end
    if s.classID~=3 then out.status="class";return out end
    if s.level<29 then out.status="level";return out end
    if out.remainingRep==0 then out.status="done";return out end
    if not k or not k.ready then out.status="provider";return out end
    if s.inInstance and mode~=3 then out.status="instance";return out end
    if mode==4 then
        for index,row in ipairs(Q.UndercityData.cloth) do
            if row.repeatable or not s.completed[row.id] or s.quests[row.id] then
                out.cloth=row;out.index=index;out.step={id=row.id};out.items=(s.items or {})[row.item]
                if s.level<row.min then out.status="clothLevel";return out end
                local f=k:Get(row.id);local status=R.Availability(row.id,f,s,p)
                if not allowed(status.status) or p.excluded[row.id] then out.status="blocked";return out end
                local points=k:Givers(f and f.finishers)
                local point=Q.Navigation.Nearest(points,s.position)
                if not point then out.status="missing";return out end
                out.status="next";out.action="turnin";out.point=point
                out.task={id=row.id,action="turnin",title=k:Name(row.id,s),location=point,journey=true,
                    instruction=T("У интенданта Подгорода сдай ","At Undercity's cloth quartermaster turn in ")..row.count.." × "..T(row.ru,row.en)
                    ..T(". В сумке: ",". In bags: ")..tostring(out.items or "?")..T(". При необходимости сначала прими пожертвование. Покупки и сдачи выполняются вручную.",". Accept the donation first if necessary. Purchases and turn-ins are manual.")}
                return out
            end
        end
        return out
    end
    local best,bestScore
    local needed=out.xpFilter and R.NeededPrerequisites(s,k,p,mode) or {}
    for _,entry in ipairs(R.Catalog(k)) do
        local chapter=entry.chapter
        local include=R.InMode(chapter,mode) or needed[entry.id]
        if include then
            local f=k:Get(entry.id);local log=s.quests[entry.id]
            if compatible(f,s) or log then
                out.total=out.total+1
                if s.completed[entry.id] and not log then out.completed=out.completed+1
                elseif not (f and f.repeatable) and not p.excluded[entry.id] then
                    local level=recommended(entry,f)
                    local status=R.Availability(entry.id,f,s,p)
                    if out.xpFilter and R.LowLevel(f,log,s) and not needed[entry.id] and not (log and log.ready) then
                        out.filtered=out.filtered+1
                    elseif (not log or not log.failed) and (log or s.level>=level) and allowed(status.status) then
                        out.available=out.available+1
                        local action=log and (log.ready and "turnin" or "objective") or "accept"
                        local points,ambiguous=Q.Dungeons:Locations(entry.id,action,k,s,p)
                        local point=not ambiguous and Q.Navigation.Nearest(points or {},s.position) or nil
                        local distance=Q.Navigation.Distance(s.position,point)
                        -- Current work wins; nearby pickups can be batched before leaving a hub.
                        local rank=log and (log.ready and 0 or 2) or distance and distance<=120 and 1 or 3
                        local score=rank*100000+(chapter.early and mode==1 and not log and 1000000 or 0)
                            +(point and s.position and point.mapID==s.position.mapID and 0 or 10000)
                            +math.min(distance or 5000,5000)+entry.index/1000
                        if not bestScore or score<bestScore then
                            best={entry=entry,f=f,log=log,action=action,point=point,ambiguous=ambiguous};bestScore=score
                        end
                    elseif not log and level>s.level and (not out.nextLevel or level<out.nextLevel) then out.nextLevel=level end
                end
            elseif not f then out.missing=out.missing+1 end
        end
    end
    if not best then return out end
    local entry=best.entry
    out.status="next";out.index=entry.index;out.step={id=entry.id};out.action=best.action;out.point=best.point;out.chapter=entry.chapter
    out.task={id=entry.id,action=best.action,title=k:Name(entry.id,s),location=best.point,journey=true,
        confidence=best.point and best.point.confidence,source=best.point and best.point.source}
    if out.xpFilter and R.LowLevel(best.f,best.log,s) then
        out.task.undercityXPNote=best.log and best.log.ready
            and T("Задание уже выполнено: осталось забрать награду.","Already completed: collect the reward.")
            or T("Низкоуровневый предквест: нужен для доступной цепочки по твоему уровню.","Low-level prerequisite: needed for a level-appropriate chain you can start now.")
    end
    Q.Dungeons:AdjustTask(out.task,k,s)
    if best.action=="objective" then
        out.task.instruction=Q.Dungeons:Instruction(entry.id,best.action,s)
        if not out.task.location and not out.task.instruction then
            out.task.instruction=T("Выполни незавершённые цели журнала. Точная точка пока не подтверждена.","Complete the unfinished journal objectives. An exact location is not confirmed yet.")
        end
    end
    R.AdjustItemStart(out.task,k,s);R.AdjustSaber(out.task,k,s)
    return out
end
function R.Current(s,active)
    return R.Progress(s,Q.knowledge,Q.state.char.preferences,R.Mode(active))
end
function R.Status(progress)
    if progress.remainingRep then
        return T("До Превознесения с Подгородом: ","Undercity reputation to Exalted: ")..progress.remainingRep
            ..T(". Без бонуса это ",". Without bonuses, this is ")..math.ceil(progress.remainingRep/50)*20
            ..T(" ткани до вычета будущих квестов и первых пожертвований."," Runecloth before future quests and initial donations.")
    end
    return T("Репутация пока не считана: открой окно репутаций. Маршрут заданий доступен.","Reputation is not available yet: open the reputation panel. Quest routing remains available.")
end
function R.Signature(progress)
    local task=progress.task
    return task and table.concat({progress.mode,progress.xpFilter and "level" or "all",task.id,task.action,task.undercityStage or "",task.undercityItemStage or "",
        task.location and task.location.entityID or ""},":")
end
function R.Target(preview)
    local progress=R.Current(Q.snapshot,not preview and Q.state.char.activeGuide=="undercity")
    if not progress.task then return end
    local task=U.Copy(progress.task)
    task.guideID="undercity";task.guideIndex=progress.index;task.guideAction=progress.action;task.guidePreview=preview==true
    task.guideSignature=R.Signature(progress)
    task.repStatus=R.Status(progress);return task
end
function R.NPC(task,k,s)
    local progress=R.Current(s,not task.guidePreview and Q.state.char.activeGuide=="undercity")
    if not progress.task or progress.task.id~=task.id or progress.action~=task.guideAction or progress.index~=task.guideIndex
        or task.guideSignature~=R.Signature(progress) then return end
    local start=R.ItemStart(progress.task,k,s)
    if start then
        if start.stage~="drop" or not start.point or start.point.entity~="Npc" then return end
        local id=start.point.entityID;local name=k:Read("Npc",id,"name")
        if Q.Automation.TargetMacro(name) then return {id=id,name=name} end
        return
    end
    local stage=R.Saber(progress.task,k,s)
    if stage then
        if stage~="escort" then return end
        local id=Q.UndercityData.saber.npc;local name=k:Read("Npc",id,"name")
        if Q.Automation.TargetMacro(name) then return {id=id,name=name} end
        return
    end
    local current=U.Copy(progress.task)
    return Q.Guide.ActionNPC(current,k,s,Q.state.char.preferences)
end
