![Why do I have this item? Every quest item in your bags and bank says which quest it is for.](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/01-bags.png)

# Why Do I Have This Item?

You spend an evening questing and your bags fill up. Then your guild invites you to a dungeon, so you dump everything in the bank. An hour later you are staring at a bank full of quest items, with no idea which ones go with which of your 40 quests, which to take back out, and which you can finally destroy. You fly out, realize you left one behind, and fly back.

This addon answers one question for every quest item you own: **why do I have this?**

## What it does

- **Every quest in your log gets a number.** The number stays the same until you turn the quest in or drop it, however many other quests come and go.
- **The quest's items carry that number**, stamped on them in your bags and bank. Match the number, grab the item, go.
- **The number is in your quest log too**, and on Questie's tracker if you use Questie.
- **Quest items that belong to nothing in your log get a mark** that tells you whether to destroy them or keep them, or that the addon has no data.
- **Tooltips spell it out**: the quest, the zone it is listed under, and the reason for the mark.
- **If you close the bank with quest items still inside, you get a one-line reminder** of how many are in the bank and how many you carry.

It never deletes, sells or moves anything. It labels; you decide.

![How it works](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/02-how-it-works.png)

## The marks

| Mark | Meaning |
|---|---|
| colored number | The item is for the quest with that number. `3/5` means two quests use it. |
| red `X` | Safe to destroy: the quest database shows that every quest that used it is finished, or a player has confirmed it is junk. |
| yellow `!` | Keep: a quest you have not picked up needs it, or the item starts a quest. |
| blue `!` | Keep: a hand-in for a repeatable quest. |
| purple `!` | Keep: for a holiday or seasonal event quest. |
| green `!` | Keep: it opens a dungeon, summons a boss, or is a quest reward you reuse. |
| warning triangle | Not sure: the item belongs to a known quest, but the addon cannot tell whether you still need it. Check the tooltip. |
| gray `?` | No data: no known quest uses it. Keep it if unsure. |

![What the marks mean](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/03-marks.png)

## Getting started

Type `/why`, or click the gold question mark on your minimap. That opens the guide: a key to every mark, with buttons to the checklist and the options. You do not need to remember any other command. The options are tick boxes, each with a line on what it does; one of them makes `/why` open the checklist instead.

| Command | What it does |
|---|---|
| `/why` | The guide: what every mark means. |
| `/why options` | The options, as tick boxes. |
| `/why list` | The checklist, described below. |
| `/why guide` | The guide, if you have set `/why` to open the checklist instead. |
| `/why help` | Every command. |

## The checklist

Type `/why list`, or right-click the minimap button, to open one window that lists every quest that has items:

- **Grouped by zone**, like your quest log, with the zone you are standing in first. Click a zone to fold it away; it stays folded the next time you log in.
- **Progress on every item**: `3/6` means three of six collected, and a quest you can hand in says "ready".
- **Where to get what you are missing**: what drops, holds or sells the item, and in which zone.
- **What is in the bank**, shown in red on the item and in its zone's header.
- **Quest items for no quest in your log** come last, in one foldable section per mark.

![The checklist: quests by zone, with progress and where to find items](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/04-checklist.png)

## What you need

- **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb) is required.** It is the quest database, which tells the addon which items belong to which quest, where they drop, and which quests are finished. The CurseForge app installs it for you and keeps it up to date, so the addon always works from the newest quest data. If you install by hand, install QuestieDB too. You do not need Questie itself, though it adds the names of seasonal events.
- **Bagnon** is optional. With Bagnon, the numbers appear on its buttons, and the addon uses the bank contents Bagnon remembers until you visit the bank yourself. Without Bagnon, the addon uses the default bags and bank, and learns what is in your bank the first time you open it.

## Good to know

- A red `X` appears only on evidence: the quest database confirms that every quest using the item is done, or a player has confirmed it. An item the addon merely remembers as a leftover from a finished quest never gets an `X`. It shows "keep" while a later quest in the same chain is still open, and the "not sure" triangle otherwise.
- The quest database does not know everything, and it knows least about Forever's own new quests. An item it has no record of shows a gray `?`, whatever its real status. A short hand-picked list fills the gaps players have reported: dungeon keys and tools, and repeatable hand-ins the database misses.
- Marks are only for quest items and the items on that hand-picked list. Cloth and other trade goods get a number when a quest in your log asks for them; otherwise the addon leaves them alone.
- Everything is saved per character.

## Found a `?` you can explain?

That is the most useful report there is. Open an [issue on GitHub](https://github.com/ChrisMiho/WhyDoIHaveThisItem/issues) with the item's name and what it is for, and it gets added to the list. If something looks broken, type `/why dump`, copy the text, and include it in the issue.

Source and changelog: [github.com/ChrisMiho/WhyDoIHaveThisItem](https://github.com/ChrisMiho/WhyDoIHaveThisItem)
