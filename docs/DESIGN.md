# WhyDoIHaveThisItem: design

This document records what the addon is for, the rules it follows, and where
the lines are drawn. The code is the detail; this is the intent. When the two
disagree, one of them is a bug: fix the code or change this document, but do
not leave them apart.

## The problem

You quest in a zone and collect a bag of items. Guildies ask you to a dungeon,
so you dump everything in the bank. Afterwards you no longer know which items
go with which of your (up to 40) quests, which to take back out, and which are
safe to destroy. You fly out, find you left something behind, and fly back.

The addon answers one question for every quest item: **why do I have this?**

## What it does, in one paragraph

Every quest in the log holds a number until it is turned in or abandoned. Items
that belong to a quest in the log carry that quest's number. Quest items that
belong to nothing in the log carry a mark that says what to do with them.
Tooltips, a checklist window and a one-line bank reminder say the same thing in words.

## Two kinds of label, and which items get them

| Label | Which items | When |
|---|---|---|
| **Number** | Any item at all, cloth and meat included | A quest in your log asks for it |
| **Mark** | Quest-type items (item class 12), and items on the hand-picked list | It matches no quest in your log |

This is the main line the addon draws. A stack of Runecloth is not marked just
because a repeatable hand-in exists for it somewhere; it gets a number only if
a quest sitting in your log needs it. Gear is never marked for being a quest
reward. The one way a non-quest item gets a mark is by being on the
hand-picked list (below).

## Numbers

- A quest takes the lowest free number when it is accepted and keeps it until
  it leaves the log. Other quests never shift.
- The quest log shows the number on the quest's title row only, in the margin
  to the left of the title, with a banker icon under it when one of the
  quest's items is in the bank. The margin is where the game puts a quest's
  map pin and is nearly always empty in this client. Putting the number there
  leaves the title its full width, so it wraps no more than it would without
  the addon.
- Where a map pin does sit in the margin, the number goes in front of the
  title instead. The game sizes a row before that is added, so when it pushes
  the title onto another line, the addon grows the row by the same amount and
  has the list laid out again; otherwise the quest's objectives run into the
  next quest.
- Questie's tracker shows the same number in front of each quest title. The
  addon adds it inside the one Questie function that names a quest there, so
  that Questie measures and wraps the title with the number in it. The
  tracker's tooltip and menu use that function too and show the number as
  well. The addon never moves or resizes anything of Questie's.
- An item used by two quests shows both numbers (`3/7`); more than two shows a
  trailing `+`.
- Numbers are not freed during the first seconds after login, when the client
  may report an incomplete quest log.

How the addon learns that an item belongs to a quest in the log, in order:

1. QuestieDB: the quest's item objectives, the item a spell objective is cast
   with, the item the quest hands you, and its other required items.
2. The quest's own objective text: `Item Name: 0/8`.
3. A quest item whose name appears in any objective line of the quest
   ("Parcel of Mail delivered to...").
4. A quest item that lands in your bags within a moment of accepting the quest.
5. Any other tie QuestieDB makes between the item and the quest.

## Marks

`X` destroy, `!` keep (the color says why), `?` no data, and a warning
triangle for "not sure".

