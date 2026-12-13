--[[
	Why Do I Have This?
	Every quest in the log holds a numbered spot until it is turned in or
	abandoned. Items that belong to a quest get that number stamped on their
	bag / bank button, so you can see at a glance what goes with what.
--]]

local ADDON, ns = ...

local PREFIX = "|cff66ccffWhyDoIHaveThis:|r "

-- The packager stamps the git tag into the TOC; a plain copy of the repo still has the token.
local VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
if type(VERSION) ~= "string" or VERSION == "" or VERSION:find("^@") then
	VERSION = "dev"
end

if not (C_Container and C_Timer and C_QuestLog and hooksecurefunc) then
	print(PREFIX .. "this game client is not supported, the addon stays off.")
	return
end
local LOG_LIMIT = 300
local PALETTE = {
	"ffd100", "40c8ff", "7dff5a", "ff7d3c", "e68cff",
	"ffffff", "ff5a8c", "3cf0c8", "c8b46e", "9aa5ff",
}

local db                      -- per-character saved variables
local slotOf = {}             -- questID -> slot number
local byItem, byName = {}, {} -- itemID / item name -> { slot, ... }
local lookupCache = {}        -- itemID -> { slot, ... } | false
local pending = {}            -- questIDs accepted but maybe not visible in the log
local buttons = setmetatable({}, { __mode = "k" }) -- item button -> state
local stamped = setmetatable({}, { __mode = "k" }) -- quest log button -> state
local settled = false         -- quest log is trustworthy (a while after login)
local turnedIn = {}           -- questID -> true, quests handed in this session
local bankOpen = false
local listFrame, dumpFrame, guideFrame, minimapButton
local status = {}             -- what got hooked / detected, shown in /why dump

local Container = C_Container


--[[ Debug log and error handling ]]--

local earlyLog = {}
local seenErrors = {}

local function Secret(value)
	return issecretvalue and issecretvalue(value) or false
end

local function Log(...)
	local parts = {}
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		if Secret(value) then
			parts[i] = "<secret>"
		else
			local ok, text = pcall(tostring, value)
			parts[i] = ok and text or "<?>"
		end
	end

	local line = date("%H:%M:%S ") .. table.concat(parts, " ")
	local log = db and db.log or earlyLog
	log[#log + 1] = line
	while #log > LOG_LIMIT do
		table.remove(log, 1)
	end

	if db and db.opts and db.opts.debug then
		print(PREFIX .. "|cff999999" .. line .. "|r")
	end
end

local function OnError(where, err)
	local message = Secret(err) and "<secret error>" or tostring(err)
	local stack = debugstack and debugstack(3, 5, 0) or ""
	Log("ERROR in", where, "-", message, "\n" .. stack)

	local key = where .. message
	if not seenErrors[key] then -- tell the player once per distinct error, never spam
		seenErrors[key] = true
		print(PREFIX .. "|cffff5050error in " .. where .. "|r - type |cffffffff/why dump|r for details.")
	end
end

-- wraps fn so that an error is logged instead of breaking whoever called us
local function Safe(where, fn)
	local function handler(err)
		OnError(where, err)
	end
	return function(...)
		return xpcall(fn, handler, ...)
	end
end

local function After(delay, where, fn)
	C_Timer.After(delay, Safe(where, fn))
end


--[[ Small API wrappers (the client mixes classic and modern APIs) ]]--

local function NumLogEntries()
	local f = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) or GetNumQuestLogEntries
	return f and f() or 0
end

-- returns title, isHeader, questID, isHidden
local function LogEntry(i)
	if C_QuestLog and C_QuestLog.GetInfo then
		local info = C_QuestLog.GetInfo(i)
		if info then
			return info.title, info.isHeader, info.questID, info.isHidden
		end
	elseif GetQuestLogTitle then
		local title, _, _, isHeader, _, _, _, questID = GetQuestLogTitle(i)
		return title, isHeader, questID
	end
end

local function IsOnQuest(questID)
	if C_QuestLog and C_QuestLog.IsOnQuest then
		return C_QuestLog.IsOnQuest(questID)
	end
	return false
end

local function QuestTitle(questID)
	if C_QuestLog then
		local f = C_QuestLog.GetTitleForQuestID or C_QuestLog.GetQuestInfo
		local title = f and f(questID)
		if type(title) == "string" and title ~= "" then
			return title
		end
	end
end

local wanted = {} -- itemID -> true while the client is still loading its name, false once that failed

local function ItemName(itemID)
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name = f and (f(itemID)) or nil
	if not name and type(itemID) == "number" and wanted[itemID] == nil then
		wanted[itemID] = true
	end
	return name
end

local function ItemLink(itemID)
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if f then
		local _, link = f(itemID)
		return link
	end
end

local function IsQuestClass(itemID)
	local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if f then
		local _, _, _, _, _, classID = f(itemID)
		return classID == 12
	end
end

