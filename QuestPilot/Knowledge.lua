local _, Q = ...
local U, K = Q.Util, {}
Q.Knowledge=K

function K.IsClassQuest(f,classID)
    if not f or not U.ID(classID) or f.classMask~=2^(classID-1) then return false end
    local sorts={[1]=-81,[2]=-141,[3]=-261,[4]=-162,[5]=-262,[7]=-82,[8]=-161,[9]=-61,[11]=-263}
    return not f.area or f.area>0 or f.area==sorts[classID]
end

function K.New()
    return setmetatable({cache={},index={},classIDs={},ids={},ready=false,source="client",revision=0}, {__index=K})
end

function K:Connect(lib)
    self.lib=nil; self.cache={}; self.index={}; self.classIDs={}; self.ids={}; self.ready=false
    if not lib then self.problem="providerMissing"; return false end
    local ok=U.Call(lib.RequireContract,1)
    local status=lib.ModeIndicator and U.Call(lib.ModeIndicator.GetStatus)
    -- Baked v1.0.3 reports no expansion in ModeIndicator; its TOC is authoritative.
    local flavor=status and status.expansion
    if not flavor then flavor=U.Call(_G.C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata,lib.addonName or "QuestieDB","X-Flavor") end
    if not ok or type(lib.Quest)~="table" or type(lib.Quest.Get)~="function"
        or not status or flavor~="Forever" then
        self.problem="providerInvalid"; return false
    end
    self.lib=lib; self.source="QuestieDB"; self.problem=nil
    if lib.l10n then U.Call(lib.l10n.SetLocale,U.Call(_G.GetLocale) or "enUS") end
    local zones=lib.Support and U.Call(lib.Support.Get,"ZoneDB")
    self.areaMaps=U.NumberMap(zones and zones.private and zones.private.areaIdToUiMapId) or {}
    local ids=U.Call(lib.Quest.GetAllIds)
    self.ids=type(ids)=="table" and ids or {}
    self.revision=self.revision+1
    return true
end

function K:Read(entity,id,key)
    local module=self.lib and self.lib[entity]
    if not module then return nil end
    return U.Call(module.Get,id,key)
end

