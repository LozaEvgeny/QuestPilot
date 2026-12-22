# QuestPilot 0.10.42

Dungeon quest cards now include **Skip chain** (or **Skip quest** for a single quest). The choice is saved per character and survives `/reload`. Skipped chains no longer send you to their prerequisites, block dungeon preparation, or enter the all-dungeon turn-in route, including when a later stage is accepted manually.

The card remains available for reading and shows **Restore chain**. Skipping never abandons a quest or marks it complete. Shared prerequisites stay available for independent chains; restoring a chain preserves unrelated deferrals and exclusions. Skipping the current destination cancels that route immediately without changing navigation preferences.

Use `/reload` to load the update. Validated with Lua 5.1 regressions and the ten-stage Blood of Agamaggan chain in the pinned Forever database, in Russian and English. Live in-game rendering was not exercised.

The purchased farming guide, maps, translations and private character data are not included in this public release.
