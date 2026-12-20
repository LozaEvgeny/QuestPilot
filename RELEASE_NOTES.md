# QuestPilot 0.10.41

The Undercity hunter route now defaults to **XP: level-appropriate**. It hides unfinished quests more than five quest levels below your character, including old journal quests. At level 33, the ordinary cutoff is quest level 28. This is a level filter, not an exact XP estimate.

Necessary prerequisites of currently eligible chains and completed quests awaiting turn-in remain visible with an explanation. Unknown quest levels remain visible. The new button immediately updates the preview and active Undercity route; **XP: all quests** restores early-zone reputation catch-up. Cloth donations are unchanged. No quests are abandoned or marked complete by the filter.

Use `/reload` to load the update. Validated with Lua 5.1 regressions and pinned Forever QuestieDB in Russian and English; live in-game rendering and target clicks were not exercised.

The purchased farming guide, maps, translations and private character data are not included in this public release.
