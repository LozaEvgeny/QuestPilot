QuestPilot 0.10.36-public — equipment and crafting journal.

- New Catalog tab: Raids, PvP, Rewards and Crafting. Browse item cards with native tooltips, acquisition sources and requirements.
- Filter by class, specialization, equipment category, character level, ownership or text. These are conservative relevance filters, not a BiS ranking; items with unavailable stats remain visible.
- Raids, battleground rewards, honor sets and faction rewards read the installed ForeverDungeonJournal. Its reals and tier-set pages open through explicit buttons. Optional providers and their databases are not bundled.
- Crafting lists recipes supplied by opened profession windows and saved Mastercraft observations, with reagents and known learning sources. Open each profession to populate its catalog; unlearned recipes appear when the client supplies them. This is not a complete bundled recipe database.
- Confirmed source NPCs share QuestPilot's model preview and guarded target marker. Browsing does not change the active route.

## Русский

- Новая вкладка «Каталог»: «Рейды», «PvP», «Награды», «Крафт». У вещей есть подсказки при наведении, источник и условия получения.
- Фильтры по классу, специализации, категории экипировки, уровню, наличию вещи и текстовый поиск. Это отбор по пригодности, не рейтинг BiS; неизвестные характеристики не скрывают предмет.
- Рейды, поля боя, честь и репутационные награды берутся из установленного ForeverDungeonJournal. Реалы и комплекты открываются кнопкой в самом журнале.
- Рецепты появляются после открытия профессии; также используются сохранённые наблюдения Mastercraft. Видны реагенты и известный источник обучения. Неизученные рецепты добавляются, если их предоставляет клиент; полнота зависит от доступных данных.
- Для подтверждённых NPC доступны общие 3D-просмотр и выбор цели. Просмотр каталога не меняет маршрут.

Download **QuestPilot.zip**, close WoW, and replace only `QuestPilot` in `_forever_/Interface/AddOns/`. Keep WTF/SavedVariables. **Restart WoW** to register the new TOC modules.

Скачай **QuestPilot.zip**, закрой игру и замени только папку `QuestPilot` в `_forever_/Interface/AddOns/`. Настройки сохраняются. **Полностью перезапусти WoW**, чтобы загрузились новые модули.

Shortcuts: `/qp catalog`, `/qp raids`, `/qp pvp`, `/qp rewards`, `/qp craft`.

Validation: private/public Lua regressions, optional provider and recipe scanner cases, filters and stale NPC protection, public locales, party sync, package and installed-file hashes. Live in-game rendering remains unverified.
