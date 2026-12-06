local _,Q=...
-- Forever audit, 2026-11-18. QuestieDB 1.1.2 supplies live catalog facts;
-- these reviewed memberships fill zone 0, class sorts and multi-dungeon gaps.
-- Facts/sources and deliberately excluded NYI entries: docs/dungeon-audit-2026-11-18.md.
local source="https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location"
Q.DungeonRoster={
    thanes={98423},
    deadmines={373,1654,95036}, sfk={1654,1740}, bfd={1654,1740},
    sm={1951,78699,79946,79963,79970}, uldaman={1192,1956}, zf={82084}, rfk={96264},
    drowned={95787,95788,95798,95799,97130},
    kroldok={94968,94972,94973,94974,94975,94980,94981,94982,94983,94984,94997,94998,96771},
    alcaz={95262,95263,95309,95454,95483,96332,96334,96335,96337,96369,96376,96377,96379,96381,96772},
    blackmaw={92065,92066,92067,92069,92070,92343,92344,96246,97173,97198,97327},
    shapers={95790,95924,95925,95926,95928,97049},
    maraudon={93404}, rfd={93604},
    temple={4143,4146,8232,8236,8253,8257,8413,8418,8422,8425,9053},
    brd={3906,4262,6642,6643,6644,6645,6646,7848}, diremaul={5526,7463,7631,7643},
    scholomance={7629,7647,7668,8258}, spire={5103,5306,6821},
    stratholme={5305,5307,5464,8869,8946,84330},
}
Q.DungeonAudit={reviewed="2026-11-18",provider="1.1.2",source=source}

-- Defaults only: a newer provider's nonempty fact wins. No eligibility,
-- objectives, XP or completion is inferred from the dungeon's level bracket.
Q.DungeonFactFallbacks={}
local function defaults(id,fields)
    fields.source=fields.source or ("https://www.wowhead.com/forever/quest="..id)
    fields.confidence="published"
    Q.DungeonFactFallbacks[id]=fields
end
defaults(93404,{minLevel=35})
-- QuestieDB 1.1.7 omits the starter of the live BRD secret. Fill only the
-- missing fact; its reported outdoor NPC spawns must not become a route.
-- https://www.wowhead.com/forever/quest=82062/ever-after
defaults(82062,{starters={{222530}}})
defaults(93594,{minLevel=35})
defaults(93601,{minLevel=35})
defaults(93604,{minLevel=35})
defaults(96335,{minLevel=48})
defaults(96337,{minLevel=48})
defaults(96379,{minLevel=48,requiredItems={274041}})
defaults(92065,{minLevel=47,preAll={86814},starters={{236573}},finishers={{236573}}})
-- This missing provider prerequisite is named and linked; its wider chain
-- is not fabricated. The NPC's current offer still confirms availability.
defaults(86814,{name="Blackmaw Counter-Offensive",minLevel=47,otherRequirements=true})
defaults(92066,{minLevel=47,starters={{249853}},finishers={{249853}}})
defaults(92067,{minLevel=45})
defaults(92069,{minLevel=45})
defaults(92070,{minLevel=47,starters={[3]={249698}}})
defaults(96246,{minLevel=55,starters={{235903}},finishers={{235903}}})
defaults(97327,{minLevel=55})
defaults(92343,{finishers={{5770}}})
defaults(97173,{finishers={{31439}}})
defaults(94973,{starters={[3]={267137}}})
defaults(95924,{finishers={{8256}}})
defaults(95925,{finishers={{8256}}})
defaults(95790,{finishers={{8256}}})
defaults(95926,{finishers={{2055}}})
defaults(95928,{finishers={{263445}}})
defaults(95309,{finishers={{260386}}})
defaults(95454,{starters={{260386}}})
defaults(96369,{finishers={{260386}}})
defaults(95483,{starters={{260386}},preAll={96369}})

-- Repeatability is explicitly published; older provider builds report false
-- when the field is absent. Keep this small correction outside the provider.
Q.DungeonFactNotes[96246]={repeatable=true}
Q.DungeonFactNotes[92067]={repeatable=true}
-- Correct stale editorial minimums without touching the quest's other gates.
Q.DungeonFactNotes[914].minLevel=11
Q.DungeonPickups[914].minLevel=11
for _,id in ipairs({95204,95216,97288,97289,97290,97291,97292}) do
    if Q.DungeonFactNotes[id] then Q.DungeonFactNotes[id].minLevel=15 end
    if Q.DungeonPickups[id] then Q.DungeonPickups[id].minLevel=15 end
