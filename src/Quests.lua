--[[
	The numbered spots. Keeps them in step with the quest log, learns which
	items belong to each quest, and answers Lookup(itemID) -> spot numbers.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local After, CountKeys, IsCompleted, IsOnQuest = ns.After, ns.CountKeys, ns.IsCompleted, ns.IsOnQuest
local IsQuestClass, ItemName, Log, LogEntry = ns.IsQuestClass, ns.ItemName, ns.Log, ns.LogEntry
local NumLogEntries, QuestTitle, Secret, Tag = ns.NumLogEntries, ns.QuestTitle, ns.Secret, ns.Tag
local byItem, byName, classCache, lookupCache = ns.byItem, ns.byName, ns.classCache, ns.lookupCache
local pending, slotOf, status, turnedIn = ns.pending, ns.slotOf, ns.status, ns.turnedIn
local BuildNeedIndex, GetQuestieDB, QuestieQuery = ns.BuildNeedIndex, ns.GetQuestieDB, ns.QuestieQuery
local RelatedQuests, ZoneFromQuestie = ns.RelatedQuests, ns.ZoneFromQuestie

-- Two tooltip lines for an item that belongs to the quest in spot n: "[3]  Quest name", then
-- the zone and how many of the item you have collected, when the quest counts it.
local function Describe(n, itemID)
	local slot = ns.db.slots[n]
	if not slot then
		return Tag(n)
	end
	local title = ("%s  |cffffffff%s|r"):format(Tag(n), slot.title or ("Quest " .. slot.id))

	local progress
	local name = itemID and ItemName(itemID)
	local counted = name and ns.ObjectiveProgress(slot.id)[name]
	if counted then
		progress = counted.have .. "/" .. counted.need .. " collected"
	end
	local facts = ns.JoinFacts({ slot.zone or "", progress or "" })
	return title, facts ~= "" and ("|cff999999" .. facts .. "|r") or nil
end


--[[ Learning which items belong to a quest ]]--

local function LearnFromQuestie(QuestieDB, questID, items, held)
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

	-- the item the quest hands over when it is accepted: the player has held it, seen or not
	local source = QuestieQuery(QuestieDB, questID, "sourceItemId")
	if type(source) == "number" and source > 0 then
		items[source] = true
		held[source] = true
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

local function Learn(slot, QuestieDB, header)
	slot.items = slot.items or {}
	slot.names = slot.names or {}
	local before = CountKeys(slot.items) + CountKeys(slot.names)

	if QuestieDB then
		if type(slot.held) ~= "table" then
			slot.held = {}
		end
		LearnFromQuestie(QuestieDB, slot.id, slot.items, slot.held)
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


--[[ From an item to its spots ]]--

local function RebuildIndex()
	wipe(slotOf); wipe(byItem); wipe(byName); wipe(lookupCache); wipe(classCache)
	ns.bankSpots = nil

	local order = {}
	for n in pairs(ns.db.slots) do
		order[#order + 1] = n
	end
	sort(order)

	for _, n in ipairs(order) do
		local slot = ns.db.slots[n]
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


--[[ Items a quest giver hands over ]]--

-- Bag contents a moment ago, to spot what a quest giver hands over
local bagNow, bagNowTime, bagBefore = nil, 0, nil

local function RememberBags()
	bagBefore, bagNow, bagNowTime = bagNow, ns.CountBags(), GetTime()
end

local function WatchForGivenItems(questID)
	-- the item can land just before or just after the accept event
	local before = (GetTime() - bagNowTime < 1 and bagBefore) or bagNow
	if not before then return end

	After(1.5, "given items", function()
		local n = slotOf[questID]
		local slot = n and ns.db.slots[n]
		if not slot then return end

		local changed = false
		for itemID in pairs(ns.CountBags()) do
			if not before[itemID] and IsQuestClass(itemID) and not Lookup(itemID) then
				slot.items = slot.items or {}
				slot.items[itemID] = true
				changed = true
				Log("item", itemID, ItemName(itemID), "arrived with quest", questID, "- linked to spot", n)
			end
		end
		if changed then
			RebuildIndex()
			ns.RefreshButtons()
			ns.RefreshList()
		end
	end)
end


--[[ What became of a quest's items ]]--

-- Remembers, per spot, which of its items the player has held. An item that was held and is
-- gone was used up; one never held is still to get. An item held again is no longer destroyed.
local function NoteHeld()
	for _, source in ipairs({ ns.CountBags(), ns.db.bank }) do
		for itemID in pairs(source) do
			for _, n in ipairs(Lookup(itemID) or {}) do
				local slot = ns.db.slots[n]
				if slot then
					if type(slot.held) ~= "table" then
						slot.held = {}
					end
					slot.held[itemID] = true
					if type(slot.destroyed) == "table" then
						slot.destroyed[itemID] = nil
					end
				end
			end
		end
	end
end

-- The player destroyed the last of an item: its quests say so until it is held again
local function NoteDestroyed(itemID, spots)
	for n, questID in pairs(spots) do
		local slot = ns.db.slots[n]
		if slot and slot.id == questID then
			if type(slot.destroyed) ~= "table" then
				slot.destroyed = {}
			end
			slot.destroyed[itemID] = true
		end
	end
end


--[[ Keeping the spots in step with the quest log ]]--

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
		elseif ns.settled then
			pending[questID] = nil
		end
	end

	-- free the spot of quests that are gone (never right after login, the log may be incomplete)
	if ns.settled then
		local held
		for n, slot in pairs(ns.db.slots) do
			if not inLog[slot.id] and not IsOnQuest(slot.id) then
				local done = turnedIn[slot.id] or IsCompleted(slot.id)
				Log("freed spot", n, "- quest", slot.id, slot.title, done and "(turned in)" or "(abandoned)")

				-- leftovers of this quest stay recognizable after it is gone
				held = held or { ns.CountBags(), ns.db.bank }
				for _, source in ipairs(held) do
					for itemID in pairs(source) do
						local slots = Lookup(itemID)
						if slots and tContains(slots, n) then
							ns.db.history[itemID] = { id = slot.id, title = slot.title, zone = slot.zone, done = done and true or false }
							Log("leftover item", itemID, ItemName(itemID), "remembered for quest", slot.id)
						end
					end
				end
				ns.db.slots[n] = nil
			end
		end
	end

	wipe(slotOf)
	for n, slot in pairs(ns.db.slots) do
		slotOf[slot.id] = n
	end

	-- give new quests the lowest free spot
	for _, questID in ipairs(order) do
		if not slotOf[questID] then
			local n = 1
			while ns.db.slots[n] do
				n = n + 1
			end
			ns.db.slots[n] = { id = questID }
			slotOf[questID] = n
			Log("spot", n, "given to quest", questID, inLog[questID])
		end
	end

	local QuestieDB = GetQuestieDB()
	if QuestieDB then
		BuildNeedIndex()
	end
	for _, slot in pairs(ns.db.slots) do
		local title = inLog[slot.id]
		if type(title) == "string" then
			slot.title = title
		end
		slot.title = slot.title or QuestTitle(slot.id)
		Learn(slot, QuestieDB, headerOf[slot.id])
	end

	if status.logCount ~= #order then
		status.logCount = #order
		Log("quest log has", #order, "quests,", CountKeys(ns.db.slots), "spots in use")
	end

	RebuildIndex()
	NoteHeld()
	ns.RefreshButtons()
	ns.RefreshList()
	ns.HookQuestLog()
	ns.StampQuestLog()
	ns.RefreshQuestieTracker()
end

local refreshQueued

local function QueueRefresh()
	if refreshQueued or not ns.db then return end
	refreshQueued = true
	After(.5, "refresh", function()
		refreshQueued = false
		ns.RefreshButtons()
		ns.RefreshList()
	end)
end

local syncQueued

local function QueueSync(delay)
	if syncQueued or not ns.db then return end
	syncQueued = true
	After(delay or .4, "sync", function()
		syncQueued = false
		Sync()
	end)
end

-- How far along each counted item of a quest is, by item name, read from the quest's own
-- objectives ("Item Name: 3/8" or "3/8 Item Name").
local function ObjectiveProgress(questID)
	local progress = {}
	if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return progress end

	local objectives = C_QuestLog.GetQuestObjectives(questID)
	for _, objective in pairs(type(objectives) == "table" and objectives or {}) do
		local text = objective.text
		if objective.type == "item" and type(text) == "string" and not Secret(text) then
			local name = text:match("^(.-):%s*%d+%s*/%s*%d+") or text:match("^%d+%s*/%s*%d+%s+(.+)$")
			local have, need = text:match("(%d+)%s*/%s*(%d+)")
			name = name and strtrim(name)
			if name and name ~= "" and have and need then
				progress[name] = { have = tonumber(have), need = tonumber(need) }
			end
		end
	end
	return progress
end

-- Shared with the other files
ns.Describe = Describe
ns.ObjectiveProgress = ObjectiveProgress
ns.Lookup = Lookup
ns.RebuildIndex = RebuildIndex
ns.NoteHeld = NoteHeld
ns.NoteDestroyed = NoteDestroyed
ns.RememberBags = RememberBags
ns.WatchForGivenItems = WatchForGivenItems
ns.Sync = Sync
ns.QueueRefresh = QueueRefresh
ns.QueueSync = QueueSync
