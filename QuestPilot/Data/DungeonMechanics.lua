local _,Q=...
-- Original concise instructions. Quest facts: installed QuestieDB 1.1.2;
-- mechanic references: the individual Forever quest pages linked per row.
-- No third-party guide code or full quest descriptions are bundled here.
Q.DungeonMechanics={}
local function add(ids,ru,en,moreRU,moreEN,options)
    if type(ids)=="number" then ids={ids} end
    for _,id in ipairs(ids) do
        local row={summary={ru=ru,en=en},steps=moreRU and {ru=moreRU,en=moreEN},
            source="https://www.wowhead.com/forever/quest="..id,checked="2026-11-18"}
        for k,v in pairs(options or {}) do row[k]=v end
        Q.DungeonMechanics[id]=row
    end
end

add(1424,"Собери 10 артефактов Атал'ай: кликай по небольшим предметам на берегу и под водой вокруг Затонувшего храма. С мобов они не выпадают.",
    "Collect 10 Atal'ai Artifacts: click the small objects on the shore and underwater around the Sunken Temple. They do not drop from creatures.",nil,nil,{checked="2026-11-25"})

add(1445,"Собери 20 фетишей Хаккара с троллей Храма. После 20/20 сдай Фел'зерулу в Каменоре.",
    "Loot 20 Fetishes of Hakkar from the temple's trolls. At 20/20, turn in to Fel'zerul in Stonard.",nil,nil,
    {checked="2026-11-26",objectivePlace={ru="В Храме — до портала или внутри",en="In the temple — before the portal or inside"}})

add({8410,8411},"Собери по 1 первородному воздуху, огню, земле и воде. Можно купить на аукционе или взять из банка; Фералас — лишь один из вариантов фарма. Отнеси стихии Бат'ре Ветростражу, Альтеракские горы 80.5, 66.9, и возьми «Тотем духов».",
    "Collect 1 each of Elemental Air, Fire, Earth and Water. Use your bank or the auction house; Feralas is only one farming option. Deliver them to Bath'rah in Alterac Mountains 80.5, 66.9 and accept Spirit Totem.",nil,nil,{checked="2026-11-25"})
add(8412,"Сначала прими «Тотем духов». В Западных Чумных землях добудь 8 воспалённых паучьих глаз и 8 толстых чёрных когтей с пауков и медведей; падальщики могут дать оба вида. Вернись к Бат'ре 80.5, 66.9 и возьми «Вуду» до похода в Храм.",
    "Accept Spirit Totem first. In Western Plaguelands loot 8 Bloodshot Spider Eyes and 8 Thick Black Claws from spiders and bears; carrion birds can drop both. Return to Bath'rah at 80.5, 66.9 and accept Da Voodoo before the Temple run.",nil,nil,{checked="2026-11-25"})

-- Shen'dralas leads through Maraudon to Razorfen Downs. The current action is
-- selected from real bag counts and matched live objectives in Walkthroughs.
add(96018,"Фильтр → кристаллы маны → ремонт двух пилонов. Текущий подэтап определяется по сумкам и журналу.",
    "Sieve → mana crystals → repair both pylons. Bags and the journal determine the current substep.",
    "1. Южный храм, 46.1, 78.1: забери фильтр маны на верхнем этаже. Держи его в сумке.\n2. Проходи через синие вспышки возле нестабильных разломов. Нужно 4 кристалла на каждый непочиненный пилон, 8 на оба.\n3. Западный пилон: 43.5, 34.2; восточный: 73.0, 23.3. Рядом с каждым используй Pile of Pylon Parts — кнопку предмета задания. Фильтр сам пилоны не чинит.\n4. Проверь зачёт обоих ремонтов и вернись к Морденту: 35.2, 46.6. Стражи быстро возрождаются; подготовь ремонт до боя.",
    "1. Collect the Mana Sieve on the top floor of the southern temple, 46.1, 78.1, and keep it in your bags.\n2. Walk into blue bursts near Unstable Mana Rifts. Collect 4 crystals per unrepaired pylon, 8 for both.\n3. West: 43.5, 34.2; east: 73.0, 23.3. Use Pile of Pylon Parts beside each pylon. The sieve does not repair them.\n4. Check both repair credits and return to Mordent at 35.2, 46.6. Guards respawn quickly; prepare before fighting.",
    {trackItems={255662,255667,271882},coordinatePoints={
        {mapID=2652,x=.461,y=.781},{mapID=2652,x=.435,y=.342},
        {mapID=2652,x=.730,y=.233},{mapID=2652,x=.352,y=.466}}})
add(92914,"Осмотри второй повреждённый пилон в Шен'драласе. После зачёта исследования найди Мордента Вечернюю Тень.",
    "Investigate the other damaged pylon in Shen'dralas, then find Mordent Evenshade.")
add(96010,"Забери два обломка у кентавров и верни Морденту. Эти точки находятся на карте ПУСТОШЕЙ.",
    "Recover both pylon pieces from the centaur and return to Mordent. These coordinates are on the DESOLACE map.",
    "1. Деревня Маграм, Пустоши: около 67.9, 78.9 — фрагмент пилона.\n2. Деревня Гелкис, Пустоши: около 36.2, 85.9 — осколок пилона.\n3. Подбери оба предмета и вернись к Морденту в Шен'дралас. Координаты Пустошей нельзя вводить на карте Шен'драласа.",
    "1. Magram village, Desolace: about 67.9, 78.9, Pylon Fragment.\n2. Gelkis village, Desolace: about 36.2, 85.9, Pylon Shard.\n3. Collect both and return to Mordent in Shen'dralas. Do not use Desolace coordinates on the Shen'dralas map.",
    {coordinatePoints={{mapID=1443,x=.679,y=.789},{mapID=1443,x=.362,y=.859}}})
add(93016,"Поговори с Мордентом и пройди его диалог об истории пилонов. Затем поговори снова для сдачи.",
    "Talk to Mordent through the pylon-history dialogue, then speak to him again to turn in.")
add(93394,"Войди в южный храм Шен'драласа и найди магистра Кирандиса. Этот этап — разговор внутри здания.",
    "Enter the southern temple in Shen'dralas and find Magister Kirandis. This stage is a conversation inside the building.")
add(93594,"Иди к Вудвирду в Заброшенные сады Шен'драласа, около 69.6, 71.8. Поговори и возьми продолжение для Мародона.",
    "Find Woodwyrd in Shen'dralas's Forlorn Gardens, about 69.6, 71.8. Speak to him and pick up the Maraudon follow-up.",nil,nil,
    {coordinatePoints={{mapID=2652,x=.696,y=.718}}})
add(93601,"Найди значимого свинобраза в лагере Bristleback Retreat и поговори с ним. Далее потребуется кровь у Курганов Иглошкурых.",
    "Find the significant quilboar at Bristleback Retreat and speak to them. The next stage needs blood near Razorfen Downs.")
