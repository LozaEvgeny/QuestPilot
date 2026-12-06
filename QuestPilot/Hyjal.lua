local _,Q=...
local U,H=Q.Util,{}
Q.Hyjal=H

function H.IDs(k)
    if H.provider==k and H.ready==(k and k.ready) and H.revision==(k and k.revision) and H.ids then return H.ids end
    local ids,seen={},{}
    local function add(id,depth)
        if not U.ID(id) or seen[id] or depth>24 or #ids>=500 then return end
        seen[id]=true;ids[#ids+1]=id
        local f=k and k:Get(id)
        if not f then return end
        for _,list in ipairs({f.preAll or {},f.preAny or {}}) do for _,pre in ipairs(list) do add(math.abs(pre),depth+1) end end
        add(f.parent,depth+1);add(f.startsWith,depth+1)
    end
    for _,id in ipairs(Q.Locale.Catalog("HyjalData").ids) do add(id,0) end
    for _,card in ipairs(Q.Locale.Catalog("HyjalData").featured) do add(card.id,0) end
    table.sort(ids);H.provider=k;H.ready=k and k.ready;H.revision=k and k.revision;H.ids=ids;H.allowed=seen
    return ids
end
function H.Contains(id,k) H.IDs(k);return U.ID(id) and H.allowed[id]==true end
function H.Feature(id) for _,v in ipairs(Q.Locale.Catalog("HyjalData").featured) do if v.id==id then return v end end end
function H.Text(value)
    if type(value)~="string" then return "" end
    -- Provider objective text contains WoW plural tokens; do not expose their
    -- grammar syntax in a plain FontString or allow embedded hyperlinks.
    return U.Text((value:gsub("|4([^;]+);",function(forms) return forms:match("([^:]+)$") end)))
end
function H.Delivery(note,fact)
    if not note or not note.delivery or not fact or fact.trigger then return false end
    for _,targets in pairs(fact.targets or {}) do if next(targets) then return false end end
    return true
end

function H.Availability(id,fact,s,p)
    local snapshot=s
    if s.dialogOffers and s.dialogOffers[id]==true then
        -- Only this explicit chain/catalog entry sees the server's offer.
        -- Never inject all gossip into the ambient leveling candidate list.
        snapshot={};for key,value in pairs(s) do snapshot[key]=value end
        snapshot.offered={[id]=true}
    end
    local result=Q.Availability.Evaluate(id,fact,snapshot,p)
    if fact and fact.raceMask==Q.Locale.Catalog("HyjalData").disputedRaceMasks[id]
        and Q.Locale.Catalog("HyjalData").disputedRaceMasks[id] and result.status=="blocked"
        and #result.reasons==1 and result.reasons[1].code=="race" then
        result.status="candidate";result.uncertain=true;result.verifyAtNPC=true
    end
    return result
end

-- Display the full dependency graph even when a provider's downstream race
-- restriction is disputed. Routing still checks the ACTUAL current step.
function H.Sequence(id,k,s,p,displayAll)
    local rows,seen,visiting,issue={},{},{}
    local function visit(qid,depth,acceptOnly)
        if depth>24 or #rows>=100 then issue="limit";return end
        if visiting[qid] then issue="cycle";return end
        if seen[qid] then if not acceptOnly then seen[qid].acceptOnly=false end;return end
        visiting[qid]=true
        local f=k:Get(qid)
        if not f and not s.quests[qid] and not s.completed[qid] then issue="missing" end
        if f and (displayAll or not s.quests[qid] and not s.completed[qid] and (s.dialogOffers or {})[qid]~=true) then
            for _,pre in ipairs(f.preAll or {}) do visit(math.abs(pre),depth+1,pre<0) end
            local choice
            for _,pre in ipairs(f.preAny or {}) do
                if pre>0 and s.completed[pre] or pre<0 and s.quests[-pre] then choice=pre;break end
            end
            if not choice then choice=k:Needed({preAny=f.preAny or {}},s,p)[1] end
            choice=choice or (f.preAny or {})[1]
            if choice then visit(math.abs(choice),depth+1,choice<0) end
            if U.ID(f.parent) then visit(f.parent,depth+1,true) end
            if U.ID(f.startsWith) then visit(f.startsWith,depth+1,true) end
        end
        visiting[qid]=nil
        local row={id=qid,fact=f,acceptOnly=acceptOnly==true,title=Q.Journeys.Name(qid,k,s)}
        row.done=not s.quests[qid] and s.completed[qid]==true and not (f and f.repeatable) or row.acceptOnly and s.quests[qid]~=nil
        rows[#rows+1]=row;seen[qid]=row
    end
    visit(id,0,false);return rows,issue
end

function H.Reasons(status,k,s)
    local lines={}
    for _,r in ipairs(status and status.reasons or {}) do
        local label=Q.L[r.code] or r.code
        if r.code=="level" then label=Q.Locale.Translate("Нужен уровень ")..tostring(r.detail)
        elseif U.ID(r.detail) then label=label..": "..Q.Journeys.Name(r.detail,k,s) end
        lines[#lines+1]=U.Text(label)
    end
    return table.concat(lines,"; ")
end

function H.AdjustTask(task,k,s)
    local note=task and Q.Locale.Catalog("HyjalData").notes[task.id]
    local log=task and s.quests[task.id]
    if not note or task.action~="objective" or not log or log.ready or log.failed then return end
    local f=k:Get(task.id)
    if note.text then task.instruction=note.text end
    if H.Delivery(note,f) then
        task.location=f and Q.Navigation.Nearest(k:Givers(f.finishers),s.position) or nil
        task.hyjalDelivery=true
        if not task.instruction then
            local words={};for _,line in ipairs(f.texts or {}) do words[#words+1]=H.Text(line) end
            task.instruction=table.concat(words,"\n")
        end
    end
    if note.point and not U.Location(task.location) then task.location=U.Copy(note.point) end
    if note.npc and H.Actor(task,k,s) and not U.Location(task.location) then
        local points={};for _,point in ipairs(k:Spawns("Npc",note.npc)) do if point.mapID==2482 then points[#points+1]=point end end
        task.location=Q.Navigation.Nearest(points,s.position)
    end
    if note.item then task.mechanicItem=note.item;task.mechanicStage="hyjal-item" end
end

function H.Actor(task,k,s)
    local note=task and Q.Locale.Catalog("HyjalData").notes[task.id]
    local log=task and s.quests[task.id]
    if not note or task.action~="objective" or not log or log.ready or log.failed then return end
    local f=k:Get(task.id)
    if note.npc then
        -- These event credits omit their real targets from QuestieDB. Bind the
        -- reviewed actor to the supplied quest item, not an arbitrary map point.
        if not f or f.sourceItem~=note.item then return end
        for _,targets in pairs(f.targets or {}) do if next(targets) then return end end
        local any,unfinished=false,false
        for _,o in ipairs(log.objectives or {}) do any=true;if not o.finished then unfinished=true end end
        if any and not unfinished then return end
        local name=k:Read("Npc",note.npc,"name")
        if Q.Automation.TargetMacro(name) then return {id=note.npc,name=name,role=note.actorRole} end
        return
    end
    if not H.Delivery(note,f) then return end
    local group=f and f.finishers
    if not group or #(group[1] or {})~=1 or #(group[2] or {})>0 then return end
    local id=group[1][1];local name=k:Read("Npc",id,"name")
    if U.ID(id) and Q.Automation.TargetMacro(name) then return {id=id,name=name,role=Q.Locale.Translate("Доставь и поговори")} end
end

function H.Route(id,k,s,p)
    if not s or not H.Contains(id,k) then return end
    local rows,issue=H.Sequence(id,k,s,p)
    local out={kind="hyjal",id=id,title=Q.Journeys.Name(id,k,s),rows=rows,issue=issue,done=true}
    for _,row in ipairs(rows) do if not row.done then out.current=row;out.done=false;break end end
    if out.done then out.message=Q.Locale.Translate("Цепочка завершена. Выбери следующую в «Полезные квесты → Хиджал».");return out end
    local row=out.current;local f=row.fact;local log=s.quests[row.id]
    row.status=H.Availability(row.id,f,s,p)
    row.action=log and (log.ready and "turnin" or "objective") or "accept"
    if issue then out.message=Q.Locale.Translate("Не хватает проверенных связей цепочки. Посмотри этапы и источник; неизвестный предквест не считается сданным.");return out end
    local status=row.status.status
    if p.excluded[row.id] or status=="deferred" or status=="blocked" or status=="unknown" or log and log.failed then
        out.message=log and log.failed and Q.Locale.Translate("Задание провалено: проверь условия повторного получения.")
            or Q.Locale.Translate("Этап пока недоступен: ")..H.Reasons(row.status,k,s)
        if p.excluded[row.id] then out.message=Q.Locale.Translate("Задание исключено из маршрута. Верни его через меню исключений, если хочешь продолжить.") end
        return out
    end
    local points,ambiguous=Q.Dungeons:Locations(row.id,row.action,k,s,p)
    local point=not ambiguous and Q.Navigation.Nearest(points or {},s.position) or nil
    local task={id=row.id,action=row.action,title=row.title,location=point,journey=true,hyjalGoal=id,
        confidence=point and point.confidence,source=point and point.source}
    task.instruction=Q.Dungeons:Instruction(row.id,row.action,s)
    Q.Dungeons:AdjustTask(task,k,s)
    if row.action=="accept" and row.status.verifyAtNPC then
        task.verifyAtNPC=true
        task.instruction=Q.Locale.Translate("Поговори с указанным квестгивером и проверь задание. В базе спорное ограничение по расе; доступность подтвердится, когда NPC предложит его.")
    end
    if not task.instruction and row.action=="objective" then
        local goals={}
        for _,o in ipairs(log.objectives or {}) do if not o.finished and o.text then goals[#goals+1]=H.Text(o.text) end end
        if #goals==0 then for _,line in ipairs(f and f.texts or {}) do goals[#goals+1]=H.Text(line) end end
        task.instruction=#goals>0 and table.concat(goals,"\n") or Q.Locale.Translate("Прочитай цели задания в журнале. Точная механика в базе не описана.")
    end
    if not U.Location(task.location) then
        task.instruction=(task.instruction or Q.Locale.Translate("Проверь описание задания."))..Q.Locale.Translate("\nТочная точка не подтверждена; ориентируйся по журналу.")
    end
    out.task=task;return out
end

function H.Catalog(k,s,p,featured,query,hideDone)
    local rows={};query=query or ""
    local source=featured and Q.Locale.Catalog("HyjalData").featured or H.IDs(k)
    for _,entry in ipairs(source) do
        local id=type(entry)=="table" and entry.id or entry
        local f=k:Get(id);local card=featured and entry or H.Feature(id)
        if f or card then
            local name=featured and entry.title or Q.Journeys.Name(id,k,s)
            local words={name,f and f.name or "",card and card.summary or "",tostring(id)}
            local reward=Q.Locale.Catalog("HyjalData").rewards[id]
            if reward then
                words[#words+1]=reward.title;words[#words+1]=reward.purpose
                for _,item in ipairs(reward.items) do
                    words[#words+1]=item.name;words[#words+1]=item.benefit
                    words[#words+1]=U.Call(_G.GetItemInfo or _G.C_Item and C_Item.GetItemInfo,item.id) or ""
                end
            end
            for _,group in ipairs({f and f.starters or {},f and f.finishers or {}}) do
                for _,npc in ipairs(group[1] or {}) do words[#words+1]=k:Read("Npc",npc,"name") or "" end
            end
            local done=s.completed[id] and not s.quests[id] and not (f and f.repeatable)
            if (not hideDone or not done) and Q.DungeonBrowser.Search(table.concat(words," "),query) then
                rows[#rows+1]={id=id,title=name,level=f and f.minLevel or card and card.level,done=done,
                    status=H.Availability(id,f,s,p)}
            end
        end
    end
    if not featured then table.sort(rows,function(a,b) if a.level~=b.level then return (a.level or 0)<(b.level or 0) end;return a.id<b.id end) end
    return rows
end
