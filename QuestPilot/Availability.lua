local _, Q = ...
local U, A = Q.Util, {}
Q.Availability = A

function A.Evaluate(id, fact, snapshot, preferences)
    local reasons, missing, uncertain = {}, {}, false
    local function result(status) return {status=status,reasons=reasons,missing=missing,uncertain=uncertain} end
    local function add(code, detail, unknown)
        reasons[#reasons+1]={code=code,detail=detail}
        if unknown then uncertain=true end
    end
    local log=snapshot.quests[id]
    local completed=snapshot.completed or {}
    if not log and completed[id] and not (snapshot.offered and snapshot.offered[id]) and not (fact and fact.repeatable) then return result("completed") end
    if Q.State.IsSkipped(preferences,id) then add("skippedChain");return result("deferred") end
    local deferred=preferences.deferred and preferences.deferred[id]
    if deferred then add(deferred.reason); return result("deferred") end
    if log then return result(log.ready and "ready" or "active") end
    if snapshot.offered and snapshot.offered[id] then return result("available") end
    if not fact then add("missing",nil,true); return result("unknown") end
    if completed[id]==nil and not snapshot.historyKnown then add("historyUnknown",nil,true) end
    if fact.minLevel and snapshot.level and snapshot.level<fact.minLevel then add("level",fact.minLevel) end
    if fact.maxLevel and fact.maxLevel>0 and snapshot.level and snapshot.level>fact.maxLevel then add("maxLevel",fact.maxLevel) end
    if fact.faction and snapshot.faction and fact.faction~=snapshot.faction then add("faction",fact.faction) end
    if fact.classMask and fact.classMask~=0 then
        local match=U.MaskMatches(fact.classMask,snapshot.classID)
        if match==false then add("classGate") elseif match==nil then add("conditionUnknown",nil,true) end
    end
    if fact.raceMask and fact.raceMask~=0 then
        local match=U.RaceMatches(fact.raceMask,snapshot.raceID)
        if match==nil then add("raceUnknown",nil,true)
        elseif match==false then add("race") end
    end
    local function requirement(qid, activeAllowed)
        if completed[qid] or (activeAllowed and snapshot.quests[qid]) then return true end
        if snapshot.historyKnown or completed[qid]==false then return false end
        return nil
    end
    for _, qid in ipairs(fact.preAll or {}) do
        local status
        if qid<0 then status=snapshot.quests[-qid]~=nil else status=requirement(qid) end
        if status~=true then
            missing[#missing+1]=math.abs(qid)
            add(status==false and "prerequisite" or "historyUnknown",math.abs(qid),status==nil)
        end
    end
    if fact.preAny and #fact.preAny>0 then
        local found, unknown=false,false
        for _, qid in ipairs(fact.preAny) do
            local status
            if qid<0 then status=snapshot.quests[-qid]~=nil else status=requirement(qid) end
            if status then found=true elseif status==nil then unknown=true end
        end
        if not found then
            for _, qid in ipairs(fact.preAny) do missing[#missing+1]=qid end
            add(unknown and "historyUnknown" or "alternatives", table.concat(fact.preAny,", "),unknown)
        end
    end
    for _, qid in ipairs(fact.exclusive or {}) do
        if snapshot.quests[qid] or completed[qid] then add("exclusive",qid) end
    end
    for _, key in ipairs({"nextQuest","breadcrumb","untilCompleted"}) do
        local qid=fact[key]
        if qid and (completed[qid] or (key~="untilCompleted" and snapshot.quests[qid])) then add("exclusive",qid) end
    end
    if fact.disabledBy and snapshot.quests[fact.disabledBy] then add("exclusive",fact.disabledBy) end
    if fact.parent and not snapshot.quests[fact.parent] then add("parent",fact.parent) end
    if fact.startsWith and requirement(fact.startsWith,true)~=true then
        add("prerequisite",fact.startsWith,requirement(fact.startsWith,true)==nil); missing[#missing+1]=fact.startsWith
    end
    for _, item in ipairs(fact.requiredItems or {}) do
        local count=(snapshot.items or {})[item]
        if count==nil then add("conditionUnknown",item,true) elseif count<1 then add("item",item) end
    end
    if fact.requiredSpell then
        local known=(snapshot.spells or {})[fact.requiredSpell]
        if known==nil then add("conditionUnknown",fact.requiredSpell,true) elseif not known then add("spell",fact.requiredSpell) end
    end
    if fact.skill and fact.skill[1] and fact.skill[2] then
        local rank=(snapshot.skills or {})[fact.skill[1]]
        if rank==nil then add("conditionUnknown",fact.skill[1],true) elseif rank<fact.skill[2] then add("skill",fact.skill[1]) end
    end
    for _, key in ipairs({"minRep","maxRep"}) do
        local req=fact[key]
        if req and req[1] and req[2] then
            local value=(snapshot.reputations or {})[req[1]]
            if value==nil then add("conditionUnknown",req[1],true)
            elseif (key=="minRep" and value<req[2]) or (key=="maxRep" and value>=req[2]) then add("reputation",req[1]) end
        end
    end
    if fact.otherRequirements then add("conditionUnknown",nil,true) end
    for _, reason in ipairs(reasons) do
        if reason.code~="historyUnknown" and reason.code~="raceUnknown" and reason.code~="conditionUnknown" then return result("blocked") end
    end
    if uncertain then return result("unknown") end
    uncertain=fact.confidence~="verified"
    return result("candidate")
end

function A.Describe(result)
    local text={Q.L[result.status]}
    for _, r in ipairs(result.reasons) do text[#text+1]=Q.L[r.code] .. (r.detail and (": " .. tostring(r.detail)) or "") end
    return table.concat(text,"; ")
end