add(93606,"Собери 5 ярких цветков, соедини их в щедрый букет и отнеси Кволге вместе с выданной кровью.",
    "Collect 5 Vibrant Flowers, combine them into a Benevolent Bouquet and bring it to Quolga with the provided blood.",
    "1. Шен'дралас, Опустевшие сады: ищи яркие цветки на земле около 67.2, 60.8. Это район сбора, цветки появляются в разных местах.\n2. Собери 5 штук. Нажми на цветки правой кнопкой в сумке или «Собрать букет» в карточке. Одних цветков для цели 0/1 недостаточно.\n3. Отнеси щедрый букет и выданную заразную кровь Агамаггана Кволге Мудрой: Шен'дралас, около 58.2, 14.8.\n4. После сдачи проверь сумку: награда «Позабытое ожерелье» начинает следующее задание.",
    "1. Shen'dralas, Forlorn Gardens: look for Vibrant Flowers on the ground around 67.2, 60.8. This is a gathering area with multiple spawns.\n2. Collect 5, then right-click the flowers in your bags or click Combine bouquet on the tracker. Flowers alone do not satisfy the 0/1 bouquet objective.\n3. Bring the bouquet and provided Virulent Blood of Agamaggan to Quolga the Wise around 58.2, 14.8 in Shen'dralas.\n4. After turning in, check your bags: the Forlorn Necklace reward starts the next quest.",
    {checked="2026-11-23",trackItems={260245,260244,260237},coordinatePoints={
        {mapID=2652,x=.672,y=.608},{mapID=2652,x=.5815,y=.1478}}})

-- Early dungeons, item-starts and escort starts.
add(5722,"Найди тело Маура Зловещего Тотема внутри Огненной Пропасти и обыщи его. Убийство обычных троггов сумку не заменяет.",
    "Find and loot Maur Grimtotem's body inside Ragefire Chasm. Killing ordinary troggs does not replace looting the body.")
add(5725,"Собери обе книги с культистов Огненной Пропасти: «Заклинания Тени» и «Заклинания Пустоты». Проверяй добычу после боёв.",
    "Loot both books from Ragefire Chasm cultists: Spells of Shadow and Incantations from the Nether. Check bodies after fights.")
add(5761,"Победи Тарагамана Ненасытного и обязательно забери сердце с тела. Одного убийства недостаточно.",
    "Defeat Taragaman the Hungerer and loot his heart; the kill alone is not enough.")
add(98423,"Нажми Treaty of Understanding в сумке, чтобы начать задание. Отнеси договор Магни Бронзобороду в Стальгорн.",
    "Right-click the Treaty of Understanding in your bags to start its quest, then take it to Magni Bronzebeard in Ironforge.")
add(92415,"Нажми окровавленное письмо в сумке и отнеси его попечительнице сирот Найтингейл в Штормград.",
    "Right-click the Blood-Stained Letter in your bags and deliver it to Orphan Matron Nightingale in Stormwind.")
add(373,"Открой письмо, найденное у ван Клифа, и прими задание. Адресат — городской архитектор Барос Алекстон в Штормграде.",
    "Open the letter found on VanCleef and accept its quest. Deliver it to city architect Baros Alexston in Stormwind.")
add(155,"Поговори с предателем Братства Справедливости, начни сопровождение и защищай его до тайного входа. Дождись зачёта, затем возвращайся к Гриану.",
    "Start the Defias Traitor's escort and protect him to the hidden entrance. Wait for credit before returning to Gryan.")
add(92753,"У горна в Мёртвых копях используй особо разрушительную взрывчатку. После зачёта найди Альбу у выхода из данжа.",
    "Use the Extra-Destructive Explosives beside the forge in Deadmines. After credit, meet Alba at the dungeon exit.")
add(1654,"Собери четыре разных компонента для молота. Уже добытые компоненты не нужно искать повторно.",
    "Collect the four distinct hammer components. Do not repeat components already collected.",
    "• Древесина белого дуба — Мёртвые копи.\n• Кузнечный молот Джордана — Крепость Тёмного Клыка.\n• Самоцвет Кор — награда за «В поисках драгоценного камня» в Ясеневом лесу / Пучине.\n• Очищенная руда Бейлора — связанное поручение Бейлора в Лок Модане.\nСмотри отдельные источники и оставшиеся цели ниже. Верни все компоненты Джордану у Стальгорна.",
    "• Whitestone Oak Lumber: Deadmines.\n• Jordan's Smithing Hammer: Shadowfang Keep.\n• Kor Gem: Seeking the Kor Gem in Ashenvale / Blackfathom.\n• Bailor's Refined Ore: the linked Bailor stage in Loch Modan.\nCheck the remaining objectives and sources below, then bring the components to Jordan outside Ironforge.")
add(1740,"Собери 3 маленьких фрагмента Сора'рука в Непроглядной Пучине и 1 большой в Крепости Тёмного Клыка. Верни их Доану Кархану в Степях.",
    "Collect 3 Soran'ruk Fragments in Blackfathom Deeps and 1 Large Fragment in Shadowfang Keep. Return them to Doan Karhan in the Barrens.")
add(971,"Подбери манускрипт Лоргалиса из сундука в Непроглядной Пучине. Это предмет в сундуке, а не награда за убийство Келриса.",
    "Loot Lorgalis's Manuscript from its chest in Blackfathom Deeps. It is a chest item, not credit for killing Kelris.")
add({78916,78917},"Забери жемчужину Непроглядной Пучины, нажми на неё в сумке и доставь получателю своей фракции, указанному ниже.",
    "Loot the Blackfathom Pearl, right-click it in your bags, and deliver it to your faction's recipient below.")
add(96264,"Победи Чарлгу Остробок в Лабиринтах Иглошкурых и обыщи добычу ради сведений о планах свинобразов. Потом возвращайся к заказчику.",
    "Defeat Charlga Razorflank in Razorfen Kraul and loot the information about the quilboar plans. Then return to the quest giver.")
add(3523,"Поговори с Белнистразом ещё раз и верни камень клятвы. Сопровождение начинается следующим заданием — подготовь группу до разговора.",
    "Speak to Belnistrasz again and return his Oathstone. The next quest starts the escort; prepare your group first.")
add(3525,"Сопровождай Белнистраза к идолу и защищай во время ритуала. Не уходи после первой волны — дождись завершения события и зачёта.",
    "Escort Belnistrasz to the idol and defend him during the ritual. Stay through all waves until the event and quest credit finish.")
add(6626,"Нужные стражи, терноплеты и культисты находятся в области у Курганов Иглошкурых. Убивай только типы из журнала; затем вернись к Мириам у входа.",
    "Kill the Battleguards, Thornweavers and Cultists listed in your log around Razorfen Downs, then return to Myriam near the entrance.")
add({96773,97196},"Нужен глаз Амненнара Хладовея из Курганов Иглошкурых. Дойди до последнего босса на вершине и обыщи его тело после боя.",
    "Retrieve the Coldbringer's Eye in Razorfen Downs. Reach the final boss at the summit and loot the body after the fight.")

-- Gnomeregan: collection machines, timed samples, and NPC escort.
add(2841,"Победи Термоштепселя, забери код сейфа и чертежи буровой установки. До выхода из Гномрегана проверь обе цели в журнале.",
    "Defeat Thermaplugg, collect his safe combination and the Rig Blueprints, and check both objectives before leaving Gnomeregan.")
