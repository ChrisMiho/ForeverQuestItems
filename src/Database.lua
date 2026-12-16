--[[
	The quest database (QuestieDB, with Questie for a few extras): which quests
	use an item, and what state each of those quests is in for this character.
--]]

local ADDON, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local CountKeys, IsCompleted, IsOnQuest, Log = ns.CountKeys, ns.IsCompleted, ns.IsOnQuest, ns.Log
local QuestTitle, Safe, seenErrors, slotOf, status = ns.QuestTitle, ns.Safe, ns.seenErrors, ns.slotOf, ns.status
local ItemName = ns.ItemName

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
				ItemPointers = type(lib.Item.GetAllIds) == "function" and select(2, pcall(lib.Item.GetAllIds, true)) or nil,
				QueryNPCSingle = type(lib.Npc) == "table" and lib.Npc.Get or nil,
				QueryObjectSingle = type(lib.Object) == "table" and lib.Object.Get or nil,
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

local function ZoneFromQuestie(QuestieDB, questID)
	local zone = QuestieQuery(QuestieDB, questID, "zoneOrSort")
	if type(zone) == "number" and zone > 0 and C_Map and C_Map.GetAreaInfo then
		local name = C_Map.GetAreaInfo(zone)
		if type(name) == "string" and name ~= "" then
			return name
		end
	end
end


--[[ Every quest that uses an item ]]--

