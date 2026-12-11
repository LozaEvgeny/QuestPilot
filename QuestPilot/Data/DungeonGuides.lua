local _,Q=...
-- Original RU/EN instructions. Published quest facts reviewed 2026-09-28;
-- coordinates are landmarks, not an in-game verified walking route.
-- Kept in the journey adapter rather than the general leveling/provider DB.
local source="https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location"
local ruins="https://www.icy-veins.com/wow-forever/ruins-of-lordaeron-quests"
local function point(map,x,y)
    return {mapID=map,x=x/100,y=y/100,confidence="published",source=source}
end
local function words(ru,en) return {ru=ru,en=en} end
local function step(id,ru,en,level,where,work,finish,pickup,objective,turnin,previous,inside,options)
    options=options or {}
    local url=options.source or ("https://www.wowhead.com/forever/quest=" .. id)
    local note={name=en,minLevel=level,faction="Horde",raceMask=0,preAll=previous and {previous} or {},preAny={},source=url,confidence="published"}
    -- Neutral quests remain neutral in facts; the curated itinerary is Horde-only.
    if options.neutral then note.faction=nil end
    Q.DungeonFactNotes[id]=note
    Q.DungeonPickups[id]={name=en,minLevel=level,faction=note.faction,inside=inside and inside.accept or nil,
        dungeon=options.dungeon,source=url,confidence="published"}
    local instructions={accept=where,objective=work,turnin=finish}
    local points={accept=pickup and {pickup},objective=objective and {objective},turnin=turnin and {turnin}}
    local textOnly={}
    for action,text in pairs(instructions) do
        if text and not points[action] and not (inside and inside[action]) then textOnly[action]=true end
    end
    Q.DungeonSteps[id]={ruName=ru,enName=en,instructions=instructions,points=points,textOnly=textOnly,
        inside=inside,startItem=options.startItem}
end
local function quest(id,goal,sequence,ru,en,where,overview,level,drop)
    return {id=id,goal=goal,sequence=sequence,ru=ru,en=en,ruWhere=where.ru,enWhere=where.en,
        ruSteps=overview.ru,enSteps=overview.en,minLevel=level,drop=drop}
end

-- City of Dalaran, Horde: reviewed 2026-11-09. QuestieDB 1.0.11 omits the
-- attunement links and the footlocker's spawn. The key chain is OUTSIDE;
-- Source of Power's constructs are INSIDE, even if a map POI says otherwise.
local dalaranSource="https://www.wowhead.com/forever/news/how-to-become-attuned-to-city-of-dalaran-dungeon-as-horde-in-wow-forever-383256"
local function dalaranPoint(map,x,y)
    local p=point(map,x,y); p.source=dalaranSource; return p
end
local wordeen=dalaranPoint(1424,61.6,20.9)
-- Landmark: Belamoore's house, not a measured position of the chest.
local prisonHouse=dalaranPoint(1416,17.8,83.0)
prisonHouse.source="https://www.wowhead.com/forever/quest=93680/key-to-the-city"
local modera=dalaranPoint(1421,68.6,45.1)
local melisara=dalaranPoint(1424,62.6,20.7)
local felben=dalaranPoint(1458,46.6,74.1)
local wordeenWhere=words("Волхв Вурден Сиянье Бездны: Мельница Таррен, Предгорья Хилсбрада, 61.6, 20.9. С 30-го уровня возьми «Ключ от города» и «Взлом тюрьмы».",
    "Magus Wordeen Voidglare: Tarren Mill, Hillsbrad Foothills, 61.6, 20.9. From level 30, accept Key to the City and Prison Break In.")
local wordeenReturn=words("Вернись к волхву Вурдену Сиянье Бездны на Мельницу Таррен: Предгорья Хилсбрада, 61.6, 20.9, и сдай задание.",
    "Return to Magus Wordeen Voidglare in Tarren Mill, Hillsbrad Foothills, 61.6, 20.9, and turn in the quest.")
local keyWork=words("Запачканный ключ лежит в сундуке Warden's Footlocker на первом этаже двухэтажного дома тюремщицы Беламур в лагере у озера Лордамер. Ориентир дома: Альтеракские горы, около 17.8, 83.0. Открой сундук и забери ключ; это снаружи подземелья. Затем вернись к Вурдену.",
    "Loot the Grimy Key from the Warden's Footlocker on the ground floor of Warden Belamoore's two-storey house in Lordamere Internment Camp. House landmark: Alterac Mountains, about 17.8, 83.0. This is outside the dungeon. Return to Wordeen with the key.")
local prisonWork=words("В лагере у озера Лордамер снаружи Даларана найди четырёх беглецов и собери четыре кровавых артефакта по журналу «Взлом тюрьмы». Ключ из сундука находится в том же лагере. Сдай Вурдену оба задания, чтобы открыть «Даларанские патрули».",
    "Find the four fugitives in Lordamere Internment Camp outside Dalaran and collect the four bloodstone artifacts listed in Prison Break In. The key's chest is in the same camp. Turn in both quests to Wordeen to unlock Dalaran Patrols.")
local patrolStart=words("Сдай оба задания: «Взлом тюрьмы» и «Ключ от города». Затем возьми «Даларанские патрули» у Вурдена на Мельнице Таррен, 61.6, 20.9.",
    "Turn in both Prison Break In and Key to the City, then accept Dalaran Patrols from Wordeen in Tarren Mill, 61.6, 20.9.")
local patrolWork=words("Убей даларанских призывателей и порабощённых элементалей снаружи Даларана, в Альтеракских горах. Количество оставшихся целей смотри в журнале. Затем сдай задание Вурдену на Мельнице Таррен.",
    "Kill Dalaran Summoners and Elemental Slaves outside Dalaran in Alterac Mountains. Follow the remaining counts in your quest log, then return to Wordeen in Tarren Mill.")
local bloodStart=words("Сдай «Ключ от города» и цепочку «Взлом тюрьмы» → «Даларанские патрули». Затем возьми Blood in the Streets у Вурдена на Мельнице Таррен, 61.6, 20.9.",
    "Turn in Key to the City and the Prison Break In → Dalaran Patrols chain. Then accept Blood in the Streets from Wordeen in Tarren Mill, 61.6, 20.9.")
local moderaWhere=words("Образ верховного мага Модеры стоит СНАРУЖИ у входа в канализацию Даларана: Серебряный бор, около 68.6, 45.1. Сдай Blood in the Streets и возьми Heart of Disruption: вместе с ним получишь Dalaran Sewer Key для входа.",
    "The Image of Archmage Modera is OUTSIDE the Dalaran sewer entrance: Silverpine Forest, about 68.6, 45.1. Turn in Blood in the Streets and accept Heart of Disruption, which provides the Dalaran Sewer Key for entry.")
local heartWork=words("Ключ от канализации выдаётся ПРИ ПОЛУЧЕНИИ Heart of Disruption у Модеры. После этого входите группой в Город Даларан и добудьте Arcane Mote внутри подземелья. Сдача — Вурдену на Мельнице Таррен.",
    "Modera provides the Dalaran Sewer Key WHEN YOU ACCEPT Heart of Disruption. Then enter City of Dalaran with your group and recover the Arcane Mote inside the dungeon. Turn in to Wordeen in Tarren Mill.")
step(93680,"Ключ от города","Key to the City",30,wordeenWhere,keyWork,wordeenReturn,
    wordeen,prisonHouse,wordeen,nil,nil,{dungeon="dalaran"})
step(544,"Взлом тюрьмы","Prison Break In",30,wordeenWhere,prisonWork,wordeenReturn,
    wordeen,nil,wordeen,nil,nil,{dungeon="dalaran"})
step(545,"Даларанские патрули","Dalaran Patrols",30,patrolStart,patrolWork,wordeenReturn,
    wordeen,nil,wordeen,544,nil,{dungeon="dalaran"})
Q.DungeonFactNotes[545].preAll={93680,544}
-- Retain objective-aware provider points for the two outdoor multi-target quests.
Q.DungeonSteps[544].textOnly.objective=nil
Q.DungeonSteps[545].textOnly.objective=nil
step(92434,"Blood in the Streets","Blood in the Streets",30,bloodStart,moderaWhere,moderaWhere,
    wordeen,modera,modera,nil,nil,{dungeon="dalaran",source=dalaranSource})
Q.DungeonFactNotes[92434].preAll={93680,545}
step(96984,"Heart of Disruption","Heart of Disruption",24,moderaWhere,heartWork,wordeenReturn,
    modera,nil,wordeen,92434,{objective=true},{dungeon="dalaran",source=dalaranSource})
local graveWhere=words("Мелизара: Мельница Таррен, Предгорья Хилсбрада, 62.6, 20.7. Возьми «Могильный рыцарь» с 24-го уровня.",
    "Melisara: Tarren Mill, Hillsbrad Foothills, 62.6, 20.7. Accept The Grave Knight from level 24.")
local graveWork=words("ВНУТРИ Города Даларан убейте Атриксиса по заданию «Могильный рыцарь». Затем вернись к Мелизаре на Мельницу Таррен, 62.6, 20.7.",
    "Kill Atrexis INSIDE City of Dalaran for The Grave Knight. Then return to Melisara in Tarren Mill, 62.6, 20.7.")
step(96986,"Могильный рыцарь","The Grave Knight",24,graveWhere,graveWork,
    words("Сдай «Могильного рыцаря» Мелизаре на Мельнице Таррен, 62.6, 20.7.","Turn in The Grave Knight to Melisara in Tarren Mill, 62.6, 20.7."),
    melisara,nil,melisara,nil,{objective=true},{dungeon="dalaran"})
local sourceWhere=words("Доктор Мартин Фелбен: Подгород, Аптекариум, 46.6, 74.1. Возьми «Источник силы» с 24-го уровня; сердечники добываются внутри Даларана после входа.",
    "Doctor Martin Felben: the Apothecarium, Undercity, 46.6, 74.1. Accept Source of Power from level 24; its cores are collected inside Dalaran after entering.")
local sourceWork=words("Соберите треснувшие сердечники часовых ВНУТРИ подземелья Город Даларан. Это не шаг получения ключа. Перед первым входом закончи цепочку ключа у Вурдена и Модеры.",
    "Collect Cracked Sentry Cores INSIDE the City of Dalaran dungeon. This is not a step of obtaining the key. Before your first entry, finish the key chain from Wordeen and Modera.")
step(96988,"Источник силы","Source of Power",24,sourceWhere,sourceWork,
    words("Сдай сердечники доктору Мартину Фелбену в Подгороде, 46.6, 74.1.","Return the cores to Doctor Martin Felben in Undercity, 46.6, 74.1."),
    felben,nil,felben,nil,{objective=true},{dungeon="dalaran"})
local rexWhere=words("ВНУТРИ Даларана, в начале канализации, возьми Opportunistic Education у Rexxie. До получения ключа к этому заданию идти не нужно.",
    "INSIDE Dalaran, at the start of the sewers, accept Opportunistic Education from Rexxie. Do not travel to this quest before obtaining entry.")
local bookWork=words("Найди книгу Founding of Dalaran в библиотеке внутри подземелья и отнеси её Rexxie в начале канализации.",
    "Find the Founding of Dalaran book in the library inside the dungeon and return it to Rexxie at the start of the sewers.")
step(96987,"Opportunistic Education","Opportunistic Education",24,rexWhere,bookWork,
    words("Сдай книгу Rexxie внутри Даларана, в начале канализации.","Return the book to Rexxie inside Dalaran, at the start of the sewers."),
    nil,nil,nil,nil,{accept=true,objective=true,turnin=true},{dungeon="dalaran",neutral=true})
