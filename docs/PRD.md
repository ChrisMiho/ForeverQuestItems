# Why Do I Have This Item? Product requirements

What the addon is for, the rules it follows, and where the lines are drawn.
This is the intent; the code is the detail. When the two disagree, one of them
is a bug: fix the code or change this document, but do not leave them apart.

How the code is laid out and how to build it is in the README's Development
section, not here.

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
| **Mark** | Quest items: filed as one (item class 12), or labelled "Quest Item" on the tooltip (bind type 4) whatever the game files them as; and items on the hand-picked list | It matches no quest in your log |

This is the main line the addon draws. A stack of Runecloth is not marked just
because a repeatable hand-in exists for it somewhere; it gets a number only if
a quest sitting in your log needs it. Gear is never marked for being a quest
reward. The "Quest Item" label counts because some quest items are filed as
gear: Torch of Retribution, used in "Set Them Ablaze!", is armor (class 4) to
the game and had no mark before. The one way an item without that label or
class gets a mark is by being on the hand-picked list (below).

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
- The numbers on items can be switched off (the "On your items" setting, or
  `/why bags`). An item for a quest in the log then carries no stamp at all:
  never a mark in the number's place. The quest log, the checklist and the
  tooltip still show the number. Marks on other items are a separate switch
  and stay as they are.
- Numbers and marks on items come in three sizes: small, normal (the default)
  and large (the "Size on items" dropdown, or `/why size <name>`). The size
  changes how a stamp is drawn, never which stamp an item gets.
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
| red `X` | Safe to destroy | Only on evidence, never on the addon's own guess. Either the quest database names the quests that use the item, at least one of them is finished, and every other one is finished too or closed to this character (wrong race or class, or the exclusive alternative was completed; see "Closed to this character" below), or a player has confirmed the item is junk and it is on the hand-picked list as `safe`. Never given to an access item, nor to an item whose look you have not collected. Given to a quest reward only when the reward can be worn for its look and that look is in your collection (see "Looks" below). |
| yellow `!` | Keep | A quest you do not have still uses it, or the item starts a quest. Also the leftover of a quest you abandoned. |
| blue `!` | Keep | It is a hand-in for a repeatable or daily quest, by the database or by the hand-picked list. Such a quest is never "finished". |
| purple `!` | Keep | It is for a holiday or seasonal event quest. Needs Questie, which knows the events; with QuestieDB alone these show yellow. |
| green `!` | Keep | It is an access item on the hand-picked list, or it is a quest item that a quest gave as a reward and that would otherwise be `X`, `?` or the triangle, or it can be worn for its look and that look is not in your collection yet. |
| warning triangle | Not sure | A quest is known for the item, but the addon cannot tell whether you still need it, so it says neither destroy nor keep. This happens when every quest that uses the item is closed to this character and none is finished, when the hand-picked list doubts an `X` (an `unsure` line), or when the quest database lists the quest but the quest is on Questie's do-not-show list. That list (`hiddenQuests` in Questie's code, built from its quest blacklist) is nothing secret: the data is open. It names quests Questie chooses not to put on the map or tracker, because they were withdrawn, are not released yet, are duplicates, or cannot be completed. A quest on it may or may not be doable, which is exactly why the addon will not say destroy or keep. The tooltip names the quest. It is the game's own alert icon, the one mark that is not a letter, because it is the one case where the player should go and read. The wording shown to players is about the item ("not whether you still need it"), never about the game: saying the quest "may not be in this game" read as if the addon were not made for Forever. |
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
7. Every quest is closed to this character and none is finished: the warning
   triangle.
8. Otherwise, at least one quest is finished and the rest are finished or
   closed: red `X`, unless the hand-picked list doubts it (an `unsure` line):
   then the warning triangle.

Then, if the result is `X`, `?` or the triangle:

- and the item can be worn for its look and that look is not in your
  collection, it becomes green ("you haven't collected its look yet");
- otherwise, if the item is a quest reward, it becomes green, unless the
  result is `X` and the item's look is in your collection: then the `X` stands.