add(2843,"Останься рядом со Скути в Пиратской Бухте, пока он настраивает транспондер. После завершения разговора забери предмет для телепорта.",
    "Stay with Scooty in Booty Bay while he calibrates the transponder, then collect the teleport item.")
add(2904,"Разбуди Керноби и сопроводи до выхода из Часового коридора. Защищай его, дождись зачёта и только затем езжай к Скути.",
    "Wake Kernobee and escort him to the Clockwerk Run exit. Protect him and wait for credit before returning to Scooty.")
add(2926,"Используй пустую освинцованную колбу на живом облучённом захватчике или грабителе. С заполненной колбой вернись к Оззи в Каранос.",
    "Use the Empty Leaden Collection Phial on a living Irradiated Invader or Pillager, then take the filled phial to Ozzie in Kharanos.")
add(2930,"Проведи перфокарту через терминалы A → B → C → D. На каждом забирай новую карту; последняя должна стать призматической.",
    "Process a punch card through terminals A → B → C → D. Collect the new card at each terminal; the final card is prismatic.",
    "1. Добудь белую перфокарту с противников.\n2. Терминал A у внешнего входа: белая → жёлтая.\n3. Внутри данжа терминал B: жёлтая → синяя; C: синяя → красная; D: красная → призматическая.\n4. Забери результат каждого обмена. Призматическую карту отнеси Чугунотрубзу в Стальгорн.",
    "1. Loot a White Punch Card.\n2. Terminal A near the outer entrance: white → yellow.\n3. Inside, terminal B: yellow → blue; C: blue → red; D: red → prismatic.\n4. Collect each result and take the prismatic card to Castpipe in Ironforge.")
add(2945,"Отнеси грязное кольцо к Чистеру 5200 в Чистой зоне Гномрегана. Используй машину для очистки и забери результат.",
    "Take the Grime-Encrusted Ring to a Sparklematic 5200 in Gnomeregan's Clean Zone. Clean it and collect the result.")
add({2947,2949},"Осмотри очищенное кольцо. Можно оставить его себе либо вернуть владельцу, указанному в целях; это продолжение после очистки.",
    "Inspect the cleaned ring. Keep it or return it to the owner named in the objective; this follows the cleaning step.")
add({2951,2952,2953,4601,4602,4603,4604,4605,4606},"Чистая зона Гномрегана: положи грязный предмет в Чистер 5200. На каждую очистку нужны 3 серебряные монеты; забери пакет из машины.",
    "In Gnomeregan's Clean Zone, place a Grime-Encrusted Object in the Sparklematic 5200. Each cleaning costs 3 silver; collect the package.")
add(2962,"Используй тяжёлую освинцованную колбу на подходящем облучённом противнике. Образец нестабилен: после получения возвращайся к Оззи, не задерживаясь.",
    "Use the Heavy Leaden Collection Phial on the appropriate irradiated enemy. The sample expires; return to Ozzie promptly after collecting it.")
add(79946,"Поговори с Кэтрин обо всех пунктах про Эонаса, затем найди его в монастыре. Это паладинская цепочка; убийство NPC не требуется.",
    "Ask Katherine about Aeonas, then find him in Scarlet Monastery. This is a paladin chain; do not kill the NPC.")
add(79963,"Выдели Эонаса и вылечи его. Дождись зачёта цели и поговори с ним для продолжения.",
    "Target and heal Aeonas, wait for credit, then speak to him to continue.")

-- Mid-level ritual and object quests.
add(95787,"У каждой нужной таблички Затонувшего города используй выданные кожу и уголь. Проверь отпечаток каждой таблички по журналу.",
    "Use the provided hide and charcoal at each required tablet in the Drowned City. Check each rubbing in the quest log.")
add(7029,"Наполни лазурный фиал у оранжевого кристального бассейна. Применяй его к лозам и убивай появившихся отпрысков: всего 8 очищений.",
    "Fill the cerulean vial at the orange crystal pool. Use it on vines and kill the spawned scions; complete 8 cleansings.")
add(7041,"Наполни лазурный фиал у оранжевого кристального бассейна. Применяй его к лозам и убивай появившихся отпрысков: всего 8 очищений.",
    "Fill the cerulean vial at the orange crystal pool. Use it on vines and kill the spawned scions; complete 8 cleansings.")
add(7044,"Добудь жезл у Ноксиона и алмаз у Лорда Злоязыкого. Победи Келебраса, затем поговори с его освобождённым духом.",
    "Loot the rod from Noxxion and the diamond from Lord Vyletongue. Defeat Celebras, then speak with his redeemed spirit.")
add(7046,"Поговори с Келебрасом и помоги завершить ритуал создания скипетра. Оставайся рядом; после ритуала поговори с ним снова.",
    "Speak to Celebras and help complete the scepter ritual. Stay nearby and talk to him again after it finishes.")
add(7067,"Возьми амулет духов у Безымянного пророка. Применяй его к пяти ханам, забирай самоцветы и объедини их в амулет Союза.",
    "Loot the Amulet of Spirits from the Nameless Prophet. Use it on the five Khans, collect their gems, then combine the Amulet of Union.",
    "Первые три хана находятся в наружных пещерах Мародона, ещё два — в оранжевой и фиолетовой частях инстанса. Сначала используй амулет духов на хане, затем победи его и обыщи тело. После пяти самоцветов нажми на один из компонентов для объединения. Возвращайся к кентавру-парии только с готовым амулетом Союза.",
    "The first three Khans are in the outer caves; two more are in the orange and purple instance wings. Use the Amulet of Spirits on each Khan before fighting and looting. Once all five gems are collected, click a component to combine them. Return with the finished Amulet of Union.")
add({7068,7070},"Собирай осколки у каменных элементалей в наружных пещерах Мародона, на фиолетовом пути. Проверяй добычу с каждого подходящего элементаля.",
    "Collect fragments from rock elementals in Maraudon's outer caves on the purple route. Loot each eligible elemental.")
add(2201,"Найди рубин, топаз и сапфир в Ульдамане. После сбора используй фиал предсказания для связи с Талвашем.",
    "Find the ruby, topaz and sapphire in Uldaman, then use the Phial of Scrying to contact Talvash.",
    "Рубин — тайник в укреплённой области дворфов Чёрного Железа; топаз — урна у троггов рядом с потерявшимися дворфами; сапфир — добыча Гримлока. Забери каждый предмет. Для этого этапа связь с Талвашем вызывается фиалом из сумки.",
    "Ruby: stash in the barricaded Dark Iron area. Topaz: urn in the trogg area near the lost dwarves. Sapphire: Grimlok's loot. Collect all three, then use the phial in your bags to contact Talvash.")
add(2339,"Собери три самоцвета и источник силы в Ульдамане. Рубин — тайник, топаз — урна, сапфир — Гримлок; источник силы — Аркедас.",
    "Collect Uldaman's three gems and power source. Ruby: stash; topaz: urn; sapphire: Grimlok; power source: Archaedas.")
add(2240,"Прочитай дневник Бейлога, открой скрытый зал и исследуй его. Само чтение дневника ещё не означает исследование комнаты.",
    "Read Baelog's Journal, open the hidden chamber and explore it. Reading the journal alone does not explore the room.")