Q.DungeonGuides.dalaran={faction="Horde",reviewed="2026-11-09",source=dalaranSource,
    intro=words("Для своего ключа сначала выполни цепочку с 30-го уровня снаружи Даларана. «Источник силы» и «Могильный рыцарь» выполняются уже внутри.",
        "Obtain your own key through the level 30 chain outside Dalaran. Source of Power and The Grave Knight are completed inside."),
    preparation=words("1. Вурден, Мельница Таррен: «Ключ от города» + «Взлом тюрьмы» → «Даларанские патрули».\n2. Blood in the Streets → Модера снаружи входа → принять Heart of Disruption и получить ключ.\n3. До входа также возьми «Могильный рыцарь» и «Источник силы». Opportunistic Education берётся внутри.",
        "1. Wordeen, Tarren Mill: Key to the City + Prison Break In → Dalaran Patrols.\n2. Blood in the Streets → Modera outside the entrance → accept Heart of Disruption and receive the key.\n3. Also pick up The Grave Knight and Source of Power before entering. Opportunistic Education starts inside."),
    quests={
        quest(96984,96984,{93680,544,545,92434,96984},"Ключ в Даларан → Heart of Disruption","Dalaran key → Heart of Disruption",wordeenWhere,moderaWhere,30),
        quest(96986,96986,{96986},"Могильный рыцарь","The Grave Knight",graveWhere,graveWork,24),
        quest(96988,96988,{96988},"Источник силы","Source of Power",sourceWhere,sourceWork,24),
        quest(96987,96987,{96987},"Opportunistic Education","Opportunistic Education",rexWhere,bookWork,24,true),
    }}

-- Excavation Site, Horde: reviewed 2026-11-08 against the Forever quest pages.
-- QuestieDB 1.0.11 omits both chain links. In particular, Bashana does NOT
-- offer Earthen Echo until the item-started Elder Knowledge has been turned in.
local excavationSource="https://www.wowhead.com/forever/guide/excavation-site-wetlands-dungeon-overview-location-rewards"
local function excavationPoint(map,x,y)
    local p=point(map,x,y); p.source=excavationSource; return p
end
local borstan=excavationPoint(1454,57.4,53.3)
local zaruk=excavationPoint(1417,74.5,35.6)
local agent=excavationPoint(1437,51.5,59.2)
local bashana=excavationPoint(1456,70.8,33.8)
local muln=excavationPoint(1412,33.4,22.6)
local borstanWhere=words("Борстан: Оргриммар, район учителя кулинарии, 57.4, 53.3. Возьми Changing Tastes с 24-го уровня.",
    "Borstan: Orgrimmar, by the cooking trainer, 57.4, 53.3. Accept Changing Tastes from level 24.")
local meatWork=words("В Раскопках в Болотине соберите 4 Thicket Raptor Meat с местных ящеров. Затем отнеси мясо Борстану в Оргриммар.",
    "Collect 4 Thicket Raptor Meat from raptors inside Excavation Site: Wetlands. Return the meat to Borstan in Orgrimmar.")
local zarukWhere=words("Зарук: Павший Молот, Нагорье Арати, 74.5, 35.6. Сначала возьми Dragonmaw Rumors; без сдачи этого поручения посланница не выдаёт Open the Maw.",
    "Zaruk: Hammerfall, Arathi Highlands, 74.5, 35.6. First accept Dragonmaw Rumors; turn it in before the agent offers Open the Maw.")
local agentWhere=words("Посланница стражей смерти: Болотина, 51.5, 59.2, снаружи Раскопок. От камня встреч у скалы Тельген поднимись по тропе в горы. Сдай Dragonmaw Rumors и возьми Open the Maw ДО входа.",
    "Deathstalker Agent: Wetlands, 51.5, 59.2, outside Excavation Site. Follow the uphill path from the meeting stone near Thelgen Rock. Turn in Dragonmaw Rumors and accept Open the Maw BEFORE entering.")
local mawWork=words("Внутри Раскопок убейте 2 Dragonmaw Saboteur и 4 Dragonmaw Warder, добудьте Dragonmaw Dispatch. После выполнения вернись к посланнице снаружи, 51.5, 59.2.",
    "Inside Excavation Site, kill 2 Dragonmaw Saboteurs and 4 Dragonmaw Warders and recover the Dragonmaw Dispatch. Return to the agent outside at 51.5, 59.2.")
local relicStart=words("Начало ВНУТРИ Раскопок: после победы над Relic Guardian забери Titan Relic и нажми предмет правой кнопкой в сумке, чтобы взять Elder Knowledge. К Башане до получения реликвии ехать не нужно.",
    "Starts INSIDE Excavation Site: defeat Relic Guardian, loot the Titan Relic and right-click it in your bags to accept Elder Knowledge. Do not travel to Bashana before obtaining the relic.")
local relicReturn=words("Отнеси Titan Relic Башане Руническому Тотему: Громовой Утёс, Возвышенность Старейшин, 70.8, 33.8. Сдай Elder Knowledge, затем возьми Earthen Echo.",
    "Take the Titan Relic to Bashana Runetotem on Elder Rise, Thunder Bluff, 70.8, 33.8. Turn in Elder Knowledge, then accept Earthen Echo.")
local echoStart=words("Башана Рунический Тотем, Громовой Утёс, 70.8, 33.8. Earthen Echo выдаётся ТОЛЬКО после сдачи Elder Knowledge с реликвией из Раскопок; это продолжение после похода.",
    "Bashana Runetotem, Thunder Bluff, 70.8, 33.8. Earthen Echo is offered ONLY after turning in Elder Knowledge with the dungeon relic; this is a follow-up after your run.")
local echoReturn=words("Отнеси реликвию Muln Earthfury на плато Skywatcher в северо-западном Мулгоре, 33.4, 22.6, в большом шатре. Подъём на плато начинается около 39.7, 16.9.",
    "Take the relic to Muln Earthfury at Skywatcher Plateau in northwest Mulgore, 33.4, 22.6, in the large tent. The path up starts around 39.7, 16.9.")
step(95697,"Changing Tastes","Changing Tastes",24,borstanWhere,meatWork,
    words("Сдай мясо Борстану в Оргриммаре, 57.4, 53.3.","Return the meat to Borstan in Orgrimmar, 57.4, 53.3."),
    borstan,nil,borstan,nil,{objective=true},{dungeon="excavation"})
step(95663,"Dragonmaw Rumors","Dragonmaw Rumors",24,zarukWhere,agentWhere,agentWhere,
    zaruk,agent,agent,nil,nil,{dungeon="excavation"})
step(95682,"Open the Maw","Open the Maw",24,agentWhere,mawWork,
    words("Сдай Open the Maw посланнице стражей смерти снаружи Раскопок: Болотина, 51.5, 59.2.",
        "Turn in Open the Maw to the Deathstalker Agent outside Excavation Site: Wetlands, 51.5, 59.2."),
    agent,nil,agent,95663,{objective=true},{dungeon="excavation"})
step(95664,"Elder Knowledge","Elder Knowledge",24,relicStart,relicReturn,relicReturn,
    nil,bashana,bashana,nil,{accept=true},{dungeon="excavation",startItem=270866})
step(98823,"Earthen Echo","Earthen Echo",24,echoStart,echoReturn,echoReturn,
    bashana,muln,muln,95664,nil,{dungeon="excavation"})
Q.DungeonSteps[98823].coordinatePoints={point(1412,39.7,16.9)} -- path up in Mulgore, not the NPC
Q.DungeonGuides.excavation={faction="Horde",reviewed="2026-11-08",source=excavationSource,
    intro=words("Две цепочки готовятся до входа, ещё одна начинается с добычи внутри. Все эти задания — с 24-го уровня.",
        "Prepare two quest lines before entering; another starts from loot inside. All these quests require level 24."),
    preparation=words("1. Возьми Changing Tastes у Борстана в Оргриммаре.\n2. Возьми Dragonmaw Rumors у Зарука в Арати, сдай посланнице снаружи Раскопок и возьми Open the Maw.\n3. Elder Knowledge начинается с реликвии внутри. Earthen Echo у Башаны — только после её сдачи.",
        "1. Accept Changing Tastes from Borstan in Orgrimmar.\n2. Accept Dragonmaw Rumors from Zaruk in Arathi, turn it in to the agent outside Excavation Site and accept Open the Maw.\n3. Elder Knowledge starts from the relic inside. Bashana offers Earthen Echo only after that turn-in."),
    quests={
        quest(95697,95697,{95697},"Changing Tastes","Changing Tastes",borstanWhere,meatWork,24),
        quest(95682,95682,{95663,95682},"Dragonmaw Rumors → Open the Maw","Dragonmaw Rumors → Open the Maw",zarukWhere,agentWhere,24),
        quest(95664,98823,{95664,98823},"Elder Knowledge → Earthen Echo","Elder Knowledge → Earthen Echo",relicStart,relicReturn,24,true),
    }}

-- BFD: reviewed against the Forever quest pages and the pinned QuestieDB on
-- 2026-10-13. The shoreline point is a cave entrance, never an indoor target.
local ashenvale=1440
local jeneu=point(ashenvale,11.6,34.3)
local bfdCaves=point(ashenvale,14.5,14.2)
local jeneuWhere=words("Дже'неу Санкри: форт Зорам'гар, западный берег Ясеневого леса, 11.6, 34.3.",
    "Je'neu Sancrea: Zoram'gar Outpost on Ashenvale's western coast, 11.6, 34.3.")
local jeneuReturn=words("Вернись к Дже'неу Санкри в форт Зорам'гар (Ясеневый лес, 11.6, 34.3) и сдай задание.",
    "Return to Je'neu Sancrea at Zoram'gar Outpost (Ashenvale, 11.6, 34.3) and turn in the quest.")
local sapphireWork=words("Иди на север по берегу к пещерам Пучины (14.5, 14.2). В туннелях до портала собирай синие кристаллы со стен: нужно 20 сапфиров Аку'май. Кристаллы встречаются и внутри данжа. Затем сдай Дже'неу.",
    "Head north along the coast to the BFD caves (14.5, 14.2). Gather blue wall crystals in the tunnels before the portal for 20 Sapphires of Aku'Mai. Crystals also occur inside. Return to Je'neu.")
local noteStart=words("В туннелях Пучины ДО портала убивай жриц прилива из Непроглядной Пучины. Подбери «Отсыревшую записку» и нажми её в сумке. Выпадение случайное; Дже'неу не выдаёт этот первый этап.",
    "Kill Blackfathom Tide Priestesses in the caves BEFORE the instance portal. Loot a Damp Note and right-click it in your bags. It is a random drop; Je'neu does not offer this first stage.")
local noteReturn=words("Отнеси отсыревшую записку Дже'неу Санкри в Зорам'гар (11.6, 34.3). После сдачи возьми одноимённое продолжение на убийство Лоргуса Джетта.",
    "Take the Damp Note to Je'neu at Zoram'gar (11.6, 34.3). Turn it in and accept the same-named follow-up to kill Lorgus Jett.")
local lorgusWork=words("Внутри Пучины убейте Лоргуса Джетта в проходе к области Сумеречного Молота. После зачёта вернись к Дже'неу Санкри в Зорам'гар.",
    "Inside BFD, kill Lorgus Jett in the passage toward the Twilight's Hammer area. Return to Je'neu at Zoram'gar once credited.")
local coreWork=words("Внутри Пучины, в области Сумеречного Молота, нырни за «Глубинным сердечником». Его подбор вызывает Барона Акваниса: приготовьтесь всей группой. Сердечник отнеси Дже'неу в Зорам'гар.",
    "Dive for the Fathom Core in the Twilight's Hammer area inside BFD. Picking it up summons Baron Aquanis, so prepare your group. Return the core to Je'neu at Zoram'gar.")
local thaelridWhere=words("Внутри Пучины найди стража Талрида: из зала с черепахой Гхаму-ра проплыви под водой в боковую пещеру с костром. Возьми квест у лежащего стража.",
    "Inside BFD, find Argent Guard Thaelrid: swim from Ghamoo-ra's turtle chamber into the side cave with a campfire. Accept the quest from the wounded guard.")
