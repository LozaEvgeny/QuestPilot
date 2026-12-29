local _,Q=...
local U,F=Q.Util,{}
Q.Farming=F

function F.Get(id)
    if not U.ID(id) then return end
    for _,card in ipairs(Q.Locale.Catalog("FarmingData").cards) do if card.id==id then return card end end
end

function F.Active()
    local p=Q.state and Q.state.char.waypoint
    return p and F.Get(p.farmID)
end

function F.Band(card,s)
    if not U.Number(card.level) or not U.Number(s.level) then return "unknown" end
    -- The author's starting level is guidance, not an equip/quest requirement.
    -- Offer the next level explicitly; do not call a five-level-old grind current.
    if card.level==s.level+1 then return "soon" end
    if card.level>s.level then return "later" end
    if s.level-card.level<=3 then return "now" end
    return "lower"
end

-- Compare only points on the player's actual zone map. Cross-map coordinates
-- cannot establish proximity, and opening another world map is not movement.
function F.LocalDestination(card,s)
    local from=s and s.position
    if not U.Location(from) then return end
    local best,index,cost
    for i,destination in ipairs(card.destinations or {}) do
        local point=destination.point
        if U.Location(point) and point.mapID==from.mapID then
            local distance=Q.Navigation.Cost(from,point)
            if not cost or distance<cost then best,index,cost=destination,i,distance end
        end
    end
    return best,index,cost
end

function F.LocalityText(card,s)
    if not U.Location(s and s.position) then return Q.Locale.Translate("Твоя зона неизвестна") end
    if F.LocalDestination(card,s) then return Q.Locale.Translate("В твоей зоне") end
    if F.InCurrentZone(card,s) then return Q.Locale.Translate("В твоей зоне; точка не подтверждена") end
    if #(card.destinations or {})>0 then return Q.Locale.Translate("Другая зона") end
    return Q.Locale.Translate("Расположение не подтверждено")
end

-- Reviewed zone-only metadata establishes locality, never a route or distance.
-- Keep this independent of translated names and of the currently opened map.
function F.InCurrentZone(card,s)
    if not U.Location(s and s.position) then return false end
    if F.LocalDestination(card,s) then return true end
    return #(card.destinations or {})==0 and U.ID(card.zoneMapID) and card.zoneMapID==s.position.mapID or false
end

function F.BandText(card,s)
    return Q.Locale.Translate(({now="Подходит по рекомендации",soon="Можно попробовать на уровень раньше",
        later="На будущее",lower="Проще, меньше опыта",unknown="Уровень не указан"})[F.Band(card,s)])
end

