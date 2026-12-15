# Why Do I Have This Item?

World of Warcraft: Forever addon (Lua 5.1, Interface 16001). It numbers the
quests in the log and stamps each quest's number on its items in bags and bank.
`README.md` describes what the player sees. `docs/DESIGN.md` records the rules:
which items get a number or a mark, which answer wins, and what is out of
scope. Read it before changing any of that, and update it in the same change.

This file holds only what the code cannot tell you. Keep it short: add a line
when something had to be corrected twice, delete a line the code now makes
obvious.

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
  for them.

Blizzard's own UI code for this client is public: the `forever` branch of
https://github.com/Gethe/wow-ui-source (its `version.txt` gives the build).
Read it before guessing how a Blizzard frame is built or named. A sparse,
blobless clone of `Interface/AddOns/Blizzard_UIPanels_Game` (quest log, bank,
bags; the `Camelot` folders are Forever's own files, `Mainline` the shared
ones) and `Blizzard_FrameXMLBase` (constants) is a few megabytes. What it has
already confirmed: quest log title rows are `QuestScrollFrame.titleFramePool`
(`.questID`, `.Text`; objective rows carry a `questID` too), the bank is the
global `BankPanel` with `EnumerateValidItems()` and buttons that have
`GetBankTabID()` and `GetContainerSlotID()`, and bank bags are numbered from
`NUM_TOTAL_EQUIPPED_BAG_SLOTS + 1`.

For how other addons cope with this client, read the ones installed next to
this one (`C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`):
Questie, BagBrother/Bagnon and RXPGuides all have Forever-specific code.

## Checks

Run from the repo root. Lint and the tests must pass before work is called
done; CI runs both on every push.

| Task | Command (Git Bash) |
|------|--------------------|
| Lint | `cmd //c "luacheck.bat ."` (plain `luacheck .` on Linux and in CI) |
| Tests (smoke test, then every `scripts/test_*.lua`, against the mock game API in `scripts/mock.lua`) | `bash scripts/run_tests.sh` |
| Review the hand-picked list against QuestieDB | `python scripts/review_known_items.py` |
| Build, zip and install into the game | `scripts/build.sh` |
| Build and zip only | `scripts/build.sh --no-install` |

Every WoW API the code reads must be listed in `read_globals` in
`.luacheckrc`, so that a typo in an API name fails lint.

The smoke test loads the addon against a mock of the game API, walks login,
the quest log, bags, bank, tooltips and every slash command, and checks that
each kind of item gets the mark it should. Add a case there when adding a mark
or a rule. It proves nothing errors on those paths; it cannot show how
anything looks in game.

## Things only a human can check

Nothing here can run the game. After a change, say plainly that it is
untested in game, and list what the user should look at and what they should
see. When something misbehaves, ask for the `/why dump` output. The same log
is saved on `/reload` in
`WTF\Account\<account>\<realm>\<character>\SavedVariables\WhyDoIHaveThisItem.lua`
under the game folder, and can be read directly.

The game loads the copy in `Interface\AddOns\WhyDoIHaveThisItem`, not this
repo. Install after every change, then the user types `/reload`.

## How the files share code

The addon is `KnownItems.lua` (data) plus the files in `src/`, loaded in the
order the `.toc` lists them. The header comment of each file says what it owns.
In short: `Words.lua` has the verdict phrases and count helpers, `Themes.lua`
the five color sets, `Skin.lua` the themed pieces (chips, bars, tick boxes),
`Checklist.lua` the checklist as plain data, `ChecklistView.lua` the rows that
draw it, and `Window.lua` the window, its drawer, the minimap button and
`OpenWindow`.

- A new file must be listed in the `.toc`, and the game only notices a new file
  on a full restart, not on `/reload`. Tell the user when a change adds one.
- Every file starts with `local _, ns = ...` and `if ns.disabled then return end`.
  Nothing is shared through globals.
