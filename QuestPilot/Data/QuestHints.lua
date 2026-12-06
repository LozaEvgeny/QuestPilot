local _,Q=...
-- Original short visual guidance, reviewed against QuestieDB and the linked
-- Forever quest pages on 2026-11-17. Diagrams are landmarks, not floor plans.
local function w(ru,en) return {ru=ru,en=en} end
local function node(title,body,icon) return {title=w(title[1],title[2]),body=w(body[1],body[2]),icon=icon} end
local book="Interface\\Icons\\INV_Misc_Book_09"
local map="Interface\\Icons\\INV_Misc_Map_01"
local skull="Interface\\Icons\\Ability_Creature_Cursed_02"
Q.QuestHints={
    [3341]={reviewed="2026-11-18",
        summary=w("Холодонос в названии черепа — Амненнар Хладовей, лич и последний босс Курганов Иглошкурых.",
            "The Coldbringer is Amnennar, the lich and final boss of Razorfen Downs."),
        objective={answer=w("Победи Амненнара Хладовея и забери череп с его тела.",
                "Defeat Amnennar the Coldbringer and loot his skull."),
            where=w("Курганы Иглошкурых / вершина спирального подъёма.","Razorfen Downs / top of the spiral ascent."),
            indoor=true,itemID=10420,npcID=7358,
            tip=w("Одного убийства недостаточно: открой добычу босса и возьми «Череп Холодоноса».",
                "The kill alone is not enough: loot the boss and take the Skull of the Coldbringer."),
            nodes={node({"Курганы Иглошкурых","Razorfen Downs"},{"Иди с группой к последнему боссу","Head for the final boss with your group"},map),
                node({"Спиральный подъём","Spiral ascent"},{"Амненнар стоит наверху","Amnennar waits at the top"},skull),
                node({"Забери череп","Loot the skull"},{"Обыщи тело после боя","Loot his body after the fight"},"Interface\\Icons\\INV_Misc_Bone_02")}}},
    [1051]={
        summary=w("Воррел просит вернуть украденное обручальное кольцо его жене Монике.",
            "Vorrel wants his stolen wedding ring returned to his wife Monika."),
        objective={
            answer=w("Убей Нэнси Вишас и забери обручальное кольцо.","Kill Nancy Vishas and loot the wedding ring."),
            where=w("Альтеракские горы / дом у озера Лордамер, около 32, 33.","Alterac Mountains / lakeside house near 32, 33."),
            tip=w("Кольцо добывается снаружи монастыря. Осмотри дом и пристань; рядом с Нэнси может быть второй противник.",
                "The ring is outside the monastery. Check the house and pier; a second enemy may be nearby."),
            point={mapID=1416,x=.323,y=.328},itemID=5538,npcID=3984,
            nodes={node({"Найди дом","Find the house"},{"Берег озера Лордамер","Shore of Lordamere Lake"},map),
                node({"Нэнси Вишас","Nancy Vishas"},{"Победи и обыщи тело","Defeat her and loot the body"},skull),
                node({"Забери кольцо","Loot the ring"},{"Дальше — к Монике","Then return to Monika"},"Interface\\Icons\\INV_Jewelry_Ring_03")}},
        accept={answer=w("Поговори с Воррелом в Кладбище монастыря.","Talk to Vorrel in the monastery Graveyard."),
            where=w("Кладбище / камера пыточных, возле дознавателя Вишаса.","Graveyard / torture chamber, near Interrogator Vishas."),indoor=true},
        turnin={answer=w("Отдай кольцо Монике Сенгутц на Мельнице Таррен.","Give the ring to Monika Sengutz in Tarren Mill."),
            where=w("Предгорья Хилсбрада / Мельница Таррен.","Hillsbrad Foothills / Tarren Mill.")}},
    [1048]={
        summary=w("Вариматрас поручил уничтожить четырёх предводителей Алого ордена в трёх крыльях монастыря.",
            "Varimathras asks you to defeat four Scarlet leaders across three monastery wings."),
        objective={answer=w("Победи Локси, Герода, Могрейна и Вайтмейн.","Defeat Loksey, Herod, Mograine and Whitemane."),
            where=w("Библиотека > Оружейная > Собор","Library > Armory > Cathedral"),indoor=true,
            tip=w("Пройди все три крыла. Выполненные цели отмечены ниже по журналу; одного убийства Доана для этого квеста недостаточно.",
                "Visit all three wings. Completed objectives are marked from your journal below; killing Doan alone does not finish this quest."),
            nodes={node({"Библиотека","Library"},{"Псарь Локси","Houndmaster Loksey"},skull),
                node({"Оружейная","Armory"},{"Герод","Herod"},skull),
                node({"Собор","Cathedral"},{"Могрейн + Вайтмейн","Mograine + Whitemane"},skull)}},
        turnin={answer=w("Доложи Вариматрасу в Подгороде.","Report to Varimathras in Undercity.")}},
    [1049]={
        summary=w("Ведуну Искателю Истины нужен «Компендиум павших» из монастырской библиотеки.",
            "Sage Truthseeker needs the Compendium of the Fallen from the monastery library."),
        objective={answer=w("Нажми на книгу на полке и забери «Компендиум павших».","Click the book on the shelf and loot the Compendium of the Fallen."),
            where=w("Библиотека / Атенеум, перед коридором к Доану.","Library / Athenaeum, before the corridor to Doan."),indoor=true,itemID=5535,
            tip=w("Ищи выступающий корешок книги на левой полке. Это предмет на полке, а не добыча с босса.",
                "Look for a protruding book spine on the left shelf. Loot the shelf book; it is not a boss drop."),
            nodes={node({"Библиотека","Library"},{"Пройди в Атенеум","Reach the Athenaeum"},map),
                node({"Левая полка","Left shelf"},{"Перед проходом к Доану","Before the passage to Doan"},book),
                node({"Компендиум","Compendium"},{"Нажми и забери книгу","Click and loot the book"},book)}}},
    [1113]={
        summary=w("Фаранеллу нужны 20 сердец последователей Алого ордена для опыта.",
            "Faranell needs 20 hearts from Scarlet Crusaders for his experiment."),
        objective={answer=w("Убивай бойцов Алого ордена и собирай сердца с тел.","Kill Scarlet Crusaders and loot their hearts."),
            where=w("Монастырь Алого ордена / собирай по ходу зачистки.","Scarlet Monastery / collect them while clearing."),itemID=5805,indoor=true,
            tip=w("Проверяй добычу после каждого боя. Нужное количество и остаток показаны в целях задания.",
                "Loot after each fight. Your quest objectives show the required amount and current progress."),
            nodes={node({"Бойцы ордена","Scarlet Crusaders"},{"Убивай вместе с группой","Defeat them with your group"},skull),
                node({"Обыщи тела","Loot the bodies"},{"Забирай сердца Доблести","Collect Hearts of Zeal"},"Interface\\Icons\\INV_Misc_Organ_01"),
                node({"20 сердец","20 hearts"},{"Вернись к Фаранеллу","Return to Faranell"},"Interface\\GossipFrame\\ActiveQuestIcon")}},
        turnin={answer=w("Сдай сердца Фаранеллу в Аптекариуме Подгорода.","Return the hearts to Faranell in Undercity's Apothecarium.")}},
    [1160]={
        summary=w("Для этого этапа испытания Парквелу нужна книга «Истоки угрозы нежити».",
            "For this stage of the test, Parqual needs Beginnings of the Undead Threat."),
        objective={answer=w("Забери раскрытую книгу со стола в боковой комнате.","Loot the open book on the table in the side room."),
            where=w("Библиотека / первая комната слева в Галерее сокровищ.","Library / first room on the left in the Gallery of Treasures."),indoor=true,itemID=5861,
            tip=w("Пройди двор и коридор до Галереи. Освободи комнату от противников и проверь стол; это другая книга, не «Компендиум».",
                "Pass the courtyard and corridor to the Gallery. Clear the room and check the table; this is a different book from the Compendium."),
            nodes={node({"За двором","Past the courtyard"},{"Войди в Галерею сокровищ","Enter the Gallery of Treasures"},map),
                node({"Налево","Turn left"},{"Первая боковая комната","First side room"},map),
                node({"Книга на столе","Book on the table"},{"Забери «Истоки угрозы нежити»","Loot Beginnings of the Undead Threat"},book)}}},
    [1050]={summary=w("Библиотекарю Мае нужна книга «Мифология Титанов».","Librarian Mae needs Mythology of the Titans."),
        objective={answer=w("Забери «Мифологию Титанов» возле скамьи в Библиотеке.","Loot Mythology of the Titans by a bench in the Library."),
            where=w("Библиотека / проход между Галереей сокровищ и Атенеумом.","Library / passage between the Gallery of Treasures and the Athenaeum."),
            indoor=true,itemID=5536,tip=w("Осмотри пол и скамью у стены. Книгу нужно подобрать, она не выпадает из босса.",
                "Check the floor and bench along the wall. Pick up the book; it is not a boss drop.")}},
    [1951]={summary=w("Для магического испытания нужна книга «Обряды силы».","The mage trial requires the book Rituals of Power."),
        objective={answer=w("Забери «Обряды силы» с книжной полки перед Доаном.","Loot Rituals of Power from the bookshelf before Doan."),
            where=w("Библиотека / последний коридор перед комнатой Доана.","Library / last corridor before Doan's room."),indoor=true,itemID=7271,
            tip=w("Проверь выступающие книги на полках. Обычные книги для чтения не заменяют квестовый предмет.",
                "Check books protruding from the shelves. Readable lore books do not replace the quest item.")}},
    [96800]={summary=w("Магу Олвеку нужна книга, которую Доан не вернул в Даларан.","Magus Olvek needs the book Doan never returned to Dalaran."),
        objective={answer=w("Забери красную книгу со стола справа в комнате Доана.","Loot the red book on the right-hand table in Doan's room."),
            where=w("Библиотека / комната последнего босса, чародея Доана.","Library / final boss room, Arcanist Doan."),indoor=true,itemID=273169,
            nodes={node({"Библиотека","Library"},{"Дойди до последней комнаты","Reach the final room"},map),
                node({"Комната Доана","Doan's room"},{"Осмотри стол справа","Check the table on the right"},map),
                node({"Красная книга","Red book"},{"The Lost Magic of the Runemasters","The Lost Magic of the Runemasters"},book)}}},
}
Q.QuestHints[1053]={summary=w("Ролей просит уничтожить четырёх предводителей Алого ордена.","Raleigh asks you to defeat four Scarlet leaders."),
    objective=Q.QuestHints[1048].objective,
    turnin={answer=w("Доложи Ролею Благочестивому в Южнобережье.","Report to Raleigh the Devout in Southshore.")}}
