# Notices and provenance

QuestPilot's independently written code and original documentation are MIT-licensed. This does not relicense third-party data or artwork.

## Adapted public RestedXP routes

`QuestPilot/Data/OpenRoutes.lua` is an adaptation of nine publicly available files from RestedXP/RXPGuides, revision `5fe97c99e3fc1a23363e1dea52088f96e06c6029`, under **CC BY-NC-SA 4.0**. Original authors: RestedXP and RXPGuides contributors. QuestPilot contributors converted literal guide data into declarative records, removed source formatting, and gated unsupported conditions.

Keep the attribution, license, and change notices when redistributing. The adapted data is noncommercial and share-alike; it is not MIT. The full license is in `QuestPilot/licenses/RestedXP.txt`; the detailed notice is `QuestPilot/licenses/RestedXP-NOTICE.txt`. Source files and hashes are recorded in `data/open-routes-inventory.json`.

## Excluded content

The author's purchased Studen Albatroz Goldguide, translations of its catalog, and its illustrations are **not included**. The public Farming data modules are empty. No purchased/account-bound RestedXP or Zygor content, player SavedVariables, credentials, personal reports, or third-party addon archives are bundled.

## Optional dependencies and curated facts

QuestPilot reads an independently installed QuestieDB for quest/NPC data, Shortest Path Forever for pathfinding, and ForeverDungeonJournal for supported dungeon-atlas information. Their code, full databases, and artwork remain in those addons and are not bundled or covered by QuestPilot's MIT license.

The equipment catalog reads ForeverDungeonJournal's exported raid/PvP/faction tables at runtime and can open its reals/set pages on request. The crafting catalog reads native profession APIs and locally observed Mastercraft recipe/trainer records. No packaged Mastercraft database or code, third-party player settings, or provider artwork is redistributed.

Small built-in records contain selected quest IDs, level conditions, and location facts with original instructions. Source URLs and evidence labels are retained in the Lua data. Published/transferred coordinates are not claims of in-game verification. Full source articles, site databases, and commercial guides are not republished.

Game assets referenced by client paths remain the property of their respective owners. QuestPilot is not affiliated with or endorsed by Blizzard or the authors of its data sources.

The Merchant’s Favor crafting page includes independently reviewed equipment IDs, names, vendor locations, recipe prices and skill requirements. Sources and limits: [docs/MERCHANT_CRAFT.md](docs/MERCHANT_CRAFT.md). Current materials are read from the client; player records and stale saved reagent quantities are not bundled.
