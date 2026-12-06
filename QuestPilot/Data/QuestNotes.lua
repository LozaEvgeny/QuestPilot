local _,Q=...
-- Small original editorial summaries, not copied guide prose. Reviewed 2026-09-25.
-- Published Forever facts are not an in-client verification of every coordinate.
local rfc="https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location"
Q.DungeonGuides={rfc={source=rfc,reviewed="2026-09-25",quests={
    {id=5761,goal=5761,sequence={5761},ru="Убить тварь",en="Slaying the Beast",
        ruWhere="Нииру Огненный Клинок, Оргриммар, 49, 50 - у входа в данж.",enWhere="Neeru Fireblade, Orgrimmar 49, 50, next to the instance.",
        ruSteps="Возьми задание, добудь сердце Тарагамана внутри данжа и вернись к Нииру.",enSteps="Accept, loot Taragaman's heart inside, then return to Neeru."},
    {id=5723,goal=5723,sequence={5723},ru="Испытание силы врага",en="Testing an Enemy's Strength",
        ruWhere="Рахауро, Громовой Утёс, Возвышенность Старейшин, 70, 30.",enWhere="Rahauro, Thunder Bluff, Elder Rise, 70, 30.",
        ruSteps="Возьми задание, убей по 8 троггов и шаманов в данже, затем вернись к Рахауро.",enSteps="Accept, defeat 8 troggs and 8 shamans inside, then return to Rahauro."},
    {id=5725,goal=5725,sequence={5725},ru="Силы разрушения...",en="The Power to Destroy...",
        ruWhere="Вариматрас, Подгород, Королевский квартал, 56, 92.",enWhere="Varimathras, Undercity, Royal Quarter, 56, 92.",
        ruSteps="Возьми задание, собери обе книги с противников внутри и вернись к Вариматрасу.",enSteps="Accept, loot both books inside, then return to Varimathras."},
    {id=5722,goal=5724,sequence={5722,5724},ru="В поисках потерянного ранца",en="Searching for the Lost Satchel",
        ruWhere="Начало у Рахауро в Громовом Утёсе, 70, 31; цель - тело Маура внутри данжа.",
        enWhere="Start at Rahauro in Thunder Bluff, 70, 31; the target is Maur's body inside.",
        ruSteps="Найди тело Маура в данже. Сдай ему первое задание, возьми продолжение с сумкой и отнеси её Рахауро.",
        enSteps="Find Maur's body inside, turn in the search and accept the satchel follow-up. Bring it to Rahauro.",
        source="https://www.wowhead.com/forever/quest=5722/searching-for-the-lost-satchel"},
    {id=5728,goal=5730,sequence={5726,5727,5728,5729,5730},ru="Тайные враги",en="Hidden Enemies",
        ruWhere="Тралл, Оргриммар, Долина Мудрости, 31, 37.",enWhere="Thrall, Orgrimmar, Valley of Wisdom, 31, 37.",
        ruSteps="До данжа: добудь знак отличия в Пещере Черепа и сдай Траллу. Возьми продолжение, поговори с Нииру и вернись к Траллу. Получи задание на Баззалана и Жергоша. После убийства и сдачи: ещё разговор с Нииру, затем отчёт Траллу.",
        enSteps="Before entering: collect the insignia in Skull Rock and turn in to Thrall. Accept the follow-up, speak with Neeru, then return to Thrall for the boss quest. After the bosses and turn-in, speak to Neeru again and report to Thrall.",
        source="https://www.wowhead.com/forever/quest=5728/hidden-enemies"},
}}}
Q.DungeonSteps={
    [5761]={inside={objective=true}},[5723]={inside={objective=true}},[5725]={inside={objective=true}},
    [5722]={inside={objective=true,turnin=true},ru="Найди тело Маура Зловещего Тотема внутри Огненной Пропасти и взаимодействуй с ним.",en="Find Maur Grimtotem's body inside Ragefire Chasm and interact with it."},
    [5724]={inside={accept=true},ru="Возьми у тела Маура задание с сумкой. Затем верни её Рахауро в Громовой Утёс.",en="Accept the satchel quest at Maur's body, then return it to Rahauro in Thunder Bluff."},
    [5728]={inside={objective=true}},
    [5727]={ru="Поговори с Нииру Огненным Клинком возле входа в данж. Выбери реплики о Пылающем Клинке, затем вернись к Траллу.",en="Speak to Neeru next to the instance, choose the Burning Blade dialogue, then return to Thrall."},
}
-- Only these reviewed Horde chains use faction-wide eligibility in the journey
-- adapter; never relax arbitrary race-specific class quests or change provider data.
Q.DungeonFactNotes={}
for _,id in ipairs({5761,5723,5725,5722,5724,5726,5727,5728,5729,5730}) do
    Q.DungeonFactNotes[id]={faction="Horde",raceMask=0,minLevel=9,source=rfc,confidence="published"}