add(2278,"У платиновых дисков поговори с каменным хранителем и пройди его диалоги. Затем нажми на Диски Норганнона и возьми продолжение.",
    "Speak through the stone watcher's lore dialogue by the Platinum Discs, then activate the Discs of Norgannon and take the follow-up.")
add(3375,"Для замены фиала принеси Талвашу зелье маны, уголь и сладкий нектар. Проверь точные предметы в целях, прежде чем покупать.",
    "Bring Talvash a Mana Potion, Coal and Sweet Nectar for a replacement phial. Check exact objective items before buying.")
add(2770,"Для Газ'риллы нужен Молот Зул'Фаррака хотя бы у одного участника. У бассейна ударьте в гонг, победите босса и забери чешую.",
    "At least one party member needs the Mallet of Zul'Farrak. Strike the pool's gong, defeat Gahz'rilla and loot the scale.")
add(2768,"Начни событие пленников на пирамиде Зул'Фаррака и выдержи волны. Нужный жезл связан с сержантом Блаем; проверь добычу до ухода.",
    "Complete the prisoner event and waves at Zul'Farrak's pyramid. The rod is tied to Sergeant Bly; check your loot before leaving.")
add(2936,"Найди табличку Текки в Зул'Фарраке и прочитай её. Нужен зачёт прочтения, а не обычная добыча с троллей.",
    "Find and read Theka's Tablet in Zul'Farrak. The objective is reading it, not ordinary troll loot.")
add(3520,"Убей крикуна в Фераласе, примени ветку Йе'киньи к телу и поговори с появившимся духом. Повтори для трёх душ.",
    "Kill a screecher in Feralas, use Yeh'kinya's Bramble on its corpse and speak to the spirit. Repeat for three souls.")
add(3527,"Первая табличка Мош'ару — у Текки, вторая — у Гидромантки Велраты в Зул'Фарраке. Обыщи обоих и вернись к Йе'кинье.",
    "Loot the first Mosh'aru Tablet from Theka and the second from Hydromancer Velratha in Zul'Farrak, then return to Yeh'kinya.")
add(3528,"В Храме используй яйцо Хаккара для начала события. Туши жаровни кровью хранителей, победи аватару, забери сущность и нажми её в сумке, чтобы заполнить яйцо.",
    "Use the Egg of Hakkar to start the Temple event. Extinguish braziers with Bloodkeeper blood, defeat the Avatar, loot its essence and click it in your bags to fill the egg.")
add(3447,"Нижний круг Храма: активируй статуи в верном порядке, затем спустись к открывшемуся алтарю. Держись вместе с группой.",
    "Activate the lower Temple's statues in the correct order, then descend to the revealed altar with your party.",
    "Порядок статуй по сторонам света: юг → север → юго-запад → юго-восток → северо-запад → северо-восток. Ориентируйся по карте, а не по камере. Затем спуститесь, победите Атал'алариона и нажми на большую статую змеи в центре: без последнего клика квест не завершён.",
    "Statue order by compass: south → north → southwest → southeast → northwest → northeast. Use the map, not camera direction. Descend, defeat Atal'alarion and click the giant snake statue in the center to finish.")
add(3373,"После Эраникуса забери сущность и помести её в источник сущности в его логове. Предмет нужно применить к источнику, а не просто вынести из данжа.",
    "Loot Eranikus's essence and place it in the Essence Font in his lair. Do not just carry the item out of the dungeon.")
add({8413,8418,8422,8425},"Собирай перья с именных троллей на верхних балконах Храма. Проверь каждый вид пера в журнале до спуска к драконам.",
    "Loot feathers from the named trolls on the Temple's upper balconies. Check every feather objective before descending to the dragons.")
add(9053,"Спустись к нижнему стражу Храма — Атал'алариону. Победи его и забери гнилую лозу; драконы в верхней части её не заменяют.",
    "Reach the lower Temple guardian, Atal'alarion, defeat him and loot the Putrid Vine. The upper dragons do not replace this objective.")

-- BRD prisoners and events: don't confuse a conversation with a kill.
add(97197,"До похода возьми задание у Алааны Штормовой Полет в Мулгоре, около 33.4, 22.6. В Глубинах забери фрагмент у Магмуса перед тронным залом и вернись к Алаане.",
    "Before the run, accept the quest from Alaana Stormwalker in Mulgore, around 33.4, 22.6. Loot the fragment from Magmus before the throne room in BRD, then return to Alaana.",nil,nil,
    {checked="2026-11-28",objectivePlace={ru="Взять в Мулгоре → Магмус в Глубинах → сдать в Мулгоре",en="Accept in Mulgore → Magmus in BRD → turn in in Mulgore"}})
add(82062,"Бывалый путешественник находится на скрытом уступе внутри Глубин, у моста восточнее Кольца Закона. Здесь же берётся и сдаётся задание.",
    "The Rugged Traveler is on a hidden ledge inside BRD, by the bridge east of the Ring of Law. Accept and turn in the quest there.",
    "Зачистите мост. Слева, возле жаровни, спустись через площадку у стены на нижний уступ; поговори с путешественником и дождись сцены. Дверь за ним переносит к Опалителю без обратного перехода. Сохрани выпавшее Wanted Notice: игроки сообщают, что оно может понадобиться, но обязательность не подтверждена.",
    "Clear the bridge, then use the wall-side platform by its left brazier to descend to the lower ledge. Speak to the traveler and wait for the scene. His door leads one way to Incendius. Keep a looted Wanted Notice: players report it may be needed, but this is not a confirmed requirement.",
    {checked="2026-11-28",source="https://www.wowhead.com/forever/guide/travelers-symbols-toy-secret-walkthrough"})
add(3801,"Франклорн Искусник виден призраку в Чёрной горе. Поговори с ним в форме духа и пройди вводный разговор для цепочки ключа.",
    "Franclorn Forgewright is visible while you are a ghost in Blackrock Mountain. Speak to him in ghost form to begin the key chain.",
    "1. После смерти освободи дух: живой персонаж не сможет поговорить с Франклорном.\n2. В облике призрака найди его в Чёрной горе, в комнате у цепи на спуске к Глубинам.\n3. Выслушай его рассказ, сдай вводное задание и возьми продолжение с тем же названием. Затем воскресни для похода за ключом.",
    "1. Release your spirit after dying; a living character cannot speak to Franclorn.\n2. As a ghost, find his room beside the chain leading down toward BRD in Blackrock Mountain.\n3. Hear his story, turn in the introduction and accept the follow-up with the same name. Then resurrect for the key run.")
add(3802,"Победи Финийя Темностроя, забери Железовер и отнеси к статуе Франклорна в святилище Тауриссана внутри Глубин.",
    "Defeat Fineous Darkvire, loot Ironfel, and bring it to Franclorn's statue at the Shrine of Thaurissan inside BRD.",
    "1. Получи продолжение у Франклорна в облике призрака, после его вводного разговора.\n2. Воскресни и войди с группой в Глубины Чёрной горы.\n3. Победи Финийя Темностроя и обязательно забери Железовер с тела.\n4. Отнеси молот к памятнику Франклорну в святилище Тауриссана внутри данжа и получи ключ Тенегорна.",
    "1. Accept Franclorn's follow-up as a ghost after his introductory conversation.\n2. Resurrect and enter Blackrock Depths with your party.\n3. Defeat Fineous Darkvire and loot Ironfel from his body.\n4. Bring the hammer to Franclorn's monument at the Shrine of Thaurissan inside the dungeon to receive the Shadowforge Key.")
