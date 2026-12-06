local _, Q = ...
local U, O = Q.Util, {}
Q.Observations=O

function O.New(state)
    return setmetatable({state=state,last={},previous=nil}, {__index=O})
end

function O:Record(kind,id,snapshot,detail)
    if not self.state.char.preferences.record then return end
    local event={kind=kind,questID=U.ID(id) and id or nil,at=U.Timestamp(),build=snapshot.build,
        level=snapshot.level,classID=snapshot.classID,raceID=snapshot.raceID,locale=snapshot.locale,
        position=U.Location(snapshot.position) and U.Copy(snapshot.position) or nil,detail=detail}
    -- No name, GUID, account, chat or character key leaves the store in exported records.
    local key=kind .. ":" .. tostring(id)
    local signature=U.JSON(detail or {})
    if self.last[key] and self.last[key].signature==signature and U.Now()-self.last[key].time<3 then return end
    self.last[key]={signature=signature,time=U.Now()}
    local records=self.state.char.observations
    records[#records+1]=event
    while #records>1000 do table.remove(records,1) end
end

function O:Diff(snapshot)
    if self.previous then
        for id,log in pairs(snapshot.quests) do
            local old=self.previous.quests[id]
            if old and U.JSON(old.objectives)~=U.JSON(log.objectives) then
                self:Record("progress",id,snapshot,{objectives=log.objectives,title=log.title})
            end
        end
    end
    self.previous=snapshot
end

function O:Export()
    return U.JSON({format="QuestPilotObservations",schema=1,addonVersion=Q.version,
        notice="Player positions are observations, not exact entity positions. Ordering does not prove prerequisites.",
        records=self.state.char.observations})
end
