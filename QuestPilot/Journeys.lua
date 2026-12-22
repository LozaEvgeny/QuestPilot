local _,Q=...
local U,J=Q.Util,{}
Q.Journeys=J
local function p() return Q.state.char.preferences end
local function T(ru,en) return Q.Handbook.Text(ru,en) end

function J.Valid(intent)
    if type(intent)~="table" then return false end
    if intent.kind=="hyjal" then return Q.Hyjal and Q.Hyjal.Contains(intent.id,Q.knowledge) end
    if intent.kind=="reward" then return U.ID(intent.id) and Q.Locale.Catalog("BiSRewardData")[intent.id]~=nil end
    if intent.kind=="turnins" then return true end
    if intent.kind=="class" or intent.kind=="quest" then return U.ID(intent.id) end
    if intent.kind~="dungeon" or type(intent.key)~="string" or not Q.DungeonCatalog[intent.key] then return false end
    if intent.focusGoal~=nil and not U.ID(intent.focusGoal) then return false end
    if intent.lockedGoal~=nil and not U.ID(intent.lockedGoal) then return false end
    if intent.goals~=nil then
        if type(intent.goals)~="table" or #intent.goals<1 or #intent.goals>100 then return false end
        local seen={}
        for key,id in pairs(intent.goals) do
            if type(key)~="number" or key%1~=0 or key<1 or key>#intent.goals or not U.ID(id) or seen[id] then return false end
            seen[id]=true
        end
    end
    return true
end

