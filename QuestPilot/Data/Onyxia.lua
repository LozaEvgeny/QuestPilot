local _,Q=...
-- Horde attunement: checked against the Forever quest database and current
-- guides on 2026-11-27. All routing metadata is separate from completion flags.
local O={sequence={4903,4941,4974,6566,6567,6568,6569,6570,6582,6583,6584,6585,6601,6602}}
Q.Onyxia=O
local source="https://www.wowhead.com/forever/guide/raids/onyxias-lair-attunement-guide"
local function w(ru,en) return {ru=ru,en=en} end
local function point(map,x,y) return {mapID=map,x=x/100,y=y/100,confidence="published",source=source} end
local gore=point(1418,5.8,47.6)
local thrall=point(1454,32,37.8)
local eitrigg=point(1454,34.6,38.6)
local rexxar=point(1443,54,2)
local myranda=point(1422,50.8,77.8)
local ember=point(1445,56.8,87.4)
local rexWords=w("Рексар ходит по дороге через Пустоши к северу Фераласа. Точка 54, 2 — северный ориентир поиска, не его текущая позиция. Ищи навстречу ему: от Двух Колоссов на север.",
    "Rexxar patrols the road through Desolace into northern Feralas. 54, 2 is a northern search landmark, not his live position. Search northwards from the Twin Colossals.")
local disguise=w("Перед разговором с Огнебором используй амулет Обмана драконов. Под маскировкой он даст задания; без неё он враждебен.",
    "Use the Amulet of Draconic Subversion before speaking to Emberstrife. The disguise enables his quests; without it he is hostile.")
local function add(id,ru,en,previous,pickup,objective,turnin,accept,work,finish,indoor)
    Q.DungeonFactNotes[id]={name=en,minLevel=55,faction="Horde",raceMask=0,
        preAll=previous or {},preAny={},otherRequirements=false,source=source,confidence="published"}
    Q.DungeonPickups[id]={name=en,minLevel=55,faction="Horde",dungeon="onyxia",source=source,confidence="published"}
    Q.DungeonSteps[id]={ruName=ru,enName=en,reviewedDungeon=true,
        instructions={accept=accept,objective=work,turnin=finish},
        points={accept=pickup and {pickup},objective=objective and {objective},turnin=turnin and {turnin}},
        inside=indoor and {objective=true} or nil,startDungeon=indoor and "spire" or nil}
end
local goreBack=w("Сдай полководцу Клинозубу в Каргате: Бесплодные земли, 5.8, 47.6.","Return to Warlord Goretooth in Kargath, Badlands, 5.8, 47.6.")
local thrallBack=w("Вернись к Траллу: Оргриммар, 32, 37.8. После сдачи проверь продолжение.","Return to Thrall in Orgrimmar, 32, 37.8. Check for the follow-up after turning in.")
local emberBack=w("Вернись к Огнебору: Пылевые топи, 56.8, 87.4. Для разговора снова используй амулет маскировки.","Return to Emberstrife in Dustwallow Marsh, 56.8, 87.4. Use the disguise amulet to talk to him again.")
add(98325,"Кровь и гром (вступление)","Blood and Thunder",{},gore,gore,gore,
    w("Необязательное вступление у Клинозуба в Каргате, с 55-го уровня.","Optional introduction from Goretooth in Kargath, level 55+."),
    w("Поговори с полководцем Клинозубом в Каргате.","Speak to Warlord Goretooth in Kargath."),goreBack)
-- This breadcrumb is shown only when already accepted. It must not become a
-- false prerequisite for players who went directly to Warlord's Command.
Q.DungeonPickups[98325].dungeon=nil
add(4903,"Приказ полководца","Warlord's Command",{},gore,nil,gore,
    w("С 55-го уровня поговори с Клинозубом в Каргате, 5.8, 47.6. Если задания нет, пройди его диалог и открой полученный приказ в сумке.",
        "At level 55, speak to Goretooth in Kargath, 5.8, 47.6. If no quest is offered, finish his dialogue and open the command item in your bags."),
    w("Нижний Пик Чёрной горы (LBRS), группа: убейте Омокка, Вуна и Змейталака. Также забери важные бумаги Черной горы с пола: проверь места у трёх боссов и подношения Уроку. Каждый должен забрать свои бумаги.",
        "Lower Blackrock Spire (LBRS), group: kill Omokk, Voone and Wyrmthalak. Also collect the Important Blackrock Documents from the floor near those bosses or Urok's tribute. Each player needs their own documents."),goreBack,true)