local ghostNotice={ru="Нужен облик призрака — после смерти освободи дух. Франклорн находится в комнате у цепи внутри Чёрной горы, по пути к BRD.",
    en="You must be a ghost: release your spirit after dying. Franclorn is in a room beside the chain inside Blackrock Mountain, on the way to BRD."}
Q.DungeonMechanics[3801].notice={accept=ghostNotice,objective=ghostNotice,turnin=ghostNotice}
Q.DungeonMechanics[3802].notice={accept=ghostNotice}
Q.DungeonMechanics[3801].checked="2026-11-29"
Q.DungeonMechanics[3802].checked="2026-11-29"
add(3982,"Подготовьте группу у камеры Гор'шака, затем начинайте разговор. Защищай пленника от нападений и дождись зачёта события.",
    "Prepare your party at Gor'shak's cell before starting the conversation. Defend him through the attacks and wait for event credit.")
add({4003,4362},"Победите императора Тауриссана, сохранив принцессу Мойру в живых. После боя поговори с принцессой и возьми продолжение.",
    "Defeat Emperor Thaurissan while keeping Princess Moira alive. Speak with her after the fight and take the follow-up.")
add(4024,"Победи Бейл'Гора в Глубинах, затем используй изменённую чешую чёрного дракона на его останках. Забери заключённую огненную сущность.",
    "Defeat Bael'Gar in BRD, then use the Altered Black Dragonflight Molt on his remains to capture the Fiery Essence.")
add(4083,"Для обучения выплавке чёрного железа принеси 20 золотых слитков, 10 слитков истинного серебра и 2 звёздных рубина. Поговори с Мрак'нелом до боя с Семерыми.",
    "For Dark Iron smelting, bring 20 Gold Bars, 10 Truesilver Bars and 2 Star Rubies. Speak to Gloom'rel before starting the Seven fight.",
    "Гробница Призывателей, Глубины Чёрной горы: сначала поговори с Мрак'нелом, активируй появившуюся чашу и отдай материалы. Затем поговори с ним ещё раз для обучения. Не запускайте бой с Семерыми раньше обучения.",
    "Summoners' Tomb, BRD: first speak to Gloom'rel, activate the chalice and donate the materials, then speak to him again to learn. Do not start the Seven fight before learning.")
add(4121,"Сопровождай пленника Грарка через Пылающие степи и Чёрную гору до Тлеющего ущелья. Не оставляй его во время засад; сохрани ториевые кандалы для сдачи.",
    "Escort Grark through Burning Steppes and Blackrock Mountain to Searing Gorge. Stay with him through ambushes and retain the Thorium Shackles.")
add(4122,"Найди Грарка в крепости Чёрной горы в Пылающих степях и свяжи ториевыми кандалами. Следующий этап — сопровождение, не убийство пленника.",
    "Find Grark in the Blackrock fortress in Burning Steppes and bind him with the Thorium Shackles. The next stage is an escort, not killing him.")
add(4123,"В хранилище Глубин открой сейфы, разберись с охраной и проверь тайник Сердца Горы. Подготовь ключи от реликвария до начала события.",
    "Open the BRD vault's coffers, defeat its guards and inspect the Heart of the Mountain's stash. Bring Relic Coffer Keys before starting.")
add({4126,4134},"В таверне Глубин разбей бочки в подсобке, чтобы вызвать Хёрли Чернопыха. Победи его и забери утраченный рецепт.",
    "Break the barrels in the BRD tavern's storage room to summon Hurley Blackbreath. Defeat him and loot the lost recipe.")
add(4201,"Собери реагенты любовного зелья и наполни фиал Нагмары в горячих источниках Ун'Горо. Затем вернись к Нагмаре в таверну Глубин.",
    "Collect the love-potion reagents and fill Nagmara's vial at Un'Goro's hot springs, then return to her at the BRD tavern.")
add(4295,"Камнеузел в таверне Глубин просит эль. Купи нужное пиво у трактирщика, отдай ему и дождись, пока он закончит сцену у двери.",
    "Rocknot in the BRD tavern wants ale. Buy the required beer from the innkeeper, give it to him and wait for his door event.")
add(4322,"До старта зачистите тюремный путь. Сопровождай Виндзора за снаряжением и к его союзникам; дождись окончания всего маршрута, затем возвращайся к Максвеллу.",
    "Clear the prison route before starting. Escort Windsor to recover his gear and free his allies; wait for the full route to finish before returning to Maxwell.")
add(4342,"Поговори с Каранном Могучим Молотом в камере и пройди все пункты его рассказа. После зачёта возьми следующее задание.",
    "Speak through Kharan Mighthammer's story in his cell, then take the follow-up once the objective is credited.")
add({6642,6643,6644,6645,6646},"Это повторяемый обмен материалов у Локтоса в таверне Глубин. Проверь нужный материал и количество в целях; награда — репутация Братства Тория.",
    "This is a repeatable material turn-in to Lokhtos in the BRD tavern. Check the exact material and quantity; it rewards Thorium Brotherhood reputation.")
add(7848,"Дойди до портала Огненных Недр внутри Глубин и подбери фрагмент у входа. В сам рейд заходить для этого не нужно; вернись к Лотосу.",
    "Reach the Molten Core portal inside BRD and collect the fragment by its entrance. You do not need to enter the raid; return to Lothos.")
add(9015,"В центре Кольца Закона установи знамя провокации во время объявления приговора. Победи Телдрена и его команду, забери часть амулета.",
    "Place the Banner of Provocation in the Ring of the Law as sentence is announced. Defeat Theldren's team and loot the amulet piece.")

-- Spire, Scholomance and Stratholme special uses.
add(4729,"Найди щенка ворга Кровавого Топора в Пике и используй на нём клетку Киблера. Нужен пойманный живой щенок.",
    "Find a Bloodaxe Worg Pup in Blackrock Spire and use Kibler's cage on it. Capture the living pup.")
add(4734,"В Гнездовье верхнего Пика примени яйцехладоскоп к яйцу. Проверь зачёт заморозки перед следующим этапом.",
    "Use the Eggscilloscope on an egg in Upper Spire's Rookery. Check freezing credit before continuing.")
add(4735,"Собери 8 драконьих яиц в Гнездовье с помощью модуля сбора. Сохрани сам модуль: он тоже нужен для сдачи.",
    "Collect 8 dragon eggs in the Rookery using the Collectronic Module. Keep the module for turn-in.")
add(4742,"Самоцветы печати: Омокк, Воун и Вимталак в нижнем Пике. Принеси все три вместе с простой печатью Вайлану.",
    "Loot the seal gems from Omokk, Voone and Wyrmthalak in Lower Spire. Bring all three and the Unadorned Seal to Vaelan.")
