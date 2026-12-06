local _,Q=...
-- Horde air/weapon journey, reviewed 2026-11-10 for Forever 1.60.1.
-- Original summaries. Wowhead's series/objectives + QuestieDB 1.0.11 locations; compatibility also checked with 1.0.13;
-- old Bath'rah completion prose is inconsistent with the Horde hand-offs.
-- These are published directions, not recorded in-game verification.
local base="https://www.wowhead.com/forever/"
local patch="https://us.forums.blizzard.com/en/wow/t/wow-forever-beta-development-notes-%E2%80%93-updated-november-2/2360696/5"
local function words(ru,en) return {ru=ru,en=en} end
local function point(map,x,y,npc)
    return {mapID=map,x=x/100,y=y/100,entity=npc and "Npc",entityID=npc,
        confidence="transferred",source=npc and (base.."npc="..npc) or "QuestieDB 1.0.11"}
end
local prate=point(1441,53.54,42.65,5905)
local rau=point(1441,46.14,51.71,4722)
local bathrah=point(1416,80.50,66.92,6176)
local prateText=words("Пратта Заклинательница Туч — Тысяча Игл, 53.5, 42.6. Подъём по тропе около 54, 44, мимо лагеря Галак; ищи факел на уступе.",
    "Prate Cloudseer — Thousand Needles 53.5, 42.6. Take the path near 54, 44 past the Galak camp; look for a torch on the ledge.")
local rauText=words("Рау Скальный Бегун — Застава Вольного Ветра, Тысяча Игл, 46.1, 51.7. Поднимись на заставу на лифте.",
    "Rau Cliffrunner — Freewind Post, Thousand Needles 46.1, 51.7. Take the lift up to the post.")
local function stage(id,ru,en,previous,pickup,finish,where,work,turnin)
    local url=base.."quest="..id
    Q.DungeonFactNotes[id]={classMask=64,faction="Horde",minLevel=30,preAll=previous and {previous} or {},preAny={},
        source=url,confidence="published"}
    Q.DungeonSteps[id]={classGuide=true,ruName=ru,enName=en,
        instructions={accept=where,objective=work,turnin=turnin},
        points={accept=pickup and {pickup},turnin=finish and {finish}},
        textOnly={objective=true},source=url}
end
local airWork=words("Найди Пратту: Тысяча Игл, 53.5, 42.6; тропа наверх начинается около 54, 44. Поговори с ней и сдай «Зов воздуха». Бой для получения тотема не нужен.",
    "Find Prate in Thousand Needles 53.5, 42.6; the uphill path starts near 54, 44. Speak to her and turn in Call of Air. No fight is required for the totem.")
stage(1531,"Зов воздуха","Call of Air",nil,point(1454,37.96,37.73,5892),prate,
    words("С 30-го уровня возьми «Зов воздуха» у Огнира хранителя Огня: Оргриммар, Долина Мудрости, 38.0, 37.7. Вариант из Громового Утёса заменяет его.",
        "At level 30 take Call of Air from Searn Firewarder: Orgrimmar, Valley of Wisdom 38.0, 37.7. The Thunder Bluff version is an alternative."),airWork,prateText)
stage(1532,"Зов воздуха","Call of Air",nil,point(1456,25.16,20.51,5906),prate,
    words("С 30-го уровня возьми «Зов воздуха» у Ксаварика (Xanis Flameweaver): Громовой Утёс, Возвышенность Духов, 25.2, 20.5. Вариант из Оргриммара заменяет его.",
        "At level 30 take Call of Air from Xanis Flameweaver: Thunder Bluff, Spirit Rise 25.2, 20.5. The Orgrimmar version is an alternative."),airWork,prateText)
for _,id in ipairs({1531,1532}) do
    Q.DungeonSteps[id].points.objective={prate}
    Q.DungeonSteps[id].textOnly.objective=nil
