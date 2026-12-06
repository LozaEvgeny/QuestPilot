local _, Q = ...
-- Original metadata. Quest lists and target coordinates are resolved from the installed provider,
-- not copied from commercial guides. These are Classic identifiers pending Forever validation.
Q.DungeonCatalog={
    rfc={id="rfc",name={ruRU="Огненная Пропасть",enUS="Ragefire Chasm"},areaID=2437,instanceID=389,
        confidence="transferred",source="Classic instance identifiers; QuestieDB runtime lookup"},
    wc={id="wc",name={ruRU="Пещеры Стенаний",enUS="Wailing Caverns"},areaID=718,instanceID=43,
        confidence="transferred",source="Classic instance identifiers; QuestieDB runtime lookup"},
}
-- Catalog identifiers and broad Classic group ranges, not beta entry gates.
-- Runtime quest facts remain in the separately installed, licensed QuestieDB.
local instances={
    {"rfc",2437,389,13,18,"Огненная Пропасть","Ragefire Chasm"},
    {"wc",718,43,17,24,"Пещеры Стенаний","Wailing Caverns"},
    {"deadmines",1581,36,17,24,"Мёртвые копи","The Deadmines"},
    {"sfk",209,33,20,28,"Крепость Тёмного Клыка","Shadowfang Keep"},
    {"bfd",719,48,22,30,"Непроглядная Пучина","Blackfathom Deeps"},
    {"stockades",717,34,24,30,"Тюрьма","The Stockade"},
    {"gnomeregan",721,90,29,38,"Гномреган","Gnomeregan",{133}},
    {"rfk",491,47,28,34,"Лабиринты Иглошкурых","Razorfen Kraul",{1717}},
    {"sm",796,189,30,45,"Монастырь Алого ордена","Scarlet Monastery"},
    {"rfd",722,129,37,44,"Курганы Иглошкурых","Razorfen Downs"},
    {"uldaman",1337,70,40,47,"Ульдаман","Uldaman",{1517}},
    {"zf",1176,209,42,50,"Зул'Фаррак","Zul'Farrak",{978}},
    {"maraudon",2100,349,44,54,"Мародон","Maraudon"},
    {"temple",1477,109,50,56,"Затонувший храм","The Temple of Atal'Hakkar",{1417}},
    {"brd",1584,230,52,60,"Глубины Чёрной горы","Blackrock Depths",{1585}},
    {"spire",1583,229,55,60,"Пик Чёрной горы","Blackrock Spire"},
    {"diremaul",2557,429,55,60,"Забытый Город","Dire Maul"},
    {"stratholme",2017,329,58,60,"Стратхольм","Stratholme"},
    {"scholomance",2057,289,58,60,"Некроситет","Scholomance"},
}
for _,row in ipairs(instances) do
    Q.DungeonCatalog[row[1]]={id=row[1],areaID=row[2],instanceID=row[3],low=row[4],high=row[5],
        name={ruRU=row[6],enUS=row[7]},areas=row[8],confidence="transferred",source="Classic catalog; QuestieDB runtime facts"}
end
-- Do not silently omit new Forever instances, nor invent quests for them.
Q.DungeonCatalog.thanes={id="thanes",areaID=16919,instanceID=3065,name={ruRU="Зал танов",enUS="The Hall of Thanes"},low=13,high=18,
    confidence="published",source="https://www.wowhead.com/forever/guide/hall-of-thanes-dungeon-overview-location-rewards"}
Q.DungeonCatalog.lordaeron={id="lordaeron",areaID=16611,instanceID=2999,name={ruRU="Руины Лордерона",enUS="Ruins of Lordaeron"},low=15,high=24,
    confidence="published",source="https://www.wowhead.com/forever/zone=16611/ruins-of-lordaeron"}
Q.DungeonCatalog.kroldok={id="kroldok",areaID=16842,instanceID=3039,name={ruRU="Крепость Крол'док",enUS="Krol'dok Stronghold"},low=40,high=45,
    confidence="published",source="https://www.wowhead.com/forever/news/blizzard-clarifies-krol-dok-stronghold-level-range-in-forever-382895"}
