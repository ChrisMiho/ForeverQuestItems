--[[
	What to stamp on an item that matches no quest in the log: the MARKS table,
	the hand-picked list from KnownItems.lua, and Classify, which picks the mark.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local IsCompleted, IsQuestItem, ItemName, LookCollected = ns.IsCompleted, ns.IsQuestItem, ns.ItemName, ns.LookCollected
local classCache, BuildNeedIndex, GetQuestieDB = ns.classCache, ns.BuildNeedIndex, ns.GetQuestieDB
local QuestState, RelatedQuests, RewardQuests = ns.QuestState, ns.RelatedQuests, ns.RewardQuests
local UnfinishedLater = ns.UnfinishedLater

local WAITING = { kind = "wait" }

local WARNING_ICON = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14:14|t" -- the game's own alert triangle

-- One entry per situation an item can be in when it matches nothing in the log.
-- X destroy, ! keep (the color says why), ? no data, and a warning triangle for "not sure".
--   mark: what is stamped on the item   tip: first tooltip line, the verdict and its reason
--   name: checklist section heading     guide: the line in the guide window
-- Each verdict phrase comes from ns.VERDICT, so every place says it the same way.
local VERDICT, DOT = ns.VERDICT, ns.DOT

local function Entry(mark, color, verdict, reason)
	local text = VERDICT[verdict] .. DOT .. reason
	return { mark = mark, tip = "|cff" .. color .. VERDICT[verdict] .. "|r" .. DOT .. reason, name = text, guide = text }
end

local MARKS = {
	safe = Entry("|cffff3030X|r", "ff3030", "safe", "every quest that used it is finished"),
	future = Entry("|cffffd100!|r", "ffd100", "keep", "for a quest you haven't picked up"),
	again = Entry("|cff4da6ff!|r", "4da6ff", "keep", "hand-in for a repeatable quest"), -- blue, like the game's own marker
	event = Entry("|cffd580ff!|r", "d580ff", "keep", "for a holiday or seasonal event quest"),
	access = Entry("|cff7dff5a!|r", "7dff5a", "keep", "it opens something, or it's a reward you reuse"),
	look = Entry("|cff7dff5a!|r", "7dff5a", "keep", "you haven't collected its look yet"), -- green, like access
	unsure = Entry(WARNING_ICON, "ff9a3c", "unsure", "a quest uses this item, but not whether you still need it"),
	unknown = Entry("|cff999999?|r", "999999", "nodata", "no quest is known for this item, so keep it if unsure"),
}

local MARK_ORDER = { "safe", "future", "again", "event", "access", "look", "unsure", "unknown" }


--[[ The hand-picked list (KnownItems.lua) ]]--

local knownList = {}                 -- the usable lines of the list

local knownByID, knownByName = {}, {}

local knownCache = {}                -- itemID -> entry | false, once the item's name is known

-- the marks a line of the list may ask for
local KNOWN_MARKS = { access = true, again = true, safe = true, unsure = true }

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

-- Items that can carry a mark: quest items (filed as one, or labelled "Quest Item" on the tooltip),
-- and anything on the hand-picked list
local function IsMarkable(itemID)
	return IsQuestItem(itemID) or KnownEntry(itemID) ~= nil
end


--[[ Picking the mark ]]--

-- Sorts a markable item that matches nothing in the log into one of the MARKS kinds,
-- or "wait" while the quest database or its item index is not ready yet.
local function Classify(itemID)
	local cached = classCache[itemID]
	if cached then
		return cached
	end

	-- An "unsure" line does not decide the mark: it only holds back an X the database would give (further down).
	local known = KnownEntry(itemID)
	local doubted = known and known.mark == "unsure" and known or nil
	if known and not doubted then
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

	local lists = { open = {}, again = {}, event = {}, hidden = {}, done = {}, never = {} }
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
	elseif #lists.done == 0 then
		-- Every quest is closed to this race or class and none was finished. That rests on the database's
		-- limits alone, which are sometimes wrong, and the item may be of use to someone else: no X.
		result = { kind = "unsure", quests = lists.never, closed = true }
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

	-- an item that can be worn for its look is kept until that look is in the collection
	local look = LookCollected(itemID)
	if look == false and (result.kind == "safe" or result.kind == "unknown" or result.kind == "unsure") then
		states[#states + 1] = "look not collected"
		result = { kind = "look", quests = result.quests }
	end

	-- A quest reward is not called junk: it may be a key, a tool or an attunement piece. The one
	-- exception is gear whose look is collected and whose every quest is finished: an X.
	if result.kind == "safe" or result.kind == "unknown" or result.kind == "unsure" then
		local rewards = RewardQuests(itemID)
		if rewards and result.kind == "safe" and look == true then
			states[#states + 1] = "reward of " .. table.concat(rewards, "/") .. ", look collected"
			result.lookCollected = true
		elseif rewards then
			states[#states + 1] = "reward of " .. table.concat(rewards, "/")
			result = { kind = "access", quests = rewards, reward = true }
		end
	end

	-- the hand-picked list doubts that this item is junk after its quest: the triangle, never an X
	if doubted and result.kind == "safe" then
		states[#states + 1] = "X held back by the hand-picked list"
		result = { kind = "unsure", quests = result.quests, note = doubted.note }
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
