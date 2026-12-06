-- Acquisition locations for the existing three curated Enhancement sets.
-- Item/source IDs come from the same reviewed catalog as Data/BestInSlot.lua.
-- Quest rewards are never represented as boss loot. No percentages or pins are inferred.
local _,Q=...
Q.DungeonBiSSources={
    brd={
        {id=11662,npc=9030,ru="Ок'тор Разрушитель",en="Ok'thor the Breaker",where="Арена: случайный противник Ок'тор Разрушитель."},
        {id=11815,npc=9019,ru="Император Дагран Тауриссан",en="Emperor Dagran Thaurissan",where="Император Дагран Тауриссан, конец подземелья."},
        {id=12549,kind="trash",where="Обычные противники Глубин Чёрной горы. BoE: можно также купить на аукционе."},
    },
    spire={
        {id=22321,npc=9568,ru="Властитель Змейталак",en="Overlord Wyrmthalak",where="Нижний Пик: Властитель Змейталак."},
        {id=12927,npc=9816,ru="Пиростраж Созерцатель Углей",en="Pyroguard Emberseer",where="Верхний Пик: Пиростраж Созерцатель Углей."},
        {id=13098,npc=10363,ru="Генерал Драккисат",en="General Drakkisath",where="Верхний Пик: Генерал Драккисат."},
        {id=16673,kind="trash",where="Обычные противники Пика Чёрной горы. BoE: можно также купить на аукционе."},
        {id=13965,kind="quest",quest=4974,stages={4903,4974},where="Квестовая награда «За Орду!». Сначала «Приказ полководца» в Нижнем Пике (три босса и бумаги), затем Эйтригг и Ренд в Верхнем Пике. Награду выбирают у Тралла."},
    },
    stratholme={
        {id=13340,npc=10440,ru="Барон Ривендер",en="Baron Rivendare",where="Крыло нежити: Барон Ривендер."},
        {id=15411,kind="quest",quest=5944,stages={5848},where="Этап «Символ семейной любви»: картина в живом крыле Стратхольма. Знак Фордринга — финальная награда цепочки Тириона после сопровождения в Дольном Очаге, а не добыча в данже."},
    },
    scholomance={
        {id=13944,npc=1853,ru="Темный магистр Гандлинг",en="Darkmaster Gandling",where="Темный магистр Гандлинг."},
        {id=16671,kind="trash",where="Обычные противники Некроситета. BoE: можно также купить на аукционе."},
        {id=20133,kind="quest",quest=8258,stages={8258},where="Классовая цепочка шамана: «Угроза Темного Губителя» в Некроситете. Вызови Темного Терзателя кристаллом в Главном склепе (Великой Костнице) и забери его голову. Перчатки выбирают при сдаче Сагорну в Оргриммаре; альтернативный шлем из того же задания одновременно не получить."},
    },
    diremaul={{id=18375,npc=11486,ru="Принц Тортелдрин",en="Prince Tortheldrin",where="Западное крыло: Принц Тортелдрин."}},
    maraudon={{id=17713,npc=12201,ru="Принцесса Терадрас",en="Princess Theradras",where="Принцесса Терадрас."}},
    blackmaw={{id=280056,npc=247206,ru="Бесаан Бесноватый",en="Impaan the Imprisoner",where="Бесаан Бесноватый."}},
    zf={{id=9533,kind="quest",quest=2768,stages={2768},where="Квест «Изыскательский стержень»: событие пирамиды и сержант Блай. Кольцо выбирают при сдаче в Прибамбасске."}},
}
-- QuestieDB's class sort has no outdoor objective point. The objective text and
-- DungeonMechanics both place this summoned encounter inside Scholomance.
local step=Q.DungeonSteps[8258] or {};Q.DungeonSteps[8258]=step
step.inside={objective=true};step.startDungeon="scholomance";step.instructions=step.instructions or {}
step.instructions.objective={ru="В Некроситете установи гадальный кристалл в Главном склепе (Великой Костнице). Переживи волны духов, победи Темного Терзателя и забери его голову. Вернись к Сагорну в Оргриммар; для комплекта выбери Рукавицы Небесной ярости.",
    en="In Scholomance, use the Divination Scryer in the Great Ossuary. Defeat the spirit waves and Darkreaver, loot his head, then return to Sagorne in Orgrimmar. Choose Skyfury Gauntlets for this set."}