add(4743,"В Пылевых топях ослабь Огнебора, но не убивай. Положи выкованную не до конца печать и подчини дракона сферой; его пламенем закали печать.",
    "Weaken Emberstrife in Dustwallow without killing him. Place the Unforged Seal, control him with the orb and breathe his fire onto the seal.")
add(4866,"Дай Матери Дымной Паутине отравить тебя «Материнским молоком». С этим эффектом возвращайся к Джону. Не снимай яд заклинанием или тотемом.",
    "Let Mother Smolderweb apply Mother's Milk, then return to Ragged John with the effect. Do not cleanse it with a spell or totem.")
add(4867,"Возьми голову Омокка и грубое копьё. У груды черепов вызови Урока, выдержи волны и забери его амулет для Вароша.",
    "Bring Omokk's head and a Roughshod Pike to the skull pile. Summon Urok, survive the waves and loot his mojo for Warosh.")
add(5127,"Убей Горалука Наковальню и используй окровавленную пику на его теле. Отдельно забери незакалённую руническую кирасу; нужны оба предмета.",
    "Kill Goraluk Anvilcrack and use the Blood Stained Pike on his corpse. Also retrieve the Unforged Rune Covered Breastplate; both items are needed.")
add(7761,"Пройди верхний Пик до Драккисата. После боя нажми на клеймо за ним, чтобы получить метку и доступ к сфере командования.",
    "Reach Drakkisath in Upper Spire, then activate the brand behind him after the fight to gain the mark for the Orb of Command.")
add({8966,8989},"В комнате Военного мастера Вуна нижнего Пика используй жаровню призыва. Победи Мор Серого Копыта и забери нужную часть амулета.",
    "Use the Brazier of Beckoning in War Master Voone's room in Lower Spire. Defeat Mor Grayhoof and loot the required amulet piece.")
add(8995,"В Логове Зверя верхнего Пика используй жаровню, победи лорда Вальтхалака и примени амулет к телу. Затем поговори с его духом.",
    "Use the brazier in Upper Spire's Beast room, defeat Lord Valthalak and use the amulet on his corpse, then speak with his spirit.")
add(4771,"В Зале Наблюдения Некроситета установи Рассветный гамбит, дождись превращения учеников и победи Вектуса. До использования подготовьте группу.",
    "Place Dawn's Gambit in Scholomance's Viewing Room, wait for the students to transform and defeat Vectus. Prepare the party before using it.")
add(5382,"Победи доктора Крастинова и сожги оба набора останков — Евы и Люсьена. Одно убийство доктора не закрывает задание.",
    "Defeat Doctor Krastinov and burn both Eva's and Lucien's remains. Killing the doctor alone does not complete the quest.")
add(5384,"Принеси кровь невинных к жаровне на балконе Некроситета. Активируй жаровню для призыва Киртоноса, затем победи его.",
    "Bring Blood of Innocents to the brazier on Scholomance's porch. Activate it to summon Kirtonos, then defeat him.")
add(5466,"До убийства Раса Ледяного Шёпота примени к нему посмертный сувенир. Победи превращённого в человека Раса и забери человеческую голову.",
    "Use the Soulbound Keepsake on Ras Frostwhisper before killing him. Defeat his human form and loot the Human Head.")
add(7629,"В алхимической лаборатории Некроситета выпусти беса из банки. Дождись изготовления пергамента и верни банку Горзиеки.",
    "Release the Imp in a Jar at Scholomance's alchemy lab. Wait for the parchment to be made and return the jar to Gorzeeki.")
add({7647,7668,8258},"Установи кристалл предсказания в подвале Великой Костницы. Выдержи волны духов и победи Darkreaver; проверь классовую цель в журнале.",
    "Place the Divination Scryer in the Great Ossuary basement. Defeat the spirit waves and Darkreaver, then check your class-specific objective.",
    "Паладину: после победы передай искупленную душу скакуна и благословенный чепрак духу коня. Шаману: забери голову Darkreaver и верни её Сагорну в Оргриммар. Не уходи сразу после убийства — добыча и разговор различаются для этих заданий.",
    "Paladin: give the redeemed soul and blessed barding to the fallen charger. Shaman: loot Darkreaver's head and return to Sagorne in Orgrimmar. Do not leave immediately after the kill; the two class quests have different final actions.")
add({8969,8992},"В комнате Раса Ледяного Шёпота используй жаровню призыва, победи Кормока и забери нужную часть амулета. Вернись к Бодли.",
    "Use the Brazier of Beckoning in Ras Frostwhisper's room, defeat Kormok and loot the required amulet piece, then return to Bodley.")
add(5122,"Подбери медальон Веры в Алом бастионе Стратхольма и отдай Аурию в часовне. Это подготовка его участия в последнем бою.",
    "Loot the Medallion of Faith in Stratholme's Scarlet Bastion and give it to Aurius in the chapel, preparing his participation in the final fight.")
add(5125,"После помощи Аурия в бою с Ривендером поговори с ним для завершения. Не выходи из подземелья, пока не проверишь его диалог.",
    "After Aurius helps against Rivendare, speak to him to finish. Check his dialogue before leaving the dungeon.")
add(5251,"В Алом бастионе убей архивариуса Галфорда и сожги архив. Проверь обе цели — убийство и документы — перед уходом.",
    "Kill Archivist Galford in the Scarlet Bastion and burn the archive. Check both the kill and document objectives before leaving.")
add(5282,"Выстрели бластером Эгана в призрачного жителя, затем ещё раз в появившуюся беспокойную душу. Засчитывается второй выстрел по освобождённой душе.",
    "Use Egan's Blaster on a ghostly citizen, then again on the Restless Soul that emerges. The second shot frees the soul for credit.")
add(5463,"В комнате Ривендера используй сувенир на нечестивой земле — Даре Менетила. Забери связанный сувенир для следующего этапа.",
    "Use the Keepsake of Remembrance on Menethil's Gift, the unholy ground in Rivendare's room, and retain the soulbound keepsake.")
add(5848,"В Алом бастионе найди картину с двумя лунами. Осмотри её: нужный портрет «О любви и семье» спрятан за ней.",
    "Find the twin-moon painting in the Scarlet Bastion. Inspect it to retrieve Of Love and Family hidden behind it.")
add(8945,"Спаси Изиду до истечения таймера Ривендера. Подготовьте маршрут заранее; после финального боя обязательно поговори с освобождённой Изидой.",
    "Rescue Ysida before Rivendare's timer expires. Prepare the route in advance and speak to Ysida after the final fight.")
add({8968,8991},"В комнате Балназзара в Стратхольме используй жаровню призыва. Победите Джариена и Сотоса, забери нужную часть амулета.",
    "Use the Brazier of Beckoning in Balnazzar's room in Stratholme. Defeat Jarien and Sothos and loot the required amulet piece.")
add(84330,"Добудь некротический рунический камень у Малека Бледного. Затем найди разлагающееся тело дворфа у Подземного склепа на юго-западе Восточных Чумных земель.",
    "Loot the Necrotic Runestone from Maleki the Pallid, then find the Rotting Dwarf Corpse near the Undercroft in southwestern Eastern Plaguelands.")