end
local airOverviewRU="Возьми один вариант «Зова воздуха» у учителя: Оргриммар 38.0, 37.7 или Громовой Утёс 25.2, 20.5. Через юг Степей и Великий подъём доберись в Тысячу Игл. Пратта — 53.5, 42.6, тропа около 54, 44. Сдай квест, получи тотем воздуха и проверь у неё Elemental Aid. Для оружия выбери карточку «Тотем воздуха → оружие бури». «Оружие неистовства ветра» — отдельное заклинание учителя, а не эта награда."
local airOverviewEN="Take either trainer version: Orgrimmar 38.0, 37.7 or Thunder Bluff 25.2, 20.5. Travel through the southern Barrens and the Great Lift to Thousand Needles. Prate is at 53.5, 42.6; path near 54, 44. Turn in for the Air Totem and check Elemental Aid. Select Air Totem → Tempest weapons to follow the weapon chain. Windfury Weapon is a separate trainer spell."
Q.ClassMilestones[#Q.ClassMilestones+1]={key="air",classID=7,faction="Horde",minLevel=30,
    goals={1531,1532},ids={1531,1532},ru="Тотем воздуха",en="Air Totem",
    rewardRU="Тотем воздуха — предмет для воздушных тотемов; сами заклинания изучаются у учителя.",
    rewardEN="Air Totem reagent; learn the individual totem spells from a trainer.",
    whyRU="Открывает использование воздушных тотемов и начало оружейной цепочки.",whyEN="Enables air totems and starts the weapon journey.",
    stepsRU=airOverviewRU,stepsEN=airOverviewEN,source=base.."quest=1531",reviewed="10.11.2026 · Forever 1.60.1 · QuestieDB 1.0.11 / 1.0.13"}

stage(79360,"Помощь стихий (Elemental Aid)","Elemental Aid",nil,prate,rau,
    words("После «Зова воздуха» возьми Elemental Aid у Пратты, Тысяча Игл 53.5, 42.6. У Рау на заставе также указан вариант выдачи; ориентируйся на доступное задание.",
        "After Call of Air take Elemental Aid from Prate, Thousand Needles 53.5, 42.6. Rau is also listed as a starter; use the quest actually offered."),
    words("С группой пройди Лабиринты Иглошкурых (Razorfen Kraul, RFK). У финальной Чарлги Остробок возьми Tattered Note. Проверь записку в своём журнале и отнеси Рау, Тысяча Игл 46.1, 51.7. Это RFK, не Курганы Иглошкурых (RFD).",
        "Run Razorfen Kraul (RFK) with a group. Loot Tattered Note from the final boss Charlga Razorflank. Check your own objective and return to Rau, Thousand Needles 46.1, 51.7. This is RFK, not Razorfen Downs."),rauText)
Q.DungeonFactNotes[79360].preAny={1531,1532,96136}
Q.DungeonSteps[79360].objectiveDungeon={key="rfk",itemID=274463}
Q.DungeonSteps[79360].inside={objective=true}
Q.DungeonSteps[79360].briefObjective=words("Победите Чарлгу Остробок и лично забери Tattered Note из её добычи. Это шаманская записка, не «Маленький свиток» для «Нечестивого союза».",
    "Defeat Charlga Razorflank and personally loot Tattered Note. This is the shaman note, not Small Scroll for An Unholy Alliance.")
Q.QuestInstructions[79360]={source=base.."quest=79360",targets={[3]={
    [274463]={exactName=true,aliases={"Tattered Note"}},
}}}
stage(79364,"Взгляд в небо (Eyes on the Sky)","Eyes on the Sky",79360,rau,prate,
    words("Сдай записку Рау на Заставе Вольного Ветра (46.1, 51.7) и возьми Eyes on the Sky.",
        "Turn in the note to Rau at Freewind Post (46.1, 51.7) and accept Eyes on the Sky."),
    words("Вернись к Пратте, Тысяча Игл 53.5, 42.6. Сдай Eyes on the Sky и возьми Storm, Earth, and Fire.",
        "Return to Prate, Thousand Needles 53.5, 42.6. Turn in Eyes on the Sky and take Storm, Earth, and Fire."),prateText)