An `unsure` line on the hand-picked list still turns any `X` into the triangle.

### Looks

Forever has the modern appearance collection (`C_TransmogCollection`; Bagnon
uses it on this client too). An item that can be worn for its look
(`C_Item.IsDressableItemByID`) has one more possible use after its quests: its
look. So:

- **Look not collected:** a reason to keep. The item is green, never `X`.
  If the game will not say, the look counts as not collected.
- **Look collected:** the look is no reason to keep it, and the other rules
  decide. That is also what lets a finished quest reward be `X`: the rule that
  keeps rewards green is there for keys, tools and attunement pieces, which
  cannot be worn for a look. Owner's decision, December 2026, after Torch of
  Retribution.

The check asks whether this exact item's look is collected
(`PlayerHasTransmog`). The same look from another item does not count, which
errs towards keeping.

### Closed to this character

A quest counts as closed when the database limits it to another race or class.

**Closed is not finished.** An `X` needs at least one quest the character has
actually finished. An item whose quests are all closed, with none finished,
shows the warning triangle: "its quests aren't open to your race or class".
The `X` would rest on the database's limits alone, which are wrong often
enough for Forever's quests, and the item may be worth something to another
player (an Ahn'Qiraj idol only other classes hand in). A sweep of the database
found 422 quest items of Forever-only quests that would otherwise show `X` to
a whole faction on a race limit alone.

One exception: **the class limit of a Forever quest (ID above 90000) is not
believed.** The database has some of them wrong. "The Eyes of the Spire" comes
in three versions, one per group of three classes; the database lists one of
them for warlocks alone although it is also the warrior's and the shaman's, so
a warrior's Eye of Blackhand showed an `X` the moment it dropped. With the
class limit ignored, such an item shows a yellow keep until the character has
finished the quest. The price is a wrong keep on a spare after the quest is
done, when another class's version of the same quest also uses the item. Race
limits are still believed: Forever copies many classic quests for the other
faction, and ignoring those would keep every such item forever.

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

**Any doubt means no `X`.** "Probably junk" is not enough. When there is a
known reason to doubt an `X` the database would give, the item goes on the
hand-picked list as `unsure` and shows the warning triangle until a player
has settled it. A doubt is never just written down while the `X` stays.

**The addon never deletes or destroys anything.** It labels. The player decides.
The only thing it moves is quest items between the bank and the bags, and only
when the player clicks for it in the checklist (below).

## The hand-picked list

`KnownItems.lua` is a short, hand-picked list of items the quest database
cannot explain by itself. Each line names the mark the item gets and carries a
one-line note that the tooltip shows.

Four kinds of line:

- **`access` (green `!`)**: the item opens a dungeon, summons a boss, or is
  reused long after its quest: the Seal of Ascension, the Drakefire Amulet, the
  Scepter of Celebras and the like. These get the mark whatever kind of item
  they are. Nothing in the game's data says "this ring opens a dungeon", and
  marking every quest reward would mark every quest weapon and armor piece.
  Two more uses of the same mark:
  - *Tools a quest leaves with you.* The database ties the warlock's Black
    Lodestone, Xorothian Glyphs and J'eevee's Jar to "Dreadsteed of Xoroth"
    alone, so they would turn `X` when it is done, although the ritual can be
    run again for another warlock. A helper the database ties to no quest at
    all (the Shadowy Potion for Jaedenar) is listed the same way.
  - *Hand-ins for a Forever quest the database does not have.* There is no
    quest to tie them to, so they would show a gray `?`. The note names the
    quest. A spare keeps its green mark after the quest; the line comes out
    when the database gains the quest.
- **`again` (blue `!`)**: the item is a hand-in for a repeatable quest that the
  database does not know. Forever's own reputation hand-ins are the usual case:
  the Deadwood Tribal Beads for the Barkskin furbolgs showed a gray `?` until
  they were listed.

- **`safe` (red `X`)**: a player has confirmed the item is junk once its quest
  is done, and the database cannot say so itself. This is how a leftover
  graduates from "probably safe" to "safe" for everyone. The bar is that
  someone actually checked: the whole chain is finished and the item is still
  there. The note names the quest.

- **`unsure` (warning triangle)**: the database would call the item safe to
  destroy once its quest is done, and there is a reason to doubt it that
  nobody has settled: Lord Grayson's Satchel, which still holds a Divination
  Scryer if it was never opened. An `X` on doubt breaks the rule that an `X`
  must be earned; the triangle is the mark for doubt. The note gives the
  reason. Unlike the other three, this line does not decide the mark. It only
  turns an `X` into the triangle; a number or any keep answer stands.

Apart from `unsure`, a listed item wins over everything the database says
about it.

What belongs on it:

- Items that open or summon something, or that you use again and again.
- Repeatable hand-ins that show a gray `?` although you know what they are for.
- Leftovers that show the triangle and that you have confirmed are junk.
- Not real keys: they live in the keyring and explain themselves.
- Not consumables you simply use up, not gear that is merely good, and not
  trade goods such as cloth (see the number-versus-mark line above).
- Not class tools that are no quest item and that nobody would throw away: the
  shaman's four totems, Thieves' Tools, the priest's Eye of Divinity. They get
  no mark at all, which is right.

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

This is checked at build time, not in game. Players never run anything. Every
build compares each line with the installed QuestieDB and says which lines are
still needed, which the database has caught up with, and which carry a wrong
or missing item ID. The upkeep: update QuestieDB, run a build, act on the
lines it flags. The README ("Reviewing the hand-picked list") says how the
review works and what it cannot see.

## The checklist

`/why` (or `/why list`) opens the checklist, the addon's one window. It shows
the same information as the stamps, as a list of themed rows. The guide (what
the marks mean) and the settings live in a drawer that slides out of the
window's right side; `/why guide` and `/why options` open it on that page.
Five themes color the window and the drawer. They never change a mark or a
quest number: the marks mean the same in every theme.

- **One section per zone**, named as in the quest log, the zone you are standing
  in first. A section collapses on a click, and stays collapsed between
  sessions. Its header sums it up: how many quests, how many still need items,
  how many items are sitting in the bank.
- **Per item:** its icon, how far along it is (a bar and `3/8`, from the
  quest's own objective), how many are in the bank (a red "in bank" tag), and, when you still need some and none are in the
  bank, where it comes from: what drops, holds or sells it, and the zone
  ("Wormwing Harpy +6 more, Mount Hyjal"). That is zone-level guidance from the
  quest database; putting it on the map is Questie's job.
- **Used items are crossed out.** Some quests hand you an item that turns into
  another (an empty vial you fill). The quest database lists both, but does not
  say that one becomes the other. An item the quest's objectives do not count,
  which you held while on the quest and now hold none of, gets a line through
  its name, a faded icon and "used". It no longer says where it comes from, and
  the quest no longer counts as needing items because of it. If it is in your
  bags or bank again, the row is back to normal. An item you never held stays
  "none yet": the addon remembers what it saw you hold, per character and per
  quest. The one thing it takes on trust is the item the quest database says
  the quest hands over when you accept it: being on the quest means you were
  given it, so it counts as held even if the addon never saw it. An item that left your bags some other way (handed
  to an NPC, taken by the quest) also reads as used.
- **A destroyed item is not a used one.** When you destroy the last of such an
  item, its row says "destroyed" in red, is not crossed out, and keeps saying
  where the item comes from.
- **Take from the bank.** While the bank is open, the red "in bank" tag on a
  quest's item becomes a **Take 3** button that moves every bank stack of that
  item into the bags, and a zone header with items in the bank gets a
  **Take all** button for every item under that zone's quests. Stacks move one
  at a time, whole. When the bags have no empty slot it stops and says so in
  chat; one line says how many stacks were taken. Items with no active quest
  never get a button: the point is fetching what a quest in the log needs.
- **Put all in bank.** While the bank is open, a strip at the top of the list
  has a **Put all in bank** button. It moves the quest items in the bags into
  empty slots of the bank, in this order, so that a bank too small for all of
  them keeps the ones that matter most: green `!` (keys, reused rewards, looks
  to collect); items for quests in the log, and yellow `!` (a quest not picked
  up yet); blue `!` (repeatable); purple `!` (seasonal); `?`, the triangle and
  "still checking"; red `X` last. Items of a quest that is ready to turn in stay
  in the bags. When the bank is full it stops and says in chat how many stacks
  are left and from which group on. Items that are not quest items never move.
- **Every quest is listed**, in number order, whether or not it has items. One
  with none says "No items to collect" under its title. The checklist is the
  player's whole quest log by zone, and a quest left out of it reads as lost.
- **Quest items with no active quest** (items for no quest in your log) come last, under a plain label, with one
  collapsible section per mark (safe to destroy, each kind of keep, not sure,
  no data), so the kinds you do not care about can be folded away.

### The record of destroyed items

When the player destroys an item the addon says something about (a numbered
quest item, or one that can carry a mark), the addon writes down the time, the
item, how many, and what it was showing on that item at that moment: the quest
number, or the mark and why. An `X` on an item the player later needed is a
gap in the data, and this is how it is found. The last 50 are kept per
character and printed in `/why dump`.

The addon only records. It never blocks or warns on a destroy, never destroys
anything itself, and sends nothing anywhere: the record reaches the author
only when a player pastes a dump into a report.

### Wording

Every line the addon shows follows one set of rules:

- **Verdict first, then the reason**, joined by `·`: "Keep · for a quest you
  haven't picked up". Each mark has one fixed phrase, used everywhere: "Safe
  to destroy", "Probably safe", "Keep", "Not sure", "No data".
- Plain, friendly sentences, correct plurals, no dashes as separators and no
  trailing colons on headlines.
- Each message carries the next useful fact: progress, which items, or where
  to get them.
- Chat stays quiet: a short blue `Why?` tag (gold is what most addons use),
  and one line at login. That line
  is the welcome (the addon's full name, its version, "Type /why to get
  started"), which a setting turns off. Both login lines open with the full name; on the first login after an update it
  is replaced by what the update brings, which always shows.
- A standing problem is said once, not at every login: the missing QuestieDB
  warning shows once per version.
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
- **Class quests were checked once, class by class** (December 2026), against
  the database and the other installed addons, not in game. What that left
  open: see "Class quest items still unexplained" below.
- **A reward that is in fact junk** shows green instead of `X`, unless it can
  be worn for its look and the look is collected. That is the price of never
  calling a real key junk.
- **A leftover is only ever "probably safe"** until a player confirms it. The
  chain check cannot see a later quest that the database does not list, or one
  outside the chain that reuses the item.
- **Without Bagnon**, the bank is unknown until it has been opened once.
- **Item names** in objective text are only matched in the client's own
  language, and the hand-picked list's names are English.

### Class quest items still unexplained

Found by the class-by-class check and left alone, because nobody could say for
certain what they are for. Each shows a gray `?` (keep if unsure), which is
safe. A player who knows one can turn it into a line on the hand-picked list.

- Pyrewood Blacksmith's Hammer (267362): probably the Horde paladin weapon
  quest "A Moon-Kissed Blade", which does not list it.
- Charger's Lost Soul (276784): probably the Horde paladin epic mount quest
  "Justice and Retribution", which does not list it.
- Windshaper Ritual Dagger (281331), Token of the Wild King (268967), Druidic
  Amulet (238802), the four "Concoction of Cleansing" items and the
  Neutralizing Concoction (272314): no quest known.

Four items the database would mark `X` after their quest are listed as
`unsure` and show the triangle until a player settles them:

- Lord Grayson's Satchel (18804) and Danitha's Satchel (276785), from the
  paladin epic mount quest. An unopened one still holds a Divination Scryer.
- Glowing Recall Crystal (282416, mage) and Squall-breakers Potion (212982,
  shaman). Nothing says whether they are of any use after their quest.

## Out of scope

- Deleting, destroying or selling items. Moving them anywhere but between
  bank and bags, or without the player's click.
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