Q.DungeonSteps[4903].startItem=12563
add(4941,"Мудрость Эйтригга","Eitrigg's Wisdom",{4903},gore,eitrigg,thrall,goreBack,
    w("Поговори с Эйтриггом в зале Тралла: Оргриммар, 34.6, 38.6. Пройди диалог; затем сдай Траллу рядом.",
        "Talk through Eitrigg's dialogue in Thrall's chamber, Orgrimmar, 34.6, 38.6. Then turn in to Thrall nearby."),thrallBack)
add(4974,"За Орду!","For The Horde!",{4941},thrall,nil,thrall,
    w("После «Мудрости Эйтригга» возьми «За Орду!» у Тралла.","After Eitrigg's Wisdom, accept For The Horde! from Thrall."),
    w("Верхний Пик Чёрной горы (UBRS), первый заход: убейте Ренда Чернорука и забери его голову. В группе нужен обладатель Печати Вознесения для открытия двери. Затем вернись к Траллу.",
        "Upper Blackrock Spire (UBRS), first visit: kill Rend Blackhand and loot his head. Someone needs the Seal of Ascension to open the door. Return to Thrall."),thrallBack,true)
add(6566,"Что принес ветер","What the Wind Carries",{4974},thrall,thrall,thrall,thrallBack,
    w("Останься у Тралла и выслушай его рассказ до отметки выполнения в журнале.","Stay with Thrall and listen until the quest log marks the objective complete."),thrallBack)
add(6567,"Защитник Орды","The Champion of the Horde",{6566},thrall,rexxar,rexxar,thrallBack,rexWords,rexWords)
add(6568,"Завет Рексара","The Testament of Rexxar",{6567},rexxar,myranda,myranda,rexWords,
    w("Отнеси письмо Миранде Колдунье: Западные Чумные земли, 50.8, 77.8.","Deliver the testament to Myranda the Hag, Western Plaguelands, 50.8, 77.8."),
    w("Сдай письмо Миранде и возьми «Иллюзии Ока» до следующего похода в UBRS.","Turn in to Myranda and accept Oculus Illusions before returning to UBRS."))
add(6569,"Иллюзии Ока","Oculus Illusions",{6568},myranda,nil,myranda,
    w("Возьми у Миранды Колдуньи: Западные Чумные земли, 50.8, 77.8.","Accept from Myranda the Hag in Western Plaguelands, 50.8, 77.8."),
    w("Верхний Пик (UBRS), второй заход: собери 20 глаз черных драконидов. Проверяй добычу с драконидов и стражей гнездовья; счётчик — в журнале. После 20/20 вернись к Миранде.",
        "Upper Blackrock Spire (UBRS), second visit: loot 20 Black Dragonspawn Eyes from dragonkin and rookery guards. Check your quest counter; return to Myranda at 20/20."),
    w("Сдай 20 глаз Миранде; возьми «Огнебор» и получи амулет Обмана драконов.","Turn in 20 eyes to Myranda; accept Emberstrife and receive the disguise amulet."),true)
add(6570,"Огнебор","Emberstrife",{6569},myranda,ember,ember,
    w("У Миранды возьми «Огнебор». Сохрани выданный амулет Обмана драконов.","Accept Emberstrife from Myranda. Keep the provided Amulet of Draconic Subversion."),disguise,emberBack)
local skullStart=w("У Огнебора под маскировкой возьми сразу три задания: Провидец, Сомнус и Хроналис. Их можно выполнить в любом порядке.",
    "While disguised, accept all three tests from Emberstrife: Scryer, Somnus and Chronalis. They can be completed in any order.")