Q.DungeonSteps[79364].points.objective={prate}
stage(79361,"Буря, земля и огонь (Storm, Earth, and Fire)","Storm, Earth, and Fire",79364,prate,prate,prateText,
    words("Возьми квест и книгу The Walks of Shaman. Собери по 5 Twisted Water/Earth/Fire/Air Totem — всего 20. Зоны можно посещать в любом порядке; завершённый тип пропускается по журналу. Верни все тотемы Пратте.",
        "Accept the quest and The Walks of Shaman. Collect 5 each of the Twisted Water/Earth/Fire/Air Totems, 20 total. Visit zones in any order; completed types are skipped using your journal. Return them to Prate."),prateText)
local farms={
    {id=274046,name="Twisted Water Totem",point=point(1445,58.3,16.1,4362),
        text=words("Вода: 5 Twisted Water Totem с мурлоков Болотного Плавника (Mirefin) на северо-восточном берегу Пылевых топей. Начни около 58.3, 16.1 и двигайся вдоль берега. Ориентир лагеря, не единственный моб.",
            "Water: 5 Twisted Water Totems from Mirefin murlocs on the northeast Dustwallow Marsh shore. Start around 58.3, 16.1 and follow the coast; this is a camp landmark.")},
    {id=274045,name="Twisted Earth Totem",point=point(1435,60.4,22.4,761),
        text=words("Земля: 5 Twisted Earth Totem с племени Заблудших (Lost Ones), Болото Печали, район Прибежища Заблудших 60.4, 22.4. Подходят несколько видов мобов, не только ясновидцы.",
            "Earth: 5 Twisted Earth Totems from Lost Ones in the Swamp of Sorrows, Fallow Sanctuary area 60.4, 22.4. Several Lost One types can drop them, not just seers.")},
    {id=274044,name="Twisted Fire Totem",point=point(1418,49.7,66.5,2894),
        text=words("Огонь: 5 Twisted Fire Totem. Трогги Каменного Свода в Бесплодных землях около 49.7, 66.5; подходят шаманы и костегрызы. После правок 8 октября тотемы также падают с огров Dustbelcher: можно сменить лагерь при конкуренции.",
            "Fire: 5 Twisted Fire Totems. Stonevault shamans and bonesnappers in the Badlands around 49.7, 66.5. Since October 8, Dustbelcher ogres also drop them: use another camp if crowded.")},
    {id=274047,name="Twisted Air Totem",point=point(1443,29.5,60.6,4657),
        text=words("Воздух: 5 Twisted Air Totem с кентавров Мародин (Maraudine), Пустоши, Долина Копий около 29.5, 60.6. Это Мародин, не Колкар; подходят разные кентавры этого племени.",
            "Air: 5 Twisted Air Totems from Maraudine centaurs in Desolace, Valley of Spears around 29.5, 60.6. These are Maraudine, not Kolkar; several tribe members can drop them.")},
}
Q.DungeonSteps[79361].farmItems=farms
Q.QuestInstructions[79361]={source=base.."quest=79361",targets={[3]={}}}
for _,farm in ipairs(farms) do
    Q.QuestInstructions[79361].targets[3][farm.id]={exactName=true,aliases={farm.name}}