local function Colour(slot)
	return PALETTE[(slot - 1) % #PALETTE + 1]
end

local function Tag(slot)
	return ("|cff%s#%d|r"):format(Colour(slot), slot)
end

-- "#3 Zone - Quest name", the zone first because that is how the quest log is grouped
local function Describe(n)
	local slot = db.slots[n]
	if not slot then
		return Tag(n)
	end
	local zone = slot.zone and ("|cffffd100" .. slot.zone .. "|r  ") or ""
	return ("%s  %s|cffffffff%s|r"):format(Tag(n), zone, slot.title or ("Quest " .. slot.id))
end


--[[ Questie ]]--

local questieDB
local QUESTIEDB_CONTRACT = 6 -- the QuestieDB API version this was written against
local questieRefused          -- QuestieDB turned this contract down: do not ask again this session

-- The quest database. QuestieDB is its own addon and is enough by itself; the
-- Questie addon is only used as a fallback and for a few extra checks.
local function GetQuestieDB()
	if questieDB then
		return questieDB
	end

	local state, adapter = "QuestieDB not installed", nil

	if questieRefused then
		state = questieRefused
	elseif type(GetLibQuestieDB) == "function" then
		local ok, lib, message = pcall(GetLibQuestieDB, QUESTIEDB_CONTRACT, ADDON)
		local usable = ok and type(lib) == "table" and type(lib.Quest) == "table" and type(lib.Item) == "table"
			and type(lib.Quest.Get) == "function" and type(lib.Item.Get) == "function"
			and type(lib.Quest.GetAllIds) == "function"
		if usable then
			local okIds, ids = pcall(lib.Quest.GetAllIds, true)
			adapter = {
				QueryQuestSingle = lib.Quest.Get,
				QueryItemSingle = lib.Item.Get,
				QuestPointers = okIds and type(ids) == "table" and ids or nil,
			}
			state = "ready, QuestieDB " .. (_G.QuestieLoader and "with Questie" or "standalone")
		else
			questieRefused = "QuestieDB refused: " .. tostring(ok and message or lib)
			state = questieRefused
		end
	end

	if not adapter then -- older setups: reach the database through Questie itself
		local loader = _G.QuestieLoader
		if loader and loader.ImportModule then
			local ok, module = pcall(loader.ImportModule, loader, "QuestieDB")
			if not ok or type(module) ~= "table" then
				state = "Questie module unavailable"
			elseif not module.QueryQuestSingle then
				state = "Questie database not ready yet"
			else
				state, adapter = "ready, through Questie", module
			end
		end
	end

	if status.questie ~= state then
		status.questie = state
		Log("quest database:", state)
	end
	questieDB = adapter
	return adapter
end

local function QuestieModule(name)
	local loader = _G.QuestieLoader
	if loader and loader.ImportModule then
		local ok, module = pcall(loader.ImportModule, loader, name)
		if ok and type(module) == "table" then
			return module
		end
	end
end

local function QuestieQuery(QuestieDB, questID, key)
	local ok, value = pcall(QuestieDB.QueryQuestSingle, questID, key)
	if ok then
		return value
	elseif not seenErrors["questie" .. key] then
		seenErrors["questie" .. key] = true
		Log("Questie query failed:", key, questID, value)
	end
end


--[[ Learning which items belong to a quest, and which zone it is from ]]--

local function LearnFromQuestie(QuestieDB, questID, items)
	local objectives = QuestieQuery(QuestieDB, questID, "objectives")
	if type(objectives) == "table" and type(objectives[3]) == "table" then
		for _, objective in pairs(objectives[3]) do
			if type(objective) == "table" and type(objective[1]) == "number" then
				items[objective[1]] = true
			end
		end
	end
	if type(objectives) == "table" and type(objectives[6]) == "table" then -- {spell, text, item it is cast with}
		for _, objective in pairs(objectives[6]) do
			if type(objective) == "table" and type(objective[3]) == "number" and objective[3] > 0 then
				items[objective[3]] = true
			end
		end
	end

	local source = QuestieQuery(QuestieDB, questID, "sourceItemId")
	if type(source) == "number" and source > 0 then
		items[source] = true
	end

	local required = QuestieQuery(QuestieDB, questID, "requiredSourceItems")
	if type(required) == "table" then
		for _, id in pairs(required) do
			if type(id) == "number" and id > 0 then
				items[id] = true
			end
		end
	end
end

local textsOf = {} -- questID -> lowercased objective texts of this session

local function LearnFromObjectives(questID, names)
	if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return end

	local objectives = C_QuestLog.GetQuestObjectives(questID)
	if type(objectives) ~= "table" then return end

	local texts = {}
	textsOf[questID] = texts
	for _, objective in pairs(objectives) do
		local text = objective.text
		if type(text) == "string" and not Secret(text) and text ~= "" then
			texts[#texts + 1] = text:lower()
		end
		if objective.type == "item" and type(text) == "string" and not Secret(text) then
			-- "Item Name: 3/8" (classic) or "3/8 Item Name" (modern)
			local name = text:match("^(.-):%s*%d+%s*/%s*%d+") or text:match("^%d+%s*/%s*%d+%s+(.+)$")
			name = name and strtrim(name)
			if name and name ~= "" then
				names[name] = true
			end
		end
	end
end

local function ZoneFromQuestie(QuestieDB, questID)
	local zone = QuestieQuery(QuestieDB, questID, "zoneOrSort")
	if type(zone) == "number" and zone > 0 and C_Map and C_Map.GetAreaInfo then
		local name = C_Map.GetAreaInfo(zone)
		if type(name) == "string" and name ~= "" then
			return name
		end
	end
end

local function CountKeys(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

local function Learn(slot, QuestieDB, header)
	slot.items = slot.items or {}
	slot.names = slot.names or {}
	local before = CountKeys(slot.items) + CountKeys(slot.names)

	if QuestieDB then
		LearnFromQuestie(QuestieDB, slot.id, slot.items)
	end
	LearnFromObjectives(slot.id, slot.names)

	-- the header the quest sits under in your own log wins, Questie fills the gap
	local zone = header or slot.zone or (QuestieDB and ZoneFromQuestie(QuestieDB, slot.id))
	if zone ~= slot.zone then
		slot.zone = zone
		Log("zone of quest", slot.id, "=", zone)
	end

	local after = CountKeys(slot.items) + CountKeys(slot.names)
	if after ~= before then
		Log("quest", slot.id, slot.title, "now has", CountKeys(slot.items), "item ids and",
			CountKeys(slot.names), "item names")
	end
end

--[[ Every quest that uses an item, in the log or not (from Questie) ]]--

local needIndex        -- itemID -> { questID, ... }; nil until built
local indexBuilding = false
local indexFailed = false
local classCache = {}  -- itemID -> classification
local OnIndexBuilt     -- set further down

-- Questie only knows the items of each quest, so walk every quest once, a few per frame
local function BuildNeedIndex()
	if needIndex or indexBuilding or indexFailed then return end

	local QuestieDB = GetQuestieDB()
	if not (QuestieDB and type(QuestieDB.QuestPointers) == "table") then return end
	indexBuilding = true

	local ids = {}
	for questID in pairs(QuestieDB.QuestPointers) do
		ids[#ids + 1] = questID
	end
	Log("building the item index over", #ids, "quests")

	local building, at = {}, 0
	local function add(itemID, questID)
		if type(itemID) == "number" and itemID > 0 then
			local list = building[itemID]
			if not list then
				list = {}
				building[itemID] = list
			end
			list[#list + 1] = questID
		end
	end

	local step, run
	run = Safe("item index", function()
		local stop = math.min(at + 150, #ids)
		for i = at + 1, stop do
			local questID = ids[i]
			local objectives = QuestieQuery(QuestieDB, questID, "objectives")
			if type(objectives) == "table" then
				for _, objective in pairs(type(objectives[3]) == "table" and objectives[3] or {}) do
					add(type(objective) == "table" and objective[1], questID)
				end
				for _, objective in pairs(type(objectives[6]) == "table" and objectives[6] or {}) do
					add(type(objective) == "table" and objective[3], questID)
				end
			end
			local required = QuestieQuery(QuestieDB, questID, "requiredSourceItems")
			for _, itemID in pairs(type(required) == "table" and required or {}) do
				add(itemID, questID)
			end
			add(QuestieQuery(QuestieDB, questID, "sourceItemId"), questID)
		end
		at = stop

		if at < #ids then
			C_Timer.After(0, step)
		else
			needIndex, indexBuilding = building, false
			Log("item index built:", CountKeys(building), "items are used by quests")
			OnIndexBuilt()
		end
	end)
	function step()
		if not run() then -- logged by Safe; give up rather than retry every frame
			indexBuilding, indexFailed = false, true
			OnIndexBuilt()
		end
	end
	step()
end

-- returns every quest Questie ties to the item, and the quest the item starts; nil while not ready
local function RelatedQuests(itemID)
	local QuestieDB = GetQuestieDB()
	if not (QuestieDB and needIndex) then return end

	local list, seen, starts = {}, {}, nil
	local function add(questID)
		if type(questID) == "number" and questID > 0 and not seen[questID] then
			seen[questID] = true
			list[#list + 1] = questID
		end
	end

	for _, questID in ipairs(needIndex[itemID] or {}) do
		add(questID)
	end
	if QuestieDB.QueryItemSingle then
		local ok, related = pcall(QuestieDB.QueryItemSingle, itemID, "relatedQuests")
		if ok and type(related) == "table" then
			for _, questID in pairs(related) do
				add(questID)
			end
		end
		local ok2, start = pcall(QuestieDB.QueryItemSingle, itemID, "startQuest")
		if ok2 and type(start) == "number" and start > 0 then
			starts = start
			add(start)
		end
	end
	return list, starts
end

local function IsCompleted(questID)
	local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
	return f and f(questID) or false
end

-- Is this character's race or class shut out of the quest for good?
local function ClosedToCharacter(QuestieDB, questID)
	local races = QuestieQuery(QuestieDB, questID, "requiredRaces")
	local classes = QuestieQuery(QuestieDB, questID, "requiredClasses")

	local player = QuestieModule("QuestiePlayer")
	if player then
		if player.HasRequiredRace then
			local ok, can = pcall(player.HasRequiredRace, races)
			if ok and can == false then return true end
		end
		if player.HasRequiredClass then
			local ok, can = pcall(player.HasRequiredClass, classes)
			if ok and can == false then return true end
		end
		return false
	end

	-- without Questie: standard bit masks, only trusted for the classic races, anything else counts as allowed
	local function allows(mask, index)
		if type(mask) ~= "number" or mask == 0 or type(index) ~= "number" then return true end
		local flag = 2 ^ (index - 1)
		return mask % (flag * 2) >= flag
	end
	local _, _, raceID = UnitRace("player")
	local _, _, classID = UnitClass("player")
	if type(raceID) == "number" and raceID <= 8 and not allows(races, raceID) then
		return true
	end
	return not allows(classes, classID)
end

-- Can the quest be done over and over? Such a quest is never "finished", so its items are never junk.
local function IsRepeatable(QuestieDB, questID)
	local special = QuestieQuery(QuestieDB, questID, "specialFlags")
	if type(special) == "number" and special % 2 == 1 then
		return true
	end
	local flags = QuestieQuery(QuestieDB, questID, "questFlags")
	return type(flags) == "number" and flags % 8192 >= 4096 -- the daily flag
end

-- The holiday or event a quest belongs to, when Questie is there to say so
local function EventName(questID)
	local events = QuestieModule("QuestieEvent")
	if events and events.IsEventQuest and events.GetEventNameFor then
		local ok, isEvent = pcall(events.IsEventQuest, questID)
		if ok and isEvent then
			local okName, name = pcall(events.GetEventNameFor, questID)
			return okName and type(name) == "string" and name ~= "" and name or "seasonal event"
		end
	end
end

-- "active" in the log, "repeat" (can be done again and again), "event" (seasonal), "done" for good,
-- "never" for this character, "hidden" (Questie is unsure the quest is in the game), or "open"
local function QuestState(QuestieDB, questID)
	if slotOf[questID] or IsOnQuest(questID) then
		return "active"
	end

	if EventName(questID) then -- comes round again every year, finished or not
		return ClosedToCharacter(QuestieDB, questID) and "never" or "event"
	end

	local repeatable = IsRepeatable(QuestieDB, questID)
	if not repeatable and IsCompleted(questID) then
		return "done"
	end
	if ClosedToCharacter(QuestieDB, questID) then
		return "never"
	end
	if repeatable then -- before the hidden check: Questie hides many repeatable hand-ins from its map
		return "repeat"
	end

	local corrections = QuestieModule("QuestieCorrections")
	if corrections and type(corrections.hiddenQuests) == "table" and corrections.hiddenQuests[questID] then
		return "hidden"
	end

	local exclusive = QuestieQuery(QuestieDB, questID, "exclusiveTo")
	if type(exclusive) == "table" then -- you did the other branch, this one is closed
		for _, otherID in pairs(exclusive) do
			if type(otherID) == "number" and IsCompleted(otherID) then
				return "done"
			end
		end
	end
	return "open"
end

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
		tip = "|cffff9a3cNot sure|r - its quest may not be available in this game:",
		group = WARNING_ICON .. "  |cffff9a3cNot sure|r |cffaaaaaa- its quest may not be available in this game|r",
		guide = "Not sure: a quest is known for it, but may not be in this game. Check the tooltip.",
	},
	unknown = {
		mark = "|cff999999?|r",
		tip = "|cff999999No data|r - no quest is known for this item, keep it if unsure",
		group = "|cff999999?  No data|r |cffaaaaaa- no quest is known for it, keep if unsure|r",
		guide = "No data: no quest is known for it. Keep it if unsure.",
	},
}
local MARK_ORDER = { "safe", "future", "again", "event", "access", "unsure", "unknown" }


--[[ Known items: the hand-picked list in KnownItems.lua ]]--

local knownList = {}                 -- the usable lines of the list
local knownByID, knownByName = {}, {}
local knownCache = {}                -- itemID -> entry | false, once the item's name is known

for _, entry in ipairs(type(ns) == "table" and type(ns.KnownItems) == "table" and ns.KnownItems or {}) do
	-- a line needs a name and a mark this addon has; anything else is skipped rather than trusted
	if type(entry) == "table" and type(entry.name) == "string" and (entry.mark == "access" or entry.mark == "again") then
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
	if entry and entry.id ~= itemID and db and db.learnedIDs then
		db.learnedIDs[entry.name] = itemID -- the list has no ID, or a wrong one: /why review reports it
	end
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

-- the quests that hand this item out as a reward, or nil
local function RewardQuests(itemID)
	local QuestieDB = GetQuestieDB()
	if not (QuestieDB and QuestieDB.QueryItemSingle) then return end

	local ok, rewards = pcall(QuestieDB.QueryItemSingle, itemID, "questRewards")
	if not ok or type(rewards) ~= "table" then return end

	local list = {}
	for _, questID in pairs(rewards) do
		if type(questID) == "number" and questID > 0 then
			list[#list + 1] = questID
		end
	end
	return #list > 0 and list or nil
end

-- Sorts a markable item that matches nothing in the log into one of the MARKS kinds,
-- or "wait" while the quest database or its item index is not ready yet.
local function Classify(itemID, databaseOnly)
	local cached = not databaseOnly and classCache[itemID]
	if cached then
		return cached
	end

	local known = not databaseOnly and KnownEntry(itemID)
	if known then
		local result = { kind = known.mark, note = known.note, states = "on the hand-picked list" }
		classCache[itemID] = result
		return result
	end

	local QuestieDB = GetQuestieDB()
	local quests, starts = RelatedQuests(itemID)
	if not quests and QuestieDB and not indexFailed then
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
	local past = result.kind == "unknown" and db.history[itemID]
	if past then
		local label = tostring(past.title or ("Quest " .. tostring(past.id)))
		if past.zone then
			label = ("%s |cffffd100(%s)|r"):format(label, past.zone)
		end
		if past.done or IsCompleted(past.id) then
			result = { kind = "safe", label = label }
		else
			result = { kind = "future", label = label, dropped = true }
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
	if not databaseOnly then
		classCache[itemID] = result
	end
	return result
end


--[[ Reviewing the hand-picked list against the quest database ]]--

local function QuestieDBVersion()
	local get = C_AddOns and C_AddOns.GetAddOnMetadata
	if not get then return end
	local ok, version = pcall(get, "QuestieDB", "Version")
	return ok and type(version) == "string" and version ~= "" and version or nil
end

-- One line per entry of the list: is it still needed, or does the database cover it now?
-- Returns the lines and how many entries the database has caught up with; nil while it is loading.
local function ReviewKnownItems()
	if not (GetQuestieDB() and needIndex) then return end

	local lines, covered = {}, 0
	for _, entry in ipairs(knownList) do
		local itemID = db.learnedIDs[entry.name] or entry.id
		local verdict

		if not itemID then
			verdict = "ID unknown. Hold the item once and its ID is recorded here."
		elseif entry.mark == "access" then
			verdict = "kept by hand (the database cannot know an item opens something)"
		else
			local answer = Classify(itemID, true)
			if answer.kind == "wait" then
				verdict = "the database is still loading"
			elseif answer.kind == "unknown" then
				verdict = "still needed: the database has no quest for it"
			elseif answer.kind == entry.mark then
				covered = covered + 1
				verdict = ("THE DATABASE NOW KNOWS THIS (%s). The line can go."):format(answer.states or "")
			else
				covered = covered + 1
				verdict = ("THE DATABASE NOW SAYS '%s' (%s). Check which is right."):format(answer.kind, answer.states or "")
			end
		end

		if itemID and entry.id ~= itemID then
			verdict = verdict .. ("  [write id = %d on this line]"):format(itemID)
		end
		lines[#lines + 1] = ("%-6s  %s: %s"):format(entry.mark, entry.name, verdict)
	end
	return lines, covered
end

local function ReviewText()
	local out = {
		("Hand-picked list review | QuestieDB %s | last reviewed against %s"):format(
			tostring(QuestieDBVersion()), tostring(db.reviewed)),
	}
	local lines, covered = ReviewKnownItems()
	if not lines then
		out[#out + 1] = "The quest database is not loaded (yet). Try again in a few seconds."
	else
		out[#out + 1] = ("%d lines, %d of them the database has caught up with"):format(#lines, covered)
		for _, line in ipairs(lines) do
			out[#out + 1] = "   " .. line
		end
	end
	return table.concat(out, "\n")
end

-- Runs by itself once the database is ready, whenever QuestieDB's version has changed
local function ReviewIfDatabaseChanged()
	local version = QuestieDBVersion()
	if not version or version == db.reviewed then return end

	local lines, covered = ReviewKnownItems()
	if not lines then return end

	Log("QuestieDB went from", db.reviewed, "to", version, "- hand-picked list reviewed:", covered, "of", #lines,
		"lines may no longer be needed")
	db.reviewed = version
	-- only whoever runs the addon straight from the repository looks after the list
	if covered > 0 and VERSION == "dev" then
		print(PREFIX .. ("QuestieDB updated: %d hand-picked lines may no longer be needed. "):format(covered)
			.. "Type |cffffffff/why review|r.")
	end
end

-- "Quest name (Zone)" for a quest that is not in the log
local function QuestLabel(questID)
	local QuestieDB = GetQuestieDB()
	local name = QuestieDB and QuestieQuery(QuestieDB, questID, "name")
	local zone = QuestieDB and ZoneFromQuestie(QuestieDB, questID)
	name = type(name) == "string" and name or QuestTitle(questID) or ("Quest " .. questID)
	return zone and ("%s |cffffd100(%s)|r"):format(name, zone) or name
end

local bankSpots -- spot number -> true when one of its items is in the bank; nil = recompute

local function RebuildIndex()
	wipe(slotOf); wipe(byItem); wipe(byName); wipe(lookupCache); wipe(classCache)
	bankSpots = nil

	local order = {}
	for n in pairs(db.slots) do
		order[#order + 1] = n
	end
	sort(order)

	for _, n in ipairs(order) do
		local slot = db.slots[n]
		slotOf[slot.id] = n

		for itemID in pairs(slot.items or {}) do
			byItem[itemID] = byItem[itemID] or {}
			tinsert(byItem[itemID], n)
		end
		for name in pairs(slot.names or {}) do
			byName[name] = byName[name] or {}
			tinsert(byName[name], n)
		end
	end
end

-- returns a list of slot numbers the item belongs to, or nil
local function Lookup(itemID)
	if type(itemID) ~= "number" or Secret(itemID) then return end

	local cached = lookupCache[itemID]
	if cached ~= nil then
		return cached or nil
	end

	local found = byItem[itemID]
	local name = ItemName(itemID)
	local named = name and byName[name]

	if found and named then
		local merged, seen = {}, {}
		for _, list in ipairs({ found, named }) do
			for _, n in ipairs(list) do
				if not seen[n] then
					seen[n] = true
					merged[#merged + 1] = n
				end
			end
		end
		sort(merged)
		found = merged
	else
		found = found or named
	end

	if not found then -- Questie may tie the item to a quest in the log in a less direct way
		for _, questID in ipairs(RelatedQuests(itemID) or {}) do
			local n = slotOf[questID]
			if n then
				found = found or {}
				if not tContains(found, n) then
					found[#found + 1] = n
				end
			end
		end
		if found then
			sort(found)
		end
	end

	-- a quest item named in an objective of any kind: "Parcel of Mail delivered to ..."
	if not found and name and #name >= 4 and IsQuestClass(itemID) then
		local needle = name:lower()
		for questID, texts in pairs(textsOf) do
			local n = slotOf[questID]
			if n then
				for _, text in ipairs(texts) do
					if text:find(needle, 1, true) then
						found = found or {}
						if not tContains(found, n) then
							found[#found + 1] = n
						end
						break
					end
				end
			end
		end
		if found then
			sort(found)
		end
	end

	if name then -- only remember the answer once the item name is known
		lookupCache[itemID] = found or false
	end
	return found
end


--[[ Item button stamps ]]--

local function Decorate(button, itemID)
	if Secret(itemID) or type(itemID) ~= "number" then
		itemID = nil
	end

	local state = buttons[button]
	local slots = itemID and db and Lookup(itemID)
	local text

	if slots then
		local parts = {}
		for i = 1, math.min(#slots, 2) do
			parts[i] = ("|cff%s%d|r"):format(Colour(slots[i]), slots[i])
		end
		text = table.concat(parts, "|cffaaaaaa/|r") .. (#slots > 2 and "|cffaaaaaa+|r" or "")
	elseif itemID and db and db.opts.unknown and IsMarkable(itemID) then
		local mark = MARKS[Classify(itemID).kind]
		text = mark and mark.mark -- no mark while the database is still loading
	end

	-- Remember every button that holds an item, marked or not: its answer can change
	-- later (the database finishes loading, a quest is accepted) without the bag redrawing.
	if not state then
		if not itemID then return end
		state = {}
		buttons[button] = state
	end
	state.itemID = itemID

	if text and not state.holder then
		local holder = CreateFrame("Frame", nil, button)
		holder:SetAllPoints(button)
		holder:SetFrameLevel(button:GetFrameLevel() + 6)

		local label = holder:CreateFontString(nil, "OVERLAY")
		label:SetFont(STANDARD_TEXT_FONT, 14, "THICKOUTLINE")
		label:SetPoint("TOPLEFT", 2, -2)

		local shade = holder:CreateTexture(nil, "ARTWORK")
		shade:SetColorTexture(0, 0, 0, .65)
		shade:SetPoint("TOPLEFT", label, -2, 2)
		shade:SetPoint("BOTTOMRIGHT", label, 2, -1)

		state.holder, state.label = holder, label
	end

	if text then
		state.label:SetText(text)
		state.holder:Show()
	elseif state.holder then
		state.holder:Hide()
	end
end

local function RefreshButtons()
	for button, state in pairs(buttons) do
		Decorate(button, state.itemID)
	end
end

local RefreshList -- defined with the checklist window

function OnIndexBuilt()
	ReviewIfDatabaseChanged()
	bankSpots = nil
	wipe(lookupCache)
	wipe(classCache)
	RefreshButtons()
	RefreshList()
end

local function HookBagnon()
	local Item = _G.Bagnon and _G.Bagnon.Item
	if status.bagnon or not (Item and Item.Update) then return end
	status.bagnon = "hooked"
	Log("Bagnon item buttons hooked")

	hooksecurefunc(Item, "Update", Safe("Bagnon button", function(button)
		Decorate(button, button.info and button.info.itemID)
	end))
end

local function HookBlizzard()
	if status.blizzard then return end

	if type(ContainerFrame_Update) == "function" then -- classic style bags
		status.blizzard = "classic bags"
		hooksecurefunc("ContainerFrame_Update", Safe("bag update", function(frame)
			local bag, name = frame:GetID(), frame:GetName()
			for i = 1, frame.size or 0 do
				local button = _G[name .. "Item" .. i]
				if button then
					Decorate(button, Container.GetContainerItemID(bag, button:GetID()))
				end
			end
		end))
	else -- modern style bags
		local count = 0
		local function hook(frame)
			if frame and frame.UpdateItems and frame.EnumerateValidItems then
				count = count + 1
				hooksecurefunc(frame, "UpdateItems", Safe("bag update", function(self)
					for a, b in self:EnumerateValidItems() do
						local button = type(a) == "table" and a or b
						local bag = button and button.GetBagID and button:GetBagID()
						if bag then
							Decorate(button, Container.GetContainerItemID(bag, button:GetID()))
						end
					end
				end))
			end
		end

		hook(_G.ContainerFrameCombinedBags)
		for i = 1, 13 do
			hook(_G["ContainerFrame" .. i])
		end
		status.blizzard = ("modern bags (%d frames)"):format(count)
	end

	if type(BankFrameItemButton_Update) == "function" then
		status.blizzard = status.blizzard .. " + bank"
		hooksecurefunc("BankFrameItemButton_Update", Safe("bank button", function(button)
			if not button.isBag then
				local bag = button:GetParent() and button:GetParent():GetID()
				if bag then
					Decorate(button, Container.GetContainerItemID(bag, button:GetID()))
				end
			end
		end))
	end
	-- modern bank window: one panel whose buttons are reused for every tab
	local panel = _G.BankPanel
	if panel and (panel.EnumerateValidItems or panel.itemButtonPool) then
		status.blizzard = status.blizzard .. " + bank panel"

		local function stampPanel()
			local seen = 0
			local function visit(button)
				if type(button) ~= "table" then return end
				local bag = (button.GetBankTabID and button:GetBankTabID()) or (button.GetBagID and button:GetBagID())
				local slot = (button.GetContainerSlotID and button:GetContainerSlotID()) or (button.GetID and button:GetID())
				if type(bag) == "number" and type(slot) == "number" and slot > 0 then
					seen = seen + 1
					Decorate(button, Container.GetContainerItemID(bag, slot))
				end
			end

			if panel.EnumerateValidItems then
				for a, b in panel:EnumerateValidItems() do
					visit(type(a) == "table" and a or b)
				end
			elseif panel.itemButtonPool.EnumerateActive then
				for button in panel.itemButtonPool:EnumerateActive() do
					visit(button)
				end
			end
			if status.bankButtons ~= seen then
				status.bankButtons = seen
				Log("default bank buttons seen:", seen)
			end
		end

		-- the buttons change item whenever you switch tab or move something, so
		-- keep them right while the bank is open; this only ticks while it is shown
		local ticker = CreateFrame("Frame", nil, panel)
		local elapsed = 0
		local tick = Safe("bank panel", stampPanel)
		ticker:SetScript("OnUpdate", function(_, delta)
			elapsed = elapsed + delta
			if elapsed > .3 then
				elapsed = 0
				tick()
			end
		end)
	end
	Log("default bags:", status.blizzard)
end


--[[ Counting what is where ]]--

local function NumBags()
	return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function CountContainer(bag, counts)
	local ok, size = pcall(Container.GetContainerNumSlots, bag)
	if not ok or type(size) ~= "number" then
		return 0
	end

	local slots = 0
	for slot = 1, size do
		slots = slots + 1
		local info = Container.GetContainerItemInfo(bag, slot)
		local itemID = type(info) == "table" and info.itemID
		if type(itemID) == "number" and not Secret(itemID) then
			local count = info.stackCount
			if type(count) ~= "number" or Secret(count) then
				count = 1
			end
			counts[itemID] = (counts[itemID] or 0) + count
		end
	end
	return slots
end

local function CountBags()
	local counts = {}
	for bag = 0, NumBags() do
		CountContainer(bag, counts)
	end
	if KEYRING_CONTAINER then
		CountContainer(KEYRING_CONTAINER, counts)
	end
	return counts
end

-- Bag contents a moment ago, to spot what a quest giver hands over
local bagNow, bagNowTime, bagBefore = nil, 0, nil

local function RememberBags()
	bagBefore, bagNow, bagNowTime = bagNow, CountBags(), GetTime()
end

local function WatchForGivenItems(questID)
	-- the item can land just before or just after the accept event
	local before = (GetTime() - bagNowTime < 1 and bagBefore) or bagNow
	if not before then return end

	After(1.5, "given items", function()
		local n = slotOf[questID]
		local slot = n and db.slots[n]
		if not slot then return end

		local changed = false
		for itemID in pairs(CountBags()) do
			if not before[itemID] and IsQuestClass(itemID) and not Lookup(itemID) then
				slot.items = slot.items or {}
				slot.items[itemID] = true
				changed = true
				Log("item", itemID, ItemName(itemID), "arrived with quest", questID, "- linked to spot", n)
			end
		end
		if changed then
			RebuildIndex()
			RefreshButtons()
			RefreshList()
		end
	end)
end

local scannedThisSession = false

-- Bagnon (BagBrother) remembers the bank between sessions: use it when it is there
local function ReadBagnonBank()
	local bagnon = _G.Bagnon
	local cache = bagnon and bagnon.player and bagnon.player.cache
	local bags = bagnon and bagnon.BankBags
	if type(cache) ~= "table" or type(bags) ~= "table" then return end

	local counts, known = {}, false
	for _, bag in ipairs(bags) do
		local data = cache[bag]
		if type(data) == "table" and type(data.items) == "table" then
			known = true
			for _, item in pairs(data.items) do -- "itemID", "itemID:more:link:data" or either with ";count"
				if type(item) == "string" then
					local itemID = tonumber(item:match("^(%d+)"))
					if itemID then
						counts[itemID] = (counts[itemID] or 0) + (tonumber(item:match(";(%d+)$")) or 1)
					end
				end
			end
		end
	end
	return known and counts or nil
end

local function AdoptBagnonBank(reason)
	local counts = ReadBagnonBank()
	if counts then
		db.bank = counts
		bankSpots = nil
		Log("bank contents taken from Bagnon (" .. reason .. "):", CountKeys(counts), "different items")
		return true
	end
end

-- spot number -> true for every quest that has an item in the bank
local function BankSpots()
	if not bankSpots then
		bankSpots = {}
		for itemID in pairs(db.bank) do
			for _, n in ipairs(Lookup(itemID) or {}) do
				bankSpots[n] = true
			end
		end
	end
	return bankSpots
end

local function ScanBank()
	if not bankOpen then return end

	local counts = {}
	local slots = CountContainer(BANK_CONTAINER or -1, counts)
	for bag = NumBags() + 1, NumBags() + (NUM_BANKBAGSLOTS
		or (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumCharacterBankSlots) or 7) do
		slots = slots + CountContainer(bag, counts)
	end

	if slots == 0 then -- nothing readable: keep what we knew rather than forgetting the bank
		Log("bank scan saw no slots, keeping the previous bank contents")
		return
	end

	db.bank = counts
	bankSpots = nil
	scannedThisSession = true
	if status.bankSlots ~= slots then
		status.bankSlots = slots
		Log("bank scanned:", slots, "slots,", CountKeys(counts), "different items")
	end
end

local function WarnLeftInBank()
	if not db.opts.warn then return end

	local lines = {}
	for itemID, count in pairs(db.bank) do
		local slots = Lookup(itemID)
		if slots then
			lines[#lines + 1] = ("   %s x%d  -  %s"):format(ItemLink(itemID) or ItemName(itemID) or ("item " .. itemID),
				count, Describe(slots[1]))
		end
	end

	if #lines > 0 then
		sort(lines)
		print(PREFIX .. "|cffff5050still in your bank:|r")
		for _, line in ipairs(lines) do
			print(line)
		end
	end
end


--[[ Checklist window ]]--

local function BuildListText()
	local bags = CountBags()
	local out = {}
	local order = {}
	for n in pairs(db.slots) do
		order[#order + 1] = n
	end
	sort(order)

	local function where(itemID)
		local inBags, inBank = bags[itemID] or 0, db.bank[itemID] or 0
		local parts = {}
		if inBags > 0 then
			parts[#parts + 1] = ("|cff7dff5abags %d|r"):format(inBags)
		end
		if inBank > 0 then
			parts[#parts + 1] = ("|cffff5050BANK %d|r"):format(inBank)
		end
		return #parts > 0 and table.concat(parts, "  ") or "|cff777777none|r"
	end

	for _, n in ipairs(order) do
		local slot = db.slots[n]
		out[#out + 1] = Describe(n)

		local shownNames, any = {}, false
		local ids = {}
		for itemID in pairs(slot.items or {}) do
			ids[itemID] = true
		end
		for _, source in ipairs({ bags, db.bank }) do -- items matched by objective name only
			for itemID in pairs(source) do
				local name = ItemName(itemID)
				if name and slot.names and slot.names[name] then
					ids[itemID] = true
				end
			end
		end

		for itemID in pairs(ids) do
			local name = ItemName(itemID)
			if name then
				shownNames[name] = true
			elseif C_Item and C_Item.RequestLoadItemDataByID then
				C_Item.RequestLoadItemDataByID(itemID)
			end
			out[#out + 1] = ("        %s   %s"):format(ItemLink(itemID) or name or ("item " .. itemID), where(itemID))
			any = true
		end
		for name in pairs(slot.names or {}) do
			if not shownNames[name] then
				out[#out + 1] = ("        %s   |cff777777none|r"):format(name)
				any = true
			end
		end
		if not any then
			out[#out + 1] = "        |cff777777no quest items known|r"
		end
	end

	if #order == 0 then
		out[1] = "|cff777777Your quest log is empty.|r"
	end

	-- quest items that belong to nothing in the log
	local groups = { wait = {} }
	local listed = {}
	for _, source in ipairs({ bags, db.bank }) do
		for itemID in pairs(source) do
			if not listed[itemID] and IsMarkable(itemID) and not Lookup(itemID) then
				listed[itemID] = true
				local class = Classify(itemID)
				local line = ("        %s   %s"):format(ItemLink(itemID) or ItemName(itemID) or ("item " .. itemID), where(itemID))
				if class.note then
					line = line .. "\n              |cffaaaaaa" .. class.note .. "|r"
				elseif class.quests and class.quests[1] then
					line = line .. "\n              |cffaaaaaa" .. (class.starts and "starts " or "") ..
						(class.reward and "reward from " or "") ..
						QuestLabel(class.starts or class.quests[1]) .. "|r"
				elseif class.label then
					line = line .. "\n              |cffaaaaaa" .. class.label .. "|r"
				end
				groups[class.kind] = groups[class.kind] or {}
				tinsert(groups[class.kind], line)
			end
		end
	end
	for _, kind in ipairs(MARK_ORDER) do
		local lines = groups[kind]
		if lines then
			sort(lines)
			out[#out + 1] = ""
			out[#out + 1] = MARKS[kind].group
			for _, line in ipairs(lines) do
				out[#out + 1] = line
			end
		end
	end
	if #groups.wait > 0 then
		out[#out + 1] = ""
		out[#out + 1] = ("|cff999999Still checking %d more quest items...|r"):format(#groups.wait)
	end
	return table.concat(out, "\n")
end

function RefreshList()
	if listFrame and listFrame:IsShown() then
		listFrame.text:SetText(BuildListText())
		listFrame.child:SetHeight(listFrame.text:GetStringHeight() + 10)
	end
end

local function NewWindow(name, title, width, height)
	local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(width, height)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("HIGH")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()

	local label = f.TitleText
	if not label then
		label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		label:SetPoint("TOP", 0, -6)
	end
	label:SetText(title)

	local scroll = CreateFrame("ScrollFrame", name .. "Scroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -32)
	scroll:SetPoint("BOTTOMRIGHT", -32, 12)
	f.scroll = scroll

	tinsert(UISpecialFrames, name)
	return f
end

local function ToggleList()
	if not listFrame then
		local f = NewWindow("WhyDoIHaveThisFrame", "Why Do I Have This? - checklist", 460, 480)

		local child = CreateFrame("Frame", nil, f.scroll)
		child:SetSize(410, 10)
		f.scroll:SetScrollChild(child)

		local text = child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		text:SetPoint("TOPLEFT", 4, -4)
		text:SetWidth(402)
		text:SetJustifyH("LEFT")
		text:SetSpacing(3)

		f.child, f.text = child, text
		listFrame = f
	end

	listFrame:SetShown(not listFrame:IsShown())
	RefreshList()
end


--[[ Debug dump window (text can be selected and copied) ]]--

local function BuildDumpText()
	local out = {}
	local version, build, _, interface = GetBuildInfo()

	out[#out + 1] = ("WhyDoIHaveThis %s | client %s (%s) interface %s | project %s"):format(VERSION,
		tostring(version), tostring(build), tostring(interface), tostring(WOW_PROJECT_ID))
	out[#out + 1] = ("Questie: %s | Bagnon: %s | default bags: %s | quest log: %s"):format(tostring(status.questie),
		tostring(status.bagnon), tostring(status.blizzard), tostring(status.questLog))
	out[#out + 1] = ("quest log buttons numbered: %s | item buttons tracked: %d | settled: %s | secret values: %s"):format(
		tostring(status.stampCount), CountKeys(buttons), tostring(settled), tostring(issecretvalue ~= nil))
	out[#out + 1] = ReviewText()
	out[#out + 1] = ""
	local knownLine, knownProblems = KnownReport()
	out[#out + 1] = knownLine
	for _, problem in ipairs(knownProblems) do
		out[#out + 1] = "   " .. problem
	end
	out[#out + 1] = "item index: " .. (needIndex and (CountKeys(needIndex) .. " items")
		or indexBuilding and "building" or indexFailed and "failed" or "not built")
	for _, source in ipairs({ CountBags(), db.bank }) do
		for itemID in pairs(source) do
			if IsMarkable(itemID) and not Lookup(itemID) then
				local class = Classify(itemID)
				out[#out + 1] = ("unmatched quest item %d %s -> %s (quests: %s)"):format(itemID, tostring(ItemName(itemID)),
					class.kind, class.states or "")
			end
		end
	end
	out[#out + 1] = ""

	local order = {}
	for n in pairs(db.slots) do
		order[#order + 1] = n
	end
	sort(order)
	for _, n in ipairs(order) do
		local slot = db.slots[n]
		local ids = {}
		for itemID in pairs(slot.items or {}) do
			ids[#ids + 1] = itemID
		end
		sort(ids)
		local names = {}
		for name in pairs(slot.names or {}) do
			names[#names + 1] = name
		end
		sort(names)
		out[#out + 1] = ("#%d quest %d [%s] %s | ids: %s | names: %s"):format(n, slot.id, tostring(slot.zone),
			tostring(slot.title), table.concat(ids, ","), table.concat(names, "; "))
	end

	out[#out + 1] = ""
	out[#out + 1] = "--- log (oldest first) ---"
	for _, line in ipairs(db.log) do
		out[#out + 1] = line
	end
	return table.concat(out, "\n")
end

local function ShowDump(text)
	if not dumpFrame then
		local f = NewWindow("WhyDoIHaveThisDump", "Why Do I Have This? - debug (Ctrl+A, Ctrl+C to copy)", 620, 460)

		local edit = CreateFrame("EditBox", nil, f.scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetWidth(560)
		edit:SetScript("OnEscapePressed", function() f:Hide() end)
		f.scroll:SetScrollChild(edit)

		f.edit = edit
		dumpFrame = f
	end

	dumpFrame.edit:SetText(text or BuildDumpText())
	dumpFrame:Show()
	dumpFrame.edit:SetFocus()
	dumpFrame.edit:HighlightText()
end


--[[ Quest log numbers ]]--

local BANK_ICON = "|TInterface\\Minimap\\Tracking\\Banker:14:14|t"

-- "#3", plus a banker icon when one of the quest's items is sitting in the bank
local function LogPrefix(n)
	if not n then return end
	return BankSpots()[n] and (Tag(n) .. " " .. BANK_ICON) or Tag(n)
end

-- Prefixes the number onto a quest title. Remembers the untouched title, so the
-- number can be changed or taken away again without ever stacking prefixes.
local function StampText(button, fontString, n)
	if not (fontString and fontString.GetText and fontString.SetText) then return false end

	local current = fontString:GetText()
	if type(current) ~= "string" or Secret(current) then return false end

	local state = stamped[button]
	if state and current == state.new then
		if state.n == n then
			return n ~= nil
		end
		current = state.raw
	end

	if not n then
		if state then
			fontString:SetText(current)
			stamped[button] = nil
		end
		return false
	end

	local new = n .. " " .. current
	fontString:SetText(new)
	stamped[button] = { raw = current, new = new, n = n }
	return true
end

-- modern quest log: the list on the side of the world map
local function StampModernLog()
	local scrollFrame = _G.QuestScrollFrame
	if not scrollFrame then return 0 end

	-- Every row of a quest (title and objective lines) can carry its questID.
	-- Only the title gets the number: the topmost row of each quest.
	local rows = {}
	local function consider(row)
		local questID = row.questID
		if type(questID) == "number" and not Secret(questID) and row.Text and row:IsShown() then
			local list = rows[questID]
			if not list then
				list = {}
				rows[questID] = list
			end
			list[#list + 1] = row
		end
	end

	local parent = scrollFrame.Contents or (scrollFrame.GetScrollChild and scrollFrame:GetScrollChild())
	if parent and parent.GetChildren then
		for _, child in ipairs({ parent:GetChildren() }) do
			consider(child)
		end
	end
	if not next(rows) and scrollFrame.titleFramePool and scrollFrame.titleFramePool.EnumerateActive then
		for button in scrollFrame.titleFramePool:EnumerateActive() do
			consider(button)
		end
	end

	local enabled = db.opts.questlog
	local count = 0
	for questID, list in pairs(rows) do
		local title, top
		for _, row in ipairs(list) do
			local y = row:GetTop()
			if y and not Secret(y) and (not top or y > top) then
				title, top = row, y
			end
		end
		for _, row in ipairs(list) do
			local n = row == title and enabled and slotOf[questID] or nil
			if StampText(row, row.Text, LogPrefix(n)) then -- also takes the number off rows that should not have one
				count = count + 1
			end
		end
	end
	return count
end

-- classic quest log: its own window with QuestLogTitle1..N rows
local function StampClassicLog()
	local enabled = db.opts.questlog
	local count, i = 0, 1
	local button = _G["QuestLogTitle" .. i]

	while button do
		if button:IsShown() then
			local _, isHeader, questID = LogEntry(button:GetID())
			local n = enabled and questID and not isHeader and slotOf[questID] or nil
			local fontString = button.GetFontString and button:GetFontString()
			if StampText(button, fontString, LogPrefix(n)) then
				count = count + 1
			end
		end
		i = i + 1
		button = _G["QuestLogTitle" .. i]
	end
	return count
end

local function StampQuestLog()
	if not db then return end

	local count = StampModernLog() + StampClassicLog()
	if status.stampCount ~= count then
		status.stampCount = count
		Log("quest log rows numbered:", count)
	end
end

local function HookQuestLog()
	if status.questLog then return end
	local found = {}

	if type(QuestLog_Update) == "function" then
		hooksecurefunc("QuestLog_Update", Safe("quest log", StampQuestLog))
		found[#found + 1] = "classic window"
	end

	local host = _G.QuestMapFrame or _G.QuestScrollFrame
	if host then
		if type(QuestLogQuests_Update) == "function" then
			hooksecurefunc("QuestLogQuests_Update", Safe("quest log", StampQuestLog))
			found[#found + 1] = "map list (update hook)"
		else
			found[#found + 1] = "map list"
		end

		-- the list is rebuilt whenever you scroll or collapse a zone, so while it is
		-- open keep the numbers in place; this frame only ticks while the log is shown
		local ticker = CreateFrame("Frame", nil, host)
		local elapsed = 0
		local tick = Safe("quest log", StampQuestLog)
		ticker:SetScript("OnUpdate", function(_, delta)
			elapsed = elapsed + delta
			if elapsed > .25 then
				elapsed = 0
				tick()
			end
		end)
	end

	if #found > 0 then
		status.questLog = table.concat(found, " + ")
		Log("quest log hooked:", status.questLog)
	end
end


--[[ Keeping the numbered spots in sync with the quest log ]]--

local function Sync()
	local inLog, order, headerOf = {}, {}, {}
	local header

	for i = 1, NumLogEntries() do
		local title, isHeader, questID, hidden = LogEntry(i)
		if isHeader then
			header = type(title) == "string" and title ~= "" and title or nil
		elseif type(questID) == "number" and questID > 0 and not hidden then
			inLog[questID] = title or true
			headerOf[questID] = header
			order[#order + 1] = questID
		end
	end
	for questID in pairs(pending) do -- quests hidden under a collapsed header
		if inLog[questID] then
			pending[questID] = nil
		elseif IsOnQuest(questID) then
			inLog[questID] = QuestTitle(questID) or true
			order[#order + 1] = questID
		elseif settled then
			pending[questID] = nil
		end
	end

	-- free the spot of quests that are gone (never right after login, the log may be incomplete)
	if settled then
		local held
		for n, slot in pairs(db.slots) do
			if not inLog[slot.id] and not IsOnQuest(slot.id) then
				local done = turnedIn[slot.id] or IsCompleted(slot.id)
				Log("freed spot", n, "- quest", slot.id, slot.title, done and "(turned in)" or "(abandoned)")

				-- leftovers of this quest stay recognisable after it is gone
				held = held or { CountBags(), db.bank }
				for _, source in ipairs(held) do
					for itemID in pairs(source) do
						local slots = Lookup(itemID)
						if slots and tContains(slots, n) then
							db.history[itemID] = { id = slot.id, title = slot.title, zone = slot.zone, done = done and true or false }
							Log("leftover item", itemID, ItemName(itemID), "remembered for quest", slot.id)
						end
					end
				end
				db.slots[n] = nil
			end
		end
	end

	wipe(slotOf)
	for n, slot in pairs(db.slots) do
		slotOf[slot.id] = n
	end

	-- give new quests the lowest free spot
	for _, questID in ipairs(order) do
		if not slotOf[questID] then
			local n = 1
			while db.slots[n] do
				n = n + 1
			end
			db.slots[n] = { id = questID }
			slotOf[questID] = n
			Log("spot", n, "given to quest", questID, inLog[questID])
		end
	end

	local QuestieDB = GetQuestieDB()
	if QuestieDB then
		BuildNeedIndex()
	end
	for _, slot in pairs(db.slots) do
		local title = inLog[slot.id]
		if type(title) == "string" then
			slot.title = title
		end
		slot.title = slot.title or QuestTitle(slot.id)
		Learn(slot, QuestieDB, headerOf[slot.id])
	end

	if status.logCount ~= #order then
		status.logCount = #order
		Log("quest log has", #order, "quests,", CountKeys(db.slots), "spots in use")
	end

	RebuildIndex()
	RefreshButtons()
	RefreshList()
	HookQuestLog()
	StampQuestLog()
end

local refreshQueued
local function QueueRefresh()
	if refreshQueued or not db then return end
	refreshQueued = true
	After(.5, "refresh", function()
		refreshQueued = false
		RefreshButtons()
		RefreshList()
	end)
end

local syncQueued
local function QueueSync(delay)
	if syncQueued or not db then return end
	syncQueued = true
	After(delay or .4, "sync", function()
		syncQueued = false
		Sync()
	end)
end


--[[ Tooltip ]]--

local function AddTooltipLines(tooltip, itemID)
	if not db or type(itemID) ~= "number" or Secret(itemID) then return end

	local slots = Lookup(itemID)
	if slots then
		for _, n in ipairs(slots) do
			tooltip:AddLine(Describe(n))
		end
		tooltip:Show()
	elseif db.opts.unknown and IsMarkable(itemID) then
		local class = Classify(itemID)
		local mark = MARKS[class.kind]
		if not mark then
			tooltip:AddLine("|cff999999Quest item - still checking the quest database...|r")
		else
			tooltip:AddLine(class.starts and "|cffffd100Keep|r - it starts a quest:"
				or class.dropped and "|cffffd100Keep|r - from a quest you abandoned:"
				or mark.tip)
		end
		for i = 1, math.min(class.quests and #class.quests or 0, 3) do
			local line = (class.reward and "Reward from " or "") .. QuestLabel(class.quests[i])
			local event = class.kind == "event" and EventName(class.quests[i])
			if event then
				line = line .. " |cffd580ff[" .. event .. "]|r"
			end
			tooltip:AddLine("   |cffffffff" .. line .. "|r")
		end
		if class.label or class.note then
			tooltip:AddLine("   |cffffffff" .. (class.label or class.note) .. "|r")
		end
		tooltip:Show()
	end
end

local function HookTooltip()
	if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
		status.tooltip = "data processor"
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Safe("tooltip", function(tooltip, data)
			if tooltip == GameTooltip and data then
				AddTooltipLines(tooltip, data.id)
			end
		end))
	elseif GameTooltip:HasScript("OnTooltipSetItem") then
		status.tooltip = "OnTooltipSetItem"
		GameTooltip:HookScript("OnTooltipSetItem", Safe("tooltip", function(tooltip)
			local _, link = tooltip:GetItem()
			if type(link) == "string" and not Secret(link) then
				AddTooltipLines(tooltip, tonumber(link:match("item:(%d+)")))
			end
		end))
	end
	Log("tooltip hook:", status.tooltip)
end


--[[ Guide window and minimap button, for players who would rather click than type ]]--

local function UpdateMinimapButton()
	if not minimapButton then return end

	local angle = math.rad(tonumber(db.opts.minimapAngle) or 215)
	local radius = (Minimap:GetWidth() or 140) / 2 + 6
	minimapButton:ClearAllPoints()
	minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
	minimapButton:SetShown(db.opts.minimap)
end

local function SetOption(key, value)
	db.opts[key] = value and true or false
	RefreshButtons()
	StampQuestLog()
	UpdateMinimapButton()
	if guideFrame and guideFrame:IsShown() then
		guideFrame:Refresh()
	end
end

local function GuideText()
	local function row(mark, text)
		return ("   %s   |cffffffff%s|r"):format(mark, text)
	end

	local lines = {
		"|cffffd100On your items|r   |cffaaaaaaX = destroy    ! = keep (the colour says why)    ? = no data|r",
		row("|cff40c8ff3|r", "For quest number 3. Each quest has its own number and colour."),
		row("|cff40c8ff3|r|cffaaaaaa/|r|cffe68cff5|r", "Two quests use this item."),
	}
	for _, kind in ipairs(MARK_ORDER) do
		lines[#lines + 1] = row(MARKS[kind].mark, MARKS[kind].guide)
	end
	for _, line in ipairs({
		"   |cffaaaaaaHover an item for its quest and zone. Nothing is ever deleted for you.|r",
		"",
		"|cffffd100In your quest log|r",
		row("|cff40c8ff#3|r", "The quest's number, kept until you turn in or drop the quest."),
		row(BANK_ICON, "One of the quest's items is in your bank."),
		"",
		"|cffffd100Chat commands|r |cffaaaaaa(optional)|r",
		"   /why |cffffffffchecklist|r     /why guide |cffffffffthis window|r     /why help |cffffffffall commands|r",
	}) do
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end

local function ToggleGuide()
	if not guideFrame then
		local f = NewWindow("WhyDoIHaveThisGuide", "Why Do I Have This? - guide", 640, 400)
		f.scroll:Hide() -- everything fits: the window is sized to its text instead

		local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		text:SetPoint("TOPLEFT", 18, -38)
		text:SetWidth(604)
		text:SetJustifyH("LEFT")
		text:SetSpacing(5)
		text:SetText(GuideText())
		f:SetHeight(38 + (text:GetStringHeight() or 300) + 16 + 74)

		local boxes = {}
		local function checkbox(key, label, x, y)
			local box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
			box:SetSize(24, 24)
			box:SetPoint("BOTTOMLEFT", x, y)
			local caption = box.Text or box.text
			if not caption then
				caption = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
				caption:SetPoint("LEFT", box, "RIGHT", 2, 0)
			end
			caption:SetText(label)
			box:SetScript("OnClick", Safe("guide option", function(self)
				SetOption(key, self:GetChecked())
			end))
			boxes[key] = box
		end
		checkbox("questlog", "Numbers in the quest log", 16, 44)
		checkbox("warn", "Warn about quest items left in the bank", 300, 44)
		checkbox("unknown", "Marks on other items (X  !  ?)", 16, 16)
		checkbox("minimap", "Minimap button", 300, 16)

		local open = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		open:SetSize(150, 24)
		open:SetPoint("BOTTOMRIGHT", -16, 16)
		open:SetText("Open checklist")
		open:SetScript("OnClick", Safe("guide checklist", function()
			if not (listFrame and listFrame:IsShown()) then
				ToggleList()
			end
		end))

		function f.Refresh()
			for key, box in pairs(boxes) do
				box:SetChecked(db.opts[key] and true or false)
			end
		end
		guideFrame = f
	end

	guideFrame:SetShown(not guideFrame:IsShown())
	guideFrame:Refresh()
end

local function CreateMinimapButton()
	if minimapButton or not Minimap then return end

	local b = CreateFrame("Button", "WhyDoIHaveThisMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = b:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
	icon:SetSize(20, 20)
	icon:SetPoint("TOPLEFT", 7, -5)

	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	b:SetScript("OnClick", Safe("minimap button", function(_, mouseButton)
		if mouseButton == "RightButton" then
			ToggleList()
		else
			ToggleGuide()
		end
	end))
	b:SetScript("OnEnter", Safe("minimap button", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Why Do I Have This?")
		GameTooltip:AddLine("Left-click: what the marks mean, and options", 1, 1, 1)
		GameTooltip:AddLine("Right-click: checklist of quests and their items", 1, 1, 1)
		GameTooltip:AddLine("Drag: move this button", .6, .6, .6)
		GameTooltip:Show()
	end))
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	-- dragging slides the button around the edge of the minimap
	local follow = Safe("minimap drag", function()
		local mx, my = Minimap:GetCenter()
		local px, py = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()
		if mx and my and px and py and scale and scale > 0 then
			db.opts.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
			UpdateMinimapButton()
		end
	end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", follow)
	end)
	b:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)

	minimapButton = b
	UpdateMinimapButton()
end

-- the addon list button next to the minimap (named in the .toc)
function WhyDoIHaveThis_OnAddonCompartmentClick(_, mouseButton)
	if not db then return end
	Safe("addon list button", mouseButton == "RightButton" and ToggleList or ToggleGuide)()
end


--[[ Slash command ]]--

local function Toggle(key, label)
	SetOption(key, not db.opts[key])
	print(PREFIX .. label .. (db.opts[key] and " |cff7dff5aon|r" or " |cffff5050off|r"))
end

SLASH_WHYDOIHAVETHIS1 = "/why"
SLASH_WHYDOIHAVETHIS2 = "/whydoihavethis"
SlashCmdList.WHYDOIHAVETHIS = Safe("slash command", function(msg)
	msg = strtrim(msg or ""):lower()

	if not db then
		print(PREFIX .. "not loaded yet.")
	elseif msg == "" or msg == "list" then
		ToggleList()
	elseif msg == "unknown" then
		Toggle("unknown", "X ! ? marks on items that match no quest in your log:")
	elseif msg == "warn" then
		Toggle("warn", "Warning when quest items are left in the bank:")
	elseif msg == "questlog" or msg == "log" then
		Toggle("questlog", "Numbers in the quest log:")
	elseif msg == "guide" or msg == "key" then
		ToggleGuide()
	elseif msg == "minimap" then
		Toggle("minimap", "Minimap button:")
	elseif msg == "debug" then
		Toggle("debug", "Debug messages in chat:")
	elseif msg == "review" then
		ShowDump(ReviewText())
	elseif msg == "dump" then
		ShowDump()
	elseif msg == "reset" then
		wipe(db.slots)
		Log("reset: all spots cleared by the player")
		Sync()
		print(PREFIX .. "all quests renumbered.")
	else
		print(PREFIX .. VERSION .. " - /why opens the checklist window")
		print("   /why guide - what the marks mean, with clickable options")
		print("   /why minimap - toggle the minimap button")
		print("   /why questlog - toggle numbers in the quest log (" .. BANK_ICON .. " = one of its items is in your bank)")
		print("   /why unknown - toggle the X ! ? marks on items with no quest in your log")
		print("   /why warn - toggle the 'still in your bank' warning")
		print("   /why debug - toggle debug messages in chat")
		print("   /why dump - window with the debug log, to copy when reporting a problem")
		print("   /why review - check the hand-picked item list against the quest database")
		print("   /why reset - renumber every quest from 1")
	end
end)


--[[ Events ]]--

local frame = CreateFrame("Frame")
for _, event in ipairs({
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED",
	"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
	"BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
}) do
	-- an event this client lacks must not break the rest
	if not pcall(frame.RegisterEvent, frame, event) then
		Log("event not available on this client:", event)
	end
end

local handlers = {}

function handlers.ADDON_LOADED(name)
	if name == ADDON then
		WhyDoIHaveThisDB = type(WhyDoIHaveThisDB) == "table" and WhyDoIHaveThisDB or {}
		local saved = WhyDoIHaveThisDB
		for _, key in ipairs({ "slots", "bank", "opts", "log", "history", "learnedIDs" }) do
			if type(saved[key]) ~= "table" then
				saved[key] = {}
			end
		end
		for key, value in pairs({ unknown = true, warn = true, questlog = true, debug = false, minimap = true }) do
			if saved.opts[key] == nil then
				saved.opts[key] = value
			end
		end
		for n, slot in pairs(saved.slots) do -- drop anything damaged rather than erroring on it forever
			if type(n) ~= "number" or type(slot) ~= "table" or type(slot.id) ~= "number" then
				saved.slots[n] = nil
			end
		end

		db = saved
		Log("---- session start,", VERSION, "----")
		for _, line in ipairs(earlyLog) do
			db.log[#db.log + 1] = line
		end
		wipe(earlyLog)
		RebuildIndex()
	end
	HookBagnon()
end

function handlers.PLAYER_LOGIN()
	HookBagnon()
	HookBlizzard()
	HookTooltip()
	HookQuestLog()
	CreateMinimapButton()
	if not status.bagnon then
		Log("Bagnon not found, only the default bags get numbers")
	end
	print(("|cff66ccffWhyDoIHaveThis|r %s loaded. Type |cffffffff/why guide|r to get started."):format(VERSION))
end

function handlers.PLAYER_ENTERING_WORLD()
	RememberBags()
	QueueSync(1)
	if not settled then
		After(10, "settle", function()
			settled = true
			Log("quest log settled, spots of finished quests may now be freed")
			if not scannedThisSession then
				AdoptBagnonBank("login")
			end
			if next(db.bank) then -- only once the bank is known, or banked leftovers would be forgotten
				local held = CountBags()
				for itemID in pairs(db.history) do
					if not held[itemID] and not db.bank[itemID] then
						db.history[itemID] = nil
					end
				end
			end
			if not GetQuestieDB() then
				print(PREFIX .. "QuestieDB is not installed. Numbers still work for items listed in a quest's objectives, "
					.. "but the safe-to-destroy and keep marks need QuestieDB.")
			end
			QueueSync()
		end)
	end
end

function handlers.QUEST_ACCEPTED(a, b)
	local questID = type(b) == "number" and b or a -- (logIndex, questID) or (questID)
	if type(questID) == "number" then
		pending[questID] = true
		WatchForGivenItems(questID)
	end
	QueueSync()
end

function handlers.QUEST_TURNED_IN(questID)
	if type(questID) == "number" then
		turnedIn[questID] = true
	end
	QueueSync()
end

function handlers.QUEST_LOG_UPDATE()
	QueueSync()
end
handlers.QUEST_REMOVED = handlers.QUEST_LOG_UPDATE

function handlers.BANKFRAME_OPENED()
	bankOpen = true
	ScanBank()
	RefreshList()
end

function handlers.BANKFRAME_CLOSED()
	if bankOpen then
		bankOpen = false
		After(.5, "bank closed", function()
			if not scannedThisSession then -- our own scan saw nothing: Bagnon just saved the bank, use that
				AdoptBagnonBank("own scan found nothing")
			end
			WarnLeftInBank()
			RefreshList()
		end)
	end
end

function handlers.BAG_UPDATE_DELAYED()
	if db then
		RememberBags()
		ScanBank()
		RefreshList()
	end
end
handlers.PLAYERBANKSLOTS_CHANGED = handlers.BAG_UPDATE_DELAYED

function handlers.GET_ITEM_INFO_RECEIVED(itemID, success)
	-- fires for every item any addon asks about: only react to the ones we were waiting for
	if type(itemID) ~= "number" or Secret(itemID) or not wanted[itemID] then return end

	if success == false then
		wanted[itemID] = false -- no such item: do not wait for it again
		return
	end
	wanted[itemID] = nil
	lookupCache[itemID], classCache[itemID], bankSpots = nil, nil, nil
	QueueRefresh()
end

for event, handler in pairs(handlers) do
	handlers[event] = Safe(event, handler)
end

HookBagnon() -- as early as possible, before Bagnon builds its first button

frame:SetScript("OnEvent", function(_, event, ...)
	local handler = handlers[event]
	if handler and (db or event == "ADDON_LOADED") then
		handler(...)
	end
end)
