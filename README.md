# Why Do I Have This Item?

A World of Warcraft: Forever addon that tells you which quest every quest item
in your bags and bank belongs to.

![A bag with quest numbers and marks on its items](curseforge/images/01-bags.png)

Each quest in your log gets a number. The number stays the same until you turn
the quest in or abandon it, however many other quests come and go. The quest's
items carry that number on their bag and bank buttons, so after a dungeon run
or a bank dump you can see at a glance what to grab before flying out.

## What you see

**On item buttons** (default bags and bank, and Bagnon):

| Mark | Meaning |
|---|---|
| colored number | The item belongs to the quest with that number. `3/7` means two quests use it. |
| red `X` | Safe to destroy: you finished a quest that uses the item, and the quest database confirms every other quest that uses it is finished or closed to your character. Or a player has confirmed it is junk. |
| yellow `!` | Keep: for a quest you haven't picked up, or the item starts a quest. |
| blue `!` | Keep: hand-in for a repeatable quest. |
| purple `!` | Keep: for a holiday or seasonal event quest (needs Questie). |
| green `!` | Keep: it opens something, or it's a reward you reuse (a dungeon key, a boss summon), or you haven't collected its look yet. |
| warning triangle | Not sure: a quest uses the item, but the addon can't tell whether you still need it, its quests are only for another race or class, or there is a reason to doubt that it is junk. Check the tooltip before destroying it. |
| gray `?` | No data: no quest is known for this item, so keep it if unsure. |

`X` means destroy, `!` means keep (the color says why), `?` means the addon
has no data, and the warning triangle means it isn't sure. The tooltip always
gives the verdict first, then the reason.

Marks go on quest items: items the game files as quest items, and gear
labelled "Quest Item" on its tooltip, such as Torch of Retribution. A quest
reward you can wear is kept until its look is in your appearance collection;
once it is, and its quests are finished, it gets the `X`.

**In item tooltips:** the quest number, the zone the quest is under in your
log, and the quest name. For marked items, the quest the mark is based on.

**In the quest log:** each quest's number sits to the left of its title. A
banker icon under the number means one of that quest's items is sitting in
your bank.

**On Questie's tracker:** if you use Questie, each tracked quest's title starts
with the same number.

**When you close the bank:** one line in chat names the quest items you left
there. The checklist shows them all.

## The checklist window

`/why`, or a click on the minimap button, opens the checklist: your quests
grouped by zone, as in the quest log, with the zone you are in first. Click a
zone to fold it away; it stays folded between sessions. Drag the title bar to
move the window; it stays where you put it, per character.

- Each quest shows its number on a chip beside its title, and "Ready to turn
  in" when you can hand it in.
- Each item shows its icon (edged in its quality's color), a progress bar and
  count (`9/15`), and a red "in bank" tag when some are in the bank. Hover over
  an item for its tooltip; shift-click to link it in chat.
- **With the bank open**, the red tag turns into a **Take 3** button: click it
  and those items move from the bank into your bags. A zone with items in the
  bank gets a **Take all** button on its header, for everything its quests
  need. Stacks move one at a time; if your bags fill up it stops and says so.
- **Put all in bank** (at the top of the list while the bank is open) does the
  reverse for every quest item in your bags. Green `!` items go first, then
  items for your quests, then repeatables, seasonal, `?` and triangle, and the
  red `X` last, so a full bank leaves the least useful ones in your bags. Items
  for a quest that is ready to turn in stay with you.
- An item you still need and don't have in the bank says where it comes from:
  what drops, holds or sells it, and the zone.
- An item a quest gave you and that you have since used up (an empty vial you
  filled) is crossed out and says "used". If you destroyed it instead, it says
  "destroyed" in red and still says where to get another.
- Every quest in your log is listed. One with no items says "No items to collect".
- Quest items for no quest in your log come last, one foldable section per
  mark.

Drag the grip in the bottom-right corner to resize the window (the drawer's
corner has one too while it is out). The size is saved per character.

Two buttons in the title bar open a drawer on the window's right side. The
book shows what the marks mean. The gear shows the settings: the theme, the
size of the numbers and marks on your items (small, normal or large), then
every option as a tick box with a line on what it does. "On your items" turns
the quest numbers in your bags and bank off, for when the checklist is enough.
The page fits the window without scrolling unless you have made the window
shorter. Press the same button
again to close the drawer.

### Themes

Pick Parchment (the default), Stone, Night, Horde or Alliance from the
dropdown at the top of the settings. The window changes at once and the choice is saved per
character. Themes color the window only: the marks and quest numbers look the
same in all of them.

## The minimap button

A gold question mark sits on the edge of your minimap. Click it to open the
checklist, right-click it for the settings, and drag it to move it. The same
button is in the addon list next to the minimap. The game's own options
(Options, then AddOns) also list the addon, with a button that opens its
settings.

## Commands

| Command | What it does |
|---|---|
| `/why` | Opens the checklist. `/why list` does the same. |
| `/why guide` | Opens the checklist with what the marks mean in the drawer. |
| `/why options` | Opens the checklist with the settings and themes in the drawer. |
| `/why minimap` | Toggles the minimap button. |
| `/why bags` | Toggles the quest numbers on the items in your bags and bank. The marks stay. |
| `/why size small` | Draws the numbers and marks on your items small. Also `normal` and `large`. |
| `/why questlog` | Toggles the numbers in the quest log. |
| `/why tracker` | Toggles the numbers on Questie's tracker. |
| `/why unknown` | Toggles the marks on quest items that match no quest in your log. |
| `/why warn` | Toggles the reminder when you close the bank. |
| `/why welcome` | Toggles the welcome line in chat at login. |
| `/why debug` | Toggles debug messages in chat. |
| `/why dump` | Opens a window with the addon's state and debug log, to copy into a bug report. |
| `/why reset` | Renumbers every quest from 1. The settings page has a button for it too. |
| `/why help` | Lists the commands in chat. |

`/why swap` is retired: `/why` always opens the checklist now, and the old
command only says so.

`/whydoihavethisitem` works in place of `/why`.

## Requirements

- **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb) is required.**
  It is the quest database the addon reads to learn which items belong to
  which quest, where they come from, and which quests are finished. It is a
  separate addon and is never bundled with this one, so it updates on its own
  and the addon always works from its newest data. The CurseForge app installs
  it for you; if you install by hand, install it too. Installing Questie also
  gives you QuestieDB, but Questie itself is not needed.