local bashanaReturn=words("Отнеси голову Келриса Башане Руническому Тотему: Громовой Утёс, Возвышенность Старейшин, 71.1, 34.2.",
    "Take Kelris's head to Bashana Runetotem: Elder Rise, Thunder Bluff, 71.1, 34.2.")
local aquanisStart=words("Внутри Пучины подбор глубинного сердечника вызывает Барона Акваниса. Убейте его, забери «Странную водяную сферу» и нажми её в сумке, чтобы принять задание.",
    "Picking up the Fathom Core inside BFD summons Baron Aquanis. Kill him, loot the Strange Water Globe and right-click it in your bags to start the quest.")
step(6562,"Угроза из Глубин","Trouble in the Deeps",17,
    words("Цунаман: Приют Солнечного Камня в Когтистых горах, 47.4, 64.3. Это необязательное вводное поручение.",
        "Tsunaman: Sun Rock Retreat, Stonetalon Mountains, 47.4, 64.3. This is an optional introduction."),
    jeneuReturn,jeneuReturn,point(1442,47.4,64.3),jeneu,jeneu,nil,nil,{dungeon="bfd"})
step(6563,"Сущность Аку'май","The Essence of Aku'Mai",17,jeneuWhere,sapphireWork,jeneuReturn,
    jeneu,bfdCaves,jeneu,nil,nil,{dungeon="bfd"})
Q.DungeonSteps[6563].alsoInside={objective=true}
Q.DungeonSteps[6563].indoorInstructions={objective=words("Собирай синие кристаллы со стен внутри Пучины: нужно 20 сапфиров Аку'май. Оставшееся количество смотри в журнале. После сбора отнеси их Дже'неу в Зорам'гар.",
    "Gather blue wall crystals inside BFD for 20 Sapphires of Aku'Mai. Check your journal for the remaining count. Return them to Je'neu at Zoram'gar after collecting them.")}
step(6564,"Верность Древним богам — записка","Allegiance to the Old Gods — note",17,noteStart,noteReturn,noteReturn,
    bfdCaves,jeneu,jeneu,nil,nil,{dungeon="bfd",startItem=16790})
-- 6562 is a breadcrumb to 6563, not a prerequisite for the item-started note.
-- Its inherited preAny link would send a player at Je'neu back to Stonetalon.
step(6565,"Верность Древним богам — Лоргус","Allegiance to the Old Gods — Lorgus",17,jeneuWhere,lorgusWork,jeneuReturn,
    jeneu,nil,jeneu,6564,{objective=true},{dungeon="bfd"})
step(6921,"Среди руин","Amongst the Ruins",21,jeneuWhere,coreWork,jeneuReturn,
    jeneu,nil,jeneu,nil,{objective=true},{dungeon="bfd"})
step(6561,"Жестокость Черных Глубин","Blackfathom Villainy",18,thaelridWhere,
    words("Убейте Повелителя сумрака Келриса у алтаря в области Сумеречного Молота. Забери голову с его тела; её нужно сдать Башане в Громовом Утёсе.",
        "Kill Twilight Lord Kelris at the altar in the Twilight's Hammer area. Loot his head and deliver it to Bashana in Thunder Bluff."),
    bashanaReturn,nil,nil,point(1456,71.1,34.2),nil,{accept=true,objective=true},{dungeon="bfd"})
step(6922,"Барон Акванис","Baron Aquanis",21,aquanisStart,jeneuReturn,jeneuReturn,
    nil,jeneu,jeneu,nil,{accept=true},{dungeon="bfd",startItem=16782})
local bfdIntroduction=quest(6562,6562,{6562},"Угроза из Глубин","Trouble in the Deeps",jeneuWhere,
    words("Если это поручение уже в журнале, сдай его Дже'неу. Ехать за ним обратно к Цунаману для других квестов не требуется.",
        "If this introduction is in your journal, turn it in to Je'neu. You do not need to travel back to Tsunaman for the other quests."),17)
bfdIntroduction.liveOnly=true
-- A neutral quest already accepted by this character remains visible even
-- though its Darnassus pickup is excluded from the default Horde itinerary.
local bfdLiveThaelrid=quest(1198,1198,{1198},"В поисках Талрида","In Search of Thaelrid",thaelridWhere,thaelridWhere,18,true)
bfdLiveThaelrid.liveOnly=true
Q.DungeonSteps[1198]={instructions={objective=thaelridWhere,turnin=thaelridWhere},inside={objective=true,turnin=true}}
Q.DungeonGuides.bfd={faction="Horde",reviewed="2026-10-13",source=source,
    intro=words("Сначала возьми задания у Дже'неу в Зорам'гаре. Записку ищи в пещерах до портала; Талрида и Барона — внутри, с группой.",
        "First collect Je'neu's quests at Zoram'gar. Find the note in the caves before the portal; Thaelrid and the Baron are inside with your group."),
    preparation=words("1. У Дже'неу возьми «Сущность Аку'май» и, с уровня 21, «Среди руин».\n2. В пещерах собери сапфиры и отсыревшую записку с жриц прилива.\n3. Сдай записку Дже'неу и возьми продолжение на Лоргуса. Затем возвращайтесь группой в данж.",
        "1. Accept The Essence of Aku'Mai and, at level 21, Amongst the Ruins from Je'neu.\n2. Collect sapphires and the Damp Note from Tide Priestesses in the caves.\n3. Turn in the note and accept the Lorgus follow-up, then return with your group."),
    entry=words("Ясеневый лес: от Зорам'гара иди на север вдоль берега к руинам (14.5, 14.2). Нырни в затопленный проход и пройди пещеры до портала. Метка указывает вход с берега; цели внутри описаны в квестах.",
        "Ashenvale: head north along the coast from Zoram'gar to the ruins (14.5, 14.2). Dive into the flooded passage and follow the caves to the portal. The pin marks the coastal entrance; individual quests describe indoor targets."),
    classNotes={[9]=words("Чернокнижник: для «Шара Соран'рука» здесь нужны 3 фрагмента с послушников Сумеречного Молота. Большой фрагмент добывается отдельно в Крепости Тёмного Клыка. Полный маршрут — вкладка «Классовые квесты».",
        "Warlock: The Orb of Soran'ruk needs 3 fragments from Twilight Acolytes here. The large fragment comes from Shadowfang Keep. Open Class quests for the full route.")},
    quests={
        bfdIntroduction,
        quest(6563,6563,{6563},"Сущность Аку'май","The Essence of Aku'Mai",jeneuWhere,sapphireWork,17),
        quest(6921,6921,{6921},"Среди руин","Amongst the Ruins",jeneuWhere,coreWork,21),
        quest(6564,6565,{6564,6565},"Верность Древним богам","Allegiance to the Old Gods",noteStart,
            words("Добудь и открой записку до портала; сдай Дже'неу, возьми продолжение, убейте Лоргуса внутри и вернись в Зорам'гар.",
                "Find and open the note before the portal; turn it in, accept the follow-up, kill Lorgus inside and return to Zoram'gar."),17),
        quest(6561,6561,{6561},"Жестокость Черных Глубин","Blackfathom Villainy",thaelridWhere,bashanaReturn,18,true),
        quest(6922,6922,{6922},"Барон Акванис","Baron Aquanis",aquanisStart,jeneuReturn,21,true),
        bfdLiveThaelrid,
    }}

Q.DungeonCatalog.lordaeron.instanceID=2999
-- Instance ID: author changelog, DungeonEncounter.db2 build 1.60.1.70009.
-- https://www.curseforge.com/wow/addons/atlaslootclassic-forever-era-fix/files/8975542
local uc=1458
local theodore=point(uc,46.6,72.0)
local morbin=point(uc,57.8,89.8)
local kristof=point(1420,65.2,60.2)
local tabitha=point(1421,44.5,43.0)
local faranell=point(uc,48.8,69.3)
local tabithaWhere=words("Табита (Tabitha Heartweaver): Серебряный бор, Гробница, кладбище рядом с распорядителем полётов. Метка — ориентир кладбища.",
    "Tabitha Heartweaver: Silverpine Forest, the Sepulcher graveyard near the flight master. The pin is a graveyard landmark.")
local theodoreWhere=words("Теодор (Theodore Griffs): Подгород, Аптекариум, около 46.6, 72.0.","Theodore Griffs: Undercity, Apothecarium, around 46.6, 72.0.")
local morbinWhere=words("Морбин (Morbin Lightbane): Подгород, Королевский квартал, 57.8, 89.8.","Morbin Lightbane: Undercity, Royal Quarter, 57.8, 89.8.")
local kristofWhere=words("Кристоф (Deathguard Kristof): Тирисфальские леса, 65.2, 60.2, снаружи восточнее Подгорода.","Deathguard Kristof: Tirisfal Glades, 65.2, 60.2, outside and east of Undercity.")
local faranellWhere=words("Мастер аптекарь Фаранелл: лаборатория Аптекариума в Подгороде, около 49, 69.","Master Apothecary Faranell: Apothecarium laboratory in Undercity, around 49, 69.")
local othmarWhere=words("Отмар (Othmar): подвешенное тело в соседней комнате Аптекариума, на том же уровне, что Фаранелл.","Othmar: the hanging body in the next Apothecarium room, on Faranell's level.")
-- Live launch prerequisites, reported 2026-11-06. The 1.0.11 provider still
-- lacks the links to the two dungeon quests. Keep live journal acceptance
-- authoritative, and do not mutate the provider database.
local launchSource="https://www.wowhead.com/forever/news/new-prerequisites-required-for-ruins-of-lordaeron-dungeon-quests-in-wow-forever-383769"
local renferrel=point(1421,42.8,40.8)
local linnea=point(1420,65.4,60.2)
local renferrelWhere=words("Аптекарь Ренферрел: Гробница, Серебряный бор, 42.8, 40.8.","Apothecary Renferrel: the Sepulcher, Silverpine Forest, 42.8, 40.8.")
local linneaWhere=words("Страж смерти Линнея: лагерь восточнее Подгорода, Тирисфальские леса, 65.4, 60.2.","Deathguard Linnea: the camp east of Undercity, Tirisfal Glades, 65.4, 60.2.")
step(447,"Рецептура смерти: кровь и сердца","A Recipe For Death: blood and hearts",9,renferrelWhere,
    words("Собери сердца медведей и кровь пауков в Серебряном бору. Оставшееся количество смотри в журнале; сдача у Фаранелла в Подгороде.",
        "Gather bear hearts and spider blood in Silverpine. Check remaining amounts in your journal; turn in to Faranell in Undercity."),
    faranellWhere,renferrel,nil,faranell,nil,nil,{source=launchSource})
step(450,"Рецептура смерти: записи Берарда","A Recipe For Death: Berard's journal",9,faranellWhere,
    words("Забери записи Берарда в трактире деревни Погребальных Костров на юге Серебряного бора. Внутри элитные противники; затем вернись к Ренферрелу в Гробницу.",
        "Retrieve Berard's journal from the Pyrewood Village inn in southern Silverpine. Elite enemies guard the area; return to Renferrel at the Sepulcher."),
    renferrelWhere,faranell,nil,renferrel,447,nil,{source=launchSource})
step(451,"Рецептура смерти: мох и опухоль","A Recipe For Death: moss and tumor",9,renferrelWhere,
    words("Продолжай сбор на островах озера Лордамер восточнее Фенриса: мох с озёрных ползунов и тихоходов, опухоль с мурлоков. Проверяй оставшиеся цели в журнале. Когда всё собрано, сдай Фаранеллу в Подгороде; затем станет доступна «Новая чума» у Теодора.",
        "Continue gathering on the Lake Lordamere islands east of Fenris: moss from Lake Creepers and Skulkers, tumor from murlocs. Follow remaining journal objectives. Once complete, turn in to Faranell in Undercity; Theodore's The New Plague then unlocks."),
    faranellWhere,renferrel,nil,faranell,450,nil,{source=launchSource})