end
for _,key in ipairs({"wc","lordaeron"}) do
    for _,desc in ipairs((Q.DungeonGuides[key] or {}).quests or {}) do
        local f=Q.DungeonFactNotes[desc.id]
        if f and f.minLevel then desc.minLevel=f.minLevel end
    end
end
-- The current whole-Horde mask includes the new race bit. The old neutral
-- override incorrectly offered this Horde quest in the Alliance checklist.
Q.DungeonFactNotes[96987].faction="Horde"
Q.DungeonPickups[96987].faction="Horde"
-- The key is a requirement of Patrols itself. Keeping it as an independent
-- later branch would replay an obsolete pickup after Patrols is accepted.
Q.DungeonFactNotes[92434].preAll={545}

local function words(ru,en) return {ru=ru,en=en} end
local function point(map,x,y,url)
    return {mapID=map,x=x/100,y=y/100,confidence="published",source=url or source}
end
local function guide(key,entry,ru,en)
    Q.DungeonGuides[key]={reviewed="2026-11-18",source=source,quests={},intro=words(ru,en),
        entry={location=entry,ru=ru,en=en}}
end
guide("kroldok",point(2548,39,39,"https://www.wowhead.com/forever/guide/kroldok-stronghold-dungeon-overview-location-rewards"),
    "Речные земли, около 39, 39: портал севернее Солнечной поляны, восточнее закрытых городских ворот.",
    "Riverglades, about 39, 39: the portal north of Sunnyglade, east of the closed city gates.")
guide("alcaz",point(1445,75,15,"https://www.wowhead.com/forever/guide/alcaz-prison-dungeon-overview-location-rewards"),
    "Остров Алькац, Пылевые топи: вход в подвале крепости на севере острова. Ориентир: 75, 15.",
    "Alcaz Island, Dustwallow Marsh: enter the keep's basement on the north of the island. Landmark: 75, 15.")
guide("blackmaw",nil,
    "Азшара: пройди за ворота фурболгов на севере зоны. Точная точка портала пока не подтверждена.",
    "Azshara: pass the furbolg gates in the north. An exact portal point is not yet confirmed.")
guide("shapers",point(1449,56,12,"https://www.wowhead.com/forever/zone=16667/the-shapers-terrace"),
    "Север Ун'Горо: от северного пилона, около 56, 12, поднимись по западной тропе в холмы. Точка — начало подъёма.",
    "Northern Un'Goro: from the north pylon, about 56, 12, climb the western path into the hills. The marker is the start of the ascent.")

-- Phase metadata prevents indoor objectives being mistaken for similarly
-- named outdoor areas. Existing authored/class guidance is preserved.
local function phase(id,key,inside)
    local s=Q.DungeonSteps[id] or {instructions={},points={}}
    s.inside=s.inside or inside
    Q.DungeonSteps[id]=s
    local p=Q.DungeonPickups[id] or {}
    -- Membership stays in DungeonRoster; an absent provider record must not
    -- become a made-up, unrestricted pickup through an empty fallback row.
    if inside and inside.accept then p.inside=true end
    Q.DungeonPickups[id]=p
    return s
end
for key,ids in pairs({
    kroldok={94968,94972,94975,94982,94983,94984,96771},
    alcaz={96332,96334,96381,96772},
    blackmaw={92065,92066,92069,92343,92344,97173,97198,97327,96246},
    shapers={95924,95925,95926,95928,97049},
    drowned={95787,95788,95798,97130},
    temple={4143,4146,8232,8236,8253,8257,8413,8418,8422,8425,9053},
    scholomance={7629,7647,7668}, brd={7848}, spire={6821},
}) do
    for _,id in ipairs(ids) do phase(id,key,{objective=true}) end
end
phase(373,"deadmines",{accept=true}).startItem=2874
phase(98423,"thanes",{accept=true}).startItem=281030
phase(94973,"kroldok",{accept=true}).startItem=267137
phase(94980,"kroldok",{accept=true}).startItem=267138
phase(92070,"blackmaw",{accept=true}).startItem=249698
phase(95790,"shapers",{accept=true,objective=true})
phase(95262,"alcaz",{objective=true,turnin=true})
phase(95309,"alcaz",{objective=true,turnin=true})
phase(95454,"alcaz",{accept=true,objective=true,turnin=true})
phase(96369,"alcaz",{accept=true,objective=true,turnin=true})
phase(96335,"alcaz",{accept=true,objective=true,turnin=true})
phase(95263,"alcaz",{accept=true})
phase(95483,"alcaz",{accept=true})
phase(96337,"alcaz",{accept=true})
phase(79946,"sm",{objective=true,turnin=true})
phase(79963,"sm",{accept=true,objective=true,turnin=true})
phase(79970,"sm",{accept=true})
phase(7463,"diremaul",{accept=true,objective=true,turnin=true})
phase(7631,"diremaul",{objective=true,turnin=true})
phase(7643,"diremaul",{objective=true,turnin=true})