-- Item-started key chain: the dungeon entrance is a separate travel landmark,
-- never a fabricated outdoor position for Tunk. NPC returns use provider data.
for _,data in ipairs({
    {mould=94973,ingredients=94974,item=267137,smith="Креза Темный Шип",smithEN="Kreza Darkthorn",hub="Рог'мар",hubEN="Rog'mar",xy="59.9, 46.0"},
    {mould=94980,ingredients=94981,item=267138,smith="Альфонсо Дюма",smithEN="Alphonse Dumas",hub="Крепость Фархолд",hubEN="Farholde Keep",xy="64.5, 82.0"},
}) do
    local where=w("Лесоречье / "..data.hub..", "..data.xy..". Кузнец: "..data.smith..".",
        "Riverglades / "..data.hubEN..", "..data.xy..". Smith: "..data.smithEN..".")
    local deliver=w("Отнеси форму кузнецу в поселении своей фракции.","Take the mould to the smith at your faction's settlement.")
    local deliveryNodes={node({data.hub,data.hubEN},{data.smith,data.smithEN},map),
        node({"Отдай форму","Hand over the mould"},{"Возьми следующий квест","Accept the next quest"},"Interface\\GossipFrame\\ActiveQuestIcon")}
    local ingredientsNodes={node({"Толстая кожа ×4","Thick Leather ×4"},{"Подготовь до сдачи","Gather before turn-in"},"Interface\\Icons\\INV_Misc_LeatherScrap_08"),
        node({"Железный слиток ×12","Iron Bar ×12"},{"Подготовь до сдачи","Gather before turn-in"},"Interface\\Icons\\INV_Ingot_Iron"),
        node({"Вернись к кузнецу","Return to the smith"},{"Забери ключ","Collect the key"},"Interface\\Icons\\INV_Misc_Key_03")}
    Q.QuestHints[data.mould]={reviewed="2026-11-19",
        summary=w("Начало цепочки на ключ. Форма выпадает внутри данжа; заранее искать выдающего квест NPC не нужно.",
            "Start of the key chain. The mould drops inside the dungeon; no quest giver is needed before the run."),
        accept={answer=w("Нажми форму правой кнопкой в сумке. Если формы ещё нет — убей Тунка у кузницы внутри Крол'дока и забери её.",
                "Right-click the mould in your bags. If you do not have it yet, defeat Tunk at the forge inside Krol'dok and loot it."),
            where=w("Тунк (Tunk) — кузница северо-восточнее Ашки. Вход в данж: Лесоречье, 39, 39.",
                "Tunk — forge northeast of War Handler Ashka. Dungeon entrance: Riverglades, 39, 39."),
            indoor=true,itemID=data.item,nodes={
                node({"Вход в данж","Dungeon entrance"},{"Лесоречье, 39, 39","Riverglades, 39, 39"},map),
                node({"Тунк / кузница","Tunk / forge"},{"Северо-восточнее Ашки","Northeast of Ashka"},skull),
                node({"Начни задание","Start the quest"},{"Нажми форму в сумке","Right-click the mould in bags"},"Interface\\Icons\\INV_Misc_Key_03")}},
        objective={answer=deliver,where=where,nodes=deliveryNodes},
        turnin={answer=deliver,where=where,nodes=deliveryNodes}}
    Q.QuestHints[data.ingredients]={reviewed="2026-11-19",
        summary=w("Продолжение после сдачи формы. Награда — ключ для короткого пути внутри Крол'дока; для первого похода он не нужен.",
            "Follow-up after handing over the mould. The key opens a shortcut inside Krol'dok; it is not required for the first run."),
        accept={answer=w("Сначала сдай «Крол'докскую форму», затем возьми у этого кузнеца «Главные ингредиенты».",
                "Turn in Krol'dok Moulding, then accept Key Ingredients from the same smith."),where=where,nodes=deliveryNodes},
        objective={answer=w("Принеси кузнецу 4 толстых кожи и 12 железных слитков. Материалы можно подготовить до похода.",
                "Bring the smith 4 Thick Leather and 12 Iron Bars. You can prepare them before the dungeon run."),where=where,nodes=ingredientsNodes},
        turnin={answer=w("Отдай кузнецу материалы и забери ключ.","Hand the materials to the smith and collect the key."),where=where,nodes=ingredientsNodes}}
end
for id,row in pairs(Q.QuestHints) do
    row.source="https://www.wowhead.com/forever/quest=" .. id
    row.reviewed=row.reviewed or "2026-11-17"
    -- Navigation and hint cards share reviewed stages. In particular, a book
    -- inside a wing must never become an outdoor waypoint when Follow is used.
    local step=Q.DungeonSteps[id] or {}
    step.instructions=step.instructions or {};step.inside=step.inside or {};step.points=step.points or {}
    for _,action in ipairs({"accept","objective","turnin"}) do
        local stage=row[action]
        if stage then
            if not step.instructions[action] and stage.answer then
                step.instructions[action]=w(stage.answer.ru .. (stage.where and ("\n"..stage.where.ru) or ""),
                    stage.answer.en .. (stage.where and ("\n"..stage.where.en) or ""))
            end
            if stage.indoor then step.inside[action]=true end
            if stage.point and not step.points[action] then
                local p=Q.Util.Copy(stage.point);p.source=row.source;p.confidence="published"
                step.points[action]={p}
            end
        end
    end
    Q.DungeonSteps[id]=step
end