- A file exports what others need at its end (`ns.Lookup = Lookup`). A later
  file imports it as a local at its top. A call from an earlier file into a
  later one goes through `ns` at the call site (`ns.RefreshList()`), because
  the later file has not loaded yet when the earlier one is read.
- A value that several files change (`ns.db`, `ns.settled`, `ns.bankSpots`...)
  lives only on `ns` and is never copied into a local: the list is at the top
  of `src/Util.lua`. Shared tables are filled and wiped, never replaced.

## Rules the code does not show

What the addon may do:

- **It never deletes or moves an item.** It only marks them.
- **A red `X` (safe to destroy) must be earned.** It needs the quest database
  to confirm it, or a `safe` line on the hand-picked list that a player has
  verified. The addon's own memory of a leftover is never enough: that gives
  "keep" while its quest chain is open and the triangle otherwise. When the
  data is missing or unsure, the answer is a keep or unknown mark. A wrong keep costs a bag slot;
  a wrong `X` costs the player a quest item. When several quests use an item,
  the most "keep it" answer wins.
- **Marks are for quest-class items and the hand-picked list only.** Cloth,
  trade goods and gear get a number when a quest in the log asks for them, and
  never a mark. Tracking reputation or attunement progress is out of scope.
- **Nothing may raise a Lua error in the player's face.** Every event handler,
  hook, timer and slash command goes through `Safe()`, which logs the error
  and reports it once. New entry points do the same.
- QuestieDB is required but never bundled or copied: it is a separate addon
  that updates on its own (a required dependency on CurseForge, an optional
  one in the `.toc` so the addon can still load and say what is missing).
  Questie and Bagnon are optional extras, and the addon must work with neither.

Where things go:

- Every mark lives in the `MARKS` table (`src/Marks.lua`): add a situation
  there, not as a special case in the tooltip, checklist or guide.
- Items the database cannot explain (dungeon keys, Forever's own repeatable
  hand-ins) are a hand-picked list in `KnownItems.lua`. Item IDs written from
  memory are often wrong: every line carries the item's exact English name,
  which decides the match in game. When a player reports a wrong `?`, the fix
  is usually one line there. After adding or changing a line, run the review
  script: it reads the installed QuestieDB, corrects IDs, and says when the
  database has caught up with a line so that it can be removed.

Traps:

- **An item's answer changes after its bag is drawn** (the database finishes
  loading, item data arrives, a quest is accepted). Every button that holds an
  item is kept in `buttons`, marked or not, so `RefreshButtons` can revisit it.
- **Do not write fields onto Blizzard frames.** Keep per-frame state in the
  weak tables (`buttons`, `stamped`); writing a field taints the frame.
- **In game, QuestieDB is reached through `GetLibQuestieDB(contract, addonName)`.**
  Ask once: a refused contract warns the player on every call. Outside the
  game its data can be read from its `.toc` (base64 CBOR rows, see
  `scripts/review_known_items.py`), which is how to look up an item ID or check
  what the database knows about a quest without asking the user.
- Saved variables are per character. Old saves must keep loading: default any
  new field in `ADDON_LOADED` instead of assuming it is there.

## Changes and releases

- Add a line under `## [Unreleased]` in `CHANGELOG.md` for each change a player
  would notice.
- The version is the git tag. The `.toc` holds `@project-version@`, which the
  packager fills in; never write a version number into the `.toc` or the code.
- A release is a pushed `v*` tag (see README, "Releasing"). Do not commit, tag
  or push unless asked.
- Files left out of the addon zip are listed in `.pkgmeta`.
- A release has two zips on GitHub: the plain one, which is also what goes to
  CurseForge, and one with QuestieDB inside for installing by hand
  (`scripts/bundle-questiedb.sh`, run by the release workflow).
- The CurseForge listing text and images are in `curseforge/`. When a mark or
  command changes, the listing and its images go stale: say so.