function J.Fact(id,k,s,classRoute)
    local fact=Q.Dungeons:Fact(id,k)
    -- These two capital introductions were both completed by the same Forever
    -- character. Only that evidence overrides their inherited mutual exclusion;
    -- no other quest, race, item or level requirement is changed.
    local starts=Q.ClassBranchStarts
    if classRoute and fact and s.classID==9 and s.faction=="Horde" and starts and starts[id]
        and s.completed[1472] and s.completed[1507] then
        fact=U.Copy(fact); local exclusive={}
        for _,other in ipairs(fact.exclusive or {}) do
            if other~=1472 and other~=1507 then exclusive[#exclusive+1]=other end
        end
        fact.exclusive=exclusive
    end
    local note=classRoute and k:InstructionNote(id)
    if fact and note and note.ritual and note.ritual.providedItem then
        -- The trial supplies this item on acceptance; it is not a prerequisite
        -- for getting the quest. Keep every unrelated item requirement intact.
        fact=U.Copy(fact); local required={}
        for _,item in ipairs(fact.requiredItems or {}) do
            if item~=note.ritual.providedItem then required[#required+1]=item end
        end
        fact.requiredItems=required; fact.sourceItem=note.ritual.providedItem
    end
    return fact
end

function J.Name(id,k,s)
    if s.quests[id] and s.quests[id].title then return s.quests[id].title end
    local step=Q.DungeonSteps[id]
    if step and step.ruName then return T(step.ruName,step.enName) end
    local f=k:Get(id) or Q.Dungeons:Fact(id,k)
    if f and f.name then return f.name end
    for _,guide in pairs(Q.DungeonGuides) do
        for _,d in ipairs(guide.quests) do
            for _,qid in ipairs(d.sequence) do if qid==id then return T(d.ru,d.en) end end
        end
    end
    return k:Name(id,s)
end

-- Topological quest sequence. AND requirements stay AND; one known OR branch is chosen.
-- Negative prerequisites mean acceptance, never a made-up completed quest.
function J.Sequence(id,k,s,pref,classRoute,displayAll)
    local rows,seen,visiting={}, {}, {}
    local issue
    local function visit(qid,depth,acceptOnly)
        if depth>24 or #rows>=100 then issue="limit"; return end
        if visiting[qid] then issue="cycle"; return end
        if seen[qid] then
            if not acceptOnly then seen[qid].acceptOnly=false end
            return
        end
        visiting[qid]=true
        local f=J.Fact(qid,k,s,classRoute)
        if not f and not s.quests[qid] and not s.completed[qid] then issue="missing" end
        -- A quest already in the journal proves its own prerequisites were met.
        -- Keep known history for display, but don't block it on missing ancestor data.
        if f and (displayAll or not s.quests[qid] and not s.completed[qid]) then
            for _,pre in ipairs(f.preAll or {}) do visit(math.abs(pre),depth+1,pre<0) end
            local choice,viable=nil,{}
            for _,pre in ipairs(f.preAny or {}) do
                if pre>0 and s.completed[pre] or pre<0 and s.quests[-pre] then choice=pre; break end
                if not (pre<0 and s.completed[-pre] and not s.quests[-pre]) then viable[#viable+1]=pre end
            end
            if not choice then
                local need=k:Needed({preAny=viable},s,pref); choice=need[1]
                if #(f.preAny or {})>0 and not choice then issue=issue or "alternatives" end
            end
            if choice then visit(math.abs(choice),depth+1,choice<0) end
            if U.ID(f.parent) then visit(f.parent,depth+1,true) end
            if U.ID(f.startsWith) then visit(f.startsWith,depth+1,true) end
            -- Trainer introductions are optional breadcrumbs, so they are not
            -- prerequisites in the database. Once accepted, finish the live
            -- introduction before picking up its continuation (often same name).
            -- Never require an unaccepted intro or backtrack from a live/done step.
            if classRoute and not s.quests[qid] and not s.completed[qid] then
                for _,liveID in ipairs(U.Keys(s.quests)) do
                    local intro=k:Get(liveID)
                    if intro and intro.breadcrumb==qid and k.IsClassQuest(intro,s.classID) then
                        visit(liveID,depth+1,false)
                    end
                end
            end
        end
        visiting[qid]=nil
        local row={id=qid,fact=f,acceptOnly=acceptOnly==true}
        seen[qid]=row; rows[#rows+1]=row
    end
    visit(id,0,false)
    return rows,issue
end

function J.Quest(id,k,s,pref,classRoute,prepareEarly)
    local rows,issue=J.Sequence(id,k,s,pref,classRoute)
    if id==6602 and Q.Onyxia then Q.Onyxia.OrderRows(rows,s,k) end
    local explicitlyPaused=false
    local skipped=Q.State.IsSkipped(pref,id)
    local firstPending
    for _,row in ipairs(rows) do
        local log=s.quests[row.id]
        if not (not log and s.completed[row.id]==true or row.acceptOnly and log~=nil) then firstPending=row.id;break end
    end
    -- Prerequisites can be fulfilled by the sequence. Concrete downstream gates
    -- remain binding; unknown future conditions are checked when reached.
    for _,row in ipairs(rows) do
        local log=s.quests[row.id]
        local done=not log and s.completed[row.id]==true or row.acceptOnly and log~=nil
        local status=Q.Availability.Evaluate(row.id,row.fact,s,pref)
        if not done and (status.status=="deferred" or pref.excluded[row.id]) then
            issue=issue or "deferred"; explicitlyPaused=true
            if Q.State.IsSkipped(pref,row.id) then skipped=true end
        end
        if not s.quests[row.id] and not s.completed[row.id] then
            if not Q.Dungeons:RecommendedForFaction(row.id,k,s) then issue=issue or "faction" end
            if not classRoute then
                for _,reason in ipairs(status.reasons) do
                    -- A later level gate must not prevent preparing an earlier step.
                    -- The current step is still evaluated below before any navigation.
                    -- An unspecified condition on a FUTURE step is checked when
                    -- that step is reached. It must not hide an available, known
                    -- prerequisite. Concrete item/skill/faction gates still apply.
                    local futureUnknown=prepareEarly and row.id~=firstPending and reason.code=="conditionUnknown" and reason.detail==nil
                    if reason.code~="prerequisite" and reason.code~="alternatives" and reason.code~="parent" and not (prepareEarly and reason.code=="level") and not futureUnknown then issue=issue or "gate" end
                end
            end
            local pickup=Q.DungeonPickups[row.id]
            if pickup and (pickup.pickupConflict or pickup.inside and not Q.DungeonSteps[row.id]) then issue=issue or "pickup" end
        end
    end
    local out={id=id,title=J.Name(id,k,s),rows=rows,issue=issue,done=true,skipped=skipped}
    for _,row in ipairs(rows) do
        local log=s.quests[row.id]
        row.title=J.Name(row.id,k,s)
        row.done=not log and s.completed[row.id]==true or row.acceptOnly and log~=nil
        row.level=row.fact and row.fact.minLevel
        if not row.done then
            out.done=false
            if not out.current then
                out.current=row
                row.status=Q.Availability.Evaluate(row.id,row.fact,s,pref)
                local status=row.status.status
                local action=log and (log.ready and "turnin" or "objective") or "accept"
                local point,ambiguous
                if action=="accept" then
                    local pickup=Q.Dungeons:Pickup(row.id,k,s,pref)
                    point=pickup.location
                    if pickup.pickupConflict or pickup.inside and not Q.DungeonSteps[row.id] then out.issue="pickup" end
                else
                    local points; points,ambiguous=Q.Dungeons:Locations(row.id,action,k,s,pref)
                    point=Q.Navigation.Nearest(points,s.position)
                end
                local allowed=status=="active" or status=="ready" or status=="candidate" or status=="available"
                row.action=action
                local indoor=Q.Dungeons:IsIndoor(row.id,action,s)
                local instruction=Q.Dungeons:Instruction(row.id,action,s)
                -- A live dungeon prerequisite proves its own pickup conditions.
                -- A gate on a later, unaccepted quest must not hide navigation to
                -- this step's objective/turn-in. Explicit deferrals/exclusions and
                -- structural chain errors still stop the route; future acquisition
                -- is evaluated again after the live step is turned in.
                local livePrerequisite=prepareEarly and log and not explicitlyPaused and (status=="active" or status=="ready")
                local canContinue=not issue and not out.issue
                    or livePrerequisite and (issue=="gate" or issue=="pickup") and out.issue==issue
                if allowed and not pref.excluded[row.id] and canContinue and not ambiguous and (U.Location(point) or indoor or instruction) then
                    out.task={id=row.id,action=action,title=row.title,location=point,confidence=point and point.confidence,
                        source=point and point.source or row.fact and row.fact.source,journey=true,instruction=instruction,
                        indoor=indoor or nil,destination=indoor and Q.L.dungeonInInstance or nil}
                    local step=Q.DungeonSteps[row.id]
                    local item=step and step.startItem
                    if action=="accept" and item and U.Number((s.items or {})[item]) and s.items[item]>0 then
                        out.task.fromBag=true; out.task.location=nil; out.task.indoor=nil; out.task.destination=nil
                        out.task.instruction=T("Предмет уже в сумке. Нажми на него правой кнопкой и прими задание.",
                            "The quest item is in your bags. Right-click it and accept the quest.")
                    end
                    Q.Dungeons:AdjustTask(out.task,k,s)
                end
            end
        end
    end
    return out
end

function J.ClassCardMatches(card,s)
    if card.classID~=s.classID then return false end
    -- Accepted work is stronger evidence than inherited race/faction metadata.
    for _,id in ipairs(card.ids) do if s.quests[id] then return true end end
    return (not card.faction or card.faction==s.faction)
        and (not card.raceMask or U.RaceMatches(card.raceMask,s.raceID)==true)
end

function J.ClassIDs(k,s,yieldFn)
    local ids={}
    for i,id in ipairs(k.classIDs or {}) do
        local f=k:Get(id)
        if k.IsClassQuest(f,s.classID) and
            (s.quests[id] or not f.minLevel or f.minLevel<=(s.level or 1)+4) then ids[#ids+1]=id end
        if yieldFn and i%8==0 then yieldFn() end
    end
    for _,card in ipairs(Q.ClassMilestones) do
        if J.ClassCardMatches(card,s) then
            for _,id in ipairs(card.ids) do ids[#ids+1]=id end
        end
    end
    return ids
end

function J.ClassCard(id)
    for _,card in ipairs(Q.ClassMilestones) do
        for _,goal in ipairs(card.goals) do if goal==id then return card end end
    end
end

function J.ClassLevelText(card,short)
    if not card or not card.recommendedMin then return "" end
    local range=tostring(card.recommendedMin)
    if card.recommendedMax~=card.recommendedMin then range=range.."–"..card.recommendedMax end
    if short then return T("Рек. ","Rec. ")..range end
    return T("Начало: ","Start: ")..card.minLevel..T(" ур.  ·  Завершение: ","  ·  Complete: ")..range
        ..(card.raid and T("  ·  Рейд","  ·  Raid") or card.party and T("  ·  С группой","  ·  With a party") or T("  ·  Можно одному","  ·  Solo"))
end

-- Editorial order only chooses which real quest to evaluate. It never grants
-- eligibility, invents completion or replaces the provider's prerequisites.
function J.ClassProgressQuest(card,s)
    if not card or not card.progression then return end
    for _,id in ipairs(card.ids) do if s.quests[id] then return id end end
    local last=0
    for i,id in ipairs(card.progression) do if s.completed[id] then last=i end end
    return card.progression[math.min(last+1,#card.progression)]
end

-- Read-only preview, including past/future stages that a route may omit once
-- the next quest is accepted. Alternative introductions count as ONE stage.
function J.ClassOverview(id,s)
    if not U.ID(id) or not s then return end
    for _,card in ipairs(Q.ClassMilestones) do
        if card.overviewStages and card.classID==s.classID and (not card.faction or card.faction==s.faction) then
            local member=false
            for _,qid in ipairs(card.ids) do if qid==id then member=true;break end end
            if member then
                local out={card=card,goal=card.goals[1],rows={},count=#card.overviewStages,completed=0}
                for i,stage in ipairs(card.overviewStages) do
                    local row={stage=stage,id=stage.ids[1],index=i}
                    for _,qid in ipairs(stage.ids) do
                        local log=(s.quests or {})[qid]
                        if log then row.id=qid;row.log=log;break end
                        if (s.completed or {})[qid]==true then row.id=qid;row.done=true end
                    end
                    if row.log then row.done=false;out.current=out.current or i end
                    if row.done then out.completed=out.completed+1 end
                    out.rows[#out.rows+1]=row
                end
                -- A recorded final turn-in ends the chain, even if older history
                -- is unavailable. Do not manufacture the missing turn-in marks.
                out.done=out.rows[out.count].done==true
                if out.done then out.current=nil
                elseif not out.current then
                    for i,row in ipairs(out.rows) do if not row.done then out.current=i;break end end
                end
                return out
            end
        end
    end
end

function J.ClassOverviewLabel(model)
    if model.done then return T("Цепочка завершена · награды","Chain complete · rewards") end
    return T("Цепочка: этап ","Chain: step ")..model.current.."/"..model.count..T(" · маршрут и награды"," · route and rewards")
end

-- A class quest can require loot from more than one instance. Navigate to an
-- entrance only while outside that instance; inside, use reviewed landmarks.
function J.ClassDungeonTask(task,k,s,pref)
    local log=task and s.quests[task.id]
    local note=task and k:InstructionNote(task.id)
    if not log or log.ready or task.action~="objective" or not (note and note.dungeons) then return end
    if U.Location(log.location) or (pref.targets or {})[task.id] then return end
    local targets=k:Get(task.id).targets or {}
    local rows=targets[3] or {}
    if #rows~=#note.dungeons then return end
    for group,other in pairs(targets) do if group~=3 and next(other) then return end end
    local pending,lines,uncertain={}, {},false
    local liveItems,matched={},{}
    for _,objective in ipairs(log.objectives or {}) do
        if objective.type=="item" then liveItems[#liveItems+1]=objective
        else uncertain=true end
    end
    if #liveItems~=#rows then uncertain=true end
    for _,stage in ipairs(note.dungeons) do
        local row
        for _,candidate in ipairs(rows) do if candidate[1]==stage.itemID then row=candidate end end
        local help=note.targets[3][stage.itemID]
        local sourceMatches=false
        for _,npcID in ipairs(k:Read("Item",stage.itemID,"npcDrops") or {}) do
            if npcID==help.npcID then sourceMatches=true end
        end
        if not row or not sourceMatches then return end
        -- A partial client snapshot cannot prove both loot requirements done.
        -- Bind every expected item once, even when all visible rows are finished.
        local live,matches=nil,0
        for _,objective in ipairs(liveItems) do
            if k:TargetMatches(task.id,3,stage.itemID,objective.text) then live=objective; matches=matches+1 end
        end
        local done
        if matches==1 and not matched[live] and type(live.finished)=="boolean" then
            done=live.finished; matched[live]=true
        else uncertain=true end
        if done~=true then
            pending[#pending+1]={stage=stage,help=help,entry=Q.Dungeons:Entry(stage.key,k)}
            lines[#lines+1]=T(help.text.ruRU,help.text.enUS)
        end
    end
    task.location=nil; task.source=note.source
    if #pending==0 and not uncertain then
        task.location=Q.Navigation.Nearest(k:Givers(k:Get(task.id).finishers),s.position)
        task.instruction=T("Все фрагменты собраны. Вернись к Доану Кархану в Степи и сдай «Шар Соран'рука».",
            "All fragments are collected. Return to Doan Karhan in the Barrens and turn in The Orb of Soran'ruk.")
        return
    end
    if uncertain then
        task.instruction=table.concat(lines,"\n") .. "\n" .. T("Не удалось сопоставить прогресс целей. Проверь оставшиеся фрагменты в журнале.",
            "Objective progress could not be matched. Check the remaining fragments in your journal.")
        return
    end
    local chosen,cost
    for _,part in ipairs(pending) do
        local dungeon=Q.DungeonCatalog[part.stage.key]
        if s.inInstance and s.instanceID==dungeon.instanceID then chosen=part; break end
        local distance=Q.Navigation.Cost(s.position,part.entry and part.entry.location)
        if not cost or distance<cost then chosen=part; cost=distance end
    end
    if not chosen then return end
    local dungeon=Q.DungeonCatalog[chosen.stage.key]
    local inside=s.inInstance and s.instanceID==dungeon.instanceID
    task.classDungeon=chosen.stage.key; task.indoor=inside or nil
    task.destination=(inside and T("Внутри: ","Inside: ") or T("Вход: ","Entrance: ")) .. T(dungeon.name.ruRU,dungeon.name.enUS)
    task.location=not inside and chosen.entry and chosen.entry.location or nil
    task.confidence=task.location and task.location.confidence
    task.instruction=(inside and "" or T("Собери группу и доберись до входа. ","Form a group and travel to the entrance. "))
        .. T(chosen.help.text.ruRU,chosen.help.text.enUS)
    if #pending>1 then
        for _,part in ipairs(pending) do
            if part~=chosen then task.instruction=task.instruction .. "\n" .. T("Также нужно: ","Also needed: ") .. T(part.help.text.ruRU,part.help.text.enUS) end
        end
        task.instruction=task.instruction .. "\n" .. T("Можно пройти подземелья в любом порядке.","You can visit the dungeons in either order.")
    end
end

function J.ClassSupply(id,k,s)
    local f=k:Get(id)
    if not f or not f.repeatable or not k.IsClassQuest(f,s.classID) then return end
    for _,card in ipairs(Q.ClassMilestones) do
        local supply=card.supplies and card.supplies[id]
        if supply and card.classID==s.classID and (not card.faction or card.faction==s.faction)
            and f.untilCompleted==supply.untilCompleted then return supply end
    end
end

-- Reviewed class mechanics share the journey's text/point adapter. Completion
-- remains owned by the client; a full objective only changes the destination.
function J.ClassStepTask(task,k,s,pref)
    local step=task and Q.DungeonSteps[task.id]
    if not (step and step.classGuide) then return end
    task.classGuide=true; task.source=step.source
    task.instruction=task.instruction or Q.Dungeons:Instruction(task.id,task.action,s)
    local log=s.quests[task.id]
    local manualFarm
    local function itemState(id)
        local match
        for _,o in ipairs(log and log.objectives or {}) do
            if o.type=="item" and k:TargetMatches(task.id,3,id,o.text) then
                if match then return nil end
                match=o
            end
        end
        if match then return match.finished end
    end
    local function returnToGiver()
        task.objectivesCollected=true
        task.fieldObjective=true; task.indoor=nil; task.destination=nil
        task.location=Q.Navigation.Nearest(step.points.turnin or {},s.position)
        task.instruction=T("Предметы собраны; вернись к получателю и дождись подтверждения сдачи в игре. ",
            "Items collected; return to the recipient and wait for the game's turn-in confirmation. ")
            .. Q.Dungeons:Instruction(task.id,"turnin",s)
    end
    if task.action=="objective" and log and not log.ready then
        if step.objectiveDungeon then
            local part=step.objectiveDungeon
            if itemState(part.itemID)==true then returnToGiver()
            else
                local d=Q.DungeonCatalog[part.key]
                local inside=s.inInstance and s.instanceID==d.instanceID
                local entry=Q.Dungeons:Entry(part.key,k)
                task.classDungeon=part.key; task.indoor=inside or nil
                task.location=not inside and entry and entry.location or nil
                task.destination=(inside and T("Внутри: ","Inside: ") or T("Вход: ","Entrance: ")) .. T(d.name.ruRU,d.name.enUS)
            end
        elseif step.farmItems then
            local pending,unknown={},false
            local selected=(pref.targets or {})[task.id]
            -- Require a complete, uniquely matched snapshot. A partial journal
            -- must not hide an unseen remaining requirement.
            if #(log.objectives or {})~=#step.farmItems then unknown=true end
            for _,farm in ipairs(step.farmItems) do
                local state=itemState(farm.id)
                if type(state)~="boolean" then unknown=true
                elseif not state then pending[#pending+1]=farm end
                if state~=true and selected and selected.entity=="Item" and selected.id==farm.id then manualFarm=farm end
            end
            task.location=nil
            if manualFarm then
                task.location=U.Copy(manualFarm.point)
                task.instruction=T(manualFarm.text.ru,manualFarm.text.en)
                if unknown then task.instruction=task.instruction .. "\n" .. T("Место выбрано вручную; проверь оставшееся количество в журнале.",
                    "Manually selected location; check the remaining count in your journal.") end
            elseif unknown then
                task.instruction=task.instruction .. "\n" .. T("Не удалось сопоставить все четыре счётчика. Открой журнал: без полного прогресса стрелка к фарму приостановлена; все места описаны ниже.",
                    "All four counters could not be matched. Open your quest log: farming navigation is paused until progress is known; the full guide lists every location.")
            elseif #pending==0 then returnToGiver()
            else
                local chosen,cost
                for _,farm in ipairs(pending) do
                    local distance=Q.Navigation.Cost(s.position,farm.point)
                    if not chosen or distance<cost then chosen,cost=farm,distance end
                end
                task.location=U.Copy(chosen.point)
                task.instruction=T(chosen.text.ru,chosen.text.en) .. "\n" .. T("Собери 5; после обновления журнала маршрут переключится на оставшийся тип. Все четыре места — в руководстве этой карточки.",
                    "Collect 5; journal updates switch the route to an unfinished type. All four locations are in this card's guide.")
            end
        elseif step.lootReturnItem and itemState(step.lootReturnItem)==true then returnToGiver()
        end
    end
    -- Client waypoints beat published landmarks. An explicit farm choice still
    -- wins, and being inside RFK must never create an exterior arrow.
    if log and U.Location(log.location) and not manualFarm and not task.indoor
        and (task.action=="objective" and not log.ready or task.action=="turnin" and log.ready) then
        task.location=U.Copy(log.location)
        task.destination=T("Метка из журнала заданий", "Quest-log waypoint")
        task.instruction=(task.objectivesCollected and task.instruction or Q.Dungeons:Instruction(task.id,task.action,s))
            .. "\n" .. T("Стрелка следует метке игры; опубликованные координаты выше служат ориентирами.",
                "Navigation follows the game's waypoint; the published coordinates above are landmarks.")
    end
    if task.action=="objective" and step.providedItem and (s.items or {})[step.providedItem]==0 and itemState(step.lootReturnItem)~=true then
        task.instruction=task.instruction .. "\n" .. T("В сумках не найден Corrupted Totems. Сначала проверь квестовый предмет у квестодателя; без него ритуал не запустить.",
            "Corrupted Totems was not found in your bags. Check with the quest giver before attempting the ritual.")
    end
    if task.location and task.location.entity=="Npc" and not task.destination then
        task.destination=k:Read("Npc",task.location.entityID,"name")
    end
    task.confidence=task.location and task.location.confidence or "published"
end

function J.ClassRoute(id,k,s,pref)
    -- Recover old saved mid-chain goals without altering saved preferences.
    for _,milestone in ipairs(Q.ClassMilestones) do
        for _,previous in ipairs(milestone.continueFrom or {}) do
            if id==previous then
                local route=J.ClassRoute(milestone.goals[1],k,s,pref)
                route.redirectedFrom=id
                return route
            end
        end
    end
    local supply=J.ClassSupply(id,k,s)
    if supply and not s.quests[id] and not (s.offered or {})[id]
        and not pref.excluded[id] and not pref.deferred[id]
        and (s.completed[supply.untilCompleted] or s.quests[supply.goal] or s.completed[supply.goal]) then
        -- A saved supply trip can outlive the trial that allowed it. Resume its
        -- reviewed main chain, preserving all gates and real journal/history.
        local continuation=J.ClassRoute(supply.goal,k,s,pref)
        continuation.redirectedFrom=id
        return continuation
    end
    local card=J.ClassCard(id)
    local branch=card and card.branches and card.branches[id]
    local memberIDs=branch and branch.quests or card and card.ids
    -- Reviewed milestones promise the next usable step. Generic provider-only
    -- chains retain whole-chain gates (including race-specific final rewards).
    local progressID=J.ClassProgressQuest(card,s)
    local route=J.Quest(progressID or id,k,s,pref,card~=nil)
    if progressID then route.id=id end
    if not k:Get(id) and memberIDs then
        -- A missing optional database cannot erase the client's accepted work.
        -- Use reviewed branch membership only to display a LIVE journal step;
        -- do not invent prerequisites, locations or future availability.
        for _,qid in ipairs(memberIDs) do
            if s.quests[qid] then
                route=J.Quest(qid,k,s,pref,true)
                route.id=id; route.journalOnly=true
                break
            end
        end
    end
    route.kind="class"; route.card=card
    if card then route.title=T(card.ru,card.en); route.level=card.minLevel end
    if branch then route.title=route.title .. " — " .. T(branch.ruRU,branch.enUS) end
    local fact=k:Get(id)
    if fact and not k.IsClassQuest(fact,s.classID) or card and card.classID~=s.classID then
        route.invalidClass=true; route.task=nil
    end
    local manuallyPaused=pref.excluded[id] or pref.deferred[id]
    for _,row in ipairs(route.rows) do
        if s.quests[row.id] then route.inJournal=true end
        if not row.done and (pref.excluded[row.id] or pref.deferred[row.id]) then manuallyPaused=true end
    end
    -- A deferred optional introduction can disappear from the provider's chosen
    -- prerequisite branch. It still belongs in the accepted class-quest list.
    local overview=J.ClassOverview(id,s)
    for _,row in ipairs(overview and overview.rows or {}) do
        if row.log then
            route.inJournal=true;route.done=false
            if pref.excluded[row.id] or pref.deferred[row.id] then manuallyPaused=true end
            if not route.current or not s.quests[route.current.id] then
                local live=J.Quest(row.id,k,s,pref,true)
                route.current=live.current;route.task=not route.invalidClass and live.task or nil
            end
            break
        end
    end
    if route.journalOnly then
        -- Preserve the user's pauses even when provider chain rows are absent.
        -- Membership does not establish prerequisites or future availability.
        for _,qid in ipairs(memberIDs or {}) do
            if (not s.completed[qid] or s.quests[qid]) and (pref.excluded[qid] or pref.deferred[qid]) then manuallyPaused=true end
        end
    end
    if manuallyPaused then route.task=nil; route.userPaused=true end
    -- A future gate must not hide a class quest already accepted by the client.
    -- Re-evaluate only the current live step; retain the final goal and all gates
    -- so an unaccepted continuation still pauses until its conditions are known.
    local current=route.current
    if not route.task and not route.invalidClass and not manuallyPaused
        and current and s.quests[current.id] then
        local active=J.Quest(current.id,k,s,pref,true)
        route.task=active.task
        if not route.task and not active.issue and active.current
            and (active.current.status.status=="active" or active.current.status.status=="ready") then
            -- Journal instructions remain usable without an unambiguous map pin.
            route.task={id=current.id,action=current.action,title=current.title,journey=true}
        end
    end
    J.ClassDungeonTask(route.task,k,s,pref)
    J.ClassStepTask(route.task,k,s,pref)
    return route
end

function J.PauseText(route,k,s)
    if not route then return T("Обновляю этапы цепочки по журналу заданий.","Updating the chain from your quest log.") end
    if (route.kind=="reward" or route.kind=="hyjal") and route.message then return route.message end
    if route.userPaused then
        return string.format(T("Задание отложено. Нажми «%s» на этой карточке, чтобы продолжить обычную прокачку.",
            "This quest is deferred. Click %s on this card to continue normal leveling."),Q.L.wayStopShort)
    end
    local current=route.current
    local prefix=current and (T("Следующий этап: ","Next step: ") .. current.title .. ".\n") or ""
    if route.issue=="missing" or current and not current.fact then
        return prefix .. T("Не хватает данных о цепочке. Проверь, что QuestieDB включён; принятые задания остаются в журнале.",
            "Chain data is missing. Check that QuestieDB is enabled; accepted quests remain in your log.")
    end
    for _,reason in ipairs(current and current.status and current.status.reasons or {}) do
        if reason.code=="level" then
            return prefix .. T("Доступно с уровня ","Available from level ") .. tostring(reason.detail) .. "."
        end
        local explanation=Q.L[reason.code]
        if explanation then
            if U.ID(reason.detail) and ({prerequisite=true,parent=true,exclusive=true})[reason.code] then
                explanation=explanation .. ": " .. J.Name(reason.detail,k,s)
            end
            return prefix .. explanation .. ". " .. T("Подробнее: «Меню» → «Классовые квесты».","Details: Menu > Class quests.")
        end
    end
    return prefix .. (route.issue and T("Не удалось проверить продолжение цепочки. Открой «Меню» → «Классовые квесты».",
        "The next part of the chain could not be verified. Open Menu > Class quests.")
        or T("Для этого этапа нет подтверждённой точки. Открой задание в журнале или «Меню» → «Классовые квесты».",
            "This step has no confirmed location. Open the quest log or Menu > Class quests."))
end

function J.ClassCatalog(k,s,pref,yieldFn)
    local result,seen={},{}
    -- Milestones remain visible before their level and after completion. A missing
    -- route is not a reason to hide what the class earns, nor permission to guess it.
    for _,card in ipairs(Q.ClassMilestones) do
        -- A race-filtered authored card must not reappear through the generic
        -- fallback merely because its shared starting-zone prerequisite is open.
        -- Live accepted work still overrides metadata in ClassCardMatches.
        if card.classID==s.classID then for _,id in ipairs(card.ids) do seen[id]=true end end
        if J.ClassCardMatches(card,s) then
            local chosen,active,completed=nil,{},nil
            for _,goal in ipairs(card.goals) do
                local route=J.ClassRoute(goal,k,s,pref)
                if s.completed[goal] and not completed then completed=route end
                if route.inJournal then active[#active+1]=route end
                if not chosen or route.inJournal and not chosen.inJournal
                    or not chosen.inJournal and route.task and not chosen.task then chosen=route end
            end
            -- The live client may allow simultaneous capital branches, even if
            -- inherited metadata calls them exclusive. Keep all accepted work.
            if #active>0 then
                for _,route in ipairs(active) do result[#result+1]=route end
            else result[#result+1]=completed or chosen end
            for _,id in ipairs(card.ids) do seen[id]=true end
        end
    end
    for n,id in ipairs(J.ClassIDs(k,s,yieldFn)) do
        local ownFact=k:Get(id)
        if not seen[id] and k.IsClassQuest(ownFact,s.classID)
            and not (J.ClassSupply(id,k,s) and not s.quests[id]) then
        local goal=id; local chainSeen={}
        -- Follow explicit continuation links, not similarly named quests from another race/class.
        for _=1,24 do
            if chainSeen[goal] then break end
            chainSeen[goal]=true
            local f=k:Get(goal); local nextID=f and f.nextQuest
            local nextFact=U.ID(nextID) and k:Get(nextID)
            if not k.IsClassQuest(nextFact,s.classID) then break end
            goal=nextID
        end
        if not seen[goal] then
            seen[goal]=true
            local route=J.ClassRoute(goal,k,s,pref)
            local f=k:Get(id)
            route.level=f and f.minLevel
            route.kind="class"
            if not route.done and (route.task or route.inJournal) then result[#result+1]=route end
        end
        end
        if yieldFn then yieldFn() end
    end
    table.sort(result,function(a,b)
        if not not a.inJournal~=not not b.inJournal then return not not a.inJournal end
        if a.level~=b.level then return (a.level or 100)<(b.level or 100) end
        return a.id<b.id
    end)
    return result
end

local function indoorTask(route)
    local task=route.task
    if not task then return false end
    if task.fromBag then return false end
    if task.fieldObjective then return false end
    if task.indoor then return true end
    local step=Q.DungeonSteps[task.id]
    if step then return not not (step.inside and step.inside[task.action]) end
    return task.id==route.id and task.action=="objective"
end

local function insideTaskDungeon(key,part,s)
    local target=Q.DungeonCatalog[part.task and (part.task.classDungeon or part.task.startDungeon) or key]
    return s.inInstance and target and target.instanceID~=nil and target.instanceID==s.instanceID
end

local function hasIndoorWork(key,parts,s)
    for _,part in ipairs(parts) do
        if indoorTask(part) and insideTaskDungeon(key,part,s) then return true end
    end
    return false
end

local function canFocusDungeonTask(key,part,s,indoorsPending)
    if not part.task then return false end
    if indoorTask(part) then return insideTaskDungeon(key,part,s) end
    -- A saved quest preference is not an instruction to leave the group when
    -- its objective becomes an outdoor turn-in. Item acceptance stays local.
    return not indoorsPending or part.task.fromBag==true
end

-- One row per main quest; prerequisite quests belong to its expanded instructions.
-- Membership in an automatic route never decides whether a quest is missing.
function J.Checklist(route,k,s,pref)
    local result={rows={},outside=0,collected=0,missing=0,inside=0,inLog=0,completed=0,later=0,supplies=0,ready=0}
    local readySeen={}
    local indoorsPending=hasIndoorWork(route.key,route.routes or {},s)
    for index,part in ipairs(route.catalog) do
        local d=part.descriptor or {id=part.id,goal=part.id,sequence={part.id}}
        local log=s.quests[d.id]
        local row={id=d.id,goal=part.id,title=part.title,part=part,descriptor=d,index=index}
        local fact=Q.Dungeons:Fact(d.id,k)
        row.level=d.minLevel or fact and fact.minLevel
        row.where=d.ruWhere and T(d.ruWhere,d.enWhere) or Q.Dungeons:Instruction(d.id,"accept")
            or Q.Dungeons:Pickup(d.id,k,s,pref).where
        if not part.skipped and not d.drop and not d.continuation then
            result.outside=result.outside+1
            if part.collected or part.done then result.collected=result.collected+1 else result.missing=result.missing+1 end
        end
        if part.done then row.status="completed"; row.label=T("Сдано","Turned in"); row.rank=6; result.completed=result.completed+1
        elseif log then
            row.status=log.failed and "failed" or log.ready and "ready" or "active"
            row.label=log.failed and T("Провалено","Failed") or log.ready and T("Можно сдать","Ready to turn in") or T("В журнале","In your journal")
            row.rank=3; result.inLog=result.inLog+1
        elseif part.alternativeTo then row.status="alternative"; row.label=T("Выбран другой вариант","Another option selected"); row.rank=6
        elseif part.collected then row.status="followup"; row.label=T("Продолжение","Follow-up"); row.rank=2
        elseif d.continuation then
            row.status="continuation"; row.label=T("После этапа","After prior step"); row.rank=4; result.later=result.later+1
        elseif d.drop and not (part.task and part.task.fromBag) then
            row.status="inside"; row.label=T("Внутри данжа","Inside dungeon"); row.rank=4; result.inside=result.inside+1
        elseif part.task and part.task.fromBag then row.status="bag"; row.label=T("Предмет в сумке","Item in bags"); row.rank=1
        elseif part.current and part.current.id~=d.id then row.status="prerequisite"; row.label=T("Нужен предквест","Prerequisite needed"); row.rank=1
        else row.status="missing"; row.label=T("Не взято","Not accepted"); row.rank=1 end
        local current=part.current
        if not log and not part.done and current and not s.quests[current.id] and current.level and (s.level or 0)<current.level and not (s.offered or {})[current.id] then
            row.status="locked"; row.label=T("С уровня ","Level ") .. current.level; row.rank=5
        end
        row.restoreIDs={}
        for _,step in ipairs(part.rows) do
            if pref.excluded[step.id] or pref.deferred[step.id] then row.restoreIDs[#row.restoreIDs+1]=step.id end
        end
        if part.alternativeTo then row.reason=T("Выбран другой получатель документов. Этот вариант не нужен для завершения маршрута.","Another document recipient was selected. This option is not needed to finish the route.")
        elseif pref.excluded[d.id] or pref.excluded[part.id] then row.reason=T("Ты исключил этот квест из сбора.","You excluded this quest from preparation.")
        elseif part.issue=="deferred" then row.reason=T("Ты отложил этот квест или его предквест.","You deferred this quest or a prerequisite.")
        elseif current and current.status and #current.status.reasons>0 then
            row.reason=Q.Availability.Describe(current.status)
        elseif part.issue and not part.task then row.reason=T("Условия получения пока не подтверждены. Проверь квест у указанного NPC.","Pickup requirements are unconfirmed. Check with the listed NPC.") end
        if row.reason and not part.task then row.rank=5 end
        row.task=part.task
        if part.task and part.task.needsSupplies then
            row.label=T("Нужны предметы","Supplies missing"); row.rank=1
            result.supplies=result.supplies+1
        end
        row.canFollow=canFocusDungeonTask(route.key,part,s,indoorsPending)
        if part.task and not row.canFollow and not indoorTask(part) and indoorsPending then
            row.followAfterDungeon=true
            if part.task.action=="turnin" or part.task.objectivesCollected then row.label=T("Сдать после данжа","Turn in after the dungeon") end
            row.reason=row.reason or T("Сначала закончи оставшиеся задания внутри. Маршрут к этому NPC продолжится после похода.",
                "Finish the remaining tasks inside first. The route to this NPC resumes after the run.")
        end
        local readyID=part.current and part.current.id or d.id
        local readyLog=s.quests[readyID]
        row.ready=not part.skipped and not part.done and readyLog~=nil and readyLog.ready==true and not readyLog.failed
        if row.ready then
            row.rank=0
            if not row.followAfterDungeon then
                local mainIndex,currentIndex
                for i,qid in ipairs(d.sequence or {}) do
                    if qid==d.id then mainIndex=i end
                    if qid==readyID then currentIndex=i end
                end
                row.label=readyID==d.id and T("Готово к сдаче","Ready to turn in")
                    or mainIndex and currentIndex and currentIndex<mainIndex and T("Предквест готов к сдаче","Prerequisite ready to turn in")
                    or mainIndex and currentIndex and currentIndex>mainIndex and T("Продолжение готово к сдаче","Follow-up ready to turn in")
                    or T("Этап готов к сдаче","Step ready to turn in")
            end
            if not readySeen[readyID] then result.ready=result.ready+1;readySeen[readyID]=true end
        end
        local action=log and (log.ready and "turnin" or "objective") or "accept"
        local points=Q.Dungeons:Locations(current and current.id or d.id,current and current.action or action,k,s,pref)
        if part.task then
            row.location=not part.task.indoor and part.task.location or nil
        else row.location=Q.Navigation.Nearest(points,s.position) end
        if row.location then
            local id=current and current.id or d.id
            row.mapTask={id=id,action=current and current.action or action,title=J.Name(id,k,s),location=row.location,
                confidence=row.location.confidence or "unknown",source=row.location.source}
        end
        if part.skipped then
            -- Keep the card readable/restorable, but never count it as work to do.
            row.ready=false;row.canFollow=false;row.task=nil;row.restoreIDs={}
            row.status="skipped";row.label=T("Пропущено","Skipped");row.rank=7
            row.reason=T("Цепочка пропущена для этого персонажа. Она не участвует в маршруте. Нажми «Вернуть цепочку», если передумаешь.",
                "Skipped for this character. This chain is not part of the route. Click Restore chain to include it again.")
        end
        result.rows[#result.rows+1]=row
    end
    table.sort(result.rows,function(a,b) if a.rank~=b.rank then return a.rank<b.rank end; return a.index<b.index end)
    return result
end

function J.ChecklistSummary(list)
    return (list.outside==0 and T("Заранее брать задания не требуется.","No pre-entry pickups are required.")
        or list.missing==0 and (T("Задания для входа собраны: ","Pre-entry quests collected: ")..list.collected.."/"..list.outside..".")
        or (T("Подготовка ко входу: осталось ","Pre-entry preparation: ")..list.missing..T(" из "," of ")..list.outside
            ..T(" цепочек."," chains remaining.")))
        .. ((list.supplies or 0)>0 and (T(" Нужны инструменты для квестов: "," Quests missing tools: ") .. list.supplies .. ".") or "")
end

function J.MissingPreparation(list)
    local lines={}
    for _,row in ipairs(list.rows) do
        if not row.part.skipped and not row.descriptor.drop and not row.descriptor.continuation and not row.part.collected and not row.part.done then
            local reason=row.status=="locked" and row.label or row.reason or row.label
            lines[#lines+1]="• "..U.Text(row.title).." — "..U.Text(reason)
        end
    end
    return table.concat(lines,"\n")
end

local function onlyFutureLevelsMissing(list)
    for _,row in ipairs(list.rows) do
        if not row.part.skipped and not row.part.done and #row.restoreIDs>0 then return false end
        if not row.part.skipped and not row.descriptor.drop and not row.descriptor.continuation and not row.part.collected and not row.part.done then
            local current=row.part.current
            if row.status~="locked" or row.part.issue or #row.restoreIDs>0 or not current or not current.status or #current.status.reasons==0 then return false end
            for _,reason in ipairs(current.status.reasons) do if reason.code~="level" then return false end end
        end
    end
    return true
end

local function localPoint(point,s)
    return U.Location(point) and U.Location(s.position) and point.mapID==s.position.mapID
end

local function sameLockedTask(part,intent,s,pref)
    local lock=J.TaskLock(part,s,pref)
    return lock and type(intent.taskLock)=="table" and intent.taskLock.key==lock.key
end

function J.Dungeon(key,k,s,pref,goals,followCatalog,focusGoal,yieldFn,selection)
    local out={kind="dungeon",key=key,title=Q.Dungeons:Name(key),routes={},catalog={},rows={},selectedGoals={},done=true,missing=0,taken=0}
    local guide=Q.DungeonGuides[key]
    if guide and guide.faction and guide.faction~=s.faction then guide=nil end
    out.guide=guide
    local descriptors,covered={},{}
    for _,desc in ipairs(guide and guide.quests or {}) do
        descriptors[#descriptors+1]=desc
        for _,id in ipairs(desc.sequence) do covered[id]=true end
    end
    -- Curated instructions supplement the provider; they are not a complete roster.
    local dungeonIDs=Q.Dungeons:QuestIDs(key,k)
    local inRoster={}
    for _,id in ipairs(dungeonIDs) do inRoster[id]=true end
    for _,id in ipairs(dungeonIDs) do
        if not covered[id] then
            local sequence,continuation={},false
            for _,row in ipairs(J.Sequence(id,k,s,pref,nil,true)) do
                sequence[#sequence+1]=row.id
                if row.id~=id and not s.completed[row.id] and not row.acceptOnly
                    and (inRoster[row.id] or Q.Dungeons:StartsInside(key,row.id,k)) then continuation=true end
            end
            local fact=Q.Dungeons:Fact(id,k)
            local pickup=Q.DungeonPickups[id]
            local step=Q.DungeonSteps[id]
            descriptors[#descriptors+1]={id=id,goal=id,sequence=sequence,minLevel=fact and fact.minLevel,
                drop=pickup and pickup.inside or Q.Dungeons:StartsInside(key,id,k) or nil,
                continuation=continuation or step and step.continuation or nil,provider=true}
        end
    end
    out.source=guide and guide.source
    local candidates={}
    for _,desc in ipairs(descriptors) do
        local id=desc.goal
        local selected=goals==nil
        local accepted=false
        for _,qid in ipairs(desc.sequence) do
            if s.quests[qid] and (not desc.provider or qid==desc.goal) then accepted=true end
            for _,goal in ipairs(goals or {}) do
                if qid==goal and (not desc.provider or goal==desc.goal) then selected=true end
            end
        end
        -- A newly accepted quest joins an already running preparation journey.
        -- Never silently add unrelated, merely predicted quests to its saved goals.
        selected=selected or accepted
        local pickup=Q.Dungeons:Pickup(id,k,s,pref)
        local irrelevant=false
        for _,reason in ipairs(pickup.status.reasons) do
            if reason.code=="classGate" or reason.code=="race" or reason.code=="faction" or reason.code=="exclusive" then irrelevant=true end
        end
        if (not desc.liveOnly or accepted) and Q.Dungeons:RecommendedForFaction(id,k,s) and (not irrelevant or accepted or selected and goals and not followCatalog) then
            local route=J.Quest(id,k,s,pref,desc.classRoute,true)
            route.alternativeTo=Q.Dungeons:ChosenAlternative(id,s)
            if route.alternativeTo then route.task=nil;selected=false end
            if desc.classRoute and route.task then J.ClassStepTask(route.task,k,s,pref) end
            -- A full authored preparation started from the menu can gain quests
            -- as the character levels. Explicit subsets keep their saved scope.
            if followCatalog and route.task then selected=true end
            if followCatalog and not selected and not route.skipped and not route.done and not route.alternativeTo and not pref.excluded[id] and route.issue~="deferred" then
                for _,row in ipairs(route.rows) do
                    if not row.done and row.level and (s.level or 0)<row.level then
                        out.waitingLevel=math.min(out.waitingLevel or row.level,row.level)
                        out.done=false
                    end
                end
            end
            route.descriptor=desc
            if desc.ru then route.title=s.quests[desc.id] and s.quests[desc.id].title or T(desc.ru,desc.en) end
            local log=s.quests[id]
            if desc.provider and desc.drop and not Q.DungeonSteps[id] and route.current and route.current.id==id and not log and not route.issue then
                local status=route.current.status.status
                if status=="candidate" or status=="available" then
                    route.task={id=id,action="accept",title=route.title,journey=true,indoor=true,
                        instruction=T("Внутри данжа возьми задание: ","Inside the dungeon, accept: ") .. pickup.where,
                        destination=Q.L.dungeonInInstance}
                end
            end
            if not route.task and not route.issue and route.current and route.current.id==id
                and route.current.status.status=="active" and not pref.excluded[id]
                and log and #(log.objectives or {})>0 then
                -- In an instance the objective list remains useful without indoor coordinates.
                route.task={id=id,action="objective",title=route.title,journey=true}
            end
            if route.task then
                J.ClassDungeonTask(route.task,k,s,pref)
                Q.Dungeons:AdjustMixedObjective(route.task,k,s,pref)
                if desc.provider and route.task.action=="objective" and not Q.DungeonSteps[route.task.id]
                    and not route.task.classDungeon and not route.task.startDungeon and not route.task.fieldObjective then
                    local currentLog=s.quests[route.task.id]
                    if U.Location(currentLog and currentLog.location) or (pref.targets or {})[route.task.id] then
                        route.task.fieldObjective=true
                    elseif Q.Dungeons:TargetsInside(key,route.task.id,k) then
                        route.task.indoor=true; route.task.location=nil
                        route.task.destination=Q.L.dungeonInInstance
                    elseif U.Location(route.task.location) then route.task.fieldObjective=true end
                end
                local note=Q.DungeonSteps[route.task.id]
                if not route.task.instruction and note and note.ru and (route.task.action=="objective" or indoorTask(route)) then
                    route.task.instruction=T(note.ru,note.en)
                end
            end
            if route.skipped then route.task=nil;selected=false end
            if selected then out.selectedGoals[#out.selectedGoals+1]=id end
            local passedMain=false
            for _,qid in ipairs(desc.sequence) do
                if qid==desc.id then passedMain=true end
                if passedMain and (s.quests[qid] or s.completed[qid]) then route.collected=true end
            end
            if route.collected then out.taken=out.taken+1 end
            out.catalog[#out.catalog+1]=route
            if selected and (route.task or route.done) then
                out.routes[#out.routes+1]=route
                if route.task then candidates[#candidates+1]=route end
            elseif selected then
                if not (desc.provider and (desc.continuation or desc.drop)) then out.missing=out.missing+1 end
                if goals then out.routes[#out.routes+1]=route end
            end
            if selected and not route.done then out.done=false end
        end
    end
    local dungeon=Q.DungeonCatalog[key]
    local inside=s.inInstance and dungeon.instanceID~=nil and dungeon.instanceID==s.instanceID
    local indoorsPending=hasIndoorWork(key,candidates,s)
    local outside={}
    for _,part in ipairs(candidates) do
        local seconds,quality=Q.Navigation.Cost(s.position,part.task.location,true)
        part.travelCost=seconds;part.travelUnknown=quality=="unknown"
        if not part.task.fromBag and not indoorTask(part) then outside[#outside+1]=part end
    end
    local entry=Q.Dungeons:Entry(key,k)
    local ordered,stops=Q.DungeonCircuit.Order(outside,s,yieldFn,entry and entry.location)
    for i,part in ipairs(ordered) do part.circuitOrder=i end
    out.stops=stops
    local function rank(part)
        if part.task.fromBag then return -2 end
        return indoorTask(part) and (insideTaskDungeon(key,part,s) and -1 or 1) or 0
    end
    table.sort(candidates,function(a,b)
        -- Preparation first: take all compatible quests before heading into the instance.
        local aRank,bRank=rank(a),rank(b)
        if aRank~=bRank then return aRank<bRank end
        if aRank==0 and a.circuitOrder and b.circuitOrder then return a.circuitOrder<b.circuitOrder end
        if aRank==-1 then
            -- Claim temporary indoor NPC rewards (e.g. Willix) immediately.
            local aTurnin,bTurnin=a.task.action=="turnin",b.task.action=="turnin"
            if aTurnin~=bTurnin then return aTurnin end
            local aOrder=a.descriptor.insideOrder or math.huge
            local bOrder=b.descriptor.insideOrder or math.huge
            if aOrder~=bOrder then return aOrder<bOrder end
        end
        if a.travelUnknown~=b.travelUnknown then return not a.travelUnknown end
        if a.travelCost~=b.travelCost then return a.travelCost<b.travelCost end
        return a.id<b.id
    end)
    local chosen=candidates[1]
    if focusGoal then
        for _,part in ipairs(candidates) do
            -- In full preparation, a row click chooses this action, not every
            -- future step of its chain. Explicit subsets retain their scope.
            if part.id==focusGoal and canFocusDungeonTask(key,part,s,indoorsPending)
                and (not selection or not followCatalog or sameLockedTask(part,selection,s,pref)) then
                chosen=part;out.focusGoal=focusGoal;break
            end
        end
    end
    if chosen and not out.focusGoal and selection and selection.lockedGoal then
        for _,part in ipairs(candidates) do
            if part.id==selection.lockedGoal and rank(part)==rank(chosen)
                and canFocusDungeonTask(key,part,s,indoorsPending) and sameLockedTask(part,selection,s,pref) then
                local fields=selection.taskLock.fields
                local point=type(fields)=="table" and fields.location or part.task.location
                if not U.Location(point) then point=part.task.location end
                local localFirst=localPoint(chosen.task.location,s) and not localPoint(point,s)
                local visitFirst=U.Location(chosen.task.location) and U.Location(point) and chosen.task.location.mapID==point.mapID
                    and (chosen.task.action=="accept" or chosen.task.action=="turnin")
                    and part.task.action~="accept" and part.task.action~="turnin"
                -- Keep travel stable only within the current preparation priority.
                -- Arrival in a new zone and available NPC visits take precedence.
                if not localFirst and not visitFirst then chosen=part end
                break
            end
        end
    end
    out.checklist=J.Checklist(out,k,s,pref)
    -- Do not send an unfinished dungeon quest's monster coordinates outside its instance.
    local entryKey=chosen and (chosen.task.classDungeon or chosen.task.startDungeon) or key
    local entryDungeon=Q.DungeonCatalog[entryKey]
    local atEntryDungeon=s.inInstance and entryDungeon and entryDungeon.instanceID==s.instanceID
    if chosen and indoorTask(chosen) and not atEntryDungeon then
        local entry=Q.Dungeons:Entry(entryKey,k)
        if entry then
            out.task={action="waypoint",title=Q.Dungeons:Name(entryKey),location=entry.location,journey=true,dungeonEntry=true,
                destination=entry.destination,
                instruction=(guide and guide.attunement and Q.Onyxia.Progress(s) or J.ChecklistSummary(out.checklist)) .. "\n" ..
                    (not (guide and guide.attunement) and out.checklist.missing>0 and (T("С доступными квестами можно идти в данж. Пока остаются:\n","You can enter with the available quests. Still outstanding:\n")..J.MissingPreparation(out.checklist))
                    or T("Собери группу и войди в подземелье.","Form a group and enter the dungeon."))
                    .. "\n" .. T("Следующий шаг внутри: «","Next step inside: \"") .. U.Text(chosen.task.title) .. T("».","\".")
                    .. (chosen.task.instruction and ("\n"..chosen.task.instruction) or "")}
        end
        out.phase="enter"
    else out.task=chosen and chosen.task end
    out.currentRoute=chosen
    out.partial=out.missing>0 or #out.routes<#out.catalog
    -- Once started, an incomplete selected chain pauses preparation rather than
    -- claiming everything is collected. An unrelated unknown quest is not added.
    if not (guide and guide.attunement) and goals and out.missing>0 and out.phase=="enter" and (not followCatalog or not onlyFutureLevelsMissing(out.checklist)) then out.task=nil end
    if not (guide and guide.attunement) and not inside and (goals==nil or followCatalog) and out.checklist.missing>0 and
        (not out.task or out.phase=="enter" and not onlyFutureLevelsMissing(out.checklist)) then
        out.phase="prepare"; out.done=false
        out.task={action="waypoint",title=T("Не все квесты собраны","Quest preparation incomplete"),journey=true,dungeonChecklist=true,
            instruction=J.ChecklistSummary(out.checklist) .. "\n" .. J.MissingPreparation(out.checklist).."\n"..
                T("Открой «Квесты данжа» для подробностей или выбери другой квест в меню.",
                "Open Dungeon quests for details, or choose another quest from the menu."),destination=""}
    end
    local seen={}
    for _,route in ipairs(out.routes) do
        for _,row in ipairs(route.rows) do
            if not seen[row.id] then out.rows[#out.rows+1]=row; seen[row.id]=true end
        end
    end
    return out
end

-- An explicit journal selection stays on this quest until it leaves the journal.
-- Missing database coordinates must not hide the client's objective text.
function J.JournalQuest(id,k,s,pref)
    if not s.quests[id] then return {id=id,kind="quest",title=J.Name(id,k,s),rows={},done=true} end
    local route=J.Quest(id,k,s,pref)
    route.kind="quest"
    if pref.excluded[id] or pref.deferred[id] or route.skipped then route.task=nil; route.userPaused=true; return route end
    if not route.task and route.current then
        route.task={id=id,title=route.title,action=s.quests[id].ready and "turnin" or "objective",journey=true}
        Q.Dungeons:AdjustTask(route.task,k,s)
    end
    J.ClassDungeonTask(route.task,k,s,pref)
    J.ClassStepTask(route.task,k,s,pref)
    return route
end

function J.FollowJournalQuest(id,keepMap,passive)
    if not U.ID(id) or not Q.state or not Q.game or U.Call(_G.InCombatLockdown) then return false end
    local snapshot=Q.game:Snapshot(id)
    if not snapshot.quests[id] then return false end
    if Q.State.IsSkipped(p(),id) then return false end
    if keepMap and (snapshot.inInstance or snapshot.quests[id].failed) then return false end
    if passive and (not Q.PartySync:Scope() or p().excluded[id] or p().deferred[id]) then return false end
    Q.game:Enrich(snapshot,Q.knowledge,{id})
    -- This explicit selection resumes only the chosen quest, never other pauses.
    if not passive then
        if p().excluded[id] then Q.state:Change("exclude",id) end
        if p().deferred[id] then Q.state:Change("restore",id) end
        if p().compact then Q.state:Change("option","compact",false) end
    end
    Q.snapshot=snapshot
    if not J.Start({kind="quest",id=id}) then return false end
    local task=Q:CurrentTask()
    Q.PathBridge:Stop()
    Q.PathBridge:SetEnabled(true)
    if U.Location(task and task.location) then
        Q.PathBridge:Navigate(task,true)
        if not keepMap then Q.Map:Open(task) end
    end
    Q.UI:Refresh()
    return true
end

function J.Build(intent,k,s,pref,yieldFn)
    if not J.Valid(intent) then return end
    if intent.kind=="hyjal" then return Q.Hyjal.Route(intent.id,k,s,pref) end
    if intent.kind=="turnins" then return Q.DungeonCircuit.Build(k,s,pref,yieldFn) end
    if intent.kind=="quest" then return J.JournalQuest(intent.id,k,s,pref) end
    if intent.kind=="reward" then return Q.BiSRewards.Route(intent.id,k,s,pref) end
    local route=intent.kind=="dungeon" and J.Dungeon(intent.key,k,s,pref,intent.goals,intent.followCatalog==true,intent.focusGoal,yieldFn,intent) or J.ClassRoute(intent.id,k,s,pref)
    if route and intent.partial==true then route.partial=true end
    local lock=J.TaskLock(route,s,pref)
    if lock and type(intent.taskLock)=="table" and intent.taskLock.key==lock.key and type(intent.taskLock.fields)=="table" and U.Location(intent.taskLock.fields.location) then
        local localFirst=intent.kind=="dungeon" and not route.focusGoal and localPoint(route.task.location,s)
            and not localPoint(intent.taskLock.fields.location,s)
        if not localFirst then
            for _,field in ipairs(J.lockFields) do route.task[field]=U.Copy(intent.taskLock.fields[field]) end
        end
    end
    return route
end

J.lockFields={"location","instruction","destination","classDungeon","startDungeon","fieldObjective","indoor","confidence","source"}
function J.TaskLock(route,s,pref)
    local task=route and route.task
    if not task or not U.ID(task.id) then return end
    local log=s.quests[task.id]
    local step=Q.DungeonSteps[task.id]
    local signature={version=Q.version,id=task.id,action=task.action,instance=s.inInstance and s.instanceID or false,
        objectives=log and log.objectives or {},ready=log and log.ready or false,target=(pref.targets or {})[task.id],
        needsSupplies=task.needsSupplies,objectivesCollected=task.objectivesCollected,
        provided=step and step.providedItem and (s.items or {})[step.providedItem]}
    local fields={};for _,field in ipairs(J.lockFields) do fields[field]=U.Copy(task[field]) end
    return {key=U.JSON(signature),fields=fields}
end

function J.Start(intent)
    if not J.Valid(intent) or U.Call(_G.InCombatLockdown) then return false end
    local snapshot=Q.snapshot
    if (intent.kind=="dungeon" or intent.kind=="turnins") and snapshot and Q.game then
        snapshot=U.Copy(snapshot);snapshot.position=Q.game:Position()
    end
    local route=J.Build(intent,Q.knowledge,snapshot,p())
    if not route or not route.task then return false end
    local saved={kind=intent.kind,id=intent.kind=="class" and route.id or intent.id,key=intent.key,focusGoal=intent.focusGoal}
    if intent.kind=="dungeon" then
        saved.partial=route.partial==true
        saved.followCatalog=intent.goals==nil or nil
        saved.goals={}
        for _,part in ipairs(route.routes) do if not part.done then saved.goals[#saved.goals+1]=part.id end end
        if #saved.goals==0 and saved.followCatalog then saved.goals=nil end
        saved.taskLock=J.TaskLock(route,snapshot,p())
        route=J.Build(saved,Q.knowledge,snapshot,p())
        if not route or not route.task then return false end
    end
    Q.Activity:Activate((intent.kind=="dungeon" or intent.kind=="turnins") and "dungeons" or intent.kind=="class" and "class" or "leveling")
    -- Hold the selected action while travelling, then regroup after quest progress.
    if intent.kind=="dungeon" then saved.lockedGoal=route.currentRoute and route.currentRoute.id end
    saved.taskLock=J.TaskLock(route,snapshot,p())
    Q.state.char.journey=saved
    Q.state.char.waypoint=nil;Q.state.char.waypointReturn=nil; Q.state.char.activeGuide=nil;Q.state.char.farmReturn=nil; Q.journeyPlan=route
    Q.Map.selected=nil
    Q.UI:SetTrackerVisible(true); Q.UI:Refresh(); Q:RequestPlan("journey")
    Q.PartySync:Selected(intent)
    return true
end

function J.Stop()
    if Q.Farming and Q.Farming.Active() then return Q.Farming.Stop() end
    Q.Activity:Activate("leveling")
    Q.state.char.journey=nil; Q.journeyPlan=nil
    Q.Waypoints.Clear(false); Q:RequestPlan("journey-stop")
    Q.PartySync:Selected(nil)
end

function J.Target()
    if Q.state and J.Valid(Q.state.char.journey) then return Q.journeyPlan and Q.journeyPlan.task end
end

function Q:CurrentTask()
    local manual=self.Waypoints.Target()
    if manual then return manual end
    if self.state and J.Valid(self.state.char.journey) then return J.Target() end
    if self.state and Q.Activity:Get()~="leveling" then return end
    return self.plan and self.plan.actions[1]
end

-- Activity is persistent navigation scope; opening a menu is only a preview.
local A={valid={leveling=true,dungeons=true,class=true,farming=true}}
Q.Activity=A
function A:Get(char)
    local c=char or Q.state and Q.state.char or {}
    if self.valid[c.activityMode] then return c.activityMode end
    if c.waypoint and c.waypoint.farmID then return "farming" end
    if c.journey and c.journey.kind=="class" then return "class" end
    if c.journey and (c.journey.kind=="dungeon" or c.journey.kind=="turnins") then return "dungeons" end
    return "leveling"
end
function A:Name(mode)
    local names={leveling={"Прокачка","Leveling"},dungeons={"Подземелья","Dungeons"},class={"Классовые","Class quests"},farming={"Фарм","Farming"}}
    local name=names[mode or self:Get()] or names.leveling;return T(name[1],name[2])
end
function A:Remember()
    local c=Q.state.char
    c.activityRoutes=c.activityRoutes or {}
    c.activityRoutes[self:Get()]={journey=U.Copy(c.journey),waypoint=U.Copy(c.waypoint),activeGuide=c.activeGuide,
        farmReturn=U.Copy(c.farmReturn),waypointReturn=U.Copy(c.waypointReturn),
        pathFollow=c.preferences.pathFollow,pathPaused=c.pathPaused}
end
function A:Activate(mode)
    if not self.valid[mode] or not Q.state then return false end
    if self:Get()~=mode then self:Remember() end
    Q.state.char.activityMode=mode
    return true
end
function A:Select(mode)
    if not self.valid[mode] or not Q.state or U.Call(_G.InCombatLockdown) then return false end
    if self:Get()==mode then return true end
    self:Remember()
    local c=Q.state.char;local saved=c.activityRoutes[mode]
    Q.PathBridge:Stop()
    c.activityMode=mode;c.journey=nil;c.waypoint=nil;c.activeGuide=nil;c.farmReturn=nil;c.waypointReturn=nil
    Q.journeyPlan=nil;Q.Map.selected=nil
    if type(saved)=="table" then
        local intent=saved.journey
        if J.Valid(intent) and (mode=="dungeons" and (intent.kind=="dungeon" or intent.kind=="turnins") or mode=="class" and intent.kind=="class" or mode=="leveling" and (intent.kind=="quest" or intent.kind=="reward" or intent.kind=="hyjal")) then c.journey=U.Copy(intent)
        elseif Q.Waypoints.Valid(saved.waypoint) and (mode=="farming" and (saved.waypoint.farmID or type(saved.waypointReturn)=="table" and saved.waypointReturn.activityMode=="farming") or mode~="farming" and not saved.waypoint.farmID) then
            c.waypoint=U.Copy(saved.waypoint)
            c.farmReturn=mode=="farming" and type(saved.farmReturn)=="table" and U.Copy(saved.farmReturn) or nil
            c.waypointReturn=type(saved.waypointReturn)=="table" and U.Copy(saved.waypointReturn) or nil
        elseif mode=="leveling" and Q.Handbook.ValidGuide(saved.activeGuide) then c.activeGuide=saved.activeGuide end
        c.pathPaused=saved.pathPaused==true
        c.preferences.pathFollow=saved.pathFollow~=false
    else c.pathPaused=false;c.preferences.pathFollow=true end
    Q:RequestPlan("activity-mode");Q.UI:SetTrackerVisible(true);Q.UI:Refresh()
    return true
end
function A:NearbyText()
    if self:Get()~="farming" or not Q.snapshot then return "" end
    local rows,seen={},{}
    for _,task in ipairs(Q.plan and Q.plan.actions or {}) do
        if U.ID(task.id) and Q.snapshot.quests[task.id] and not seen[task.id] and (task.action=="objective" or task.action=="turnin") then
            local distance=Q.Navigation.Distance(Q.snapshot.position,task.location) or Q.Map.WorldDistance(Q.snapshot.position,task.location)
            if distance and distance<=600 then rows[#rows+1]={task=task,distance=distance};seen[task.id]=true end
        end
    end
    table.sort(rows,function(a,b) if a.distance~=b.distance then return a.distance<b.distance end;return a.task.id<b.task.id end)
    local lines={}
    for i=1,math.min(3,#rows) do local row=rows[i];lines[#lines+1]=U.Text(row.task.title).." ("..math.floor(row.distance)..T(" м)"," yd)") end
    if #lines==0 then return "" end
    return T("Рядом, по желанию:\n","Nearby, optional:\n")..table.concat(lines,"\n")
end
