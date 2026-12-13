QuestPilot 0.10.38-public — Auctionator reagent shopping strings.

- Crafting cards have a Buy reagents button. Choose 1–99 crafts, optionally subtract the current character’s bag/bank stock, then copy one Auctionator import string with exact names and quantities.
- Common vendor supplies are listed separately instead of entering the AH list. Repeated reagent IDs are combined before inventory subtraction. No purchases, AH searches or automatic list edits occur.
- Reagent requirements are read freshly from the client. Missing names/materials block incomplete exports; stock/cache changes update the preview, and switching recipes closes stale windows.
- Verified against the installed Auctionator 359 import/export and search parser in an isolated runtime, plus private/public Lua, locale, party-sync and release checks. In-game visual rendering remains unverified.

## Русский

- В карточке крафта появилась кнопка «Купить реагенты»: 1–99 изготовлений, учёт своих сумок/банка по желанию, строка импорта Auctionator с названиями и количествами.
- Нитки, красители и другие проверенные материалы торговца вынесены в отдельный список. Повторяющиеся реагенты объединяются до вычитания запасов. Покупки и изменение списков выполняет сам игрок.
- Старые сохранённые составы не используются. Неполные данные не превращаются в готовый импорт; окно обновляется после загрузки названий и изменения запасов, закрывается при смене карточки.

From 0.10.37 use `/reload`, then `/qp craft` → choose an item → **Buy reagents** → copy with Ctrl+C → Auctionator Shopping > Import.

С версии 0.10.37 достаточно `/reload`, затем `/qp craft` → выбери вещь → **Купить реагенты** → Ctrl+C → Auctionator **Покупка → Импорт**.
