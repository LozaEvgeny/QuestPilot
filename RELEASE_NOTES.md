QuestPilot 0.10.33-public — mage quests, class rewards and party quest guidance.

- Horde mage class quests: 71 quests from QuestieDB 1.1.11 grouped into 48 cards, with rewards, item/spell tooltips, prerequisites and step-by-step explanations in Russian and English.
- Correct guidance through unfinished objectives, including the two Items of Power branches and the /beckon interaction. NPC previews and targeting follow the current objective.
- Includes the intervening updates: 173 paladin quests in 48 cards, quest selection from the map, and opt-in party quest guidance. Each player follows their own quest-log progress; both players need the same addon version.

## Русский

- Все 71 классовое задание мага Орды из текущей QuestieDB 1.1.11, сгруппированные в 48 карточек. Добавлены награды с подсказками при наведении, условия и пояснения к этапам.
- Учтены отдельные ветви «Предметов Силы», использование предметов и взаимодействие /beckon. Модель и выбор NPC соответствуют текущей цели.
- Включены предыдущие обновления: 173 паладинских задания, выбор принятого квеста на карте и добровольное совместное ведение по квестам через кнопку «Вместе». Прогресс у каждого игрока свой; версия аддона должна совпадать.

Download **QuestPilot.zip**, close WoW, replace the `QuestPilot` folder in `_forever_/Interface/AddOns/`, and fully restart. Keep WTF/SavedVariables. Install the Forever edition of QuestieDB separately for full quest/NPC data. These are database coverage counts, not a promise that every quest is available to every race, level or server phase.

The purchased Goldguide catalog and its maps are not included. The Farming page still offers custom map waypoints.

Скачай **QuestPilot.zip**, закрой WoW, замени только папку аддона и полностью перезапусти игру: добавлены новые модули. Настройки WTF/SavedVariables сохраняются. Язык: `/qp language ru`, `/qp language en` или настройки. Автообновления внутри игры нет; постоянная ссылка на загрузку ведёт на свежий опубликованный релиз.

Validation: Lua 5.1 regression tests, cold-start UI checks for enUS/enGB/ruRU and saved language overrides, mage provider checks in Russian/English, and ZIP checksum verification. Live in-game rendering has not been rechecked for this public package.