step(356,"Патруль в арьергарде: нежить","Rear Guard Patrol: undead",6,linneaWhere,
    words("Уничтожь кровоточащих ужасов и странствующих духов у усадьбы Бальнира. Сверяй количество с журналом и вернись к Линнее.",
        "Defeat Bleeding Horrors and Wandering Spirits at Balnir Farmstead. Follow journal counts and return to Linnea."),
    linneaWhere,linnea,nil,linnea,nil,nil,{source=launchSource})
step(99156,"Патруль в арьергарде: Рвирез","Rear Guard Patrol: Riptear",6,linneaWhere,
    words("Найди элитного Рвиреза в восточной части Тирисфаля, у Долины ядовитых пауков. Добудь его сердце и сдай Линнее. После этого бери «Гнев Рат'маэля» у Кристофа.",
        "Find the elite Riptear in eastern Tirisfal near Venomweb Vale. Bring its heart to Linnea, then accept The Wrath of Rath'mael from Kristof."),
    linneaWhere,linnea,nil,linnea,356,nil,{source=launchSource})
local baronStart=words("В Руинах Лордерона убейте The Baron. Забери Abominable Head и нажми предмет в сумке, чтобы начать цепочку.",
    "Defeat The Baron in Ruins of Lordaeron. Loot the Abominable Head and right-click it in your bags to start the chain.")
local crestStart=words("В Руинах осматривай стены башен и склепы: герб появляется в разных местах. Подбери Crest of Lordaeron и нажми его в сумке.",
    "Check tower walls and crypts in the Ruins: the crest has several spawn locations. Loot the Crest of Lordaeron and right-click it in your bags.")
local crestFinish=words("Отнеси герб Оран Змеиные Кольца (Oran Snakewrithe) в Квартал Магов Подгорода, у внутреннего круга, около 73, 33.",
    "Take the crest to Oran Snakewrithe in Undercity's Magic Quarter, by the inner ring, around 73, 33.")
step(92401,"Просьба Табиты — A Frightened Request","A Frightened Request",15,tabithaWhere,
    words("Найди тело мужа Табиты на кладбище Руин, рядом с местом боя с Rath'mael. Осмотри тело.","Inspect Tabitha's husband's body in the Ruins graveyard near Rath'mael."),
    tabithaWhere,tabitha,nil,tabitha,nil,{objective=true},{dungeon="lordaeron",source=ruins})
step(95216,"Новая чума — The New Plague","The New Plague",16,theodoreWhere,
    words("С первого босса Witherfang забери Highly Toxic Strain для Теодора.","Loot the Highly Toxic Strain from the first boss, Witherfang, for Theodore."),
    theodoreWhere,theodore,nil,theodore,451,{objective=true},{dungeon="lordaeron",source=launchSource})
step(92421,"Задание Морбина — Light's Justice","Light's Justice",15,morbinWhere,
    words("Собирай Intact Limbs со скелетов и зомби в Руинах. Проверяй оставшееся количество по журналу.","Loot Intact Limbs from skeletons and zombies in the Ruins. Follow your journal's remaining count."),
    morbinWhere,morbin,nil,morbin,nil,{objective=true},{dungeon="lordaeron",source=ruins})
step(92422,"Гнев Рат'маэля — The Wrath of Rath'mael","The Wrath of Rath'mael",15,kristofWhere,
    words("Победите Rath'mael на кладбище Руин, затем отчитайся Кристофу снаружи Подгорода.","Defeat Rath'mael in the Ruins graveyard, then report to Kristof outside Undercity."),
    kristofWhere,kristof,nil,kristof,99156,{objective=true},{dungeon="lordaeron",source=launchSource})
step(95204,"Герб Лордерона — Crest of Lordaeron","Crest of Lordaeron",16,crestStart,crestFinish,crestFinish,
    nil,point(uc,73,33),point(uc,73,33),nil,{accept=true},{dungeon="lordaeron",startItem=275521})
step(97288,"Unending Torment: голова Барона","Unending Torment: the Baron's head",16,baronStart,faranellWhere,faranellWhere,
    nil,faranell,faranell,nil,{accept=true},{dungeon="lordaeron",startItem=280438})
step(97289,"Unending Torment: тело Отмара","Unending Torment: Othmar's body",16,faranellWhere,othmarWhere,othmarWhere,
    faranell,nil,nil,97288)
step(97290,"Unending Torment: отчёт Фаранеллу","Unending Torment: report to Faranell",16,othmarWhere,faranellWhere,faranellWhere,
    nil,faranell,faranell,97289)
step(97291,"Unending Torment: три реагента","Unending Torment: three reagents",16,faranellWhere,
    words("В Подгороде: Toxic Skullcap у Tawny Grisette на верхнем круге Торгового квартала; Blisterweed в бочке за учителем травничества (54.6, 49.6); Essence of Agony у продавца ядов Ezekiel Graves (75.6, 51.4). Вернись к Фаранеллу.",
        "In Undercity: Toxic Skullcap from Tawny Grisette on the upper Trade Quarter ring; Blisterweed in the barrel behind the herbalism trainer (54.6, 49.6); Essence of Agony from poison vendor Ezekiel Graves (75.6, 51.4). Return to Faranell."),
    faranellWhere,faranell,nil,faranell,97290)
-- Reviewed vendor relationship; this is a patrol landmark, not a live NPC position.
local skullcapVendor=point(uc,65.2,49.8)
skullcapVendor.entity="Npc";skullcapVendor.entityID=4554
skullcapVendor.npcNames={ruRU="Шатенн Гризетт",enUS="Tawny Grisette",enGB="Tawny Grisette"}
skullcapVendor.source="https://www.wowhead.com/forever/item=281246/toxic-skullcap"
Q.DungeonSteps[97291].objectiveVendor={itemID=281246,aliases={"Ядовитая черепоганка","Toxic Skullcap"},
    location=skullcapVendor,
    instruction=words("Купи 1 ядовитую черепоганку у Шатенн Гризетт (Tawny Grisette), продавщицы грибов. Подгород, ВЕРХНЕЕ кольцо Торгового квартала, рядом с распорядителем полётов. Метка 65.2, 49.8 — ориентир её маршрута: продавщица ходит по кольцу. Если её не видно, нажми «Выбрать цель» ниже. После покупки сверяй оставшиеся реагенты с журналом.",
        "Buy 1 Toxic Skullcap from Tawny Grisette, the mushroom vendor. Undercity, UPPER Trade Quarter ring near the flight master. The 65.2, 49.8 pin is a patrol landmark: she walks around the ring. If you cannot see her, click Target NPC below. After buying it, check your remaining reagents in the quest log.")}
Q.DungeonSteps[97291].coordinatePoints={skullcapVendor,point(uc,54.6,49.6),point(uc,75.6,51.4)}
step(97292,"Unending Torment: сыворотка","Unending Torment: the serum",16,faranellWhere,
    words("Выйди из лаборатории и поднимись к большому розовому червю над Отмаром, около 47, 60. Примени Hissing Serum из сумки или журнала. Нажать только на тело недостаточно. Вернись к Фаранеллу.",
        "Leave the lab and go up to the large pink worm above Othmar, around 47, 60. Use Hissing Serum from your bags or tracker, then return to Faranell."),
    faranellWhere,faranell,point(uc,47,60),faranell,97291)
Q.DungeonGuides.lordaeron={faction="Horde",reviewed="2026-09-28",source=ruins,
    intro=words("Для группы примерно 17–20 уровня. Четыре задания бери до входа; две цепочки начинаются с предметов внутри.","Suggested group level 17–20. Collect four quests before entering; two chains start from items inside."),
    preparation=words("Для Теодора сначала заверши три этапа «Рецептуры смерти» от Ренферрела. Для Кристофа нужны оба этапа «Патруля в арьергарде» у Линнеи. Уже взятые квесты данжа повторного прохождения предквестов не требуют. Морбин находится в Подгороде, Табита — в Гробнице Серебряного бора.",
        "Before Theodore, finish Renferrel's three A Recipe For Death stages. Before Kristof, finish both Rear Guard Patrol stages from Linnea. Already accepted dungeon quests do not require repeating prerequisites. Morbin is in Undercity; Tabitha is at the Sepulcher in Silverpine."),
    entry=words("Наземные руины Подгорода: вход в подземелье слева у входа в руины. Искать наверху, до спуска на городских лифтах.",
        "The surface ruins above Undercity: the dungeon entrance is on the left near the entrance to the ruins, before taking the city elevators."),
    quests={
        quest(95216,95216,{447,450,451,95216},"Новая чума — The New Plague","The New Plague",theodoreWhere,words("Сначала заверши «Рецептуру смерти» (три этапа). Затем возьми квест у Теодора до входа, добудь образец с Witherfang и вернись к Теодору.","Finish all three A Recipe For Death stages, then accept Theodore's quest before entry, loot Witherfang's sample and return to Theodore."),16),
        quest(92421,92421,{92421},"Задание Морбина — Light's Justice","Light's Justice",morbinWhere,words("Возьми до входа → собери конечности по ходу зачистки → сдай Морбину.","Accept before entering → collect limbs during the run → return to Morbin."),15),
        quest(92422,92422,{356,99156,92422},"Гнев Рат'маэля — The Wrath of Rath'mael","The Wrath of Rath'mael",kristofWhere,words("Сначала оба этапа «Патруля в арьергарде» у Линнеи. Затем возьми квест у Кристофа, победите Rath'mael в Руинах и вернись к Кристофу.","Finish both Rear Guard Patrol stages from Linnea, accept Kristof's quest, defeat Rath'mael in the Ruins and return to Kristof."),15),
        quest(92401,92401,{92401},"Просьба Табиты — A Frightened Request","A Frightened Request",tabithaWhere,words("Возьми до входа → осмотри тело мужа на кладбище Руин → вернись в Гробницу.","Accept before entering → inspect her husband's body in the Ruins graveyard → return to the Sepulcher."),15),
        quest(97288,97292,{97288,97289,97290,97291,97292},"Unending Torment — полная цепочка","Unending Torment — full chain",baronStart,
            words("После данжа продолжи в Подгороде: Фаранелл → тело Отмара → отчёт → три реагента → сыворотка. Награда за отчёт не означает конец всей цепочки.","After the run: Faranell → Othmar's body → report → three reagents → serum. The reward for reporting is not the end of the chain."),16,true),
        quest(95204,95204,{95204},"Герб Лордерона — Crest of Lordaeron","Crest of Lordaeron",crestStart,crestFinish,16,true),
    }}