add(6582,"Черепа: Провидец","The Test of Skulls, Scryer",{6570},ember,point(1452,53.6,55.8),ember,skullStart,
    w("Группой доберитесь до Провидца в пещере Мазторил, Зимние Ключи, около 53.6, 55.8. Убейте дракона и забери череп. На пути элитные дракониды.",
        "With a group, reach Scryer inside Mazthoril, Winterspring, around 53.6, 55.8. Kill him and loot the skull; elite dragonkin guard the cave."),emberBack)
add(6583,"Черепа: Сомнус","The Test of Skulls, Somnus",{6570},ember,point(1435,76,66.6),ember,skullStart,
    w("Группой найдите и убейте Сомнуса на юго-востоке Болота Печали; забери череп. Около 76, 66.6 — район поиска: дракон патрулирует, а не стоит на метке.",
        "Find and kill Somnus with a group in southeastern Swamp of Sorrows; loot the skull. Around 76, 66.6 is a search area, not his live position."),emberBack)
add(6584,"Черепа: Хроналис","The Test of Skulls, Chronalis",{6570},ember,point(1446,64.6,50.6),ember,skullStart,
    w("Группой убейте Хроналиса у Пещер Времени: Танарис, около 64.6, 50.6. Забери череп. Когда три черепа собраны, вернись к Огнебору и сдай все три задания.",
        "Kill Chronalis with a group near the Caverns of Time, Tanaris, around 64.6, 50.6. Loot his skull. Once all three skulls are collected, return to Emberstrife and turn in all three tests."),emberBack)
add(6585,"Черепа: Акстроз","The Test of Skulls, Axtroz",{6582,6583,6584},ember,point(1437,83,48.6),ember,
    w("Только после сдачи ВСЕХ трёх черепов возьми у Огнебора задание на Акстроза.","After turning in ALL three skull quests, accept the Axtroz test from Emberstrife."),
    w("Группой убейте Акстроза у Грим Батола в Болотине. Около 83, 48.6 — ориентир: ищи вдоль дороги. Забери череп и вернись к Огнебору.",
        "Kill Axtroz with a group near Grim Batol in Wetlands. Around 83, 48.6 is a search landmark along his patrol road. Loot the skull and return to Emberstrife."),emberBack)
add(6601,"Вознесение","Ascension...",{6585},ember,rexxar,rexxar,
    w("После Акстроза возьми «Вознесение» у Огнебора и получи амулет Угасающего Пламени Дракона.","After Axtroz, accept Ascension... from Emberstrife and receive the Dull Drakefire Amulet."),rexWords,
    w("Найди Рексара, сдай «Вознесение» и возьми «Кровь могучего черного дракона». Старый русский текст базы может ошибочно упоминать Рокаро; получатель в Forever — Рексар.",
        "Find Rexxar, turn in Ascension... and accept Blood of the Black Dragon Champion. Some inherited quest text names Rokaro; the Forever recipient is Rexxar."))
add(6602,"Кровь могучего черного дракона","Blood of the Black Dragon Champion",{6601},rexxar,nil,rexxar,rexWords,
    w("Верхний Пик (UBRS), третий заход: дойдите до генерала Драккисата, убейте его и забери кровь. Это финальный поход за амулетом Ониксии; затем нужно сдать квест Рексару.",
        "Upper Blackrock Spire (UBRS), third visit: kill General Drakkisath and loot his blood. This is the final dungeon trip for the attunement; you still need to turn in to Rexxar."),
    w("Сдай кровь Рексару и получи Амулет Пламени дракона — доступ в Логово Ониксии. Храни амулет в сумках для входа в рейд.",
        "Return the blood to Rexxar for the Drakefire Amulet, granting access to Onyxia's Lair. Keep it in your bags for raid entry."),true)

