local _,Q=...
local U,W=Q.Util,{}
Q.Walkthroughs=W
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function clean(v)
    return U.Safe(v) and type(v)=="string" and U.Text(v:sub(1,8192)) or nil
end
local function words(v) return v and T(v.ru,v.en or v.ru) end
local function name(k,kind,id)
    return clean(k:Read(kind,id,"name")) or kind.." #"..tostring(id)
end
local function count(s,id)
    local n=(s.items or {})[id]
    return U.Number(n) and n>=0 and n or nil
end

-- Presentation-only closure. The planner still owns eligibility and the player
-- still chooses the journey. No guessed quest completion or automatic clicks.
function W:Catalog(k)
    if self.knowledge==k and self.revision==k.revision and self.catalog then return self.catalog end
    local out={}
    local function visit(id,key,depth,seen)
        if not U.ID(id) or depth>60 or seen[id] then return end
        seen[id]=true;out[id]=out[id] or {};out[id][key]=true
        local f=Q.Dungeons:Fact(id,k)
        for _,field in ipairs({"preAll","preAny"}) do
            for _,pre in ipairs(f and f[field] or {}) do visit(math.abs(pre),key,depth+1,seen) end
        end
        for _,field in ipairs({"parent","startsWith"}) do
            if f and U.ID(f[field]) then visit(f[field],key,depth+1,seen) end
        end
    end
    for _,key in ipairs(Q.Dungeons:Keys()) do
        for _,id in ipairs(Q.Dungeons:QuestIDs(key,k)) do visit(id,key,0,{}) end
    end
    if k.ready then self.knowledge=k;self.revision=k.revision;self.catalog=out end
    return out
end

function W:TrackItems(id,s)
    local row=Q.DungeonMechanics and Q.DungeonMechanics[id]
    for _,item in ipairs(row and row.trackItems or {}) do
        local n=U.Call(_G.C_Item and C_Item.GetItemCount or _G.GetItemCount,item,false,false,false)
        if U.Number(n) and n>=0 then s.items=s.items or {};s.items[item]=n end
    end
end

local function pylonProgress(log)
    local done,known,matches={},{},{}
    for _,o in ipairs(log.objectives or {}) do
        local text=type(o.text)=="string" and o.text or ""
        local key=text:find("западн",1,true) or text:find("Западн",1,true) or text:lower():find("western",1,true)
        key=key and "west" or (text:find("восточн",1,true) or text:find("Восточн",1,true) or text:lower():find("eastern",1,true)) and "east"
        if key then matches[key]=(matches[key] or 0)+1;known[key]=matches[key]==1;done[key]=o.finished==true end
    end
    return done,known
end

local function bouquetCurrent(s)
    local log=(s.quests or {})[93606]
    if not log or log.ready or log.failed then return end
    local flowers,bouquet=count(s,260245),count(s,260244)
    local row=Q.DungeonMechanics[93606]
    local function result(ru,en,stage,point,item,localAction)
        local location=point and U.Copy(row.coordinatePoints[point])
        if location then location.source=row.source;location.confidence="published" end
        return {instruction=T(ru,en),location=location,stage=stage,itemID=item,localAction=localAction}
    end
    if bouquet and bouquet>0 then
        return result("Букет уже в сумке. Отнеси его и выданную кровь Кволге Мудрой: Шен'дралас, около 58.2, 14.8. Готовность к сдаче проверь в журнале.",
            "The bouquet is in your bags. Bring it and the provided blood to Quolga the Wise around 58.2, 14.8 in Shen'dralas. Check turn-in readiness in your journal.","bouquet",2)
    end
    if bouquet==nil or flowers==nil then
        return result("Проверь сумку: нужны 5 ярких цветков из Опустевших садов, около 67.2, 60.8 в Шен'драласе. Соедини их правой кнопкой в щедрый букет. Если букет уже есть, иди к Кволге: 58.2, 14.8.",
            "Check your bags: gather 5 Vibrant Flowers in Forlorn Gardens, around 67.2, 60.8 in Shen'dralas, and right-click them to combine a bouquet. If you already have it, go to Quolga at 58.2, 14.8.","unknown")
    end
    if flowers>=5 then
        return result("Цветки собраны: нажми «Собрать букет» ниже или правой кнопкой на яркие цветки в сумке. Это создаст щедрый букет; затем отнеси его и кровь Кволге.",
            "Flowers collected: click Combine bouquet below or right-click the Vibrant Flowers in your bags. This creates the Benevolent Bouquet; then bring it and the blood to Quolga.","combine",nil,260245,true)
    end
    return result(string.format("Собери яркие цветки: %d/5. Шен'дралас, Опустевшие сады, около 67.2, 60.8: нажимай на цветки на земле. Затем соедини 5 цветков в букет правой кнопкой в сумке.",flowers),
        string.format("Collect Vibrant Flowers: %d/5. Shen'dralas, Forlorn Gardens, around 67.2, 60.8: click the flowers on the ground. Then right-click 5 flowers in your bags to combine the bouquet.",flowers),"flowers",1)
