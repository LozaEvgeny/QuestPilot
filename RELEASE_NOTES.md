# QuestPilot 0.10.44

Farming catalog browsing now opens with all levels and lists current-zone locations before farms in other zones. Entries without an author-specified level keep their unknown-level warning; the optional level filter still requires a suitable documented level.

Reviewed zone metadata can identify a local farm even when its exact camp coordinates are unconfirmed. This does not create a waypoint. Changing zones or resetting filters refreshes the list; explicit card choices remain selected while moving within the same zone, and direct search matches retain priority.

Validation covers local unknown-level farms, missing and conflicting map data, explicit searches, zone changes, reset behavior and Russian/English UI. The purchased farming catalog, maps, translations and private character data remain excluded from this public build; it contains the shared engine fixes and synthetic regression tests.

Use `/reload` outside combat to load the update.
