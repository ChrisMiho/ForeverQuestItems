--[[
	Slash commands and game events: where everything is started.
--]]

local ADDON, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local After, Log, PREFIX, Safe, Secret, VERSION = ns.After, ns.Log, ns.PREFIX, ns.Safe, ns.Secret, ns.VERSION
local classCache, earlyLog, lookupCache, pending = ns.classCache, ns.earlyLog, ns.lookupCache, ns.pending
local status, turnedIn, wanted, GetQuestieDB = ns.status, ns.turnedIn, ns.wanted, ns.GetQuestieDB
local QueueRefresh, QueueSync, RebuildIndex = ns.QueueRefresh, ns.QueueSync, ns.RebuildIndex
local RememberBags, WatchForGivenItems = ns.RememberBags, ns.WatchForGivenItems
local AdoptBagnonBank, CountBags, HookBagnon = ns.AdoptBagnonBank, ns.CountBags, ns.HookBagnon
local HookBlizzard, ScanBank, WarnLeftInBank = ns.HookBlizzard, ns.ScanBank, ns.WarnLeftInBank
local BANK_ICON, HookQuestLog, HookTooltip = ns.BANK_ICON, ns.HookQuestLog, ns.HookTooltip
local HookQuestieTracker = ns.HookQuestieTracker
local HookDestroy, NoteCursor, NoteHeld = ns.HookDestroy, ns.NoteCursor, ns.NoteHeld
local CreateMinimapButton, OpenWindow = ns.CreateMinimapButton, ns.OpenWindow
local SetOption, SetSize, ShowDump = ns.SetOption, ns.SetSize, ns.ShowDump
local RegisterOptionsPanel, ResetNumbers = ns.RegisterOptionsPanel, ns.ResetNumbers

-- What this release brings, for the "Updated to" line at login. Update it every release.
local WHATS_NEW = "gear labelled Quest Item gets a mark, and wearable items are kept until their look is collected"

local TITLE = "|cff40c8ffWhy Do I Have This Item?|r" -- the welcome line says the full name, in the tag's blue

local oldSave -- a save from before seenVersion existed (1.2.0 and earlier): the player is updating


--[[ Slash command ]]--

local function Toggle(key, label)
	SetOption(key, not ns.db.opts[key])
	print(PREFIX .. label .. ": " .. (ns.db.opts[key] and "|cff7dff5aon|r" or "|cffff5050off|r"))
end

SLASH_WHYDOIHAVETHISITEM1 = "/why"

SLASH_WHYDOIHAVETHISITEM2 = "/whydoihavethisitem"

SlashCmdList.WHYDOIHAVETHISITEM = Safe("slash command", function(msg)
	msg = strtrim(msg or ""):lower()

	if not ns.db then
		print(PREFIX .. "Not loaded yet. Try again in a moment.")
	elseif msg == "" or msg == "list" or msg == "checklist" then
		OpenWindow()
	elseif msg == "guide" or msg == "key" then
		OpenWindow("guide")
	elseif msg == "options" or msg == "config" or msg == "settings" then
		OpenWindow("settings")
	elseif msg == "bags" or msg == "items" then
		Toggle("bags", "Numbers on your items")
	elseif msg == "size" or msg:find("^size ") then
		local size = msg:match("^size%s+(%a+)$")
		if size == "medium" or size == "default" then size = "normal" end
		if size == "big" then size = "large" end
		if size and SetSize(size) then
			print(PREFIX .. "Numbers and marks on your items: " .. size .. ".")
		else
			print(PREFIX .. "Type /why size small, /why size normal or /why size large.")
		end
	elseif msg == "tracker" or msg == "questie" then
		Toggle("tracker", "Numbers on Questie's tracker")
	elseif msg == "swap" then -- an old command: /why used to open the guide or the checklist
		print(PREFIX .. "/why always opens the checklist now. The guide is behind the book button.")
	elseif msg == "unknown" then
		Toggle("unknown", "Marks on items with no quest in your log")
	elseif msg == "warn" then
		Toggle("warn", "Reminder when quest items stay in the bank")
	elseif msg == "welcome" then
		Toggle("welcome", "Welcome line at login")
	elseif msg == "questlog" or msg == "log" then
		Toggle("questlog", "Numbers in the quest log")
	elseif msg == "minimap" then
		Toggle("minimap", "Minimap button")
	elseif msg == "debug" then
		Toggle("debug", "Debug messages in chat")
	elseif msg == "dump" then
		ShowDump()
	elseif msg == "reset" then
		ResetNumbers()
	else
		print(PREFIX .. VERSION .. " \194\183 /why opens the checklist of your quests and their items")
		print("   /why guide: the checklist, with what the marks mean beside it")
		print("   /why options: the checklist, with every setting and the themes beside it")
		print("   /why minimap: show or hide the minimap button")
		print("   /why bags: show or hide the quest numbers on your items")
		print("   /why size small, normal or large: the size of the numbers and marks on your items")
		print("   /why questlog: show or hide numbers in the quest log (" .. BANK_ICON
			.. " means one of its items is in your bank)")
		print("   /why tracker: show or hide numbers on Questie's tracker")
		print("   /why unknown: show or hide marks on items with no quest in your log")
		print("   /why warn: turn the bank reminder on or off")
		print("   /why welcome: turn the welcome line at login on or off")
		print("   /why debug: show or hide debug messages in chat")
		print("   /why dump: open the debug log, to copy when reporting a problem")
		print("   /why reset: number every quest again from 1")
	end
end)


--[[ Events ]]--

local frame = CreateFrame("Frame")

for _, event in ipairs({
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED",
	"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
	"BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
	"CURSOR_CHANGED", "DELETE_ITEM_CONFIRM", "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COLLECTION_SOURCE_ADDED",
}) do
	-- an event this client lacks must not break the rest
	if not pcall(frame.RegisterEvent, frame, event) then
		Log("event not available on this client:", event)
	end