end

-- Item vendors are not loot/kill targets in the provider. Bind the reviewed
-- relationship to one live, unfinished item objective, never to its row index.
function W:VendorCurrent(id,s,k)
    local step=Q.DungeonSteps[id]
    local vendor=step and step.objectiveVendor
    local log=(s.quests or {})[id]
    if not vendor or not log or log.ready or log.failed then return end
    local match,matches=nil,0
    for _,o in ipairs(log.objectives or {}) do
        if o.type=="item" and U.Safe(o.text) and type(o.text)=="string" then
            local found=k and k:TargetMatches(id,3,vendor.itemID,o.text)
            for _,alias in ipairs(vendor.aliases or {}) do
                if o.text:find(alias,1,true) then found=true end
            end
            if found then match=o;matches=matches+1 end
        end
    end
    if matches~=1 or match.finished~=false then return end
    if U.Number(match.numFulfilled) and U.Number(match.numRequired)
        and match.numRequired>0 and match.numFulfilled>=match.numRequired then return end
    return {instruction=words(vendor.instruction),location=U.Copy(vendor.location),
        stage="vendor:"..vendor.itemID,objective=match,vendorItem=vendor.itemID}
end

function W:VendorActor(task,k,s)
    if not task or task.action~="objective" or task.forecast or task.fromBag or task.viaHearth
        or task.needsSupplies or task.objectivesCollected or task.dungeonEntry or task.dungeonChecklist then return end
    local current=self:VendorCurrent(task.id,s,k)
    local point=current and current.location
    if not point or point.entity~="Npc" or not U.ID(point.entityID) then return end
    local npcName=k:Read("Npc",point.entityID,"name")
    if npcName==nil or npcName=="" then
        local locale=s.locale or U.Call(_G.GetLocale)
        npcName=point.npcNames and point.npcNames[locale]
    end
    if not Q.Automation.TargetMacro(npcName) then return end
    return {id=point.entityID,name=npcName,role=T("Купи ядовитую черепоганку","Buy Toxic Skullcap")}
end

