QuestPilot 0.10.35-public — farming recommendations by level and current zone.

- The farming recommendation engine prioritizes camps in the player's current zone and compares the author's suggested level with the character's level. Suggestions one level ahead are visible with a difficulty note; spots more than three levels below remain in the full catalog and search.
- The list explains whether a spot is local or in another zone. Changing zone or level refreshes the recommendation selection without changing the active route.
- Opening a card selects its nearest confirmed camp on the current map. An existing active route keeps its chosen camp.
- The public build includes the engine improvements and synthetic regression tests. The purchased personal Goldguide catalog and maps are not distributed; the public Farming page continues to offer custom waypoints.

## Русский

- Рекомендации фарма учитывают текущую зону и близость рекомендованного автором уровня. Места на один уровень вперёд показаны с пояснением; места более чем на три уровня ниже остаются в общем каталоге и поиске.
- В списке видно, находится ли место в твоей зоне. При смене уровня или зоны выбор рекомендации пересчитывается, не меняя активный маршрут.
- Карточка открывает ближайший подтверждённый участок в текущей зоне. Уже выбранный участок активного маршрута сохраняется.
- Публичная сборка содержит изменения движка и тесты. Купленный личный Goldguide и карты в неё не входят; доступны собственные точки на карте.

Download **QuestPilot.zip** and replace only `QuestPilot` in `_forever_/Interface/AddOns/`. Keep WTF/SavedVariables. Existing modules changed: `/reload` loads the update.

Скачай **QuestPilot.zip** и замени только папку `QuestPilot` в `_forever_/Interface/AddOns/`. Настройки сохраняются. После установки достаточно `/reload`.

Validation: private and public Lua regressions, level/zone recommendation cases, nearest-camp and active-route preservation, public locales and party sync, package and installed-file hashes. Live in-game rendering has not been rechecked for this release.
