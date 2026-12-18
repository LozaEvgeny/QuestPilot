# Hunter route: Undercity reputation, levels 29–60

Open **Useful quests → Hunter: Undercity 29–60**, or `/qp undercity`.
Choose a preview mode, then **Start Undercity route** to activate it. Previewing a
different mode does not change the active guide. Stop uses the existing guide
control; defer skips a difficult quest until the user restores it in exclusions.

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