function W:Current(id,s,k)
    local mage=Q.Mage and Q.Mage:Current(id,s,k or Q.knowledge)
    if mage then return mage end
    local vendor=self:VendorCurrent(id,s,k or Q.knowledge)
    if vendor then return vendor end
    if id==93606 then return bouquetCurrent(s) end
    if id~=96018 then return end
    local log=(s.quests or {})[id]
    if not log or log.ready or log.failed then return end
    local done,known=pylonProgress(log)
    local function result(ru,en,x,y,item,stage)
        return {instruction=T(ru,en),location=x and {mapID=2652,x=x/100,y=y/100,confidence="published",
            source="https://www.wowhead.com/forever/quest=96018/powering-the-pylons"},itemID=item,stage=stage}
    end
    if known.west and known.east and done.west and done.east then
        return result("Оба пилона починены. Проверь оставшуюся цель с фильтром маны в журнале; если всё зачтено, вернись к Морденту, 35.2, 46.6.",
            "Both pylons are repaired. Check the Mana Sieve objective; if all objectives are credited, return to Mordent at 35.2, 46.6.",35.2,46.6,nil,"check")
    end
    if count(s,255662)==0 then
        return result("Сначала возьми фильтр маны: южный храм Шен'драласа, 46.1, 78.1, верхний этаж. Оставь фильтр в сумке.",
            "First collect the Mana Sieve on the top floor of the southern temple, 46.1, 78.1. Keep it in your bags.",46.1,78.1,nil,"sieve")
    end
    if count(s,255662)==nil or count(s,255667)==nil or not known.west or not known.east then
        return result("Проверь фильтр маны в сумке. Собери по 4 кристалла на каждый НЕпочиненный пилон из синих вспышек возле разломов. Полная последовательность — в подсказке.",
            "Check the Mana Sieve in your bags. Collect 4 crystals per UNREPAIRED pylon from blue bursts near mana rifts. Open the hint for the full sequence.",nil,nil,nil,"unknown")
    end
    local needed=(done.west and 0 or 4)+(done.east and 0 or 4)
    local crystals=count(s,255667)
    if crystals<needed then
        return result(string.format("Собери кристаллы маны: %d/%d, осталось %d. С фильтром в сумке проходи через синие вспышки возле нестабильных разломов по Шен'драласу.",crystals,needed,needed-crystals),
            string.format("Collect mana crystals: %d/%d, %d left. With the sieve in your bags, walk into blue bursts near Unstable Mana Rifts around Shen'dralas.",crystals,needed,needed-crystals),nil,nil,nil,"mana")
    end
    if count(s,271882)==0 then
        return result("Кристаллы собраны, но в сумке нет Pile of Pylon Parts. Проверь предмет задания и вернись к Морденту, 35.2, 46.6, за деталями для ремонта.",
            "Crystals are ready, but Pile of Pylon Parts is missing. Check your quest item and return to Mordent at 35.2, 46.6 for the repair parts.",35.2,46.6,nil,"parts")
    end
    local side=done.west and "east" or "west"
    local west,east={mapID=2652,x=.435,y=.342},{mapID=2652,x=.730,y=.233}
    if not done.west and not done.east and U.Location(s.position) then
        local near=Q.Navigation.Nearest({west,east},s.position)
        if near and near.x==east.x then side="east" end
    end
    local target=side=="west" and west or east
    local coord=string.format("%.1f, %.1f. ",target.x*100,target.y*100)
    return result((side=="west" and "Западный пилон: " or "Восточный пилон: ")..coord..
        "Подойди вплотную и нажми «Предмет задания» — Pile of Pylon Parts. Один ремонт расходует 4 кристалла. Проверь зачёт в журнале.",
        (side=="west" and "Western pylon: " or "Eastern pylon: ")..coord..
        "Stand beside it and click the quest-item button for Pile of Pylon Parts. One repair consumes 4 crystals. Check journal credit.",
        target.x*100,target.y*100,271882,"repair")
end

function W:AdjustTask(task,k,s)
    if not task or task.action~="objective" then return end
    local current=self:Current(task.id,s,k)
    if not current then return end
    task.instruction=current.instruction;task.location=U.Copy(current.location)
    task.indoor=nil;task.fieldObjective=true;task.destination=nil
    task.mechanicStage=current.stage;task.mechanicItem=current.itemID
    task.localAction=current.localAction
end

function W:Instruction(id,action,s,k)
    if action~="objective" or (s.quests[id] or {}).failed then return end
    local current=self:Current(id,s,k)
    if current then return current.instruction end
    local row=Q.DungeonMechanics and Q.DungeonMechanics[id]
    if row and row.summary then return words(row.summary) end
    local step=Q.DungeonSteps[id]
    if step and step.instructions and step.instructions.objective then return words(step.instructions.objective) end
    local f=k:Get(id)
    local texts={}
    for _,v in ipairs(f and f.texts or {}) do
        local text=clean(v)
        if text and #text>3 and text~="Log" then texts[#texts+1]=text end
    end
    if #texts>0 then return table.concat(texts,"\n") end
end