Q.DungeonCatalog.onyxia={id="onyxia",instanceID=249,low=55,high=60,
    name={ruRU="Ониксия — доступ (Орда)",enUS="Onyxia attunement (Horde)"},source=source,confidence="published"}
Q.DungeonGuides.onyxia={faction="Horde",attunement=true,reviewed="2026-11-27",source=source,
    intro=w("Награда: Амулет Пламени дракона — доступ к Ониксии. 14 обязательных заданий, начало с 55-го уровня. Blood and Thunder — необязательное вступление.",
        "Reward: Drakefire Amulet, access to Onyxia. 14 required quests, starting at level 55. Blood and Thunder is an optional introduction."),
    preparation=w("Маршрут: LBRS → Тралл → UBRS (Ренд) → Рексар и Миранда → UBRS (20 глаз) → три дракона → Акстроз → Рексар → UBRS (Драккисат). Четыре отдельных похода: один LBRS и три UBRS. Между ними обязательны сдачи и новые задания.",
        "Route: LBRS → Thrall → UBRS (Rend) → Rexxar and Myranda → UBRS (20 eyes) → three dragons → Axtroz → Rexxar → UBRS (Drakkisath). Plan one LBRS and three UBRS visits, with turn-ins and new quests between them."),
    classNotes={[7]=w("Для шамана-хила: LBRS разумно пробовать с 56–57 в подготовленной группе. UBRS и драконов до 60 лучше проходить на 58–59 с сильной группой; самый спокойный вариант — 60. Это рекомендация, не ограничение задания. Нужны актуальные ранги лечения, вещи на интеллект/лечение и вода.",
        "For a shaman healer: consider LBRS at 56–57 with a prepared group. Before 60, aim for 58–59 with a strong group for UBRS and dragons; level 60 is the comfortable option. This is advice, not a quest requirement. Bring current healing ranks, healing/intellect gear and water.")},
    quests={{id=6602,goal=6602,sequence=O.sequence,ru="Доступ к Ониксии → Амулет Пламени дракона",en="Onyxia attunement → Drakefire Amulet",minLevel=55,
        ruWhere="Клинозуб: Каргат, Бесплодные земли, 5.8, 47.6.",enWhere="Goretooth: Kargath, Badlands, 5.8, 47.6.",
        ruSteps="Сдай 14 этапов. Три первых черепа берутся вместе и сдаются до Акстроза. Завершение — сдача крови Рексару и получение амулета.",
        enSteps="Turn in all 14 stages. Accept the first three skull tests together and turn them all in before Axtroz. Finish by returning Drakkisath's blood to Rexxar for the amulet."}}}

-- Only reorder the parallel tests within their existing slots. Never infer
-- completion, skip AND requirements, or change an unrelated chain's ordering.
function O.OrderRows(rows,s,k)
    local group={[6582]=true,[6583]=true,[6584]=true}
    local slots,tests={},{}
    for i,row in ipairs(rows) do if group[row.id] then slots[#slots+1]=i;tests[#tests+1]=row end end
    local function rank(row)
        if s.completed[row.id] and not s.quests[row.id] then return 0 end
        local log=s.quests[row.id]
        return not log and 1 or not log.ready and 2 or 3
    end
    table.sort(tests,function(a,b) if rank(a)~=rank(b) then return rank(a)<rank(b) end;return a.id<b.id end)
    for i,index in ipairs(slots) do rows[index]=tests[i] end
    if s.quests[98325] and not s.quests[4903] and not s.completed[4903] then
        for i,row in ipairs(rows) do if row.id==4903 then
            table.insert(rows,i,{id=98325,fact=Q.Dungeons:Fact(98325,k)});break
        end end
    end
end

function O.Progress(s)
    local n=0
    for _,id in ipairs(O.sequence) do if s.completed[id] and not s.quests[id] then n=n+1 end end
    return Q.Handbook.Text("Доступ к Ониксии: сдано ","Onyxia attunement: turned in ")..n.."/14"
        ..(s.completed[6602] and not s.quests[6602] and Q.Handbook.Text(" · амулет получен"," · amulet earned") or "")
end
