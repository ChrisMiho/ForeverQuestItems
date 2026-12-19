![Why do I have this item? Every quest item in your bags and bank says which quest it is for.](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/01-bags.png?v=2)

# Why Do I Have This Item?

You quest all evening and your bags fill up. A dungeon invite comes, so you dump everything in the bank.

An hour later you stare at a bank full of quest items. Which quest is each one for? Which can you destroy?

This addon answers one question for every quest item you own: **why do I have this?**

## What it does

- **Every quest gets a number.** It stays the same until you turn the quest in or drop it.
- **Its items carry that number**, stamped on them in your bags and bank. Match the number, grab the item.
- **Your quest log shows it too**, with a banker icon when one of the quest's items is in your bank.
- **Questie's tracker shows it** as well, if you use Questie.
- **Leftover quest items get a mark**: destroy it, keep it, or no data.
- **Tooltips give the verdict first**, then the reason: the quest, its zone, and how many you have.
- **Close the bank with quest items inside** and one line in chat says how many and names the first two.
- **Bank open? Take it.** The checklist's "in bank" tag becomes a Take button, and each zone gets Take all: your quest items come out of the bank into your bags. **Put all in bank** does the reverse, most useful items first.

It never deletes or sells anything, and only moves quest items between bank and bags when you click. It labels; you decide.

![How it works](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/02-how-it-works.png?v=2)

## The marks

| Mark | Meaning |
|---|---|
| number | For the quest with that number. `3/5` means two quests use the item. |
| red `X` | Safe to destroy: every quest that used it is finished, or a player confirmed it is junk. |
| yellow `!` | Keep: a quest you haven't picked up, abandoned or reached yet needs it, or it starts one. |
| blue `!` | Keep: hand-in for a repeatable quest. |
| purple `!` | Keep: for a holiday or seasonal event quest (needs Questie). |
| green `!` | Keep: it opens something, it's a reward you reuse, or you haven't collected its look yet. |
| triangle | Not sure: a quest uses it, but the addon can't tell whether you still need it. Check the tooltip. |
| gray `?` | No data: no quest is known for this item, so keep it if unsure. |

![What the marks mean](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/03-marks.png?v=2)

## Getting started

Type `/why`, or click the gold question mark on your minimap. That is the only command you need.

It opens the checklist: every quest in your log, grouped by zone, with the zone you are in first.

- **Fold a zone** with a click. It stays folded, and its header still sums it up.
- **Progress on every item**: a bar and a count like `9/15`, and "Ready to turn in" on a finished quest.
- **Where to get what is missing**: what drops, holds or sells the item, and in which zone.
- **What is in the bank**: a red "in bank" tag on the item, and a count in its zone's header.
- **What you already used**: an empty vial you have filled is crossed out, so the next step stands out.
- **Leftover quest items** come last, in one foldable section per mark.
- **Hover over an item** for its tooltip, or shift-click it to link it in chat.

![The checklist: every quest by zone, with progress, where to find items, and what is in the bank](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/04-checklist.png?v=3)

Two buttons in the window's title bar open a drawer beside the checklist:

- **The book** shows what every mark means.
- **The gear** holds the settings: the theme, the size of the stamps on your items, and a tick box for the rest.
- **Hide the numbers on your items** if the checklist is enough. The marks stay, and so do the tooltips.
- **Move it** by its title bar and **resize it** by its corner. It keeps its place and size. Escape closes it.
- **Right-click the minimap button** to go straight to the settings, or drag the button around the minimap.

![Five themes: Parchment is the default, with Stone, Night, Horde and Alliance in the settings](https://raw.githubusercontent.com/ChrisMiho/WhyDoIHaveThisItem/main/curseforge/images/05-themes.png?v=2)

Parchment is the default theme. The marks and quest numbers keep their colors in every theme.

| Command | What it does |
|---|---|
| `/why` | The checklist. |
| `/why guide` | The checklist, with what the marks mean beside it. |
| `/why options` | The checklist, with the settings and themes beside it. |
| `/why bags` | Shows or hides the quest numbers on your items. |
| `/why size small` | Small numbers and marks on your items. Also `normal` and `large`. |
| `/why help` | Every command. Each setting has one. |

## What you need

- **[QuestieDB](https://www.curseforge.com/wow/addons/questiedb) is required.** It is the quest database: which items a quest needs and which quests are done.
- The CurseForge app installs it with the addon and keeps it up to date. Installing by hand? Install it too.
- **Questie is optional.** With it, seasonal quest items get the purple `!` and its tracker shows the numbers.
- **Bagnon is optional.** With it, the numbers appear on Bagnon's buttons and its memory of your bank is used.
- Without Bagnon, the default bags and bank work, and the addon learns your bank when you first open it.

## Good to know

- **A red `X` needs proof.** You finished a quest that used the item, and every other one is done or closed to you.
- **Doubt means no `X`.** A leftover the addon only remembers from a finished quest gets "keep" or the triangle.
- **A quest reward is not called junk.** It gets the green `!`, unless it can be worn, its look is already in your collection and its quests are done: then the `X`.
- **Quests for another race or class** leave the triangle, not an `X`, until you have finished one yourself.
- **A gray `?` means no record**, not junk. The database knows least about Forever's own new quests.
- **A hand-picked list fills the gaps** players report: dungeon keys, repeatable hand-ins, and doubtful items.
- **Only quest items get marks**, including gear labelled "Quest Item". Cloth and other trade goods get a number when a quest in your log needs them.
- **Everything is saved per character.**

## Found a `?` you can explain?

That is the most useful report there is. Open an [issue on GitHub](https://github.com/ChrisMiho/WhyDoIHaveThisItem/issues) with the item's name and what it is for.

If something looks broken, type `/why dump`, copy the text, and include it in the issue.

The dump also lists the quest items you destroyed and what the addon showed on each, to catch a wrong `X`.

Source and changelog: [github.com/ChrisMiho/WhyDoIHaveThisItem](https://github.com/ChrisMiho/WhyDoIHaveThisItem)
