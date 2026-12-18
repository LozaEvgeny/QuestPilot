local _, Q = ...
local U, G = Q.Util, {}
Q.GameAdapter=G

function G.New(state)
    return setmetatable({state=state,revision=0,offered={},offerRows={},historyDirty=true,completed={},historyKnown=false,recent={}}, {__index=G})
end

function G:Position()
    local map=_G.C_Map and U.Call(C_Map.GetBestMapForUnit,"player")
    local vector=map and U.Call(C_Map.GetPlayerMapPosition,map,"player")
    local x,y
    if vector and vector.GetXY then x,y=U.Call(vector.GetXY,vector) end
    local point={mapID=map,x=x,y=y,confidence="live"}
    if U.Location(point) then return point end
end

-- Read-only quality-of-life facts. Unknown APIs stay unknown; no spending,
-- training, repairs, targeting or talent allocation happens here.
function G:Preparation()
    local status={}
    local resting=U.Call(_G.IsResting)
    local merchant=_G.MerchantFrame and U.Call(MerchantFrame.IsShown,MerchantFrame)
    status.hub=U.Safe(resting) and resting==true or U.Safe(merchant) and merchant==true
    local mana=U.Call(_G.UnitPowerMax,"player",0)
    status.mana=U.Number(mana) and mana>0
    local points=U.Call(_G.GetUnspentTalentPoints)
    if not U.Number(points) then points=U.Call(_G.UnitCharacterPoints,"player") end
    if U.Number(points) and points>=0 and points<=200 and points==math.floor(points) then status.talents=points end
    for slot=1,19 do
        local current,maximum=U.Call(_G.GetInventoryItemDurability,slot)
        if U.Number(current) and U.Number(maximum) and maximum>0 and current>=0 and current<=maximum then
            local percent=math.floor(current/maximum*100)
            status.durability=math.min(status.durability or 100,percent)
        end
    end
    return status
end

function G:RememberDeathMap()
    local mapID=U.Call(_G.C_Map and C_Map.GetBestMapForUnit,"player")
    self.deathMapID=U.ID(mapID) and mapID or nil
end