-- Dire Maul and outdoor prerequisite items.
add(1193,"Для ремонта ловушки в северной части Забытого Города подготовь ториевый виджет и ледяное масло. Отремонтированную ловушку используют против стражника.",
    "Bring a Thorium Widget and Frost Oil to repair the trap in Dire Maul North. The repaired trap can catch the guard.")
add({5518,5519},"Для костюма огра принеси Кноту 4 рулона рунической ткани, 8 грубой кожи, 2 рунические нити и огрский дубильный раствор.",
    "Bring Knot 4 Bolts of Runecloth, 8 Rugged Leather, 2 Rune Threads and Ogre Tannin for the ogre suit.")
add({5525,7429},"Добудь ключ от оков Гордока в северной части Забытого Города и освободи Кнота. До освобождения закончи нужные услуги и разговоры с ним.",
    "Loot a Gordok Shackle Key in Dire Maul North and free Knot. Finish any services and conversations you need from him before freeing him.")
add(5528,"Поговори с Кригом в северном крыле Забытого Города и выполни предложенную дегустацию. Не атакуй NPC, если планируешь с ним торговать или сдавать задание.",
    "Speak with Kreeg in Dire Maul North for his taste test. Do not attack him if you intend to trade or turn in quests.")
add(5526,"После Алззина подбери осколок сквернита и запечатай в реликварии Чистоты. Верни Рабину именно запечатанный осколок.",
    "After defeating Alzzin, loot a Felvine Shard and seal it in the Reliquary of Purity. Return the sealed shard to Rabine.")
add(7441,"Разговаривай с Пузиллином и следуй за ним по восточному крылу. В конце погони победи его и забери книгу; первый разговор задание не завершает.",
    "Keep talking to Pusillin and following him through the east wing. Defeat him at the end and loot the book; the first conversation is not enough.")
add(7461,"Отключите все пять пилонов западного крыла, убивая их стражей. Затем победите Бессмер'тера и принца Тортелдрина.",
    "Disable all five west-wing pylons by defeating their guardians, then defeat Immol'thar and Prince Tortheldrin.")
add({7481,7482},"В библиотеке Забытого Города найди останки Тельмиуса Сновидца и осмотри их. После зачёта исследования вернись к заказчику.",
    "Find and inspect Telmius Dreamseeker's remains in Dire Maul's library, then return to the quest giver once exploration is credited.")
add(7631,"Для ритуала скакуна нужны специальные предметы Горзиеки. В круге Бессмер'тера поддерживайте ритуал, затем призовите скакуна, победите и поговорите с духом.",
    "Bring Gorzeeki's ritual items. Maintain the ritual in Immol'thar's circle, then summon and defeat the dreadsteed and speak with its spirit.",
    "До похода: колокол, колесо, свеча, чёрный магнит и осколки душ. После очистки круга начни ритуал; когда ритуальный объект гаснет, восстанавливай его чёрным магнитом. После волн используй пергамент призыва. Убийство скакуна — не последний шаг: поговори с духом.",
    "Before the trip: bell, wheel, candle, Black Lodestone and Soul Shards. After clearing the circle, begin the ritual and restore failing objects with the lodestone. After the waves, use the summoning parchment. Speak with the dreadsteed's spirit after the kill.")
add(7643,"Принеси особый корм для лошадей. После Тендриса Древня используйте корм на появившемся духе коня, затем передай ему арканитовый чепрак.",
    "Bring the special horse feed. After Tendris Warpwood, feed the spawned equine spirit, then give it the Arcanite Barding.")
add({8967,8990},"В комнате Алззина восточного крыла Забытого Города используй жаровню призыва. Победи Изалиен, забери часть амулета и вернись к Бодли.",
    "Use the Brazier of Beckoning in Alzzin's room in Dire Maul East. Defeat Isalien, loot the amulet piece and return to Bodley.")
add(1651,"Защити Дафну Стилвелл от волн Братства Справедливости. Вы оба должны пережить бой; после победы поговори с ней снова.",
    "Defend Daphne Stilwell against the Defias waves. Both of you must survive; speak with her again afterward.")
add(1955,"Останься у Табеты и победи демона сферы во время события. После боя поговори с Табетой повторно.",
    "Stay at Tabetha's and defeat the Demon of the Orb during the event, then speak to her again.")
add(3463,"Зайди внутрь каждой из четырёх сторожевых башен и используй факел воздаяния. Проверь отдельный зачёт севера, юга, востока и запада.",
    "Use the Torch of Retribution inside each of the four sentry towers. Check separate north, south, east and west credits.")
add(4726,"Примени Драко-инкарцинатор к детёнышу дракона, затем добудь появившуюся сущность. Повтори до 8 образцов и сохрани прибор для сдачи.",
    "Use the Draco-Incarcinatrix on a dragon broodling, then collect the resulting essence. Repeat for 8 samples and retain the device.")
add(6022,"В Перекрёстке Корина собери 7 образцов живой гнили и сразу переработай ступкой. Образцы исчезают через 10 минут.",
    "Collect 7 Living Rot samples in Corin's Crossing and promptly process them with the Mortar and Pestle. Samples expire after 10 minutes.")
add(6402,"У ворот Штормграда поговори с оруженосцем Роу и попроси вызвать Виндзора. Дождись прибытия маршала.",
    "Speak to Squire Rowe at Stormwind's gates to call Windsor, then wait for the marshal to arrive.")
add(6403,"Иди за Виндзором по Штормграду и защищай его во время события. Дождись окончания сцены; не переходи к следующему этапу раньше зачёта.",
    "Follow Windsor through Stormwind and protect him during the event. Wait for the scene and objective credit to finish.")
add(6570,"В логове Огнебора в Пылевых топях надень амулет драконьего подчинения и поговори с драконом под маскировкой. Не начинай бой.",
    "Equip the Amulet of Draconic Subversion in Emberstrife's den in Dustwallow and speak to him in disguise. Do not attack.")
add(6804,"Используй аспект Нептулона на отравленных элементалях Восточных Чумных земель и собирай диссонирующие наручи. Нужно 12; предмет аспекта тоже сохрани.",
    "Use the Aspect of Neptulon on poisoned elementals in Eastern Plaguelands and collect 12 Discordant Bracers. Keep the aspect item too.")
add(7623,"Купи у Горзиеки зелья Тьмы и используй для прохода через Джеденар. Под действием зелья поговори с лордом Гиблопустом.",
    "Buy Shadowy Potions from Gorzeeki and use them to pass through Jaedenar. Speak to Lord Banehollow while disguised.")
add(7640,"В Долине Ужаса используй кадильницу экзорцизма для вызова духов. Победи 25 появившихся духов и вернись к Грейсону.",
    "Use the Exorcism Censer in Terrordale to reveal spirits. Defeat 25 of them and return to Grayson.")
add(8924,"Ставь эктоплазматический дистиллятор рядом с призраками и убивай их в его области. Собери по 12 эктоплазм в Силитусе, Зимних Ключах и Восточных Чумных землях.",
    "Place the Ectoplasmic Distiller beside spectral undead and kill them within its area. Collect 12 ectoplasms each in Silithus, Winterspring and Eastern Plaguelands.")
