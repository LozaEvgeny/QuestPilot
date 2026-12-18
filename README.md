# QuestPilot for WoW Forever

English and Russian quest, class-chain, and dungeon navigation for WoW Forever.

**[Download QuestPilot.zip](https://github.com/LozaEvgeny/QuestPilot/releases/latest/download/QuestPilot.zip)** · **[All releases](https://github.com/LozaEvgeny/QuestPilot/releases)** · **[Report a problem](https://github.com/LozaEvgeny/QuestPilot/issues)**

## Install / update

1. Download **QuestPilot.zip** from Releases (not GitHub's automatic Source code archive).
2. Close WoW. Extract the `QuestPilot` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. If updating, back up and replace the old `QuestPilot` folder. Keep `WTF` and your SavedVariables.
4. Restart WoW, enable QuestPilot in the AddOns list, and enter `/qp`.

Install the Forever build of [QuestieDB](https://github.com/Questie/QuestieDB/releases) separately for general quest data and NPC coordinates. Without it, live quest-log information and built-in guidance remain available with reduced coverage. Shortest Path Forever and ForeverDungeonJournal are optional integrations; they are not bundled.

The tested client interface is **16001**. This is an early public build; in-game behavior can differ across client and server updates.

## What is included

- Quest-log guidance and adaptive routes.
- Class adventures, dungeon preparation, prerequisite chains, and turn-ins.
- Horde mage quest chains with rewards and item/spell tooltips; expanded paladin quests.
- [Opt-in party quest guidance](docs/PARTY_SYNC.md) via the Together button, with each player's own progress.
- Hyjal chains, equipment goals, and dungeon loot sources.
- [Undercity reputation itinerary for Horde hunters, levels 29–60](docs/UNDERCITY_ROUTE.md), including Skyborne. Open `/qp undercity` for leveling, early-zone catch-up, optional group quests and cloth donations.
- Equipment Catalog: raids, PvP and faction rewards from the optional ForeverDungeonJournal. The Crafting page focuses on equipment made from Merchant's Favor recipes, with vendor locations, recipe prices, materials and class/spec filters. It works without profession scans; the current client supplies materials when available. Open `/qp catalog` or `/qp craft`.
- NPC model previews and click-to-target controls, with client combat restrictions.
- Custom map waypoints and optional pathfinding integration.
- English/Russian UI: Settings → Interface language, or `/qp language en`, `/qp language ru`, `/qp language auto`; then `/reload`.

Quest names and exact NPC targeting names follow the game client even when the interface language differs.

**The purchased Goldguide catalog and its maps are not included.** The Farming page explains this and still offers custom waypoints. This public package does not contain the author's personal data or settings.

## Установка и обновления

Скачай **QuestPilot.zip** по ссылке сверху, закрой игру и распакуй папку `QuestPilot` в `_forever_/Interface/AddOns/`. При обновлении замени только папку аддона; `WTF` и настройки персонажа сохраняются. Полностью перезапусти WoW и введи `/qp`.

Для полной базы заданий и координат отдельно установи Forever-версию **QuestieDB**. Язык выбирается автоматически; вручную: `/qp language ru` или `/qp language en`, затем `/reload`.

Маршрут охотника через репутацию Подгорода: `/qp undercity` → режим → «Начать маршрут Подгорода». Поддерживает небеснорождённых, сданные задания и предквесты. Для версии 0.10.40 полностью перезапусти клиент: добавлены новые модули.

Вкладка «Каталог» содержит рейды, PvP и награды из установленного ForeverDungeonJournal. Раздел «Крафт» показывает экипировку по рецептам за торговые обязательства: цену рецепта, продавца, требования и материалы. Каталог доступен сразу; актуальные материалы запрашиваются у клиента. Команды: `/qp catalog`, `/qp craft`.

Каталог купленного Goldguide и его иллюстрации в публичную версию не входят. Остальные перечисленные функции и собственные точки на карте доступны.

## Development

Requires Python 3.10+ and the pinned test dependencies:

```text
python -m pip install -r requirements-dev.txt
python -X utf8 tools/build_english.py
python -X utf8 tools/test.py
python -X utf8 tools/test_public_locales.py
python -X utf8 tools/test_party_sync.py
python -X utf8 tools/package.py
```

The package builder creates a versioned archive and `dist/QuestPilot.zip`. Test checks use Lua 5.1 and a mocked game UI; live in-game rendering is not covered. See [publishing updates](docs/UPDATES.md).

## Licenses

The separately written QuestPilot code is [MIT](LICENSE). The adapted public RestedXP route data in `QuestPilot/Data/OpenRoutes.lua` is **CC BY-NC-SA 4.0**, with attribution and the full license in `QuestPilot/licenses/`. It is not relicensed as MIT. See [NOTICE](NOTICE.md) and [route provenance](docs/OPEN_ROUTES.md).

QuestPilot is not affiliated with or endorsed by Blizzard, RestedXP, or the authors of its optional dependencies.

Crafting cards now offer **Buy reagents**: a quantity-aware Auctionator import string for 1–99 crafts, optional bag/bank subtraction, and separate vendor supplies. Copy with Ctrl+C, then Shopping > Import in Auctionator. No purchases or list changes happen automatically. From 0.10.37, `/reload` is sufficient.

**Купить реагенты** в карточке крафта: строка для Auctionator с количествами, 1–99 изготовлений, учёт сумок/банка по желанию. Материалы торговца вынесены отдельно. Ctrl+C → Auctionator → Покупка → Импорт. С 0.10.37 достаточно `/reload`.