local barrens,tb=1413,1456
local tonga=point(barrens,52.3,31.9)
local hamuul=point(tb,78.6,28.6)
local nara=point(tb,75.7,31.6)
local zamah=point(tb,22.8,20.9)
local mebok=point(barrens,62.4,37.6)
local biggle=point(barrens,63.1,37.6)
local nalpak=point(barrens,46.0,35.7)
local falla=point(barrens,48.2,32.8)
local tongaWhere=words("Тонга Рунический Тотем: Перекрёсток в Степях, 52.3, 31.9.","Tonga Runetotem: the Crossroads in the Barrens, 52.3, 31.9.")
local hamuulWhere=words("Хамуул Рунический Тотем: Громовой Утёс, большой шатёр на Возвышенности Старейшин, 78.6, 28.6.","Hamuul Runetotem: the large tent on Elder Rise, Thunder Bluff, 78.6, 28.6.")
local naraWhere=words("Нара Буйногривая: Громовой Утёс, Возвышенность Старейшин, 75.7, 31.6. Сначала закончи цепочку Тонги.","Nara Wildmane: Elder Rise, Thunder Bluff, 75.7, 31.6. Finish Tonga's chain first.")
local mebokWhere=words("Мебок Миззрикс: Кабестан в Степях, 62.4, 37.6.","Mebok Mizzyrix: Ratchet in the Barrens, 62.4, 37.6.")
local zamahWhere=words("Аптекарь Зама: Громовой Утёс, пещера под Возвышенностью Духов, 22.8, 20.9. Ищи вход в пещеру, а не NPC на верхней площадке.","Apothecary Zamah: the cave beneath Spirit Rise, Thunder Bluff, 22.8, 20.9. Enter the cave below the rise.")
local biggleWhere=words("Крановщик Биггльфузз: Кабестан, 63.1, 37.6.","Crane Operator Bigglefuzz: Ratchet, 63.1, 37.6.")
local nalpakWhere=words("Налпак: маленькая пещера НАД входом в Пещеры Стенаний, 46.0, 35.7. Поднимись на скалу снаружи; это не портал данжа.","Nalpak: the small cave ABOVE Wailing Caverns' entrance, 46.0, 35.7. Climb the rock outside; this is not the instance portal.")
local ebruWhere=words("Эбру: та же маленькая пещера НАД входом, рядом с Налпаком, 46.0, 35.7.","Ebru: the same small cave ABOVE the entrance, next to Nalpak, 46.0, 35.7.")
local fallaWhere=words("Фалла Мудрая: шатёр на вершине горы над Пещерами Стенаний, 48.2, 32.8. Это выше пещерки Налпака и Эбру; подъём со стороны Перекрёстка.","Falla Sagewind: the tent on top of the mountain above Wailing Caverns, 48.2, 32.8, higher than Nalpak and Ebru's cave; approach from the Crossroads side.")
local shardStart=words("После четырёх Повелителей Змей вернитесь к ученику Наралекса у начала данжа, проведите его и закончите событие. С Мутануса забери светящийся осколок и нажми его в сумке.",
    "After the four Fang leaders, return to the Disciple of Naralex near the start, escort him and finish the event. Loot Mutanus's Glowing Shard and right-click it in your bags.")
step(870,"Забытые пруды","The Forgotten Pools",10,tongaWhere,
    words("Иди к пруду северо-западнее Перекрёстка, около 45.1, 22.5. Нырни к пузырящейся трещине на дне до зачёта исследования; вернись к Тонге.","Go to the pool northwest of the Crossroads, around 45.1, 22.5. Dive to the bubbling fissure until exploration is credited, then return to Tonga."),
    tongaWhere,tonga,point(barrens,45.1,22.5),tonga)
step(877,"Застывший оазис","The Stagnant Oasis",10,tongaWhere,
    words("У оазиса юго-восточнее Перекрёстка, 55.6, 42.8, нырни к трещине и посади выданные семена. Вернись к Тонге.","At the oasis southeast of the Crossroads, 55.6, 42.8, dive to the fissure and plant the supplied seeds. Return to Tonga."),
    tongaWhere,tonga,point(barrens,55.6,42.8),tonga,870)
step(880,"Изменённые существа","Altered Beings",10,tongaWhere,
    words("Убивай оазисных хрустогрызов у оазисов Степей и собери изменённые панцири по журналу. Сдай Тонге в Перекрёстке.","Kill Oasis Snapjaws around the Barrens oases for the altered shells in your journal. Return to Tonga at the Crossroads."),
    tongaWhere,tonga,point(barrens,55.6,42.8),tonga,877)
step(1489,"Хамуул Рунический Тотем","Hamuul Runetotem",12,tongaWhere,hamuulWhere,hamuulWhere,tonga,hamuul,hamuul,880)
step(1490,"Нара Буйногривая","Nara Wildmane",12,hamuulWhere,naraWhere,naraWhere,hamuul,nara,nara,1489)
step(914,"Повелители Змей","Leaders of the Fang",10,naraWhere,
    words("Забери самоцветы с Кобрана, Анакондры, Питонаса и Серпентиса. После всех четырёх можно начать сопровождение ученика Наралекса. Самоцветы отнеси Наре.","Loot the gems from Cobrahn, Anacondra, Pythas and Serpentis. After all four, you can start the Disciple of Naralex escort. Return the gems to Nara."),
    naraWhere,nara,nil,nara,1490,{objective=true},{dungeon="wc"})
step(865,"Рога ящера","Raptor Horns",13,mebokWhere,
    words("Добудь рога с ящеров-крикунов в Степях, южнее Кабестана. Сдай Мебоку и возьми «Умный напиток» до похода в данж.","Loot horns from Sunscale Scytheclaws in the Barrens south of Ratchet. Return to Mebok and accept Smart Drinks before entering the dungeon."),
    mebokWhere,mebok,point(barrens,57.0,53.0),mebok,nil,nil,{neutral=true})
step(1491,"Умный напиток","Smart Drinks",13,mebokWhere,
    words("В Пещерах собери портвейн и эссенцию с противников по журналу; затем вернись к Мебоку в Кабестан.","Collect the port and essence from enemies in the Caverns as listed in your journal, then return to Mebok in Ratchet."),
    mebokWhere,mebok,nil,mebok,865,{objective=true},{dungeon="wc",neutral=true})
step(962,"Змеецвет","Serpentbloom",14,zamahWhere,
    words("Собирай змеецвет с земли в пещерах и внутри данжа; травничество не требуется. Затем вернись к Заме.","Gather Serpentbloom from the ground in the caves and instance; Herbalism is not required. Return to Zamah."),
    zamahWhere,zamah,nil,zamah,nil,{objective=true},{dungeon="wc"})
step(959,"Неприятности в порту","Trouble at the Docks",14,biggleWhere,
    words("В пещере ДО портала найди Безумного Магглиша, забери старый портвейн и отнеси Биггльфуззу. Не пропусти его при призыве прямо внутрь данжа.","Find Mad Magglish in the cave BEFORE the instance portal. Loot the old port and return it to Bigglefuzz; don't miss him if summoned straight inside."),
    biggleWhere,biggle,point(barrens,46.5,35.5),biggle,nil,nil,{dungeon="wc",neutral=true})
step(1486,"Шкуры загадочных существ","Deviate Hides",13,nalpakWhere,
    words("Собирай шкуры с загадочных существ в пещерах, затем поднимись обратно к Налпаку над входом.","Collect hides from deviate creatures in the caves, then climb back to Nalpak above the entrance."),
    nalpakWhere,nalpak,nil,nalpak,nil,{objective=true},{dungeon="wc",neutral=true})
step(1487,"Искоренение Скверны","Deviate Eradication",15,ebruWhere,
    words("Зачисти нужные виды загадочных существ по счётчикам журнала. После данжа вернись к Эбру в пещерку над входом.","Defeat the required deviate creatures using your journal counters, then return to Ebru in the small cave above the entrance."),
    ebruWhere,nalpak,nil,nalpak,nil,{objective=true},{dungeon="wc",neutral=true})
step(6981,"Светящийся осколок","The Glowing Shard",15,shardStart,
    words("Поговори о найденном осколке с Шпиндельгастом (Sputtervalve) в Кабестане, 63.0, 37.2. У него может не быть знака вопроса. Затем отнеси осколок Фалле на вершине горы.","Ask Sputtervalve in Ratchet, 63.0, 37.2, about the shard; he may have no question mark. Then take it to Falla on the mountaintop."),
    fallaWhere,nil,point(barrens,63,37.2),falla,nil,{accept=true},{dungeon="wc",neutral=true,startItem=10441})
step(3369,"Кошмары","In Nightmares",15,fallaWhere,hamuulWhere,hamuulWhere,falla,hamuul,hamuul,6981)
-- These flags describe an exploration trigger and a conversation objective,
-- respectively, not undocumented prerequisites. Keep the exception ID-scoped.
Q.DungeonFactNotes[870].otherRequirements=false
Q.DungeonFactNotes[6981].otherRequirements=false
Q.DungeonGuides.wc={faction="Horde",reviewed="2026-09-28",source=source,
    intro=words("На 17-м можно идти с группой; 18–20 удобнее. Шесть заданий собираются до похода, цепочка осколка начинается после Мутануса.","Possible with a group at 17; 18–20 is more comfortable. Collect six quests before the run; the shard chain starts after Mutanus."),
    preparation=words("Перекрёсток: цепочка Тонги → Громовой Утёс: Хамуул, Нара и Зама → Кабестан: Мебок и Биггльфузз → пещерка над входом: Налпак и Эбру. До портала разберись с Магглишем.","Crossroads: Tonga's chain → Thunder Bluff: Hamuul, Nara and Zamah → Ratchet: Mebok and Bigglefuzz → cave above the entrance: Nalpak and Ebru. Deal with Magglish before the portal."),
    entry={ru="Степи, оазис юго-западнее Перекрёстка. Пройди внешнюю пещеру до портала; квестодатели находятся выше входа.",en="Barrens, the oasis southwest of the Crossroads. Follow the outer cave to the portal; the quest givers are above the entrance.",location=point(barrens,46,36)},
    quests={
        quest(914,914,{870,877,880,1489,1490,914},"Повелители Змей","Leaders of the Fang",tongaWhere,words("Пройди оазисы до поездки в Громовой Утёс. Нара выдаёт задание на четырёх боссов после направлений Тонги и Хамуула.","Finish the oasis quests before traveling to Thunder Bluff. Nara gives the four-boss quest after Tonga's and Hamuul's referrals."),10),
        quest(962,962,{962},"Змеецвет","Serpentbloom",zamahWhere,words("Без предквестов: взять → собрать растения → сдать Заме.","No prerequisites: accept → gather plants → return to Zamah."),14),
        quest(1491,1491,{865,1491},"Умный напиток","Smart Drinks",mebokWhere,words("Сначала выполни «Рога ящера». Затем возьми «Умный напиток» и собери оба вида реагентов в пещерах.","Complete Raptor Horns first. Then accept Smart Drinks and collect both reagents in the caves."),13),
        quest(959,959,{959},"Неприятности в порту","Trouble at the Docks",biggleWhere,words("Магглиш находится во внешней пещере до портала. Забери у него портвейн для Биггльфузза.","Magglish is in the outer cave before the portal. Loot his port for Bigglefuzz."),14),
        quest(1486,1486,{1486},"Шкуры загадочных существ","Deviate Hides",nalpakWhere,words("Возьми над входом → собери шкуры → вернись к Налпаку.","Accept above the entrance → collect hides → return to Nalpak."),13),
        quest(1487,1487,{1487},"Искоренение Скверны","Deviate Eradication",ebruWhere,words("Возьми у Эбру → зачисти нужных существ → вернись к Эбру.","Accept from Ebru → defeat the required creatures → return to Ebru."),15),
        quest(6981,3369,{6981,3369},"Светящийся осколок → Кошмары","The Glowing Shard → In Nightmares",shardStart,
            words("Мутанус → предмет в сумке → разговор с Шпиндельгастом в Кабестане → Фалла на горе → Хамуул в Громовом Утёсе.","Mutanus → item in bags → ask Sputtervalve in Ratchet → Falla on the mountain → Hamuul in Thunder Bluff."),15,true),
    }}

local beldugur=point(uc,53.7,54.5)
local hadrec=point(1421,43.4,40.9)
local dalar=point(1421,44.2,39.8)
local belWhere=words("Хранитель Бел'дугур: Подгород, у моста в Аптекариуме, 53.7, 54.5. Задание доступно с 16-го уровня.","Keeper Bel'dugur: Undercity, at an Apothecarium bridge, 53.7, 54.5. Available from level 16.")
local hadWhere=words("Верховный палач Хадрек: Гробница, Серебряный бор, 43.4, 40.9. Брать с 18-го уровня.","High Executor Hadrec: the Sepulcher, Silverpine Forest, 43.4, 40.9. Available from level 18.")
local dalWhere=words("Далар Ткач Рассвета: Гробница, Серебряный бор, 44.2, 39.8. Брать с 18-го уровня.","Dalar Dawnweaver: the Sepulcher, Silverpine Forest, 44.2, 39.8. Available from level 18.")
local vincent=words("В начале крепости найди тело стража смерти Винсента и взаимодействуй с ним. Это сдача внутри, к Хадреку возвращаться не нужно.","Find Deathstalker Vincent's body near the start of the keep and interact with it. Turn in inside; no return to Hadrec is needed.")
step(1013,"Книга Ура","The Book of Ur",16,belWhere,
    words("В комнате Фенруса осмотри книжные полки и подбери книгу Ура. Если товарищ уже взял её, подожди повторного появления. Сдай Бел'дугуру.","Check the bookshelves in Fenrus's room for the Book of Ur. If a party member just looted it, wait for it to reappear. Return to Bel'dugur."),
    belWhere,beldugur,nil,beldugur,nil,{objective=true},{dungeon="sfk"})
