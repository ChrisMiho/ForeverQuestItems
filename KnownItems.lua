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
	mark = "unsure"  (triangle) The database would call it safe to destroy once
	                            its quest is done, and there is a reason to
	                            doubt that. The line only holds back that X:
	                            any keep answer of the database still wins.
	                            Say the reason for the doubt in the note.

	To add an item, add one line:

		{ id = <item ID>, name = "<exact English item name>", mark = "<access, again, safe or unsure>", note = "<what it is for>" },

	- The name matters more than the ID. On an English client the addon marks
	  an item when its name is on this list, whatever ID is written here, so a
	  wrong ID can never mark the wrong item. The ID may be left out when it is
	  not known yet; it is what makes the line work in other languages.
	  scripts/review_known_items.py looks every name up in QuestieDB and prints
	  the ID to write, so a line can start out with a name only.
	- Keep the note to one short sentence that says what the item is for.
	- Real keys stay off: they live in the keyring and speak for themselves.
	- What belongs here and what does not is written down in docs/PRD.md.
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
	{ id = 18746, name = "Divination Scryer", mark = "access", note = "Summons Death Knight Darkreaver in Scholomance." },
	{ id = 22115, name = "Extra-Dimensional Ghost Revealer", mark = "access", note = "Shows the ghosts of the dungeon set quests." },

	-- Warlock epic mount: the ritual tools stay with you, to run the ritual again for another warlock
	{ id = 18663, name = "J'eevee's Jar", mark = "access", note = "Starts the Dreadsteed ritual in Dire Maul, for you or another warlock." },
	{ id = 18629, name = "Black Lodestone", mark = "access", note = "Repairs the bell, wheel and candle during the Dreadsteed ritual in Dire Maul." },
	{ id = 18670, name = "Xorothian Glyphs", mark = "access", note = "Needed for the Dreadsteed ritual in Dire Maul, for you or another warlock." },
	{ id = 18802, name = "Shadowy Potion", mark = "access", note = "Makes the demons of Jaedenar friendly, for the warlock Dreadsteed quests." },

	-- Trinkets that keep something open to you
	{ id = 12846, name = "Argent Dawn Commission", mark = "access", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 13209, name = "Seal of the Dawn", mark = "access", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 19812, name = "Rune of the Dawn", mark = "access", note = "Lets you loot Scourgestones while it is equipped." },
	{ id = 13544, name = "Spectral Essence", mark = "access", note = "Shows the ghosts of Caer Darrow." },
	{ id = 11511, name = "Cenarion Beacon", mark = "access", note = "Lets you loot Corrupted Soul Shards in Felwood while it is in your bags." },

	-- Hand-ins for Forever quests the quest database does not have yet (Loren Ravenlock's armor quests in Mount Hyjal,
	-- the Watchers' brooch). The review script does not watch access lines: when QuestieDB gains these quests,
	-- take the lines out by hand, so that a spare shows as junk once the quest is done.
	{ id = 285872, name = "Mantle of the Grand Crusader", mark = "access", note = "Hand-in for The Weight of the World, the shoulder armor quest in Mount Hyjal." },
	{ id = 285873, name = "Shattered Pauldron of Rivendare", mark = "access", note = "Hand-in for The Weight of the World, the shoulder armor quest in Mount Hyjal." },
	{ id = 285951, name = "Direhorn Matriarch's Heart", mark = "access", note = "Hand-in for Heart of Flesh, Heart of Stone, the chest armor quest in Mount Hyjal." },
	{ id = 285952, name = "Stone Heart of the Watcher", mark = "access", note = "Hand-in for Heart of Flesh, Heart of Stone, the chest armor quest in Mount Hyjal." },
	{ id = 285960, name = "Everfrost Sample", mark = "access", note = "Hand-in for The Path of Frost, the boot armor quest in Mount Hyjal." },
	{ id = 285962, name = "Gandling's Signet Ring", mark = "access", note = "Hand-in for The Path of Frost, the boot armor quest in Mount Hyjal." },
	{ id = 277153, name = "Intricate Filigree", mark = "access", note = "Hand-in for Secret of the Barrow Deeps, to reforge the Brooch of the Wardens." },

	-- The database calls these safe to destroy once their quest is done, and nobody has confirmed it
	{ id = 18804, name = "Lord Grayson's Satchel", mark = "unsure", note = "If you never opened it, a Divination Scryer is still inside." },
	{ id = 276785, name = "Danitha's Satchel", mark = "unsure", note = "If you never opened it, a Divination Scryer may still be inside." },
	{ id = 282416, name = "Glowing Recall Crystal", mark = "unsure", note = "Nobody has confirmed that it has no use after its quest." },
	{ id = 212982, name = "Squall-breakers Potion", mark = "unsure", note = "Nobody has confirmed that it has no use after its quest." },

	-- Repeatable hand-ins the quest database does not know (Forever's own content)
	{ id = 263439, name = "Deadwood Tribal Beads", mark = "again", note = "Hand-in for reputation with the Barkskin furbolgs." },
}
