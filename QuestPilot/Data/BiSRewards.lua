local _,Q=...
-- Item/quest links and chain prerequisites audited with Forever QuestieDB 1.1.7.
-- These are acquisition guides, not completion flags or automatic reward choices.
Q.BiSRewardData={
    [19120]={quest=7862,ids={7862},difficulty="Открытый мир: Джинта'Алор; на низком уровне пригодится группа.",
        summary="Возьми задание с плаката в деревне Сломанного Клыка, Внутренние земли. Убей по 20 берсерков, тёмных охотников, кровопийц и пожирателей душ Порочной Ветви. Сдай старейшине и выбери Руну капитана стражи."},
    [11862]={quest=4300,ids={4300},difficulty="Открытый мир: равазавры в Ун'Горо. Подземелье не нужно.",
        summary="Возьми «Костяные клинки» у Джес'римона в Оргриммаре. Собери 8 белых когтей равазавра в Ун'Горо и вернись за Кольцом Белой Кости."},
    [9533]={quest=2768,ids={2768},difficulty="Зул'Фаррак: группа, событие пирамиды и сержант Блай.",
        summary="До похода возьми «Изыскательский стержень» у главного инженера Чепухастера в Прибамбасске. После события пирамиды забери стержень у сержанта Блая. Вернись к Чепухастеру и выбери Кольцо Масонского братства."},
    [13965]={quest=4974,ids={4903,4941,4974},difficulty="Сначала нижний, затем верхний Пик Чёрной горы. Нужна группа.",
        summary="Клинозуб в Каргате → «Приказ полководца» в LBRS → Эйтригг и Тралл в Оргриммаре → «За Орду!», голова Ренда в UBRS. У Тралла выбери Пластита Чернорука. Для этой вещи продолжать весь допуск к Ониксии не нужно."},
    [15411]={quest=5944,ids={5542,5543,5544,5742,5781,5845,5846,5848,5861,5862,5944},parallel={5542,5543,5544},
        difficulty="Длинная цепочка Тириона: Стратхольм по ходу цепочки, сопровождение в Дольном Очаге в конце.",
        summary="Возьми сразу три начальных задания Тириона в Восточных Чумных землях. Затем молот, знамя, Ренфри и картина в Стратхольме; Миранда даст маскировку для встречи с Таэланом. Закончи сопровождение «Во сне» и выбери Знак Фордринга."},
}
Q.BiSHotfix={date="05.12.2026",url="https://us.forums.blizzard.com/en/wow/t/class-tuning-incoming-%E2%80%93-december-4-7/2438971/1",
    text="Объявление 04.12: Оружие Водоворота 5/5 даст +9% меткости заклинаний и +15% урона Молнии за заряд. На 05.12 применение к шаману не подтверждено; волны обновления — 4 и 7 декабря. Это не меткость ударов оружием. Комплекты — стартовые рекомендации, новый DPS-рейтинг не симулировался."}

local function words(ru,en) return {ru=ru,en=en or Q.Locale.english[ru] or ru} end
local function npc(id,ru,en,map,x,y)
    return {mapID=map,x=x/100,y=y/100,entity="Npc",entityID=id,npcNames={ruRU=ru,enUS=en},confidence="transferred",source="QuestieDB 1.1.7"}
end
local tirion=npc(1855,"Тирион Фордринг","Tirion Fordring",1423,5.16,35.57)
local renfry=npc(11936,"Художница Ренфри","Artist Renfray",1422,65.77,75.37)
local myranda=npc(11872,"Миранда Колдунья","Myranda the Hag",1422,50.79,77.85)
local taelan=npc(1842,"Верховный лорд Телан Фордринг","Highlord Taelan Fordring",1422,42.02,14.79)
local lord=npc(12126,"Лорд Тирион Фордринг","Lord Tirion Fordring",1422,53.95,24.45)
local function step(id,work,points,inside)
    local s=Q.DungeonSteps[id] or {};Q.DungeonSteps[id]=s
    s.reviewedDungeon=true;s.instructions=s.instructions or {};s.instructions.objective=words(work)
    s.points=s.points or {};for action,point in pairs(points or {}) do s.points[action]={point} end
    if inside then s.inside={objective=true};s.startDungeon=inside end
    return s
end
for _,id in ipairs({5542,5543,5544}) do
    local s=Q.DungeonSteps[id] or {};Q.DungeonSteps[id]=s;s.points=s.points or {}
    s.points.accept={tirion};s.points.turnin={tirion}
end
step(5742,"Поговори с Тирионом и выслушай его рассказ до отметки выполнения в журнале.",{accept=tirion,objective=tirion,turnin=tirion})
step(5781,"В Крипте на юге Восточных Чумных земель найди могилу Таэлана, взаимодействуй с насыпью, разберись с появившимися противниками и забери молот. Вернись к Тириону.",{accept=tirion,turnin=tirion})
step(5845,"Найди символ утраченной чести в Северном доле на северо-востоке Восточных Чумных земель. Забери предмет и вернись к Тириону.",{accept=tirion,turnin=tirion})
step(5846,"Найди художницу Ренфри на острове Каэр Дарроу в Западных Чумных землях. Поговори с ней и возьми продолжение.",{accept=tirion,objective=renfry,turnin=renfry})
step(5848,"В Стратхольме, в Бастионе Алого ордена, найди картину «Символ семейной любви» за картиной с двумя лунами. Забери её и вернись к Тириону в Восточные Чумные земли.",{accept=renfry,turnin=tirion},"stratholme")
step(5861,"Отнеси подарок Тириона Миранде Колдунье у гробницы Утера в Западных Чумных землях.",{accept=tirion,objective=myranda,turnin=myranda})
step(5862,"Поговори с Мирандой и получи Алую иллюзию. Под маскировкой пройди в крепость Марденхольд в Дольном Очаге и отнеси подарок Таэлану. Не начинай бой по дороге; при потере маскировки вернись к Миранде.",{accept=myranda,objective=taelan,turnin=taelan})
step(5944,"Сопровождай Таэлана из Дольного Очага и защищай его. Дождись конца события и появления лорда Тириона. Не уходи после сюжетной схватки: проверяй завершение в журнале, затем выбери Знак Фордринга.",{accept=taelan,turnin=lord})
step(2768,"В Зул'Фарраке освободи пленников на пирамиде и переживи волны. После события поговори с сержантом Блаем о стержне, победи его и обыщи. Стержень верни Чепухастеру в Прибамбасск.",nil,"zf")
step(4300,"Убивай равазавров в Ун'Горо и собери 8 белых когтей равазавра. Вернись к Джес'римону в Оргриммар. Это полевой квест, не Глубины Чёрной горы.")
step(7862,"В Джинта'Алоре убей по 20 берсерков, тёмных охотников, кровопийц и пожирателей душ Порочной Ветви. Следи за четырьмя счётчиками. Затем вернись к старейшине в деревню Сломанного Клыка.")
-- Explicit identity for dialogue/escort objectives that have no kill objective.
Q.BiSRewardActors={[5742]=tirion,[5846]=renfry,[5861]=myranda,[5862]=taelan,[5944]=taelan,
    [4941]=npc(3144,"Эйтригг","Eitrigg",1454,34.6,38.6)}
-- Their special flags describe the reviewed dialogue/escort objectives, not an
-- additional rank/specialization gate. Keep all explicit prerequisites/levels.
for _,id in ipairs({5742,5944}) do
    Q.DungeonFactNotes[id]={otherRequirements=false,source="https://www.wowhead.com/forever/quest="..id,confidence="published"}
end
