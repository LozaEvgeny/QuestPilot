local _,Q=...
local U,H=Q.Util,{}
Q.Hints=H
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function words(v) return v and T(v.ru,v.en) or nil end

-- Hint browsing is independent of a deferred route and of the HUD's current
-- quest. Use only this card's live objectives, never the player's current target.
function H.Creatures(task,k,s)
    if not task or task.action~="objective" then return {} end
    local log=s.quests[task.id]
    if not log or log.ready or log.failed then return {} end
    local view=U.Copy(s);view.quests={[task.id]=log}
    local out=Q.Guide.PreviewNPCs(task,k,view,{excluded={},deferred={}})
    for _,row in ipairs(out) do
        row.details=Q.Guide.PreviewDetails(task,row.id,k,view)
    end
    return out
end

-- Read-only presentation: never change the planner, journal, completion or intent.
function H.Card(id,k,s,p)
    if not U.ID(id) or not k or not s then return end
    local log=(s.quests or {})[id]
    local authored=Q.QuestHints[id]
    local mechanic=Q.DungeonMechanics and Q.DungeonMechanics[id]
    local action=log and (log.ready and "turnin" or "objective") or (s.completed or {})[id] and "completed" or "accept"
    local fact=Q.Dungeons:Fact(id,k)
    local related=Q.Walkthroughs and Q.Walkthroughs:Catalog(k)[id]
    if not log and not fact and not authored and not mechanic and not related then return end
    local detail=authored and authored[action]
    local task={id=id,action=action,title=Q.Journeys.Name(id,k,s),journey=true}
    local point
    if action~="completed" then
        local points,ambiguous=Q.Dungeons:Locations(id,action,k,s,p)
        if not ambiguous then point=Q.Navigation.Nearest(points or {},s.position) end
        task.location=point
        task.indoor=detail and detail.indoor or Q.Dungeons:IsIndoor(id,action,s)
        if task.indoor then task.location=nil end
        task.instruction=Q.Dungeons:Instruction(id,action,s)
        Q.Dungeons:AdjustTask(task,k,s)
    end
    local hyjalNote=Q.Locale.Catalog("HyjalData").notes[id]
    if hyjalNote then
        authored=authored or {summary={ru="Цепочка Хиджала. Прогресс — по журналу и реальной сдаче.",en="Hyjal chain; progress follows your quest log."},source=Q.Guide.WowheadURL("quest",id)}
    end
    local brief=action~="completed" and Q.Guide.Brief(task,s,k,p) or {}
    local card={id=id,action=action,title=task.title,task=task,curated=authored~=nil or mechanic~=nil,
        summary=words(authored and authored.summary),answer=words(detail and detail.answer) or brief.instruction,
        where=words(detail and detail.where) or brief.destination,tip=words(detail and detail.tip),
        itemID=detail and detail.itemID,nodes=detail and detail.nodes,source=authored and authored.source,
        location=not task.indoor and task.location or nil,inJournal=log~=nil,failed=log and log.failed}
    if mechanic then
        card.source=mechanic.source
        card.notice=not card.failed and words(mechanic.notice and mechanic.notice[action]) or nil
        card.summary=card.summary or T("Пошаговая подсказка. Цели ниже обновляются по твоему журналу.","Step-by-step guidance. Objectives below follow your quest log.")
    end
    if task.mechanicStage then card.answer=task.instruction;card.itemID=task.mechanicItem end
    if detail and detail.point and not card.location and not task.indoor then
        card.location=U.Copy(detail.point);card.location.confidence="published"
        card.task.location=U.Copy(card.location)
    end
    card.rows=Q.Guide.ObjectiveRows(task,s)
    if not card.summary then
        card.summary=T("Подсказка по текущему этапу задания и целям из твоего журнала.",
            "Guidance for the current quest stage and objectives from your journal.")
    end
    if action=="completed" then
        card.answer=T("Задание уже сдано.","This quest has been turned in.")
        card.where="";card.location=nil;card.nodes=nil
    elseif not fact and not authored and not mechanic then
        card.answer=T("Для этого этапа цепочки в установленной базе нет записи. Проверь название и условия у NPC или по ссылке Wowhead; место и способ выполнения пока не подтверждены.",
            "The installed database has no record for this chain step. Check its name and requirements with the NPC or Wowhead; its location and mechanic are unconfirmed.")
        card.location=nil;card.task.location=nil
    elseif log and log.failed then
        card.answer=T("Задание провалено. Проверь условия повторного получения в журнале.",
            "This quest failed. Check your journal for how to restart it.")
        card.location=nil;card.task.location=nil;card.nodes=nil;card.itemID=nil
    end
    if action~="objective" or card.failed then card.tip=nil end
    -- Generic pickup/turn-in guidance includes a real NPC name when available.
    local npc=action~="completed" and Q.Guide.NPC(task,k,s)
    if npc and not (detail and detail.answer) then
        card.answer=T(action=="accept" and "Поговори с " or "Сдай задание: ",
            action=="accept" and "Talk to " or "Turn in to: ") .. U.Text(npc.name) .. "."
    end
    if not card.itemID and action=="objective" and not card.failed and not task.mechanicStage then
        local items=fact and fact.targets and fact.targets[3]
        if items and #items==1 then card.itemID=items[1][1] end
    end
    if not card.nodes then
        local icon=card.itemID and "Interface\\Icons\\INV_Misc_Book_09" or "Interface\\Icons\\INV_Misc_Map_01"
        card.nodes={{title={ru=card.where or "",en=card.where or ""},
            body={ru=card.answer or "",en=card.answer or ""},icon=icon}}
    end
    card.stage=T(action=="objective" and "Выполнить" or action=="turnin" and "Сдать" or action=="completed" and "Сдано" or "Получить",
        action=="objective" and "Complete" or action=="turnin" and "Turn in" or action=="completed" and "Turned in" or "Accept")
    card.creatures=H.Creatures(task,k,s)
    card.answer=card.answer or T("Открой описание задания в журнале.","Read the quest description in your journal.")
    if Q.Walkthroughs then card.sections=Q.Walkthroughs:Sections(card,k,s,p) end
    card.coordinatePoints={}
    if action~="completed" and not card.failed then
        local function add(point)
            if U.Location(point) then card.coordinatePoints[#card.coordinatePoints+1]=U.Copy(point) end
        end
        add(card.location)
        if detail and not detail.indoor then add(detail.point) end
        for _,v in ipairs(Q.Walkthroughs and Q.Walkthroughs:CoordinatePoints(id) or {}) do add(v) end
    end
    return card
end

-- Only link coordinates backed by a point with an explicit map. Never infer a
-- map from the player's position: one walkthrough may visit several zones.
function H.CoordinateText(value,points,link)
    if not U.Safe(value) or type(value)~="string" then return "" end
    -- Accept already-escaped display strings, but never trust embedded links.
    local text=U.Text((value:gsub("||","|")))
    local function matches(coordinate,number,display)
        local precision=#(display:match("%.([0-9]+)") or "")
        return math.abs(coordinate*100-number)<=.5*10^(-precision)+.0000001
    end
    -- ASCII digits only: Lua 5.1 locale-sensitive %d can match UTF-8 bytes.
    local result=text:gsub("()([0-9]+%.?[0-9]*)%s*,%s*([0-9]+%.?[0-9]*)()",function(first,x,y,last)
        local original=text:sub(first,last-1)
        if #x>6 or #y>6 or text:sub(first-1,first-1):find("[0-9%.%-%/]")
            or text:sub(last,last):find("[0-9%/]") then return original end
        local nx,ny=tonumber(x),tonumber(y)
        if not nx or not ny or nx>100 or ny>100 then return original end
        local found
        for _,point in ipairs(points or {}) do
            if U.Location(point) and matches(point.x,nx,x) and matches(point.y,ny,y) then
                if found and found.mapID~=point.mapID then return original end -- ambiguous zone
                found=found or point
            end
        end
        if not found then return original end
        -- A trailing sentence period belongs outside the clickable label.
        local suffix=y:sub(-1)=="." and "." or ""
        if suffix~="" then original=original:sub(1,-2) end
        return link(original,found)..suffix
    end)
    return result
end

function H.HasCoordinate(card,point)
    if not card or card.failed or card.action=="completed" or not U.Location(point) then return false end
    local function contains(points)
        for _,p in ipairs(points or {}) do
            if U.Location(p) and p.mapID==point.mapID and math.abs(p.x-point.x)<.0000001 and math.abs(p.y-point.y)<.0000001 then return true end
        end
    end
    if contains(card.coordinatePoints) then return true end
    for _,section in ipairs(card.sections or {}) do if contains(section.coordinatePoints) then return true end end
    return false
end

-- Validate native map tiling before allocating textures. No remote images.
function H.MapTiles(point,width,height)
    if not U.Location(point) then return end
    local api=_G.C_Map or {}
    local layers=U.Call(api.GetMapArtLayers,point.mapID)
    local layer=type(layers)=="table" and layers[1]
    if type(layer)~="table" then return end
    local lw,lh,tw,th=layer.layerWidth,layer.layerHeight,layer.tileWidth,layer.tileHeight
    for _,n in ipairs({lw or false,lh or false,tw or false,th or false}) do
        if not U.Number(n) or n<=0 or n>32768 then return end
    end
    local cols,rows=math.ceil(lw/tw),math.ceil(lh/th)
    if cols*rows>64 then return end
    local textures=U.Call(api.GetMapArtLayerTextures,point.mapID,1)
    if type(textures)~="table" or #textures<cols*rows then return end
    local scale=math.min(width/lw,height/lh)
    local out={width=lw*scale,height=lh*scale,tiles={}}
    for row=0,rows-1 do for col=0,cols-1 do
        local file=textures[row*cols+col+1]
        if not U.ID(file) then return end
        local w,h=math.min(tw,lw-col*tw),math.min(th,lh-row*th)
        out.tiles[#out.tiles+1]={file=file,x=col*tw*scale,y=row*th*scale,w=w*scale,h=h*scale,u=w/tw,v=h/th}
    end end
    return out
end
