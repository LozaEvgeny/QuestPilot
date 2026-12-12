QuestPilot 0.10.37-public — Merchant's Favor equipment crafting.

- Corrected the Crafting page to show equipment made from recipes sold for Merchant's Favor at the trading camps. The generic profession list, keys, rods, supplies, bags and certifications are no longer shown there.
- Covers 233 equipment recipes across tailoring, leatherworking, blacksmithing, enchanting and engineering.
- The reviewed equipment catalog is available without Mastercraft or a prior profession scan. Materials come only from the current client, avoiding outdated pre-hotfix saved counts; observations may identify learned recipes.
- Each card separates the recipe's currency price from crafting materials, shows its vendor/location and requirements, and provides a dedicated native recipe tooltip. Mage browsing starts with tailored equipment.
- Preserves class/spec, level, slot, ownership and text filters. Shared NPC preview/map/target controls remain reference-only and reject stale selections.

## Русский

- «Крафт» теперь содержит экипировку по рецептам за торговые обязательства из торговых лагерей. Общий список профессий, отмычки, жезлы, расходники, сумки и сертификаты в этом разделе больше не показываются.
- Добавлены 233 рецепта экипировки: портняжное, кожевенное, кузнечное и инженерное дело, а также оружие/реликвии из наложения чар.
- Каталог доступен сразу, без сканов и Mastercraft. Материалы берутся из текущего клиента: старые сохранённые количества до хотфикса больше не используются.
- В карточке отдельно показаны цена рецепта в обязательствах и материалы для изготовления, продавец с координатами, требования. Для рецепта есть своя игровая подсказка. Маг начинает просмотр с портняжной экипировки.
- Фильтры и проверка наличия вещей сохранены. 3D-просмотр, карта и выбор NPC используют общие проверки и не меняют маршрут.

Download **QuestPilot.zip**, close WoW, and replace only `QuestPilot` in `_forever_/Interface/AddOns/`. Keep WTF/SavedVariables. **Restart WoW** to register new modules; then `/qp craft`.

После установки **полностью перезапусти WoW**, затем введи `/qp craft`. Настройки и маршруты сохраняются.

Validation: private/public Lua regressions, merchant membership and non-equipment exclusion, recipe prices/materials and NPC targets, public locales, party sync, archives and installed hashes. Live in-game rendering remains unverified.
