QuestPilot 0.10.30-public — first public English/Russian build.

- Quest and class-chain guidance, dungeon preparation, Hyjal chains, and equipment goals.
- English/Russian UI with automatic language selection and `/qp language en|ru|auto`.
- English US/UK exact NPC targeting, with names following the game client.
- Optional QuestieDB, Shortest Path Forever, and ForeverDungeonJournal integrations.

Download **QuestPilot.zip**, close WoW, replace the `QuestPilot` folder in `_forever_/Interface/AddOns/`, and restart. Keep WTF/SavedVariables. Install the Forever edition of QuestieDB separately for full quest/NPC data.

The purchased Goldguide catalog and its maps are not included. The Farming page still offers custom map waypoints.

Автообновления внутри игры нет: скачивайте новый ZIP по той же ссылке Releases. Русский и английский переключаются в настройках или командой `/qp language ru` / `/qp language en`, затем `/reload`.

Validation: Lua 5.1 regression tests, cold-start UI checks for enUS/enGB/ruRU and saved language overrides, and ZIP checksum verification. Live in-game rendering has not been rechecked for this public package.