-- Navigation override, never a quest or confirmed completion. Read the corpse
-- through the client on a specific map, not the graveyard/death-release position.
function G:DeathNavigation()
    local dead=U.Call(_G.UnitIsDeadOrGhost,"player")
    local ghost=U.Call(_G.UnitIsGhost,"player")
    local target={action="corpse",title=Q.L.corpse,confidence="live"}
    if not U.Safe(dead) or not U.Safe(ghost) then target.status="unknown"; return target end
    if ghost~=true then
        if dead==true then target.status="release"; return target end
        self.deathMapID=nil
        return nil
    end
    target.status="ghost"
    local current=U.Call(_G.C_Map and C_Map.GetBestMapForUnit,"player")
    if not U.ID(current) then current=nil end
    local maps={}
    if U.ID(current) then maps[#maps+1]=current end
    if U.ID(self.deathMapID) and self.deathMapID~=current then maps[#maps+1]=self.deathMapID end
    for _,mapID in ipairs(maps) do
        local vector=U.Call(_G.C_DeathInfo and C_DeathInfo.GetCorpseMapPosition,mapID)
        if U.Safe(vector) and (type(vector)=="table" or type(vector)=="userdata") then
            local x,y=U.Call(function() return vector:GetXY() end)
            local point={mapID=mapID,x=x,y=y,confidence="live",source="C_DeathInfo.GetCorpseMapPosition"}
            if U.Location(point) and not (x==0 and y==0) then target.location=point; break end
        end
    end
    return target
end

-- The bind event confirms an area, not the innkeeper's exact coordinates. Never
-- infer a bind from a visit, the home name alone, or an unconfirmed gossip click.
function G:RememberHearth()
    local name=U.Call(_G.GetBindLocation)
    local point=self:Position()
    local version,build=U.Call(_G.GetBuildInfo)
    if U.Safe(name) and type(name)=="string" and name~="" and point then
        self.state.char.hearth={name=name,position=point,build=tostring(version) .. "." .. tostring(build)}
    else self.state.char.hearth=nil end
end

function G:Hearth()
    local saved=self.state.char.hearth
    if type(saved)~="table" or not U.Location(saved.position) then return nil end
    local name=U.Call(_G.GetBindLocation)
    local version,build=U.Call(_G.GetBuildInfo)
    if not U.Safe(name) or type(name)~="string" or name~=saved.name or saved.build~=tostring(version) .. "." .. tostring(build) then return nil end
    local count=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,6948,false,false,false)
    local start,duration,enabled=U.Call(_G.C_Container and C_Container.GetItemCooldown or _G.GetItemCooldown,6948)
    local combat=U.Call(_G.InCombatLockdown)
    local instance=U.Call(_G.IsInInstance)
    local dead=U.Call(_G.UnitIsDeadOrGhost,"player")
    local ready=U.Number(count) and count>0 and U.Number(start) and U.Number(duration) and start>=0 and duration>=0
        and U.Safe(enabled) and (enabled==1 or enabled==true) and (start==0 or start+duration<=U.Now())
        and U.Safe(combat) and combat==false and U.Safe(instance) and instance==false and U.Safe(dead) and dead==false
    return {position=U.Copy(saved.position),name=name,ready=ready==true,seconds=30,itemID=6948,confidence="observed-area"}
end

function G:NPC()
    local guid=U.Call(_G.UnitGUID,"npc")
    if type(guid)~="string" or not U.Safe(guid) then return nil end
    local id=tonumber(guid:match("^[^-]+%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-"))
    if U.ID(id) then return id end
end

function G:ClearOffers()
    self.offered={}; self.offerRows={}; self.dialogKind=nil
end

function G:DialogOffers()
    return self.dialogKind and U.Copy(self.offered) or {}
end

function G:Offers(kind)
    self:ClearOffers(); self.dialogKind=kind or "gossip"
    local seen={}
    local function add(id,title)
        if not U.ID(id) then id=nil end
        if not U.Safe(title) or type(title)~="string" then title=nil end
        if id and seen[id] or (not id and not title) then return end
        if id then self.offered[id]=true; seen[id]=true end
        self.offerRows[#self.offerRows+1]={id=id,title=title and title:sub(1,512)}
    end
    if self.dialogKind=="greeting" then
        local count=U.Call(_G.GetNumAvailableQuests)
        for i=1,U.Number(count) and math.min(50,count) or 0 do
            local _,_,_,_,id=U.Call(_G.GetAvailableQuestInfo,i)
            add(id,U.Call(_G.GetAvailableTitle,i))
        end
    elseif self.dialogKind=="detail" then add(U.Call(_G.GetQuestID),U.Call(_G.GetTitleText))
    else
        local rows=_G.C_GossipInfo and U.Call(C_GossipInfo.GetAvailableQuests)
        for i,r in ipairs(U.Safe(rows) and type(rows)=="table" and rows or {}) do
            if i>50 then break end
            if U.Safe(r) and type(r)=="table" and U.Safe(r.isIgnored) and not r.isIgnored then add(r.questID,r.title) end
        end
    end
    return self.offered
end

function G:RemoveOffer(id)
    self.offered[id]=nil
    for i=#self.offerRows,1,-1 do if self.offerRows[i].id==id then table.remove(self.offerRows,i) end end
end

function G:VisibleOffers(snapshot,preferences)
    local out={}
    for _,r in ipairs(self.offerRows) do
        if not r.id or not ((snapshot.quests or {})[r.id] or preferences.excluded[r.id] or preferences.deferred[r.id]) then
            out[#out+1]=r
        end
    end
    return out
end

function G:RefreshHistory()
    if not self.historyDirty then return end
    self.historyDirty=false
    local values=_G.C_QuestLog and U.Call(C_QuestLog.GetAllCompletedQuestIDs)
    if type(values)=="table" then
        self.historyKnown=true; self.completed={}
        for _,id in ipairs(values) do if U.ID(id) then self.completed[id]=true end end
    end
    if not self.historyKnown then
        for id in pairs(self.state.char.completed) do self.completed[id]=true end
    else
        for id in pairs(self.state.char.completed) do
            if not self.completed[id] and not self.recent[id] then self.state.char.completed[id]=nil end
        end
    end
    for id,at in pairs(self.recent) do
        if U.Now()-at<=5 then self.completed[id]=true else self.recent[id]=nil end
    end
end

-- Ordinary map POIs are separate from travel waypoints. Query by map without
-- moving/focusing the world map or changing the selected quest. The cache belongs
-- to one snapshot only, so a completed objective never keeps an old field marker.
function G:MapQuestPoints(mapID,cache)
    if not U.ID(mapID) then return {} end
    cache=cache or {maps={},count=0}
    if cache.maps[mapID] then return cache.maps[mapID] end
    if cache.count>=16 then return {} end
    cache.count=cache.count+1
    local points={}; cache.maps[mapID]=points
    local rows=U.Call(_G.C_QuestLog and C_QuestLog.GetQuestsOnMap,mapID)
    if not U.Safe(rows) or type(rows)~="table" then return points end
    for i,row in ipairs(rows) do
        if i>500 then break end
        if U.Safe(row) and type(row)=="table" and U.ID(row.questID) and U.ID(row.mapID) and row.mapID==mapID
            and U.Safe(row.isQuestStart) and not row.isQuestStart
            and U.Safe(row.isMapIndicatorQuest) and not row.isMapIndicatorQuest
            and U.Safe(row.childDepth) and (row.childDepth==nil or U.Number(row.childDepth) and row.childDepth==0) then
            local point={mapID=mapID,x=row.x,y=row.y,confidence="live",source="C_QuestLog.GetQuestsOnMap",kind="questPOI"}
            if U.Location(point) then
                local list=points[row.questID] or {}; points[row.questID]=list
                if #list<32 then list[#list+1]=point end
            end
        end
    end
    return points
end

function G:QuestLocation(id,position,cache)
    local api=_G.C_QuestLog or {}
    local map,x,y=U.Call(api.GetNextWaypoint,id)
    local point={mapID=map,x=x,y=y,confidence="live",source="C_QuestLog.GetNextWaypoint"}
    if U.Location(point) then return point end
    -- The client's map-specific waypoint can exist when the general waypoint does not.
    -- Never use coordinates returned for one map on a different map, or change map focus.
    if U.Location(position) then
        x,y=U.Call(api.GetNextWaypointForMap,id,position.mapID)
        point={mapID=position.mapID,x=x,y=y,confidence="live",source="C_QuestLog.GetNextWaypointForMap"}
        if U.Location(point) then return point end
    end
    cache=cache or {maps={},count=0}
    -- Prefer the actual quest map, ignoring intermediate travel waypoints. A
    -- continent/child indicator must not masquerade as an exact local target.
    local questMap=U.Call(_G.GetQuestUiMapID,id,true)
    local maps,seen={},{}
    local function add(mapID)
        if U.ID(mapID) and not seen[mapID] then maps[#maps+1]=mapID; seen[mapID]=true end
    end
    add(questMap)
    if U.Location(position) then add(position.mapID) end
    local worldMap=_G.WorldMapFrame
    if worldMap and U.Call(worldMap.IsShown,worldMap)==true then add(U.Call(worldMap.GetMapID,worldMap)) end
    for _,mapID in ipairs(maps) do
        local points=self:MapQuestPoints(mapID,cache)[id]
        local candidate=Q.Navigation.Nearest(points,position)
        if candidate then return candidate end
    end
end

function G:Professions()
    local out={}
    local function add(id,name,rank,maximum,icon)
        if U.ID(id) and type(name)=="string" and U.Safe(name) and U.Number(rank) and U.Number(maximum)
            and rank>=0 and maximum>0 and rank<=maximum then
            out[id]={name=name,rank=rank,max=maximum,icon=icon}
        end
    end
    if type(_G.GetProfessions)=="function" and type(_G.GetProfessionInfo)=="function" then
        local indices={U.Call(_G.GetProfessions)}
        -- Nil holes are normal when only secondary professions are learned.
        for i=1,6 do
            if U.ID(indices[i]) then
                local name,icon,rank,maximum,_,_,id=U.Call(_G.GetProfessionInfo,indices[i])
                add(id,name,rank,maximum,icon)
            end
        end
    end
    -- Classic clients may expose only the skill list. Names are a conservative RU/EN fallback.
    local count=U.Call(_G.GetNumSkillLines)
    if U.Number(count) and type(_G.GetSkillLineInfo)=="function" then
        local names={Herbalism=182,["Травничество"]=182,["First Aid"]=129,["Первая помощь"]=129}
        for i=1,math.min(500,count) do
            local name,header,_,rank,_,_,maximum=U.Call(_G.GetSkillLineInfo,i)
            local id=U.Safe(name) and names[name]
            if id and not header and not out[id] then add(id,name,rank,maximum) end
        end
    end
    return out -- Absence means not reported, never a fabricated zero skill.
end

function G:Reputation(id)
    local data=U.Call(_G.C_Reputation and C_Reputation.GetFactionDataByID,id)
    if type(data)=="table" and U.Number(data.currentStanding) then return data.currentStanding end
    local _,_,_,_,_,standing=U.Call(_G.GetFactionInfoByID,id)
    if U.Number(standing) then return standing end
end

function G:Snapshot(requestedQuestID)
    self.revision=self.revision+1
    self:RefreshHistory()
    local version,build,_,interface=U.Call(_G.GetBuildInfo)
    local _,class,classID=U.Call(_G.UnitClass,"player")
    local _,race,raceID=U.Call(_G.UnitRace,"player")
    local inInstance,instanceType=U.Call(_G.IsInInstance)
    local _,_,_,_,_,_,_,instanceID=U.Call(_G.GetInstanceInfo)
    local snapshot={revision=self.revision,build=tostring(version or "?") .. "." .. tostring(build or "?"),
        interface=interface,locale=U.Call(_G.GetLocale) or "enUS",level=U.Call(_G.UnitLevel,"player") or 1,
        class=class,classID=classID,race=race,raceID=raceID,faction=U.Call(_G.UnitFactionGroup,"player"),
        -- General leveling still ignores gossip to avoid route takeovers. The
        -- selected Hyjal chain can consume the separate, ephemeral offer map.
        quests={},completed=U.Copy(self.completed),historyKnown=self.historyKnown,offered={},
        dialogOffers=self:DialogOffers(),
        position=self:Position(),inInstance=inInstance,instanceType=instanceType,instanceID=instanceID,
        items={},spells={},reputations={},skills={},professions=self:Professions(),flights={},hearth=self:Hearth()}
    snapshot.reputations[576]=self:Reputation(576)
    snapshot.reputations[68]=self:Reputation(68)
    snapshot.rewardItems={}
    if Q.DungeonBiS then Q.DungeonBiS.ReadInventory(snapshot) end
    for id in pairs(Q.Locale.Catalog("BiSRewardData") or {}) do
        local count=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,id,true,false,false)
        if U.Number(count) and count>=0 then snapshot.rewardItems[id]=count end
    end
    for _,id in ipairs({21377,21383,2592,4306,4338,14047,12565}) do
        local n=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,id,false,false,false)
        if U.Number(n) and n>=0 then snapshot.items[id]=n end
    end
    local api=_G.C_QuestLog or {}
    local mapPoints={maps={},count=0}
    local count=U.Call(api.GetNumQuestLogEntries) or U.Call(_G.GetNumQuestLogEntries) or 0
    if not U.Number(count) then count=0 end
    local entries,seen={},{}
    for index=1,math.min(500,count) do
        local info=U.Call(api.GetInfo,index)
        if not info and _G.GetQuestLogTitle then
            local title,level,_,header,collapsed,complete,_,qid=U.Call(_G.GetQuestLogTitle,index)
            info={title=title,level=level,isHeader=header,isCollapsed=collapsed,questID=qid,isComplete=complete==1}
        end
        if type(info)=="table" and U.Safe(info.isHeader) and not info.isHeader and U.ID(info.questID) then
            entries[#entries+1]={info=info,index=index}; seen[info.questID]=true
        end
    end
    -- Classic's row list can omit children of collapsed headers. Membership is
    -- checked live by ID; never expand the user's UI or resurrect saved quests.
    local function hidden(id)
        if not U.ID(id) or seen[id] then return end
        seen[id]=true
        if U.Call(api.IsOnQuest,id)~=true then return end
        local index=U.Call(api.GetLogIndexForQuestID,id)
        local info=U.ID(index) and U.Call(api.GetInfo,index)
        if type(info)~="table" or info.questID~=id then
            info={questID=id,title=U.Call(api.GetTitleForQuestID,id) or U.Call(api.GetQuestInfo,id)}
            if type(info.title)~="string" or info.title=="" then
                info.title=Q.knowledge and Q.knowledge:Name(id,snapshot) or ("Quest #" .. id)
            end
            index=nil -- no matching visible row for index-based special items
        end
        entries[#entries+1]={info=info,index=index}
    end
    if type(api.IsOnQuest)=="function" then
        hidden(requestedQuestID)
        hidden(U.Call(api.GetSelectedQuest))
        local selectedJourney=self.state.char.journey
        if selectedJourney and selectedJourney.kind=="quest" then hidden(selectedJourney.id) end
        for _,id in ipairs(Q.BiSRewards.IDs()) do hidden(id) end
        for id in pairs(self.journalIDs or {}) do hidden(id) end
        for _,card in ipairs(Q.ClassMilestones or {}) do
            if card.classID==classID and (not card.faction or card.faction==snapshot.faction) then
                for _,id in ipairs(card.ids) do hidden(id) end
            end
        end
        local knowledge=Q.knowledge
        for _,id in ipairs(knowledge and knowledge.classIDs or {}) do
            if knowledge.IsClassQuest(knowledge:Get(id),classID) then hidden(id) end
        end
        -- Dungeon headers can be collapsed on a cold login too. Read actual
        -- membership for the small curated catalogs and the selected dungeon;
        -- saved goals are only IDs to check, never proof of quest acceptance.
        for _,guide in pairs(Q.DungeonGuides or {}) do
            if not guide.faction or guide.faction==snapshot.faction then
                for _,desc in ipairs(guide.quests or {}) do
                    for _,id in ipairs(desc.sequence or {}) do hidden(id) end
                end
            end
        end
        local intent=self.state.char.journey
        if intent and intent.kind=="dungeon" then
            for _,id in ipairs(intent.goals or {}) do hidden(id) end
            if knowledge and knowledge.ready then
                -- Include outdoor prerequisites (e.g. BRD's Rise of the Machines),
                -- which may not be indexed under the dungeon itself. A collapsed
                -- journal must still advance preparation after accepting them.
                for id,keys in pairs(Q.DungeonCircuit.Membership(knowledge,snapshot,self.state.char.preferences)) do
                    if keys[intent.key] then hidden(id) end
                end
            end
        end
        if knowledge and knowledge.ready and (intent and intent.kind=="turnins"
            or Q.DungeonCircuit.frame and Q.DungeonCircuit.frame:IsShown()) then
            for id in pairs(Q.DungeonCircuit.Membership(knowledge,snapshot,self.state.char.preferences)) do hidden(id) end
        end
    end
    self.journalIDs={}
    for _,entry in ipairs(entries) do
        local info,index=entry.info,entry.index
        local id=info.questID
        local ready=U.Call(api.IsComplete,id)
        if ready==nil then ready=U.Call(_G.IsQuestComplete,id) end
        if ready==nil then ready=info.isComplete end
        local objectives={}
        for _,o in ipairs(U.Call(api.GetQuestObjectives,id) or {}) do
            objectives[#objectives+1]={text=U.Safe(o.text) and o.text or "",type=U.Safe(o.type) and o.type or "",
                finished=U.Safe(o.finished) and o.finished==true,
                numFulfilled=U.Number(o.numFulfilled) and o.numFulfilled or nil,
                numRequired=U.Number(o.numRequired) and o.numRequired or nil}
        end
        local point=self:QuestLocation(id,snapshot.position,mapPoints)
        local itemLink=index and U.Call(_G.GetQuestLogSpecialItemInfo,index)
        local itemID=type(itemLink)=="string" and tonumber(itemLink:match("item:(%d+)")) or nil
        snapshot.quests[id]={id=id,index=index,title=U.Safe(info.title) and info.title or ("Quest #" .. id),
            level=U.Number(info.level) and info.level or nil,ready=U.Safe(ready) and ready==true,
            objectives=objectives,location=U.Location(point) and point or nil,itemID=itemID,
            failed=U.Call(api.IsFailed,id)==true or (U.Safe(info.isFailed) and info.isFailed==true),
            suggestedGroup=U.Number(info.suggestedGroup) and info.suggestedGroup or nil}
        self.journalIDs[id]=true
    end
    return snapshot
end

function G:Enrich(snapshot,knowledge,ids,yieldFn)
    local api=_G.C_QuestLog or {}
    local changed=false
    local function completed(id)
        if U.ID(id) and type(api.IsQuestFlaggedCompleted)=="function" then
            local value=U.Call(api.IsQuestFlaggedCompleted,id)
            if U.Safe(value) and type(value)=="boolean" then
                local result=value or (self.recent[id]~=nil and U.Now()-self.recent[id]<=5)
                if (snapshot.completed[id]==true)~=result then changed=true end
                snapshot.completed[id]=result; self.completed[id]=result
                if not snapshot.completed[id] then self.state.char.completed[id]=nil end
            end
        end
    end
    local queue,seen={},{}
    local function add(id)
        if U.ID(id) and not seen[id] and #queue<5000 then queue[#queue+1]=id; seen[id]=true end
    end
    for _,id in ipairs(ids) do add(id) end
    for _,id in ipairs(queue) do
        completed(id)
        local step=Q.DungeonSteps and Q.DungeonSteps[id]
        for _,field in ipairs({"startItem","providedItem"}) do
            local item=step and step[field]
            if U.ID(item) and (field=="startItem" or snapshot.quests[id]) then
                local value=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,item,false,false,false)
                if U.Number(value) and value>=0 then snapshot.items[item]=value end
            end
        end
        if snapshot.quests[id] then
            if Q.Walkthroughs then Q.Walkthroughs:TrackItems(id,snapshot) end
            for _,item in ipairs(step and step.preparationItems or {}) do
                if U.ID(item.id) then
                    local value=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,item.id,false,false,false)
                    if U.Number(value) and value>=0 then snapshot.items[item.id]=value end
                end
            end
        end
        local f=knowledge:Get(id)
        if f then
            for i,item in ipairs(f.starters and f.starters[3] or {}) do
                if i>8 then break end
                if U.ID(item) then snapshot.items[item]=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,item,false,false,false) end
            end
            for _,list in ipairs({f.preAll or {},f.preAny or {},f.exclusive or {}}) do
                for _,qid in ipairs(list) do qid=math.abs(qid); completed(qid); add(qid) end
            end
            for _,field in ipairs({"nextQuest","breadcrumb","untilCompleted","startsWith"}) do completed(f[field]) end
            for _,item in ipairs(f.requiredItems or {}) do
                snapshot.items[item]=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,item,false,false,false)
            end
            if f.requiredSpell then snapshot.spells[f.requiredSpell]=U.Call(_G.IsPlayerSpell,f.requiredSpell) end
            for _,req in ipairs({f.minRep or {},f.maxRep or {}}) do
                if req[1] and _G.C_Reputation then
                    local data=U.Call(C_Reputation.GetFactionDataByID,req[1])
                    if data and U.Number(data.currentStanding) then snapshot.reputations[req[1]]=data.currentStanding end
                end
            end
        end
        if yieldFn then yieldFn() end
    end
    return changed
end

-- Opt-in character report for equipment advice. No inspection of other players,
-- automated actions or cap assumptions: API values retain their original names.
local function gearText(value,limit)
    limit=U.Number(limit) and limit>=1 and limit<=4096 and limit or 400
    if U.Safe(value) and type(value)=="string" and #value<=(limit or 400) then
        return (value:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("[%z\1-\31]"," "):gsub("|",""))
    end
end
local function gearCount(value,maximum)
    if U.Number(value) and value>=0 and value<=maximum and value==math.floor(value) then return value end
end
local function gearCall(fn,...)
    if type(fn)~="function" then return false end
    return pcall(fn,...)
end
local function gearTraits(r)
    local traits,special=_G.C_Traits or {},_G.C_SpecializationInfo or {}
    local configID=U.Call((_G.C_ClassTalents or {}).GetActiveConfigID)
    if not U.ID(configID) then
        local group=U.Call(special.GetActiveSpecGroup)
        if U.ID(group) then r.activeTalentGroup=group;configID=U.Call(special.GetCombatConfigIDForSpecGroup,group) end
    end
    local config=U.ID(configID) and U.Call(traits.GetConfigInfo,configID)
    if not U.Safe(config) or type(config)~="table" or type(config.treeIDs)~="table" or #config.treeIDs==0 then return end
    local complete,seen=#config.treeIDs<=10,0
    r.traitTalents={};r.talentSource="traits"
    for i,treeID in ipairs(config.treeIDs) do
        if i>10 then break end
        local nodes=U.ID(treeID) and U.Call(traits.GetTreeNodes,treeID)
        if not U.Safe(nodes) or type(nodes)~="table" or #nodes==0 then complete=false
        else
            if #nodes>500 then complete=false end
            for index,nodeID in ipairs(nodes) do
                if index>500 then break end
                local node=U.ID(nodeID) and U.Call(traits.GetNodeInfo,configID,nodeID)
                if not U.Safe(node) or type(node)~="table" then complete=false
                else
                    local rank=gearCount(node.activeRank,100) or gearCount(node.ranksPurchased,100)
                    if not rank then complete=false
                    else
                        seen=seen+1
                        if rank>0 then
                            local active=type(node.activeEntry)=="table" and node.activeEntry
                            local entryID=active and U.ID(active.entryID) and active.entryID
                            local entry=entryID and U.Call(traits.GetEntryInfo,configID,entryID)
                            local definitionID=type(entry)=="table" and U.ID(entry.definitionID) and entry.definitionID
                            local definition=definitionID and U.Call(traits.GetDefinitionInfo,definitionID)
                            local spellID=type(definition)=="table" and U.ID(definition.spellID) and definition.spellID
                            if not spellID then complete=false end
                            local spells=_G.C_Spell or {}
                            r.traitTalents[#r.traitTalents+1]={treeID=treeID,nodeID=nodeID,rank=rank,
                                ranksPurchased=gearCount(node.ranksPurchased,100),entryID=entryID or nil,
                                definitionID=definitionID or nil,spellID=spellID or nil,
                                name=spellID and gearText((U.Call(spells.GetSpellName or _G.GetSpellInfo,spellID))) or nil,
                                description=spellID and gearText(U.Call(spells.GetSpellDescription,spellID),1800) or nil}
                        end
                    end
                end
            end
        end
    end
    r.talentsRead=complete and seen>0
end
function G:EquipmentReport()
    if U.Call(_G.InCombatLockdown)==true then return nil,Q.Locale.Translate("Снимок экипировки доступен после боя.") end
    local version,build,_,interface=U.Call(_G.GetBuildInfo)
    local _,class,classID=U.Call(_G.UnitClass,"player")
    local _,race,raceID=U.Call(_G.UnitRace,"player")
    local r={format="QuestPilotEquipment",schema=1,addon=Q.version,capturedAt=U.Timestamp(),
        client=gearText(version),build=gearText(build),interface=gearCount(interface,1000000),
        locale=gearText((U.Call(_G.GetLocale))),level=gearCount(U.Call(_G.UnitLevel,"player"),1000),
        class=gearText(class),classID=gearCount(classID,100),race=gearText(race),raceID=gearCount(raceID,1000),
        faction=gearText((U.Call(_G.UnitFactionGroup,"player"))),equipment={},api={},talents={},skills={},auras={},unavailable={},
        note=Q.Locale.Translate("Снимок надетого комплекта. Значения API не суммированы: бонусы могут пересекаться. Кап зависит от цели, оружия и правил клиента; неизвестное значение не равно нулю.")}
    local function raw(name,fn,...)
        local values={U.Call(fn,...)};local out={}
        for i=1,8 do if U.Number(values[i]) then out[tostring(i)]=values[i] end end
        if next(out) then r.api[name]=out else r.unavailable[#r.unavailable+1]=name end
    end
    for _,name in ipairs({"GetHitModifier","GetSpellHitModifier","GetCritChance","GetActiveTalentGroup","GetUnspentTalentPoints","GetWeaponEnchantInfo"}) do raw(name,_G[name]) end
    for _,name in ipairs({"UnitAttackBothHands","UnitAttackSpeed","UnitDamage","UnitAttackPower","UnitHealthMax","UnitPowerMax"}) do raw(name,_G[name],"player") end
    for i=1,5 do raw("UnitStat:"..i,_G.UnitStat,"player",i) end
    for _,key in ipairs({"CR_HIT_MELEE","CR_HIT_RANGED","CR_HIT_SPELL"}) do
        if U.ID(_G[key]) then
            raw("GetCombatRating:"..key,_G.GetCombatRating,_G[key])
            raw("GetCombatRatingBonus:"..key,_G.GetCombatRatingBonus,_G[key])
        end
    end
    local itemAPI=_G.C_Item or {};local pending=0
    for slot=1,19 do
        local inventoryOK,id=false,nil
        if type(_G.GetInventoryItemID)=="function" then inventoryOK,id=pcall(_G.GetInventoryItemID,"player",slot) end
        local link=U.Call(_G.GetInventoryItemLink,"player",slot)
        local itemString=U.Safe(link) and type(link)=="string" and #link<=2048 and link:match("(item:[%d:%-]+)") or nil
        local linkID=itemString and tonumber(itemString:match("^item:(%d+)"))
        if not U.ID(id) and U.ID(linkID) then id=linkID end
        local row={slot=slot}
        if U.ID(id) then
            row.id=id;row.itemString=linkID==id and itemString or nil
            local name,_,quality,ilvl,required,kind,subtype=U.Call(itemAPI.GetItemInfo or _G.GetItemInfo,row.itemString or id)
            -- U.Call intentionally returns eight values; fetch equip location separately.
            local equip=U.Call(function() return select(9,(itemAPI.GetItemInfo or _G.GetItemInfo)(row.itemString or id)) end)
            row.name=gearText(name);row.quality=gearCount(quality,10);row.itemLevel=gearCount(ilvl,10000)
            row.requiredLevel=gearCount(required,1000);row.type=gearText(kind);row.subtype=gearText(subtype);row.equip=gearText(equip)
            row.infoLoaded=row.name~=nil;row.linkLoaded=row.itemString~=nil
            if not row.infoLoaded or not row.linkLoaded then pending=pending+1;U.Call(itemAPI.RequestLoadItemDataByID,id) end
            local stats=U.Call(itemAPI.GetItemStats or _G.GetItemStats,row.itemString or ("item:"..id))
            if U.Safe(stats) and type(stats)=="table" then
                row.stats={};local count=0
                for key,value in pairs(stats) do
                    if U.Safe(key) and type(key)=="string" and #key<=100 and key:match("^[A-Z0-9_]+$") and U.Number(value) then
                        row.stats[key]=value;count=count+1;if count>=80 then break end
                    end
                end
            end
            local current,maximum=U.Call(_G.GetInventoryItemDurability,slot)
            if U.Number(current) and U.Number(maximum) then row.durability={current=current,maximum=maximum} end
        else row.state=inventoryOK and U.Safe(id) and id==nil and "empty" or "unknown" end
        r.equipment[#r.equipment+1]=row
    end
    r.pendingItems=pending
    local tabs=gearCount(U.Call(_G.GetNumTalentTabs),10)
    r.talentsRead=tabs~=nil and tabs>0;r.talentSource="legacy"
    if tabs then for tab=1,tabs do
        local count=gearCount(U.Call(_G.GetNumTalents,tab),100)
        if not count then r.talentsRead=false end
        for index=1,count or 0 do
            local name,_,tier,column,rank,maxRank=U.Call(_G.GetTalentInfo,tab,index)
            if gearText(name) and gearCount(rank,10) and gearCount(maxRank,10) then
                r.talents[#r.talents+1]={tab=tab,index=index,name=gearText(name),tier=gearCount(tier,20),column=gearCount(column,10),rank=rank,maxRank=maxRank}
            else r.talentsRead=false end
        end
    end end
    if not r.talentsRead then gearTraits(r) end
    if not r.talentsRead then r.unavailable[#r.unavailable+1]="talents" end
    local skills=gearCount(U.Call(_G.GetNumSkillLines),300)
    r.skillsRead=skills~=nil;r.skillsCollapsed=false
    for index=1,skills or 0 do
        local ok,name,header,collapsed,rank,temporary,modifier,maximum=gearCall(_G.GetSkillLineInfo,index)
        if not ok or not gearText(name) or not U.Safe(header) or not U.Safe(collapsed) then r.skillsRead=false
        elseif header==true or header==1 then
            if collapsed==true or collapsed==1 then r.skillsCollapsed=true end
        elseif gearText(name) and U.Number(rank) then
            r.skills[#r.skills+1]={name=gearText(name),rank=rank,temporary=U.Number(temporary) and temporary or nil,
                modifier=U.Number(modifier) and modifier or nil,maximum=U.Number(maximum) and maximum or nil}
        else r.skillsRead=false end
    end
    if not r.skillsRead or r.skillsCollapsed then r.unavailable[#r.unavailable+1]="skills: missing or collapsed" end
    local modern=_G.C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    r.aurasRead=type(modern)=="function" or type(_G.UnitAura)=="function"
    for _,filter in ipairs({"HELPFUL","HARMFUL"}) do for index=1,80 do
        local name,stacks,spellID
        if type(modern)=="function" then
            local ok,aura=gearCall(modern,"player",index,filter)
            if not ok or not U.Safe(aura) then r.aurasRead=false;break end
            if aura==nil then break end
            if type(aura)~="table" then r.aurasRead=false;break end
            name,stacks,spellID=aura.name,aura.applications,aura.spellId
        else
            local ok
            ok,name,stacks,spellID=gearCall(function()
                local n,_,count,_,_,_,_,_,_,id=UnitAura("player",index,filter)
                return n,count,id
            end)
            if not ok then r.aurasRead=false;break end
            if name==nil then break end
        end
        if not gearText(name) then r.aurasRead=false;break end
        r.auras[#r.auras+1]={name=gearText(name),stacks=gearCount(stacks,1000),spellID=U.ID(spellID) and spellID or nil,filter=filter}
        if index==80 then r.aurasRead=false;r.aurasTruncated=true end
    end end
    if not r.aurasRead then r.unavailable[#r.unavailable+1]="auras" end
    return r
end

function G:ExportEquipment()
    local report,err=self:EquipmentReport()
    if not report then return nil,err end
    local json=U.JSON(report)
    -- One explicit report per character. WoW flushes SavedVariables on reload/logout.
    self.state.char.equipmentExportJSON=json
    Q.UI:Export(json,Q.Locale.Translate("Мой шмот сохранён — /reload, затем напиши «готово»"))
    if _G.DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(Q.Locale.Translate("QuestPilot: снимок экипировки сохранён. Сделай /reload и напиши в чате «готово». Можно также скопировать текст из окна."))
        if report.pendingItems>0 then DEFAULT_CHAT_FRAME:AddMessage(Q.Locale.Translate("QuestPilot: часть предметов ещё загружается. Через несколько секунд повтори /qp gear перед /reload.")) end
    end
    return report
end

function G:Diagnostics(snapshot,knowledge)
    local api=_G.C_QuestLog or {}
    local caps={}
    for _,name in ipairs({"GetInfo","GetQuestObjectives","IsOnQuest","IsComplete","GetTitleForQuestID","GetAllCompletedQuestIDs","IsQuestFlaggedCompleted","GetNextWaypoint","GetNextWaypointForMap","GetQuestsOnMap"}) do
        caps[name]=type(api[name])=="function"
    end
    caps.GetQuestUiMapID=type(_G.GetQuestUiMapID)=="function"
    caps.IsQuestComplete=type(_G.IsQuestComplete)=="function"
    for _,name in ipairs({"GetMapRectOnMap","GetWorldPosFromMapPos","GetMapPosFromWorldPos"}) do
        caps[name]=_G.C_Map and type(C_Map[name])=="function" or false
    end
    local head=Q:CurrentTask()
    local classes={}
    for _,route in ipairs(Q.classJourneys or {}) do
        classes[#classes+1]={goal=route.id,inJournal=route.inJournal,done=route.done,issue=route.issue,
            current=route.current and route.current.id,status=route.current and route.current.status,
            task=route.task and {id=route.task.id,action=route.task.action,location=route.task.location}}
    end
    return {format="QuestPilotDiagnostics",schema=1,version=Q.version,build=snapshot.build,interface=snapshot.interface,
        locale=snapshot.locale,level=snapshot.level,classID=snapshot.classID,raceID=snapshot.raceID,
        capabilities=caps,positionAvailable=snapshot.position~=nil,inInstance=snapshot.inInstance,
        instanceType=snapshot.instanceType,questCount=#U.Keys(snapshot.quests),historyKnown=snapshot.historyKnown,
        provider=knowledge.source,providerProblem=knowledge.problem,indexReady=knowledge.ready,areaMapCount=#U.Keys(knowledge.areaMaps),
        journalCoverage=knowledge:JournalCoverage(snapshot,self.state.char.preferences),
        authoredRoute=Q.Authored.Report(snapshot),
        currentGoal=head and {id=head.id,action=head.action,location=head.location},
        classRoutes=classes,activeJourney=U.Copy(self.state.char.journey),
        mapDisplay=Q.Map:Diagnostics(),nameplateDisplay=Q.Nameplates:Diagnostics(),
        shortestPath={available=Q.PathBridge:API()~=nil,active=Q.PathBridge:Active(),following=Q.PathBridge.follow==true,
            lastReason=Q.PathBridge.lastReason},
        persistence={loadCount=self.state.char.loadCount,lastLogout=self.state.char.lastLogout,
            lastLoad=self.state.char.lastLoad},errors=Q.errors,performance=Q.performance or {},
        liveAcceptance="Not established by offline tests"}
end
