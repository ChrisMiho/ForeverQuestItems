--[[
	Known items: a hand-picked list of items the quest database cannot explain
	by itself. Each line says which mark the item gets and why.

	mark = "access"  (green !)  It opens a dungeon, summons a boss, or is used
	                            again and again long after its quest is done.
	mark = "again"   (blue !)   It is a hand-in for a repeatable quest that the
	                            quest database does not know, typically one of
	                            Forever's own reputation hand-ins.
	mark = "safe"    (red X)    A player has confirmed it is junk once its quest
	                            is done, and the database cannot say so itself.
	                            Use it only when someone has actually checked:
	                            the whole quest chain is finished and the item
	                            is still there. Say which quest in the note.

	To add an item, add one line:

		{ id = <item ID>, name = "<exact English item name>", mark = "<access, again or safe>", note = "<what it is for>" },

	- The name matters more than the ID. On an English client the addon marks
	  an item when its name is on this list, whatever ID is written here, so a
	  wrong ID can never mark the wrong item. The ID may be left out when it is
	  not known yet; it is what makes the line work in other languages.
	  scripts/review_known_items.py looks every name up in QuestieDB and prints
	  the ID to write, so a line can start out with a name only.
	- Keep the note to one short sentence that says what the item is for.
	- Real keys stay off: they live in the keyring and speak for themselves.
	- What belongs here and what does not is written down in docs/DESIGN.md.
	- QuestieDB keeps growing. scripts/review_known_items.py (run by every build)
	  says which lines it has caught up with; those lines should then go.
--]]

local _, ns = ...

ns.KnownItems = {
	-- Dungeon and raid entry
	{ id = 12344, name = "Seal of Ascension", mark = "access", note = "Opens Upper Blackrock Spire." },
	{ id = 16309, name = "Drakefire Amulet", mark = "access", note = "Lets you enter Onyxia's Lair." },
	{ id = 17191, name = "Scepter of Celebras", mark = "access", note = "Opens the portal inside Maraudon." },
	{ id = 17333, name = "Aqual Quintessence", mark = "access", note = "Douses a rune in Molten Core." },
	{ id = 22754, name = "Eternal Quintessence", mark = "access", note = "Douses the runes in Molten Core, again and again." },

	-- Boss summons and tools
	{ id = 9240, name = "Mallet of Zul'Farrak", mark = "access", note = "Summons Gahz'rilla in Zul'Farrak." },
	{ id = 21986, name = "Banner of Provocation", mark = "access", note = "Summons Theldren in the Blackrock Depths arena." },
	{ id = 22056, name = "Brazier of Beckoning", mark = "access", note = "Summons the dungeon set bosses." },
	{ id = 22057, name = "Brazier of Invocation", mark = "access", note = "Summons the dungeon set bosses." },
	{ id = 18746, name = "Divination Scryer", mark = "access", note = "Used for the dungeon set boss summons." },
	{ id = 22115, name = "Extra-Dimensional Ghost Revealer", mark = "access", note = "Shows the ghosts of the dungeon set quests." },

	-- Trinkets that keep something open to you
	{ id = 12846, name = "Argent Dawn Commission", mark = "access", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 13209, name = "Seal of the Dawn", mark = "access", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 19812, name = "Rune of the Dawn", mark = "access", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 13544, name = "Spectral Essence", mark = "access", note = "Shows the ghosts of Caer Darrow." },

	-- Repeatable hand-ins the quest database does not know (Forever's own content)
	{ id = 263439, name = "Deadwood Tribal Beads", mark = "again", note = "Hand-in for reputation with the Barkskin furbolgs." },
}