local brdSecret=phase(82062,"brd",{accept=true,objective=true,turnin=true})
brdSecret.journalPhase="inside"
brdSecret.instructions={
    accept=words("Внутри Глубин найди Бывалого путешественника на скрытом уступе у моста восточнее Кольца Закона. Дождись разговора и возьми «Во веки веков».",
        "Inside BRD, find the Rugged Traveler on the hidden ledge by the bridge east of the Ring of Law. Wait for the dialogue and accept Ever After."),
    objective=words("Поговори с Бывалым путешественником на скрытом уступе внутри Глубин и дождись окончания сцены.",
        "Speak with the Rugged Traveler on the hidden ledge inside BRD and wait for the scene to finish."),
    turnin=words("Сдай «Во веки веков» Бывалому путешественнику здесь же, на уступе внутри Глубин.",
        "Turn in Ever After to the Rugged Traveler here on the ledge inside BRD."),
}

local function instruction(id,action,ru,en)
    local s=Q.DungeonSteps[id] or {points={}}
    s.instructions=s.instructions or {};s.instructions[action]=words(ru,en)
    Q.DungeonSteps[id]=s
end
-- Alcaz preparation: these conversations have no objective coordinates in
-- QuestieDB 1.1.5. Use Ulka's recorded outdoor spawn, never the dungeon entrance.
-- A current client POI still takes priority in Dungeons:Locations.
for _,id in ipairs({95284,95285}) do
    instruction(id,"objective",id==95284
        and "Найди сержанта Улку на западном берегу острова Алькац, Пылевые топи (70.3, 18.9). Переплыви к острову и поговори с ней; входить в тюрьму пока не нужно."
        or "Поговори с сержантом Улкой на берегу острова Алькац (70.3, 18.9), выслушай её рассказ и сдай задание. Затем возьми у неё три задания для тюрьмы.",
        id==95284
        and "Find Sergeant Ulka on Alcaz Island's western shore, Dustwallow Marsh (70.3, 18.9). Swim to the island and speak to her; do not enter the prison yet."
        or "Speak to Sergeant Ulka on Alcaz Island's shore (70.3, 18.9), hear her report and turn in the quest. Then accept her three prison quests.")
    Q.DungeonSteps[id].points.objective={{mapID=1445,x=.703,y=.1885,entity="Npc",entityID=260383,
        source="QuestieDB 1.1.5",confidence="transferred"}}
end
for _,id in ipairs({94973,94980}) do
    instruction(id,"accept","Внутри Крол'дока найди Тунка у кузницы рядом с Ашкой, забери форму и нажми на неё в сумке, чтобы начать задание.",
        "Inside Krol'dok, find Tunk at the forge near Ashka. Loot the mould and right-click it in your bags to start the quest.")
end
for _,id in ipairs({94974,94981}) do
    instruction(id,"objective","Для изготовления ключа принеси 4 толстых кожи и 12 железных слитков кузнецу, указанному в журнале. Этот шаг выполняется снаружи данжа.",
        "Bring 4 Thick Leather and 12 Iron Bars to the smith named in your log to make the key. This step takes place outside the dungeon.")
