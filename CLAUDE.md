# Why Do I Have This Item?

World of Warcraft: Forever addon (Lua 5.1, Interface 16001). It numbers the
quests in the log and stamps each quest's number on its items in bags and bank.

- `docs/PRD.md` is the product document: what the addon is for, which items
  get a number or a mark, which answer wins, and what is out of scope. Read it
  before changing any of that, and update it in the same change.
- `README.md` describes what the player sees, and how to build and test.

This file holds only what the repo cannot tell you. Keep it short: add a line
when something had to be corrected twice, delete a line the code or the PRD
now makes obvious. Product rules go in the PRD, not here.

## Three rules that are never traded away

- **The addon never deletes or destroys an item.** It marks them. The only
  moves it makes are between bank and bags, and only on the player's click
  in the checklist (the owner lifted "never moves" for this on 2026-12-19).
  Never between bags, never automatic.
- **Any doubt means no red `X`.** This is the owner's standing rule. If there
  is any reason an item might still be useful after its quest (reusable, holds
  something, purpose unknown, database possibly wrong), it gets the triangle
  through an `unsure` line in `KnownItems.lua`, or a keep. Never leave an `X`
  in place and note the doubt somewhere else. A change that makes more items
  show `X` needs the owner's say first.
- **Nothing may raise a Lua error in the player's face.** Every event handler,
  hook, timer and slash command goes through `Safe()`. New entry points do the
  same.

## The game client

"Forever" is its own client flavour (`WOW_PROJECT_ID == 18`), not Classic Era
and not retail. It plays classic content on the modern engine, so:

- The API is a mix. A classic global and its `C_` replacement may both exist,
  either may be missing. Check for a function before calling it, and prefer
  the `C_` version when both are there.
- The quest log is the list beside the world map (`QuestScrollFrame`), not the
  classic `QuestLogFrame`. The bank is the tabbed `BankPanel`.
- Values can be "secret" (`issecretvalue`). Pass anything read from the game
  through `Secret()` before using it as a table key, in a comparison or in
  string functions.
- Quest IDs above 90000 are Forever's own quests. The quest database is thin
  for them, and sometimes wrong.

Blizzard's own UI code for this client is public: the `forever` branch of
https://github.com/Gethe/wow-ui-source (its `version.txt` gives the build).
Read it before guessing how a Blizzard frame is built or named. A sparse,
blobless clone of `Interface/AddOns/Blizzard_UIPanels_Game` (quest log, bank,
bags; the `Camelot` folders are Forever's own files, `Mainline` the shared
ones) and `Blizzard_FrameXMLBase` (constants) is a few megabytes.

For how other addons cope with this client, read the ones installed next to
this one (`C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`):
Questie, BagBrother/Bagnon and RXPGuides all have Forever-specific code, and
ForeverDungeonJournal knows Forever's own level 60 quests.

## Checks

Run from the repo root. Lint and the tests must pass before work is called
done; CI runs both on every push.

| Task | Command (Git Bash) |
|------|--------------------|
| Lint | `cmd //c "luacheck.bat ."` (plain `luacheck .` on Linux and in CI) |
| Tests | `bash scripts/run_tests.sh` |
| Review the hand-picked list against QuestieDB | `python scripts/review_known_items.py` |
| Build, zip and install into the game | `scripts/build.sh` |
| Build and zip only | `scripts/build.sh --no-install` |

- Every WoW API the code reads must be listed in `read_globals` in
  `.luacheckrc`, so that a typo in an API name fails lint.
- Add a case to the smoke test (`scripts/smoke_test.lua`, mock in
  `scripts/mock.lua`) when adding a mark or a rule.

## Things only a human can check

Nothing here can run the game. After a change, say plainly that it is
untested in game, and list what the user should look at and what they should
see. When something misbehaves, ask for the `/why dump` output. The same log
is saved on `/reload` in
`WTF\Account\<account>\<realm>\<character>\SavedVariables\WhyDoIHaveThisItem.lua`
under the game folder, and can be read directly.

The game loads the copy in `Interface\AddOns\WhyDoIHaveThisItem`, not this
repo. Install after every change, then the user types `/reload`.

## Traps in the code

- A new file must be listed in the `.toc`, and the game only notices a new
  file on a full restart, not on `/reload`. Tell the user when a change adds
  one.
- Nothing is shared through globals. A file exports at its end
  (`ns.Lookup = Lookup`) and a later file imports it as a local at its top. A
  call from an earlier file into a later one goes through `ns` at the call
  site (`ns.RefreshList()`), because the later file has not loaded yet.
- A value that several files change (`ns.db`, `ns.settled`, `ns.bankSpots`...)
  lives only on `ns` and is never copied into a local: the list is at the top
  of `src/Util.lua`. Shared tables are filled and wiped, never replaced.
- Every mark lives in the `MARKS` table (`src/Marks.lua`): add a situation
  there, not as a special case in the tooltip, checklist or guide.
- An item's answer changes after its bag is drawn (the database finishes
  loading, item data arrives, a quest is accepted). Every button that holds an
  item is kept in `buttons`, marked or not, so `RefreshButtons` can revisit it.
- Do not write fields onto Blizzard frames. Keep per-frame state in the weak
  tables (`buttons`, `stamped`); writing a field taints the frame.
- In game, QuestieDB is reached through `GetLibQuestieDB(contract, addonName)`.
  Ask once: a refused contract warns the player on every call.
- Saved variables are per character. Old saves must keep loading: default any
  new field in `ADDON_LOADED` instead of assuming it is there.

## Looking things up without the game

- QuestieDB's data can be read from its `.toc` (base64 CBOR rows; the decoder
  is in `scripts/review_known_items.py`). Use it to look up an item ID or what
  the database knows about a quest, instead of asking the user.
- Item IDs written from memory are often wrong. After adding or changing a
  line in `KnownItems.lua`, run the review script: it corrects IDs and says
  when the database has caught up with a line.

## Changes and releases

- Add a line under `## [Unreleased]` in `CHANGELOG.md` for each change a
  player would notice.
- The version is the git tag. The `.toc` holds `@project-version@`; never
  write a version number into the `.toc` or the code.
- Do not commit, tag or push unless asked. A release is the `/release` skill,
  which only the user starts.
- When a mark or command changes, the CurseForge listing text and images in
  `curseforge/` go stale: say so.