- If QuestieDB is missing, the addon still loads and says so in chat, once per version. Numbers
  then only work for items named in a quest's objectives, and every other
  quest item shows `?`.
- **Bagnon** is optional. With it, the numbers appear on Bagnon's buttons, and
  the bank contents Bagnon remembers are used before you have visited the bank.

## Install

1. Download a zip from the [Releases](../../releases) page. There are two:
   - `WhyDoIHaveThisItem-<version>-forever-with-QuestieDB.zip` holds this addon and
     QuestieDB. Take it if you install by hand and do not have QuestieDB yet.
   - `WhyDoIHaveThisItem-<version>-forever.zip` holds this addon only. Take it if
     you already have QuestieDB, so that a newer copy is not overwritten.
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns\`, so you end up
   with `...\AddOns\WhyDoIHaveThisItem\WhyDoIHaveThisItem.toc`.
3. Restart the game fully. A version that adds files needs a restart, not `/reload`.

Use the release zip, not GitHub's green "Code > Download ZIP" button: that
copy unzips to a folder with the wrong name and the game will not load it.

### Updating from WhyDoIHaveThis

Until version 1.0.4 the addon's folder was `WhyDoIHaveThis`. Delete that folder
from `Interface\AddOns` when you install a newer version, or both copies load
and every item is marked twice.

Settings, the remembered bank and the memory of leftovers start fresh under the
new name. To keep them, quit the game and, for each character, in
`WTF\Account\<account>\<realm>\<character>\SavedVariables\`:

1. copy `WhyDoIHaveThis.lua` to `WhyDoIHaveThisItem.lua`, and
2. in the copy, change `WhyDoIHaveThisDB` on the first line to
   `WhyDoIHaveThisItemDB`.

## Good to know

- The addon never deletes anything. The red `X` is advice. It only moves
  quest items between your bank and bags, and only when you click **Take** or
  **Put all in bank** in the checklist.
- "Safe to destroy" needs evidence: the quest database names the quests that
  use the item and all are done, or a player has confirmed it. An item the
  addon merely remembers as the leftover of a finished quest is "probably
  safe" at most, and "keep" while a later quest in the same chain is open.
  Either way, check the quest named in the tooltip before destroying anything.
- The quest database does not know every item. An item it has no record of
  shows a gray `?`, whatever its real status.
- Without Bagnon, the addon learns what is in your bank the first time you
  open it.
- Numbers and bank contents are saved per character.

## Items the addon knows by hand

The quest database does not know everything, so a short hand-picked list fills
the gaps:

- Dungeon keys and tools get the green `!` whatever kind of item they are: the
  Seal of Ascension, the Drakefire Amulet, the Scepter of Celebras and similar.
  So do tools a quest leaves with you, such as the warlock's Black Lodestone,
  and hand-ins for Forever quests the database does not have yet.
- Repeatable hand-ins the database misses get the blue `!`, such as the
  Deadwood Tribal Beads.
- Leftovers a player has confirmed are junk get the red `X`.
- Items the database would call junk, where there is a reason to doubt it, get
  the warning triangle instead of an `X`, such as Lord Grayson's Satchel.

If an item shows a gray `?` and you know what it is for, or shows "probably
safe" and you have confirmed it is junk, say so in an issue,
or add a line to [`KnownItems.lua`](KnownItems.lua). The rules for what belongs
there are in [`docs/PRD.md`](docs/PRD.md).

## Reporting a problem

Type `/why dump`, copy the text (Ctrl+A, Ctrl+C), and include it in a
[GitHub issue](https://github.com/ChrisMiho/WhyDoIHaveThisItem/issues).

The dump also lists the last 50 quest items you destroyed, with what the addon
was showing on each at that moment. If an item marked safe to destroy turned
out to be needed, that list shows it. It stays on your computer unless you
paste it into a report.

## Development

### Layout

| Path | What it is |
|------|------------|
| `WhyDoIHaveThisItem.toc` | What the game loads, in order. Every new file must be listed here. |
| `KnownItems.lua` | The hand-picked list of items the quest database cannot explain. |
| `src/` | The addon. Each file's header comment says what it owns. |
| `media/` | The addon's own icons (addon list and minimap button). |
| `scripts/` | Build, smoke test and list review. Not shipped. |
| `docs/PRD.md` | The product requirements: what gets a number or a mark, which answer wins, and what is out of scope. Not shipped. |
| `.claude/skills/` | Procedures for Claude Code, such as the release steps. Not shipped. |
| `curseforge/` | Listing text and images for the CurseForge page. Not shipped. |

### Tools

- Git and the GitHub CLI
- LuaJIT and LuaRocks (Lua 5.1, same as the game)
- `luarocks install luacheck`
- Python 3, for the list review
- Git Bash (comes with Git for Windows) for the scripts in `scripts/`

### Lint

```bash
luacheck .
```

### Smoke test

```bash
luajit scripts/smoke_test.lua
```

Loads the addon against a mock of the game API (`scripts/mock.lua`) and checks
that nothing errors and that each kind of item gets the mark it should.
`bash scripts/run_tests.sh` runs it and then every `scripts/test_*.lua`. CI runs the lint and the
smoke test on every push and pull request. How things look still has to be
checked in game.

### Reviewing the hand-picked list

```bash
python scripts/review_known_items.py
```

Checks every line of `KnownItems.lua` against the QuestieDB installed in your
game. It reads QuestieDB's data straight out of that addon's `.toc` file, so
it needs Python 3 and nothing else. The verdict per line:

- *still needed*: the database has no quest for the item;
- *the database now knows this*: it lists a repeatable quest for the item, so
  the line can go;
- *the database ties it to other quests*: it knows the item but not as a
  repeatable hand-in, so someone decides which is right;
- *kept by hand*: access items, which no quest database can identify;
- *X held back by hand*: an `unsure` line, with the quest whose `X` it holds
  back;
- *confirmed safe by hand*, or a warning when the database now ties a `safe`
  item to a quest, which means the claim needs another look;
- *wrong or missing ID*: with the ID the database has for that name.

Every build runs it first and prints the result. It never stops a build.
Lines that need attention are marked `!`; `--strict` makes the script exit
non-zero.

Limits: it only sees the data baked into the `.toc`. Corrections that
QuestieDB and Questie apply in Lua when the game starts are not evaluated, so
an item fixed only by a correction still reads as "still needed". GitHub's CI
cannot run the review, because QuestieDB is not in this repository.

### Build

```bash
scripts/build.sh
```

Each build runs the same packager as a release, then:

1. writes `.release/WhyDoIHaveThisItem-<version>.zip`, which holds one
   `WhyDoIHaveThisItem` folder to unzip into `Interface\AddOns`, and
2. replaces `Interface\AddOns\WhyDoIHaveThisItem` in your game with the build.
   Type `/reload` in game to load it.

`scripts/build.sh --no-install` skips step 2. If your game is not in the
default folder, set `WOW_ADDONS_DIR` to your `AddOns` path.

The version is the git tag on a tagged commit, or the short commit hash
otherwise. New files must be `git add`ed before they appear in a build.

### Releasing

1. In `CHANGELOG.md`, rename `## [Unreleased]` to the new version and date,
   and add a fresh empty `## [Unreleased]` above it.
2. Commit and push to `main`. Wait for CI to pass.
3. Tag and push the tag:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

The Release workflow builds the zip and attaches it to a new GitHub release,
with the changelog as the notes. It then attaches a second zip that also holds
the newest stable QuestieDB (`scripts/bundle-questiedb.sh`), and says so at the
top of the notes. That second zip is for GitHub only.

The addon is on CurseForge as project 1873599, and the `.toc` carries that ID.
A release is uploaded there as well once the repository has a `CF_API_KEY`
secret holding a CurseForge API token; until then the packager skips
CurseForge. The listing text and images are in [`curseforge/`](curseforge/),
and `curseforge/README.md` walks through the form.

## Credits

The quest data comes from [QuestieDB](https://github.com/Questie/QuestieDB), by
the Questie team. The "with QuestieDB" release zip includes it unmodified, with
its own license (GPL-3.0). It is a separate addon and is not part of this
repository.

## License

GPL-3.0, see [LICENSE](LICENSE). Copyright (c) 2026 ChrisMiho.