end
Q.DungeonFactNotes[5727].otherRequirements=false -- documented dialogue objective, not an unknown eligibility gate
Q.DungeonFactNotes[5729].preAll={5728}; Q.DungeonFactNotes[5729].preAny={}
Q.DungeonFactNotes[5730].preAll={5729}; Q.DungeonFactNotes[5730].preAny={}

-- It is technically neutral in the provider, but its pickup is in Darnassus.
-- This is an itinerary recommendation, not a fabricated eligibility gate.
Q.DungeonRouteNotes={
    [1198]={pickupFaction="Alliance",npcID=4786,
        source="https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location"},
}

local shaman="https://www.wowhead.com/forever/guide/classes/shaman/elemental/level-20-dps-overview"
Q.ClassMilestones={
    {key="earth",classID=7,faction="Horde",minLevel=4,goals={1518,1521,92468},ids={1516,1517,1518,1519,1520,1521,92466,92467,92468},
        ru="Тотем земли",en="Earth Totem",rewardRU="Тотем земли и заклинание «Тотем каменной кожи».",rewardEN="Earth Totem and Stoneskin Totem.",
        whyRU="Открывает тотемы земли. Важная ранняя цепочка; начинать заново после получения награды не нужно.",whyEN="Unlocks earth totems. Important early progression; no need to repeat after earning it.",
        stepsRU="Испытай себя у учителя своей расы, выпей сапту у священного места, затем принеси кварц учителю.",stepsEN="Pass your racial trainer's trial, drink the sapta at the sacred place, then bring the quartz back.",
        source="https://www.wowhead.com/forever/quest=92468/call-of-earth"},
    {key="fire",classID=7,faction="Horde",minLevel=10,goals={1527},ids={1522,1523,2983,2984,1524,1525,1526,1527},
        -- Replacement sapta is a temporary supply quest, not the totem reward.
        supplies={[1464]={goal=1527,untilCompleted=1526,source="https://www.wowhead.com/forever/quest=1464/fire-sapta"}},
        ru="Тотем огня",en="Fire Totem",rewardRU="Тотем огня; доступ к огненным тотемам, в том числе атакующим.",rewardEN="Fire Totem; access to offensive fire totems.",
        whyRU="Важная цепочка для урона. Стоит пройти после 10-го уровня, если тотем ещё не получен.",whyEN="Important for damage. Worth doing from level 10 if you have not earned the totem.",
        stepsRU="Учитель шаманов направит к Краналу Фиссу в Степи. Затем испытание Тельфа в Дуротаре: реагенты, сапта и святилище огня. В конце верни факел Краналу.",stepsEN="A shaman trainer sends you to Kranal Fiss in the Barrens, then Telf's trial in Durotar: reagents, sapta and the fire shrine. Return the torch to Kranal.",source=shaman},
    {key="water",classID=7,faction="Horde",minLevel=20,goals={96},ids={1528,1529,2985,2986,1530,1534,1535,1536,100,96,220,63},
        ru="Тотем воды",en="Water Totem",rewardRU="Тотем воды и заклинание «Тотем исцеляющего потока».",rewardEN="Water Totem and Healing Stream Totem.",
        whyRU="Важен для поддержки и лечения. Длинная поездка; сначала выучи «Призрачного волка».",whyEN="Useful for healing and support. A long trip; train Ghost Wolf first.",
        stepsRU="С 20-го уровня начни у учителя шаманов. Цепочка проходит через Ислен в Степях и несколько зон; в конце верни ей осколок воды.",stepsEN="Start with a shaman trainer from level 20. The chain visits Islen and several zones; return the water shard to her at the end.",source="https://www.wowhead.com/forever/quest=96/call-of-water"},
}