add({8929,8930},"У входа в Стратхольм используй сверхмерный детектор призраков и поговори с духом Антиона Хармона.",
    "Use the Extra-Dimensional Ghost Revealer at Stratholme's entrance and speak with Anthion Harmon's ghost.")
add({8960,9032},"В Чёрной горе возле пути к Пику используй сверхмерный детектор призраков. Найди и поговори с Бодли.",
    "Use the Extra-Dimensional Ghost Revealer near the Blackrock Spire approach in Blackrock Mountain, then find and speak with Bodley.")
add(91862,"Добудь ключ у гноллов Гнилошкуров на острове Фенрис. Ключом освободи Люмину; затем подготовься к её сопровождению.",
    "Loot the Fenris Isle Key from Rot Hide gnolls, free Lumina with it and prepare for her escort.")
add(96204,"Сопровождай Люмину из крепости Фенрис и помогай ей пережить нападения. Держись рядом до зачёта побега.",
    "Escort Lumina out of Fenris Keep and help her survive the attacks. Stay nearby until escape credit appears.")
add(92742,"Используй набор проб воды у двух разных колодцев: на ферме Янсена и ферме Мольсена. Проверь обе пробы в журнале.",
    "Use the water-sample kit at both Jansen Stead's and Molsen Farm's wells. Check both samples in the log.")
add(94907,"У проводника в Сумеречном Покрове призови раба Сумрака и используй камень души Эмберхолл для пленения. Нужен захват, не обычное убийство.",
    "Summon a Twilight Thrall at a conduit in Twilight's Shroud and use Amberhall's Soulstone to capture it. Capture, not a normal kill, is required.")
add(95198,"Используй маскировочный набор ШРУ у башни магов Терамора и подслушай разговор Джайны. Оставайся в нужной области до зачёта.",
    "Use the SI:7 Disguise Kit at Theramore's Mage Tower and eavesdrop on Jaina. Stay in the area until credit appears.")

-- Missing / sparse provider texts must be explicit, never a blank imperative.
add(1192,"Собери индуриевую руду и отнеси Поззику на Мерцающую равнину. Для повторной сдачи проверь количество в окне обмена; руда расходуется.",
    "Collect Indurium Ore and deliver it to Pozzik on the Shimmering Flats. Check the repeatable turn-in quantity in the quest window; the ore is consumed.")
add(2361,"После восстановления ожерелья поговори с Талвашем и забери результат. Это заключительный обмен цепочки Ульдамана.",
    "After restoring the necklace, speak to Talvash and collect the result. This is the final Uldaman necklace exchange.")
add({96376,96377,96379},"Сохрани ящик с документами после тайника Мейсона. Выбери одного получателя государственных секретов; варианты сдачи не нужно выполнять все подряд.",
    "Keep the Document Box after Mason's treasure. Choose one State Secrets recipient; the alternative turn-ins are not all required.")
add(96246,"Повторяемая сдача сумок Чёрной Пасти Эккалу. Точное количество проверяй в окне задания; не выбрасывай сумки после первого обмена.",
    "Repeatable Blackmaw Pouch turn-in to Ekkal. Check the quest's exact quantity and retain extra pouches for further exchanges.")
add(92067,"В базе нет подтверждённого описания механики Feeding Time!. Открой текст принятого задания; до подтверждения места и условий маршрут не строится.",
    "Feeding Time! has no confirmed mechanic description in the database. Read the accepted quest; no location or conditions are invented.")
add(8555,"После видения поговори с Анахроносом у Пещер Времени. Он откроет направления к Эраникусу, Ваеластразу и Азурегосу для цепочки скипетра.",
    "After the vision, speak to Anachronos at the Caverns of Time. This opens the Eranikus, Vaelastrasz and Azuregos branches of the scepter chain.")
add(78699,"Разбойничий маршрут между Кладбищем и Библиотекой монастыря: маскировка → украденный ключ → письмо → тайник → реликварий.",
    "Rogue route between the monastery Graveyard and Library: disguise → pickpocket key → letter → coffer → reliquary.",
    "1. Возьми форму послушника в сундуке конюшен перед монастырём.\n2. В Кладбище укради ключ у Scarlet Scryer.\n3. В Библиотеке открой личный почтовый ящик в Атенеуме.\n4. По письму вернись в Кладбище: сядь на скамью между статуями, затем найди каменный сундук в северном мавзолее и забери ключ реликвария.\n5. В Библиотеке открой запертый реликварий в Галерее сокровищ и забери глаз.",
    "1. Take the initiate uniform from the stables outside.\n2. Pickpocket a Scarlet Scryer in the Graveyard.\n3. Unlock the personal letterbox in the Library's Athenaeum.\n4. Follow the letter: sit between the Graveyard statues, then loot the coffer in the northern mausoleum for the Reliquary Key.\n5. Open the locked reliquary in the Library's Gallery of Treasures and take the eye.")
add(86814,"В крепости Легаши в Азшаре установи боевое знамя Древобрюхов в круге призыва. Победи принца Халанокса и доложи Рагероару в Урсолане.",
    "Plant the Timbermaw War Banner in the summoning circle at Legashi Stronghold, Azshara. Defeat Prince Halanox and report to Rageroar in Ursolan.",
    "Опубликованный путь подготовки: Legashi Threat → поручения Корсы (Master Feardred, Thinning Their Forces, спасение Граала Later, Satyr) → Return to Rageroar → Timbermaw Reinforcements: Горн Одноглазый в крепости Древобрюхов → Chieftain Bloodmaw: вождь в деревне Сквернолапов, принеси его палицу Горну → Blackmaw Counter-Offensive: знамя в круге Халанокса → Blackmaw Reclamation в данже.\nВ установленной базе ранние связи неполны: доступность сверяется с реальным предложением NPC, а не предполагается по этому списку.",
    "Published preparation: Legashi Threat → Korsa's tasks (Master Feardred, Thinning Their Forces, Graal's escort Later, Satyr) → Return to Rageroar → Timbermaw Reinforcements: Gorn One Eye in Timbermaw Hold → Chieftain Bloodmaw in Felpaw Village, bring his mace to Gorn → Blackmaw Counter-Offensive: banner in Halanox's circle → Blackmaw Reclamation in the dungeon.\nEarly links are incomplete in the installed database; this list does not invent NPC availability.")
add(96776,"За водопадами Мародона найди зал белых кристаллов. Сияние Ан'ше лежит у Оползня, каменного босса, в верхней части этого зала; подбери кристалл.",
    "Beyond Maraudon's falls, find the white-crystal chamber. An'she's Radiance is by Landslide, the stone boss, at the chamber's high point; pick up the crystal.")
add(82084,"Материалы книги собираются в трёх местах: перо совуха — Внутренние земли, 5 смолы Зукк'аш — Фералас, 8 папирусов — зомби Зул'Фаррака.",
    "Spellbook materials come from three areas: owlbeast quill in Hinterlands, 5 Zukk'ash Resin in Feralas, and 8 papyrus from Zul'Farrak zombies.")

-- Notes do not create DungeonSteps: those are structural routing adapters.
-- Guide.Brief uses a summary only when precise live guidance is unavailable.