-- Published group brackets. Area IDs: QuestieDB / Wowhead Forever; instance
-- IDs for new content: Polestar Recorder's client-table catalog (2026-11-18).
local forever={
    {"excavation",16732,2998,24,29,"Раскопки: Болотина","Excavation Site: Wetlands"},
    {"dalaran",16544,2959,28,33,"Город Даларан","City of Dalaran"},
    -- Area: Wowhead zone 16550; instance: Polestar Recorder Explore.lua.
    {"drowned",16550,2970,35,40,"Затонувший город","The Drowned City"},
    -- Area IDs: Wowhead Forever zone pages; GetInstanceInfo IDs: Polestar
    -- Recorder's client-table catalog, checked 2026-11-18 (see dungeon audit).
    {"alcaz",16620,2994,48,53,"Тюрьма Алькац","Alcaz Prison"},
    {"blackmaw",16554,2974,55,60,"Крепость Чёрной Пасти","Blackmaw Hold"},
    {"shapers",16667,3001,58,60,"Терраса Создателей","Shaper's Terrace"},
}
for _,row in ipairs(forever) do
    Q.DungeonCatalog[row[1]]={id=row[1],areaID=row[2],instanceID=row[3],low=row[4],high=row[5],
        name={ruRU=row[6],enUS=row[7]},confidence="published",
        source="https://www.wowhead.com/forever/guide/dungeons-overview-locations-details"}
end

-- Small factual pickup fallback for RFC; original wording. Kept separate from
-- planner knowledge so it cannot override provider eligibility/quest history.
Q.DungeonPickups={
    [5761]={dungeon="rfc",name="Slaying the Beast",minLevel=9,faction="Horde",npcID=3216,npc="Neeru Fireblade",mapID=1454,x=.49,y=.50},
    [5725]={dungeon="rfc",name="The Power to Destroy...",minLevel=9,faction="Horde",npcID=2425,npc="Varimathras",mapID=1458,x=.56,y=.92},
    [5723]={dungeon="rfc",name="Testing an Enemy's Strength",minLevel=9,faction="Horde",npcID=11833,npc="Rahauro",mapID=1456,x=.70,y=.30},
    [5728]={dungeon="rfc",name="Hidden Enemies",minLevel=9,faction="Horde",npcID=4949,npc="Thrall",mapID=1454,x=.31,y=.37,preAll={5727}},
    [5727]={name="Hidden Enemies",minLevel=9,faction="Horde",npcID=4949,npc="Thrall",mapID=1454,x=.31,y=.37,preAll={5726}},
    [5726]={name="Hidden Enemies",minLevel=9,faction="Horde",npcID=4949,npc="Thrall",mapID=1454,x=.31,y=.37},
    -- The Forever guide and inherited quest comments disagree about the start.
    -- Keep the Classic NPC as an explicit check, never verified eligibility.
    [5722]={dungeon="rfc",name="Searching for the Lost Satchel",minLevel=9,faction="Horde",
        npcID=11833,npc="Rahauro",mapID=1456,x=.70,y=.31,confidence="transferred",pickupConflict=true,
        source="https://www.wowhead.com/forever/quest=5722/searching-for-the-lost-satchel",
        conflictSource="https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location"},
    [5724]={dungeon="rfc",name="Returning the Lost Satchel",minLevel=9,faction="Horde",inside=true,preAll={5722}},
}
for _,row in pairs(Q.DungeonPickups) do
    row.confidence=row.confidence or "published"
    row.source=row.source or "https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location"
end
Q.Coverage={
    {name="Zephras Isle",state="published-partial",mapID=2521,quests=8},
    {name="Durotar",state="provider-unverified"},
    {name="The Barrens",state="provider-unverified"},
    {name="Ragefire Chasm",state="provider-unverified"},
    {name="Wailing Caverns",state="provider-unverified"},
}
Q.RoutePacks={}

-- Original paraphrase of public community observations, NOT a verified Forever
-- spawn/path. Keep advice separate from eligibility, coordinates and automation.
Q.QuestAdvice={
    [751]={turnin={npcID=2988,moving=true,confidence="transferred",checkedOn="2026-09-24",
        sourceURL="https://www.wowhead.com/forever/npc=2988/morin-cloudstalker",
        text={ruRU="Морин не стоит на месте: по старым комментариям Wowhead он ходит по дороге от Деревни Кровавого Копыта на восток, к Степям. Начни у дорожных указателей и пройди вдоль дороги. Точка на карте — ориентир, не его текущая позиция.",
            enUS="Older Wowhead comments describe Morin walking east along the road from Bloodhoof Village toward the Barrens. Start at the road signs and follow the road. The map point is a reference, not his live position."},
        npcName={ruRU="Морин Ловец Облаков",enUS="Morin Cloudstalker"}}},
}
