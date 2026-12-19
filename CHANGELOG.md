# Changelog

All notable changes to this addon are listed here.
Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- With the bank open, the checklist's red "in bank" tag becomes a **Take** button that moves that item from the bank into your bags, and each zone with items in the bank gets **Take all**. Stacks move one at a time; it stops and says so in chat if your bags fill up. Moving quest items between bank and bags is the only thing the addon ever moves, and only when you click.
- With the bank open, a **Put all in bank** button at the top of the checklist moves the quest items in your bags into the bank, most useful first: green `!`, items for your quests and yellow `!`, repeatables, seasonal, `?` and triangle, then the red `X`. If the bank fills up, the least useful stay in your bags and chat says so. Items for a quest that is ready to turn in stay with you.

### Fixed
- After making the window tall and then shorter, dragging it no longer snaps it to the top of the screen and keeps it stuck there.

## [1.8.0] - 2026-12-18

Quest items the game files as gear now get a mark, and the appearance collection decides whether a wearable quest item is still worth keeping.

### Added
- Gear labelled "Quest Item" on its tooltip now gets a mark like any other quest item, even when the game files it as armor or a weapon. Torch of Retribution is one: it had no mark before.
- Items you can wear for their look are kept, with a green `!` ("you haven't collected its look yet"), until that look is in your appearance collection.

### Changed
- A quest reward you can wear gets the red `X` once its look is in your collection and every quest that uses it is finished. Other rewards, such as keys and tools, stay green.

## [1.7.0] - 2026-12-17

A welcome line at login, and small touches that round the addon out: a re-number button in the settings, a tooltip on the addon list button, and an entry in the game's own options.

### Added
- A welcome line in chat at every login: the addon's name, its version and "Type /why to get started". Turn it off with "Welcome line at login" in the settings, or `/why welcome`. The first login after an update still shows what the update brings instead, now opening with the addon's full name.
- Settings: a button at the bottom, "Re-number quests from 1", does what `/why reset` does. It asks for a second click first. The addon's version is shown under it.
- The addon list button beside the minimap now shows a tooltip when you hover over it: click for your quest items, right-click for the settings.
- The game's own options (Options, then AddOns) now list the addon, with a button that opens its settings.

### Changed
- If QuestieDB is not installed, the addon says so in chat once per version instead of at every login.
- Chat: the addon's name and its `Why?` tag are now blue instead of gold, so its lines stand apart from other addons'.
- Settings: the "Reminder" heading is now "Chat", and holds the welcome line and the bank reminder.
- A window that was never resized is 100 pixels taller, so the settings page still fits without scrolling.

## [1.6.0] - 2026-12-16

The checklist crosses out quest items you have used up, and the addon keeps a record of the quest items you destroy.

### Added
- Checklist: an item a quest gave you that you have used up (an empty vial you filled) is crossed out and says "used", so the row beside it reads as the next step. It comes back if you hold the item again. This works for the item a quest hands you when you accept it, and for any other item the addon has seen in your bags; an item of the second kind that was used up before this update still says "none yet".
- Checklist: if you destroy the last of such an item, its row says "destroyed" in red instead, and still says where to get another.
- `/why dump` now lists the last 50 quest items you destroyed, with the number or mark the addon was showing on each. This helps find items that were wrongly marked safe to destroy. The addon only records: it never blocks a destroy.

## [1.5.0] - 2026-12-16

Two settings for the stamps on your items: hide the quest numbers, or draw numbers and marks smaller or larger.

### Added
- Settings: "On your items" under Numbers turns the quest numbers on your bag and bank items off or on (`/why bags`). With them off, the checklist, the quest log and the tooltip still say which quest an item is for, and the marks on leftover items stay.
- Settings: "Size on items", a dropdown under the theme, draws the numbers and marks on your items small, normal or large (`/why size small`, `/why size normal`, `/why size large`). Saved per character.

### Changed
- Settings: the "Bank" heading is now "Reminder" and "Shortcuts" is now "Minimap", with the tick boxes reworded to match.
- A window that was never resized is 80 pixels taller, so the whole settings page fits without scrolling.

### Fixed
- Dragging the window by its title bar: the window no longer stops at the edge of the screen while the cursor moves on. It can now slide partly off screen; the middle of its title bar always stays reachable.