end
stage(79366,"Услышь мой зов (Heed My Call)","Heed My Call",79361,prate,rau,
    words("После сдачи 20 тотемов возьми у Пратты Heed My Call и проверь Corrupted Totems в сумке. Если продолжение предлагает Рау, возьми его на заставе 46.1, 51.7.",
        "After handing in all 20 totems take Heed My Call from Prate and check your bags for Corrupted Totems. If Rau offers the continuation, pick it up at Freewind Post 46.1, 51.7."),
    words("Собери группу: ритуал включает волны элементалей и элитного врага примерно 40-го уровня. Иди к паровым источникам к северо-западу от Заставы Вольного Ветра. Метка около 36.2, 37.3 указывает район, а не точный центр круга. Найди круг призыва, восстанови здоровье/ману и используй Corrupted Totems из сумки. Переживи волны, убей Ravaging Tempest и лично подбери Eye of the Tempest. Не уводи бой далеко от круга. Затем вернись к Рау 46.1, 51.7.",
        "Bring a group: the ritual has elemental waves and an elite enemy around level 40. Go to the steam pools northwest of Freewind Post. The pin near 36.2, 37.3 marks the area, not the exact circle. Find the summoning circle, recover health/mana and use Corrupted Totems from your bags. Defeat the waves and Ravaging Tempest; personally loot Eye of the Tempest. Stay near the circle, then return to Rau 46.1, 51.7."),rauText)
Q.DungeonSteps[79366].points.objective={point(1441,36.15,37.32,216474)}
Q.DungeonSteps[79366].lootReturnItem=212792
Q.DungeonSteps[79366].providedItem=268582
Q.QuestInstructions[79366]={source=base.."quest=79366",targets={[3]={
    [212792]={exactName=true,aliases={"Eye of the Tempest"}},
}}}
stage(79442,"Оружие бури (The Tempest's Weapons)","The Tempest's Weapons",79366,rau,bathrah,
    words("Сдай Heed My Call Рау и возьми The Tempest's Weapons. Убедись, что Eye of the Tempest у тебя, прежде чем отправляться в Восточные королевства.",
        "Turn in Heed My Call to Rau and take The Tempest's Weapons. Check that you have the Eye before leaving for the Eastern Kingdoms."),
    words("Отнеси Eye of the Tempest Бат'ре Ветростражу: Альтеракские горы 80.5, 66.9, у реки к северу от Мельницы Таррен. Из Калимдора доберись в Подгород, затем через Серебряный бор и Хилсбрад к Мельнице Таррен. Дальше на север вдоль реки. ShortestPathForever подберёт путь с учётом известных перелётов.",
        "Deliver the Eye to Bath'rah the Windwatcher: Alterac Mountains 80.5, 66.9, beside the river north of Tarren Mill. From Kalimdor travel to Undercity, then through Silverpine and Hillsbrad to Tarren Mill and north along the river. ShortestPathForever can route using known flights."),
    words("Сдай Бат'ре Eye of the Tempest и выбери оружие по характеристикам в окне награды. Rage of the Storm — ближний бой; Lightning's Grasp — заклинания; Tidebringer's Claw — лечение. Награду выбираешь ты.",
        "Give Bath'rah the Eye and compare the reward tooltips. Rage of the Storm is for melee, Lightning's Grasp for casting, Tidebringer's Claw for healing. Choose the reward yourself."))
Q.DungeonSteps[79442].points.objective={bathrah}

local guideRU={airOverviewRU,
    "1. Elemental Aid (#79360): возьми у Пратты. RFK — Лабиринты Иглошкурых, вход на юге Степей 42.9, 90.2. Пройди с группой до Чарлги Остробок, забери Tattered Note и сдай Рау на Заставе Вольного Ветра 46.1, 51.7.",
    "2. Eyes on the Sky (#79364): возьми у Рау, вернись к Пратте 53.5, 42.6 и получи Storm, Earth, and Fire (#79361). Книга The Walks of Shaman — подсказка; просто прочитать её недостаточно.",
    "3. Собери по 5 каждого вида тотемов. Удобный порядок зависит от твоих перелётов и положения; аддон ведёт к ещё не выполненному типу. На 30-м многие противники значительно сильнее — можно проходить с группой или позднее."}
local guideEN={airOverviewEN,
    "1. Elemental Aid (#79360): take it from Prate. RFK entrance is in the southern Barrens 42.9, 90.2. Run to Charlga Razorflank with a group, loot Tattered Note, turn in to Rau at Freewind Post 46.1, 51.7.",
    "2. Eyes on the Sky (#79364): take it from Rau and return to Prate 53.5, 42.6 for Storm, Earth, and Fire (#79361). The Walks of Shaman is a hint book; reading it alone does not complete the collection.",
    "3. Collect 5 of each totem. The best zone order depends on your flights and position; the addon picks an unfinished type. Many enemies outlevel a level-30 character: group up or return later."}
