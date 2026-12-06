# Open route data

The optional authored-route layer includes an adaptation of nine public RXPGuides files at revision `5fe97c99e3fc1a23363e1dea52088f96e06c6029`.

- Authors: RestedXP and RXPGuides contributors.
- Source: https://github.com/RestedXP/RXPGuides/tree/5fe97c99e3fc1a23363e1dea52088f96e06c6029
- Adaptation: QuestPilot contributors; literal records converted to declarative Lua tables, formatting removed, and unsupported source conditions gated.
- License: **CC BY-NC-SA 4.0**, retained for the adaptation. Noncommercial use and share-alike apply to this data.
- Full license and attribution: `QuestPilot/licenses/RestedXP.txt` and `QuestPilot/licenses/RestedXP-NOTICE.txt`.
- Source file inventory and checksums: `data/open-routes-inventory.json`.

Only the selected public files were used. Purchased or account-bound imports are not included. The separate QuestPilot engine is MIT-licensed; that license does not replace the data license.

`tools/open_routes.py` rebuilds from checksum-pinned public sources. It parses literal guide data and does not execute downloaded Lua.