end
-- Exact return positions from QuestieDB 1.1.2 (2026-11-19). The entrance is
-- exposed only as an explicitly labelled link, not as Tunk's spawn position.
for _,row in ipairs({
    {94973,94974,256657,.5992,.4597}, {94980,94981,259250,.6446,.8203},
}) do
    local returnPoint={mapID=2548,x=row[4],y=row[5],entity="Npc",entityID=row[3],
        source="QuestieDB 1.1.2",confidence="transferred"}
    Q.DungeonSteps[row[1]].points.objective={Q.Util.Copy(returnPoint)}
    for _,id in ipairs({row[1],row[2]}) do
        local step=Q.DungeonSteps[id]
        step.coordinatePoints={Q.Util.Copy(returnPoint)}
        if id==row[1] then step.coordinatePoints[#step.coordinatePoints+1]=Q.Util.Copy(Q.DungeonGuides.kroldok.entry.location) end
    end
end
for _,id in ipairs({95262,95454}) do
    instruction(id,"objective","Пройди Алькац до Блазорёва и осмотри надушенную записку после него. Если нужен квест пленника «The Man in the Iron Chains», оставьте Палача живым до получения этого задания.",
        "Reach Blazeroar in Alcaz and inspect the perfumed note beyond him. For The Man in the Iron Chains, keep The Questioner alive until the prisoner offers that quest.")
end
instruction(95309,"objective","Найди командира Фолкара внутри Алькаца и поговори с ним.","Find Commander Folkar inside Alcaz and speak to him.")
instruction(96369,"objective","Вернись от записки к командиру Фолкару внутри тюрьмы.","Return from the note to Commander Folkar inside the prison.")
instruction(95454,"turnin","После Блазорёва найди надушенную записку (Perfumed Note). Нажми на неё правой кнопкой и сдай «Честь кор'кронов». Затем возьми из этой же записки «Дурные вести».",
    "After Blazeroar, find the Perfumed Note. Right-click it to turn in The Honor of the Kor'kron, then accept Bad News for Folkar from the same note.")
instruction(96369,"accept","Нажми правой кнопкой на надушенную записку (Perfumed Note) после Блазорёва и возьми «Дурные вести». Затем вернись к командиру Фолкару внутри тюрьмы.",
    "Right-click the Perfumed Note after Blazeroar and accept Bad News for Folkar. Then return to Commander Folkar inside the prison.")
instruction(96335,"accept","После Блазорёва поговори с Мейсоном Коннери. Палач должен ещё быть жив: сначала возьми задание на ключ.",
    "Speak to Mason Connery after Blazeroar. The Questioner must still be alive: accept the key quest first.")
instruction(96335,"objective","Убей Палача, забери ключ от кандалов и сразу сдай его Мейсону Коннери, пока он не ушёл.",
    "Kill The Questioner, loot the shackle key and promptly turn it in to Mason Connery before he leaves.")
instruction(96335,"turnin","Сдай ключ Мейсону Коннери внутри Алькаца до того, как он уйдёт.","Give the key to Mason Connery inside Alcaz before he leaves.")
instruction(96337,"accept","После освобождения Мейсона Коннери возьми у него записку о спрятанном сокровище.",
    "After freeing Mason Connery, accept his note about the hidden treasure.")
instruction(96337,"objective","По записке найди тайник наверху в центральной комнате таверны Луноречья, Западный Край, около 43.4, 67.8. Осмотри неплотно прибитую доску.",
    "Follow the note to the loose floorboard upstairs in the central room of Moonbrook's inn, Westfall, about 43.4, 67.8.")
Q.DungeonSteps[96337].points.objective={point(1436,43.4,67.8,"https://www.wowhead.com/forever/quest=96337/more-valuable-than-gold")}
for _,id in ipairs({96376,96377,96379}) do
    instruction(id,"accept","После «More Valuable Than Gold» сохрани ящик с документами. Выбери один из вариантов сдачи «State Secrets»; это продолжение после данжа, а не задание перед входом.",
        "Keep the Document Box after More Valuable Than Gold. Choose a State Secrets turn-in; this is a post-dungeon follow-up, not a pre-entry pickup.")
    defaults(id,{minLevel=48,preAll={96337},requiredItems={274041}})
    -- These are alternative recipients of one box, not three required trips.
    -- Keep their post-dungeon classification after the prerequisite is complete.
    Q.DungeonSteps[id].continuation=true
    Q.DungeonSteps[id].alternatives={96376,96377,96379}
    Q.DungeonSteps[id].journalParent=96337
end
-- Presentation only: when a step happens, not an additional quest gate.
for phaseName,ids in pairs({
    before={95194,95196,95198,95283,95284,95285},
    inside={95262,95309,95454,96369,96335},
    after={95263,95483,96337,96376,96377,96379},
    pickup={96332,96334,96381,96772},
}) do
    for _,id in ipairs(ids) do
        Q.DungeonSteps[id]=Q.DungeonSteps[id] or {}
        Q.DungeonSteps[id].journalPhase=phaseName
    end
end
instruction(95790,"accept","Осмотри частично переваренный журнал на земле внутри Террасы Создателей: он начинает задание на страницы.",
    "Inspect the partially digested journal on the ground inside Shaper's Terrace to start the page quest.")
instruction(95790,"objective","Собирай страницы с рапторов Террасы Создателей. Затем верни журнал хранителю Ториусу в Стальгорн.",
    "Collect journal pages from the raptors in Shaper's Terrace, then return the journal to Curator Thorius in Ironforge.")
instruction(95925,"objective","У каждого из пяти ориентиров из журнала используй картографический набор Лиги исследователей. Засчитанные точки проверяй по целям задания.",
    "Use the Explorers' League Cartographer's Kit at each of the five landmarks in your log. Check the objective list for credited locations.")
instruction(95926,"objective","Ищи обесцвеченный кристалл у Ахроматического кристалла среди смоляных ям внутри Террасы Создателей.",
    "Look for the drained fragment near the Achromatic Crystal in the tar pits inside Shaper's Terrace.")
instruction(95928,"objective","Добудь четыре кристалла у стихийных рапторов Террасы. Для призыва пригодятся цветные кристаллы Ун'Горо; консоль показывает нужный цвет и количество.",
    "Collect four crystals from Shaper's Terrace's elemental raptors. Bring Un'Goro power crystals; each summoning console specifies its color and amount.")
instruction(92065,"accept","Хранитель врат Рагероар, Урсолан, Азшара. Сначала заверши «Blackmaw Counter-Offensive». Для общения с фурболгами нужна как минимум нейтральная репутация с Древобрюхами.",
    "Gatekeeper Rageroar at Ursolan, Azshara. Finish Blackmaw Counter-Offensive first. At least Neutral Timbermaw reputation is reported for talking to the furbolgs.")
instruction(92066,"accept","Хранитель знаний Нок, Урсолан, Азшара. Если NPC враждебен, сначала подними репутацию с Древобрюхами до нейтральной.",
    "Lorekeeper Nok at Ursolan, Azshara. If hostile, first raise Timbermaw reputation to Neutral.")
instruction(92070,"accept","Задание начинает ожерелье Feathered Charm Necklace из Крепости Чёрной Пасти. Нажми на него в сумке.",
    "Right-click the Feathered Charm Necklace found in Blackmaw Hold to start this quest.")
instruction(92070,"objective","Верни ожерелье Унеле в Урсолане, Азшара. Сдача находится снаружи данжа.",
    "Return the necklace to Unele at Ursolan, Azshara, outside the dungeon.")
instruction(92067,"accept","В базе есть повторяемое задание Feeding Time!, но место получения пока не подтверждено. Проверь доступное задание в игре; точку маршрута аддон не выдумывает.",
    "Feeding Time! is listed as repeatable, but its pickup is not yet confirmed. Check the in-game offer; no guessed waypoint is used.")
-- One newly catalogued RFD chain first needs an item in Maraudon, then an
-- outdoor use. Only live item progress changes this phase, never completion.
local woodwyrd=point(2652,69.6,71.8,"https://www.wowhead.com/forever/quest=93404/rot-and-regret")
Q.DungeonSteps[93404]={reviewedDungeon=true,points={accept={woodwyrd},turnin={woodwyrd}},
    instructions={objective=words("Добудь воду в Мародоне, затем потуши горящее дерево рядом с Вудвирдом в Шен'драласе.",
        "Collect water in Maraudon, then extinguish the burning tree beside Woodwyrd in Shen'dralas.")},
    dungeonItem={itemID=258296,key="maraudon",returnLocation=woodwyrd,
        inside=words("В Мародоне спустись к бассейну Гнилозуба под принцессой. Под каменным мостом на востоке бассейна найди небольшой водяной гейзер и набери Vial of Earth Song Water.",
            "In Maraudon, find the small water geyser under the stone bridge on the east side of Rotgrip's pool, below the Princess, and collect Vial of Earth Song Water."),
        outside=words("Вернись в Шен'дралас к Вудвирду, 69.6, 71.8. Используй воду на большом ГОРЯЩЕМ ДЕРЕВЕ рядом с NPC, затем сдай задание Вудвирду.",
            "Return to Woodwyrd in Shen'dralas, 69.6, 71.8. Use the water on the large BURNING TREE beside the NPC, then turn in the quest to Woodwyrd.")}}
instruction(93604,"objective","Добудь Virulent Blood of Agamaggan через красный котёл у Курганов Иглошкурых. По свежим сообщениям Wowhead котёл теперь есть СНАРУЖИ: перед порталом сверни на подъём в огромный череп и осмотри палатки. Точка на карте — ориентир входа. Старые сообщения описывают котёл внутри. Кровь из Лабиринтов Иглошкурых не подходит.",
    "Use the red cauldron near Razorfen Downs for Virulent Blood of Agamaggan. Recent Wowhead reports place it OUTSIDE: before the portal, take the ramp into the giant skull and check the tents. The map marks the entrance landmark. Older reports place the cauldron inside. Razorfen Kraul blood does not count.")
Q.DungeonSteps[93604].points.objective={point(1413,49,93.9,"https://www.wowhead.com/forever/quest=93604/agamaggans-blood")}
-- Do not count this incomplete database record as a normal pre-entry pickup.
Q.DungeonGuides.blackmaw.quests={{id=92067,goal=92067,sequence={92067},liveOnly=true}}