-- Hunter milestones verified against the installed QuestieDB 1.1.9 Forever.
-- Reviewed one-beast taming trials. Keep both the NPC and supplied rod binding:
-- the client's objective kind/text need not match QuestieDB's NPC group/name.
Q.HunterTaming={
    [6062]={npcID=3099,itemID=15917},[6083]={npcID=3107,itemID=15919},[6082]={npcID=3126,itemID=15920},
    [6061]={npcID=2956,itemID=15914},[6087]={npcID=2959,itemID=15915},[6088]={npcID=2970,itemID=15916},
    [6064]={npcID=1126,itemID=15911},[6084]={npcID=1201,itemID=15913},[6085]={npcID=1196,itemID=15908},
    [6063]={npcID=1998,itemID=15921},[6101]={npcID=2043,itemID=15922},[6102]={npcID=1996,itemID=15923},
    [94792]={npcID=524,itemID=266158},[94863]={npcID=1922,itemID=266253},[94864]={npcID=822,itemID=266254},
    [94978]={npcID=254588,itemID=267272},[94979]={npcID=251707,itemID=267298},[94013]={npcID=250874,itemID=264163},
}
-- Race masks are provider encodings, including Skyborne's two high bits.
-- Keep racial chains separate; accepting one never completes another.
local hunterTraining={
    {key="hunter-durotar",faction="Horde",raceMask=130,goal=6081,
        ru="Приручение зверя — Дуротар",en="Taming the Beast — Durotar",
        ids={6068,6069,6070,6062,6083,6082,6081}},
    {key="hunter-mulgore",faction="Horde",raceMask=32,goal=6089,
        ru="Приручение зверя — Мулгор",en="Taming the Beast — Mulgore",
        ids={6065,6066,6067,6061,6087,6088,6089}},
    {key="hunter-dun-morogh",faction="Alliance",raceMask=4,goal=6086,
        ru="Приручение зверя — Дун Морог",en="Taming the Beast — Dun Morogh",
        ids={6074,6075,6076,6064,6084,6085,6086}},
    {key="hunter-teldrassil",faction="Alliance",raceMask=8,goal=6103,
        ru="Приручение зверя — Тельдрассил",en="Taming the Beast — Teldrassil",
        ids={6071,6072,6073,6721,6722,6063,6101,6102,6103}},
    {key="hunter-elwynn",faction="Alliance",raceMask=4294967373,goal=94793,
        ru="Укрощение зверя — Элвиннский лес",en="Taming the Beast — Elwynn Forest",
        ids={94792,94863,94864,94793}},
    {key="hunter-zephras",raceMask=12884901888,goal=94050,
        ru="Укрощение зверя — Зефрис",en="Taming the Beast — Zephras",
        ids={94978,94979,94013,94050}},
}
for _,row in ipairs(hunterTraining) do
    Q.ClassMilestones[#Q.ClassMilestones+1]={key=row.key,classID=3,faction=row.faction,raceMask=row.raceMask,
        minLevel=10,goals={row.goal},ids=row.ids,ru=row.ru,en=row.en,
        rewardRU="Классовая цепочка приручения и обучения зверя.",rewardEN="The class chain for taming and training a beast.",
        whyRU="Доступна с 10-го уровня. Ветка выбирается по расе и журналу персонажа.",
        whyEN="Available from level 10. Your race and journal determine the branch.",
        stepsRU="Получи хлыст приручения у учителя, выполни его испытания по очереди и вернись за дальнейшим обучением. Точные цели берутся из текущего задания.",
        stepsEN="Receive the taming rod from the trainer, complete each trial in order, and return for further training. Follow the current quest's exact targets.",
        source="QuestieDB 1.1.9 Forever: hunter class quests"}
end
Q.ClassMilestones[#Q.ClassMilestones+1]={key="hunter-otink",classID=3,minLevel=50,goals={8232},ids={8151,8153,8231,8232},
    ru="Талисман охотника — Огтинк",en="The Hunter's Charm — Ogtinc",
    rewardRU="Цепочка «Талисман охотника» → «Рога и копыта» → «Охота на волномета» → «Зеленый дракон».",
    rewardEN="The Hunter's Charm → Courser Antlers → Wavethrashing → The Green Drake.",
    whyRU="Классовая цепочка с 50-го уровня. Следующий шаг определяется по журналу и реальным сдачам.",
    whyEN="A class chain from level 50. The next step follows your journal and actual turn-ins.",
    stepsRU="Следуй поручениям Огтинка в Азшаре. Последний этап требует зуб Морфаза; награду проверь в окне задания.",
    stepsEN="Follow Ogtinc's tasks in Azshara. The final quest requires Morphaz's tooth; check its rewards in the quest window.",
    source="QuestieDB 1.1.9 Forever: quests 8151, 8153, 8231, 8232"}
