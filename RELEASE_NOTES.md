QuestPilot 0.10.34-public — built-in Toxic Skullcap vendor guidance.

- Unending Torment now routes to Tawny Grisette while Toxic Skullcap is still missing, instead of the generic quest pin in Undercity.
- The tracker and quest hint show the vendor's 3D preview and the existing Target NPC button. Buying the item removes the vendor from the current objective; real quest-log readiness still controls turn-in guidance.
- The location is labelled as a patrol landmark on the upper Trade Quarter ring near the flight master, because the vendor moves.

## Русский

- На этапе сбора реагентов «Неизбывных мучений» маршрут ведёт к Шатенн Гризетт, пока не куплена ядовитая черепоганка. Ручной ввод координат не нужен.
- В трекере и подсказке доступны модель продавщицы и кнопка «Выбрать цель». После зачёта покупки эта цель убирается; сдача задания определяется журналом игры.
- Указано, что продавщица ходит по верхнему кольцу Торгового квартала у распорядителя полётов, а метка показывает ориентир её маршрута.

Download **QuestPilot.zip** and replace only `QuestPilot` in `_forever_/Interface/AddOns/`. Keep WTF/SavedVariables. This update changes existing modules only: `/reload` loads it after installation. Install the Forever edition of QuestieDB separately for full quest/NPC data.

The purchased Goldguide catalog and its maps are not included. The Farming page still offers custom map waypoints.

Скачай **QuestPilot.zip** и замени только папку `QuestPilot` в `_forever_/Interface/AddOns/`. Настройки WTF/SavedVariables сохраняются. Новых модулей нет: после установки достаточно `/reload`. Автообновления внутри игры нет.

Validation: Lua 5.1 regressions, Russian/English provider checks for the vendor and dungeon route, NPC preview/target transition and stale-click rejection, public locale and party-sync checks, installation and release ZIP hashes. Live in-game rendering has not been rechecked for this release.