step(1098,"Пропавшие стражи смерти","Deathstalkers in Shadowfang",18,hadWhere,vincent,vincent,hadrec,nil,nil,nil,{objective=true,turnin=true},{dungeon="sfk"})
step(1014,"Смерть Аругалу!","Arugal Must Die",18,dalWhere,
    words("Победите Аругала в конце крепости и забери его голову. Вернись к Далару в Гробницу.","Defeat Arugal at the end of the keep and loot his head. Return to Dalar at the Sepulcher."),
    dalWhere,dalar,nil,dalar,nil,{objective=true},{dungeon="sfk"})
Q.DungeonGuides.sfk={faction="Horde",reviewed="2026-09-28",source=source,
    intro=words("На 17-м готовь задания. «Книга Ура» с 16-го, ещё два задания с 18-го. Сам поход лучше планировать ближе к 20-му с подготовленной группой.","Prepare at 17. The Book of Ur starts at 16, the other two quests at 18. Plan the run near level 20 with a prepared group."),
    preparation=words("Подгород: Бел'дугур → на 18-м Гробница: Хадрек и Далар → крепость на юге Серебряного бора. У всех трёх основных заданий нет предквестов.","Undercity: Bel'dugur → at 18, the Sepulcher: Hadrec and Dalar → the keep in southern Silverpine. The three main quests have no prerequisites."),
    entry={ru="Юг Серебряного бора, крепость над деревней Погребальных Костров: поднимись по дороге к мосту и порталу.",en="Southern Silverpine, the keep above Pyrewood Village: follow the uphill road to the bridge and portal.",location=point(1421,45,68.8)},
    quests={
        quest(1013,1013,{1013},"Книга Ура","The Book of Ur",belWhere,words("Возьми в Подгороде → книга на полках комнаты Фенруса → сдай в Подгороде.","Accept in Undercity → book on the shelves in Fenrus's room → return to Undercity."),16),
        quest(1098,1098,{1098},"Пропавшие стражи смерти","Deathstalkers in Shadowfang",hadWhere,vincent,18),
        quest(1014,1014,{1014},"Смерть Аругалу!","Arugal Must Die",dalWhere,words("Возьми в Гробнице → голова Аругала → сдай Далару в Гробнице.","Accept at the Sepulcher → loot Arugal's head → return to Dalar at the Sepulcher."),18),
    },
    classNotes={
        [9]=words("Чернокнижнику с 20-го: «Шар Соран'рука» у Доана Кархана, Степи, 49.3, 57.2. Большой фрагмент — с воргенов в Тёмном Клыке; остальные фрагменты требуют Непроглядной Пучины. Одного этого похода недостаточно.","Warlock at 20: The Orb of Soran'ruk from Doan Karhan, Barrens 49.3, 57.2. The large fragment comes from Shadowfang worgen; the other fragments require Blackfathom Deeps. This run alone is not sufficient."),
    }}

Q.DungeonGuides.rfc.intro=words("Пять основных заданий. Начать подготовку можно с 9-го; на 17-м это уже доступный поход с группой.","Five main quests. Preparation starts at 9; at 17 this is an accessible group run.")
Q.DungeonGuides.rfc.preparation=words("Подгород: Вариматрас → Громовой Утёс: Рахауро → Оргриммар: Тралл и Нииру. До входа закончи первые два этапа «Тайных врагов». Начало задания с ранцем проверь у Рахауро: сведения о бете расходятся.",
    "Undercity: Varimathras → Thunder Bluff: Rahauro → Orgrimmar: Thrall and Neeru. Complete the first two Hidden Enemies stages before entering. Check the satchel quest with Rahauro; beta sources disagree about its start.")
Q.DungeonGuides.rfc.entry={ru="Оргриммар, Огненная пропасть в Расселине Теней: портал внизу, рядом с Нииру.",en="Orgrimmar, the Cleft of Shadow: the portal below, near Neeru.",location=point(1454,52.8,49)}
for _,d in ipairs(Q.DungeonGuides.rfc.quests) do d.minLevel=9 end

-- Complete the existing RFC walkthrough without resolving the disputed satchel
-- pickup in favor of either source. No provider cache or completion is changed.
local thrall=point(1454,31,37)
local neeru=point(1454,49,50)
local rahauro=point(1456,70,30)
local function extend(id,pickup,work,finish,instructions)
    local s=Q.DungeonSteps[id] or {}; Q.DungeonSteps[id]=s
    s.points={accept=pickup and {pickup},objective=work and {work},turnin=finish and {finish}}
    s.instructions=instructions
end
local thrallText=words("Поговори с Траллом в Долине Мудрости Оргриммара, 31, 37.","Speak to Thrall in Orgrimmar's Valley of Wisdom, 31, 37.")
local neeruText=words("Поговори с Нииру Огненным Клинком у входа в Огненную Пропасть, Оргриммар, 49, 50.","Speak to Neeru Fireblade near Ragefire Chasm, Orgrimmar, 49, 50.")
extend(5726,thrall,point(1411,54.9,10.1),thrall,{accept=thrallText,turnin=thrallText,
    objective=words("В Пещере Черепа на севере Дуротара добудь знак отличия Пылающего Клинка с культистов. Отнеси его Траллу.","Loot a Burning Blade insignia from cultists in Skull Rock, northern Durotar, then return to Thrall.")})
extend(5727,thrall,neeru,thrall,{accept=thrallText,turnin=thrallText,
    objective=words("Выбери у Нииру реплики о Пылающем Клинке, затем отчитайся Траллу. После сдачи возьми задание на двух боссов.","Choose Neeru's Burning Blade dialogue, then report to Thrall and accept the two-boss quest.")})
extend(5728,thrall,nil,thrall,{accept=thrallText,turnin=thrallText,
    objective=words("В Огненной Пропасти победите Баззалана и Жергоша. Вернись к Траллу и продолжи разговорную часть цепочки.","Defeat Bazzalan and Jergosh in Ragefire Chasm, then return to Thrall and continue the dialogue chain.")})
extend(5729,thrall,neeru,neeru,{accept=thrallText,objective=neeruText,turnin=neeruText})
extend(5730,neeru,thrall,thrall,{accept=neeruText,objective=thrallText,turnin=thrallText})
extend(5724,nil,rahauro,rahauro,{accept=words("Возьми продолжение с ранцем у тела Маура внутри Огненной Пропасти.","Accept the satchel follow-up from Maur's body inside Ragefire Chasm."),
    objective=words("Отнеси ранец Рахауро на Возвышенность Старейшин в Громовом Утёсе, 70, 30.","Take the satchel to Rahauro on Elder Rise in Thunder Bluff, 70, 30."),
    turnin=words("Сдай ранец Рахауро на Возвышенности Старейшин, 70, 30.","Return the satchel to Rahauro on Elder Rise, 70, 30.")})

-- RFK, Horde + shared quests. Reviewed 2026-11-10 against Forever records
-- and QuestieDB 1.0.13. Indoor landmarks deliberately have no invented pins.
local rfkSource="https://www.icy-veins.com/wow-forever/razorfen-kraul-quests\nhttps://www.wowhead.com/forever/item=5880\nhttps://www.wowhead.com/forever/item=6684\nhttps://www.wowhead.com/forever/item=5897"
local function rfkPoint(map,x,y,npc)
    local p=point(map,x,y); p.entity="Npc"; p.entityID=npc
    p.confidence="transferred"; p.source="https://www.wowhead.com/forever/npc="..npc; return p
end
local mebok=rfkPoint(1413,62.37,37.62,3446)
local auld=rfkPoint(1456,35.97,59.92,4451)
local faranell=rfkPoint(1458,48.82,69.28,2055)
local varimathras=rfkPoint(1458,56.25,92.20,2425)
local mebokWhere=words("Мебок Миззрикс, Кабестан, Степи 62.4, 37.6. После принятия возьми рядом ящик, палочку и справочник; прочитай справочник правой кнопкой.",
    "Mebok Mizzyrix, Ratchet, Barrens 62.4, 37.6. After accepting, collect the nearby crate, stick and manual; right-click the manual to read it.")
local tubers=words("ВНУТРИ RFK найди участок корней у мостов из колючих лоз перед пещерой летучих мышей. Очистите площадку. ПКМ по ящику выпускает шмыгуноса; выбери его и используй палочку. Подожди, затем подбери появившийся корень вручную. Повторяй до 6/6. Ящик имеет 5 зарядов и перезарядку 30 секунд: для каждого корня новый зверёк не нужен. Если пишет, что рядом нет корней, смени место; у наружного портала копать нельзя. Сохрани все три инструмента для сдачи.",
    "INSIDE RFK find a tuber patch by the thorn bridges before the bat cave. Clear the area. Right-click the crate to release a gopher, target it and use the stick. Wait, then loot the uncovered tuber yourself. Repeat to 6/6. The crate has 5 charges and a 30-second cooldown; reuse a living gopher. If no nearby tubers are detected, reposition; the exterior portal is not a digging spot. Keep all three tools for turn-in.")
local tuberReturn=words("Верни 6 корней и инструменты Мебоку в Кабестан, 62.4, 37.6. Корни не падают с обычных мобов: их выкапывает шмыгунос.",
    "Bring 6 tubers and the tools back to Mebok in Ratchet 62.4, 37.6. Ordinary enemies do not drop the tubers; the gopher uncovers them.")
step(1221,"Корни Синелиста","Blueleaf Tubers",20,mebokWhere,tubers,tuberReturn,mebok,nil,mebok,nil,{objective=true},{dungeon="rfk",neutral=true})
Q.DungeonSteps[1221].preparationItems={
    {id=5880,ru="Ящик с отверстиями (ящик с дырками)",en="Crate With Holes"},
    {id=6684,ru="Палочка-погонялочка для шмыгуносов",en="Snufflenose Command Stick"},
    {id=5897,ru="Справочник владельца Шмыгуноса",en="Snufflenose Owner's Manual"},
}
Q.DungeonSteps[1221].preparationLocation=mebok
Q.DungeonSteps[1221].returnItems={5876,5880,5897,6684}
Q.DungeonSteps[1221].useItems={dungeon="rfk",
    {id=5880,ru="1. Выпустить шмыгуноса",en="1. Release a gopher"},
    {id=6684,ru="2. Направить шмыгуноса",en="2. Direct the gopher"},
}
Q.DungeonSteps[1221].briefObjective=words("Участки корней — у мостов из лоз перед пещерой мышей.\n1. Очистите место и нажми «Выпустить шмыгуноса».\n2. Выдели СВОЕГО шмыгуноса и нажми «Направить».\n3. Подбери выкопанный корень вручную. Повторяй до 6/6. Пока зверёк жив, новый вызов не нужен.",
    "Tuber patches are by the vine bridges before the bat cave.\n1. Clear the area and click Release a gopher.\n2. Target YOUR gopher and click Direct the gopher.\n3. Loot the uncovered tuber yourself. Repeat to 6/6. Reuse a living gopher.")