Q.ClassMilestones[#Q.ClassMilestones+1]={key="hunter-leaf",classID=3,minLevel=60,goals={7632},ids={7632},
    ru="Древний лист",en="The Ancient Leaf",
    rewardRU="Начало отдельной высокоуровневой цепочки охотника.",rewardEN="The beginning of a separate high-level hunter chain.",
    whyRU="С 60-го уровня. Нужен древний окаменелый древесный лист; получение предмета не означает завершение цепочки.",
    whyEN="From level 60. Requires the Ancient Petrified Leaf; acquiring the item does not complete the chain.",
    stepsRU="Начни задание с древнего листа и найди Вартуса Древнего в Оскверненном лесу. Дальнейшие задания отслеживаются отдельно по журналу.",
    stepsEN="Begin the quest from the Ancient Leaf and find Vartrus the Ancient in Felwood. Follow-up quests are tracked separately from the journal.",
    source="QuestieDB 1.1.9 Forever: quest 7632"}

-- Separate rewards and goals: accepting one heart quest does not finish the
-- other. QuestieDB supplies branch prerequisites and coordinates at runtime.
local warlock="https://www.wowhead.com/forever/guide/classes/warlock/affliction/level-20-dps-overview"
Q.ClassMilestones[#Q.ClassMilestones+1]={key="succubus",classID=9,faction="Horde",minLevel=20,
    branches={[1474]={ruRU="Подгород",enUS="Undercity",quests={1476,1474}},
        [1513]={ruRU="Оргриммар",enUS="Orgrimmar",quests={1508,1509,1510,1511,1515,1512,1513}}},
    goals={1474,1513},ids={1472,1476,1474,1507,1508,1509,1510,1511,1515,1512,1513},
    ru="Призыв суккуба",en="Summon Succubus",rewardRU="Заклинание призыва суккуба.",rewardEN="Summon Succubus spell.",
    whyRU="Открывает ещё одного демона для боя.",whyEN="Unlocks another combat demon.",
    stepsRU="Ветка Подгорода: «Чистые сердца», затем «Оковы». Ветка Оргриммара проходит через Дограна. Следующий шаг выбирается по твоему журналу.",
    stepsEN="Undercity: Hearts of the Pure → The Binding. Orgrimmar follows Dogran's chain. Your journal determines the next step.",source=warlock}
Q.ClassMilestones[#Q.ClassMilestones+1]={key="incubus",classID=9,faction="Horde",minLevel=20,
    branches={[65597]={ruRU="Подгород",enUS="Undercity",quests={65593,65597}},
        [65604]={ruRU="Оргриммар",enUS="Orgrimmar",quests={65601,65610,65604}}},
    goals={65597,65604},ids={1472,65593,65597,1507,65601,65610,65604},
    ru="Призыв инкуба",en="Summon Incubus",rewardRU="Заклинание призыва инкуба.",rewardEN="Summon Incubus spell.",
    whyRU="Другой облик демона; у него отдельная цепочка получения.",whyEN="Another demon appearance with its own quest chain.",
    stepsRU="Ветка Подгорода: «Сердца влюбленных», затем «Связывание». В Оргриммаре — отдельная ветка. Оба задания на сердца можно отслеживать отдельно.",
    stepsEN="Undercity: Hearts of the Lovers → The Binding. Orgrimmar has a separate branch. Both heart quests can be tracked independently.",source=warlock}

-- Original, stage-scoped instructions. Coordinates stay in the provider/client;
-- these landmarks explain the task without granting eligibility or completion.
Q.ClassMilestones[#Q.ClassMilestones+1]={key="soranruk",classID=9,minLevel=20,goals={1740},ids={1740},
    branches={[1740]={ruRU="Два подземелья",enUS="Two dungeons",quests={1740}}},
    ru="Шар Соран'рука",en="The Orb of Soran'ruk",rewardRU="На выбор: сфера Соран'рука или посох Соран'рука.",
    rewardEN="Choose the Orb of Soran'ruk or the Staff of Soran'ruk.",
    whyRU="Классовое задание на снаряжение. Удобно совместить с групповыми походами в оба подземелья.",
    whyEN="A class equipment quest. Combine it with group runs of both dungeons.",
    stepsRU="Возьми задание у Доана Кархана в Степях. В Непроглядной Пучине собери 3 обычных фрагмента, в Крепости Тёмного Клыка — 1 большой. Порядок свободный; после обоих подземелий вернись к Доану. Одного похода недостаточно.",
    stepsEN="Accept from Doan Karhan in the Barrens. Collect 3 fragments in Blackfathom Deeps and 1 large fragment in Shadowfang Keep, in either order. Return to Doan after both dungeons; one run is not enough.",
    source="https://www.wowhead.com/forever/quest=1740/the-orb-of-soranruk"}
