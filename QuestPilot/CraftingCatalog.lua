-- Read-only recipe facts from the client and optional local player observations.
-- No bundled third-party recipe database, private namespace access or crafting actions.
local _, Q = ...
local U, C = Q.Util, {}
Q.CraftingCatalog = C
local MAX_RECIPES, MAX_REAGENTS, MAX_NPCS = 5000, 32, 500
local professions = {
    {key="alchemy", en="Alchemy", ru="Алхимия", id=171},
    {key="blacksmithing", en="Blacksmithing", ru="Кузнечное дело", id=164},
    {key="enchanting", en="Enchanting", ru="Наложение чар", id=333},
    {key="engineering", en="Engineering", ru="Инженерное дело", id=202},
    {key="leatherworking", en="Leatherworking", ru="Кожевничество", id=165},
    {key="tailoring", en="Tailoring", ru="Портняжное дело", id=197},
    {key="cooking", en="Cooking", ru="Кулинария", id=185},
    {key="firstaid", en="First Aid", ru="Первая помощь", id=129},
    {key="mining", en="Mining", ru="Горное дело", id=186},
}
local function Text(ru, en) return Q.Locale.Text(ru, en) end
local function Table(v) return U.Safe(v) and type(v)=="table" end
local function Number(v, low, high)
    return U.Number(v) and v>=low and v<=high and v==math.floor(v) and v or nil
end
local function Plain(v, limit)
    if not U.Safe(v) or type(v)~="string" or #v>(limit or 2000) then return nil end
    local s=v:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n")
        :gsub("|", ""):gsub("[%z\1-\8\11\12\14-\31]", "")
        :gsub("^%s+", ""):gsub("%s+$", "")
    return s~="" and s or nil
end
local function Profession(value, name)
    if not U.Safe(value) or not U.Safe(name) then return nil end
    for _,p in ipairs(professions) do
        if value==p.id or value==p.key or value==p.en or value==p.ru or name==p.en or name==p.ru then return p end
    end
end
local function Store(create)
    local char=Q.state and Q.state.char
    if not Table(char) then return nil end
    local store=char.catalogRecipes
    if not Table(store) or store.schema~=1 or not Table(store.professions) then
        if not create then return nil end
        store={schema=1,professions={}};char.catalogRecipes=store
    end
    return store
