local _,Q=...
local U,B=Q.Util,{}
Q.DungeonBrowser=B
local function T(ru,en) return Q.Handbook.Text(ru,en) end

function B.LevelBand(key,level)
    local d=Q.DungeonCatalog[key]
    if level>d.high then return "past",T("Перерос","Outgrown"),"AAAAAA" end
    if level>=d.low then return "now",T("Твой уровень","Your level"),"80DD90" end
    if level+5>=d.low then return "soon",T("Скоро","Soon"),"FFD260" end
    return "later",T("На будущее","Later"),"9CAED2"
end

function B.Entry(key,route,s)
    local d=Q.DungeonCatalog[key]
    local band,caption,color=B.LevelBand(key,s.level or 1)
    return {key=key,title=Q.Dungeons:Name(key) .. "\n|cFF" .. color .. d.low .. "–" .. d.high .. " - " .. caption .. "|r",
        band=band,route=route,task=route.task,intent={kind="dungeon",key=key}}
end

function B.LevelText(row)
    return row.level and T("Квест с уровня ","Quest from level ") .. row.level
        or T("Уровень квеста не уточнён","Quest minimum level unknown")
end

function B.Overview(route)
    local d=Q.DungeonCatalog[route.key]
    if route.guide and route.guide.attunement then
        local g=route.guide
        local lines={T(g.intro.ru,g.intro.en),T(g.preparation.ru,g.preparation.en)}
        local note=g.classNotes and g.classNotes[Q.snapshot.classID]
        if note then lines[#lines+1]=T(note.ru,note.en) end
        return table.concat(lines,"\n\n")
    end
    local text={T("Рекомендуемый уровень группы: ","Recommended group level: ") .. d.low .. "–" .. d.high .. ".",
        T("Это ориентир сложности, а не минимальный уровень входа. Точный порог входа для Forever здесь не подтверждён.",
            "This describes difficulty, not the minimum entry level. The Forever entry gate is not confirmed here.")}
    if route.guide then
        local g=route.guide
        text[#text+1]=T(g.intro.ru,g.intro.en)
        if g.preparation then text[#text+1]=T(g.preparation.ru,g.preparation.en) end
        if g.entry then text[#text+1]=T("Вход: ","Entrance: ") .. T(g.entry.ru,g.entry.en) end
        local note=g.classNotes and g.classNotes[Q.snapshot.classID]
        if note then text[#text+1]=T(note.ru,note.en) end
    else
        local entry=Q.Dungeons:Entry(route.key,Q.knowledge)
        if entry and U.Location(entry.location) then
            local p=entry.location
            text[#text+1]=T("Вход по базе: ","Database entrance: ") .. Q.Map:Name(p.mapID) .. string.format(" %.1f, %.1f",p.x*100,p.y*100)
        end
    end
    text[#text+1]=T("Показаны известные задания твоей фракции и класса. В базе могут оставаться данные Classic: новые и изменённые квесты Forever могут отсутствовать. Счётчик относится только к этому списку.",
        "Known quests for your faction and class. Some records are inherited from Classic; new or changed Forever quests may be missing. The counter covers this list only.")
    return table.concat(text,"\n\n")
end

function B.ChainText(d,k,s,p)
    local lines={T("Вся цепочка (по порядку):","Full chain (in order):")}
    for n,id in ipairs(d.sequence) do
        local log=s.quests[id]
        local status=s.completed[id] and T("Сдано","Turned in") or log and (log.ready and T("Можно сдать","Ready to turn in") or T("В журнале","In your journal")) or T("Не взято","Not accepted")
        local fact=Q.Dungeons:Fact(id,k)
        local pickup=Q.Dungeons:Pickup(id,k,s,p)
        local instruction=Q.Dungeons:Instruction(id,log and (log.ready and "turnin" or "objective") or "accept")
        lines[#lines+1]=n .. ". " .. U.Text(Q.Journeys.Name(id,k,s)) .. " — " .. status
            .. (fact and fact.minLevel and (T(" - с ур. "," - level ") .. fact.minLevel) or "")
            .. "\n" .. (instruction or (T("Где взять: ","Pickup: ") .. U.Text(pickup.where)))
        if fact and #(fact.preAny or {})>1 then
            local alternatives={}
            for _,pre in ipairs(fact.preAny) do alternatives[#alternatives+1]=U.Text(Q.Journeys.Name(math.abs(pre),k,s)) end
            lines[#lines+1]=T("Достаточно одной ветки: ","One branch is enough: ") .. table.concat(alternatives," / ")
        end
        if fact then
            for _,pre in ipairs(fact.preAll or {}) do
                if pre<0 then lines[#lines+1]=T("Держи в журнале: ","Keep in your journal: ") .. U.Text(Q.Journeys.Name(-pre,k,s)) end
            end
        end
    end
    return table.concat(lines,"\n\n")
end

local function shallow(value)
    local copy={};for key,item in pairs(value) do copy[key]=item end;return copy
end
local function includes(sequence,id)
    for _,qid in ipairs(sequence or {}) do if qid==id then return true end end
    return false
end

-- Group the display, never the scheduler. Every provider row remains available
-- to the route, and shared prerequisites can appear in each independent chain.
function B.Journal(route,k,s,p)
    local raw=route.checklist or Q.Journeys.Checklist(route,k,s,p)
    local view=shallow(raw);view.rows={};view.completed=0;view.skipped=0
    if route.guide and route.guide.attunement then view.attunementProgress=Q.Onyxia.Progress(s) end
    local mains,covered={},{}
    for _,row in ipairs(raw.rows) do
        local parent=Q.DungeonSteps[row.id] and Q.DungeonSteps[row.id].journalParent
        local nested=false
        for _,other in ipairs(raw.rows) do
            local otherParent=Q.DungeonSteps[other.id] and Q.DungeonSteps[other.id].journalParent
            if other.id~=row.id and (parent==other.id or not otherParent and row.descriptor.provider and includes(other.descriptor.sequence,row.id)) then nested=true;break end
        end
        if not nested then mains[#mains+1]=row end
    end
    local function add(main)
        local members,extras={},{}
        for _,row in ipairs(raw.rows) do
            local note=Q.DungeonSteps[row.id]
            if note and note.journalParent==main.id then extras[#extras+1]=row;covered[row.id]=true
            elseif row.id==main.id or row.descriptor.provider and includes(main.descriptor.sequence,row.id) then
                members[#members+1]=row;covered[row.id]=true
            end
        end
        local pool,liveMembers={},0
        for _,row in ipairs(members) do
            local current=row.part.current
            local live=current and (s.quests[current.id] or (s.offered or {})[current.id])
            if not main.part.done or live and not row.part.done then
                pool[#pool+1]=row
                if live and not row.part.done then liveMembers=liveMembers+1 end
            end
        end
        for _,row in ipairs(extras) do
            local current=row.part.current
            if main.part.done or current and (s.quests[current.id] or (s.offered or {})[current.id]) then pool[#pool+1]=row end
        end
        local chosen
        local function priority(row)
            local current=row.part.current
            local live=current and (s.quests[current.id] or (s.offered or {})[current.id])
            return (row.ready and 0 or row.canFollow and 10 or 30)+(live and 0 or 5)+(current and current.id==row.id and 0 or 1)
        end
        for _,row in ipairs(pool) do
            if not row.part.done and not row.part.alternativeTo and (not chosen or priority(row)<priority(chosen)
                or priority(row)==priority(chosen) and row.index<chosen.index) then chosen=row end
        end
        chosen=chosen or main
        local group=shallow(chosen);group.part=shallow(chosen.part)
        group.id=main.id;group.title=main.title;group.mainGoal=main.goal;group.level=main.level;group.index=main.index
        group.descriptor=shallow(main.descriptor);group.descriptor.sequence=U.Copy(main.descriptor.sequence)
        group.extraRows=extras;group.members=members;group.coreDone=main.part.done
        group.memberIDs={}
        for _,id in ipairs(group.descriptor.sequence) do group.memberIDs[id]=true end
        local extrasDone=true
        for _,row in ipairs(extras) do
            group.memberIDs[row.id]=true
            if not row.part.done and not row.part.alternativeTo then extrasDone=false end
        end
        group.part.done=main.part.done and extrasDone and liveMembers==0
        if group.part.done then group.ready=false;group.status="completed";group.label=T("Сдано","Turned in") end
        if main.part.done and liveMembers==0 and not extrasDone and not group.ready then
            group.label=T("После тайника: документы","After the cache: documents")
        end
        if group.part.done then view.completed=view.completed+1 end
        if group.part.skipped then view.skipped=view.skipped+1 end
        view.rows[#view.rows+1]=group
    end
    table.sort(mains,function(a,b) return a.index<b.index end)
    for _,main in ipairs(mains) do add(main) end
    -- Defensive fallback: a provider cycle or incomplete grouping must never
    -- make a quest disappear from the journal.
    for _,row in ipairs(raw.rows) do if not covered[row.id] then add(row) end end
    table.sort(view.rows,function(a,b) if a.rank~=b.rank then return a.rank<b.rank end;return a.index<b.index end)
    return view
end

function B.Phase(id)
    local mechanics=Q.DungeonMechanics[id]
    if mechanics and mechanics.objectivePlace then return T(mechanics.objectivePlace.ru,mechanics.objectivePlace.en) end
    local note=Q.DungeonSteps[id]
    local phase=note and note.journalPhase
    if phase=="before" then return T("До входа","Before entry") end
    if phase=="inside" then
        if not (note.inside and note.inside.accept) then return T("Взять до входа, выполнить внутри","Accept before entry; complete inside") end
        return T("Внутри подземелья","Inside the dungeon")
    end
    if phase=="after" then
        if note.inside and note.inside.accept then return T("Взять внутри, выполнить после выхода","Accept inside; complete after leaving") end
        return T("После подземелья","After the dungeon")
    end
    if phase=="pickup" then return T("Взять до входа, выполнить внутри","Accept before entry; complete inside") end
end

function B.Summary(list)
    if list.attunementProgress then return list.attunementProgress.."\n"..T("Награда: Амулет Пламени дракона","Reward: Drakefire Amulet") end
    local preparation=list.missing>0 and (T("До входа осталось: ","Before entry: ")..list.missing.."/"..list.outside..T(" цепочек."," chains remaining."))
        or list.outside>0 and T("Квесты для входа взяты.","Pre-entry quests collected.")
        or T("Подготовка перед входом не нужна.","No pre-entry preparation needed.")
    if (list.supplies or 0)>0 then
        preparation=T("До входа: цепочек ","Before entry: chains ")..list.missing..T(" · предметы для "," · supplies for ")..list.supplies
    end
    if list.completed==#list.rows and #list.rows>0 then preparation=T("Все цепочки в этом списке завершены.","All listed chains are finished.") end
    return T("Сданы цепочки: ","Chains finished: ")..list.completed.."/"..#list.rows
        ..T(" · К сдаче: "," · Ready to turn in: ")..(list.ready or 0)
        ..((list.skipped or 0)>0 and T(" · Пропущено: "," · Skipped: ")..list.skipped or "").."\n"..preparation
end

-- Presentation only: accepting a later quest never marks earlier stages as
-- completed, and preparation counts never stand in for actual turn-ins.
function B.TaskStatus(task,s)
    if not task or not U.ID(task.id) or task.dungeonEntry or task.dungeonChecklist then return "" end
    local log=s.quests[task.id]
    if log and log.failed then return T("Задание провалено — проверь журнал","Quest failed — check your journal") end
    if log and log.ready then return T("Цель выполнена — осталось сдать","Objective complete — turn-in still needed") end
    if not log and s.completed[task.id] then return T("Задание сдано — завершено","Quest turned in — complete") end
    if task.action=="accept" then return T("Ещё не взято — прими задание","Not accepted yet — accept the quest") end
    return T("Задание выполняется — ещё не сдано","Quest in progress — not turned in yet")
end

function B.TaskPlace(task)
    if not task or not U.ID(task.id) or task.dungeonEntry or task.dungeonChecklist then return "" end
    local note=Q.DungeonSteps[task.id]
    local outsideOverride=task.fieldObjective or task.needsSupplies or task.objectivesCollected
    local inside=task.indoor or not outsideOverride and (task.classDungeon or note and note.inside and note.inside[task.action])
    if task.action=="objective" then
        if task.needsSupplies then return T("Подготовить предметы для задания","Prepare supplies for the quest") end
        if task.objectivesCollected then return T("Цели собраны — вернуться к получателю","Objectives collected — return to the recipient") end
        local mechanics=Q.DungeonMechanics[task.id]
        if mechanics and mechanics.objectivePlace then return T(mechanics.objectivePlace.ru,mechanics.objectivePlace.en) end
        if task.fieldObjective then
            if note and note.journalPhase=="after" then return T("Выполнить снаружи, после подземелья","Complete outside, after the dungeon") end
            if note and note.journalPhase=="before" then return T("Выполнить снаружи, до входа","Complete outside, before entry") end
            return T("Выполнить вне подземелья","Complete outside the dungeon")
        end
        if inside then return T("Выполнить внутри подземелья","Complete inside the dungeon") end
        if note and note.journalPhase=="before" then return T("Выполнить снаружи, до входа","Complete outside, before entry") end
    elseif task.action=="turnin" then
        if inside then return T("Сдать внутри подземелья","Turn in inside the dungeon") end
        if U.Location(task.location) then return T("Сдать снаружи, у получателя задания","Turn in outside, to the quest recipient") end
    elseif task.action=="accept" then
        if task.fromBag then return T("Начать предметом из сумки","Start with the item in your bags") end
        if inside then return T("Взять внутри подземелья","Accept inside the dungeon") end
        if U.Location(task.location) then
            if note and note.journalPhase=="after" then return T("Взять снаружи, после подземелья","Accept outside, after the dungeon") end
            if note and note.journalPhase=="before" then return T("Взять снаружи, до входа","Accept outside, before entry") end
            return T("Взять вне подземелья","Accept outside the dungeon")
        end
    end
    return ""
end

function B.TrackerStage(task,route,s)
    local status=B.TaskStatus(task,s)
    if status=="" then return "" end
    local function counter(part)
        if part and part.current and part.current.id==task.id then
            local sequence=part.descriptor and part.descriptor.sequence or {}
            for i,id in ipairs(sequence) do
                if id==task.id and #sequence>1 then return T("Цепочка: этап ","Chain: step ")..i.."/"..#sequence end
            end
        end
    end
    local selected=route.currentRoute and route.currentRoute.current and route.currentRoute.current.id==task.id
    local stage=selected and counter(route.currentRoute) or nil
    if not selected then
        for _,part in ipairs(route.catalog or {}) do
            local value=counter(part)
            -- Shared prerequisites can belong to chains of different lengths.
            -- Without a selected route, omit an ambiguous denominator.
            if value and stage and stage~=value then stage=nil;break end
            stage=stage or value
        end
    end
    local place=B.TaskPlace(task)
    return (stage and stage.."\n" or "")..status..(place~="" and "\n"..place or "")
end

function B.PreparationNext(list,limit)
    local lines,total={},0
    for _,row in ipairs(list.rows) do
        local d,part=row.descriptor,row.part
        local supplies=part.task and part.task.needsSupplies
        if not part.skipped and not part.done and (supplies or not d.drop and not d.continuation and not part.collected) then
            total=total+1
            if #lines<(limit or 2) then
                local current=part.current
                local title=U.Text(current and current.title or row.title)
                local action=current and current.action
                local instruction
                if supplies then instruction=T("Подготовить предметы: ","Prepare supplies: ")..U.Text(row.title)
                elseif row.status=="locked" or #(row.restoreIDs or {})>0 or not part.task then
                    instruction=U.Text(row.title)..(current and current.title~=row.title and (": "..title) or "")
                        .." — "..U.Text(#(row.restoreIDs or {})>0 and T("отложено или исключено","deferred or excluded") or row.label)
                else
                    instruction=(action=="turnin" and T("Сдать: ","Turn in: ") or action=="objective" and T("Выполнить: ","Complete: ") or T("Взять: ","Accept: "))..title
                end
                lines[#lines+1]="• "..instruction
            end
        end
    end
    if total>#lines then lines[#lines+1]=T("Ещё в «Квестах данжа»: ","More under Dungeon quests: ")..(total-#lines) end
    return table.concat(lines,"\n")
end

function B.TrackerSummary(route,k,s,p,task)
    if route.guide and route.guide.attunement then return Q.Onyxia.Progress(s) end
    local list=B.Journal(route,k,s,p)
    local progress=T("Полностью сданы цепочки: ","Chains fully turned in: ")..list.completed.."/"..#list.rows
        ..((list.ready or 0)>0 and T(" · К сдаче этапов: "," · Steps ready: ")..list.ready or "")
    if task and (task.dungeonEntry or task.dungeonChecklist) then return progress end
    -- Missing preparation belongs to the ungrouped checklist: grouping must
    -- not hide a live prerequisite or an independently missing pickup.
    local missing=B.PreparationNext(route.checklist or Q.Journeys.Checklist(route,k,s,p),2)
    return Q.Journeys.ChecklistSummary(list)..(missing~="" and "\n"..missing or "")
        .."\n"..progress
end

-- A read-only view of the existing route. Browsing never changes its goals or
-- infers a completed quest from accepting a later one.
function B.Timeline(row,k,s,p)
    local out={steps={},completed=0,current=nil}
    local sequence=U.Copy(row.descriptor.sequence or {row.id})
    local extraIDs={}
    for _,extra in ipairs(row.extraRows or {}) do sequence[#sequence+1]=extra.id;extraIDs[extra.id]=true end
    local facts=Q.Journeys.Sequence(row.mainGoal or row.goal,k,s,p,nil,true)
    local requirements={};for _,v in ipairs(facts) do requirements[v.id]=v end
    local seen={}
    for _,id in ipairs(sequence) do if U.ID(id) and not seen[id] then
        seen[id]=true
        local log=s.quests[id]
        local current=not row.part.alternativeTo and row.part.current and row.part.current.id==id
        local fact=Q.Dungeons:Fact(id,k)
        local state,caption,color="later",T("Впереди","Later"),"ADB6BC"
        local alternative=Q.Dungeons:ChosenAlternative(id,s)
        if s.completed[id] and not log then
            state,caption,color="done",T("Сдано","Turned in"),"8F9A9F"
            if not extraIDs[id] then out.completed=out.completed+1 end
        elseif log then
            state=log.failed and "failed" or log.ready and "ready" or "active"
            caption=log.failed and T("Провалено","Failed") or log.ready and T("Готово к сдаче","Ready to turn in") or T("Выполняется","In progress")
            color=log.failed and "F29B85" or log.ready and "67E8A5" or "7BCBEE"
        elseif alternative then state,caption,color="alternative",T("Выбран другой получатель","Another recipient selected"),"8F9A9F";current=false
        elseif current then state,caption,color="current",T("Сейчас","Now"),"EAC36C"
        elseif fact and fact.minLevel and fact.minLevel>(s.level or 0) then state,caption="locked",T("С уровня ","Level ")..fact.minLevel end
        local notes={}
        local requirement=requirements[id]
        if requirement and requirement.acceptOnly then notes[#notes+1]=T("Нужно иметь в журнале","Must be in your journal") end
        if fact and #(fact.preAny or {})>1 then
            local names={};for i,pre in ipairs(fact.preAny) do if i<=4 then names[#names+1]=U.Text(Q.Journeys.Name(math.abs(pre),k,s)) end end
            notes[#notes+1]=T("Достаточно одной ветки: ","One branch is enough: ")..table.concat(names," / ")
        end
        local step={id=id,title=U.Text(Q.Journeys.Name(id,k,s)),state=state,caption=caption,color=color,
            current=current==true,level=fact and fact.minLevel,note=table.concat(notes,"\n"),phase=B.Phase(id),extra=extraIDs[id]}
        if step.extra then
            local pickup=Q.Dungeons:Pickup(id,k,s,p)
            step.note=T("Один из вариантов. Сдать: ","Choose one option. Turn in: ")..U.Text(pickup.where)
            local f=Q.Dungeons:Fact(id,k)
            local names={}
            for _,npc in ipairs(f and f.finishers and f.finishers[1] or {}) do names[#names+1]=k:Read("Npc",npc,"name") or ("#"..npc) end
            if #names>0 then step.note=T("Один из вариантов. Получатель: ","Choose one option. Recipient: ")..table.concat(names,", ") end
        end
        out.steps[#out.steps+1]=step
        if current then out.current=#out.steps end
    end end
    out.count=#out.steps-#(row.extraRows or {})
    for i,step in ipairs(out.steps) do
        if out.current and i<out.current and step.state=="later" then step.caption=T("Предыдущий этап","Earlier step") end
    end
    return out
end

function B.Status(row)
    if row.part.skipped then return T("Пропущено","Skipped"),"8F9A9F",.10,.12,.13 end
    if row.ready then return "✓ "..row.label,"67E8A5",.08,.22,.16 end
    if row.part.done then return "✓ "..T("Сдано","Turned in"),"8F9A9F",.10,.12,.13 end
    if row.status=="alternative" then return row.label,"8F9A9F",.10,.12,.13 end
    if row.status=="active" then return T("Выполняется","In progress"),"7BCBEE",.07,.16,.22 end
    return row.label,"EAC36C",.18,.15,.08
end

-- Exact displayed stages plus explicit continuations only; no name matching,
-- reverse prerequisite expansion or mutation of the provider's quest graph.
function B.SkipIDs(row,k,list)
    local ids,seen={},{}
    local shared={}
    for _,other in ipairs(list and list.rows or {}) do
        -- Shared prerequisites remain available for independent chains, even
        -- if those are skipped too: restoring either chain must work in any order.
        if other.id~=row.id then
            for id in pairs(other.memberIDs or {}) do shared[id]=true end
        end
    end
    local function add(id)
        if not U.ID(id) or seen[id] or shared[id] and id~=row.id then return end
        seen[id]=true;ids[#ids+1]=id
    end
    add(row.id)
    for id in pairs(row.memberIDs or {}) do add(id) end
    for _,id in ipairs(row.descriptor.sequence or {}) do add(id) end
    for _,extra in ipairs(row.extraRows or {}) do add(extra.id) end
    local i=1
    while i<=#ids and #ids<=200 do
        local fact=Q.Dungeons:Fact(ids[i],k)
        if fact then add(fact.nextQuest) end
        i=i+1
    end
    if #ids>200 then return end
    table.sort(ids)
    return ids
end

local searchUpper={"А","Б","В","Г","Д","Е","Ё","Ж","З","И","Й","К","Л","М","Н","О","П","Р","С","Т","У","Ф","Х","Ц","Ч","Ш","Щ","Ъ","Ы","Ь","Э","Ю","Я"}
local searchLower={"а","б","в","г","д","е","ё","ж","з","и","й","к","л","м","н","о","п","р","с","т","у","ф","х","ц","ч","ш","щ","ъ","ы","ь","э","ю","я"}
local searchSeparators={"‘","’","ʼ","‐","‑","‒","–","—","−"," "," "}
local function searchFold(value)
    value=type(value)=="string" and value:lower() or ""
    for i,letter in ipairs(searchUpper) do value=value:gsub(letter,searchLower[i]) end
    -- Lua 5.1 patterns operate on bytes: match complete UTF-8 separators,
    -- never put their bytes in a character class. Only search text is folded.
    for _,separator in ipairs(searchSeparators) do value=value:gsub(separator,"") end
    return (value:gsub("ё","е"):gsub("['`]",""):gsub("%-",""):gsub("%s+",""))
end
function B.Search(text,query)
    query=type(query)=="string" and query or ""
    if query:gsub(" ",""):gsub(" ",""):match("^%s*$") then return true end
    local needle=searchFold(query)
    -- A punctuation-only query must not turn into an empty match-all search.
    return needle~="" and searchFold(text):find(needle,1,true)~=nil
end

-- Native fallback artwork. DungeonAtlas may also reference the separately
-- installed journal's advertised artwork at runtime; none is redistributed.
B.Art={rfc="Interface\\Glues\\LoadingScreens\\LoadScreenRagefireChasm",
    wc="Interface\\Glues\\LoadingScreens\\LoadScreenWailingCaverns",
    sfk="Interface\\Glues\\LoadingScreens\\LoadScreenShadowFangKeep",
    deadmines="Interface\\Glues\\LoadingScreens\\LoadScreenDeadmines",
    bfd="Interface\\Glues\\LoadingScreens\\LoadScreenBlackFathomDeeps",
    gnomeregan="Interface\\Glues\\LoadingScreens\\LoadScreenGnomeregan",rfk=131865,stockades=131870,
    excavation=7963777,dalaran=7963775}
