local _, Q = ...
local U,D=Q.Util,{}
Q.Dungeons=D

-- Reviewed dungeon mechanics affect guidance only. Neither bag counts nor
-- matched objectives fabricate acceptance, readiness or completion.
function D:AdjustTask(task,k,s)
    if Q.Hyjal then Q.Hyjal.AdjustTask(task,k,s) end
    if Q.Walkthroughs then Q.Walkthroughs:AdjustTask(task,k,s) end
    local step=task and Q.DungeonSteps[task.id]
    if not (step and step.reviewedDungeon) then return end
    local function text(words) return Q.Handbook.Text(words.ru,words.en) end
    task.reviewedStep=true
    task.source=(Q.DungeonFactNotes[task.id] or {}).source or task.source
    if task.action=="accept" and not task.fromBag then task.startDungeon=step.startDungeon
    elseif task.indoor and step.startDungeon then task.startDungeon=step.startDungeon end
    local log=s.quests[task.id]
    if task.action~="objective" or not log or log.ready then return end
    local material=step.dungeonItem
    if material then
        local matched,count=nil,0
        for _,o in ipairs(log.objectives or {}) do
            if o.type=="item" and k:TargetMatches(task.id,3,material.itemID,o.text) then matched=o;count=count+1 end
        end
        local carried=U.Number((s.items or {})[material.itemID]) and s.items[material.itemID]>0
        if carried or count==1 and matched.finished==true then
            task.fieldObjective=true;task.indoor=nil;task.destination=nil
            task.location=U.Copy(material.returnLocation)
            task.instruction=text(material.outside)
        else
            task.indoor=true;task.location=nil;task.startDungeon=material.key
            task.destination=Q.L.dungeonInInstance;task.instruction=text(material.inside)
        end
        return
    end
    local missing={}
    for _,item in ipairs(step.preparationItems or {}) do
        if (s.items or {})[item.id]==0 then missing[#missing+1]=text(item) end
    end
    if #missing>0 then
        task.needsSupplies=true
        task.instruction=Q.Handbook.Text("В сумках не хватает: ","Missing from bags: ") .. table.concat(missing,", ") .. ".\n"
            .. text(step.instructions.accept) .. "\n" .. text(step.instructions.objective)
        local dungeon=Q.DungeonCatalog[(Q.DungeonPickups[task.id] or {}).dungeon]
        if not (s.inInstance and dungeon and s.instanceID==dungeon.instanceID) then
            task.fieldObjective=true; task.indoor=nil; task.destination=nil
            task.location=U.Copy(step.preparationLocation)
        end
    elseif step.returnItems and #(log.objectives or {})==#step.returnItems then
        local matched,all={},true
        for _,id in ipairs(step.returnItems) do
            local match,count=nil,0
            for _,o in ipairs(log.objectives or {}) do
                if o.type=="item" and k:TargetMatches(task.id,3,id,o.text) then match=o;count=count+1 end
            end
            if count~=1 or matched[match] or match.finished~=true then all=false
            else matched[match]=true end
        end
        if all then
            task.objectivesCollected=true; task.fieldObjective=true; task.indoor=nil; task.destination=nil
            task.location=Q.Navigation.Nearest(step.points.turnin or {},s.position)
            task.instruction=Q.Handbook.Text("Предметы собраны; вернись для сдачи. ","Items collected; return for turn-in. ")
                .. text(step.instructions.turnin)
        end
    end
    if task.location and task.location.entity=="Npc" then task.destination=k:Read("Npc",task.location.entityID,"name") end
    task.confidence=task.location and task.location.confidence or task.confidence
end

function D:Name(key)
    local d=Q.DungeonCatalog[key]
    return d and (d.name[U.Call(_G.GetLocale)] or d.name.enUS) or "?"
end

function D:QuestIDs(key,knowledge)
    local dungeon=Q.DungeonCatalog[key]
    if not dungeon then return {} end
    if self.cacheKnowledge~=knowledge then self.cache={}; self.cacheKnowledge=knowledge end
    self.cache=self.cache or {}
    local ck=key .. ":" .. knowledge.revision
    if self.cache[ck] then return self.cache[ck] end
    local list,seen={},{}
    local function add(id) if U.ID(id) and not seen[id] then seen[id]=true; list[#list+1]=id end end
    local areas={}
    if dungeon.areaID then areas[#areas+1]=dungeon.areaID end
    for _,area in ipairs(dungeon.areas or {}) do areas[#areas+1]=area end
    local support=knowledge.lib and knowledge.lib.Support
    local zones=support and U.Call(support.Get,"ZoneDB")
    local entry=zones and zones.private and zones.private.dungeons and dungeon.areaID and zones.private.dungeons[dungeon.areaID]
    for _,area in ipairs(entry and entry[2] or {}) do areas[#areas+1]=area end
    for _,area in ipairs(areas) do for _,id in ipairs((knowledge.areaIndex or {})[area] or {}) do add(id) end end
    -- The provider's single zone/sort cannot represent multi-dungeon class
    -- quests, or Forever quests still filed under zone 0 / an outdoor zone.
    for _,id in ipairs((Q.DungeonRoster or {})[key] or {}) do
        if knowledge:Get(id) then add(id) end
    end
    for id,row in pairs(Q.DungeonPickups or {}) do if row.dungeon==key then add(id) end end
    for _,pack in ipairs(Q.packs) do
        for id,f in pairs(pack.quests or {}) do if f.dungeon==key then add(id) end end
    end
    table.sort(list)
    if knowledge.ready then self.cache[ck]=list end
    return list
end

function D:Keys()
    local keys=U.Keys(Q.DungeonCatalog)
    table.sort(keys,function(a,b)
        local x,y=Q.DungeonCatalog[a],Q.DungeonCatalog[b]
        if x.low~=y.low then return (x.low or 100)<(y.low or 100) end
        return a<b
    end)
    return keys
end

-- Classify a pickup by its spawn AREA, even when the provider has no usable
-- indoor coordinates. All known starters must be inside; unknown stays unknown.
function D:EntitiesInside(key,groups,knowledge,targetRows)
    local d=Q.DungeonCatalog[key]
    if not d then return false end
    local areas={}
    if d.areaID then areas[d.areaID]=true end
    for _,area in ipairs(d.areas or {}) do areas[area]=true end
    local support=knowledge.lib and knowledge.lib.Support
    local zones=support and U.Call(support.Get,"ZoneDB")
    local zone=d.areaID and zones and zones.private and zones.private.dungeons and zones.private.dungeons[d.areaID]
    for _,area in ipairs(zone and zone[2] or {}) do areas[area]=true end
    local function spawnInside(entity,eid)
        local found=false
        for area in pairs(knowledge:Read(entity,eid,"spawns") or {}) do
            if not areas[area] then return false end
            found=true
        end
        return found
    end
    local found=false
    for group,entity in ipairs({"Npc","Object","Item"}) do
        for _,value in ipairs(groups and groups[group] or {}) do
            local eid=targetRows and type(value)=="table" and value[1] or value
            if not U.ID(eid) then return false end
            if entity=="Item" then
                local drops=false
                for _,pair in ipairs({{"Npc","npcDrops"},{"Object","objectDrops"}}) do
                    for _,dropID in ipairs(knowledge:Read("Item",eid,pair[2]) or {}) do
                        if not spawnInside(pair[1],dropID) then return false end
                        drops=true
                    end
                end
                if not drops then return false end
            elseif not spawnInside(entity,eid) then return false end
            found=true
        end
    end
    return found
end

function D:StartsInside(key,id,knowledge)
    local fact=self:Fact(id,knowledge)
    return self:EntitiesInside(key,fact and fact.starters,knowledge)
end

function D:TargetsInside(key,id,knowledge)
    local fact=self:Fact(id,knowledge)
    return self:EntitiesInside(key,fact and fact.targets,knowledge,true)
end

-- A quest listed in several dungeons does not belong wholly to whichever
-- list the player opened. Only a complete, uniquely matched journal snapshot
-- can narrow its remaining work to one instance.
function D:AdjustMixedObjective(task,k,s,p)
    local log=task and s.quests[task.id]
    if not log or log.ready or task.action~="objective" or task.classDungeon then return end
    local keys={}
    for key,ids in pairs(Q.DungeonRoster or {}) do
        for _,id in ipairs(ids) do if id==task.id then keys[#keys+1]=key; break end end
    end
    if #keys<2 then return end
    task.fieldObjective=true;task.indoor=nil;task.startDungeon=nil;task.destination=nil
    if U.Location(log.location) or (p.targets or {})[task.id] then return end
    local fact=k:Get(task.id)
    local pending,matched,total,unknown={}, {},0,false
    for group,rows in pairs(fact and fact.targets or {}) do
        local kind=({"monster","object","item"})[group]
        if not kind then unknown=true
        else
            pending[group]={}
            for _,row in ipairs(rows) do
                total=total+1
                local live,count=nil,0
                for _,o in ipairs(log.objectives or {}) do
                    if o.type==kind and k:TargetMatches(task.id,group,row[1],o.text) then live=o;count=count+1 end
                end
                if count~=1 or matched[live] or type(live.finished)~="boolean" then unknown=true
                else
                    matched[live]=true
                    if not live.finished then pending[group][#pending[group]+1]=row end
                end
            end
        end
    end
    if total==0 or total~=#(log.objectives or {}) then unknown=true end
    if not unknown then
        for _,key in ipairs(keys) do
            if self:EntitiesInside(key,pending,k,true) then
                task.indoor=true;task.fieldObjective=nil;task.startDungeon=key;task.location=nil
                task.destination=self:Name(key)
                task.instruction=Q.Handbook.Text("Оставшиеся цели находятся в подземелье: ","The remaining objectives are in: ") .. self:Name(key) .. "."
                return
            end
        end
        local remaining=false
        for _,rows in pairs(pending) do if #rows>0 then remaining=true end end
        if not remaining then
            task.location=Q.Navigation.Nearest(k:Givers(fact.finishers),s.position)
            task.objectivesCollected=true
            task.instruction=Q.Handbook.Text("Предметы собраны; вернись для сдачи. Дождись подтверждения в игре.",
                "Items collected; return for turn-in and wait for the game's confirmation.")
            return
        end
    end
    -- Mixed/unknown stages can also require outdoor side quests. Do not
    -- substitute this list's entrance or coordinates from another instance.
    task.location=nil
    task.instruction=Q.Handbook.Text("Этот квест выполняется в нескольких местах. Проверь оставшиеся цели в журнале и выбери нужную цель вручную; маршрут ко входу появится, когда оставшиеся цели относятся к одному данжу.",
        "This quest spans several locations. Check remaining objectives in your journal and select a target manually; entrance guidance resumes when the remaining objectives belong to one dungeon.")
end

function D:Fact(id,knowledge)
    local fact=knowledge:Get(id)
    local defaults=(Q.DungeonFactFallbacks or {})[id]
    if defaults then
        fact=U.Copy(fact or {id=id,otherRequirements=true})
        for key,value in pairs(defaults) do
            local newerChain=(key=="preAll" or key=="preAny") and (#(fact.preAll or {})>0 or #(fact.preAny or {})>0)
            if not newerChain and (fact[key]==nil or type(fact[key])=="table" and next(fact[key])==nil) then fact[key]=U.Copy(value) end
        end
    end
    local note=Q.DungeonFactNotes[id]
    if note then
        fact=U.Copy(fact or Q.DungeonPickups[id] or {id=id})
        for key,value in pairs(note) do fact[key]=U.Copy(value) end
    end
    if fact then return fact end
    local fallback=Q.DungeonPickups[id]
    if fallback and fallback.name then local out=U.Copy(fallback); out.id=id; return out end
end

function D:RecommendedForFaction(id,knowledge,snapshot)
    -- Actual acceptance/offers take precedence over inherited routing metadata.
    if snapshot.quests[id] or (snapshot.offered or {})[id] then return true end
    local fact=self:Fact(id,knowledge)
    local faction=fact and fact.faction
    if not faction and fact then
        -- Whole Classic faction masks still identify the opposite side even
        -- when a new race ID cannot be checked against the old race bitset.
        if fact.raceMask==77 or fact.raceMask==4294967373 then faction="Alliance"
        elseif fact.raceMask==178 or fact.raceMask==8589934770 then faction="Horde" end
    end
    local note=Q.DungeonRouteNotes and Q.DungeonRouteNotes[id]
    local starters=fact and fact.starters
    if not faction and note and starters and #(starters[1] or {})==1 and starters[1][1]==note.npcID
        and #(starters[2] or {})==0 and #(starters[3] or {})==0 then faction=note.pickupFaction end
    return not faction or faction==snapshot.faction
end

-- Only a live accepted quest or confirmed turn-in selects an alternative.
-- This is route selection, not a fabricated completion flag or a DB override.
function D:ChosenAlternative(id,snapshot)
    if snapshot.quests[id] or snapshot.completed[id] or (snapshot.offered or {})[id] then return end
    local step=Q.DungeonSteps[id]
    for _,other in ipairs(step and step.alternatives or {}) do
        if other~=id and snapshot.completed[other] then return other end
    end
    for _,other in ipairs(step and step.alternatives or {}) do
        local log=snapshot.quests[other]
        if other~=id and log and not log.failed then return other end
    end
end

-- Editorial points only belong to the selected preparation journey. They never
-- mutate provider facts or pretend that an indoor landmark has map coordinates.
function D:IsIndoor(id,action,snapshot)
    local step=Q.DungeonSteps[id]
    if not step then return false end
    if step.inside and step.inside[action] then return true end
    local pickup=Q.DungeonPickups[id]
    local dungeon=pickup and Q.DungeonCatalog[pickup.dungeon]
    return not not (step.alsoInside and step.alsoInside[action] and snapshot.inInstance
        and dungeon and dungeon.instanceID and dungeon.instanceID==snapshot.instanceID)
end

function D:Locations(id,action,knowledge,snapshot,p)
    local step=Q.DungeonSteps[id]
    if self:IsIndoor(id,action,snapshot) then return {} end
    local log=snapshot.quests[id]
    if log and U.Location(log.location) and (action=="turnin" and log.ready or action=="objective" and not log.ready) then
        return {log.location}
    end
    if step and step.points and step.points[action] then return U.Copy(step.points[action]) end
    if step and step.textOnly and step.textOnly[action] then return {} end
    local points,ambiguous=knowledge:Locations(id,action,snapshot,p)
    if #points==0 and (action=="accept" or action=="turnin") then
        local fact=self:Fact(id,knowledge)
        if fact then points=knowledge:Givers(action=="accept" and fact.starters or fact.finishers) end
    end
    return points,ambiguous
end

function D:Instruction(id,action,snapshot)
    local step=Q.DungeonSteps[id]
    local text=step and step.instructions and step.instructions[action]
    snapshot=snapshot or Q.snapshot
    if snapshot and self:IsIndoor(id,action,snapshot) and step.indoorInstructions and step.indoorInstructions[action] then
        text=step.indoorInstructions[action]
    end
    if text then return Q.Handbook.Text(text.ru,text.en) end
end

function D:Pickup(id,knowledge,snapshot,p)
    local fact=self:Fact(id,knowledge)
    local fallback=Q.DungeonPickups[id]
    local status=Q.Availability.Evaluate(id,fact,snapshot,p)
    local alternativeTo=self:ChosenAlternative(id,snapshot)
    local title=snapshot.quests[id] and snapshot.quests[id].title or fact and fact.name or knowledge:Name(id,snapshot)
    local points=self:Locations(id,"accept",knowledge,snapshot,p)
    local location=Q.Navigation.Nearest(points,snapshot.position)
    local names={}
    for group,entity in ipairs({"Npc","Object","Item"}) do
        for _,eid in ipairs(fact and fact.starters and fact.starters[group] or {}) do
            names[#names+1]=knowledge:Read(entity,eid,"name") or (entity .. " #" .. eid)
        end
    end
    local inside=fallback and fallback.inside
    local source=location and location.source or fact and fact.source
    if not location and fallback and U.Location(fallback) then
        location={mapID=fallback.mapID,x=fallback.x,y=fallback.y,confidence=fallback.confidence}
        source=fallback.source
    end
    -- Verified quest metadata alone cannot verify an inherited pickup point.
    local pickupConflict=fallback and fallback.pickupConflict and not (location and location.confidence=="verified") or false
    if #names==0 and fallback and fallback.npc then
        names[1]=knowledge:Read("Npc",fallback.npcID,"name") or fallback.npc
    end
    if inside then location=nil end -- no exact inside pickup point supplied by this fallback
    local where=inside and Q.L.dungeonInInstance or #names>0 and table.concat(names,", ") or Q.L.dungeonNoGiver
    if location then where=where .. " — " .. Q.Map:Name(location.mapID) .. string.format(" %.1f, %.1f",location.x*100,location.y*100) end
    local canGo=(status.status=="candidate" or status.status=="available" or status.status=="unknown")
        and not alternativeTo and not p.excluded[id] and U.Location(location) and self:RecommendedForFaction(id,knowledge,snapshot)
    return {id=id,title=title,status=status,level=fact and fact.minLevel,location=location,where=where,canGo=canGo,
        alternativeTo=alternativeTo,alternativeReason=alternativeTo and Q.Handbook.Text(
            "Выбран другой получатель документов. Этот вариант не нужен для завершения маршрута.",
            "Another recipient has been selected. This option is not required to finish the route."),
        source=source or fallback and fallback.source,confidence=location and location.confidence or fact and fact.confidence,
        inside=inside,fact=fact,pickupConflict=pickupConflict,conflictSource=pickupConflict and fallback.conflictSource}
end

local function relevant(row,snapshot)
    if row.alternativeTo then return false end
    if snapshot.quests[row.id] then return true end
    for _,reason in ipairs(row.status.reasons) do
        if reason.code=="faction" or reason.code=="classGate" or reason.code=="race" then return false end
    end
    return true
end

function D:Pickups(key,knowledge,snapshot,p)
    local rows={}
    for _,id in ipairs(self:QuestIDs(key,knowledge)) do
        local row=self:Pickup(id,knowledge,snapshot,p)
        if self:RecommendedForFaction(id,knowledge,snapshot) and relevant(row,snapshot) then rows[#rows+1]=row end
    end
    return rows
end

function D:Prerequisites(id,knowledge,snapshot,p)
    local rows,seen={},{}
    local function visit(qid,depth)
        if depth>24 or seen[qid] or #rows>=100 then return end
        seen[qid]=true
        local fact=self:Fact(qid,knowledge)
        if not fact then return end
        local requirements=knowledge:Needed(fact,snapshot,p)
        if U.ID(fact.startsWith) and not snapshot.completed[fact.startsWith] and not snapshot.quests[fact.startsWith] then requirements[#requirements+1]=fact.startsWith end
        if U.ID(fact.parent) and not snapshot.quests[fact.parent] then requirements[#requirements+1]=fact.parent end
        for _,needed in ipairs(requirements) do
            local nextID=math.abs(needed)
            visit(nextID,depth+1)
            if nextID~=id and not seen["row" .. nextID] and #rows<100 then
                seen["row" .. nextID]=true
                local row=self:Pickup(nextID,knowledge,snapshot,p)
                if relevant(row,snapshot) then rows[#rows+1]=row end
            end
        end
    end
    visit(id,0)
    return rows
end

function D:Navigate(row)
    if not row then return false,Q.L.dungeonNoPickup end
    if not U.Location(row.location) then return false,Q.L.dungeonNoPoint end
    if not row.canGo then return false,Q.L.dungeonNoPickup end
    local point=U.Copy(row.location)
    point.title=(row.pickupConflict and Q.L.dungeonCheckNPC or Q.L.accept) .. ": " .. row.title
    point.questID=row.id; point.pickupConflict=row.pickupConflict
    return Q.Waypoints.Set(point)
end

function D:Notify(snapshot,knowledge,p,yieldFn)
    if not Q.state or not p.dungeonNotices or not knowledge.ready or not snapshot.level then return end
    -- Once per relevant dungeon/character. No pop-up, route mutation or sound.
    if self.notifiedLevel==snapshot.level and self.notifiedCharacter==Q.state.key then return end
    local names,keys={},{}
    for _,key in ipairs(self:Keys()) do
        local dungeon=Q.DungeonCatalog[key]
        if not Q.state.char.dungeonNotified[key] and snapshot.level<=(dungeon.high or 60) then
            for _,row in ipairs(self:Pickups(key,knowledge,snapshot,p)) do
                if row.level and row.level<=snapshot.level and (row.status.status=="candidate" or row.status.status=="available" or row.status.status=="unknown") and not p.excluded[row.id] then
                    names[#names+1]=self:Name(key); keys[#keys+1]=key; break
                end
            end
        end
        if yieldFn then yieldFn() end
    end
    self.notifiedLevel=snapshot.level; self.notifiedCharacter=Q.state.key
    for _,key in ipairs(keys) do Q.state.char.dungeonNotified[key]=true end
    if #names>0 and _G.DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("QuestPilot: " .. string.format(Q.L.dungeonNotice,table.concat(names,", "))) end
end

function D:Stages(key,knowledge,snapshot,preferences)
    local stages={}
    local dungeon=Q.DungeonCatalog[key]
    if not dungeon then return stages end
    for _,id in ipairs(self:QuestIDs(key,knowledge)) do
        local f=self:Fact(id,knowledge)
        local status=Q.Availability.Evaluate(id,f,snapshot,preferences)
        if status.status~="completed" and not preferences.excluded[id] and self:RecommendedForFaction(id,knowledge,snapshot)
            and not self:ChosenAlternative(id,snapshot)
            and relevant({id=id,status=status},snapshot) then
            local log=snapshot.quests[id]
            local objectives=(log and log.objectives) or {}
            if #objectives==0 then
                stages[#stages+1]={id=id,title=knowledge:Name(id,snapshot),text=Q.Availability.Describe(status),done=log and log.ready,
                    location=log and log.location,confidence="transferred",action=log and "objective" or "accept"}
            else
                for n,o in ipairs(objectives) do
                    stages[#stages+1]={id=id,index=n,title=knowledge:Name(id,snapshot),text=o.text,done=o.finished,
                        location=#objectives==1 and log.location or nil,confidence="live",action=o.type=="item" and "item" or "objective"}
                end
            end
            -- Authored object landmarks, floors and boss annotations extend the stage diagram when verified data is available.
            for _,poi in ipairs(f and f.dungeonPOIs or {}) do
                stages[#stages+1]={id=id,title=poi.name,text=poi.landmark,location=poi.location,
                    floor=poi.floor,action=poi.action,confidence=poi.confidence or "inferred"}
            end
        end
    end
    return stages
end

function D:Entry(key,knowledge)
    local dungeon=Q.DungeonCatalog[key]
    local support=knowledge.lib and knowledge.lib.Support
    local zones=support and U.Call(support.Get,"ZoneDB")
    local row=dungeon and zones and zones.private and zones.private.dungeons and zones.private.dungeons[dungeon.areaID]
    for _,p in ipairs(row and row[4] or {}) do
        local location={mapID=knowledge.areaMaps[p[1]],x=U.Number(p[2]) and p[2]/100,y=U.Number(p[3]) and p[3]/100,confidence="transferred"}
        if U.Location(location) then return {location=location,title=self:Name(key),confidence="transferred",action="entry"} end
    end
    local guide=Q.DungeonGuides[key]
    if guide and guide.entry then
        return {location=U.Copy(guide.entry.location),title=self:Name(key),confidence="published",action="entry",
            destination=Q.Handbook.Text(guide.entry.ru,guide.entry.en)}
    end
end

function D:Checklist(key,knowledge,snapshot,preferences)
    local missing,ready,remaining={},{},{}
    for _,id in ipairs(self:QuestIDs(key,knowledge)) do
        if self:RecommendedForFaction(id,knowledge,snapshot) and not self:ChosenAlternative(id,snapshot) then
        local status=Q.Availability.Evaluate(id,self:Fact(id,knowledge),snapshot,preferences)
        if relevant({id=id,status=status},snapshot) then
            if status.status=="ready" then ready[#ready+1]=id
            elseif status.status=="active" then remaining[#remaining+1]=id
            elseif status.status~="completed" then missing[#missing+1]={id=id,status=status} end
        end
        end
    end
    return {missing=missing,ready=ready,remaining=remaining}
end
