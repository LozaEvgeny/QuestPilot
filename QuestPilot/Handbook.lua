local _,Q=...
local U,H=Q.Util,{}
Q.Handbook=H

function H.Text(ru,en)
    return Q.Locale.Text(ru,en)
end

function H.IDs()
    local ids={79007,79008}
    for _,step in ipairs(Q.HandbookData.bag.quests) do ids[#ids+1]=step.id end
    for _,step in ipairs(Q.HandbookData.gnomeregan.quests) do ids[#ids+1]=step.id end
    for _,camp in ipairs(Q.HandbookData.timbermaw.camps) do
        ids[#ids+1]=camp.quest.id;ids[#ids+1]=camp.repeatQuest.id
    end
    for _,id in ipairs(Q.Undercity.IDs(Q.knowledge)) do ids[#ids+1]=id end
    return ids
end

function H.ValidGuide(id)
    return id=="sleeping_bag" or id=="gnomeregan_teleport" or id=="timbermaw" or id=="undercity"
end

function H.GuideName(id)
    if id=="undercity" then return H.Text("Охотник: Подгород 29–60","Hunter: Undercity 29–60") end
    if id=="timbermaw" then return H.Text("Древобрюхи: репутация","Timbermaw reputation") end
    if id=="gnomeregan_teleport" then return H.Text("Гномреган: телепорт","Gnomeregan teleporter") end
    return H.Text("Спальный мешок","Sleeping bag")
end

function H.TimbermawOptions(s,route)
    local data=Q.HandbookData.timbermaw
    local c=Q.state and Q.state.char or {}
    local gv=route and c.timbermawActiveGoal or c.timbermawGoal
    local cv=route and c.timbermawActiveCamp or c.timbermawCamp
    local goal=U.ID(gv) and data.goals[gv] and gv or 1
    local camp=U.ID(cv) and data.camps[cv] and cv
    if not camp then
        camp=s.quests[8461] and 2 or s.quests[8464] and 3 or 1
    end
    return camp,goal
end

function H.TimbermawProgress(s,route)
    local data=Q.HandbookData.timbermaw
    local ci,gi=H.TimbermawOptions(s,route)
    local camp,goal=data.camps[ci],data.goals[gi]
    local rep=s.reputations and s.reputations[data.factionID]
    local p={status="unknown",camp=camp,campIndex=ci,goal=goal,goalIndex=gi,sequence={camp.quest,camp.repeatQuest}}
    if not U.Number(rep) then return p end
    p.rep=rep;p.remaining=math.max(0,goal.value-rep)
    if rep>=goal.value then p.status="done";return p end
    if not U.Number(s.level) or s.level<data.minLevel then p.status="level";return p end
    if ci==3 and rep < -3000 then p.status="tunnel";return p end
    local log=s.quests[camp.quest.id]
    local repeatLog=s.quests[camp.repeatQuest.id]
    local unlocked=s.completed[camp.quest.id] or repeatLog or s.completed[camp.repeatQuest.id]
    p.items=s.items and s.items[camp.itemID]
    p.index=unlocked and not log and 2 or 1;p.step=p.sequence[p.index]
    p.status="next"
    if log then
        local killsDone=log.objectives and #log.objectives==#camp.mobs
        for _,objective in ipairs(log.objectives or {}) do if not objective.finished then killsDone=false end end
        p.action=(log.ready or killsDone) and "turnin" or "objective"
    elseif not unlocked then p.action="accept";p.uncertain=not s.historyKnown
    elseif repeatLog and repeatLog.ready or U.Number(p.items) and p.items>=5 and s.level>=(camp.repeatMinLevel or 45) then
        p.action="turnin"
    else p.action="objective" end
    p.point=camp.giver
    if p.action=="objective" then
        p.point=camp.mobs[1]
        -- QuestieDB's reviewed objective order matches the client kill list.
        -- Never target a creature whose corresponding objective is complete.
        if log and log.objectives then
            for i,objective in ipairs(log.objectives) do
                if not objective.finished and camp.mobs[i] then p.point=camp.mobs[i];break end
            end
        end
    end
    p.signature=table.concat({ci,gi,p.step.id,p.action,p.point.entityID},":")
    return p
end

function H.TimbermawStatus(p)
    if not U.Number(p.rep) then return H.Text("Репутация пока не считана. Открой окно репутаций. Если Древобрюхов ещё нет в списке, поговори с Гразлом или убей фурболга Мертвого Леса; координаты ниже.","Reputation unavailable. Open the reputation panel. If Timbermaw is not listed yet, speak to Grazle or kill a Deadwood furbolg; coordinates are below.") end
    local rank=Q.HandbookData.timbermaw.ranks[1]
    for _,r in ipairs(Q.HandbookData.timbermaw.ranks) do if p.rep>=r.value then rank=r end end
    return H.Text("Сейчас: ","Current: ") .. H.Text(rank.ru,rank.en) .. H.Text(". До цели: ",". To goal: ") .. p.remaining .. "."
end

function H.TimbermawInstruction(p,s)
    local c=p.camp
    local name=H.Text(c.giver.npcNames.ruRU,c.giver.npcNames.enUS)
    local item=H.Text(c.itemRU,c.itemEN)
    if p.action=="accept" then
        return H.Text("Поговори с ","Talk to ") .. name .. H.Text(" и возьми «"," and accept “") .. H.QuestName(c.quest,s) .. "». " .. H.Text(c.travelRU,c.travelEN)
    elseif p.action=="turnin" then
        return p.index==1 and (H.Text("Вернись к ","Return to ") .. name .. H.Text(" и сдай выполненное задание."," and turn in the completed quest."))
            or (H.Text("У ","At ") .. name .. H.Text(" выбери повторяемое задание «"," choose the repeatable quest “") .. H.QuestName(c.repeatQuest,s)
                .. H.Text("». Сдавай по 5: ","”. Turn in batches of 5: ") .. item .. H.Text(". При необходимости сначала прими задание. Повторяй, пока в сумке хватает предметов.",". Accept first if needed. Repeat while you have enough items."))
    end
    local out
    if p.index==1 then
        out=H.Text("Убей по ","Kill ") .. c.count .. H.Text(" каждого вида:"," of each:")
        for _,mob in ipairs(c.mobs) do out=out .. "\n• " .. H.Text(mob.npcNames.ruRU,mob.npcNames.enUS) end
    else out=H.Text("Убивай фурболгов в этом лагере и обыскивай тела. Собирай: ","Kill and loot the furbolgs in this camp. Collect: ") .. item .. "." end
    out=out .. "\n" .. H.Text("Мобы ","Mob levels ") .. c.levels .. H.Text(". Предметов в сумке: ",". Items in bags: ") .. (U.Number(p.items) and p.items or "?") .. "/5."
    if p.rep>=21000 then out=out .. H.Text(" На «Почтении» обычные убийства уже не дают репутацию: нужны сдачи перьев/бус."," At Revered ordinary kills no longer grant reputation: turn in feathers/beads.") end
    if s.level < (c.repeatMinLevel or 45) then out=out .. H.Text(" Сдача бус доступна с 50-го уровня; пока сохраняй их."," Bead turn-ins require level 50; save them for now.") end
    return out
end

function H.TeleportProgress(s)
    local data=Q.HandbookData.gnomeregan
    local seq=data.quests
    if s.faction~=data.faction then return {status="faction",sequence=seq} end
    if s.completed[2843] and not s.quests[2843] then return {status="done",sequence=seq} end
    local at,action=1,"accept"
    for i=#seq,1,-1 do
        local log=s.quests[seq[i].id]
        if log then
            if seq[i].acceptOnly then at=i+1
            else at=i;action=log.ready and "turnin" or "objective" end
            break
        end
        if s.completed[seq[i].id] then at=i+1;break end
    end
    if at==1 and (not U.Number(s.level) or s.level<data.minLevel) then return {status="level",sequence=seq} end
    local step=seq[at]
    return {status="next",sequence=seq,index=at,action=action,step=step,
        point=data.points[action=="accept" and step.from or step.to],
        uncertain=at==1 and not s.historyKnown and s.completed[2841]==nil}
end

function H.Sequence(s)
    local bag=Q.HandbookData.bag
    local faction=s.faction
    -- The accepted faction-specific quest is stronger evidence than a race rule.
    if s.quests[79007] or s.completed[79007] then faction="Horde"
    elseif s.quests[79008] or s.completed[79008] then faction="Alliance" end
    if not bag.start[faction] then return nil end
    local start=faction=="Horde" and "barrens" or "westfall"
    local opposite=faction=="Horde" and "westfall" or "barrens"
    local list={{id=bag.start[faction],name="... and that note you found",ruName="...та записка, которую вы нашли",from=start,to=opposite,
        ru="Ищи обгоревшие останки: в Степях — у сгоревшей башни, в Западном Крае — у разбитой повозки.",
        en="Find the burned remains: by the burned tower in the Barrens, or the wrecked cart in Westfall."}}
    for _,step in ipairs(bag.quests) do
        local row=U.Copy(step); if row.from=="opposite" then row.from=opposite end
        list[#list+1]=row
    end
    return list
end

function H.Progress(s,guideID,route)
    if guideID=="undercity" then return Q.Undercity.Current(s,route) end
    if guideID=="timbermaw" then return H.TimbermawProgress(s,route) end
    if guideID=="gnomeregan_teleport" then return H.TeleportProgress(s) end
    local seq=H.Sequence(s)
    if not seq then return {status="faction"} end
    if s.completed[seq[#seq].id] then return {status="done",sequence=seq} end
    -- Resume from the furthest real journal/completion evidence. Never write completion flags.
    local at,action=1,"accept"
    for i=#seq,1,-1 do
        if s.quests[seq[i].id] then at=i; action="turnin"; break end
        if s.completed[seq[i].id] then at=i+1; break end
    end
    if at==1 and action=="accept" and (not U.Number(s.level) or s.level<Q.HandbookData.bag.minLevel) then
        return {status="level",sequence=seq}
    end
    local step=seq[at]
    return {status="next",sequence=seq,index=at,action=action,step=step,
        point=Q.HandbookData.bag.points[action=="accept" and step.from or step.to],
        uncertain=at==1 and action=="accept" and not s.historyKnown and s.completed[step.id]==nil}
end

function H.QuestName(step,s)
    local log=s.quests[step.id]
    local title=log and log.title or U.Call(_G.C_QuestLog and C_QuestLog.GetTitleForQuestID,step.id)
    local fallback=(s.locale or U.Call(_G.GetLocale))=="ruRU" and step.ruName or step.name
    return U.Text(type(title)=="string" and title~="" and title or fallback or step.name)
end

-- Resolve a guide's current actor from reviewed data, never from a saved point
-- or from the currently selected unit. The displayed step must still be current.
function H.NPC(task,knowledge,snapshot)
    if not task or not H.ValidGuide(task.guideID) or not snapshot then return end
    if task.guideID=="undercity" then return Q.Undercity.NPC(task,knowledge,snapshot) end
    local p=H.Progress(snapshot,task.guideID,not task.guidePreview)
    if p.status~="next" or task.id~=p.step.id or task.guideIndex~=p.index or task.guideAction~=p.action then return end
    if task.guideID=="timbermaw" and task.guideSignature~=p.signature then return end
    local point=p.point
    if not point or point.entity~="Npc" or not U.ID(point.entityID) then return end
    local name=knowledge and knowledge:Read("Npc",point.entityID,"name")
    if name==nil or name=="" then name=point.npcNames and point.npcNames[Q.Locale.Game(snapshot.locale)] end
    if not Q.Automation.TargetMacro(name) then return end
    return {id=point.entityID,name=name}
end

function H.Target(guideID,preview)
    guideID=guideID or Q.state and Q.state.char.activeGuide
    if not H.ValidGuide(guideID) or not Q.snapshot then return end
    if guideID=="undercity" then return Q.Undercity.Target(preview) end
    local p=H.Progress(Q.snapshot,guideID,not preview and Q.state and Q.state.char.activeGuide==guideID)
    if p.status~="next" then return end
    if guideID=="timbermaw" then
        return {id=p.step.id,action="waypoint",guideID=guideID,title=H.QuestName(p.step,Q.snapshot),
            location=p.point,confidence="published",source=Q.HandbookData.timbermaw.source,
            instruction=H.TimbermawInstruction(p,Q.snapshot),guideIndex=p.index,guideCount=2,guideAction=p.action,
            guideSignature=p.signature,guidePreview=preview==true,uncertain=p.uncertain,repStatus=H.TimbermawStatus(p)}
    end
    local instruction
    if guideID=="gnomeregan_teleport" then
        instruction=p.action=="accept" and p.step.acceptRU and H.Text(p.step.acceptRU,p.step.acceptEN) or H.Text(p.step.ru,p.step.en)
    elseif p.action=="accept" then
        instruction=H.Text("Возьми задание у объекта. ","Accept the quest from the object. ")
        if p.index==1 then instruction=instruction .. H.Text(p.step.ru,p.step.en)
        else instruction=instruction .. H.Text("Не уходи после сдачи: здесь начинается следующий этап.","Stay after the turn-in: the next quest starts here.") end
    else instruction=H.Text(p.step.ru,p.step.en) end
    local data=guideID=="gnomeregan_teleport" and Q.HandbookData.gnomeregan or Q.HandbookData.bag
    return {id=p.step.id,action="waypoint",guideID=guideID,title=H.QuestName(p.step,Q.snapshot),
        location=p.point,confidence="published",source=data.source,
        instruction=instruction,guideIndex=p.index,guideCount=#p.sequence,guideAction=p.action,uncertain=p.uncertain}
end

function H.Start(guideID)
    guideID=guideID or "sleeping_bag"
    if not H.ValidGuide(guideID) or not Q.state or not Q.snapshot or H.Progress(Q.snapshot,guideID).status~="next" then return false end
    if guideID=="timbermaw" then
        Q.state.char.timbermawCamp,Q.state.char.timbermawGoal=H.TimbermawOptions(Q.snapshot)
        Q.state.char.timbermawActiveCamp=Q.state.char.timbermawCamp
        Q.state.char.timbermawActiveGoal=Q.state.char.timbermawGoal
    end
    if guideID=="undercity" then Q.state.char.undercityActiveMode=Q.Undercity.Mode(false) end
    Q.Activity:Activate("leveling")
    Q.state.char.waypoint=nil;Q.state.char.waypointReturn=nil; Q.state.char.activeGuide=guideID
    Q.state.char.journey=nil; Q.journeyPlan=nil
    if Q.Map then Q.Map.selected=nil end
    if Q.UI then Q.UI:SetTrackerVisible(true); Q.UI:Refresh() end
    if Q.RequestPlan then Q:RequestPlan("handbook") end
    return true
end

function H.Reconcile(s)
    local guideID=Q.state.char.activeGuide
    if H.ValidGuide(guideID) and H.Progress(s,guideID,true).status=="done" then
        Q.state.char.activeGuide=nil
    end
    local selected=Q.Map and Q.Map.selected
    if selected and H.ValidGuide(selected.guideID) then
        local progress=H.Progress(s,selected.guideID,not selected.guidePreview)
        if progress.status~="next" or selected.guideIndex~=progress.index or selected.guideAction~=progress.action
            or selected.guideID=="undercity" and (selected.id~=progress.step.id or selected.guideSignature~=Q.Undercity.Signature(progress))
            or selected.guideID=="timbermaw" and selected.guideSignature~=progress.signature then
            Q.Map.selected=nil -- A preview of a previous stage must not remain a live destination pin.
        end
    end
end

function H.Trainers(profession,s)
    local list={}
    for _,trainer in ipairs(profession.trainers) do
        if not trainer.faction or trainer.faction==s.faction then list[#list+1]=trainer end
    end
    -- Local-zone choices first; do not claim straight-line distance is a world travel route.
    table.sort(list,function(a,b)
        local mapID=s.position and s.position.mapID
        if (a.mapID==mapID)~=(b.mapID==mapID) then return a.mapID==mapID end
        return a.name<b.name
    end)
    return list
end

function H.SourceLabel(source)
    return H.Text("Источник: ","Source: ") .. (source.sourceName or "Wowhead") .. H.Text("; обновлён ","; updated ") .. source.updated
        .. H.Text(". Проверено чтением ",". Read on ") .. (source.reviewed or Q.HandbookData.reviewed)
        .. ". Forever " .. Q.HandbookData.patch
        .. H.Text(". В игре нами не проверено.",". Not verified by us in game.")
end
