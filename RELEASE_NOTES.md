# QuestPilot 0.10.43

QuestPilot no longer reassigns Blizzard's shared slash-command registry when registering `/qp` and `/questpilot`. Reassigning even the same table can taint the built-in chat parser and cause protected actions to be blocked with QuestPilot named in the error. This was investigated after a repeating script-confirmation warning while testing a chat addon.

The fix registers only QuestPilot's own command entry. It does not enable scripts, change chat permissions, or alter character settings.

Use `/reload` outside combat to clear the previous session's taint and load the update. Validation includes a regression guard that fails on the previous global assignment, the existing Lua 5.1 suite, public locale checks, and party-sync checks. Real battleground delivery by other chat addons still requires a live check.

The purchased farming guide, maps, translations and private character data are not included in this public release.
