--[[
	The checklist as plain data: which quests need which items, grouped by zone,
	and the quest items that belong to no quest, grouped by mark. No colors and
	no formatting here: the window decides how it looks.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local ItemName, Secret, ItemSource, CountBags = ns.ItemName, ns.Secret, ns.ItemSource, ns.CountBags
local IsMarkable, Lookup, Classify, QuestLabel = ns.IsMarkable, ns.Lookup, ns.Classify, ns.QuestLabel
local MARK_ORDER = ns.MARK_ORDER

local function QuestIsReady(questID)
	if C_QuestLog and C_QuestLog.IsComplete then
		local ok, complete = pcall(C_QuestLog.IsComplete, questID)
		return ok and complete == true
	end
	return false
end

-- The zone the player is standing in, to list it first
local function CurrentZone()
	local zone = GetRealZoneText and GetRealZoneText()
	return type(zone) == "string" and not Secret(zone) and zone or nil
end

-- Named items by name, then unnamed ones (item data still loading) by ID
local function ByName(a, b)
	if (a.name == nil) ~= (b.name == nil) then
		return a.name ~= nil
	end
	if a.name ~= b.name then
		return (a.name or "") < (b.name or "")
	end
	return (a.itemID or 0) < (b.itemID or 0)
end

local function ChecklistData()
	local bags = CountBags()
	local zones, order = {}, {}

	local spots = {}
	for n in pairs(ns.db.slots) do
		spots[#spots + 1] = n
	end
	table.sort(spots)

	for _, n in ipairs(spots) do
		local slot = ns.db.slots[n]
		local zoneName = slot.zone or "Other quests"
		local zone = zones[zoneName]
		if not zone then
			zone = { key = zoneName, name = zoneName, quests = 0, needing = 0, inBank = 0, rows = {} }
			zones[zoneName] = zone
			order[#order + 1] = zoneName
		end
		zone.quests = zone.quests + 1

		-- the quest's items: those the database names, plus held items matched by objective name
		local ids = {}
		for itemID in pairs(slot.items or {}) do
			ids[itemID] = true
		end
		for _, source in ipairs({ bags, ns.db.bank }) do
			for itemID in pairs(source) do
				local name = ItemName(itemID)
				if name and slot.names and slot.names[name] then
					ids[itemID] = true
				end
			end
		end

		local progress = ns.ObjectiveProgress(slot.id)
		local items, shownNames, questNeeds = {}, {}, false
		for itemID in pairs(ids) do
			local name = ItemName(itemID)
			if name then
				shownNames[name] = true
			elseif C_Item and C_Item.RequestLoadItemDataByID then
				C_Item.RequestLoadItemDataByID(itemID)
			end

			local counted = name and progress[name]
			local inBags, inBank = bags[itemID] or 0, ns.db.bank[itemID] or 0
			if inBank > 0 then
				zone.inBank = zone.inBank + 1
			end
			local missing = (counted and counted.have < counted.need) or (not counted and inBags == 0)
			-- An item the quest does not count, and none of it left: used up if it was held on this
			-- quest, unless the player destroyed it. Never held: still to get.
			local gone = not counted and inBags == 0 and inBank == 0
			local destroyed = gone and type(slot.destroyed) == "table" and slot.destroyed[itemID] == true
			local used = gone and not destroyed and type(slot.held) == "table" and slot.held[itemID] == true
			local item = {
				itemID = itemID, name = name,
				have = counted and counted.have or nil, need = counted and counted.need or nil,
				inBags = inBags, inBank = inBank,
				missing = missing and inBank == 0 and not used or false,
				used = used or nil, destroyed = destroyed or nil,
			}
			if item.missing then
				questNeeds = true
				item.source = ItemSource(itemID)
			end
			items[#items + 1] = item
		end
		-- objectives that name an item the player does not hold
		for name in pairs(slot.names or {}) do
			if not shownNames[name] then
				local counted = progress[name]
				items[#items + 1] = {
					name = name,
					have = counted and counted.have or nil, need = counted and counted.need or nil,
					inBags = 0, inBank = 0,
					missing = not counted or counted.have < counted.need,
				}
				questNeeds = questNeeds or not counted or counted.have < counted.need
			end
		end

		-- every quest gets a row, in number order: one with no items says so under its title
		table.sort(items, ByName)
		local ready = QuestIsReady(slot.id)
		zone.rows[#zone.rows + 1] = {
			n = n, questID = slot.id, title = slot.title or ("Quest " .. slot.id), ready = ready, items = items,
		}
		if questNeeds and not ready then
			zone.needing = zone.needing + 1
		end
	end

	-- the zone you are in first, then the rest by name
	local here = CurrentZone()
	table.sort(order, function(a, b)
		if (a == here) ~= (b == here) then
			return a == here
		end
		return a < b
	end)
	local data = { zones = {}, loose = {} }
	for _, zoneName in ipairs(order) do
		data.zones[#data.zones + 1] = zones[zoneName]
	end

	-- quest items that belong to nothing in the log, grouped by mark
	local groups, listed = { wait = {} }, {}
	for _, source in ipairs({ bags, ns.db.bank }) do
		for itemID in pairs(source) do
			if not listed[itemID] and IsMarkable(itemID) and not Lookup(itemID) then
				listed[itemID] = true
				local class = Classify(itemID)
				local item = {
					itemID = itemID, name = ItemName(itemID), inBags = bags[itemID] or 0, inBank = ns.db.bank[itemID] or 0,
				}
				if class.note then
					item.note = class.note
				elseif class.quests and class.quests[1] then
					item.note = (class.starts and "starts " or "") .. (class.reward and "reward from " or "")
						.. QuestLabel(class.starts or class.quests[1])
				elseif class.label then
					item.note = class.label
				end
				groups[class.kind] = groups[class.kind] or {}
				table.insert(groups[class.kind], item)
			end
		end
	end
	for _, kind in ipairs(MARK_ORDER) do
		if groups[kind] then
			table.sort(groups[kind], ByName)
			data.loose[#data.loose + 1] = { kind = kind, items = groups[kind] }
		end
	end
	if #groups.wait > 0 then
		table.sort(groups.wait, ByName)
		data.loose[#data.loose + 1] = { kind = "wait", items = groups.wait }
	end
	return data
end

ns.ChecklistData = ChecklistData
ns.QuestIsReady = QuestIsReady