end

local handlers = {}

function handlers.ADDON_LOADED(name)
	if name == ADDON then
		WhyDoIHaveThisItemDB = type(WhyDoIHaveThisItemDB) == "table" and WhyDoIHaveThisItemDB or {}
		local saved = WhyDoIHaveThisItemDB
		-- read before the defaults fill in: only a save that was used has spots or options
		oldSave = saved.seenVersion == nil
			and ((type(saved.slots) == "table" and next(saved.slots) ~= nil)
				or (type(saved.opts) == "table" and next(saved.opts) ~= nil))
		for _, key in ipairs({ "slots", "bank", "opts", "log", "history", "collapsed", "window", "destroyed" }) do
			if type(saved[key]) ~= "table" then
				saved[key] = {}
			end
		end
		for key, value in pairs({
			unknown = true, warn = true, questlog = true, debug = false, minimap = true,
			tracker = true, theme = "parchment", bags = true, size = "normal", welcome = true,
		}) do
			if saved.opts[key] == nil then
				saved.opts[key] = value
			end
		end
		saved.opts.whyList = nil -- /why swap is gone: /why always opens the checklist
		for n, slot in pairs(saved.slots) do -- drop anything damaged rather than erroring on it forever
			if type(n) ~= "number" or type(slot) ~= "table" or type(slot.id) ~= "number" then
				saved.slots[n] = nil
			end
		end

		ns.db = saved
		Log("---- session start,", VERSION, "----")
		for _, line in ipairs(earlyLog) do
			ns.db.log[#ns.db.log + 1] = line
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
	HookQuestieTracker()
	HookDestroy()
	CreateMinimapButton()
	RegisterOptionsPanel()
	if not status.bagnon then
		Log("Bagnon not found, only the default bags get numbers")
	end
	-- one line at most: what is new after an update, the welcome otherwise (a first install included)
	local seen = ns.db.seenVersion
	if seen ~= VERSION and (type(seen) == "string" or oldSave) then
		print(TITLE .. " Updated to " .. VERSION .. ": " .. WHATS_NEW .. ". Type |cffffffff/why|r to open it.")
	elseif ns.db.opts.welcome then
		print(TITLE .. " " .. VERSION .. " \194\183 Type |cffffffff/why|r to get started.")
	end
	ns.db.seenVersion = VERSION
end

function handlers.PLAYER_ENTERING_WORLD()
	RememberBags()
	QueueSync(1)
	if not ns.settled then
		After(10, "settle", function()
			ns.settled = true
			Log("quest log settled, spots of finished quests may now be freed")
			if not ns.scannedThisSession then
				AdoptBagnonBank("login")
			end
			if next(ns.db.bank) then -- only once the bank is known, or banked leftovers would be forgotten
				local held = CountBags()
				for itemID in pairs(ns.db.history) do
					if not held[itemID] and not ns.db.bank[itemID] then
						ns.db.history[itemID] = nil
					end
				end
			end
			-- said once per version, not at every login; said again if QuestieDB is removed later
			if GetQuestieDB() then
				ns.db.warnedNoQuestieDB = nil
			elseif ns.db.warnedNoQuestieDB ~= VERSION then
				ns.db.warnedNoQuestieDB = VERSION
				print(PREFIX .. "QuestieDB isn't installed. Numbers still work for items in a quest's objectives, "
					.. "but the Safe to destroy and Keep marks need QuestieDB.")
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
	ns.bankOpen = true
	ScanBank()
	ns.RefreshList()
end

function handlers.BANKFRAME_CLOSED()
	if ns.bankOpen then
		ns.bankOpen = false
		After(.5, "bank closed", function()
			if not ns.scannedThisSession then -- our own scan saw nothing: Bagnon just saved the bank, use that
				AdoptBagnonBank("own scan found nothing")
			end
			WarnLeftInBank()
			ns.RefreshList()
		end)
	end
end

function handlers.BAG_UPDATE_DELAYED()
	if ns.db then
		RememberBags()
		ScanBank()
		NoteHeld()
		ns.RefreshList()
	end
end

handlers.PLAYERBANKSLOTS_CHANGED = handlers.BAG_UPDATE_DELAYED

-- the item on the cursor is remembered, so a destroy can be recorded: the game does not say which item went
handlers.CURSOR_CHANGED = NoteCursor

handlers.DELETE_ITEM_CONFIRM = NoteCursor -- the Destroy prompt opens with the item still on the cursor

function handlers.GET_ITEM_INFO_RECEIVED(itemID, success)
	-- fires for every item any addon asks about: only react to the ones we were waiting for
	if type(itemID) ~= "number" or Secret(itemID) or not wanted[itemID] then return end

	if success == false then
		wanted[itemID] = false -- no such item: do not wait for it again
		return
	end
	wanted[itemID] = nil
	lookupCache[itemID], classCache[itemID], ns.bankSpots = nil, nil, nil
	QueueRefresh()
end

-- a look was collected (or the collection finished loading): items kept for their look may change mark
function handlers.TRANSMOG_COLLECTION_UPDATED()
	wipe(classCache)
	QueueRefresh()
end

handlers.TRANSMOG_COLLECTION_SOURCE_ADDED = handlers.TRANSMOG_COLLECTION_UPDATED

for event, handler in pairs(handlers) do
	handlers[event] = Safe(event, handler)
end

HookBagnon() -- as early as possible, before Bagnon builds its first button

frame:SetScript("OnEvent", function(_, event, ...)
	local handler = handlers[event]
	if handler and (ns.db or event == "ADDON_LOADED") then
		handler(...)
	end
end)
