# WhyDoIHaveThis: design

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
Tooltips, a checklist window and a bank warning say the same thing in words.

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
- The quest log shows the number on the quest's title row only. A banker icon
  after the number means one of the quest's items is in the bank.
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

`X` destroy, `!` keep (the colour says why), `?` no data, and a warning
triangle for "not sure".

| Mark | Meaning | Rule |
|---|---|---|
| red `X` | Safe to destroy | Every quest that uses the item is finished, or closed to this character (wrong race or class, or the exclusive alternative was completed). Never given to a quest reward or a hand-picked item. |
| yellow `!` | Keep | A quest you do not have still uses it, or the item starts a quest. Also the leftover of a quest you abandoned. |
| blue `!` | Keep | It is a hand-in for a repeatable or daily quest, by the database or by the hand-picked list. Such a quest is never "finished". |
| purple `!` | Keep | It is for a holiday or seasonal event quest. Needs Questie, which knows the events; with QuestieDB alone these show yellow. |
| green `!` | Keep | It is an access item on the hand-picked list, or it is a quest-type item that a quest gave as a reward and that would otherwise be `X` or `?`. |
| warning triangle | Not sure | A quest is known for the item, but the addon cannot tell whether you still need it, so it says neither destroy nor keep. This happens when the quest database lists the quest but the quest is on Questie's do-not-show list. That list (`hiddenQuests` in Questie's code, built from its quest blacklist) is nothing secret: the data is open. It names quests Questie chooses not to put on the map or tracker, because they were withdrawn, are not released yet, are duplicates, or cannot be completed. A quest on it may or may not be doable, which is exactly why the addon will not say destroy or keep. The tooltip names the quest. It is the game's own alert icon, the one mark that is not a letter, because it is the one case where the player should go and read. The wording shown to players is about the item ("not whether you still need it"), never about the game: saying the quest "may not be in this game" read as if the addon were not made for Forever. |
| grey `?` | No data | No quest is known for the item at all. Kept quiet and grey on purpose: it is the common case for Forever's own quests, and a bag full of warning icons would cry wolf. |

No mark is shown while the quest database is still loading.

### Which answer wins

An item can be tied to several quests. The most "keep it" answer wins, in this
order:

1. On the hand-picked list: the mark its line names (green or blue).
2. Any quest still open to you: yellow.
3. Any repeatable quest: blue.
4. Any seasonal quest: purple.
5. No quest known: grey `?`, unless the addon itself remembers the item as the
   leftover of a quest (then `X` if that quest was turned in, yellow if it was
   abandoned).
6. A quest known, but the addon cannot tell whether it is still open to you
   (it is on Questie's do-not-show list): the warning triangle.
7. Otherwise, every quest is finished or closed: red `X`.

Then, if the result is `X`, `?` or the triangle and the item is a quest reward,
it becomes green instead.

### The rule behind the rules

**A red `X` must be earned.** A wrong "keep" costs a bag slot. A wrong `X`
costs the player a quest item. Whenever the data is missing, unsure or
contradictory, the answer is a keep or a `?`, never an `X`.

**The addon never deletes or moves anything.** It labels. The player decides.

## The hand-picked list

`KnownItems.lua` is a short, hand-picked list of items the quest database
cannot explain by itself. Each line names the mark the item gets and carries a
one-line note that the tooltip shows.

Two kinds of line:

- **`access` (green `!`)**: the item opens a dungeon, summons a boss, or is
  reused long after its quest: the Seal of Ascension, the Drakefire Amulet, the
  Scepter of Celebras and the like. These get the mark whatever kind of item
  they are. Nothing in the game's data says "this ring opens a dungeon", and
  marking every quest reward would mark every quest weapon and armor piece.
- **`again` (blue `!`)**: the item is a hand-in for a repeatable quest that the
  database does not know. Forever's own reputation hand-ins are the usual case:
  the Deadwood Tribal Beads for the Barkskin furbolgs showed a grey `?` until
  they were listed.

A listed item wins over everything the database says about it.

What belongs on it:

- Items that open or summon something, or that you use again and again.
- Repeatable hand-ins that show a grey `?` although you know what they are for.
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
- *wrong or missing ID*: with the ID the database has for that name.

`scripts/build.sh` runs the review before every build and prints the result. It
never stops a build. Lines that need attention are marked `!`; `--strict` makes
the script exit non-zero for use in a release checklist.

The upkeep, then: update QuestieDB, run a build, and act on the lines marked
`!`. The script only sees the data baked into the `.toc`; corrections that
QuestieDB and Questie apply in Lua when the game starts are not evaluated, so
an item fixed only by a correction still reads as "still needed". GitHub's CI
cannot run the review, because QuestieDB is not in this repository.

## Where the data comes from

| Source | Needed? | Gives |
|---|---|---|
| The game's quest log | always | Quests, objective text, the zone header a quest sits under |
| QuestieDB | strongly recommended | Which items every quest uses, repeatable flags, rewards, race and class limits |
| Questie | optional | Seasonal events, and its do-not-show list of quests |
| Bagnon | optional | Numbers on Bagnon's buttons, and the bank contents it remembers between sessions |
| The addon's own memory | always | Bank contents from your last visit, items a quest handed you, leftovers of quests that left the log |

QuestieDB alone must be enough. Without it, numbers still work for items named
in a quest's objectives, and every other quest item shows the grey `?`.

## Known gaps

- **Forever's own quests** (IDs above 90000) are thin in QuestieDB. An item for
  one of them can show a grey `?` although it is needed. The Parcel of Mail of
  "Mending Communications" is the example that started this.
- **A reward that is in fact junk** shows green instead of `X`. That is the
  price of never calling a real key junk.
- **A finished quest's leftover that a later quest reuses** is remembered as
  safe to destroy if the database does not know the later quest.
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
- Localised names for the hand-picked list.
