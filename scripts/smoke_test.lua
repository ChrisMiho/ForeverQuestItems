-- Smoke test: loads the addon against a mock of the game API and walks its main paths
-- (login, quest log, bags, bank, tooltips, every slash command). It cannot show that the
-- addon looks right in game, only that nothing errors and each kind of item gets the mark
-- it should. Run from the repo root:  luajit scripts/smoke_test.lua   (or lua5.1)

local repo = arg[1] or "."

-- The game (and LuaJIT) pass extra arguments through xpcall; plain Lua 5.1 does not.
do
	local _, echoed = xpcall(function(value) return value end, function() end, 1)
	if echoed ~= 1 then
		local plain = xpcall
		function xpcall(fn, handler, ...)
			local args, count = { ... }, select("#", ...)
			return plain(function() return fn(unpack(args, 1, count)) end, handler)
		end
	end
end
local printed, timers, frames = {}, {}, {}
local realprint = print
function print(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end printed[#printed + 1] = table.concat(t, " ") end

local FIELDS = { _lines = true, _link = true, _text = true, TitleText = true, Text = true, text = true, info = true, isBag = true, questID = true }
local function widget(kind)
	local o = { _kind = kind, _scripts = {}, _shown = true }
	return setmetatable(o, { __index = function(t, k)
		if FIELDS[k] then return nil end
		if k == "SetScript" or k == "HookScript" then return function(self, name, fn) self._scripts[name] = fn end end
		if k == "SetText" then return function(self, v) self._text = v end end
		if k == "GetText" then return function(self) return self._text end end
		if k == "AddLine" then return function(self, v) self._lines = self._lines or {}; self._lines[#self._lines + 1] = v end end
		if k == "Show" then return function(self) self._shown = true end end
		if k == "Hide" then return function(self) self._shown = false end end
		if k == "SetShown" then return function(self, v) self._shown = v and true or false end end
		if k == "IsShown" then return function(self) return self._shown end end
		if k == "GetFrameLevel" then return function() return 1 end end
		if k == "GetStringHeight" or k == "GetWidth" or k == "GetEffectiveScale" then return function() return 100 end end
		if k == "GetCenter" then return function() return 50, 50 end end
		if k == "HasScript" then return function() return true end end
		if k == "GetChecked" then return function() return true end end
		if k == "CreateFontString" or k == "CreateTexture" or k == "CreateAnimationGroup" then return function() return widget(k) end end
		if k == "GetItem" then return function(self) return "x", self._link end end
		return function() end
	end })
end
function CreateFrame(kind, name) local f = widget(kind); frames[#frames + 1] = f; if name then _G[name] = f end; return f end
UIParent, Minimap, GameTooltip, ChatFontNormal = widget("ui"), widget("minimap"), widget("tip"), widget("font")
UISpecialFrames, SlashCmdList, STANDARD_TEXT_FONT, WOW_PROJECT_ID = {}, {}, "font", 18
function hooksecurefunc(a, b, c)
	if type(a) == "table" then
		local old = a[b]; a[b] = function(...) old(...); c(...) end
	else
		local old = _G[a]; _G[a] = function(...) old(...); b(...) end
	end
end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert, sort, date = table.insert, table.sort, os.date
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function GetTime() return os.clock() end
function GetLocale() return "enUS" end
function GetRealZoneText() return "Mount Hyjal" end
function GetBuildInfo() return "1.60.1", "71346", "", 16001 end
function GetCursorPosition() return 10, 10 end
function UnitRace() return "Orc", "Orc", 2 end
function UnitClass() return "Warlock", "WARLOCK", 9 end
function debugstack() return debug.traceback("", 2) end
C_AddOns = { GetAddOnMetadata = function(_, key) return key == "Version" and "@project-version@" or nil end }
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }

local ITEMS = { [501] = { "Bear Paw", 12 }, [502] = { "Rep Token", 12 }, [503] = { "Old Thing", 12 }, [504] = { "Mystery", 12 },
	[505] = { "Hidden Quest Thing", 12 }, [506] = { "Kept Reward", 12 }, [507] = { "Linen Cloth", 7 },
	[263439] = { "Deadwood Tribal Beads", 12 }, [12344] = { "Seal of Ascension", 4 }, [508] = { "Future Thing", 12 },
	-- leftovers the database knows nothing about: only the addon's own memory ties them to a quest
	[509] = { "Plain Leftover", 12 }, [510] = { "Chain Leftover", 12 }, [511] = { "Twin Leftover", 12 },
	[512] = { "Confirmed Junk", 12 },
	[513] = { "Wolf Fang", 12 } } -- needed by quest 101, not in the bags: the checklist says where to get it
local NOT_HELD = { [513] = true }
C_Item = {
	GetItemInfo = function(id) local i = ITEMS[id]; if i then return i[1], "[" .. i[1] .. "]" end end,
	GetItemInfoInstant = function(id) local i = ITEMS[id]; return id, nil, nil, nil, nil, i and i[2] end,
}
local bag = {}
for id in pairs(ITEMS) do if not NOT_HELD[id] then bag[#bag + 1] = id end end
table.sort(bag)
-- bag 0 is the backpack; bag 5 is the first bank bag (4 equipped bags in this mock) and holds a Bear Paw
local containers = { [0] = bag, [5] = { 501 } }
C_Container = {
	GetContainerNumSlots = function(b) return containers[b] and #containers[b] or 0 end,
	GetContainerItemInfo = function(b, s)
		local id = containers[b] and containers[b][s]
		return id and { itemID = id, stackCount = 2 } or nil
	end,
	GetContainerItemID = function(b, s) return containers[b] and containers[b][s] or nil end,
}
local LOG = { { title = "Mount Hyjal", isHeader = true }, { title = "Bear Necessities", questID = 100 }, { title = "Other", questID = 101 } }
local completed = { [300] = true, [600] = true }
C_QuestLog = {
	GetNumQuestLogEntries = function() return #LOG end,
	GetInfo = function(i) return LOG[i] end,
	IsOnQuest = function(q) return q == 100 or q == 101 end,
	GetTitleForQuestID = function(q) return "Quest " .. q end,
	GetQuestObjectives = function(q)
		if q == 100 then return { { type = "item", text = "Bear Paw: 0/5" } } end
		if q == 101 then return { { type = "item", text = "Wolf Fang: 1/3" } } end
		return {}
	end,
	IsQuestFlaggedCompleted = function(q) return completed[q] or false end,
}
local QUESTS = {
	[100] = { name = "Bear Necessities", objectives = { nil, nil, { { 501 } } }, zoneOrSort = 616 },
	[101] = { name = "Other", objectives = { nil, nil, { { 513 } } }, zoneOrSort = 616 },
	[200] = { name = "Rep Turn-in", objectives = { nil, nil, { { 502 } } }, specialFlags = 1 },
	[300] = { name = "Done Quest", objectives = { nil, nil, { { 503 }, { 506 } } } },
	[400] = { name = "Hidden", objectives = { nil, nil, { { 505 } } } },
	[500] = { name = "Later Quest", objectives = { nil, nil, { { 508 } } } },
	-- a chain: 600 is finished, 601 follows it and is not
	[600] = { name = "Chain Start" },
	[601] = { name = "Chain Second", preQuestSingle = { 600 } },
}
-- two different items are both called "Twin Leftover"
local DBITEMS = { [506] = { questRewards = { 300 } }, [511] = { name = "Twin Leftover" }, [9511] = { name = "Twin Leftover" },
	[501] = { npcDrops = { 7001, 7002, 7003 } }, [513] = { npcDrops = { 7001, 7002, 7003 } } } -- two kinds of bear
local DBNPCS = { [7001] = { name = "Angry Bear", zoneID = 616 }, [7002] = { name = "Angry Bear", zoneID = 616 },
	[7003] = { name = "Sleepy Bear", zoneID = 616 } }
function GetLibQuestieDB() return {
	Quest = { Get = function(id, key) return QUESTS[id] and QUESTS[id][key] end,
		GetAllIds = function() local t = {} for id in pairs(QUESTS) do t[id] = true end return t end },
	Item = { Get = function(id, key) return DBITEMS[id] and DBITEMS[id][key] end,
		GetAllIds = function() local t = {} for id in pairs(DBITEMS) do t[id] = true end return t end },
	Npc = { Get = function(id, key) return DBNPCS[id] and DBNPCS[id][key] end },
	Object = { Get = function() end },
} end
-- Questie's tracker: the function that names a quest on it, and the redraw
questieTrackerUpdates = 0
questieTrackerData = { GetColoredQuestName = function(quest) return "[58] " .. quest.name end }
questieTrackerModule = { Update = function() questieTrackerUpdates = questieTrackerUpdates + 1 end }
QuestieLoader = { ImportModule = function(_, name)
	if name == "QuestieCorrections" then return { hiddenQuests = { [400] = true } } end
	if name == "QuestiePlayer" then return { HasRequiredRace = function() return true end, HasRequiredClass = function() return true end } end
	if name == "QuestieEvent" then return { IsEventQuest = function() return false end, GetEventNameFor = function() return "" end } end
	if name == "TrackerData" then return questieTrackerData end
	if name == "QuestieTracker" then return questieTrackerModule end
	return {}
end }
C_Map = { GetAreaInfo = function() return "Mount Hyjal" end }
Bagnon = { Item = { Update = function() end } }

-- the quest list beside the world map: one title row and one objective row for quest 100
local titleRow, objectiveRow = widget("title"), widget("objective")
rawset(titleRow, "questID", 100); rawset(titleRow, "Text", widget("fs")); titleRow.Text:SetText("[58] Bear Necessities")
rawset(objectiveRow, "questID", 100); rawset(objectiveRow, "Text", widget("fs")); objectiveRow.Text:SetText("0/5 Bear Paw")
QuestScrollFrame = widget("questlist")
-- a second title row, for quest 101, with a map pin in its left margin
local pinnedRow, pin = widget("title"), widget("pin")
rawset(pinnedRow, "questID", 101); rawset(pinnedRow, "Text", widget("fs")); pinnedRow.Text:SetText("[57] Other")
rawset(pin, "parent", pinnedRow)
rawset(QuestScrollFrame, "titleFramePool", { EnumerateActive = function() return pairs({ [titleRow] = true, [pinnedRow] = true }) end })
-- the font strings the addon adds to a row's margin, in the order it makes them: number, bank icon
local margin = {}
rawset(titleRow, "CreateFontString", function() local fs = widget("fs"); margin[#margin + 1] = fs; return fs end)
function QuestLogQuests_Update() end
-- a numbered title needs a second line: the row has to grow with it, and the list be laid out again
local listLayouts = 0
for _, row in ipairs({ titleRow, pinnedRow }) do
	rawset(row.Text, "GetHeight", function(self) return (self._text or ""):find("#", 1, true) and 28 or 14 end)
	rawset(row, "_height", 40)
	rawset(row, "GetHeight", function(self) return rawget(self, "_height") end)
	rawset(row, "SetHeight", function(self, h) rawset(self, "_height", h) end)
end
rawset(QuestScrollFrame, "Contents", { Layout = function() listLayouts = listLayouts + 1 end,
	GetChildren = function() return titleRow, pinnedRow, pin end })

-- load the files the .toc lists, in its order, the way the game does
local ns, loaded = {}, 0
for line in io.lines(repo .. "/WhyDoIHaveThisItem.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		assert(loadfile(repo .. "/" .. line:gsub("\\", "/")))("WhyDoIHaveThisItem", ns)
		loaded = loaded + 1
		if line:find("KnownItems") then -- a hand-confirmed safe line, as a player report would add one
			table.insert(ns.KnownItems, { name = "Confirmed Junk", mark = "safe", note = "Confirmed left over." })
		end
	end
end
assert(loaded > 1, "the .toc lists no files")

-- what the addon remembers from earlier sessions: leftovers of quests that were turned in
WhyDoIHaveThisItemDB = { history = {
	[509] = { id = 300, title = "Done Quest", done = true },   -- no later quest: probably safe, not an X
	[510] = { id = 600, title = "Chain Start", done = true },  -- quest 601 follows and is not finished: keep
	[511] = { id = 300, title = "Done Quest", done = true },   -- shares its name with another item
} }

local eventFrame
for _, f in ipairs(frames) do if f._scripts.OnEvent then eventFrame = f end end
assert(eventFrame, "no event frame")
local function fire(...) eventFrame._scripts.OnEvent(eventFrame, ...) end
local function runTimers() for _ = 1, 400 do local batch = timers; timers = {}; if #batch == 0 then break end for _, fn in ipairs(batch) do fn() end end end

fire("ADDON_LOADED", "WhyDoIHaveThisItem"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); fire("QUEST_LOG_UPDATE")
runTimers()
fire("BAG_UPDATE_DELAYED"); fire("QUEST_ACCEPTED", 2, 100); fire("QUEST_TURNED_IN", 300); fire("BANKFRAME_OPENED"); fire("BANKFRAME_CLOSED")
fire("GET_ITEM_INFO_RECEIVED", 501, true)
runTimers()

-- stamp a fake Bagnon button per item and read what was written on it
local function strip(s) return s and (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "<icon>")) end
local results = {}
for _, id in ipairs(bag) do
	local button = widget("button"); rawset(button, "info", { itemID = id })
	local before = #frames
	Bagnon.Item.Update(button)
	local holder = frames[before + 1]
	local label
	if holder then for k, v in pairs(holder) do end end
	results[id] = button
end
-- labels are font strings created from the holder: find them through SetText records
local function markOf(id)
	local button = widget("b"); rawset(button, "info", { itemID = id })
	local made = {}
	local realCreate = CreateFrame
	CreateFrame = function(kind, name)
		local f = realCreate(kind, name)
		local mt = getmetatable(f)
		local idx = mt.__index
		mt.__index = function(t, k)
			if k == "CreateFontString" then return function() local w = widget("fs"); made[#made + 1] = w; return w end end
			return idx(t, k)
		end
		return f
	end
	Bagnon.Item.Update(button)
	CreateFrame = realCreate
	return made[1] and strip(made[1]._text) or "(none)"
end
local expect = { [501] = "1", [502] = "!", [503] = "X", [504] = "?", [505] = "<icon>", [506] = "!", [507] = "(none)",
	[508] = "!", [263439] = "!", [12344] = "!", [509] = "<icon>", [510] = "!", [511] = "<icon>", [512] = "X" }
local failed = 0
for _, id in ipairs(bag) do
	local got = markOf(id)
	local ok = got == expect[id]
	if not ok then failed = failed + 1 end
	realprint(("%-4s %-7d %-24s mark %-8s expected %s"):format(ok and "ok" or "FAIL", id, ITEMS[id][1], got, expect[id]))
end

QuestLogQuests_Update()
QuestLogQuests_Update() -- twice: the number must not stack
local titleText, objectiveText = strip(titleRow.Text:GetText()), strip(objectiveRow.Text:GetText())
-- the number sits in the row's margin, so the title is untouched; the banker icon is under it
-- because a Bear Paw sits in the mock bank
local marginNumber, marginBank = strip(margin[1] and margin[1]._text or ""), strip(margin[2] and margin[2]._text or "")
local logOk = titleText == "[58] Bear Necessities" and objectiveText == "0/5 Bear Paw"
	and marginNumber == "#1" and marginBank == "<icon>" and #margin == 2 and titleRow:GetHeight() == 40
if not logOk then failed = failed + 1 end
realprint((logOk and "ok  " or "FAIL") .. " quest log title: '" .. tostring(titleText) .. "' margin: '" .. marginNumber .. " " .. marginBank
	.. "' objective: '" .. tostring(objectiveText) .. "'")

-- a row with a map pin in its margin gets the number in its title, and grows with the wrapped title
local pinnedText = strip(pinnedRow.Text:GetText())
local rowOk = pinnedText == "#2 [57] Other" and pinnedRow:GetHeight() == 54 and listLayouts == 1
if not rowOk then failed = failed + 1 end
realprint((rowOk and "ok  " or "FAIL") .. " quest log row with a map pin: '" .. pinnedText .. "', height " .. tostring(pinnedRow:GetHeight())
	.. ", laid out " .. listLayouts .. "x")

-- Questie's tracker: the quest's number leads its title, other quests are left alone
local tracked = strip(questieTrackerData.GetColoredQuestName({ Id = 100, name = "Bear Necessities" }))
local untracked = strip(questieTrackerData.GetColoredQuestName({ Id = 99999, name = "Somebody Else" }))
SlashCmdList.WHYDOIHAVETHISITEM("tracker")
local trackerOff = strip(questieTrackerData.GetColoredQuestName({ Id = 100, name = "Bear Necessities" }))
local redrawsOff = questieTrackerUpdates
SlashCmdList.WHYDOIHAVETHISITEM("tracker")
local trackerOk = tracked == "#1 [58] Bear Necessities" and untracked == "[58] Somebody Else"
	and trackerOff == "[58] Bear Necessities" and redrawsOff >= 2 and questieTrackerUpdates == redrawsOff + 1
if not trackerOk then failed = failed + 1 end
realprint((trackerOk and "ok  " or "FAIL") .. " Questie tracker title: '" .. tracked .. "', off: '" .. trackerOff
	.. "', redraws " .. questieTrackerUpdates)

-- /why alone opens the guide, or the checklist once the player has swapped them
local function shown(name) return _G[name] ~= nil and _G[name]:IsShown() end
SlashCmdList.WHYDOIHAVETHISITEM("")
local guideFirst = shown("WhyDoIHaveThisItemGuide") and not shown("WhyDoIHaveThisItemFrame")
SlashCmdList.WHYDOIHAVETHISITEM("")
SlashCmdList.WHYDOIHAVETHISITEM("swap")
SlashCmdList.WHYDOIHAVETHISITEM("")
local listFirst = shown("WhyDoIHaveThisItemFrame") and not shown("WhyDoIHaveThisItemGuide")
SlashCmdList.WHYDOIHAVETHISITEM("")
SlashCmdList.WHYDOIHAVETHISITEM("swap")
-- the checklist's own button leads back to the guide
SlashCmdList.WHYDOIHAVETHISITEM("list")
local guideButton
for _, f in ipairs(frames) do
	if f._kind == "Button" and f._text == "Guide" then guideButton = f end
end
if guideButton then guideButton._scripts.OnClick(guideButton) end
local backToGuide = guideButton ~= nil and shown("WhyDoIHaveThisItemGuide") and not shown("WhyDoIHaveThisItemFrame")
SlashCmdList.WHYDOIHAVETHISITEM("guide")
if not backToGuide then failed = failed + 1 end
realprint((backToGuide and "ok  " or "FAIL") .. " checklist's Guide button opens the guide")
-- the options window: six tick boxes, alone on screen, and a click on one changes the setting
SlashCmdList.WHYDOIHAVETHISITEM("options")
local optionsAlone = shown("WhyDoIHaveThisItemOptions") and not shown("WhyDoIHaveThisItemGuide")
	and not shown("WhyDoIHaveThisItemFrame")
local tickBoxes = {}
for _, f in ipairs(frames) do
	if f._kind == "CheckButton" then tickBoxes[#tickBoxes + 1] = f end
end
WhyDoIHaveThisItemDB.opts.questlog = false
if tickBoxes[1] then tickBoxes[1]._scripts.OnClick(tickBoxes[1]) end -- the mock box always reads as ticked
local optionsOk = optionsAlone and #tickBoxes == 6 and WhyDoIHaveThisItemDB.opts.questlog == true
SlashCmdList.WHYDOIHAVETHISITEM("options")
if not optionsOk then failed = failed + 1 end
realprint((optionsOk and "ok  " or "FAIL") .. " options window: " .. #tickBoxes .. " tick boxes, and a click sets the option")
if not (guideFirst and listFirst) then failed = failed + 1 end
realprint(((guideFirst and listFirst) and "ok  " or "FAIL") .. " /why opens the guide, and the checklist after /why swap")

-- tooltip, slash commands, windows
GameTooltip._link = "|Hitem:263439:0|h"; rawset(GameTooltip, "_lines", nil)
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
realprint("tooltip beads:", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
GameTooltip._link = "|Hitem:501:0|h"; rawset(GameTooltip, "_lines", nil)
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
realprint("tooltip paw:  ", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
for _, id in ipairs({ 509, 510, 511, 512 }) do
	GameTooltip._link = "|Hitem:" .. id .. ":0|h"; rawset(GameTooltip, "_lines", nil)
	GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
	realprint("tooltip " .. id .. ":  ", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
end
for _, cmd in ipairs({ "", "", "guide", "guide", "list", "list", "checklist", "dump", "help", "unknown", "unknown", "warn", "questlog", "minimap", "debug", "reset", "nonsense" }) do
	SlashCmdList.WHYDOIHAVETHISITEM(cmd)
end
WhyDoIHaveThisItem_OnAddonCompartmentClick(nil, "LeftButton")
runTimers()

-- the checklist: one collapsible section per zone
SlashCmdList.WHYDOIHAVETHISITEM("list")
local sectionHeaders = {}
for _, f in ipairs(frames) do
	if f._kind == "Button" and f._scripts.OnClick and rawget(f, "key") then sectionHeaders[#sectionHeaders + 1] = f end
end
local hyjal
for _, h in ipairs(sectionHeaders) do if rawget(h, "key") == "Mount Hyjal" then hyjal = h end end
local checklistOk = hyjal ~= nil
if hyjal then
	local summary = strip(hyjal.count._text or "")
	realprint("checklist header: Mount Hyjal | " .. summary)
	checklistOk = summary == "2 quests, 1 still need items, 1 in bank"
	local body = ""
	for _, section in ipairs(ns.ChecklistSections()) do
		if section.key == "Mount Hyjal" then body = strip(section.text) end
	end
	realprint("checklist body:   " .. body:gsub("%s*\n%s*", " | "))
	-- items for no quest: one section per mark, the first one carrying the divider label
	local marks, labeled = {}, 0
	for _, section in ipairs(ns.ChecklistSections()) do
		if section.key:sub(1, 1) == "\001" then
			marks[#marks + 1] = strip(section.title) .. " (" .. section.summary .. ")"
			labeled = labeled + (section.label and 1 or 0)
		end
	end
	realprint("checklist marks:  " .. table.concat(marks, " | "))
	checklistOk = checklistOk and #marks >= 4 and labeled == 1 and marks[1]:find("X  Safe to destroy", 1, true) ~= nil
	-- progress from the objective, the bank count, and where to get what is missing
	checklistOk = checklistOk and body:find("Wolf Fang%]?%s+1/3") ~= nil and body:find("Angry Bear +1 more, Mount Hyjal", 1, true) ~= nil
		and body:find("2 in bank", 1, true) ~= nil
	hyjal._scripts.OnClick(hyjal)
	checklistOk = checklistOk and WhyDoIHaveThisItemDB.collapsed["Mount Hyjal"] == true
	hyjal._scripts.OnClick(hyjal)
	checklistOk = checklistOk and WhyDoIHaveThisItemDB.collapsed["Mount Hyjal"] == nil
end
if not checklistOk then failed = failed + 1 end
realprint((checklistOk and "ok  " or "FAIL") .. " checklist: zone section, its summary, and collapsing")
SlashCmdList.WHYDOIHAVETHISITEM("list")

local warned = false
local reminders = 0
for _, line in ipairs(printed) do
	if line:find("still in your bank") then
		reminders = reminders + 1
		warned = strip(line):find("1 quest item still in your bank, %d+ in your bags") ~= nil
		realprint("bank reminder:    " .. strip(line))
	end
end
warned = warned and reminders == 1 -- one line, not a report
if not warned then failed = failed + 1 end
realprint((warned and "ok  " or "FAIL") .. " one-line bank reminder printed after closing the bank")
local bankCount = WhyDoIHaveThisItemDB.bank[501]
if bankCount ~= 2 then failed = failed + 1 end
realprint((bankCount == 2 and "ok  " or "FAIL") .. " bank contents remembered: Bear Paw x" .. tostring(bankCount))

local errors = 0
for _, line in ipairs(printed) do if line:find("error in") then errors = errors + 1; realprint("PRINTED:", strip(line)) end end
for _, line in ipairs(WhyDoIHaveThisItemDB.log) do if line:find("ERROR") then realprint("LOGGED:", line) end end
realprint("login line:", strip(printed[1] or ""))
realprint(("spots: %d | history entries: %d | errors: %d | wrong marks: %d"):format(#WhyDoIHaveThisItemDB.slots, (function() local n = 0 for _ in pairs(WhyDoIHaveThisItemDB.history) do n = n + 1 end return n end)(), errors, failed))
os.exit((errors > 0 or failed > 0) and 1 or 0)