local auldWhere=words("Ольд Каменное Копье, Громовой Утёс 36.0, 59.9, палатка на нижнем ярусе возле подъёмника. Задание с 29-го уровня.",
    "Auld Stonespire, Thunder Bluff 36.0, 59.9, a tent on the lower rise near the lift. Requires level 29.")
local heart=words("Убейте финальную Чарлгу Остробок и лично забери её сердце. Перед спуском с площадки проверь добычу и счётчик задания. Сдай Ольду в Громовом Утёсе 36.0, 59.9.",
    "Defeat the final boss Charlga Razorflank and personally loot her heart. Check your loot and objective before leaving the platform. Return to Auld in Thunder Bluff 36.0, 59.9.")
step(1102,"Отмщение грядет!","A Vengeful Fate",29,auldWhere,heart,auldWhere,auld,nil,auld,nil,{objective=true},{dungeon="rfk"})
Q.DungeonSteps[1102].returnItems={5793}
Q.DungeonSteps[1102].briefObjective=words("Победите финальную Чарлгу Остробок. Обыщи её труп и забери сердце. Не спускайся с площадки, пока не проверишь свою добычу.",
    "Defeat the final boss Charlga Razorflank. Loot her heart yourself. Check your loot before leaving the platform.")
local faranellWhere=words("Мастер аптекарь Фаранелл, Подгород, Район Фармацевтов 48.8, 69.3. «Груды гуано» доступны с 30-го уровня.",
    "Master Apothecary Faranell, Undercity Apothecarium 48.8, 69.3. Going, Going, Guano! requires level 30.")
local guano=words("В пещере летучих мышей внутри RFK убивай Kraul Bat / Greater Kraul Bat и обыскивай трупы: нужна 1 кучка гуано. Это добыча с мышей, не предмет на полу. Верни Фаранеллу в Подгород. Его следующий квест «Сердца Доблести» относится к Монастырю Алого ордена, для RFK он не нужен.",
    "In RFK's bat cave, kill and loot Kraul Bats / Greater Kraul Bats for 1 Kraul Guano. It drops from bats, not from a ground object. Return to Faranell in Undercity. His follow-up Hearts of Zeal belongs to Scarlet Monastery, not this run.")
step(1109,"Груды гуано","Going, Going, Guano!",30,faranellWhere,guano,faranellWhere,faranell,nil,faranell,nil,{objective=true},{dungeon="rfk"})
Q.DungeonSteps[1109].returnItems={5801}
Q.DungeonSteps[1109].briefObjective=words("В пещере летучих мышей убивай мышей и обыскивай трупы. Нужна 1 кучка гуано; на полу её искать не нужно. После получения продолжай задания внутри RFK.",
    "Kill and loot bats in the bat cave for 1 Kraul Guano; it is not a ground object. Once collected, continue the remaining RFK tasks.")
local willixWhere=words("Внутри RFK: Вилликс в палатке в нижней части, под площадкой Чарлги. Сначала закончите боссов и сбор предметов, затем всей группой подойдите к нему. До входа брать этот квест не требуется.",
    "Inside RFK: Willix is in a tent below Charlga's platform. Finish bosses and item collection first, then gather the party beside him. This quest is not collected before entry.")
local escort=words("Убедитесь, что все желающие приняли сопровождение, прежде чем начинать. Держитесь возле Вилликса, защищайте его от атак и не убегайте вперёд. В конце дождитесь отметки выполнения и сразу сдайте ему квест ВНУТРИ, у портала. Не выходи наружу и не используй камень возвращения до получения награды.",
    "Make sure everyone who wants the escort has accepted before starting. Stay near Willix and protect him; do not run ahead. At the end wait for completion, then turn in to him INSIDE, by the portal. Do not leave or hearth before collecting the reward.")
step(1144,"Импортер Вилликс","Willix the Importer",23,willixWhere,escort,
    words("Поговори с Вилликсом у внутренней стороны портала и забери награду сейчас. Он не ждёт в Кабестане или снаружи данжа.",
        "Speak to Willix at the inside of the portal and claim your reward now. He is not waiting in Ratchet or outside the dungeon."),nil,nil,nil,nil,{accept=true,objective=true,turnin=true},{dungeon="rfk",neutral=true})
Q.DungeonFactNotes[1144].otherRequirements=false -- known escort trigger, not an unknown acceptance gate
Q.DungeonSteps[1144].previewNPCs={4508} -- Willix is the reviewed escort, not a kill target.
Q.DungeonSteps[1144].briefObjective=words("Держись рядом с Вилликсом и защищай его. У портала дождись завершения и сразу поговори с ним: забери награду ДО выхода наружу.",
    "Stay near Willix and protect him. At the portal wait for completion, then speak to him and claim the reward BEFORE going outside.")
local scrollWhere=words("С 28-го уровня: проверь добычу Чарлги на «Маленький свиток» (Small Scroll). ПКМ по свитку в сумке начинает «Нечестивый союз». До похода у NPC его брать не нужно.",
    "From level 28, check Charlga's loot for Small Scroll. Right-click it in your bags to start An Unholy Alliance. No NPC pickup before this run.")
local scrollReturn=words("Отнеси свиток Вариматрасу, Подгород, Королевский квартал 56.3, 92.2. Следующий одноимённый квест на посла Малкина связан с Курганами Иглошкурых (RFD), а не с этими Лабиринтами (RFK). Не путай свиток с шаманской Tattered Note.",
    "Take the scroll to Varimathras, Undercity Royal Quarter 56.3, 92.2. The follow-up with the same name concerns Ambassador Malcin and Razorfen Downs (RFD), not this RFK run. The scroll is different from the shaman's Tattered Note.")
step(6522,"Нечестивый союз — свиток","An Unholy Alliance — scroll",28,scrollWhere,scrollReturn,scrollReturn,nil,varimathras,varimathras,nil,{accept=true},{dungeon="rfk",startItem=17008})
Q.DungeonSteps[6522].startDungeon="rfk"
for _,id in ipairs({1102,1109,1144,1221,6522}) do Q.DungeonSteps[id].reviewedDungeon=true end
-- Class quests are sorted under Shaman in QuestieDB, so the dungeon-area scan
-- alone cannot discover this RFK objective. Its existing class chain stays intact.
Q.DungeonPickups[79360]={dungeon="rfk",minLevel=30,classMask=64,faction="Horde",source="https://www.wowhead.com/forever/quest=79360"}
local shamanWhere=words("Шаману с 30-го: после «Зова воздуха» возьми Elemental Aid у Пратты, Тысяча Игл 53.5, 42.6; тропа наверх около 54, 44. Рау на Заставе Вольного Ветра также указан как вариант выдачи. Проверь наличие квеста в журнале до убийства Чарлги.",
    "Shaman at 30: after Call of Air, take Elemental Aid from Prate, Thousand Needles 53.5, 42.6; uphill path near 54, 44. Rau at Freewind Post is also listed as a starter. Check your journal before killing Charlga.")
local shamanWork=words("С Чарлги забери Tattered Note и сдай Рау на Заставе Вольного Ветра, Тысяча Игл 46.1, 51.7. Затем продолжи оружейную цепочку в разделе «Классовые квесты»; оставшиеся четыре тотема не добываются в RFK.",
    "Loot Tattered Note from Charlga and turn it in to Rau at Freewind Post, Thousand Needles 46.1, 51.7. Continue the weapon chain from Class quests afterwards; the four twisted totem types are not farmed in RFK.")
local shamanQuest=quest(79360,79360,{79360},"Помощь стихий (Elemental Aid)","Elemental Aid",shamanWhere,shamanWork,30)
shamanQuest.classRoute=true
Q.DungeonGuides.rfk={faction="Horde",reviewed="2026-11-10",source=rfkSource,
    intro=words("RFK — Лабиринты Иглошкурых. Для шамана Орды на 30-м: 4 квеста до входа и 2 начала внутри. Разверни любую строку — там получение, предметы, выполнение и сдача. Сверено 10.11.2026: Forever 1.60.1, база 1.0.13; маршрут на персонаже не проверен.",
        "RFK: a level-30 Horde shaman has 4 pre-entry quests and 2 starts inside. Expand a row for pickup, items, objectives and turn-in. Reviewed 2026-11-10: Forever 1.60.1, database 1.0.13; not playtested on a character."),
    preparation=words("До похода: Ольд в Громовом Утёсе → Фаранелл в Подгороде → Мебок в Кабестане (возьми все 3 инструмента) → шаманская записка у Пратты. Порядок городов зависит от твоего положения и перелётов. Внутри: корни у лоз → мыши → Чарлга (проверь сердце, записку и свиток) → Вилликс и сдача сопровождения до выхода.",
        "Before the run: Auld in Thunder Bluff, Faranell in Undercity, Mebok in Ratchet (all 3 tools), then Prate for the shaman note. City order depends on your position and flights. Inside: tubers by the vines, bats, Charlga (heart, note, scroll), then Willix and escort turn-in before exiting."),
    entry={ru="Юг Степей, 42.9, 90.2: западная сторона дороги перед Великим подъёмом в Тысячу Игл. Пройди через колючки к порталу RFK; RFD — другой данж.",
        en="Southern Barrens 42.9, 90.2: west of the road before the Great Lift to Thousand Needles. Follow the thorn passage to RFK; RFD is a different dungeon.",location=point(1413,42.9,90.2)},
    quests={
        quest(1221,1221,{1221},"Корни Синелиста","Blueleaf Tubers",mebokWhere,words(tubers.ru .. "\n" .. tuberReturn.ru,tubers.en .. "\n" .. tuberReturn.en),20),
        quest(1102,1102,{1102},"Отмщение грядет!","A Vengeful Fate",auldWhere,heart,29),
        quest(1109,1109,{1109},"Груды гуано","Going, Going, Guano!",faranellWhere,guano,30),
        shamanQuest,
        quest(6522,6522,{6522},"Нечестивый союз — свиток","An Unholy Alliance — scroll",scrollWhere,scrollReturn,28,true),
        quest(1144,1144,{1144},"Импортер Вилликс","Willix the Importer",willixWhere,escort,23,true),
    },
    classNotes={[7]=shamanWork},
}
-- Use the reviewed encounter order while inside; a manual focus still wins.
local rfkOrder={[1221]=1,[1109]=2,[1102]=3,[79360]=4,[6522]=5,[1144]=6}
for _,desc in ipairs(Q.DungeonGuides.rfk.quests) do desc.insideOrder=rfkOrder[desc.id] end

