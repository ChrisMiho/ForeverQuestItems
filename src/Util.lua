--[[
	Shared ground for every other file: the state they share, logging and error
	handling, and thin wrappers over the game API (this client mixes classic and
	modern calls).
--]]

local ADDON, ns = ...

local PREFIX = "|cff40c8ffWhy?|r " -- blue: most addons tag their chat lines in gold

-- The packager stamps the git tag into the TOC; a plain copy of the repo still has the token.
local VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")

if type(VERSION) ~= "string" or VERSION == "" or VERSION:find("^@") then
	VERSION = "dev"
end

if not (C_Container and C_Timer and C_QuestLog and hooksecurefunc) then
	print(PREFIX .. "This game client isn't supported, so the addon stays off.")
	ns.disabled = true -- every other file checks this and stays out
	return
end

-- State that several files read and change. It lives on ns so every file sees the same value.
ns.db = nil                   -- per-character saved variables, set in Init.lua when the addon loads
ns.settled = false            -- the quest log is trustworthy (a while after login)
ns.bankOpen = false
ns.scannedThisSession = false -- the bank was read through the game this session
ns.bankSpots = nil            -- spot number -> true when one of its items is in the bank; nil = recompute
ns.needIndex = nil            -- itemID -> { questID, ... }: every quest that uses an item; nil until built
ns.followers = nil            -- questID -> { quests that list it as a prerequisite }; built with needIndex
ns.itemTwins = nil            -- item name -> true when several different items share that name; nil until built
ns.indexBuilding = false
ns.indexFailed = false

local LOG_LIMIT = 300

local PALETTE = {
	"ffd100", "40c8ff", "7dff5a", "ff7d3c", "e68cff",
	"ffffff", "ff5a8c", "3cf0c8", "c8b46e", "9aa5ff",
}

-- Tables every file shares. They are filled and wiped, never replaced, so a file may keep
-- its own local reference to one.
local slotOf = {}             -- questID -> spot number
local byItem, byName = {}, {} -- itemID / item name -> { spot, ... }
local lookupCache = {}        -- itemID -> { spot, ... } | false
local classCache = {}         -- itemID -> what Classify decided
local pending = {}            -- questIDs accepted but maybe not visible in the log yet
local turnedIn = {}           -- questID -> true, quests handed in this session
local wanted = {}             -- itemID -> true while the client is still loading its name, false once that failed
local buttons = setmetatable({}, { __mode = "k" }) -- item button -> state
local stamped = setmetatable({}, { __mode = "k" }) -- quest log title row -> state
local status = {}             -- what got hooked or detected, shown in /why dump

local Container = C_Container


--[[ Debug log and error handling ]]--

local earlyLog = {} -- lines logged before the saved variables are in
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
	local log = ns.db and ns.db.log or earlyLog
	log[#log + 1] = line
	while #log > LOG_LIMIT do
		table.remove(log, 1)
	end

	if ns.db and ns.db.opts and ns.db.opts.debug then
		print(PREFIX .. "|cff999999" .. line .. "|r")
	end
end

-- what the player is told instead of the raw handler name; anything unlisted is just "addon"
local AREA = {
	tooltip = "tooltip", ["Bagnon button"] = "bags", ["bag update"] = "bags", ["destroyed item"] = "bags",
	["bank button"] = "bank", ["bank panel"] = "bank", ["quest log"] = "quest log",
	["checklist header"] = "checklist", ["checklist item"] = "checklist", header = "checklist", scroll = "checklist",
	bar = "checklist",
	button = "checklist", window = "checklist", ["window drag"] = "checklist", ["window close"] = "checklist",
	["window resize"] = "checklist",
	drawer = "checklist", ["tick box"] = "settings", dropdown = "settings",
	["theme swatch"] = "settings", theme = "settings",
	["debug report"] = "debug report", ["minimap button"] = "minimap button", ["minimap drag"] = "minimap button",
	["addon list button"] = "minimap button", ["slash command"] = "chat command",
	["text button"] = "settings", ["options entry"] = "settings",
}

local function OnError(where, err)
	local message = Secret(err) and "<secret error>" or tostring(err)
	local stack = debugstack and debugstack(3, 5, 0) or ""
	Log("ERROR in", where, "-", message, "\n" .. stack)

	local key = where .. message
	if not seenErrors[key] then -- tell the player once per distinct error, never spam
		seenErrors[key] = true
		print(PREFIX .. "|cffff5050Something went wrong in the " .. (AREA[where] or "addon") .. ".|r "
			.. "Type |cffffffff/why dump|r to copy a report.")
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


--[[ Small wrappers over the game API ]]--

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
		return not Secret(classID) and classID == 12
	end
end

local BIND_QUEST = 4 -- the "Quest Item" line on a tooltip

-- A quest item as the player sees it: filed as one (class 12), or labelled "Quest Item" on its
-- tooltip although the game files it as gear (Torch of Retribution is armor).
local function IsQuestItem(itemID)
	if IsQuestClass(itemID) then
		return true
	end
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not f or not ItemName(itemID) then return false end -- not loaded yet: asked for, and looked at again
	local bindType = select(14, f(itemID))
	return not Secret(bindType) and bindType == BIND_QUEST
end

-- Whether the item's look is in the player's appearance collection: true when it is, false when
-- it is not or the game will not say, nil when the item cannot be worn for its look (or this
-- client has no collection).
local function LookCollected(itemID)
	local dressable = C_Item and C_Item.IsDressableItemByID
	local has = C_TransmogCollection and C_TransmogCollection.PlayerHasTransmog
	if not (dressable and has) then return nil end
	local ok, wearable = pcall(dressable, itemID)
	if not ok or Secret(wearable) or not wearable then return nil end
	local known, owned = pcall(has, itemID)
	return known and not Secret(owned) and owned == true
end

local function Color(slot)
	return PALETTE[(slot - 1) % #PALETTE + 1]
end

local function Tag(slot)
	return ("|cff%s#%d|r"):format(Color(slot), slot)
end

local function CountKeys(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

local function IsCompleted(questID)
	local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
	return f and f(questID) or false
end


-- Shared with the other files
-- state tables
ns.slotOf = slotOf
ns.byItem = byItem
ns.byName = byName
ns.lookupCache = lookupCache
ns.classCache = classCache
ns.pending = pending
ns.turnedIn = turnedIn
ns.wanted = wanted
ns.buttons = buttons
ns.stamped = stamped
ns.status = status
ns.earlyLog = earlyLog
ns.seenErrors = seenErrors
-- constants
ns.PREFIX = PREFIX
ns.VERSION = VERSION
ns.Container = Container
-- logging and error handling
ns.Secret = Secret
ns.Log = Log
ns.Safe = Safe
ns.After = After
-- game API
ns.NumLogEntries = NumLogEntries
ns.LogEntry = LogEntry
ns.IsOnQuest = IsOnQuest
ns.IsCompleted = IsCompleted
ns.QuestTitle = QuestTitle
ns.ItemName = ItemName
ns.ItemLink = ItemLink
ns.IsQuestClass = IsQuestClass
ns.IsQuestItem = IsQuestItem
ns.LookCollected = LookCollected
-- small helpers
ns.Color = Color
ns.Tag = Tag
ns.CountKeys = CountKeys