Q.QuestInstructions={
    [1740]={finisher=6247,source="https://www.wowhead.com/forever/quest=1740/the-orb-of-soranruk",
        dungeons={{itemID=6914,key="bfd"},{itemID=6915,key="sfk"}},targets={[3]={
            [6914]={npcID=4809,exactName=true,aliases={"Фрагмент Соран'рука","Soran'ruk Fragment"},text={
                ruRU="В Непроглядной Пучине убивай служителей из культа Сумеречного Молота и обыскивай тела, пока не соберёшь 3 фрагмента Соран'рука. Ищи их в храмовой части подземелья, ближе к Келрису.",
                enUS="In Blackfathom Deeps, kill Twilight Acolytes and loot their bodies until you have 3 Soran'ruk Fragments. Look in the temple section near Kelris."}},
            [6915]={npcID=3855,exactName=true,aliases={"Большой фрагмент Соран'рука","Large Soran'ruk Fragment"},text={
                ruRU="В Крепости Тёмного Клыка убивай противников «Темный дух из крепости Темного Клыка» (Shadowfang Darksoul) и обыскивай тела, пока не получишь 1 большой фрагмент. После тюрьмы пройди через двор и поднимись по пандусу в здание.",
                enUS="In Shadowfang Keep, kill Shadowfang Darksouls and loot their bodies for 1 Large Soran'ruk Fragment. Continue past the prison, through the courtyard and up the ramp into the building."}},
        }}},
    [1476]={source="https://www.wowhead.com/forever/quest=1476/hearts-of-the-pure",targets={[3]={
        [6312]={npcID=5682,text={
            ruRU="Убей Далина Искусника у Стены Седогрива на юге Серебряного бора и забери сердце с тела.",
            enUS="Kill Dalin Forgewright at the Greymane Wall in southern Silverpine Forest and loot his heart."}},
        [6313]={npcID=5683,aliases={"Сердце Кормы","Corma's Heart"},text={
            ruRU="Убей Корму Виллард в Болотине, у южного конца моста Тандола, и забери сердце с тела. В старой базе имя — Комер.",
            enUS="Kill Corma Villard in the Wetlands at the southern end of Thandol Span and loot her heart. Older data calls this NPC Comar."}},
    }}},
    [65593]={source="https://www.wowhead.com/forever/quest=65593/hearts-of-the-lovers",targets={[3]={
        [190179]={npcID=185333,text={
            ruRU="Убей Авелину Лилли в Янтарной Мельнице, Серебряный бор, и забери её сердце с тела. Ищи в небольшом доме к югу от замка, наверху.",
            enUS="Kill Avelina Lilly in Ambermill, Silverpine Forest, and loot her heart. Look upstairs in the small house south of the castle."}},
        [190180]={npcID=185334,text={
            ruRU="Убей Исаака Пирсона в Кабестане, Степи, и забери его сердце с тела.",
            enUS="Kill Isaac Pearson in Ratchet, the Barrens, and loot his heart."}},
    }}},
    [1509]={source="https://www.wowhead.com/forever/quest=1509/news-of-dogran",finisher=3464,text={
        ruRU="Поговори с Газрогом в Перекрёстке, Степи, и сдай «Вести о Догране». Продолжение с таким же названием отправит к Кен'зигле.",
        enUS="Speak to Gazrog at the Crossroads in the Barrens and turn in News of Dogran. Its same-named follow-up sends you to Ken'zigla."}},
    [1510]={source="https://www.wowhead.com/forever/quest=1510/news-of-dogran",finisher=4197,text={
        ruRU="Поговори с Кен'зиглой в Малака'джине, Когтистые горы, и сдай квест. Из Перекрёстка иди по западной дороге; после границы зоны поднимись по тропе слева к лагерю.",
        enUS="Speak to Ken'zigla in Malaka'jin, Stonetalon Mountains, and turn in the quest. Take the west road from the Crossroads, then the uphill path on the left after the zone boundary."}},
}
Q.QuestInstructions[65593].landmarkSource="https://www.wowhead.com/forever/npc=185333/avelina-lilly"