-- Questie only knows the items of each quest, so walk every quest once, a few per frame
-- Which item names belong to more than one item. Two items with one name usually means the
-- item is handed out or used more than once, which is a reason not to call a leftover junk.
local function BuildItemTwins(QuestieDB)
	if ns.itemTwins or type(QuestieDB.ItemPointers) ~= "table" or not QuestieDB.QueryItemSingle then return end

	local ids = {}
	for itemID in pairs(QuestieDB.ItemPointers) do
		ids[#ids + 1] = itemID
	end

	local seen, twins, at = {}, {}, 0
	local step, run
	run = Safe("item names", function()
		local stop = math.min(at + 400, #ids)
		for i = at + 1, stop do
			local ok, name = pcall(QuestieDB.QueryItemSingle, ids[i], "name")
			if ok and type(name) == "string" and name ~= "" then
				if seen[name] then
					twins[name] = true
				else
					seen[name] = true
				end
			end
		end
		at = stop

		if at < #ids then
			C_Timer.After(0, step)
		else
			ns.itemTwins = twins
			Log("item names read:", #ids, "items,", CountKeys(twins), "names shared by several items")
			ns.OnIndexBuilt()
		end
	end)
	function step()
		if not run() then
			ns.itemTwins = {} -- logged by Safe; carry on without the extra caution
		end
	end
	step()
end

local function BuildNeedIndex()
	if ns.needIndex or ns.indexBuilding or ns.indexFailed then return end

	local QuestieDB = GetQuestieDB()
	if not (QuestieDB and type(QuestieDB.QuestPointers) == "table") then return end
	ns.indexBuilding = true

	local ids = {}
	for questID in pairs(QuestieDB.QuestPointers) do
		ids[#ids + 1] = questID
	end
	Log("building the item index over", #ids, "quests")

	local building, followers, at = {}, {}, 0
	-- remember which quests come after which: the database knows chains even where it knows no items
	local function follows(questID, earlier)
		if type(earlier) == "table" then
			for _, inner in pairs(earlier) do
				follows(questID, inner)
			end
		elseif type(earlier) == "number" and earlier > 0 then
			local list = followers[earlier]
			if not list then
				list = {}
				followers[earlier] = list
			end
			list[#list + 1] = questID
		end
	end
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
			follows(questID, QuestieQuery(QuestieDB, questID, "preQuestSingle"))
			follows(questID, QuestieQuery(QuestieDB, questID, "preQuestGroup"))
		end
		at = stop

		if at < #ids then
			C_Timer.After(0, step)
		else
			ns.needIndex, ns.followers, ns.indexBuilding = building, followers, false
			Log("item index built:", CountKeys(building), "items are used by quests")
			ns.OnIndexBuilt()
			BuildItemTwins(QuestieDB)
		end
	end)
	function step()
		if not run() then -- logged by Safe; give up rather than retry every frame
			ns.indexBuilding, ns.indexFailed = false, true
			ns.OnIndexBuilt()
		end
	end
	step()
end

-- returns every quest Questie ties to the item, and the quest the item starts; nil while not ready
local function RelatedQuests(itemID)
	local QuestieDB = GetQuestieDB()
	if not (QuestieDB and ns.needIndex) then return end

	local list, seen, starts = {}, {}, nil
	local function add(questID)
		if type(questID) == "number" and questID > 0 and not seen[questID] then
			seen[questID] = true
			list[#list + 1] = questID
		end
	end

	for _, questID in ipairs(ns.needIndex[itemID] or {}) do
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


--[[ The state of one quest, for this character ]]--

local FOREVER_QUESTS_FROM = 90000 -- quest IDs above this are Forever's own, and the database is thin for them

-- Is this character's race or class shut out of the quest for good?
-- The class limit of one of Forever's own quests is not believed: the database has some wrong. "The Eyes of
-- the Spire" (98969) is listed for warlocks alone and is also the warrior's and the shaman's, which gave
-- their Eye of Blackhand an X the moment it dropped.
local function ClosedToCharacter(QuestieDB, questID)
	local races = QuestieQuery(QuestieDB, questID, "requiredRaces")
	local classes = QuestieQuery(QuestieDB, questID, "requiredClasses")
	local trustClass = not (type(questID) == "number" and questID > FOREVER_QUESTS_FROM)

	local player = QuestieModule("QuestiePlayer")
	if player then
		if player.HasRequiredRace then
			local ok, can = pcall(player.HasRequiredRace, races)
			if ok and can == false then return true end
		end
		if trustClass and player.HasRequiredClass then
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
	return trustClass and not allows(classes, classID)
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
	if repeatable then -- before the do-not-show check: Questie keeps many repeatable hand-ins off its map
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

--[[ Where an item comes from ]]--

local sourceCache = {} -- itemID -> text | false

-- "Wormwing Harpy +6 more, Mount Hyjal": what drops, holds or sells an item, and the zone, or nil.
-- Zone-level guidance only. Putting it on the map is Questie's job.
local function ItemSource(itemID)
	local cached = sourceCache[itemID]
	if cached ~= nil then
		return cached or nil
	end

	local QuestieDB = GetQuestieDB()
	if not (QuestieDB and QuestieDB.QueryItemSingle) then return end

	local function field(key)
		local ok, value = pcall(QuestieDB.QueryItemSingle, itemID, key)
		return ok and type(value) == "table" and value or nil
	end

	local function describe(ids, query, prefix)
		if not (ids and query) then return end

		local names, seen, zone = {}, {}, nil
		for _, id in ipairs(ids) do
			local ok, name = pcall(query, id, "name")
			if ok and type(name) == "string" and name ~= "" and not seen[name] then
				seen[name] = true
				names[#names + 1] = name
				if not zone then
					local okZone, zoneID = pcall(query, id, "zoneID")
					if okZone and type(zoneID) == "number" and zoneID > 0 and C_Map and C_Map.GetAreaInfo then
						local zoneName = C_Map.GetAreaInfo(zoneID)
						zone = type(zoneName) == "string" and zoneName ~= "" and zoneName or nil
					end
				end
			end
		end
		if #names == 0 then return end

		local text = prefix .. names[1] .. (#names > 1 and (" +" .. (#names - 1) .. " more") or "")
		return zone and (text .. ", " .. zone) or text
	end

	local text = describe(field("npcDrops"), QuestieDB.QueryNPCSingle, "")
		or describe(field("objectDrops"), QuestieDB.QueryObjectSingle, "")
		or describe(field("vendors"), QuestieDB.QueryNPCSingle, "sold by ")
	if not text then
		for _, containerID in ipairs(field("itemDrops") or {}) do
			local name = ItemName(containerID)
			if name then
				text = "inside " .. name
				break
			end
		end
	end

	sourceCache[itemID] = text or false
	return text
end


-- The first quest later in the same chain that this character has not finished, or nil.
-- "Later" follows both the chain link on a quest and every quest that names it as a prerequisite.
local function UnfinishedLater(QuestieDB, questID)
	local seen, queue, head = { [questID] = true }, { questID }, 1
	while queue[head] and head <= 40 do
		local current = queue[head]
		head = head + 1

		local later = {}
		local nextID = QuestieQuery(QuestieDB, current, "nextQuestInChain")
		if type(nextID) == "number" and nextID > 0 then
			later[#later + 1] = nextID
		end
		for _, follower in ipairs(ns.followers and ns.followers[current] or {}) do
			later[#later + 1] = follower
		end

		for _, laterID in ipairs(later) do
			if not seen[laterID] then
				seen[laterID] = true
				local state = QuestState(QuestieDB, laterID)
				if state == "done" then
					queue[#queue + 1] = laterID -- finished: look past it
				elseif state ~= "never" then
					return laterID -- open, in the log, repeatable, seasonal or uncertain: not finished
				end
			end
		end
	end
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

-- "Quest name (Zone)" for a quest that is not in the log
local function QuestLabel(questID)
	local QuestieDB = GetQuestieDB()
	local name = QuestieDB and QuestieQuery(QuestieDB, questID, "name")
	local zone = QuestieDB and ZoneFromQuestie(QuestieDB, questID)
	name = type(name) == "string" and name or QuestTitle(questID) or ("Quest " .. questID)
	return zone and ("%s |cffffd100(%s)|r"):format(name, zone) or name
end


-- Shared with the other files
ns.GetQuestieDB = GetQuestieDB
ns.BuildNeedIndex = BuildNeedIndex
ns.RelatedQuests = RelatedQuests
ns.QuestState = QuestState
ns.RewardQuests = RewardQuests
ns.ItemSource = ItemSource
ns.UnfinishedLater = UnfinishedLater
ns.QuestieQuery = QuestieQuery
ns.ZoneFromQuestie = ZoneFromQuestie
ns.EventName = EventName
ns.QuestLabel = QuestLabel