function K:Index(yieldFn)
    self.index={}; self.areaIndex={}; self.classIDs={}
    for i,id in ipairs(self.ids) do
        local area=self:Read("Quest",id,"zoneOrSort")
        if U.Number(area) and area>0 then
            self.areaIndex[area]=self.areaIndex[area] or {}; table.insert(self.areaIndex[area],id)
            local map=self.areaMaps[area]
            if map then self.index[map]=self.index[map] or {}; table.insert(self.index[map],id) end
        end
        local class=self:Read("Quest",id,"requiredClasses")
        for _,classID in ipairs({1,2,3,4,5,7,8,9,11}) do
            if K.IsClassQuest({classMask=class,area=area},classID) then self.classIDs[#self.classIDs+1]=id; break end
        end
        if yieldFn and i%15==0 then yieldFn() end
    end
    for _,pack in ipairs(Q.packs) do
        for id,f in pairs(pack.quests or {}) do
            -- Packs must work independently of the optional provider, including the map index.
            local maps={}
            for _,point in ipairs(f.pickupLocations or {}) do
                if U.Location(point) then maps[point.mapID]=true end
            end
            for map in pairs(maps) do
                self.index[map]=self.index[map] or {}
                local found=false
                for _,existing in ipairs(self.index[map]) do if existing==id then found=true; break end end
                if not found then self.index[map][#self.index[map]+1]=id end
            end
            if f.classMask and f.classMask>0 then
                local found=false
                for _,existing in ipairs(self.classIDs) do if existing==id then found=true; break end end
                if not found then self.classIDs[#self.classIDs+1]=id end
            end
            if yieldFn then yieldFn() end
        end
    end
    self.ready=true
end

function K:TargetDetails(id)
    local f=self:Get(id); local out={}
    for group,entity in ipairs({"Npc","Object","Item"}) do
        for _,row in ipairs(f and f.targets and f.targets[group] or {}) do
            local eid=row[1]
            if U.ID(eid) then
                out[#out+1]={id=eid,entity=entity,name=self:Read(entity,eid,"name") or (entity .. " #" .. eid),
                    locations=entity~="Item" and self:Spawns(entity,eid) or {},confidence="transferred"}
            end
            if #out>=30 then return out end
        end
    end
    return out
end

local function nonzero(value) if U.Number(value) and value~=0 then return value end end

function K:Get(id)
    if not U.ID(id) then return nil end
    if self.cache[id]~=nil then return self.cache[id] or nil end
    local fact
    if self.lib and U.Call(self.lib.Quest.Exists,id) then
        local function read(field) return self:Read("Quest",id,field) end
        local special=read("specialFlags") or 0
        fact={ id=id,name=read("name"),minLevel=nonzero(read("requiredLevel")),level=nonzero(read("questLevel")),
            maxLevel=nonzero(read("requiredMaxLevel")),raceMask=read("requiredRaces"),classMask=read("requiredClasses"),
            preAll=read("preQuestGroup"),preAny=read("preQuestSingle"),exclusive=read("exclusiveTo"),
            parent=nonzero(read("parentQuest")),nextQuest=nonzero(read("nextQuestInChain")),
            breadcrumb=nonzero(read("breadcrumbForQuestId")),untilCompleted=nonzero(read("availableUntilCompleted")),
            startsWith=nonzero(read("availableStartingWith")),disabledBy=nonzero(read("disabledByQuest")),
            skill=read("requiredSkill"),minRep=read("requiredMinRep"),maxRep=read("requiredMaxRep"),
            requiredItems=read("requiredSourceItems"),requiredSpell=nonzero(read("requiredSpell")),
            sourceItem=nonzero(read("sourceItemId")),starters=read("startedBy"),finishers=read("finishedBy"),
            targets=read("objectives"),texts=read("objectivesText"),trigger=read("triggerEnd"),area=read("zoneOrSort"),
            repeatable=U.HasFlag(special,1), source="QuestieDB",confidence="transferred",
            otherRequirements=nonzero(read("requiredSpecialization"))~=nil or read("requiredRanks")~=nil or U.HasFlag(special,2) or U.HasFlag(special,4),
        }
        -- XP data is inherited, so do not call it a verified Forever reward.
        local xp=self.lib.Support and U.Call(self.lib.Support.Get,"QuestXP")
        local value=xp and xp.db and xp.db[id]
        if type(value)=="table" then value=value[2] end
        if U.Number(value) and value>0 then fact.xp=value end
    end
    for _,pack in ipairs(Q.packs) do
        local row=pack.quests and pack.quests[id]
        if row then
            fact=fact or {id=id}
            for k,v in pairs(row) do fact[k]=U.Copy(v) end
            fact.source=pack.source; fact.confidence=pack.confidence or "inferred"; fact.build=pack.build
        end
    end
    self.cache[id]=fact or false
    return fact
end

function K:Name(id,snapshot)
    local log=snapshot and snapshot.quests[id]
    local fact=self:Get(id)
    local entry=snapshot and Q.Authored.Match(id,"accept",snapshot)
    return (log and log.title) or (fact and fact.name) or (entry and entry.action.title) or ("Quest #" .. tostring(id))
end

function K:Spawns(entity,id)
    local list={}
    for area,coords in pairs(self:Read(entity,id,"spawns") or {}) do
        local map=self.areaMaps and self.areaMaps[area]
        if map then
            local mapValid=not (_G.C_Map and _G.C_Map.GetMapInfo) or U.Call(_G.C_Map.GetMapInfo,map)
            if mapValid then
                for _,pair in ipairs(coords) do
                    local p={mapID=map,x=(U.Number(pair[1]) and pair[1]/100),y=(U.Number(pair[2]) and pair[2]/100),entityID=id,entity=entity,confidence="transferred"}
                    if U.Location(p) then list[#list+1]=p end
                    if #list>=80 then return list end
                end
            end
        end
    end
    return list
end

function K:Givers(group)
    local out={}
    for index,entity in ipairs({"Npc","Object"}) do
        for _,id in ipairs((group or {})[index] or {}) do
            for _,p in ipairs(self:Spawns(entity,id)) do out[#out+1]=p end
        end
    end
    return out
end

-- The client has no objective entity IDs. Bind only by a unique localized name
-- within a compatible objective type; never assume the two arrays have the same order.
function K:TargetMatches(questID,group,id,text)
    if type(text)~="string" then return false end
    local note=Q.QuestInstructions and Q.QuestInstructions[questID]
    local target=note and note.targets and note.targets[group] and note.targets[group][id]
    local name=self:Read(({"Npc","Object","Item"})[group],id,"name")
    local function matches(value)
        if type(value)~="string" or #value<3 then return false end
        -- "Large Soran'ruk Fragment" contains the other objective's full name.
        if target and target.exactName then return text:gsub(":?%s*%d+%s*/%s*%d+%s*$","")==value end
        return text:find(value,1,true)~=nil
    end
    if matches(name) then return true end
    for _,alias in ipairs(target and target.aliases or {}) do
        if matches(alias) then return true end
    end
    return false
end

-- Only reviewed, single-objective taming trials can cross the client's type
-- boundary. Revalidate the exact quest/NPC/rod relationship against the provider.
-- This does not turn arbitrary event/spell objectives into NPC/kill objectives.
function K:TamingObjective(questID,log)
    local note=Q.HunterTaming and Q.HunterTaming[questID]
    if not note or not log or log.failed or #(log.objectives or {})~=1 then return end
    local f=self:Get(questID)
    local rows=f and f.targets and f.targets[1]
    if not K.IsClassQuest(f,3) or f.sourceItem~=note.itemID or not rows or #rows~=1 or rows[1][1]~=note.npcID then return end
    for group=2,6 do if f.targets[group] and next(f.targets[group]) then return end end
    local objective=log.objectives[1]
    if type(objective.finished)~="boolean" or objective.numRequired~=nil and objective.numRequired~=1 then return end
    return objective,note
end

-- Reviewed non-combat class objectives. Return nothing on changed metadata,
-- mixed goals, unknown progress or ambiguous localized dialogue counters.
function K:ClassObjectives(id,log)
    local note=Q.PaladinActions and Q.PaladinActions[id] or Q.MageActions and Q.MageActions[id]
    if not note or not log or log.ready or log.failed then return end
    local f=self:Get(id)
    if not K.IsClassQuest(f,note.classID or 2) then return end
    local targets=f.targets or {};local rows=targets[1] or {}
    for group=2,6 do if targets[group] and next(targets[group]) then return end end
    if note.finisher then
        if #rows~=0 or #(f.finishers and f.finishers[1] or {})~=1 or f.finishers[1][1]~=note.finisher
            or #(f.finishers[2] or {})>0 then return end
    else
        if #rows~=#note.npcs then return end
        for i,npc in ipairs(note.npcs) do if rows[i][1]~=npc then return end end
    end
    if note.item then
        local found=false
        for _,id in ipairs(f.requiredItems or {}) do if id==note.item then found=true end end
        if not found then return end
    end
    local objectives=log.objectives or {}
    if #objectives~=#note.npcs then return end
    local out,matched={},{}
    for _,npc in ipairs(note.npcs) do
        local match
        for i,o in ipairs(objectives) do
            if type(o.finished)~="boolean" or o.numRequired~=nil and o.numRequired~=(note.count or 1) then return end
            if #objectives==1 or self:TargetMatches(id,1,npc,o.text) then
                if match or matched[i] then return end
                match=i
            end
        end
        if not match then return end
        matched[match]=true;out[#out+1]={npcID=npc,objective=objectives[match],action=note.action}
    end
    return out,note
end

-- Preserve the existing paladin API for integrations.
function K:PaladinObjectives(id,log)
    if Q.PaladinActions and Q.PaladinActions[id] then return self:ClassObjectives(id,log) end
end

function K:TargetState(log,group,row,rows,questID)
    local kind=({"monster","object","item"})[group]
    if not log or not kind then return nil,false end
    if group==1 then
        if Q.PaladinActions and Q.PaladinActions[questID] or Q.MageActions and Q.MageActions[questID] then
            for _,target in ipairs(self:ClassObjectives(questID,log) or {}) do
                if target.npcID==row[1] then return target.objective.finished,false end
            end
            return nil,true
        end
        local objective,note=self:TamingObjective(questID,log)
        if objective and row[1]==note.npcID then return objective.finished,false end
    end
    local relevant,finished={},0
    for _,o in ipairs(log.objectives or {}) do
        if o.type==kind then relevant[#relevant+1]=o; if o.finished then finished=finished+1 end end
    end
    if #relevant==0 then return nil,false end
    if finished==#relevant then return true,false end
    if finished==0 then return false,false end
    local match
    for _,o in ipairs(relevant) do
        if self:TargetMatches(questID,group,row[1],o.text) then
            local alternatives=0
            for _,other in ipairs(rows) do
                if self:TargetMatches(questID,group,other[1],o.text) then alternatives=alternatives+1 end
            end
            if alternatives==1 then
                if match then return nil,true end
                match=o
            end
        end
    end
    if match then return match.finished,false end
    return nil,true
end

-- Accept editorial mechanics only when their recipient/target still matches
-- the installed database. Text and map selection share this validation.
function K:InstructionNote(id)
    local note=Q.QuestInstructions and Q.QuestInstructions[id]
    local f=self:Get(id)
    if not (note and note.finisher and f and f.finishers and #(f.finishers[1] or {})==1
        and f.finishers[1][1]==note.finisher and #(f.finishers[2] or {})==0) then return end
    if note.ritual then
        local targets=f.targets and f.targets[1] or {}
        if #targets~=1 or targets[1][1]~=note.ritual.npcID then return end
    end
    return note
end

function K:RitualComplete(id,log)
    local f=self:Get(id)
    local rows=f and f.targets and f.targets[1] or {}
    if #rows~=1 then return false end
    local done,ambiguous=K.TargetState(self,log,1,rows[1],rows,id)
    return done==true and not ambiguous
end

function K:Locations(id,action,snapshot,preferences)
    local log=snapshot and snapshot.quests[id]
    local selected=preferences and preferences.targets and preferences.targets[id]
    if action=="objective" and log and not selected and Q.Walkthroughs then
        local vendor=Q.Walkthroughs:VendorCurrent(id,snapshot,self)
        if vendor then return {vendor.location} end
    end
    if log and U.Location(log.location) and (action=="turnin" and log.ready or action=="objective" and not selected and not log.ready) then
        return {log.location}
    end
    local f=self:Get(id)
    local authored=Q.Authored and Q.Authored.Locations(id,action,snapshot) or {}
    if not f then return authored end
    local function published(points)
        local out={}
        for _,point in ipairs(points) do
            if U.Location(point) and (not (_G.C_Map and C_Map.GetMapInfo) or U.Call(C_Map.GetMapInfo,point.mapID)) then
                local p=U.Copy(point); p.confidence=p.confidence or f.confidence; p.source=f.sourceURL or f.source
                out[#out+1]=p
            end
        end
        return out
    end
    if #authored>0 and not selected and f.confidence~="verified" then return authored end
    if action=="accept" then return f.pickupLocations and published(f.pickupLocations) or self:Givers(f.starters) end
    if action=="turnin" then return f.turninLocations and published(f.turninLocations) or self:Givers(f.finishers) end
    if action=="objective" and log and not selected and (Q.PaladinActions and Q.PaladinActions[id] or Q.MageActions and Q.MageActions[id]) then
        local points={}
        for _,target in ipairs(self:ClassObjectives(id,log) or {}) do
            if not target.objective.finished then
                for _,point in ipairs(self:Spawns("Npc",target.npcID)) do points[#points+1]=point end
            end
        end
        return points
    end
    local note=self:InstructionNote(id)
    if action=="objective" and log and note and not selected then
        if note.delivery then return self:Givers(f.finishers) end
        if note.ritual then
            if self:RitualComplete(id,log) then return self:Givers(f.finishers) end
            local points={}
            for _,point in ipairs(self:Spawns("Npc",note.ritual.npcID)) do
                if point.mapID==note.ritual.mapID then points[#points+1]=point end
            end
            return points -- never route this city's ritual to another capital
        end
    end
    if f.locations then
        if f.objectiveType then
            -- These points cover a single objective, not an arbitrary multi-objective quest.
            local matches={}
            for _,o in ipairs(log and log.objectives or {}) do
                if o.type==f.objectiveType then matches[#matches+1]=o end
            end
            if #matches~=1 then return {},true end
            if matches[1].finished then return {},false end
        end
        return published(f.locations)
    end
    local result,ambiguous={},false
    local function append(entity,eid)
        for _,p in ipairs(self:Spawns(entity,eid)) do if #result<160 then result[#result+1]=p end end
    end
    -- Only NPC/object/item groups contain entity rows. Reputation objectives
    -- (e.g. Desolace quest 1367) are scalar tuples, not spawn targets.
    for group=1,3 do
        local rows=(f.targets or {})[group] or {}
        for _,row in ipairs(rows) do
            local done,uncertain=self:TargetState(log,group,row,rows,id)
            ambiguous=ambiguous or uncertain
            local entity=({"Npc","Object","Item"})[group]
            local manual=selected and selected.entity==entity and selected.id==row[1]
            if not done and (not uncertain or manual) and (not selected or manual) and U.ID(row[1]) then
                if group==1 then append("Npc",row[1])
                elseif group==2 then append("Object",row[1])
                elseif group==3 then
                    for _,npc in ipairs(self:Read("Item",row[1],"npcDrops") or {}) do append("Npc",npc) end
                    for _,object in ipairs(self:Read("Item",row[1],"objectDrops") or {}) do append("Object",object) end
                end
            end
        end
    end
    if f.trigger and type(f.trigger[2])=="table" then
        for area,coords in pairs(f.trigger[2]) do
            for _,xy in ipairs(coords) do
                local p={mapID=self.areaMaps[area],x=U.Number(xy[1]) and xy[1]/100,y=U.Number(xy[2]) and xy[2]/100,confidence="transferred"}
                if U.Location(p) then result[#result+1]=p end
            end
        end
    end
    return result,ambiguous
end

function K:Candidates(snapshot,preferences,yieldFn)
    local ids,seen={},{}
    local function add(id)
        if U.ID(id) and not seen[id] then seen[id]=true; ids[#ids+1]=id end
    end
    for id in pairs(snapshot.quests) do add(id) end
    for id in pairs(snapshot.offered or {}) do if preferences.mode~="journal" and preferences.suggest then add(id) end end
    add(preferences.pinned)
    if Q.Routes then for _,id in ipairs(Q.Routes.Candidates(snapshot,preferences)) do add(id) end end
    if snapshot.authored and preferences.suggest then
        for _,id in ipairs(snapshot.authored.ids) do add(id) end
    end
    if preferences.mode~="journal" and preferences.suggest then
        for _,id in ipairs(self.index[snapshot.position and snapshot.position.mapID] or {}) do
            local f=self:Get(id)
            if f and (not f.minLevel or f.minLevel<=(snapshot.level or 1)+2) then add(id) end
            if yieldFn then yieldFn() end
        end
        for _,id in ipairs(self.classIDs) do
            local f=self:Get(id)
            if f and U.MaskMatches(f.classMask,snapshot.classID)==true and (not f.minLevel or f.minLevel<=(snapshot.level or 1)+2) then
                -- A class restriction alone is not an important unlock. Do not send a new
                -- Skyborne character off the island for unrelated inherited class/holiday quests.
                local localPickup=false
                for _,point in ipairs(self:Locations(id,"accept",snapshot,preferences)) do
                    if snapshot.position and point.mapID==snapshot.position.mapID then localPickup=true; break end
                end
                if localPickup or (f.important and f.confidence=="verified" and f.build==snapshot.build) then add(id) end
            end
            if yieldFn then yieldFn() end
        end
        for _,pack in ipairs(Q.packs) do
            for id,f in pairs(pack.quests or {}) do
                if f.important and pack.confidence=="verified" and pack.build==snapshot.build
                    and (not f.classMask or U.MaskMatches(f.classMask,snapshot.classID)==true) then add(id) end
            end
        end
    end
    if preferences.selectedDungeon and Q.Dungeons then
        for _,id in ipairs(Q.Dungeons:QuestIDs(preferences.selectedDungeon,self)) do
            if Q.Dungeons:RecommendedForFaction(id,self,snapshot) then add(id) end
        end
    end
    -- Expand prerequisites only for intentional goals, not every unrelated nearby quest.
    local visited={}
    local function expand(id,depth)
        if depth>24 or visited[id] then return end
        visited[id]=true
        local f=self:Get(id)
        if not f then return end
        for _,qid in ipairs(self:Needed(f,snapshot,preferences)) do
            qid=math.abs(qid); add(qid); expand(qid,depth+1)
        end
    end
    if preferences.pinned then expand(preferences.pinned,0) end
    if preferences.selectedDungeon then
        for _,id in ipairs(Q.Dungeons:QuestIDs(preferences.selectedDungeon,self)) do
            if Q.Dungeons:RecommendedForFaction(id,self,snapshot) then expand(id,0) end
        end
    end
    table.sort(ids)
    return ids
end

function K:JournalCoverage(snapshot,preferences)
    local coverage={total=0,located=0,published=0,quests={}}
    for _,id in ipairs(U.Keys(snapshot.quests)) do
        local log=snapshot.quests[id]
        local action=log.ready and "turnin" or "objective"
        local points=self:Locations(id,action,snapshot,preferences)
        local fact=self:Get(id)
        coverage.total=coverage.total+1
        if #points>0 then coverage.located=coverage.located+1 end
        if fact and fact.confidence=="published" then coverage.published=coverage.published+1 end
        coverage.quests[#coverage.quests+1]={id=id,action=action,locations=#points,
            source=points[1] and (points[1].source or points[1].confidence) or fact and fact.sourceURL,
            build=fact and fact.build}
    end
    return coverage
end

-- An OR prerequisite is a choice, not a request to complete every branch.
function K:Needed(f,snapshot,preferences)
    local out={}
    local function met(id) return id<0 and snapshot.quests[-id]~=nil or id>0 and snapshot.completed[id]==true end
    for _,id in ipairs(f.preAll or {}) do if not met(id) then out[#out+1]=id end end
    for _,id in ipairs(f.preAny or {}) do if met(id) then return out end end
    local best,bestCost
    for _,id in ipairs(f.preAny or {}) do
        local qid=math.abs(id)
        if not Q.Dungeons or Q.Dungeons:RecommendedForFaction(qid,self,snapshot) then
        local fact=self:Get(qid)
        local status=Q.Availability.Evaluate(qid,fact,snapshot,preferences)
        local _,cost=Q.Navigation.Nearest(self:Locations(qid,"accept",snapshot,preferences),snapshot.position)
        cost=cost or 900
        if status.status=="blocked" or status.status=="unknown" then cost=cost+2000 end
        if status.status=="deferred" or preferences.excluded[qid] then cost=cost+10000 end
        if status.status=="active" or status.status=="ready" then cost=cost-1000 end
        if not bestCost or cost<bestCost then best,bestCost=id,cost end
        end
    end
    if best then out[#out+1]=best end
    return out
end
