# Hunter route: Undercity reputation, levels 29–60

Open **Useful quests → Hunter: Undercity 29–60**, or `/qp undercity`.
Choose a preview mode, then **Start Undercity route** to activate it. Previewing a
different mode does not change the active guide. Stop uses the existing guide
control; defer skips a difficult quest until the user restores it in exclusions.

**XP: level-appropriate** is on by default. It hides unfinished quests whose
known quest level is more than five below the character, including quests already
in the journal. At level 33, the ordinary lower cutoff is quest level 28. This is
a level-based recommendation, not an exact XP calculation or a guarantee of XP
per hour. Unknown/scaling levels remain visible. Missing prerequisites of an
eligible current-level chain and completed quests awaiting turn-in are retained
with an explanation. Completed, excluded, deferred, race-locked and future-level
chains do not cause unrelated old prerequisites to be kept.

The button applies immediately to both the preview and the active Undercity
route, persists per character and recalculates at level-up. It does not abandon
quests or change their completion/exclusion flags. **XP: all quests** restores
the reputation catch-up behavior. Cloth donations ignore this filter. An empty
early-zone catch-up view is expected with the XP filter; choose **Leveling
29–60** for the current-level itinerary.

The original itinerary prioritizes current, level-appropriate Undercity chains:
Hillsbrad/Dalaran, Desolace, Duskwood, Tanaris, Hinterlands, chemist errands,
Felwood, the Bulwark cauldrons, and Nathanos. Tirisfal/Silverpine and low-level
apothecary errands form a catch-up pool. Optional elite/dungeon chains and cloth
donations have separate modes. This is a reputation-oriented quest itinerary;
normal Horde questing fills XP gaps. It is not a guarantee of solo elite kills,
continuous XP to 60, or a fixed total reputation from quests.

The route reads the current character's Undercity standing, completed quest flags,
journal, prerequisites, race/class restrictions, deferrals and cloth bag counts.
It never changes completion flags or buys/turns in items automatically. It does
not store the owner's level, name, reputation or other private character data in
the shipped route. NPC models and protected target buttons use the same provider
identity and current unfinished objective as normal QuestPilot tasks. Objects
never become NPC targets; missing coordinates remain unknown.

## Content provenance and limits

- Quest IDs/dependencies/race masks: checksum-pinned Forever QuestieDB 1.1.10,
  SHA-256 `4457cc321c28edcfaf2698d11052605b407afc4dbae825fc9550cb398516202c`.
  The installed provider remains authoritative at runtime.
- Original itinerary checked December 18, 2026 against
  https://www.wowhead.com/forever/faction=68/undercity and
  https://wowcalc.net/en/forever/wiki/reputations/undercity/quests .
- Cloth: https://www.wowhead.com/forever/quest=7819/additional-runecloth ;
  20 Runecloth → 50 reputation, requires level 50 and initial donations.
- Diplomat: https://www.wowhead.com/forever/spell=1225485/diplomat .
- Grey quest rewards: https://warcraft.wiki.gg/wiki/WoW_Forever .

The remaining-cloth display assumes no further quest gains, and deliberately
does not claim a current auction price or silently assume the Diplomat perk.
Live game rendering and actual protected target clicks still need an in-game
check after restarting the client for the new TOC modules.