function W:CoordinatePoints(id)
    local points={}
    local step=Q.DungeonSteps[id]
    local row=Q.DungeonMechanics and Q.DungeonMechanics[id]
    local function add(values)
        for _,v in ipairs(values or {}) do if U.Location(v) then points[#points+1]=U.Copy(v) end end
    end
    add(row and row.coordinatePoints);add(step and step.coordinatePoints)
    -- A dungeon instruction may explicitly mention an outside pickup/return
    -- point. Keep those clickable without using them as the indoor objective.
    for _,phase in ipairs({"accept","objective","turnin"}) do add(step and step.points and step.points[phase]) end
    return points
end

local function locations(k,kind,id,s,links)
    local points=k:Spawns(kind,id) or {}
    local p=Q.Navigation.Nearest(points,s.position)
    if not U.Location(p) then return T("место не указано в базе","location not listed") end
    if links then links[#links+1]=U.Copy(p) end
    return Q.Map:Name(p.mapID)..string.format(" / %.1f, %.1f",p.x*100,p.y*100)
end

-- These are source relationships, not promises that a mob is killable, a
-- particular drop guaranteed, or that every NPC objective requires combat.
function W:Sections(card,k,s,p)
    local out={}
    local f=Q.Dungeons:Fact(card.id,k)
    local row=Q.DungeonMechanics and Q.DungeonMechanics[card.id]
    local step=Q.DungeonSteps[card.id]
    local function add(title,text,points,kind)
        if text and text~="" then out[#out+1]={title=title,text=text,kind=kind,coordinatePoints=U.Copy(points or {})} end
    end
    if card.action=="completed" or card.failed then return out end
    add(T("ВАЖНО ПЕРЕД НАЧАЛОМ","BEFORE YOU START"),card.notice,nil,"notice")
    local instructions=card.action~="turnin" and words(row and (row.steps or row.summary))
    if not instructions and card.action=="objective" then
        instructions=Q.Dungeons:Instruction(card.id,"objective",s)
    end
    if instructions and instructions~=card.answer then
        add(T("ПОЛНАЯ ПОСЛЕДОВАТЕЛЬНОСТЬ","FULL WALKTHROUGH"),instructions,
            self:CoordinatePoints(card.id))
    end
    if card.action=="objective" then
        local live={}
        for _,o in ipairs(card.rows or {}) do if not o.finished then live[#live+1]="• "..o.text end end
        add(T("ОСТАЛОСЬ ПО ЖУРНАЛУ","REMAINING OBJECTIVES"),table.concat(live,"\n"))
        local sources,points={},{}
        for group,kind in ipairs({"Npc","Object","Item"}) do
            local rows=f and f.targets and f.targets[group] or {}
            for _,target in ipairs(rows) do
                local id=target[1]
                local done= k.TargetState and k:TargetState((s.quests or {})[card.id],group,target,rows,card.id)
                if U.ID(id) and done~=true then
                    if group==3 then
                        local title=name(k,kind,id)
                        local origins={}
                        for _,sourceKind in ipairs({"Npc","Object"}) do
                            local entries=k:Read("Item",id,sourceKind=="Npc" and "npcDrops" or "objectDrops") or {}
                            for index,sourceID in ipairs(entries) do
                                if index>4 then origins[#origins+1]=T("и другие источники","and other sources");break end
                                local where=not card.task.indoor and locations(k,sourceKind,sourceID,s,points) or nil
                                origins[#origins+1]=T(sourceKind=="Npc" and "Добыча с: " or "Подобрать из: ",sourceKind=="Npc" and "Loot source: " or "Loot object: ")..
                                    name(k,sourceKind,sourceID)..(where and (" — "..where) or "")
                            end
                        end
                        sources[#sources+1]=title..(#origins>0 and ("\n"..table.concat(origins,"\n")) or T(" — источник не указан; см. описание задания."," — source not listed; check the quest description."))
                    else
                        sources[#sources+1]=T(group==1 and "Персонаж / существо: " or "Объект: ",group==1 and "Character / creature: " or "Object: ")..
                            name(k,kind,id)..(not card.task.indoor and (" — "..locations(k,kind,id,s,points)) or "")
                    end
                end
            end
        end
        add(T("ГДЕ ИСКАТЬ ЦЕЛИ И ДОБЫЧУ","TARGETS AND LOOT SOURCES"),table.concat(sources,"\n\n"),points)
    end
    local supplies,seen={},{}
    local function item(id,label)
        if not U.ID(id) or seen[id] then return end
        seen[id]=true
        local n=count(s,id)
        supplies[#supplies+1]=label..name(k,"Item",id)..(n and (T("; в сумке: ","; in bags: ")..n) or "")
    end
    item(step and step.startItem,T("Начинает задание: ","Starts the quest: "))
    item(step and step.providedItem or f and f.sourceItem,T("Выданный предмет: ","Provided item: "))
    for _,id in ipairs(f and f.requiredItems or {}) do item(id,T("Нужно иметь: ","Required item: ")) end
    for _,v in ipairs(step and step.preparationItems or {}) do item(v.id,T("Возьми до похода: ","Bring before the trip: ")) end
    for _,id in ipairs(row and row.trackItems or {}) do item(id,T("Для этого этапа: ","For this stage: ")) end
    add(T("ПРЕДМЕТЫ ДЛЯ ЗАДАНИЯ","QUEST ITEMS"),table.concat(supplies,"\n"))
    for _,phase in ipairs({"accept","turnin"}) do
        local lines,points={},self:CoordinatePoints(card.id)
        local text=Q.Dungeons:Instruction(card.id,phase,s)
        if text then lines[#lines+1]=text end
        local groups=f and (phase=="accept" and f.starters or f.finishers)
        for group,kind in ipairs({"Npc","Object","Item"}) do
            for _,id in ipairs(groups and groups[group] or {}) do
                local inside=Q.Dungeons:IsIndoor(card.id,phase,s)
                lines[#lines+1]=(kind=="Item" and T("Нажми в сумке: ","Right-click in bags: ") or "")..name(k,kind,id)..
                    (kind~="Item" and (inside and T(" — внутри подземелья"," — inside the dungeon") or (" — "..locations(k,kind,id,s,points))) or "")
            end
        end
        add(T(phase=="accept" and "ГДЕ ВЗЯТЬ" or "КУДА СДАТЬ",phase=="accept" and "PICKUP" or "TURN-IN"),table.concat(lines,"\n"),points)
    end
    local chain,seenChain={},{}
    local function satisfied(pre,mode)
        local id=math.abs(pre)
        if pre<0 or mode=="active" then return s.quests[id]~=nil end
        return (s.completed or {})[id]==true or mode=="accepted" and s.quests[id]~=nil
    end
    local function prerequisite(pre,mode)
        local id=math.abs(pre)
        local rule=pre<0 or mode=="active"
        local requirement=rule and T("нужно иметь в журнале","must be in the journal")
            or mode=="accepted" and T("нужно принять или сдать","accept or turn in") or T("нужно сдать","must be turned in")
        local status=satisfied(pre,mode) and T("условие выполнено","requirement met") or
            (s.completed or {})[id] and T("сдано, сейчас не в журнале","turned in, not currently in journal") or
            s.quests[id] and T("в журнале, ещё не сдано","in journal, not turned in yet") or
            s.historyKnown and T("не выполнено","not met") or T("история не подтверждена","history unconfirmed")
        if #chain<60 then chain[#chain+1]="• "..clean(Q.Journeys.Name(id,k,s)).." (#"..id..") — "..requirement.."; "..status end
    end
    local function walk(id,depth)
        if depth>24 or #chain>=60 or seenChain[id] then return end
        seenChain[id]=true
        local fact=Q.Dungeons:Fact(id,k)
        if not fact then return end
        for _,field in ipairs({"preAll","preAny"}) do
            local ids=fact[field] or {}
            if #ids>0 then
                chain[#chain+1]=T(field=="preAny" and "Один из вариантов для «" or "До «",field=="preAny" and "One alternative for “" or "Before “")..
                    clean(Q.Journeys.Name(id,k,s))..T("»: ","”: ")
                local any=false
                for _,pre in ipairs(ids) do
                    prerequisite(pre);any=any or satisfied(pre)
                end
                if field~="preAny" or not any then
                    for _,pre in ipairs(ids) do if not satisfied(pre) then walk(math.abs(pre),depth+1) end end
                end
            end
        end
        for _,field in ipairs({"parent","startsWith"}) do
            local pre=fact[field]
            if U.ID(pre) then
                local mode=field=="parent" and "active" or "accepted"
                prerequisite(pre,mode)
                if not satisfied(pre,mode) then walk(pre,depth+1) end
            end
        end
    end
    walk(card.id,0)
    if #chain>0 and card.inJournal then table.insert(chain,1,T("Этот квест уже в журнале. Предквесты ниже — справка; повторять их не нужно.",
        "This quest is already in your journal. Prerequisites below are a reference; do not repeat them.")) end
    if #chain>=60 then chain[#chain+1]=T("Продолжение длинной цепочки смотри в списке подземелья.","See the dungeon list for the rest of this long chain.") end
    add(T("ЦЕПОЧКА ДО ЭТОГО ЗАДАНИЯ","PREREQUISITE CHAIN"),table.concat(chain,"\n"),nil,"prerequisites")
    if card.action=="accept" and f and f.minLevel then add(T("УСЛОВИЯ","REQUIREMENTS"),T("Минимальный уровень для получения: ","Minimum pickup level: ")..f.minLevel..
        T(". Предквесты и ограничения класса/фракции проверь в списке подземелья.",". Check prerequisites and class/faction restrictions in the dungeon list.")) end
    return out
end
