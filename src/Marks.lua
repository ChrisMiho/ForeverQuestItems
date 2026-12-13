--[[
	What to stamp on an item that matches no quest in the log: the MARKS table,
	the hand-picked list from KnownItems.lua, and Classify, which picks the mark.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local IsCompleted, IsQuestClass, ItemName = ns.IsCompleted, ns.IsQuestClass, ns.ItemName
local classCache, BuildNeedIndex, GetQuestieDB = ns.classCache, ns.BuildNeedIndex, ns.GetQuestieDB
local QuestState, RelatedQuests, RewardQuests = ns.QuestState, ns.RelatedQuests, ns.RewardQuests
local UnfinishedLater = ns.UnfinishedLater

local WAITING = { kind = "wait" }

local WARNING_ICON = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14:14|t" -- the game's own alert triangle

-- One entry per situation an item can be in when it matches nothing in the log.
-- X destroy, ! keep (the colour says why), ? no data, and a warning triangle for "not sure".
--   mark: what is stamped on the item   tip: first tooltip line
--   group: checklist heading            guide: the line in the guide window
local MARKS = {
	safe = {
		mark = "|cffff3030X|r",
		tip = "|cffff3030Safe to destroy|r - its quest is finished:",
		group = "|cffff3030X  Safe to destroy|r |cffaaaaaa- every quest that uses it is finished|r",
		guide = "Safe to destroy: every quest that used it is finished.",
	},
	future = {
		mark = "|cffffd100!|r",
		tip = "|cffffd100Keep|r - for a quest you do not have yet:",
		group = "|cffffd100!  Keep|r |cffaaaaaa- for a quest you do not have yet|r",
		guide = "Keep: a quest you have not picked up needs it, or it starts one.",
	},
	again = {
		mark = "|cff4da6ff!|r", -- blue, like the game's own marker for repeatable quests
		tip = "|cff4da6ffKeep|r - hand-in for a repeatable quest:",
		group = "|cff4da6ff!  Keep|r |cffaaaaaa- hand-in for a repeatable quest|r",
		guide = "Keep: a hand-in for a repeatable quest.",
	},
	event = {
		mark = "|cffd580ff!|r",
		tip = "|cffd580ffKeep|r - for a seasonal event quest:",
		group = "|cffd580ff!  Keep|r |cffaaaaaa- for a seasonal event quest|r",
		guide = "Keep: for a holiday or seasonal event quest.",
	},
	access = {
		mark = "|cff7dff5a!|r",
		tip = "|cff7dff5aKeep|r - you still use this:",
		group = "|cff7dff5a!  Keep|r |cffaaaaaa- opens a dungeon, summons a boss, or is a quest reward you reuse|r",
		guide = "Keep: it opens a dungeon, summons a boss, or is a quest reward you reuse.",
	},
	unsure = {
		mark = WARNING_ICON, -- the one mark that is not a letter: a quest is named, so read the tooltip
		tip = "|cffff9a3cNot sure|r - a quest is known for it, but not whether you still need it:",
		group = WARNING_ICON .. "  |cffff9a3cNot sure|r "
			.. "|cffaaaaaa- a quest is known for it, but not whether you still need it|r",
		guide = "Not sure: a quest is known for it, but not whether you still need it. Check the tooltip.",
	},
	unknown = {
		mark = "|cff999999?|r",
		tip = "|cff999999No data|r - no quest is known for this item, keep it if unsure",
		group = "|cff999999?  No data|r |cffaaaaaa- no quest is known for it, keep if unsure|r",
		guide = "No data: no quest is known for it. Keep it if unsure.",
	},
}

local MARK_ORDER = { "safe", "future", "again", "event", "access", "unsure", "unknown" }


--[[ The hand-picked list (KnownItems.lua) ]]--

local knownList = {}                 -- the usable lines of the list

local knownByID, knownByName = {}, {}

local knownCache = {}                -- itemID -> entry | false, once the item's name is known

local KNOWN_MARKS = { access = true, again = true, safe = true } -- the marks a line of the list may ask for

for _, entry in ipairs(type(ns) == "table" and type(ns.KnownItems) == "table" and ns.KnownItems or {}) do
	-- a line needs a name and a mark this addon has; anything else is skipped rather than trusted
	if type(entry) == "table" and type(entry.name) == "string" and KNOWN_MARKS[entry.mark] then
		knownList[#knownList + 1] = entry
		knownByName[entry.name] = entry
		if type(entry.id) == "number" then
			knownByID[entry.id] = entry
		end
	end
end

-- Item names in the list are English, so they can only be checked on an English client.
local locale = GetLocale and GetLocale()

local ENGLISH = locale == "enUS" or locale == "enGB"

-- The list entry for an item, or nil. On an English client the name decides: an item with a
-- listed name counts whatever its ID, and an ID whose name disagrees is ignored.
local function KnownEntry(itemID)
	if type(itemID) ~= "number" or #knownList == 0 then return end

	local cached = knownCache[itemID]
	if cached ~= nil then
		return cached or nil
	end
	if not ENGLISH then
		return knownByID[itemID]
	end

	local name = ItemName(itemID)
	if not name then return end -- not loaded yet: ask again later

	local entry = knownByName[name]
	knownCache[itemID] = entry or false
	return entry
end

-- Which lines of the list check out, for /why dump
local function KnownReport()
	local good, notes = 0, {}
	for _, entry in ipairs(knownList) do
		local name = entry.id and ItemName(entry.id)
		if not entry.id then
			notes[#notes + 1] = ("'%s' has no ID yet: it only works on an English client"):format(entry.name)
		elseif not ENGLISH or name == entry.name then
			good = good + 1
		elseif name then
			notes[#notes + 1] = ("%d is '%s', expected '%s'"):format(entry.id, name, entry.name)
		else
			notes[#notes + 1] = ("%d (%s) is not known to the client yet, or does not exist"):format(entry.id, entry.name)
		end
	end
	sort(notes)
	return ("known items list: %d of %d lines check out"):format(good, #knownList), notes
end

-- Items that can carry a mark: quest items, and anything on the hand-picked list
local function IsMarkable(itemID)
	return IsQuestClass(itemID) or KnownEntry(itemID) ~= nil
end


--[[ Picking the mark ]]--

-- Sorts a markable item that matches nothing in the log into one of the MARKS kinds,
-- or "wait" while the quest database or its item index is not ready yet.
local function Classify(itemID)
	local cached = classCache[itemID]
	if cached then
		return cached
	end

	local known = KnownEntry(itemID)
	if known then
		local result = { kind = known.mark, note = known.note, states = "on the hand-picked list",
			confirmed = known.mark == "safe" or nil }
		classCache[itemID] = result
		return result
	end

	local QuestieDB = GetQuestieDB()
	local quests, starts = RelatedQuests(itemID)
	if not quests and QuestieDB and not ns.indexFailed then
		BuildNeedIndex()
		return WAITING
	end

	local lists = { open = {}, again = {}, event = {}, hidden = {}, done = {} }
	local states = {}
	quests = quests or {} -- no quest database: only this addon's own memory can tell
	for _, questID in ipairs(quests) do
		local state = QuestState(QuestieDB, questID)
		states[#states + 1] = questID .. "=" .. state
		local list = lists[(state == "active" and "open") or (state == "repeat" and "again") or state]
		if list then
			list[#list + 1] = questID
		end
	end

	-- the most "keep it" answer wins; safe to destroy only when nothing else applies
	local result
	if #lists.open > 0 then
		result = { kind = "future", quests = lists.open, starts = starts and tContains(lists.open, starts) and starts or nil }
	elseif #lists.again > 0 then
		result = { kind = "again", quests = lists.again }
	elseif #lists.event > 0 then
		result = { kind = "event", quests = lists.event }
	elseif #quests == 0 then
		result = { kind = "unknown" }
	elseif #lists.hidden > 0 then
		result = { kind = "unsure", quests = lists.hidden }
	else
		result = { kind = "safe", quests = lists.done }
	end

	-- the database knows nothing: fall back on what this addon saw the item belong to
	local past = result.kind == "unknown" and ns.db.history[itemID]
	if past then
		local label = tostring(past.title or ("Quest " .. tostring(past.id)))
		if past.zone then
			label = ("%s |cffffd100(%s)|r"):format(label, past.zone)
		end
		if not (past.done or IsCompleted(past.id)) then
			result = { kind = "future", label = label, dropped = true }
		else
			-- Its quest was turned in, but the database cannot say the item is finished with.
			-- That is not enough for an X: look down the quest chain, then settle for "not sure".
			local later = QuestieDB and UnfinishedLater(QuestieDB, past.id)
			local name = ItemName(itemID)
			if later then
				states[#states + 1] = "leftover of " .. tostring(past.id) .. ", chain continues with " .. later
				result = { kind = "future", quests = { later }, chain = true, from = label }
			else
				local twin = name and ns.itemTwins and ns.itemTwins[name] or nil
				states[#states + 1] = "leftover of " .. tostring(past.id) .. (twin and ", name shared with another item" or "")
				result = { kind = "unsure", label = label, leftover = true, twin = twin }
			end
		end
	end

	-- a quest reward is never called junk: it may be a key, a tool or an attunement piece
	if result.kind == "safe" or result.kind == "unknown" or result.kind == "unsure" then
		local rewards = RewardQuests(itemID)
		if rewards then
			states[#states + 1] = "reward of " .. table.concat(rewards, "/")
			result = { kind = "access", quests = rewards, reward = true }
		end
	end

	result.states = table.concat(states, ",") -- for /why dump
	classCache[itemID] = result
	return result
end


-- Shared with the other files
ns.MARKS = MARKS
ns.IsMarkable = IsMarkable
ns.Classify = Classify
ns.MARK_ORDER = MARK_ORDER
ns.KnownReport = KnownReport