| Mark | Meaning | Rule |
|---|---|---|
| red `X` | Safe to destroy | Only on evidence, never on the addon's own guess. Either the quest database names the quests that use the item and every one is finished or closed to this character (wrong race or class, or the exclusive alternative was completed), or a player has confirmed the item is junk and it is on the hand-picked list as `safe`. Never given to a quest reward or an access item. |
| yellow `!` | Keep | A quest you do not have still uses it, or the item starts a quest. Also the leftover of a quest you abandoned. |
| blue `!` | Keep | It is a hand-in for a repeatable or daily quest, by the database or by the hand-picked list. Such a quest is never "finished". |
| purple `!` | Keep | It is for a holiday or seasonal event quest. Needs Questie, which knows the events; with QuestieDB alone these show yellow. |
| green `!` | Keep | It is an access item on the hand-picked list, or it is a quest-type item that a quest gave as a reward and that would otherwise be `X` or `?`. |
| warning triangle | Not sure | A quest is known for the item, but the addon cannot tell whether you still need it, so it says neither destroy nor keep. This happens when the quest database lists the quest but the quest is on Questie's do-not-show list. That list (`hiddenQuests` in Questie's code, built from its quest blacklist) is nothing secret: the data is open. It names quests Questie chooses not to put on the map or tracker, because they were withdrawn, are not released yet, are duplicates, or cannot be completed. A quest on it may or may not be doable, which is exactly why the addon will not say destroy or keep. The tooltip names the quest. It is the game's own alert icon, the one mark that is not a letter, because it is the one case where the player should go and read. The wording shown to players is about the item ("not whether you still need it"), never about the game: saying the quest "may not be in this game" read as if the addon were not made for Forever. |
| gray `?` | No data | No quest is known for the item at all. Kept quiet and gray on purpose: it is the common case for Forever's own quests, and a bag full of warning icons would cry wolf. |

No mark is shown while the quest database is still loading.

### Which answer wins

An item can be tied to several quests. The most "keep it" answer wins, in this
order:

1. On the hand-picked list: the mark its line names (green or blue).
2. Any quest still open to you: yellow.
3. Any repeatable quest: blue.
4. Any seasonal quest: purple.
5. No quest known: gray `?`, unless the addon itself remembers the item as the
   leftover of a quest. See "Leftovers" below.
