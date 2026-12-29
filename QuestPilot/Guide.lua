local _,Q=...
local U,G=Q.Util,{}
Q.Guide=G

-- World objects use model file IDs, not creature display IDs. Provenance and
-- object -> display -> file mapping: docs/OBJECT_PREVIEW.md.
G.ObjectModels={
    [30854]={fileID=190341,ru="Глиняная посуда",en="Pottery"},
    [30855]={fileID=190358,ru="Небольшое святилище",en="Small shrine"},
    [30856]={fileID=190354,ru="Каменная голова",en="Stone head"},
}

local function localized(value,p)
    if type(value)~="table" then return nil end
    local s=value[Q.Locale.Get(p)] or value.enUS
    return type(s)=="string" and U.Text(s) or nil
end

function G.Advice(task,knowledge)
    local row=task and Q.QuestAdvice[task.id]
    local advice=row and row[task.action]
    if not advice then return end
    -- A changed finisher in a newer provider invalidates this inherited hint.
    local fact=knowledge and knowledge:Get(task.id)
    local group=fact and (task.action=="turnin" and fact.finishers or fact.starters)
    if group and (next(group[1] or {}) or next(group[2] or {})) then
        local found=false
        for _,id in ipairs(group[1] or {}) do if id==advice.npcID then found=true end end
        if not found then return end
    end
    return advice
end

function G.NPC(task,knowledge,snapshot)
    if not task or (task.action~="turnin" and task.action~="accept") then return end
    -- Curated journeys can supply reviewed givers missing from QuestieDB.
    local fact=task.journey and Q.Dungeons:Fact(task.id,knowledge) or knowledge:Get(task.id)
    local group=fact and (task.action=="turnin" and fact.finishers or fact.starters)
    local advice=G.Advice(task,knowledge)
    -- Do not guess between several alternative NPCs or an NPC and a world object.
    local id=group and #(group[1] or {})==1 and #(group[2] or {})==0 and group[1][1]
    if not group then id=advice and advice.npcID end
    if not U.ID(id) then return end
    local name=knowledge:Read("Npc",id,"name")
    if advice and advice.npcID==id then
        name=advice.npcName[Q.Locale.Game(snapshot and snapshot.locale)] or name
    end
    if not U.Safe(name) or type(name)~="string" or name=="" then return end
    return {id=id,name=name}
end

function G.Brief(task,snapshot,knowledge,p)
    local out=G.Step(task,snapshot,knowledge,p)
    if task and task.action=="objective" and Q.Walkthroughs and not (snapshot.quests[task.id] or {}).ready then
        local help=Q.Walkthroughs:Instruction(task.id,task.action,snapshot,knowledge)
        if help and (out.unknownMechanic or task.id==96018) then
            out.instruction=help;out.unknownMechanic=false;out.caution=nil
        end
    end
    local log=task and task.action=="objective" and snapshot.quests[task.id]
    if out.unknownMechanic and not out.instructionSource and log and #(log.objectives or {})==1 then
        local o=log.objectives[1]
        if not o.finished and type(o.text)=="string" then
            local name=U.Text(o.text:gsub(":?%s*%d+%s*/%s*%d+%s*$",""))
            if name~="" then
                if o.type=="item" then out.instruction=Q.Handbook.Text("Собери: ","Collect: ") .. name .. "."
                elseif o.type=="monster" then out.instruction=Q.Handbook.Text("Победи: ","Defeat: ") .. name .. "." end
            end
        end
    end
    if task and task.journey and task.instruction then
        out.instruction=task.instruction; out.unknownMechanic=false; out.caution=nil
    end
    local step=task and Q.DungeonSteps[task.id]
    if task and task.indoor and task.action=="objective" and not task.needsSupplies and not task.objectivesCollected
        and step and step.briefObjective then
        out.instruction=Q.Handbook.Text(step.briefObjective.ru,step.briefObjective.en)
    end
    return out
end