for _,farm in ipairs(farms) do guideRU[#guideRU+1]=farm.text.ru;guideEN[#guideEN+1]=farm.text.en end
guideRU[#guideRU+1]="4. Верни 20 тотемов Пратте и возьми Heed My Call (#79366). "..Q.DungeonSteps[79366].instructions.objective.ru
guideEN[#guideEN+1]="4. Return all 20 totems to Prate and take Heed My Call (#79366). "..Q.DungeonSteps[79366].instructions.objective.en
guideRU[#guideRU+1]="5. У Рау возьми The Tempest's Weapons (#79442). "..Q.DungeonSteps[79442].instructions.objective.ru.." "..Q.DungeonSteps[79442].instructions.turnin.ru
guideEN[#guideEN+1]="5. Take The Tempest's Weapons (#79442) from Rau. "..Q.DungeonSteps[79442].instructions.objective.en.." "..Q.DungeonSteps[79442].instructions.turnin.en
guideRU[#guideRU+1]="Если застрял: проверь текущий квест в журнале, предмет призыва и его перезарядку (до 10 минут). После неудачи восстановись и повтори у круга. У каждого шамана должен быть собственный Eye; с 8 октября он доступен нескольким участникам. При пропаже предмета сначала поговори с квестодателем. With Wind Beneath Your Wings (#79365) отсутствует в QuestieDB 1.0.11 и не включён в обязательный маршрут. Если он действительно есть в твоём журнале, выполни его указания."
guideEN[#guideEN+1]="If stuck: check your active quest, summoning item and its cooldown (up to 10 minutes). Recover after a failed attempt and retry at the circle. Each shaman needs their own Eye; it has been multi-drop since October 8. If an item is missing, speak to the quest giver first. With Wind Beneath Your Wings (#79365) is absent from QuestieDB 1.0.11 and is not required by this route; follow it if it actually appears in your log."
guideRU[#guideRU+1]="Версия и точность: Орда, Forever 1.60.1; сверено 10.11.2026 с QuestieDB 1.0.11 / 1.0.13 и Wowhead Forever. Координаты — ориентиры из базы, на персонаже пока не проверены. Часть текстов Wowhead содержит старые реплики Бат'ры и Rune of the Storm: актуальные получатель, условия и награды в игре имеют приоритет. Русские названия новых этапов здесь пояснительные, английские названия и ID оставлены для сверки. «Подробнее» позволяет скопировать ссылки."
guideEN[#guideEN+1]="Version and accuracy: Horde, Forever 1.60.1; reviewed November 10, 2026 against QuestieDB 1.0.11 / 1.0.13 and Wowhead Forever. Coordinates are database landmarks, not tested on a character. Some Wowhead text retains old Bath'rah dialogue and Rune of the Storm references: the live recipient, requirements and rewards take precedence. New Russian titles are explanatory; English names and IDs identify the quests. Details lets you copy source links."
Q.ClassMilestones[#Q.ClassMilestones+1]={key="tempest",classID=7,faction="Horde",minLevel=30,
    goals={79442},ids={79360,79364,79361,79366,79442},continueFrom={79360,79364,79361,79366},
    ru="Тотем воздуха → оружие бури",en="Air Totem → Tempest weapons",
    rewardRU="Тотем воздуха в начале; в финале выбор оружия. Сверь характеристики в игре перед выбором.",
    rewardEN="Air Totem first, a weapon choice at the end. Compare live reward tooltips before choosing.",
    whyRU="Полный путь от учителя до оружия: начало с 30-го, данж и элитный ритуал проходи с группой.",
    whyEN="The complete trainer-to-weapon journey, starting at 30; bring a group for the dungeon and elite ritual.",
    stepsRU=table.concat(guideRU,"\n\n"),stepsEN=table.concat(guideEN,"\n\n"),
    reviewed="10.11.2026 · Forever 1.60.1 · QuestieDB 1.0.11 / 1.0.13",
    source=table.concat({base.."quest=1531",base.."quest=1532",base.."quest=79360",base.."quest=79364",base.."quest=79361",base.."quest=79366",base.."quest=79442",patch,
        "https://ahledger.com/wow-forever/quests/79360-elemental-aid"},"\n")}

-- Level-50 journey preview. Membership describes the whole adventure; it never
-- supplies completion or replaces the provider's prerequisites/quest locations.
local masteryStages={
    {ids={8410,8411},ru="Покорение стихий",en="Elemental Mastery",
        where=words("Стихии → Бат'ра Ветростраж, Альтеракские горы 80.5, 66.9.",
            "Elemental reagents → Bath'rah the Windwatcher, Alterac Mountains 80.5, 66.9."),
        work=words("Собери по 1 первородному воздуху, огню, земле и воде. Это обычные материалы: можно взять из банка или купить на аукционе. Фарм — один из вариантов, поездка в Фералас не обязательна. Все четыре стихии можно добыть у кругов связывания в Нагорье Арати.",
            "Collect 1 each of Elemental Air, Fire, Earth and Water. These are tradeable materials: use your bank or the auction house. Farming is optional; Feralas is not required. All four can be farmed at Arathi Highlands' binding circles."),
        finish=words("Отнеси все 4 образца Бат'ре: от Мельницы Таррен иди на север вдоль реки. После сдачи возьми «Тотем духов». Вариант задания у самого Бат'ры заменяет вводное задание учителя; два раза собирать стихии не нужно.",
            "Deliver all 4 samples to Bath'rah: follow the river north from Tarren Mill. Take Spirit Totem after turning in. Bath'rah's starting variant replaces the trainer's quest; do not collect the reagents twice.")},
    {ids={8412},ru="Тотем духов",en="Spirit Totem",
        where=words("Бат'ра → Западные Чумные земли → обратно к Бат'ре.",
            "Bath'rah → Western Plaguelands → Bath'rah."),
        work=words("Прими задание и добудь 8 воспалённых паучьих глаз и 8 толстых чёрных когтей. Убивай пауков и медведей в западной части Чумных земель, за Бастионом; падальщики могут дать оба вида предметов. Добыча выпадает не с каждого моба.",
            "Accept the quest, then loot 8 Bloodshot Spider Eyes and 8 Thick Black Claws. Kill spiders and bears in western Western Plaguelands, beyond the Bulwark; carrion birds can drop both materials. Drops are not guaranteed."),
        finish=words("Верни 16 предметов Бат'ре, Альтеракские горы 80.5, 66.9. Возьми «Вуду» ДО похода в Храм. «Тотем духов» — название этапа, а награды за снаряжение будут в финале.",
            "Return all 16 materials to Bath'rah, Alterac Mountains 80.5, 66.9. Accept Da Voodoo BEFORE the Temple run. Spirit Totem is a quest stage; the equipment rewards come at the end.")},
    {ids={8413},ru="Вуду",en="Da Voodoo",
        where=words("Затонувший храм, Болото Печали → Бат'ра в Альтеракских горах.",
            "Sunken Temple, Swamp of Sorrows → Bath'rah in Alterac Mountains."),
        work=words("С группой пройдите шесть именных троллей на верхних балконах. Янтарные перья: Гашер и Зул'Лор; синие: Хукку и Миджан; зелёные: Золо и Лоро. Лично обыщи каждого: нужно по 2 пера каждого цвета, всего 6. Перед уходом проверь три счётчика в журнале.",
            "With a party, defeat the six named trolls on the upper balconies. Amber feathers: Gasher and Zul'Lor; blue: Hukku and Mijan; green: Zolo and Loro. Personally loot each boss: 2 of each colour, 6 total. Check all three journal counters before leaving."),
        finish=words("Вернись к Бат'ре 80.5, 66.9 и сдай «Вуду». Это последний квест цепочки. В Forever выдаются все три предмета награды.",
            "Return to Bath'rah at 80.5, 66.9 and turn in Da Voodoo. This ends the chain. Forever awards all three reward items.")},
}
local masteryRewardRU="Все 3 предмета: Влюбленный водный дух (аксессуар на ману), Азуритовые боевые перчатки и Зверопосох."
masteryStages[1].brief=words("Купи или добудь 4 стихии. Сдай Бат'ре: Альтеракские горы, 80.5, 66.9.","Buy or gather 4 reagents. Deliver to Bath'rah: Alterac Mountains, 80.5, 66.9.")
masteryStages[2].brief=words("Добудь глаза и когти в Западных Чумных землях. Вернись к Бат'ре.","Loot eyes and claws in Western Plaguelands. Return to Bath'rah.")
masteryStages[3].brief=words("Затонувший храм, Болото Печали: перья с 6 троллей верхних балконов.","Sunken Temple, Swamp of Sorrows: feathers from the 6 upper-balcony trolls.")
masteryStages[1].materials={
    {id=7069,count=1,buyable=true,ru="Первородный воздух",en="Elemental Air",icon="Spell_Nature_EarthBind"},
    {id=7068,count=1,buyable=true,ru="Первородный огонь",en="Elemental Fire",icon="Spell_Fire_Fire"},
    {id=7067,count=1,buyable=true,ru="Первородная земля",en="Elemental Earth",icon="INV_Stone_05"},
    {id=7070,count=1,buyable=true,ru="Первородная вода",en="Elemental Water",icon="INV_Potion_03"},
}
masteryStages[2].materials={
    {id=20610,count=8,ru="Воспаленный паучий глаз",en="Bloodshot Spider Eye",icon="INV_Misc_Eye_01",from=words("Пауки и падальщики","Spiders and carrion birds")},
    {id=20611,count=8,ru="Толстый черный коготь",en="Thick Black Claw",icon="INV_Misc_MonsterClaw_02",from=words("Медведи и падальщики","Bears and carrion birds")},
}
masteryStages[3].materials={
    {id=20606,count=2,ru="Янтарное перо вуду",en="Amber Voodoo Feather",icon="INV_Feather_01",from=words("Гашер, Зул'Лор","Gasher, Zul'Lor")},
    {id=20607,count=2,ru="Синее вудуистское перо",en="Blue Voodoo Feather",icon="INV_Feather_03",from=words("Хукку, Миджан","Hukku, Mijan")},
    {id=20608,count=2,ru="Зеленое вудуистское перо",en="Green Voodoo Feather",icon="INV_Feather_06",from=words("Золо, Лоро","Zolo, Loro")},
}
local masteryRewardEN="All 3 items: Enamored Water Spirit (mana trinket), Azurite Fists and Wildstaff."
local masteryRewards=words(
    "Влюбленный водный дух: +4 маны за 5 сек. постоянно; использование — тотем на 24 сек., по 33 маны каждые 2 сек. участникам группы в пределах 30 м; перезарядка 10 мин. Это дополнительное восстановление, а не бесконечная мана.\n\nАзуритовые боевые перчатки: кольчуга; +1% критического удара, +6 ловкости, +7 выносливости, +7 интеллекта, +6 духа.\n\nЗверопосох: двуручный посох, 33.6 урона/сек.; +10 силы, выносливости и интеллекта; +1% попадания и крита; до +60 урона и лечения заклинаний. Для Enhancement сравни его с текущим оружием.\n\nХарактеристики сверены с Forever; перед экипировкой сравни подсказки предметов в клиенте.",
    "Enamored Water Spirit: passive 4 mana per 5 sec; use summons a 24-second totem restoring 33 mana every 2 sec to party members within 30 yards; 10-minute cooldown. Supplemental recovery, not unlimited mana.\n\nAzurite Fists: mail; +1% critical strike, +6 Agility, +7 Stamina, +7 Intellect, +6 Spirit.\n\nWildstaff: two-handed staff, 33.6 DPS; +10 Strength, Stamina and Intellect; +1% hit and crit; up to +60 spell damage and healing. Enhancement should compare it with the current weapon.\n\nStats checked against Forever; compare live item tooltips before equipping.")
local masteryRU,masteryEN={},{}
for i,row in ipairs(masteryStages) do
    masteryRU[#masteryRU+1]=i..". "..row.ru.."\n"..row.where.ru.."\n"..row.work.ru.."\n"..row.finish.ru
    masteryEN[#masteryEN+1]=i..". "..row.en.."\n"..row.where.en.."\n"..row.work.en.."\n"..row.finish.en
end
Q.ClassMilestones[#Q.ClassMilestones+1]={key="elemental-mastery",classID=7,faction="Horde",minLevel=50,
    goals={8413},ids={8410,8411,8412,8413},continueFrom={8410,8411,8412},
    ru="Покорение стихий → Вуду",en="Elemental Mastery → Da Voodoo",
    rewardRU=masteryRewardRU,rewardEN=masteryRewardEN,rewards=masteryRewards,overviewStages=masteryStages,
    rewardItems={
        {id=20503,ru="Влюбленный водный дух",en="Enamored Water Spirit",icon="Spell_Frost_SummonWaterElemental",
            benefit=words("Аксессуар · +4 маны / 5 сек.","Trinket · +4 mana / 5 sec"),
            detail=words("Использование: тотем на 24 сек. По 33 маны каждые 2 сек. группе в радиусе 30 м. Перезарядка 10 мин.","Use: 24-sec totem. Restores 33 mana every 2 sec to party members within 30 yards. 10-min cooldown.")},
        {id=20369,ru="Азуритовые боевые перчатки",en="Azurite Fists",icon="INV_Gauntlets_26",
            benefit=words("Кольчуга · +1% крита","Mail gloves · +1% crit"),
            detail=words("+6 ловкости, +7 выносливости, +7 интеллекта, +6 духа.","+6 Agility, +7 Stamina, +7 Intellect, +6 Spirit.")},
        {id=20556,ru="Зверопосох",en="Wildstaff",icon="INV_Staff_13",
            benefit=words("Посох · +60 к заклинаниям","Staff · +60 spell power"),
            detail=words("33.6 урона/сек.; +10 силы, выносливости и интеллекта; +1% попадания и крита. Сравни с текущим оружием.","33.6 DPS; +10 Strength, Stamina and Intellect; +1% hit and crit. Compare with your weapon.")},
    },
    whyRU="Помочь Бат'ре собрать защитный тотем и получить три предмета снаряжения. Аксессуар полезен для восстановления маны.",
    whyEN="Help Bath'rah build a protective totem and earn three equipment rewards. The trinket helps mana recovery.",
    preparation=words("Одна цепочка из 3 квестов, с 50-го уровня. Первые два этапа — вне подземелья; финал — с группой в Затонувшем храме. Есть несколько возвращений к Бат'ре. Сначала проверь 4 стихии в банке/на аукционе и планируй поход в Храм после получения «Вуду».",
        "One chain of 3 quests, starting at level 50. The first two are outdoor stages; the finale needs a Sunken Temple party. Expect return trips to Bath'rah. Check your bank/auction house for the 4 reagents and plan the Temple run after accepting Da Voodoo."),
    stepsRU=table.concat(masteryRU,"\n\n"),stepsEN=table.concat(masteryEN,"\n\n"),
    reviewed="25.11.2026 · Forever 1.60.1",
    source=table.concat({base.."quest=8410",base.."quest=8411",base.."quest=8412",base.."quest=8413",
        base.."guide/sunken-temple-level-50-class-quest-walkthrough",
        "https://us.forums.blizzard.com/en/wow/t/da-voodoo-shaman-quest/2424964",
        base.."item=20503",base.."item=20369",base.."item=20556"},"\n")}
