--[[
	Access items: things worth keeping because they open a dungeon, summon a
	boss, or are used again and again long after their quest is done. They get
	the green "keep" mark, whatever kind of item they are.

	This list is hand-picked. To add an item, add one line:

		{ id = <item ID>, name = "<exact English item name>", note = "<what it is for>" },

	- The name matters as much as the ID. On an English client the addon only
	  marks the item when ID and name agree, and it also finds the item by name
	  when the ID here is wrong. A wrong ID can therefore never mark the wrong
	  item. /why dump lists every line that did not check out.
	- Keep the note to one short sentence that says what the item opens or does.
	- Only list items that open or summon something, or that you reuse. Real
	  keys stay off: they live in the keyring and speak for themselves.
	- What belongs here and what does not is written down in docs/DESIGN.md.
--]]

local _, ns = ...

ns.AccessItems = {
	-- Dungeon and raid entry
	{ id = 12344, name = "Seal of Ascension", note = "Opens Upper Blackrock Spire." },
	{ id = 16309, name = "Drakefire Amulet", note = "Lets you enter Onyxia's Lair." },
	{ id = 17191, name = "Scepter of Celebras", note = "Opens the portal inside Maraudon." },
	{ id = 17333, name = "Aqual Quintessence", note = "Douses a rune in Molten Core." },
	{ id = 22754, name = "Eternal Quintessence", note = "Douses the runes in Molten Core, again and again." },

	-- Boss summons and tools
	{ id = 9240, name = "Mallet of Zul'Farrak", note = "Summons Gahz'rilla in Zul'Farrak." },
	{ id = 21986, name = "Banner of Provocation", note = "Summons Theldren in the Blackrock Depths arena." },
	{ id = 22057, name = "Brazier of Beckoning", note = "Summons the dungeon set bosses." },
	{ id = 22056, name = "Brazier of Invocation", note = "Summons the dungeon set bosses." },
	{ id = 18746, name = "Divination Scryer", note = "Used for the dungeon set boss summons." },
	{ id = 22115, name = "Extra-Dimensional Ghost Revealer", note = "Shows the ghosts of the dungeon set quests." },

	-- Trinkets that keep something open to you
	{ id = 12846, name = "Argent Dawn Commission", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 13209, name = "Seal of the Dawn", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 19812, name = "Rune of the Dawn", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 13544, name = "Spectral Essence", note = "Shows the ghosts of Caer Darrow." },
}