-- Scope of the two-capital compatibility rule in Journeys. It additionally
-- requires this character's completion of BOTH introductions (1472 and 1507).
Q.ClassBranchStarts={}
for _,id in ipairs({1472,1476,1474,65593,65597}) do Q.ClassBranchStarts[id]=1472 end
for _,id in ipairs({1507,1508,1509,1510,1511,1515,1512,1513,65601,65610,65604}) do Q.ClassBranchStarts[id]=1507 end

-- Delivery steps can remain 'objective' in the client until the NPC dialog.
-- A reviewed recipient supplies navigation without changing the ready flag.
Q.QuestInstructions[1509].delivery=true
Q.QuestInstructions[1510].delivery=true
Q.QuestInstructions[1511]={delivery=true,finisher=5911,
    source="https://www.wowhead.com/forever/quest=1511/kenziglas-draught",text={
        ruRU="Отнеси зелье Кен'зиглы рубаке Логмару в лагерь Таурахо, Степи. Из Перекрёстка иди по дороге на юг. Поговори с Логмаром и сдай задание.",
        enUS="Bring Ken'zigla's Draught to Grunt Logmar at Camp Taurajo in the Barrens. Follow the road south from the Crossroads, speak to Logmar and turn in the quest."}}
Q.QuestInstructions[1515]={delivery=true,finisher=5908,
    source="https://www.wowhead.com/forever/quest=1515/dograns-captivity",text={
        ruRU="Отнеси зелье Кен'зиглы Дограну в Степях. Он лежит в лагере иглогривых к северу от Таурахо. Доберись до него, поговори и сдай задание.",
        enUS="Bring Ken'zigla's Draught to Dogran in the Barrens. He lies in the quilboar camp north of Taurajo. Reach him, speak to him and turn in the quest."}}
Q.QuestInstructions[1512]={delivery=true,finisher=5875,
    source="https://www.wowhead.com/forever/quest=1512/loves-gift",text={
        ruRU="Отнеси испачканную грязью подвеску Ган'рулу Кровавому Глазу в Расселину Теней, Оргриммар. Сдай «Дар любви» и возьми следующий этап призыва.",
        enUS="Bring the Dirt-caked Pendant to Gan'rul Bloodeye in the Cleft of Shadow, Orgrimmar. Turn in Love's Gift and accept the summoning trial."}}
Q.QuestInstructions[1474]={finisher=5675,ritual={npcID=5677,mapID=1458},
    source="https://www.wowhead.com/forever/quest=1474/the-binding",text={
        ruRU="В Подгороде встань в круг призыва у Карендина Халгара. Используй «Чистые сердца» из сумки и победи призванного суккуба. Затем вернись к Карендину и сдай задание.",
        enUS="In Undercity, stand in the summoning circle by Carendin Halgar. Use the Pure Hearts from your bags and defeat the summoned succubus. Return to Carendin to turn in the quest."}}
Q.QuestInstructions[1513]={finisher=5875,ritual={npcID=5677,mapID=1454},
    source="https://www.wowhead.com/forever/quest=1513/the-binding",text={
        ruRU="В Оргриммаре зайди в палатку Нииру Огненного Клинка у входа в Огненную Пропасть. Встань в круг призыва, используй подвеску Дограна из сумки и победи суккуба. Затем сдай задание Ган'рулу Кровавому Глазу.",
        enUS="In Orgrimmar, enter Neeru Fireblade's tent near Ragefire Chasm. Stand in the summoning circle, use Dogran's Pendant from your bags and defeat the succubus. Turn in to Gan'rul Bloodeye."}}
Q.QuestInstructions[65597]={finisher=5675,ritual={npcID=185335,mapID=1458,providedItem=190181},
    source="https://www.wowhead.com/forever/quest=65597/the-binding",text={
        ruRU="В Подгороде спустись к кругу призыва у Карендина Халгара. Используй «Сердца влюблённых» из сумки и победи призванного инкуба. Затем вернись к Карендину и сдай задание.",
        enUS="In Undercity, go down to the summoning circle by Carendin Halgar. Use the Lovers' Hearts from your bags and defeat the summoned incubus. Return to Carendin to turn in the quest."}}
