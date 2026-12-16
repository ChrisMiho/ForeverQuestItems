![Why do I have this item? Every quest item in your bags and bank says which quest it is for.](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/01-bags.png)

# Why Do I Have This Item?

You spend an evening questing and your bags fill up. Then your guild invites you to a dungeon, so you dump everything in the bank. An hour later you are staring at a bank full of quest items, with no idea which ones go with which of your 40 quests, which to take back out, and which you can finally destroy. You fly out, realize you left one behind, and fly back.

This addon answers one question for every quest item you own: **why do I have this?**

## What it does

- **Every quest in your log gets a number.** The number stays the same until you turn the quest in or drop it, however many other quests come and go.
- **The quest's items carry that number**, stamped on them in your bags and bank. Match the number, grab the item, go.
- **The number is in your quest log too**, with a banker icon when one of the quest's items is in your bank. If you use Questie, its tracker shows the number as well.
- **Quest items that belong to nothing in your log get a mark** that tells you whether to destroy them or keep them, or that the addon has no data.
- **Tooltips give the verdict first, then the reason**: the quest, the zone it is listed under, and how many you have collected.
- **If you close the bank with quest items still inside, you get a one-line reminder** in chat. It says how many and names the first two; the checklist shows the rest.

It never deletes, sells or moves anything. It labels; you decide.

![How it works](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/02-how-it-works.png)

## The marks

| Mark | Meaning |
|---|---|
| colored number | The item is for the quest with that number. `3/5` means two quests use it. |
| red `X` | Safe to destroy: you finished a quest that uses the item, and the quest database shows that every other quest that uses it is finished or closed to your character. Or a player has confirmed it is junk. |
| yellow `!` | Keep: for a quest you haven't picked up, abandoned, or have still ahead of you in a chain, or the item starts a quest. |
| blue `!` | Keep: hand-in for a repeatable quest. |
| purple `!` | Keep: for a holiday or seasonal event quest (needs Questie). |
| green `!` | Keep: it opens something, or it's a reward you reuse. |
| warning triangle | Not sure: a quest uses the item, but the addon can't tell whether you still need it, its quests are only for another race or class, or there is a reason to doubt that it is junk. Check the tooltip. |
| gray `?` | No data: no quest is known for this item, so keep it if unsure. |

![What the marks mean](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/03-marks.png)

## Getting started

Type `/why`, or click the gold question mark on your minimap. That opens the checklist: every quest in your log, grouped by zone like your quest log, with the zone you are standing in first. Right-click the button for the settings, or drag it around the minimap. You do not need to remember any other command.

- **Click a zone to fold it away.** It stays folded the next time you log in. Its header sums it up: `3 quests · 1 needs items · 1 in bank`.
- **Every item shows how far along it is**: its icon, and a bar and a count like `9/15` when the quest counts it, otherwise how many are in your bags. A quest you can hand in says "Ready to turn in", and a quest with nothing to collect says so.
- **Where to get what you are missing**: what drops, holds or sells the item, and in which zone.
- **What is in the bank** shows as a red "in bank" tag on the item, and as a count in its zone's header.
- **Quest items for no quest in your log** come last, one foldable section per mark.
- **Hover over an item** for its tooltip, or shift-click it to link it in chat.

![The checklist: every quest by zone, with progress, where to find items, and what is in the bank](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/04-checklist.png)

Two buttons in the title bar open a drawer on the window's side. The book shows what every mark means. The gear shows the settings: five themes (Parchment, Stone, Night, Horde and Alliance), the size of the numbers and marks on your items (small, normal or large), and tick boxes, each with a line on what it does. One of them turns the quest numbers on your items off, for when the checklist is enough: the marks on leftover items stay, and the checklist, quest log and tooltip still name the quest. Drag the title bar to move the window and the corner grip to resize it; it keeps its place and size. Press Escape to close it.

![Five themes: Parchment is the default, with Stone, Night, Horde and Alliance in the settings](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/05-themes.png)

Parchment is the default theme. The marks and quest numbers keep their colors in every theme.

| Command | What it does |
|---|---|
| `/why` | The checklist. |
| `/why guide` | The checklist, with what the marks mean beside it. |
| `/why options` | The checklist, with the settings and themes beside it. |
| `/why bags` | Shows or hides the quest numbers on your items. |
| `/why size small` | Draws the numbers and marks on your items small. Also `normal` and `large`. |
| `/why help` | Every command. Each setting has one. |

## What you need

- **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb) is required.** It is the quest database, which tells the addon which items belong to which quest, where they drop, and which quests are finished. The CurseForge app installs it for you and keeps it up to date, so the addon always works from the newest quest data. If you install by hand, install QuestieDB too. You do not need Questie itself. With Questie, holiday and seasonal quest items get the purple `!` with the event's name, and the quests you track show their numbers.
- **Bagnon** is optional. With Bagnon, the numbers appear on its buttons, and the addon uses the bank contents Bagnon remembers until you visit the bank yourself. Without Bagnon, the addon uses the default bags and bank, and learns what is in your bank the first time you open it.

## Good to know

- A red `X` appears only on evidence: the quest database confirms that every quest using the item is done, or a player has confirmed it. An item the addon merely remembers as a leftover from a finished quest never gets an `X`. It shows "keep" while a later quest in the same chain is still open, and the "not sure" triangle otherwise, with "Probably safe to destroy" in its tooltip.
- A quest reward is never called junk: an item the database lists as a reward gets the green `!`.
- The quest database does not know everything, and it knows least about Forever's own new quests. An item it has no record of shows a gray `?`, whatever its real status. A short hand-picked list fills the gaps players have reported: dungeon keys and tools, repeatable hand-ins the database misses, and items that get the "not sure" triangle because there is a reason to doubt they are junk.
- Marks are only for quest items and the items on that hand-picked list. Cloth and other trade goods get a number when a quest in your log asks for them; otherwise the addon leaves them alone.
- Everything is saved per character.

## Found a `?` you can explain?

That is the most useful report there is. Open an [issue on GitHub](https://github.com/ChrisMiho/WhyDoIHaveThisItem/issues) with the item's name and what it is for, and it gets added to the list. If something looks broken, type `/why dump`, copy the text, and include it in the issue.

Source and changelog: [github.com/ChrisMiho/WhyDoIHaveThisItem](https://github.com/ChrisMiho/WhyDoIHaveThisItem)
