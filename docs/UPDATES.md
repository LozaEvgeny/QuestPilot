# Publishing updates

Friends can always use this same download link:

https://github.com/LozaEvgeny/QuestPilot/releases/latest/download/QuestPilot.zip

For maintainers:

Publishing the current tested release is part of completing each QuestPilot update. When working from the owner's private workspace, verify the personal installed build too; use the private export workflow and never publish the private workspace or personal ZIP. Both editions must have the same base version, with `-alpha` / `-public` suffixes.

1. Update code and bump the matching version in `QuestPilot/Bootstrap.lua` and `QuestPilot/QuestPilot.toc`.
2. Rebuild translations with `python -X utf8 tools/build_english.py`.
3. Run `python -X utf8 tools/test.py`, `python -X utf8 tools/test_public_locales.py`, and `python -X utf8 tools/test_party_sync.py`.
4. Run `python -X utf8 tools/package.py`. Review the ZIP manifest and release notes.
5. Commit reviewed source changes, create the matching `vVERSION` tag, and push the commit and tag.
6. Publish a GitHub Release for that tag, attach **dist/QuestPilot.zip**, and mark the release **Latest**. Use a normal published release, not a draft or prerelease, for the permanent `/latest/download/` link.
7. Verify the remote commit/tag and Latest status, anonymously download the asset through the permanent link, and compare its SHA-256 with the tested ZIP. If publication fails, record the pending action outside the public repository and report the incomplete status; do not claim that a source push alone updated users' downloads.

Keep the `QuestPilot.zip` asset name unchanged across releases. Versioned archives can be attached in addition. Never upload the private workspace, purchased guide files, caches, personal reports, credentials, or SavedVariables.

Users close WoW, replace only their QuestPilot addon folder, preserve WTF/SavedVariables, and restart the game. Installation from this repository uses the public build; it does not include purchased farming content.