function F.List(s,query,all,category)
    local out,locality={},{}
    -- An explicit name search is a catalog lookup, not a level recommendation.
    local searching=type(query)=="string" and query:find("%S")~=nil
    for _,card in ipairs(Q.Locale.Catalog("FarmingData").cards) do
        local band=F.Band(card,s)
        local appropriate=(band=="now" or band=="soon") and (not card.faction or card.faction==s.faction)
        local names={}
        for _,entry in ipairs(card.creatures or {}) do
            names[#names+1]=entry.name.." "..(Q.FarmingEnglishNPCs[entry.id] or entry.englishName or "")
        end
        if (all or searching or appropriate) and (not category or card.category==category)
            and (not query or query=="" or Q.DungeonBrowser.Search(card.title.." "..card.zone.." "..card.body.." "..card.note.." "..(card.searchAliases or "").." "..table.concat(names," "),query)) then
            out[#out+1]=card
            local _,index,cost=F.LocalDestination(card,s)
            locality[card]={rank=(index or F.InCurrentZone(card,s)) and 0 or 1,cost=cost or math.huge}
        end
    end
    local order={now=1,soon=2,lower=3,later=4,unknown=5}
    table.sort(out,function(a,b)
        if searching then
            local directA=Q.DungeonBrowser.Search(a.title.." "..a.zone,query)
            local directB=Q.DungeonBrowser.Search(b.title.." "..b.zone,query)
            if directA~=directB then return directA end
        end
        -- All-level browsing also puts local farms first, including cards whose
        -- author level is unknown. This does not claim that they are level-safe.
        if locality[a].rank~=locality[b].rank then return locality[a].rank<locality[b].rank end
        -- The explicit level filter still admits only -3/+1 author levels.
        if not all and not searching then
            local gapA,gapB=math.abs(s.level-a.level),math.abs(s.level-b.level)
            if gapA~=gapB then return gapA<gapB end
        end
        local x,y=order[F.Band(a,s)],order[F.Band(b,s)]
        if x~=y then return x<y end
        if a.level~=b.level and a.level and b.level then
            if F.Band(a,s)=="later" then return a.level<b.level end
            return a.level>b.level
        end
        if locality[a].cost~=locality[b].cost then return locality[a].cost<locality[b].cost end
        return a.id<b.id
    end)
    return out
end

function F.Destination(card,index)
    index=index or 1
    if not card or not U.ID(index) then return end
    local destination=card.destinations and card.destinations[index]
    if destination and U.Location(destination.point) then return destination,index end
end

function F.Task(card,index)
    local destination,selected=F.Destination(card,index)
    if not destination then return end
    return {action="waypoint",farmID=card.id,farmPointIndex=selected,title=Q.Locale.Translate("Фарм: ")..card.title,
        location=U.Copy(destination.point),confidence="transferred"}
end

-- Explicit, reviewed NPC IDs only. Names in item recipes must never become
-- creature choices (e.g. Devilsaur Gauntlets is not an instruction to kill one).
function F.PreviewTask(id,browse)
    local card=F.Get(id)
    if card then return {farmID=id,action="waypoint",title=card.title,farmBrowse=browse==true} end
end

function F.PreviewNPCs(task,knowledge,snapshot)
    local card;local rows={}
    for _,entry in ipairs(Q.FarmingData.cards) do if task and entry.id==task.farmID then card=entry;break end end
    local locale=Q.Locale.Game(snapshot and snapshot.locale)
    for _,entry in ipairs(card and card.creatures or {}) do
        local name=knowledge and knowledge:Read("Npc",entry.id,"name")
        if type(name)~="string" or name=="" then
            name=locale=="ruRU" and entry.name or locale=="enUS" and (Q.FarmingEnglishNPCs[entry.id] or entry.englishName)
        end
        if U.ID(entry.id) and Q.Automation.TargetMacro(name) and #rows<50 then
            rows[#rows+1]={id=entry.id,name=name,role=U.Text(Q.Locale.Translate(entry.role))}
        end
    end
    return rows
end

-- Target only a reviewed creature from the current farm, never a coordinate.
-- The browser and tracker share the creature selected in their model viewer.
function F.Actor(task,knowledge,snapshot)
    if not task or not U.ID(task.farmID) then return end
    local viewer
    if task.farmBrowse then
        local b=Q.FarmingUI
        if not b or not b.card or b.card.id~=task.farmID or not b.frame or not b.frame:IsVisible()
            or Q.UI.tab~="farming" or Q.UI.advanced then return end
        viewer=b.preview
    else
        local active=F.Active()
        if not active or active.id~=task.farmID then return end
        viewer=Q.CreaturePreview
    end
    local rows=F.PreviewNPCs(task,knowledge,snapshot);local selected=rows[1]
    if viewer and viewer.key and viewer.frame:IsShown() then
        local choices,key=viewer:Choices()
        if key~=viewer.key then return end
        local choice=choices[viewer.index or 1];selected=nil
        for _,row in ipairs(rows) do if choice and row.id==choice.id then selected=row;break end end
    end
    if selected then return {id=selected.id,name=selected.name,farmID=task.farmID,action="farm"} end
end

local function creature(task,npcID)
    local card=task and F.Get(task.farmID)
    for _,entry in ipairs(card and card.creatures or {}) do if entry.id==npcID then return card,entry end end
end

function F.PreviewDetails(task,npcID,knowledge)
    local card,entry=creature(task,npcID);local out={loot={}}
    if not entry then return out end
    local low=knowledge and knowledge:Read("Npc",npcID,"minLevel") or entry.minLevel
    local high=knowledge and knowledge:Read("Npc",npcID,"maxLevel") or entry.maxLevel
    if U.ID(low) and U.ID(high) and low<=high and high<=255 then out.minLevel=low;out.maxLevel=high end
    local rank=knowledge and knowledge:Read("Npc",npcID,"rank") or entry.rank
    out.rankText=({[1]=Q.Locale.Translate("Элитный"),[2]=Q.Locale.Translate("Редкий элитный"),[3]=Q.Locale.Translate("Босс"),[4]=Q.Locale.Translate("Редкий")})[rank]
    out.farmingText=entry.lootText or Q.Locale.Translate("Добыча и условия фарма описаны в карточке места.")
    return out
end

function F.PreviewDestination(task,npcID,knowledge,snapshot,preferred)
    local card,entry=creature(task,npcID)
    if not entry then return nil,"stale" end
    if entry.indoor then return nil,"indoor" end
    -- Keep model routes within the guide's reviewed camps, too. A merchant
    -- explicitly located on another map (e.g. Heming) is a separate exception.
    if not knowledge or not knowledge.Spawns then return nil,"location" end
    local points=knowledge:Spawns("Npc",npcID);local valid={}
    for _,point in ipairs(points) do
        local allowed=U.Location(point) and entry.mapID and point.mapID==entry.mapID
        if U.Location(point) and not entry.mapID then
            for _,destination in ipairs(card.destinations or {}) do
                local r=destination.region
                if r and point.mapID==r.mapID and point.x>=r.x1 and point.x<=r.x2
                    and point.y>=r.y1 and point.y<=r.y2 then allowed=true;break end
            end
        end
        if allowed then valid[#valid+1]=point end
    end
    table.sort(valid,function(a,b) if a.x~=b.x then return a.x<b.x end;return a.y<b.y end)
    local best,cost,known
    for _,point in ipairs(valid) do
        if preferred then
            if U.Location(preferred) and preferred.mapID==point.mapID and preferred.x==point.x and preferred.y==point.y then best=point;break end
        else
            local c,quality=Q.Navigation.Cost(snapshot and snapshot.position,point,true)
            local comparable=quality~="unknown"
            if not best or comparable and not known or comparable==known and c<cost then best,cost,known=point,c,comparable end
        end
    end
    if not best then return nil,"location" end
    return {action="waypoint",title=entry.name,location=U.Copy(best),confidence="transferred",previewNPC=npcID,
        previewFarmID=card.id,previewFarmBrowse=task.farmBrowse==true}
end

function F.RefreshPreviewDestination(preview,current,knowledge,snapshot)
    if not preview or not U.ID(preview.previewFarmID) or not U.ID(preview.previewNPC) or not U.Location(preview.location) then return end
    if preview.previewFarmBrowse then
        local b=Q.FarmingUI
        if not b or not b.card or b.card.id~=preview.previewFarmID or not b.frame or not b.frame:IsShown()
            or not Q.UI.frame:IsShown() or Q.UI.tab~="farming" then return end
    elseif not current or current.farmID~=preview.previewFarmID then return end
    return F.PreviewDestination(F.PreviewTask(preview.previewFarmID,preview.previewFarmBrowse),preview.previewNPC,knowledge,snapshot,preview.location)
end

function F.LevelText(card,s)
    local text=card.level and (Q.Locale.Translate("Рекомендация автора: ")..card.level.."+") or Q.Locale.Translate("Уровень фарма в гайде не указан")
    local low,high
    for _,npc in ipairs(card.creatures or {}) do
        if U.Number(npc.minLevel) and U.Number(npc.maxLevel) then
            low=math.min(low or npc.minLevel,npc.minLevel);high=math.max(high or npc.maxLevel,npc.maxLevel)
        end
    end
    return text.." | "..F.BandText(card,s)
        ..(low and (Q.Locale.Translate("\nМобы по базе: ")..low.."–"..high..Q.Locale.Translate(". Учитывай разницу уровней и экипировку.")) or "")
end

function F.SourceText(card)
    local guide=Q.FarmingData.url.."/#p-"..(card.sourcePage or card.id)
    local label=Q.Locale.Translate("Гайд V")..Q.FarmingData.version..Q.Locale.Translate(", стр. ")..table.concat(card.pages,", ")..Q.Locale.Translate(". Онлайн-издание может обновляться отдельно.")
    return (card.sourceURL and (card.sourceLabel.."\n"..card.sourceURL.."\n\n") or "")
        ..guide.."\n\n"..label..Q.Locale.Translate("\nСкопируй ссылку в браузер.\n")..(card.coordinateSource or "")
end

function F.Requirements(card,s)
    local lines={}
    if card.requirements then lines[#lines+1]=card.requirements end
    if card.skill then
        local skill=s.professions and s.professions[card.skill]
        local rank=skill and U.Number(skill.rank) and tostring(skill.rank) or Q.Locale.Translate("не считан / не изучено")
        lines[#lines+1]=card.skillName..(card.skillRank and (" "..card.skillRank) or "")..Q.Locale.Translate(". Твой навык: ")..rank.."."
    end
    if card.faction then lines[#lines+1]=Q.Locale.Translate("Ориентировано на ")..(card.faction=="Horde" and Q.Locale.Translate("Орду") or Q.Locale.Translate("Альянс"))..Q.Locale.Translate(" по гайду; это не запрет для другой фракции.") end
    return table.concat(lines,"\n")
end

function F.Details(card,s)
    local lines={"|cFFFFD260"..U.Text(card.title).."|r",U.Text(F.LevelText(card,s)),U.Text(Q.Locale.Translate(card.category).." · "..card.zone)}
    lines[#lines+1]=U.Text(F.LocalityText(card,s))
    if F.Band(card,s)=="soon" then
        lines[#lines+1]=Q.Locale.Translate("Автор советует начать на один уровень позже. Это ориентир, а не запрет: сначала проверь одного противника. Класс и экипировка не гарантируют лёгкий бой.")
    end
    local requirements=F.Requirements(card,s)
    if requirements~="" then lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Условия|r\n")..U.Text(requirements) end
    if #(card.creatures or {})>0 then
        local names={}
        for _,entry in ipairs(card.creatures) do names[#names+1]=U.Text(entry.name)..(entry.minLevel and (" ("..entry.minLevel.."–"..entry.maxLevel..")") or "") end
        lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Кого искать|r\n")..table.concat(names,"; ")..Q.Locale.Translate(".\nНаведи на глазик вверху, чтобы увидеть 3D-модель.")
    end
    lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Что фармить и что делать|r\n")..U.Text(card.body)
    lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Как добраться|r\n")..U.Text(card.travel)
    if #(card.destinations or {})>0 then
        local locations={}
        for i,d in ipairs(card.destinations) do
            locations[#locations+1]=i..". "..U.Text(d.name)..string.format(" · %.1f, %.1f",d.point.x*100,d.point.y*100)
        end
        lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Участки и точки назначения|r\n")..table.concat(locations,"\n").."\n"..U.Text(card.coordinateNote)
        if #locations>1 then lines[#lines+1]=Q.Locale.Translate("Выбери участок кнопкой над описанием, затем нажми «Вести к месту». Карта и маршрут используют один выбранный участок.") end
        lines[#lines+1]=Q.Locale.Translate("Кнопка маршрута передаёт точку в Shortest Path Forever. Без него стрелка показывает направление по прямой; проходы, полёты и транспорт зависят от доступных путей.")
    else
        lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Автоматическая точка недоступна|r\n")..U.Text(card.coordinateNote)
    end
    if card.note~="" then lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Пояснение к гайду|r\n")..U.Text(card.note) end
    if card.sourceKind=="video" then lines[#lines+1]=Q.Locale.Translate("|cFFFFD260Дополнение по ролику автора|r\nОписание снятия шкур взято из видео. Связанные карты и кулинарные материалы — из PDF. Ссылка доступна в «Открыть гайд / источник».") end
    lines[#lines+1]="|cFF96A6AFWoW Forever Goldguide V"..Q.FarmingData.version..Q.Locale.Translate(", Studen Albatroz · стр. ")..table.concat(card.pages,", ")..Q.Locale.Translate("\nЦены и золото в час не проверены на твоём аукционе. Карта и текст доступны без интернета.|r")
    return table.concat(lines,"\n\n")
end

function F.Step(task,s)
    local card=F.Get(task.farmID)
    if not card then return end
    local destination=F.Destination(card,task.farmPointIndex)
    if not destination then
        return {title=U.Text(card.title),action="waypoint",objectives={},instruction=Q.Locale.Translate("Прежняя точка удалена при проверке мест фарма.\n")..U.Text(card.coordinateNote),
            destination=Q.Locale.Translate("Выбери другой участок в «Места фарма» или вернись к квестам."),why=Q.Locale.Translate("Карта исходника остаётся доступна в каталоге.")}
    end
    local first=card.body:match("^(.-)\n\n") or card.body
    if #first>900 then first=card.title end
    return {title=U.Text(card.title),action="waypoint",objectives={},
        instruction=(destination.kind=="entrance" and Q.Locale.Translate("Это внешний вход. Участок фарма находится внутри подземелья.\n")
            or destination.kind=="shore" and Q.Locale.Translate("Обходи берег и ищи обломки в воде. Метка — начало поиска.\n")
            or destination.kind=="gather" and Q.Locale.Translate("Обходи отмеченную область и ищи объекты сбора.\n")
            or Q.Locale.Translate("Обходи область фарма, убивай нужных существ и собирай добычу.\n"))..U.Text(first),
        destination=U.Text(destination.name)..string.format(" %.1f, %.1f",destination.point.x*100,destination.point.y*100),
        why=Q.Locale.Translate("Фарм по гайду V")..Q.FarmingData.version.." · "..F.LevelText(card,s),caution=U.Text(card.coordinateNote)}
end

function F.Start(id,index)
    local card=F.Get(id); local task=F.Task(card,index)
    if not Q.state or not task or U.Call(_G.InCombatLockdown) then return false end
    local c=Q.state.char
    local previous=F.Active() and c.farmReturn or {journey=U.Copy(c.journey),waypoint=U.Copy(c.waypoint),waypointReturn=U.Copy(c.waypointReturn),activeGuide=c.activeGuide,pathPaused=c.pathPaused,pathFollow=c.preferences.pathFollow,activityMode=Q.Activity:Get()}
    Q.Activity:Activate("farming")
    local point=U.Copy(task.location); point.title=task.title; point.farmID=id;point.farmPointIndex=task.farmPointIndex
    if not Q.Waypoints.Set(point) then return false end
    c.farmReturn=previous
    if Q.Map then Q.Map.selected=nil end
    if Q.RequestPlan then Q:RequestPlan("farm") end
    if Q.PathBridge and Q.PathBridge:API() then Q.PathBridge:Resume() end
    if Q.UI then Q.UI:Refresh() end
    return true
end

function F.Stop()
    if not F.Active() or U.Call(_G.InCombatLockdown) then return false end
    local c=Q.state.char; local previous=c.farmReturn
    if Q.PathBridge then Q.PathBridge:Stop() end
    Q.Waypoints.Clear(false); c.farmReturn=nil
    c.activityMode="leveling"
    if type(previous)=="table" then
        if Q.Waypoints.Valid(previous.waypoint) and not previous.waypoint.farmID then c.waypoint=U.Copy(previous.waypoint)
        elseif Q.Handbook.ValidGuide(previous.activeGuide) then c.activeGuide=previous.activeGuide
        elseif Q.Journeys.Valid(previous.journey) then c.journey=U.Copy(previous.journey) end
        c.pathPaused=previous.pathPaused==true
        c.preferences.pathFollow=previous.pathFollow==true
        c.activityMode=Q.Activity.valid[previous.activityMode] and previous.activityMode or Q.Activity:Get({journey=c.journey,waypoint=c.waypoint})
        c.waypointReturn=c.waypoint and type(previous.waypointReturn)=="table" and U.Copy(previous.waypointReturn) or nil
    end
    if Q.Map then Q.Map.selected=nil end
    if Q.RequestPlan then Q:RequestPlan("farm-stop") end
    if Q.UI then Q.UI:Refresh() end
    return true
end