6. A quest known, but the addon cannot tell whether it is still open to you
   (it is on Questie's do-not-show list): the warning triangle.
7. Otherwise, every quest is finished or closed: red `X`.

Then, if the result is `X`, `?` or the triangle and the item is a quest reward,
it becomes green instead.

### Leftovers

The addon remembers which quest an item belonged to when that quest leaves the
log. This matters when the database has no record of the item at all, which is
common for Forever's own quests. Its memory alone is never enough for an `X`:
a stack that outlives its quest is as likely to be wanted by the next quest as
to be junk. (The example that set this rule: a stack of Parcel of Mail left
after "Mending Communications", whose chain ends in another mail delivery, with
two different items in the database both called Parcel of Mail.)

For a remembered leftover the database knows nothing about:

1. The quest was abandoned: yellow `!`, "from a quest you abandoned".
2. The quest was turned in, and a later quest in the same chain is not
   finished: yellow `!`, naming that quest. "Later" follows the chain link on
   each quest and every quest that lists it as a prerequisite; the database
   knows chains even where it knows no items.
3. The quest was turned in and the chain is finished, or has no later quest:
   the warning triangle, "probably safe". If another item in the database has
   the same name, the tooltip says so and drops the "probably".

It becomes an `X` only when a player confirms it and a `safe` line is added to
the hand-picked list.

### The rule behind the rules

**A red `X` must be earned.** A wrong "keep" costs a bag slot. A wrong `X`
costs the player a quest item. Whenever the data is missing, unsure or
contradictory, the answer is a keep or a `?`, never an `X`.

**The addon never deletes or moves anything.** It labels. The player decides.

## The hand-picked list

`KnownItems.lua` is a short, hand-picked list of items the quest database
cannot explain by itself. Each line names the mark the item gets and carries a
one-line note that the tooltip shows.

Three kinds of line:

- **`access` (green `!`)**: the item opens a dungeon, summons a boss, or is
  reused long after its quest: the Seal of Ascension, the Drakefire Amulet, the
  Scepter of Celebras and the like. These get the mark whatever kind of item
  they are. Nothing in the game's data says "this ring opens a dungeon", and
  marking every quest reward would mark every quest weapon and armor piece.
- **`again` (blue `!`)**: the item is a hand-in for a repeatable quest that the
  database does not know. Forever's own reputation hand-ins are the usual case:
  the Deadwood Tribal Beads for the Barkskin furbolgs showed a gray `?` until
  they were listed.

- **`safe` (red `X`)**: a player has confirmed the item is junk once its quest
  is done, and the database cannot say so itself. This is how a leftover
  graduates from "probably safe" to "safe" for everyone. The bar is that
  someone actually checked: the whole chain is finished and the item is still
  there. The note names the quest.

A listed item wins over everything the database says about it.

What belongs on it:

- Items that open or summon something, or that you use again and again.
- Repeatable hand-ins that show a gray `?` although you know what they are for.
- Leftovers that show the triangle and that you have confirmed are junk.
- Not real keys: they live in the keyring and explain themselves.
- Not consumables you simply use up, not gear that is merely good, and not
  trade goods such as cloth (see the number-versus-mark line above).

How to add an item: one line in `KnownItems.lua` with its exact English name,
the mark, a short note, and its item ID when known. On an English client the
name decides: an item with a listed name is marked whatever ID is written, and
an ID whose name disagrees is ignored, so a wrong ID never marks the wrong
item. The ID is what makes a line work in other languages. A line can start
out with a name only: the review script below looks the name up and prints the
ID to write.

The list knows classic content and whatever has been reported since. It is
expected to grow: each time a guildie finds a `?` on something they can
explain, that is a line to add.

### Keeping the list honest

A hand-picked line is a patch over a gap in the quest database. QuestieDB keeps
growing, and when it fills the gap the line should go, so that the database's
answer (which knows the quest's name, zone and state) is used instead.

This is checked at build time, not in game. Players never run anything.
`scripts/review_known_items.py` reads QuestieDB's data straight out of the
installed addon's `.toc` file and gives a verdict per line:

- *still needed*: the database has no quest for the item;
- *the database now knows this*: it lists a repeatable quest for the item, so
  the line can go;
- *the database ties it to other quests*: it knows the item but not as a
  repeatable hand-in, so someone decides which is right;
- *kept by hand*: access items, which no quest database can identify;
- *confirmed safe by hand*, or a warning when the database now ties a `safe`
  item to a quest, which means the claim needs another look;
- *wrong or missing ID*: with the ID the database has for that name.

`scripts/build.sh` runs the review before every build and prints the result. It
never stops a build. Lines that need attention are marked `!`; `--strict` makes
the script exit non-zero for use in a release checklist.

The upkeep, then: update QuestieDB, run a build, and act on the lines marked
`!`. The script only sees the data baked into the `.toc`; corrections that
QuestieDB and Questie apply in Lua when the game starts are not evaluated, so
an item fixed only by a correction still reads as "still needed". GitHub's CI
cannot run the review, because QuestieDB is not in this repository.

## The checklist

`/why` (or `/why list`) opens the checklist, the addon's one window. It shows
the same information as the stamps, as a list of themed rows. The data comes
from `ns.ChecklistSections()` in `src/Checklist.lua` as plain tables with no
formatting, and `src/ChecklistView.lua` draws it into pooled rows, so the look
can change without touching the logic. The guide (what the marks mean) and the
settings live in a drawer that slides out of the window's right side
(`src/Window.lua`); `/why guide` and `/why options` open it on that page.
Five themes (`src/Themes.lua`) color the window and the drawer. They never
change a mark or a quest number: the marks mean the same in every theme.

- **One section per zone**, named as in the quest log, the zone you are standing
  in first. A section collapses on a click, and stays collapsed between
  sessions. Its header sums it up: how many quests, how many still need items,
  how many items are sitting in the bank.
- **Per item:** its icon, how far along it is (a bar and `3/8`, from the
  quest's own objective), how many are in the bank (a red "in bank" tag), and, when you still need some and none are in the
  bank, where it comes from: what drops, holds or sells it, and the zone
  ("Wormwing Harpy +6 more, Mount Hyjal"). That is zone-level guidance from the
  quest database; putting it on the map is Questie's job.
- **Every quest is listed**, in number order, whether or not it has items. One
  with none says "No items to collect" under its title. The checklist is the
  player's whole quest log by zone, and a quest left out of it reads as lost.
- **Quest items with no active quest** (items for no quest in your log) come last, under a plain label, with one
  collapsible section per mark (safe to destroy, each kind of keep, not sure,
  no data), so the kinds you do not care about can be folded away.

### Wording

Every line the addon shows follows one set of rules:

- **Verdict first, then the reason**, joined by `·`: "Keep · for a quest you
  haven't picked up". Each mark has one fixed phrase, used everywhere, kept in
  `ns.VERDICT` (`src/Words.lua`) and read by `MARKS`: "Safe to destroy",
  "Probably safe", "Keep", "Not sure", "No data".
- Plain, friendly sentences, correct plurals (`ns.Plural`), no dashes as
  separators and no trailing colons on headlines.
- Each message carries the next useful fact: progress, which items, or where
  to get them.
- Chat stays quiet: a short gold `Why?` tag, and the login line shows only
  once after an install or update.
- It is about the player's item, never about the game.

Grouping by "what to do next" (grab from the bank, still to get, ready) was the
other layout considered. Zones won because they match the quest log; a switch
between the two is a possible later addition.

## Where the data comes from

| Source | Needed? | Gives |
|---|---|---|
| The game's quest log | always | Quests, objective text, the zone header a quest sits under |
| QuestieDB | required, installed separately | Which items every quest uses, repeatable flags, rewards, race and class limits, quest chains, and what drops or holds each item |
| Questie | optional | Seasonal events, its do-not-show list of quests, and a tracker to put the numbers on |
| Bagnon | optional | Numbers on Bagnon's buttons, and the bank contents it remembers between sessions |
| The addon's own memory | always | Bank contents from your last visit, items a quest handed you, leftovers of quests that left the log |

QuestieDB is required and never bundled. It is listed as a required dependency
on CurseForge, which installs and updates it alongside this addon, so players
always have its newest data without a release of this addon. In the `.toc` it
is an optional dependency (this is also how Questie declares it): that still
loads QuestieDB first, and it lets the addon load and explain itself when
QuestieDB is missing, instead of being silently disabled by the game. In that
case numbers still work for items named in a quest's objectives, and every
other quest item shows the gray `?`. Questie itself is not needed.

## Known gaps

- **Forever's own quests** (IDs above 90000) are thin in QuestieDB. An item for
  one of them can show a gray `?` although it is needed. The Parcel of Mail of
  "Mending Communications" is the example that started this.
- **A reward that is in fact junk** shows green instead of `X`. That is the
  price of never calling a real key junk.
- **A leftover is only ever "probably safe"** until a player confirms it. The
  chain check cannot see a later quest that the database does not list, or one
  outside the chain that reuses the item.
- **Without Bagnon**, the bank is unknown until it has been opened once.
- **Item names** in objective text are only matched in the client's own
  language, and the hand-picked list's names are English.

## Out of scope

- Deleting, selling or moving items.
- Tracking attunement steps, reputation totals or how much cloth you still owe.
  Attune and similar addons do that.
- Marking gear, trade goods or reagents, other than by number for a quest in
  the log, or by a line on the hand-picked list.
- Guiding you to quests. Questie does that.

## Ideas not built

- Letting players add their own lines in game, instead of editing the file.
- Asking the game itself which quest an item starts. The client's bag code
  reads `C_Container.GetContainerItemQuestInfo(bag, slot)`, which gives a quest
  ID for quest-starting items and whether that quest is active. It would cover
  starter items the database does not know, Forever's own included.
- Putting the quest log number in the empty gutter left of the title (the
  title text starts 31 pixels in) instead of prefixing Blizzard's text, which
  can make a long title wrap.
- Per-account rather than per-character memory of the bank.
- Other bag addons (Baganator, AdiBags, ElvUI bags).
- Localized names for the hand-picked list.