-- Presentation only: keep the planner's unfinished-objective strings unchanged.
function G.ObjectiveRows(task,snapshot)
    local rows,done={},0
    local log=task and (task.action=="objective" or task.action=="turnin") and snapshot.quests[task.id]
    for index,o in ipairs(log and log.objectives or {}) do
        local caption=U.Text(o.text or "")
        if caption~="" then
            if U.Number(o.numFulfilled) and U.Number(o.numRequired) and o.numRequired>0 then
                local count=o.numFulfilled .. "/" .. o.numRequired
                if caption:find("%d+%s*/%s*%d+") then caption=caption:gsub("%d+%s*/%s*%d+",count,1)
                else caption=caption .. "  " .. count end
            end
            rows[#rows+1]={text=caption,finished=o.finished==true,index=index}
            if o.finished==true then done=done+1 end
        end
    end
    table.sort(rows,function(a,b)
        if a.finished~=b.finished then return not a.finished end
        return a.index<b.index
    end)
    return rows,done
end

-- A target button is offered only for a confirmed unfinished quest target.
-- A spawn point alone is not proof; nameplates and buttons share the same facts.
function G.ActionNPC(task,knowledge,snapshot,p)
    if not task or task.fromBag or task.viaHearth or task.needsSupplies or task.objectivesCollected then return end
    if task.catalogKey then return Q.EquipmentCatalog.Actor(task,knowledge,snapshot) end
    if task.dungeonBiS then return Q.DungeonBiS.Actor(task,knowledge,snapshot) end
    if task.farmID then return Q.Farming.Actor(task,knowledge,snapshot) end
    if task.guideID then return Q.Handbook.NPC(task,knowledge,snapshot) end
    local hyjalActor=Q.Hyjal and Q.Hyjal.Actor(task,knowledge,snapshot)
    if hyjalActor then return hyjalActor end
    local rewardActor=Q.BiSRewards and Q.BiSRewards.Actor(task,knowledge,snapshot)
    if rewardActor then return rewardActor end
    local vendor=Q.Walkthroughs and Q.Walkthroughs:VendorActor(task,knowledge,snapshot)
    if vendor then return vendor end
    if task.action~="objective" then return G.NPC(task,knowledge,snapshot) end
    local log=snapshot.quests[task.id]
    if not log or log.ready or log.failed then return end
    local targets=Q.Nameplates.Targets(knowledge,snapshot,p,task)
    local point=task.location
    local selected=point and point.entity=="Npc" and point.entityID
    local id,count=nil,0
    for npc,row in pairs(targets) do
        if row.questID==task.id then
            count=count+1; id=npc
        end
    end
    -- With several possibilities, only the actual route target is unambiguous.
    if not selected then
        if count~=1 then return end
    elseif not targets[selected] or targets[selected].questID~=task.id then return
    else id=selected end
    if not U.ID(id) then return end
    local name=knowledge:Read("Npc",id,"name")
    if not Q.Automation.TargetMacro(name) then return end
    return {id=id,name=name}
end

function G.WowheadURL(kind,id)
    if not ({quest=true,npc=true,item=true,object=true,spell=true})[kind] or not U.ID(id) then return end
    return "https://www.wowhead.com/forever/" .. kind .. "=" .. id
end

-- Read-only visual choices. Unlike the targeting macro, a preview can show
-- several verified alternatives without selecting one as the route's goal.
function G.PreviewNPCs(task,knowledge,snapshot,p)
    if task and task.catalogKey then
        local npc=Q.EquipmentCatalog.Actor(task,knowledge,snapshot);return npc and {npc} or {}
    end
    local mage=Q.Mage and Q.Mage:Targets(task,knowledge,snapshot)
    if mage then
        local out={};for _,row in ipairs(mage) do if row.kind=="Npc" then out[#out+1]=row end end
        return out
    end
    local hyjalActor=Q.Hyjal and Q.Hyjal.Actor(task,knowledge,snapshot)
    if hyjalActor then return {hyjalActor} end
    if task and task.dungeonBiS then
        local npc=Q.DungeonBiS.Actor(task,knowledge,snapshot);return npc and {npc} or {}
    end
    if task and task.farmID then return Q.Farming.PreviewNPCs(task,knowledge,snapshot) end
    if task and task.guideID then
        local npc=Q.Handbook.NPC(task,knowledge,snapshot)
        if not npc then return {} end
        npc.role=Q.Handbook.Text(task.guideAction=="accept" and "Поговори и возьми задание"
            or task.guideAction=="turnin" and "Поговори и сдай задание" or "Собеседник текущего этапа — см. инструкцию",
            task.guideAction=="accept" and "Talk to accept the quest"
            or task.guideAction=="turnin" and "Talk to turn in the quest" or "Current step's NPC — see the instructions")
        if task.guideID=="timbermaw" and task.guideAction=="objective" then
            npc.role=Q.Handbook.Text("Убивай и обыскивай — репутация Древобрюхов","Kill and loot — Timbermaw reputation")
        end
        if task.guideID=="undercity" and task.guideAction=="objective" then
            npc.role=Q.Handbook.Text("Цель незавершённого этапа задания","Target of the unfinished quest step")
        end
        if task.guideID=="undercity" and task.undercityItemStage=="drop" then
            npc.role=Q.Handbook.Text("Источник предмета начала задания — убей и обыщи","Quest-starting item source — kill and loot")
        end
        return {npc}
    end
    local out,seen={},{}
    if not task or not U.ID(task.id) or task.fromBag or task.viaHearth or task.needsSupplies
        or task.objectivesCollected or task.forecast or task.dungeonEntry or task.dungeonChecklist then return out end
    local function add(id,role,knownName)
        if not U.ID(id) or seen[id] or #out>=50 then return end
        seen[id]=true
        local name=knownName or knowledge:Read("Npc",id,"name")
        if not U.Safe(name) or type(name)~="string" or name=="" then name="NPC #" .. id end
        out[#out+1]={id=id,name=name,role=role}
    end
    if task.action=="accept" or task.action=="turnin" then
        local npc=G.NPC(task,knowledge,snapshot)
        local role=Q.Handbook.Text(task.action=="accept" and "Поговори и возьми задание" or "Поговори и сдай задание",
            task.action=="accept" and "Talk to accept the quest" or "Talk to turn in the quest")
        local fact=knowledge:Get(task.id)
        local group=fact and (task.action=="accept" and fact.starters or fact.finishers)
        local point=task.location
        if point and point.entity=="Npc" then
            for _,id in ipairs(group and group[1] or {}) do if point.entityID==id then add(id,role) end end
        end
        if npc then add(npc.id,role);for _,row in ipairs(out) do if row.id==npc.id then row.name=npc.name end end end
        for _,id in ipairs(group and group[1] or {}) do add(id,role) end
    elseif task.action=="objective" then
        local log=snapshot.quests[task.id]
        if not log or log.ready or log.failed then return out end
        local vendor=Q.Walkthroughs and Q.Walkthroughs:VendorActor(task,knowledge,snapshot)
        if vendor then add(vendor.id,vendor.role,vendor.name) end
        local rewardActor=Q.BiSRewards and Q.BiSRewards.Actor(task,knowledge,snapshot)
        if rewardActor then add(rewardActor.id,rewardActor.role,rewardActor.name) end
        local targets=Q.Nameplates.Targets(knowledge,snapshot,p,task)
        local function target(id)
            local row=targets[id]
            if row and row.questID==task.id then
                add(id,row.action=="objective" and Q.Handbook.Text("Цель задания — действие указано в карточке","Quest target — see the action on the card")
                    or row.caption or Q.Handbook.Text("Цель задания","Quest target"))
            end
        end
        local point=task.location
        if point and point.entity=="Npc" and U.ID(point.entityID) then target(point.entityID) end
        for _,id in ipairs(U.Keys(targets)) do target(id) end
        local step=Q.DungeonSteps[task.id]
        if task.indoor and step and step.previewNPCs then
            for _,id in ipairs(step.previewNPCs) do add(id,Q.Handbook.Text("Сопровождай и защищай","Escort and protect")) end
        end
    end
    return out
end

-- Include world-object sources of outstanding items, plus a clearly labelled
-- inventory icon for items without an object source. Keep NPC-only callers intact.
function G.PreviewTargets(task,knowledge,snapshot,p)
    if task and task.catalogKey then return G.PreviewNPCs(task,knowledge,snapshot,p) end
    local mage=Q.Mage and Q.Mage:Targets(task,knowledge,snapshot)
    if mage then return mage end
    local out=G.PreviewNPCs(task,knowledge,snapshot,p)
    if not task or task.farmID or task.dungeonBiS or not U.ID(task.id) or task.fromBag or task.viaHearth or task.needsSupplies
        or task.objectivesCollected or task.forecast or task.dungeonEntry or task.dungeonChecklist then return out end
    local fact=knowledge:Get(task.id)
    if not fact then return out end
    local seen={}
    local function add(kind,id,itemID,role)
        if not U.ID(id) then return end
        if seen[kind..id] then
            seen[kind..id].itemID=seen[kind..id].itemID or itemID
            return
        end
        if #out>=50 then return end
        local name=knowledge:Read(kind,id,"name")
        if not U.Safe(name) or type(name)~="string" or name=="" then name=kind.." #"..id end
        local model=kind=="Object" and G.ObjectModels[id]
        if model then role=role.."\n"..Q.Handbook.Text(model.ru,model.en) end
        out[#out+1]={kind=kind,id=id,name=name,itemID=itemID,role=role,modelFileID=model and model.fileID}
        seen[kind..id]=out[#out]
    end
    if task.action=="accept" or task.action=="turnin" then
        local group=task.action=="accept" and fact.starters or fact.finishers
        for i,id in ipairs(group and group[2] or {}) do
            if i>40 then break end
            add("Object",id,nil,Q.Handbook.Text("Объект — взаимодействуй для задания","Quest object — interact with it"))
        end
    elseif task.action=="objective" then
        local log=snapshot.quests[task.id]
        if not log or log.ready or log.failed then return out end
        for group=2,3 do
            local rows=fact.targets and fact.targets[group] or {}
            for i,row in ipairs(rows) do
                if i>40 then break end
                local done,uncertain=knowledge:TargetState(log,group,row,rows,task.id)
                if U.ID(row[1]) and done==false and not uncertain then
                    if group==2 then
                        add("Object",row[1],nil,Q.Handbook.Text("Объект в мире — взаимодействуй","World object — interact with it"))
                    else
                        local found=false
                        for j,id in ipairs(knowledge:Read("Item",row[1],"objectDrops") or {}) do
                            if j>80 then break end
                            if U.ID(id) then
                                found=true
                                add("Object",id,row[1],Q.Handbook.Text("Предмет в мире — собери кликом","World object — click to collect"))
                            end
                        end
                        if not found then add("Item",row[1],row[1],Q.Handbook.Text("Нужный предмет — иконка в сумке","Required item — inventory icon")) end
                    end
                end
            end
        end
    end
    local point=task.location
    if point and (point.entity=="Npc" or point.entity=="Object") then
        for i,row in ipairs(out) do
            if (row.kind or "Npc")==point.entity and row.id==point.entityID then
                table.remove(out,i);table.insert(out,1,row);break
            end
        end
    end
    return out
end

-- Use the displayed entity's spawn records, never the generic quest waypoint.
function G.PreviewDestination(task,npcID,knowledge,snapshot,p,preferred,kind)
    kind=kind or "Npc"
    if task and task.farmID then return Q.Farming.PreviewDestination(task,npcID,knowledge,snapshot,preferred) end
    local chosen
    for _,row in ipairs(G.PreviewTargets(task,knowledge,snapshot,p)) do
        if row.id==npcID and (row.kind or "Npc")==kind then chosen=row;break end
    end
    if not chosen then return nil,"stale" end
    if task.catalogKey and U.Location(chosen.location) then
        local point=chosen.location
        if preferred and (not U.Location(preferred) or preferred.mapID~=point.mapID or preferred.x~=point.x or preferred.y~=point.y) then return nil,"stale" end
        return {id=task.id,action=task.action,title=chosen.name,location=U.Copy(point),confidence="published",previewNPC=npcID,
            catalogKey=task.catalogKey,catalogCategory=task.catalogCategory,catalogSection=task.catalogSection}
    end
    if task.guideID and task.guideID~="undercity" then
        local current=Q.Handbook.Target(task.guideID,task.guidePreview)
        if not current then return nil,"stale" end
        local result=U.Copy(current);result.title=chosen.name;result.previewNPC=npcID
        return result
    end
    if kind=="Item" then return nil,"item" end
    if task.indoor or task.classDungeon then return nil,"indoor" end
    local vendor=Q.Walkthroughs and Q.Walkthroughs:VendorCurrent(task.id,snapshot,knowledge)
    if kind=="Npc" and vendor and vendor.location.entityID==npcID then
        return {id=task.id,action=task.action,title=chosen.name,location=U.Copy(vendor.location),
            instruction=vendor.instruction,confidence=vendor.location.confidence,previewNPC=npcID}
    end
    local points=knowledge:Spawns(kind,npcID)
    table.sort(points,function(a,b)
        if a.mapID~=b.mapID then return a.mapID<b.mapID end
        if a.x~=b.x then return a.x<b.x end
        return a.y<b.y
    end)
    local best,cost,known
    for _,point in ipairs(points) do
        if U.Location(point) then
            if preferred then
                if U.Location(preferred) and point.mapID==preferred.mapID and point.x==preferred.x and point.y==preferred.y then best=point;break end
            else
                local c,quality=Q.Navigation.Cost(snapshot.position,point,true)
                local comparable=quality~="unknown"
                if not best or comparable and not known or comparable==known and c<cost then best,cost,known=point,c,comparable end
            end
        end
    end
    if not best then return nil,"location" end
    local result={id=task.id,action=task.action,title=chosen.name,location=U.Copy(best),confidence=best.confidence or "transferred",
        previewNPC=kind=="Npc" and npcID or nil,previewObject=kind=="Object" and npcID or nil,
        catalogKey=task.catalogKey,catalogCategory=task.catalogCategory,catalogSection=task.catalogSection}
    if task.guideID=="undercity" then
        for _,key in ipairs({"guideID","guideIndex","guideAction","guideSignature","guidePreview"}) do result[key]=task[key] end
    end
    return result
end

function G.RefreshPreviewDestination(preview,current,knowledge,snapshot,p)
    if preview and preview.previewFarmID then return Q.Farming.RefreshPreviewDestination(preview,current,knowledge,snapshot) end
    if preview and preview.catalogKey then
        current=Q.EquipmentUI and Q.EquipmentUI:Task()
        if not current or preview.catalogKey~=current.catalogKey or preview.catalogCategory~=current.catalogCategory
            or preview.catalogSection~=current.catalogSection then return end
    end
    if preview and preview.guideID then
        current=Q.Handbook.Target(preview.guideID,preview.guidePreview)
        if not current or preview.guideIndex~=current.guideIndex or preview.guideAction~=current.guideAction then return end
        if (preview.guideID=="timbermaw" or preview.guideID=="undercity") and preview.guideSignature~=current.guideSignature then return end
    end
    if not current or not preview or preview.id~=current.id or preview.action~=current.action
        or not U.ID(preview.previewNPC or preview.previewObject) or not U.Location(preview.location) then return end
    return G.PreviewDestination(current,preview.previewNPC or preview.previewObject,knowledge,snapshot,p,preview.location,
        preview.previewObject and "Object" or "Npc")
end

function G.PreviewDetails(task,npcID,knowledge,snapshot,kind)
    kind=kind or "Npc"
    if task and task.farmID then return Q.Farming.PreviewDetails(task,npcID,knowledge) end
    local out={loot={}}
    if not U.ID(npcID) then return out end
    local low,high
    if kind=="Npc" then low,high=knowledge:Read("Npc",npcID,"minLevel"),knowledge:Read("Npc",npcID,"maxLevel") end
    local function level(n) return U.ID(n) and n<=255 end
    if level(low) and level(high) and low<=high then out.minLevel=low;out.maxLevel=high end
    -- Only this quest's item requirements, joined to this exact NPC's drop list.
    local log=task and task.action=="objective" and snapshot.quests[task.id]
    if not log or log.failed then return out end
    local fact=knowledge:Get(task.id)
    local items=fact and fact.targets and fact.targets[3] or {}
    local seen={}
    for i,row in ipairs(items) do
        if i>40 then break end
        local itemID=row[1]
        if U.ID(itemID) and not seen[itemID] then
            local source=kind=="Item" and itemID==npcID
            for j,id in ipairs(kind~="Item" and knowledge:Read("Item",itemID,kind=="Object" and "objectDrops" or "npcDrops") or {}) do
                if j>80 then break end
                if id==npcID then source=true;break end
            end
            if source then
                seen[itemID]=true
                local o=Q.Nameplates.BoundObjective(knowledge,log,3,row,items)
                local name=knowledge:Read("Item",itemID,"name")
                if o and U.Safe(o.text) and type(o.text)=="string" and o.text~="" then
                    local stem=o.text:gsub(":? *%d+ */ *%d+ *$","")
                    if stem~="" then name=stem end
                end
                if not U.Safe(name) or type(name)~="string" or name=="" then name=Q.Handbook.Text("Предмет #","Item #") .. itemID end
                local entry={id=itemID,name=name,finished=o and o.finished==true or false}
                if o and U.Number(o.numFulfilled) and U.ID(o.numRequired) and o.numRequired<=99999
                    and o.numFulfilled>=0 and o.numFulfilled<=o.numRequired and o.numFulfilled==math.floor(o.numFulfilled) then
                    entry.count=o.numFulfilled;entry.required=o.numRequired
                end
                out.loot[#out.loot+1]=entry
            end
        end
    end
    return out
end

function G.SingleObjective(fact,log)
    if not fact or not fact.objectiveType or not log or log.ready then return false end
    local found
    for _,o in ipairs(log.objectives or {}) do
        if o.type==fact.objectiveType then
            if found then return false end
            found=o
        end
    end
    return found~=nil and found.finished==false
end

-- Reviewed notes explain actions; generic provider relationships identify only
-- targets/sources. NPC credit may mean dialogue, emotes or theft, not combat.
function G.ObjectiveInstruction(task,log,knowledge,p)
    if task.action~="objective" or not log or log.ready or not knowledge.TargetState then return end
    local fact=knowledge:Get(task.id)
    if not fact then return end
    local actors,note=knowledge:ClassObjectives(task.id,log)
    for _,actor in ipairs(actors or {}) do
        if not actor.objective.finished then
            local words=note.text or Q.PaladinActionText[note.action]
            return Q.Handbook.Text(words.ru,words.en),"QuestieDB 1.1.11 Forever / reviewed class mechanics"
        end
    end
    local taming=knowledge:TamingObjective(task.id,log)
    if taming and not taming.finished then
        return Q.Handbook.Text("Примени предмет задания к нужному зверю и приручи его. Затем вернись к учителю.",
            "Use the quest item on the required beast and tame it. Then return to the trainer."),fact.source
    end
    local point=task.location
    local note=Q.QuestInstructions and Q.QuestInstructions[task.id]
    local lines,usedNote,partial={},false,false
    local function contains(ids,id)
        for _,value in ipairs(ids or {}) do if value==id then return true end end
        return false
    end
    local function name(entity,id)
        local value=knowledge:Read(entity,id,"name")
        if type(value)=="string" and value~="" then return U.Text(value) end
    end
    local function words(ru,en) return Q.Locale.Text(ru,en,p) end
    for group=1,3 do
        local rows=(fact.targets or {})[group] or {}
        for _,row in ipairs(rows) do
            local done,uncertain=knowledge:TargetState(log,group,row,rows,task.id)
            if done==false and not uncertain then
                local help=note and note.targets and note.targets[group] and note.targets[group][row[1]]
                local drops=group==3 and knowledge:Read("Item",row[1],"npcDrops")
                local reviewed=help and contains(drops,help.npcID)
                if reviewed and (not point or not point.entityID or point.entity=="Npc" and point.entityID==help.npcID) then
                    local text=localized(help.text,p)
                    if text then lines[#lines+1]=text; usedNote=true end
                elseif point and U.ID(point.entityID) and (point.entity=="Npc" or point.entity=="Object") then
                    local source=name(point.entity,point.entityID)
                    local target=name(({"Npc","Object","Item"})[group],row[1])
                    local direct=(group==1 and point.entity=="Npc" or group==2 and point.entity=="Object") and row[1]==point.entityID
                    local loot=group==3 and contains(knowledge:Read("Item",row[1],point.entity=="Npc" and "npcDrops" or "objectDrops"),point.entityID)
                    if source and target and (direct or loot) then
                        if loot then
                            lines[#lines+1]=words("Нужен предмет: ","Obtain: ") .. target .. "." .. words(" Источник: "," Source: ") .. source .. "."
                        else
                            lines[#lines+1]=words("Цель задания: ","Quest target: ") .. source .. "."
                        end
                        partial=true
                    end
                end
            end
        end
    end
    if #lines>0 then
        local source=usedNote and (note.source .. (note.landmarkSource and ("\n" .. note.landmarkSource) or "")) or fact.source
        return table.concat(lines,"\n"),source,partial or nil
    end
end

function G.Step(task,snapshot,knowledge,p)
    if not task then return {title=Q.L.noPlan,instruction=Q.L.chooseGoal,objectives={},destination="",why=""} end
    if task.guideID=="undercity" then
        local current=U.Copy(task);current.guideID=nil
        local out=G.Step(current,snapshot,knowledge,p)
        if task.instruction then out.instruction=task.instruction end
        if task.undercityXPNote then out.instruction=(out.instruction or "").."\n\n"..task.undercityXPNote end
        out.why=task.repStatus;return out
    end
    if task.farmID and Q.Farming then return Q.Farming.Step(task,snapshot) end
    if task.dungeonEntry or task.dungeonChecklist then
        return {title=task.title,instruction=task.instruction,objectives={},why="",
            destination=U.Location(task.location) and (Q.Map:Name(task.location.mapID) .. string.format(" %.1f, %.1f",task.location.x*100,task.location.y*100))
                or task.destination or Q.L.noLocation}
    end
    if Q.Handbook.ValidGuide(task.guideID) then
        local H,point=Q.Handbook,task.location
        if task.guideID=="timbermaw" then
            local objectives={}
            local log=snapshot.quests[task.id]
            for _,o in ipairs(log and log.objectives or {}) do
                if not o.finished then objectives[#objectives+1]=U.Text(o.text) end
            end
            return {title=U.Text(task.title),objectives=objectives,instruction=task.instruction,
                destination=Q.Map:Name(point.mapID) .. string.format(" %.1f, %.1f",point.x*100,point.y*100),
                why=task.repStatus,caution=H.Text("Не убивай Древобрюхов в туннеле. Для мирного прохода достаточно «Неприязни».",
                    "Do not kill Timbermaw furbolgs in the tunnel. Unfriendly is enough for peaceful passage.")
                    .. (task.uncertain and H.Text(" История заданий ещё не получена: проверь доступность у NPC."," Quest history unavailable: check with the NPC.") or "")}
        end
        local teleport=task.guideID=="gnomeregan_teleport"
        return {title=U.Text(task.title),objectives={},instruction=task.instruction,
            destination=Q.Map:Name(point.mapID) .. string.format(" %.1f, %.1f",point.x*100,point.y*100),
            why=(teleport and H.Text("Доступ к телепорту в Гномреган. Этап ","Gnomeregan teleporter access. Stage ")
                or H.Text("Твой отдельный маршрут к спальному мешку. Этап ","Your sleeping-bag trip. Stage ")) .. task.guideIndex .. " / " .. (task.guideCount or 6),
            caution=task.uncertain and (teleport and H.Text("История неизвестна: проверь начало у Ногга.","History unknown: check the start with Nogg.")
                    or H.Text("История неизвестна: проверь начало у объекта.","History unknown: check the start with the object."))
                or (teleport and H.Text("К Скути можно добраться кораблём Кабестан — Пиратская Бухта.","Reach Scooty by taking the Ratchet–Booty Bay boat.")
                    or H.Text("По данным Wowhead; путь не проверен в игре. Направление по прямой.","Published on Wowhead; not tested in game. Straight-line direction."))}
    end
    if task.action=="waypoint" then
        local point=task.location
        return {title=U.Text(task.title),action="waypoint",objectives={},instruction=Q.L[task.questID and "wayPickupInstruction" or "wayInstruction"],
            destination=Q.Map:Name(point.mapID) .. string.format("  %.1f, %.1f",point.x*100,point.y*100),
            why=task.pickupConflict and Q.L.dungeonPickupConflict or Q.L.wayWhy,caution=Q.L.straight}
    end
    local f=knowledge:Get(task.id)
    local log=snapshot.quests[task.id]
    local data=f and f.guidance and f.guidance[task.action]
    -- Authored single-target instructions must not outlive that target's progress.
    if task.action=="objective" and not G.SingleObjective(f,log) then data=nil end
    local out={title=U.Text(task.journey and task.title or knowledge:Name(task.id,snapshot)),objectives={},action=task.action}
    out.instruction=localized(data and data.text,p)
    out.destination=localized(data and data.destination,p) or task.journey and task.destination
    local note=Q.Knowledge.InstructionNote(knowledge,task.id)
    local help
    if not out.instruction and note and log and (task.action=="objective" or task.action=="turnin" and not note.ritual) then
        help=localized(note.text,p); out.instruction=help; out.instructionSource=note.source
        if note.ritual and Q.Knowledge.RitualComplete(knowledge,task.id,log) then
            local name=knowledge:Read("Npc",note.finisher,"name")
            out.instruction=name and string.format(Q.L.turninNPC,U.Text(name)) or Q.L.doTurnin
        end
    end
    if task.action=="objective" then
        if not out.instruction then out.instruction,out.instructionSource,out.unknownMechanic=G.ObjectiveInstruction(task,log,knowledge,p) end
        for _,o in ipairs(log and log.objectives or {}) do
            if not o.finished then
                local line=U.Text(o.text or "")
                local a,b=o.numFulfilled,o.numRequired
                if U.Number(a) and U.Number(b) and b>0 then
                    if not line:find("%d+%s*/%s*%d+") then line=line .. "  " .. a .. "/" .. b end
                    line=line .. "  (" .. Q.L.left .. " " .. math.max(0,b-a) .. ")"
                end
                if line~="" then out.objectives[#out.objectives+1]=line end
            end
        end
        if not out.instruction then
            local o=log and log.objectives and log.objectives[1]
            local single=log and #(log.objectives or {})==1
            out.instruction=Q.L[single and o.type=="monster" and "doMonster" or single and o.type=="item" and "doItem"
                or single and o.type=="object" and "doObject" or "doObjectives"]
            out.unknownMechanic=true
        end
        if #out.objectives==0 and not help and not (task.journey and task.objectivesCollected) then out.objectives[1]=Q.L.noObjectiveText end
    else
        out.instruction=out.instruction or Q.L[task.action=="turnin" and "doTurnin" or "doAccept"]
        if not out.destination then
            local group=f and (task.action=="turnin" and f.finishers or f.starters)
            for i,entity in ipairs({"Npc","Object"}) do
                for _,id in ipairs(group and group[i] or {}) do
                    local name=knowledge:Read(entity,id,"name")
                    if type(name)=="string" and name~="" then out.destination=U.Text(name); break end
                end
                if out.destination then break end
            end
        end
    end
    local point=task.location
    if U.Location(point) then
        local coordinates=Q.Map:Name(point.mapID) .. string.format("  %.1f, %.1f",point.x*100,point.y*100)
        out.destination=(out.destination and (out.destination .. "\n") or "") .. coordinates
    elseif not (task.journey and task.indoor and out.destination) then
        out.destination=(out.destination and (out.destination .. "\n") or "") .. Q.L.noLocation
    end
    out.why=p.pinned==task.id and Q.L.chosenGoal or task.reason=="nearby" and Q.L.nearbyReason
        or task.reason=="unlock" and Q.L.unlock or task.reason=="outing" and Q.L.outing or Q.L.travelReason
    if task.reason=="nearby" and p.pinned~=task.id and task.cluster and task.cluster[1] then
        out.why=Q.L.alsoNearby .. " «" .. U.Text(knowledge:Name(task.cluster[1],snapshot)) .. "»."
    end
    out.caution=task.action=="objective" and out.unknownMechanic and Q.L.mechanicUnknown or nil
    if not U.Location(point) then out.why=task.journey and task.indoor and Q.L.dungeonInInstance or Q.L.missingNavigation end
    local npc=G.NPC(task,knowledge,snapshot)
    if npc and not data and not help then
        out.instruction=string.format(Q.L[task.action=="turnin" and "turninNPC" or "acceptNPC"],U.Text(npc.name))
    elseif not data and not help and (task.action=="accept" or task.action=="turnin") then
        local fact=task.journey and Q.Dungeons:Fact(task.id,knowledge) or f
        local group=fact and (task.action=="accept" and fact.starters or fact.finishers)
        -- A world-object quest giver is not a character to talk to. Only name a
        -- single unambiguous source; mixed NPC/object/item starters stay generic.
        local objectID=group and #(group[1] or {})==0 and #(group[2] or {})==1 and #(group[3] or {})==0 and group[2][1]
        local objectName=objectID and knowledge:Read("Object",objectID,"name")
        if U.Safe(objectName) and type(objectName)=="string" and objectName~="" then
            out.instruction=Q.Handbook.Text("Нажми правой кнопкой на «","Right-click “")..U.Text(objectName)..
                Q.Handbook.Text(task.action=="accept" and "» в игровом мире и прими задание." or "» в игровом мире и сдай задание.",
                    task.action=="accept" and "” in the world and accept the quest." or "” in the world and turn in the quest.")
        end
    end
    if task.viaHearth then
        out.instruction=Q.L.useHearth .. " «" .. U.Text(task.viaHearth.name) .. "». " .. Q.L.thenStep .. " " .. out.instruction
        out.caution=Q.L.hearthEstimate
    end
    local advice=G.Advice(task,knowledge)
    if advice then
        out.advice=localized(advice.text,p)
        out.adviceSource=advice.sourceURL
        out.adviceStatus=Q.L.adviceInherited
    end
    if task.authored then
        local route=task.authored
        out.why=Q.L.authoredWhy .. " «" .. U.Text(route.name) .. "». " .. Q.L.authoredRecovery
        if p.pinned==task.id then out.why=Q.L.chosenGoal end
        if route.hint and route.hint~="" and not advice then
            out.adviceFull=U.Text(route.hint)
            local chars={}
            for c in route.hint:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                if #chars==300 then chars[#chars+1]="…"; break end
                chars[#chars+1]=c
            end
            out.advice=U.Text(table.concat(chars))
            out.adviceSource=route.source
            out.adviceStatus=Q.L.authoredEnglish
        end
        out.route=string.format(Q.L.authoredStage,U.Text(route.name),route.step,route.total)
        out.caution=Q.L.authoredPartial
    end
    if (task.classGuide or task.reviewedStep) and task.instruction then
        out.instruction=task.instruction; out.instructionSource=task.source
        out.unknownMechanic=false; out.caution=nil
    end
    return out
end

-- One actionable reminder at a time. Dismissals are session-local; water resets
-- on the next confirmed visit, talents on a changed count, repair after fixing.
function G.Preparation(status,memory,level)
    memory.dismissed=memory.dismissed or {}
    if not status.hub then memory.dismissed.water=nil end
    if not status.durability or status.durability>40 then memory.dismissed.repair=nil end
    if status.talents~=memory.lastTalents then memory.dismissed.talents=nil; memory.lastTalents=status.talents end
    local function row(key,text) if not memory.dismissed[key] then return {key=key,text=text} end end
    if status.talents and status.talents>0 then
        local result=row("talents",string.format(Q.L.coachTalents,status.talents)); if result then return result end
    end
    if status.durability and (status.durability<=10 or status.hub and status.durability<=40) then
        local result=row("repair",string.format(Q.L.coachRepair,status.durability)); if result then return result end
    end
    if status.hub and memory.trainerLevel and level>=memory.trainerLevel then
        local result=row("trainer",Q.L.coachTrainer); if result then return result end
    end
    if status.hub and status.mana then return row("water",Q.L.coachWater) end
end
