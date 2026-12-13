![Why do I have this item? Every quest item in your bags and bank says which quest it is for.](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/01-bags.png)

# Why Do I Have This Item?

You quest in a zone and fill your bags. Guildies ask you to a dungeon, so you dump everything in the bank. An hour later you are staring at a bank full of quest items with no idea which go with which of your 40 quests, which to take back out, and which you can finally destroy. You fly out, realise you left one behind, and fly back.

This addon answers one question for every quest item you own: **why do I have this?**

## What it does

- **Every quest in your log gets a number.** The number stays the same until you turn the quest in or drop it, however many other quests come and go.
- **Its items carry that number**, stamped on the item in your bags and your bank. Match the number, grab the item, go.
- **Quest items that belong to nothing in your log get a mark** that says what to do with them: destroy, keep, or no data.
- **Tooltips say it in words**: the quest, the zone it is listed under, and the reason for the mark.
- **Close the bank with quest items still inside and you get a warning** listing what you left behind.

It never deletes, sells or moves anything. It labels; you decide.

![How it works](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/02-how-it-works.png)

## The marks

| Mark | Meaning |
|---|---|
| coloured number | The item is for the quest with that number. `3/5` means two quests use it. |
| red `X` | Safe to destroy: every quest that used it is finished, by the quest database or confirmed by a player. |
| yellow `!` | Keep: a quest you have not picked up needs it, or it starts one. |
| blue `!` | Keep: a hand-in for a repeatable quest. |
| purple `!` | Keep: for a holiday or seasonal event quest. |
| green `!` | Keep: it opens a dungeon, summons a boss, or is a quest reward you reuse. |
| warning triangle | Not sure: a quest is known for it, but the addon cannot tell whether you still need it. Check the tooltip. |
| grey `?` | No data: no quest is known for it. Keep it if unsure. |

![What the marks mean](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/03-marks.png)

## Getting started

Type `/why`, or click the gold question mark on your minimap. That opens the guide: a key to every mark, with tick boxes for the options. You do not need to remember any other command.

| Command | What it does |
|---|---|
| `/why` | The guide: what every mark means, and the options. |
| `/why list` | The checklist, described below. |
| `/why help` | Every command. |

## The checklist

`/why list`, or a right-click on the minimap button, opens one window with every quest that has items:

- **Grouped by zone**, like your quest log, with the zone you are standing in first. Click a zone to fold it away; it stays folded next time.
- **Progress on every item**: `3/6` means three of six collected, and a quest you can hand in says "ready".
- **Where to get what you are missing**: what drops, holds or sells the item, and in which zone.
- **What is in the bank**, in red, on the item and on its zone's header.
- **Quest items for no quest in your log** come last, one foldable section per mark.

![The checklist: quests by zone, with progress and where to find items](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/04-checklist.png)

## What you need

- **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb) is required.** It is the quest database: how the addon knows which items belong to which quest, where they drop, and which quests are finished. The CurseForge app installs it for you and keeps it up to date on its own, so the addon always works from the newest quest data. If you install by hand, install QuestieDB too. You do not need Questie itself, though it adds the names of seasonal events.
- **Bagnon** is optional. The numbers appear on Bagnon's buttons, and the bank contents Bagnon remembers are used before you have visited the bank. Without Bagnon the addon uses the default bags and bank, and learns your bank the first time you open it.

## Good to know

- "Safe to destroy" is only shown on evidence: the quest database confirms every quest using the item is done, or a player has confirmed it. A leftover the addon merely remembers from a finished quest is marked "probably safe" at most, and "keep" while a later quest in the same chain is still open.
- The quest database does not know everything, least of all this game's own newer quests. An item it has no record of shows a grey `?`, whatever its real status. A short hand-picked list fills gaps people have reported: dungeon keys and tools, and repeatable hand-ins the database misses.
- Marks are only for quest items and that hand-picked list. Cloth and other trade goods get a number when a quest in your log asks for them, and are otherwise left alone.
- Everything is saved per character.

## Found a `?` you can explain?

That is the most useful report there is. Tell me the item's name and what it is for in an [issue on GitHub](https://github.com/ChrisMiho/WhyDoIHaveThisItem/issues), and it gets added to the list. For anything that looks broken, type `/why dump`, copy the text, and include it.

Source and changelog: [github.com/ChrisMiho/WhyDoIHaveThisItem](https://github.com/ChrisMiho/WhyDoIHaveThisItem)