end
local function Reagents(input, pairFormat)
    local out={}
    if not Table(input) then return out end
    for i=1,math.min(#input,MAX_REAGENTS) do
        local r=input[i]
        if Table(r) then
            local id=pairFormat and r[1] or r.id or r.itemID
            local count=pairFormat and r[2] or r.count or r.qty
            if U.ID(id) and Number(count,1,100000) then out[#out+1]={id=id,count=count} end
        end
    end
    return out
end
local function Normalize(raw, p)
    if not Table(raw) then return nil end
    local spell=U.ID(raw.spellID) and raw.spellID or nil
    local name=Plain(raw.name,200)
    if not name or not p then return nil end
    local output=raw.outputItemID or raw.output or (raw.kind=="recipe" and raw.id)
    local row={key=spell and "spell:"..spell or "name:"..p.key..":"..name,
        id=U.ID(output) and output or nil,spellID=spell,name=name,kind="recipe",
        profession=Text(p.ru,p.en),professionKey=p.key,professionID=p.id,
        reagents=Reagents(raw.reagents),outputCount=Number(raw.outputCount or raw.outputQty,1,100000) or 1,
        quality=Number(raw.quality,0,8),skill=Number(raw.skill,1,1000),
        sourceText=Plain(raw.sourceText),requirementText=Plain(raw.requirementText),
        recipeItemID=U.ID(raw.recipeItemID) and raw.recipeItemID or nil,
        reagentData=raw.reagentData==true}
    if U.Safe(raw.learned) and (raw.learned==true or raw.learned==false) then row.learned=raw.learned end
    return row
end
local function ReadModern(T)
    if U.Call(T.IsTradeSkillLinked) or U.Call(T.IsTradeSkillGuild) then return nil,"linked" end
    if type(T.IsTradeSkillReady)=="function" and U.Call(T.IsTradeSkillReady)~=true then return nil,"not_ready" end
    local base=U.Call(T.GetBaseProfessionInfo)
    if not Table(base) then return nil,"not_open" end
    local p=Profession(base.professionID,Plain(base.professionName,200))
    if not p then return nil,"profession_unknown" end
    local ids=U.Call(T.GetAllRecipeIDs)
    if not Table(ids) or #ids==0 then return nil,"not_ready" end
    local out={}
    local hasSchematic=type(T.GetRecipeSchematic)=="function"
    for i=1,math.min(#ids,MAX_RECIPES) do
        local id=ids[i]
        if not U.ID(id) then return nil,"incomplete_recipes" end
        if U.ID(id) then
            local info=U.Call(T.GetRecipeInfo,id)
            -- The profession header can change before its recipe list does.
            local owner=U.Call(T.GetProfessionInfoByRecipeID,id)
            local other=Table(owner) and Profession(owner.professionID,Plain(owner.professionName,200))
            if other and other.key~=p.key then return nil,"changing_profession" end
            if not Table(info) or not Plain(info.name,200) then return nil,"incomplete_recipes" end
            if Table(info) then
                local schematic=U.Call(T.GetRecipeSchematic,id,false)
                -- A present API returning nil is a loading/error condition, not
                -- evidence that a known recipe has no product or materials.
                if hasSchematic and (not Table(schematic) or not Table(schematic.reagentSlotSchematics)) then
                    return nil,"incomplete_schematic"
                end
                local raw={spellID=id,name=info.name,learned=info.learned,reagents={},
                    sourceText=U.Call(T.GetRecipeSourceText,id,false)}
                if Table(schematic) then
                    raw.outputItemID=schematic.outputItemID;raw.outputCount=schematic.quantityMin
                    raw.reagentData=Table(schematic.reagentSlotSchematics)
                    local slots=schematic.reagentSlotSchematics
                    if #slots>MAX_REAGENTS then return nil,"incomplete_schematic" end
                    if Table(slots) then for j=1,math.min(#slots,MAX_REAGENTS) do
                        local slot=slots[j]
                        if not Table(slot) then return nil,"incomplete_schematic" end
                        local basic=_G.Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
                        if Table(slot) and (slot.reagentType==nil or slot.reagentType==(basic or 0)) then
                            local options=slot.reagents
                            local reagent=Table(options) and options[1]
                            if not Table(reagent) or not U.ID(reagent.itemID) or not Number(slot.quantityRequired,1,100000) then
                                return nil,"incomplete_schematic"
                            end
                            if Table(reagent) and U.ID(reagent.itemID) then
                                raw.reagents[#raw.reagents+1]={id=reagent.itemID,count=Number(slot.quantityRequired,1,100000) or 1}
                            end
                        end
                    end end
                end
                local row=Normalize(raw,p)
                if row then out[#out+1]=row end
            end
        end
    end
    return #out>0 and {profession=p,rows=out,scope="all_visible",truncated=#ids>MAX_RECIPES,
        missingSchematicAPI=not hasSchematic} or nil,"not_ready"
end
local function LinkID(link, kind)
    return U.Safe(link) and type(link)=="string" and #link<2000 and tonumber(link:match(kind..":(%d+)")) or nil
end
local function ReadClassic(craft)
    if U.Call(_G.IsTradeSkillLinked) then return nil,"linked" end
    local name=craft and U.Call(_G.GetCraftDisplaySkillLine) or U.Call(_G.GetTradeSkillLine)
    local p=Profession(Plain(name,200))
    local count=U.Call(craft and _G.GetNumCrafts or _G.GetNumTradeSkills)
    if not p or not Number(count,1,100000) then return nil,"not_open" end
    local out={}
    for i=1,math.min(count,MAX_RECIPES) do
        local title,a,b=U.Call(craft and _G.GetCraftInfo or _G.GetTradeSkillInfo,i)
        local kind=craft and b or a
        if kind~="header" and kind~="subheader" and Plain(title,200) then
            local link=U.Call(craft and _G.GetCraftItemLink or _G.GetTradeSkillItemLink,i)
            local recipeLink=U.Call(craft and _G.GetCraftRecipeLink or _G.GetTradeSkillRecipeLink,i)
            local raw={name=title,spellID=LinkID(recipeLink,"enchant") or LinkID(recipeLink,"spell"),
                output=LinkID(link,"item"),outputCount=U.Call(craft and _G.GetCraftNumMade or _G.GetTradeSkillNumMade,i),
                learned=true,reagents={}}
            local n=U.Call(craft and _G.GetCraftNumReagents or _G.GetTradeSkillNumReagents,i)
            raw.reagentData=Number(n,0,MAX_REAGENTS)~=nil
            if raw.reagentData then for j=1,n do
                local _,_,qty=U.Call(craft and _G.GetCraftReagentInfo or _G.GetTradeSkillReagentInfo,i,j)
                local reagentLink=U.Call(craft and _G.GetCraftReagentItemLink or _G.GetTradeSkillReagentItemLink,i,j)
                raw.reagents[#raw.reagents+1]={id=LinkID(reagentLink,"item"),count=qty}
            end end
            local row=Normalize(raw,p);if row then out[#out+1]=row end
        end
    end
    return #out>0 and {profession=p,rows=out,scope="known",truncated=count>MAX_RECIPES} or nil,"not_ready"
end
function C.Scan()
    if U.Call(_G.InCombatLockdown) then return false,"combat" end
    local T=_G.C_TradeSkillUI
    local result,why
    if Table(T) and type(T.GetAllRecipeIDs)=="function" and type(T.GetRecipeInfo)=="function" then
        result,why=ReadModern(T)
    else
        result,why=ReadClassic(C.classicCraft==true)
    end
    if not result then return false,why end
    local store=Store(true)
    if not store then return false,"no_character" end
    -- Older clients may genuinely lack the schematic API. Their metadata-only
    -- refresh can update learned status, while retaining exact previous facts.
    if result.missingSchematicAPI then
        local previous=store.professions[result.profession.key]
        local byKey={}
        if Table(previous) and Table(previous.rows) then
            for i=1,math.min(#previous.rows,MAX_RECIPES) do
                local row=Normalize(previous.rows[i],result.profession)
                if row then byKey[row.key]=row end
            end
        end
        for _,row in ipairs(result.rows) do
            local old=byKey[row.key]
            if old then
                row.id=old.id;row.outputCount=old.outputCount
                row.reagents=old.reagents;row.reagentData=old.reagentData
            end
        end
    end
    store.professions[result.profession.key]={rows=result.rows,scope=result.scope,
        truncated=result.truncated,at=U.Timestamp()}
    C.revision=(C.revision or 0)+1
    if type(C.OnChanged)=="function" then U.Call(C.OnChanged) end
    return true,#result.rows,result.profession.key
end
local function Observed()
    local db=_G.MastercraftDB
    return Table(db) and db or nil
end
local function Build()
    local grouped={}
    for _,p in ipairs(professions) do grouped[p.key]={profession=p,rows={},byKey={},native=0,observed=0} end
    local budget=MAX_RECIPES
    local function Add(raw,p,origin,characterKnown)
        if budget<=0 then return end
        local row=Normalize(raw,p);if not row then return end
        local group=grouped[p.key]
        if group.byKey[row.key] then return end
        if not characterKnown then row.learned=nil end
        row.origin=origin
        group.byKey[row.key]=row;group.rows[#group.rows+1]=row
        group[origin]=group[origin]+1;budget=budget-1
    end
    local store=Store()
    for _,p in ipairs(professions) do
        local entry=store and store.professions[p.key]
        if Table(entry) and Table(entry.rows) then
            grouped[p.key].scope=entry.scope=="all_visible" and "all_visible" or "known"
            grouped[p.key].truncated=entry.truncated==true
            for i=1,math.min(#entry.rows,MAX_RECIPES) do
                if budget<=0 then break end
                Add(entry.rows[i],p,"native",true)
            end
        end
    end
    local db=Observed()
    local current=U.Call(_G.UnitGUID,"player")
    local records=db and db.recipes
    local function Character(rows,isCurrent)
        if not Table(rows) then return end
        for _,p in ipairs(professions) do
            if budget<=0 then break end
            local entry=rows[p.en]
            if Table(entry) and Table(entry.list) then
                for i=1,math.min(#entry.list,MAX_RECIPES) do
                    if budget<=0 then break end
                    local raw=entry.list[i]
                    if Table(raw) then
                        Add({spellID=raw.id,name=raw.name,output=raw.output,outputQty=raw.outputQty,
                            learned=raw.learned,reagents=raw.reagents,reagentData=Table(raw.reagents)},p,"observed",isCurrent)
                    end
                end
            end
        end
    end
    if Table(records) then
        if U.Safe(current) and type(current)=="string" then Character(records[current],true) end
        local n=0
        for key,rows in pairs(records) do
            n=n+1;if n>40 or budget<=0 then break end
            if key~=current then Character(rows,false) end
        end
    end
    local own=db and Table(db.own) and db.own
    if own and Table(own.rc) then
        local n=0
        for spell,raw in pairs(own.rc) do
            n=n+1;if n>MAX_RECIPES or budget<=0 then break end
            if U.ID(spell) and Table(raw) then
                local p=Profession(raw.sk)
                if p then
                    local made=Table(raw.mk) and raw.mk or {}
                    Add({spellID=spell,name=raw.n,output=made[1],outputCount=made[2],
                        reagents=Reagents(raw.rg,true),reagentData=Table(raw.rg)},p,"observed",false)
                end
            end
        end
    end
    return grouped,own
end
local function Coverage(group)
    local count=#group.rows
    if count==0 then return Text("Открой окно этой профессии, чтобы загрузить рецепты.","Open this profession's window to load its recipes.") end
    local description=group.scope=="all_visible"
        and Text("Рецепты из окна профессии, включая неизученные.","Recipes from the profession window, including unlearned recipes.")
        or Text("Запомненные рецепты; покрытие неполное.","Remembered recipes; coverage is incomplete.")
    if group.observed>0 then description=description..Text(" Дополнено локальными наблюдениями Mastercraft."," Supplemented by local Mastercraft observations.") end
    if group.truncated then description=description..Text(" Достигнут предел списка."," The list limit was reached.") end
    return description
end
local function Status(total)
    return Text("Каталог содержит только данные открытых профессий и локальные наблюдения. Для пополнения открой нужную профессию. Рецептов: ",
        "This catalog contains opened profession data and local observations. Open a profession to add its recipes. Recipes: ")..total
end
function C.Categories()
    local groups=Build();local out,total={},0
    for _,p in ipairs(professions) do
        local group=groups[p.key];total=total+#group.rows
        out[#out+1]={key=p.key,title=Text(p.ru,p.en),subtitle=#group.rows>0 and (Text("Рецептов: ","Recipes: ")..#group.rows) or Coverage(group),description=Coverage(group),count=#group.rows,
            profession=p.en,professionID=p.id,coverage=group.scope or "observed"}
    end
    return out,Status(total)
end
local function TrainerIndex(own)
    local index={}
    if not own or not Table(own.tr) then return index end
    local n=0
    for npc,record in pairs(own.tr) do
        n=n+1;if n>MAX_NPCS then break end
        if U.ID(npc) and Table(record) and Table(record.sv) then
            local name=Plain(record.n,200)
            local side=U.Call(_G.UnitFactionGroup,"player")
            local allowed=record.s==nil or record.s=="" or record.s=="Neutral" or record.s==side
                or record.s=="A" and side=="Alliance" or record.s=="H" and side=="Horde"
            if name and allowed then for i=1,math.min(#record.sv,1000) do
                local service=record.sv[i]
                if Table(service) and U.ID(service[1]) then
                    local skill=Number(service[2],1,1000)
                    local old=index[service[1]]
                    if not old or npc<old.id then index[service[1]]={id=npc,name=name,skill=skill,level=Number(service[3],1,1000)} end
                end
            end end
        end
    end
    return index
end
function C.Items(key)
    local p=Profession(key)
    if not p then return {},Text("Неизвестная профессия.","Unknown profession.") end
    local groups,own=Build();local group=groups[p.key]
    local trainers=TrainerIndex(own)
    for _,row in ipairs(group.rows) do
        local trainer=row.spellID and trainers[row.spellID]
        row.source=row.sourceText or Text("Источник изучения пока неизвестен.","Learning source is not known yet.")
        if trainer then
            row.npc={id=trainer.id,name=trainer.name,npcNames={}};row.skill=row.skill or trainer.skill
            row.source=Text("Обучает: ","Taught by: ")..trainer.name
            local locale=U.Call(_G.GetLocale)
            if U.Safe(locale) and type(locale)=="string" and own.loc==locale then row.npc.npcNames[locale]=trainer.name end
        end
        local requirements={}
        if row.skill then requirements[#requirements+1]=Text("Навык профессии: ","Profession skill: ")..row.skill end
        if trainer and trainer.level then requirements[#requirements+1]=Text("Уровень для обучения: ","Level to learn: ")..trainer.level end
        if row.requirementText then requirements[#requirements+1]=row.requirementText end
        row.requirements=#requirements>0 and table.concat(requirements," · ")
            or Text("Требования к обучению не подтверждены.","Learning requirements are not confirmed.")
        row.coverage=row.origin=="native" and Text("Данные клиента","Client data") or Text("Локальные наблюдения Mastercraft","Local Mastercraft observations")
    end
    table.sort(group.rows,function(a,b) if a.name==b.name then return a.key<b.key end return a.name<b.name end)
    return group.rows,Coverage(group)
end
function C.Initialize()
    if C.frame or type(_G.CreateFrame)~="function" then return end
    local frame=CreateFrame("Frame");C.frame=frame
    for _,event in ipairs({"TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_CLOSE","CRAFT_SHOW","CRAFT_UPDATE","CRAFT_CLOSE"}) do
        U.Call(frame.RegisterEvent,frame,event)
    end
    frame:SetScript("OnEvent",function(_,event)
        if event=="TRADE_SKILL_CLOSE" or event=="CRAFT_CLOSE" then C.open=false;return end
        if event=="TRADE_SKILL_SHOW" or event=="CRAFT_SHOW" then C.open=true;C.classicCraft=event=="CRAFT_SHOW" end
        if not C.open or C.pending then return end
        local function scan() C.pending=false;if C.open then C.Scan() end end
        if _G.C_Timer and type(C_Timer.After)=="function" then C.pending=true;C_Timer.After(0.5,scan) else scan() end
    end)
end
