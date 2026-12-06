local _,Q=...
local U,R=Q.Util,{}
Q.Routes=R

function R.Applicable(pack,snapshot)
    if pack.confidence~="verified" or pack.build~=snapshot.build then return false end
    if pack.minLevel and snapshot.level<pack.minLevel or pack.maxLevel and snapshot.level>pack.maxLevel then return false end
    if pack.classMask and U.MaskMatches(pack.classMask,snapshot.classID)~=true then return false end
    if pack.raceMask and (not snapshot.raceID or snapshot.raceID>8 or U.MaskMatches(pack.raceMask,snapshot.raceID)~=true) then return false end
    return true
end

function R.Candidates(snapshot,preferences)
    local out={}
    if preferences.mode~="speed" then return out end
    for _,pack in ipairs(Q.RoutePacks or {}) do
        if R.Applicable(pack,snapshot) then
            for _,step in ipairs(pack.steps or {}) do
                if not snapshot.completed[step.questID] then out[#out+1]=step.questID end
            end
        end
    end
    return out
end

function R.Bonus(task,snapshot,preferences)
    if preferences.mode~="speed" then return 0 end
    for _,pack in ipairs(Q.RoutePacks or {}) do
        if R.Applicable(pack,snapshot) then
            for _,step in ipairs(pack.steps or {}) do
                local log=snapshot.quests[step.questID]
                local passed=snapshot.completed[step.questID] or (step.action=="accept" and log)
                    or (step.action=="objective" and log and log.ready) or preferences.deferred[step.questID] or preferences.excluded[step.questID]
                if not passed then
                    if task.id==step.questID and task.action==step.action then return 0.35,pack.name,step.seconds end
                    break -- An unavailable authored step never blocks the ordinary planner.
                end
            end
        end
    end
    return 0
end