## [1.4.0] - 2026-12-15

A resizable window, and a stricter rule for the red X: no "safe to destroy" without a finished quest.

### Added
- Resize the window: drag the grip in its bottom-right corner (or in the drawer's corner while the drawer is out). The list re-flows to the new width, and the size is saved per character.

### Changed
- Settings: the theme is picked from a dropdown that shows only the theme in use; click it for the list of all five. The settings page is about 70 pixels shorter for it.
- Checklist: when an item's count changes, its progress bar glides to the new amount instead of jumping.
- Checklist: a zone's rows fade in quickly (about a tenth of a second) when you click its header open.
- Checklist: a faint line now parts each quest from the one above it, so a quest and its items read as one group.
- Night theme: one family of colors instead of navy with bright purple bars. A near-black ground with a violet tint, quiet dusky bars, pale text, and lavender only for highlights, so it no longer looks like Alliance with purple added.

### Fixed
- Warlock epic mount: Black Lodestone, Xorothian Glyphs and J'eevee's Jar are now marked keep. They would have shown "safe to destroy" once Dreadsteed of Xoroth was done, although you can run the ritual again for another warlock. The Shadowy Potion no longer shows "no data".
- Eye of Blackhand and Eye of Drakkisath no longer show "safe to destroy" for classes the quest database wrongly leaves out of The Eyes of the Spire (warriors and shamans, for one). For Forever's own quests, a class limit in the database no longer counts as "this quest is closed to you".
- These no longer show "no data": the hand-ins for the shoulder, chest and boot armor quests in Mount Hyjal (Mantle of the Grand Crusader, Shattered Pauldron of Rivendare, Direhorn Matriarch's Heart, Stone Heart of the Watcher, Everfrost Sample, Gandling's Signet Ring), the Intricate Filigree, and the Cenarion Beacon.
- "Safe to destroy" now needs a quest you actually finished. An item whose quests are all for another race or class, with none finished, used to show the red X; it now shows the "not sure" triangle and says why.
- Four items now show the "not sure" triangle instead of "safe to destroy" after their quest, because nobody has confirmed they are junk: Lord Grayson's Satchel and Danitha's Satchel (an unopened one still holds a Divination Scryer), the Glowing Recall Crystal and the Squall-breakers Potion.
- Drawer: a page's scroll bar no longer stays behind when you switch between the settings and the guide.

## [1.3.1] - 2026-12-15

### Changed
- Checklist: every quest in your log is listed, in number order. Quests with no items used to be summed up in one line per zone ("+ 2 quests with no items"); each now has its own row, marked "No items to collect".

## [1.3.0] - 2026-12-15

A new look: one themed checklist window with a guide and settings drawer, five themes, and clearer wording everywhere. **This update adds files, so quit the game and restart it fully; `/reload` is not enough.**

### Added
- One themed window: the checklist is now the main window. Move it by its title bar and it stays where you put it, per character.
- A drawer slides out of the window's right side: the book button in the title bar shows what the marks mean, the gear shows the settings. Press the same button again to close it.
- Themes: pick Parchment, Stone, Night, Horde or Alliance at the top of the settings. The window changes at once; the marks and quest numbers keep their colors.

### Changed
- Checklist: drawn as rows in the window's theme. Each quest's number sits on a chip beside its title, with "Ready to turn in" when you can hand it in; each item shows its icon (edged in its quality's color), a progress bar and count, and a red "in bank" tag. Hover over an item for its tooltip, shift-click to link it in chat. Long section titles are cut short and shown whole on hover.
- `/why`, `/why list` and a click on the minimap or addon list button open the checklist. `/why guide` and `/why options` open it with that page in the drawer. Right-click the minimap or addon list button for the settings.
- The separate guide and options windows are replaced by the drawer. `/why swap` and the "/why opens the checklist" tick box are gone: `/why` always opens the checklist now.
- The debug report (`/why dump`) uses the current theme.
- Wording: tooltips, chat messages and the marks now give the verdict first, then the reason ("Keep · for a quest you haven't picked up"), with correct plurals and no dashes. A quest item's tooltip shows its zone and how many you have collected.
- Bank reminder: names the items you left ("You left 2 quest items in the bank: [A] and [B]."). Error, toggle and `/why help` messages read more clearly too.
- Chat: the login line shows only once after installing or updating, and says what's new.

## [1.2.0] - 2026-12-14

Numbers on Questie's tracker, an options window, and a tidier quest log.

### Added
- Questie's tracker: each tracked quest's title starts with the quest's number, the same one the quest log shows. Turn it off in the options, or with `/why tracker`.
- An options window (`/why options`, or the Options button on the guide): every setting as a tick box, grouped, with a line on what it does. The guide is now only the key to the marks.
- Options: a tick box that makes `/why` open the checklist instead of the guide (also `/why swap`). `/why guide` always opens the guide.
- Checklist: a Guide button in the title bar opens the guide.

### Changed
- Bank: closing the bank no longer lists every quest item left inside. One line says how many are still in the bank and how many you carry; the checklist shows which.
- Checklist: the heading over the marked items now reads "Quest items with no active quest".

### Fixed
- Quest log: the number made long quest titles wrap onto a second line, and such a quest ran into the one below it. The number now sits in the margin to the left of the title, with the banker icon under it, so titles keep their full width.

## [1.1.1] - 2026-12-14

The first release that is also published on CurseForge.

### Changed
- Spelling is now American throughout ("color", "gray").

## [1.1.0] - 2026-12-13

The addon has a new name, and the checklist is rebuilt around zones. **After
updating, delete the old `WhyDoIHaveThis` folder and restart the game fully.**

### Changed
- The addon is now called **Why Do I Have This Item?** and its folder is `WhyDoIHaveThisItem`, because the old name was taken. Delete the old `WhyDoIHaveThis` folder from `Interface\AddOns` when you update, or both copies load. Settings and the remembered bank start fresh; to keep them, see "Updating from WhyDoIHaveThis" in the README. `/whydoihavethis` is now `/whydoihavethisitem`; `/why` is unchanged.
- Checklist: quests are grouped by zone, as in the quest log, with the zone you are in first. Click a zone to collapse it; it stays that way between sessions. Each zone's header shows how many quests it has, how many still need items, and how many items are in the bank.
- Checklist: each item shows how far along it is (`3/8`) instead of only a bag count. Quests with no items fold into one line per zone.
- Checklist: items for no quest in your log get one collapsible section per mark, instead of a single long section.
- QuestieDB is listed as a required dependency, so the CurseForge app installs it and keeps it updated. It is still a separate addon and is never part of this one.
- The license is now GPL-3.0 (it was MIT).

### Added
- Checklist: an item you still need, and do not have in the bank, shows where it comes from: what drops, holds or sells it, and the zone.
- Releases on GitHub have a second zip, ending in `-with-QuestieDB`, that also holds QuestieDB, for installing by hand.

## [1.0.4] - 2026-12-13

No change to the addon itself.

### Fixed
- Release notes no longer start with an empty "Unreleased" heading.

## [1.0.3] - 2026-12-13

A red `X` is now only shown on evidence, the addon has its own icon, and its
code is split into several files. **After updating, exit the game fully and
start it again: a `/reload` is not enough for this update.**

### Changed
- Marks: a red `X` is now only shown on evidence. An item the addon merely remembers as the leftover of a quest you turned in no longer gets one. It shows `!` (keep) while a later quest in the same chain is not finished, and the warning triangle ("probably safe") otherwise. If another item shares its name, the tooltip says it may be used again.
- Marks: a leftover can be confirmed as junk for everyone by adding it to the hand-picked list as `safe`, which gives it the red `X`.
- Marks: the warning triangle is now worded as "a quest is known for it, but not whether you still need it", in the tooltip, guide and checklist.
- Icon: the minimap button and the addon list now show the addon's own gold question mark instead of a borrowed note icon.
- The addon's code is split into several files. Nothing behaves differently, but the game only notices new files when it starts: after updating, exit the game fully and start it again. A `/reload` is not enough for this update.

## [1.0.2] - 2026-12-13

`/why` opens the guide, and the guide and checklist no longer overlap.

### Fixed
- Windows: the guide and the checklist no longer open on top of each other. Opening one closes the other, including through the guide's "Open checklist" button.

### Changed
- Commands: `/why` now opens the guide, the window that explains everything. The checklist moved to `/why list`. The minimap button is unchanged: left-click for the guide, right-click for the checklist.
- Guide: the lines explaining the numbers on items now say plainly that the number is the quest's number in your quest log.

## [1.0.1] - 2026-12-12

More kinds of item are explained: dungeon keys and tools, repeatable and
seasonal hand-ins, and quest rewards. The marks settle on three shapes.

### Added
- Marks: a green `!` for access items. A hand-picked list (`KnownItems.lua`) covers things that open a dungeon or summon a boss, such as the Seal of Ascension, the Drakefire Amulet and the Scepter of Celebras, whatever kind of item they are. A quest-type item that a quest gave as a reward also gets it, and is never marked safe to destroy.
- Marks: a purple `!` for items of holiday and seasonal event quests, with the event's name in the tooltip. This needs Questie; with QuestieDB alone they show the yellow `!`.
- Marks: a warning triangle for an item whose quest is known but may not be available in this game. The gray `?` now only means that no quest is known for the item at all.
- Marks: the hand-picked list also covers repeatable hand-ins the quest database does not know. The Deadwood Tribal Beads for the Barkskin furbolgs are the first, and now show the blue `!`.

### Changed
- Marks: `X` means destroy, `!` means keep (the color says why) and `?` means no data. The tooltip always gives the reason.
- Marks: an item shows no mark while the quest database is still loading, instead of a `?`.

### Fixed
- Marks: an item whose mark was not known the first time its bag was drawn (the quest database still loading after login or a reload) now gets its mark as soon as it is known, instead of staying blank until the bag changed.
- Marks: an item for a repeatable or daily quest now gets a blue `!` (keep), with "hand-in for a repeatable quest" in its tooltip and its own section in the checklist. It could show `?` before, because Questie hides many repeatable hand-ins.
- Debugging: `/why dump` lists every quest tied to an unmatched item and how each was judged.

## [1.0.0] - 2026-12-12

The first release. The addon gets its name, a guide window and a minimap
button, so it can be used without typing a command.

### Added
- Guide: a window that explains every mark on your items and in the quest log, with tick boxes for the options and a button for the checklist. Open it with `/why guide`.
- Minimap button: left-click for the guide, right-click for the checklist, drag to move it. `/why minimap` hides it. The addon is also in the addon list next to the minimap.
- Login: one short chat line gives the addon's name and version and the command to get started, `/why guide`.

### Changed
- Name: the addon is now called **WhyDoIHaveThis** (it was Forever Quest Items), and its chat command is `/why` instead of `/fqi`. `/whydoihavethis` works as the long form.
- Marks: without QuestieDB, or when its item index cannot be built, a quest item no longer stays on "still checking" forever. It shows `?`, or what the addon itself remembers about it.
- Performance: item data arriving for other addons no longer triggers a full refresh. Only items this addon was waiting on do.
- Leftovers: remembered leftovers are forgotten once you no longer hold the item.
- The version shown by `/why` and `/why dump` now comes from the release tag.

### Fixed
- QuestieDB: a refused database version is asked for once per session, so QuestieDB's own warning is not repeated.
- Bank: a bank tab the client refuses to read no longer stops the rest of the scan.
- Startup: on a client without the APIs the addon needs, it says so once and stays off instead of raising errors.

## [0.7.0] - 2026-12-12

The first version under version control, then named Forever Quest Items. It gathers a day of prototyping.

### Added
- Numbers: every quest in the log holds a numbered spot until it is turned in or abandoned. Its items carry the number on their bag and bank buttons, in Bagnon and in the default bags and bank.
- Tooltips: a numbered item shows its quest's number, zone and name.
- Quest log: each quest title starts with its number, with a banker icon when one of the quest's items is in the bank.
- Marks: a quest item that matches no quest in the log is marked `X` (safe to destroy), `!` (keep, a quest still uses it) or `?` (unknown), with the reason in its tooltip.
- Checklist: `/fqi` lists every numbered quest with its items and where they are, and the unmatched quest items grouped by mark.
- Bank: closing the bank warns about quest items left in it. Bank contents are read from Bagnon when it has them.
- Matching: items come from QuestieDB (with or without Questie), from the quest's objective text, and from what a quest giver hands over on accept. Leftovers of a finished quest are remembered.
- Debugging: errors are caught and logged, and `/fqi dump` shows the addon's state and log for bug reports.