-- The Drowned City, Horde, reviewed 2026-11-12. QuestieDB 1.0.13 has
-- no dungeon membership/chain links and omits 96078, 95789 and 95791.
-- Facts: Forever quest pages + installed ForeverDungeonJournal QuestUpdates;
-- NPC coordinates: pinned QuestieDB. Original concise instructions below.
do
    local src="https://www.wowhead.com/forever/zone=16550/the-drowned-city"
    local function pos(map,x,y,npc)
        local p=point(map,x,y);p.source=src
        if npc then p.entity="Npc";p.entityID=npc end
        return p
    end
    local kin=pos(1434,32.27,27.71,2519)
    local aggro=pos(1434,32.17,28.90,2464)
    local mazu=pos(1412,32.50,20.66,264074)
    local krazek=pos(1434,26.95,77.21,773)
    local gadrin=pos(1411,55.95,74.72,3188)
    local entrance=pos(1434,21.4,27.9)
    local function add(id,ru,en,level,accept,work,finish,pickup,objective,turnin,previous,indoor,neutral)
        step(id,ru,en,level,accept,work,finish,pickup,objective,turnin,previous,
            indoor and {objective=true} or nil,{dungeon="drowned",neutral=neutral})
        local f=Q.DungeonFactNotes[id]
        f.id=id
        f.starters={{pickup.entityID}}
        f.finishers={{turnin.entityID}}
    end
    local kinStart=words("Кин'вилай, лагерь Гром'гол, Тернистая долина 32.3, 27.7. Возьми следующий шаг цепочки.",
        "Kin'weelay, Grom'gol Base Camp, Stranglethorn Vale 32.3, 27.7. Accept the next chain step.")
    local kinReturn=words("Вернись к Кин'вилаю в Гром'гол: Тернистая долина 32.3, 27.7. Сдай задание и проверь продолжение.",
        "Return to Kin'weelay in Grom'gol, Stranglethorn Vale 32.3, 27.7. Turn in and check the follow-up.")
    local reef=words("Снаружи данжа: нырни к табличке Gri'lek the Wanderer на дне Коварного рифа, около 24.8, 23.0. Забери осколок таблички. Рядом элитные мурлоки; для этого шага лучше группа.",
        "Outside the dungeon: dive to the Gri'lek the Wanderer tablet at the Vile Reef, near 24.8, 23.0. Loot the Tablet Shard. Elite murlocs guard the area; bring help.")
    add(629,"Коварный риф","The Vile Reef",30,kinStart,reef,kinReturn,kin,pos(1434,24.8,23.0),kin)
    local legend=words("Снаружи данжа: у прибрежных руин троллей на севере, около 23.0, 12.0, найди табличку Fall of Gurubashi. Взаимодействуй с ней и забери The Third Troll Legend, затем вернись к Кин'вилаю.",
        "Outside the dungeon: find the Fall of Gurubashi tablet in the northern coastal troll ruins near 23.0, 12.0. Interact with it for The Third Troll Legend, then return to Kin'weelay.")
    add(95748,"Древние легенды Гурубаши","The Gurubashi Legends of Old",30,kinStart,legend,kinReturn,
        kin,pos(1434,23.0,12.0),kin,629)
    local explore=words("Исследуй подводную пещеру Sunken Hollow к западу от Коварного рифа, около 21.4, 27.9. Это подход к входу в Затонувший город. Дождись отметки исследования в журнале, затем вернись к Кин'вилаю; проходить данж пока не требуется.",
        "Explore the underwater Sunken Hollow cavern west of the Vile Reef, near 21.4, 27.9. This is the dungeon approach. Wait for the exploration objective in your log, then return to Kin'weelay; no dungeon clear is needed yet.")
    add(95770,"Найти затерянный город","Locating the Lost City",30,kinStart,explore,kinReturn,
        kin,entrance,kin,95748)
    local aggroStart=words("После «Древних легенд Гурубаши» поговори с командиром Агро'гошем в Гром'голе, 32.2, 28.9, и возьми Enemies in the Water.",
        "After The Gurubashi Legends of Old, accept Enemies in the Water from Commander Aggro'gosh in Grom'gol, 32.2, 28.9.")
    local aggroReturn=words("Сдай командиру Агро'гошу в Гром'голе, Тернистая долина 32.2, 28.9.",
        "Turn in to Commander Aggro'gosh in Grom'gol, Stranglethorn Vale 32.2, 28.9.")
    local tridents=words("Снаружи данжа: убивай Brinescale Skirmishers под водой к западу от Гром'гола, ориентир 22.5, 25.6. Собери 10 Brinescale Tridents и вернись к Агро'гошу.",
        "Outside the dungeon: fight Brinescale Skirmishers underwater west of Grom'gol, near 22.5, 25.6. Collect 10 Brinescale Tridents and return to Aggro'gosh.")
    add(95773,"Враги в воде","Enemies in the Water",30,aggroStart,tridents,aggroReturn,
        aggro,pos(1434,22.5,25.6),aggro,95748)
    -- Indoor landmarks from a player's report on the 95775 Wowhead page;
    -- useful guidance, not measured coordinates or automatic completion.
    local tablets=words("ВНУТРИ собери копии всех четырёх Tablets of I'lalai. Ориентиры по сообщению игрока на Wowhead: 1 — внизу лестницы слева у бассейна; 2 — слева от Var'Taka; 3 — в пасти черепа рядом с Captain Dreadrise; 4 — за последним боссом Min'loth. Взаимодействуй с каждой табличкой и проверь четыре цели журнала перед выходом. Сдача — Кин'вилаю.",
        "INSIDE, collect rubbings from all four Tablets of I'lalai. A player's Wowhead landmarks: first below the stairs on the pool's left; second left of Var'Taka; third in a skull's mouth near Captain Dreadrise; fourth behind the final boss Min'loth. Interact with each tablet and check all four log objectives before leaving. Return to Kin'weelay.")
    add(95775,"Затонувший город","The Drowned City",30,kinStart,tablets,kinReturn,
        kin,nil,kin,95770,true)
    local taleStart=words("После сдачи The Drowned City возьми у Кин'вилая A Tale Spun Around the Fire. Это наградное продолжение ПОСЛЕ похода, а не ещё один квест для сбора перед входом.",
        "After turning in The Drowned City, accept A Tale Spun Around the Fire from Kin'weelay. This reward follow-up is AFTER the run, not another pre-entry pickup.")
    local taleReturn=words("Отнеси надписи мастеру Гадрину в деревню Сен'джин: Дуротар 56.0, 74.7. Поговори с ним и выбери награду.",
        "Deliver the etchings to Master Gadrin in Sen'jin Village, Durotar 56.0, 74.7. Speak to him and choose your reward.")
    add(96078,"История у костра","A Tale Spun Around the Fire",30,taleStart,taleReturn,taleReturn,
        kin,gadrin,gadrin,95775)
    local brineStart=words("До входа сдай ОБА предквеста: Enemies in the Water Агро'гошу и Locating the Lost City Кин'вилаю. Затем у Агро'гоша, Гром'гол 32.2, 28.9, возьми The Only Good Brinescale...",
        "Before entry, turn in BOTH Enemies in the Water to Aggro'gosh and Locating the Lost City to Kin'weelay. Then take The Only Good Brinescale... from Aggro'gosh in Grom'gol, 32.2, 28.9.")
    local brineWork=words("ВНУТРИ данжа убейте Var'Taka, предводителя наг. Дождись зачёта в журнале. После похода сдай Агро'гошу в Гром'голе.",
        "INSIDE the dungeon, defeat the naga leader Var'Taka and check the quest credit. After the run, turn in to Aggro'gosh in Grom'gol.")
    add(95776,"The Only Good Brinescale...","The Only Good Brinescale...",30,brineStart,brineWork,aggroReturn,
        aggro,nil,aggro,nil,true)
    Q.DungeonFactNotes[95776].preAll={95773,95770}
    local mazuStart=words("Mazu'kon: северо-запад Мулгора, 32.5, 20.7. Возьми Ancient Gurubashi Idol с 30-го уровня до похода.",
        "Mazu'kon: northwestern Mulgore, 32.5, 20.7. Accept Ancient Gurubashi Idol from level 30 before the run.")
    local idol=words("ВНУТРИ данжа добудь Ancient Gurubashi Idol с могущественного жреца, указанного в задании. Проверь добычу и зачёт предмета в журнале. После похода вернись к Mazu'kon в Мулгор.",
        "INSIDE the dungeon, recover the Ancient Gurubashi Idol from the powerful priest described in the quest. Check the loot and your log, then return to Mazu'kon in Mulgore after the run.")
    add(96774,"Древний идол Гурубаши","Ancient Gurubashi Idol",30,mazuStart,idol,
        words("Сдай идол Mazu'kon в Мулгоре, 32.5, 20.7.","Return the idol to Mazu'kon in Mulgore, 32.5, 20.7."),
        mazu,nil,mazu,nil,true)
    local pirateStart=words("Кразек: верхний этаж таверны в Пиратской Бухте, Тернистая долина 27.0, 77.2. С 34-го уровня возьми ОБА задания: Shady Saltseers и The Saltseer Captain.",
        "Krazek: upstairs in the Booty Bay inn, Stranglethorn Vale 27.0, 77.2. From level 34, accept BOTH Shady Saltseers and The Saltseer Captain.")
    local pirateReturn=words("После похода сдай Кразеку на верхнем этаже таверны Пиратской Бухты, 27.0, 77.2.",
        "After the run, turn in to Krazek upstairs in the Booty Bay inn, 27.0, 77.2.")
    local artifacts=words("ВНУТРИ данжа собирай с пиратов Saltseer 10 Voodoo-Infused Artifacts. Перед выходом проверь свой счётчик предметов: убийство капитана не заменяет сбор артефактов.",
        "INSIDE the dungeon, loot 10 Voodoo-Infused Artifacts from Saltseer pirates. Check your item count before leaving; killing the captain does not complete this collection.")
    add(95789,"Shady Saltseers","Shady Saltseers",34,pirateStart,artifacts,pirateReturn,krazek,nil,krazek,nil,true,true)
    local captain=words("ВНУТРИ данжа убейте Captain Dreadrise и 3 Saltseer Coroners. Проверь обе цели в журнале, затем после похода вернись к Кразеку.",
        "INSIDE the dungeon, defeat Captain Dreadrise and 3 Saltseer Coroners. Check both log objectives, then return to Krazek after the run.")
    add(95791,"The Saltseer Captain","The Saltseer Captain",34,pirateStart,captain,pirateReturn,krazek,nil,krazek,nil,true,true)
    Q.DungeonGuides.drowned={faction="Horde",reviewed="2026-11-12",source=src,
        intro=words("Пять заданий перед входом для Орды: цепочка Кин'вилая, задание Агро'гоша, идол Mazu'kon и два задания Кразека. Разверни строку для предквестов, выполнения и сдачи.",
            "Five Horde pre-entry quests: Kin'weelay's chain, Aggro'gosh's quest, Mazu'kon's idol and both Krazek quests. Expand a row for prerequisites, objectives and turn-in."),
        preparation=words("Кин'вилай: Коварный риф → The Gurubashi Legends of Old → Locating the Lost City → The Drowned City. После легенд также возьми Enemies in the Water у Агро'гоша; сдай его и исследование пещеры, чтобы получить The Only Good Brinescale... Не забудь Mazu'kon в Мулгоре и Кразека в Пиратской Бухте. После данжа: Кин'вилай → A Tale Spun Around the Fire → Гадрин.",
            "Kin'weelay: The Vile Reef → The Gurubashi Legends of Old → Locating the Lost City → The Drowned City. After the legends, also take Enemies in the Water from Aggro'gosh; turn it in and finish the cavern exploration to unlock The Only Good Brinescale... Also visit Mazu'kon in Mulgore and Krazek in Booty Bay. After the run: Kin'weelay → A Tale Spun Around the Fire → Gadrin."),
        entry={ru="Тернистая долина 21.4, 27.9: нырни к пещере Sunken Hollow к западу от Коварного рифа, у острова водяных элементалей. У входа — наги и большая табличка; собирайтесь группой до погружения.",
            en="Stranglethorn Vale 21.4, 27.9: dive to the Sunken Hollow cavern west of the Vile Reef, by the water elemental island. Naga and a large tablet mark the entrance; gather the party before diving.",location=entrance},
        quests={
            quest(95775,96078,{629,95748,95770,95775,96078},"Затонувший город → A Tale Spun Around the Fire","The Drowned City → A Tale Spun Around the Fire",kinStart,
                words(tablets.ru .. "\n" .. taleStart.ru .. "\n" .. taleReturn.ru,tablets.en .. "\n" .. taleStart.en .. "\n" .. taleReturn.en),30),
            quest(95776,95776,{629,95748,95773,95770,95776},"The Only Good Brinescale...","The Only Good Brinescale...",brineStart,brineWork,30),
            quest(96774,96774,{96774},"Древний идол Гурубаши (Ancient Gurubashi Idol)","Ancient Gurubashi Idol",mazuStart,idol,30),
            quest(95789,95789,{95789},"Shady Saltseers","Shady Saltseers",pirateStart,artifacts,34),
            quest(95791,95791,{95791},"The Saltseer Captain","The Saltseer Captain",pirateStart,captain,34),
        },
    }
end
