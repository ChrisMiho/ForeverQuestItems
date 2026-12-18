-- Smoke test: loads the addon against a mock of the game API (scripts/mock.lua) and walks its main
-- paths (login, quest log, bags, bank, tooltips, every slash command). It cannot show that the
-- addon looks right in game, only that nothing errors and each kind of item gets the mark
-- it should. Run from the repo root:  luajit scripts/smoke_test.lua   (or lua5.1)

local repo = arg[1] or "."
local M = dofile(repo .. "/scripts/mock.lua")
local ns, env = M.Load(repo)
local realprint, printed, frames, bag, ITEMS = env.realprint, env.printed, env.frames, env.bag, env.ITEMS
local titleRow, objectiveRow, pinnedRow, margin = env.titleRow, env.objectiveRow, env.pinnedRow, env.margin
local widget, fire, runTimers, strip = env.widget, env.fire, env.runTimers, env.strip
local questieTrackerData = env.questieTrackerData

fire("ADDON_LOADED", "WhyDoIHaveThisItem"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); fire("QUEST_LOG_UPDATE")
runTimers()
fire("BAG_UPDATE_DELAYED"); fire("QUEST_ACCEPTED", 2, 100); fire("QUEST_TURNED_IN", 300); fire("BANKFRAME_OPENED"); fire("BANKFRAME_CLOSED")
fire("GET_ITEM_INFO_RECEIVED", 501, true)
runTimers()

-- stamp a fake Bagnon button per item and read what was written on it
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
	[508] = "!", [263439] = "!", [12344] = "!", [509] = "<icon>", [510] = "!", [511] = "<icon>", [512] = "X",
	-- a quest of another class is closed, but nothing was finished: the triangle, not an X; the class limit of a
	-- Forever quest is not believed; a ritual tool on the hand-picked list is kept although its only quest is done
	[514] = "<icon>", [515] = "!", [18629] = "!",
	-- a line that doubts the database's X turns it into the triangle, and leaves a keep alone
	[516] = "<icon>", [517] = "!",
	-- gear labelled "Quest Item" gets a mark: a finished reward whose look is collected is an X, one whose look
	-- is not collected is kept, so is a finished quest item not yet collected; plain gear gets nothing
	[530] = "X", [531] = "!", [532] = "!", [533] = "(none)" }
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
local rowOk = pinnedText == "#2 [57] Other" and pinnedRow:GetHeight() == 54 and env.layouts() == 1
if not rowOk then failed = failed + 1 end
realprint((rowOk and "ok  " or "FAIL") .. " quest log row with a map pin: '" .. pinnedText .. "', height " .. tostring(pinnedRow:GetHeight())
	.. ", laid out " .. env.layouts() .. "x")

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

-- the checklist rows come from ChecklistView.lua; stand in for it on a branch that doesn't have it yet
ns.RenderChecklist = ns.RenderChecklist or function() return 40 end
-- /why opens the one window, its drawer closed; /why guide and /why options slide out a page
local function shown(name) return _G[name] ~= nil and _G[name]:IsShown() end
SlashCmdList.WHYDOIHAVETHISITEM("")
local listFirst = shown("WhyDoIHaveThisItemFrame") and not shown("WhyDoIHaveThisItemDrawer")
SlashCmdList.WHYDOIHAVETHISITEM("")
local closes = not shown("WhyDoIHaveThisItemFrame")
SlashCmdList.WHYDOIHAVETHISITEM("guide")
local guideOut = shown("WhyDoIHaveThisItemFrame") and shown("WhyDoIHaveThisItemDrawer") and ns.DrawerPage() == "guide"
SlashCmdList.WHYDOIHAVETHISITEM("guide")
local windowOk = listFirst and closes and guideOut and not shown("WhyDoIHaveThisItemFrame")
if not windowOk then failed = failed + 1 end
realprint((windowOk and "ok  " or "FAIL") .. " /why opens the checklist, /why guide the guide drawer, and each closes again")
-- the settings page: seven tick boxes (the second is the quest log), and a click on one changes the setting
SlashCmdList.WHYDOIHAVETHISITEM("options")
local settingsOut = shown("WhyDoIHaveThisItemDrawer") and ns.DrawerPage() == "settings"
local tickBoxes = {}
for _, f in ipairs(frames) do
	if f._kind == "CheckButton" then tickBoxes[#tickBoxes + 1] = f end
end
WhyDoIHaveThisItemDB.opts.questlog = false
if tickBoxes[2] then tickBoxes[2]._scripts.OnClick(tickBoxes[2]) end -- the mock box always reads as ticked
local optionsOk = settingsOut and #tickBoxes == 7 and WhyDoIHaveThisItemDB.opts.questlog == true
SlashCmdList.WHYDOIHAVETHISITEM("options")
optionsOk = optionsOk and not shown("WhyDoIHaveThisItemFrame")
if not optionsOk then failed = failed + 1 end
realprint((optionsOk and "ok  " or "FAIL") .. " settings drawer: " .. #tickBoxes .. " tick boxes, and a click sets the option")

-- tooltip, slash commands, windows
GameTooltip._link = "|Hitem:263439:0|h"; rawset(GameTooltip, "_lines", nil)
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
realprint("tooltip beads:", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
GameTooltip._link = "|Hitem:516:0|h"; rawset(GameTooltip, "_lines", nil)
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
realprint("tooltip doubt:", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
GameTooltip._link = "|Hitem:514:0|h"; rawset(GameTooltip, "_lines", nil)
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
realprint("tooltip closed:", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
GameTooltip._link = "|Hitem:501:0|h"; rawset(GameTooltip, "_lines", nil)
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
realprint("tooltip paw:  ", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
for _, id in ipairs({ 530, 531 }) do
	GameTooltip._link = "|Hitem:" .. id .. ":0|h"; rawset(GameTooltip, "_lines", nil)
	GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
	local text = strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / "))
	local want = id == 530 and "already in your collection" or "haven't collected its look"
	local tipOk = text:find(want, 1, true) ~= nil
	if not tipOk then failed = failed + 1 end
	realprint((tipOk and "ok  " or "FAIL") .. " tooltip " .. id .. ": " .. text)
end
for _, id in ipairs({ 509, 510, 511, 512 }) do
	GameTooltip._link = "|Hitem:" .. id .. ":0|h"; rawset(GameTooltip, "_lines", nil)
	GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
	realprint("tooltip " .. id .. ":  ", strip(table.concat(rawget(GameTooltip, "_lines") or { "(nothing)" }, " / ")))
end
for _, cmd in ipairs({ "", "", "guide", "guide", "list", "list", "options", "settings", "settings", "swap", "checklist", "checklist", "dump", "help", "unknown", "unknown", "warn", "welcome", "welcome", "questlog", "minimap", "debug", "reset", "nonsense" }) do
	SlashCmdList.WHYDOIHAVETHISITEM(cmd)
end
WhyDoIHaveThisItem_OnAddonCompartmentClick(nil, "LeftButton")
runTimers()

-- the checklist: drawn with the window's data, and redrawn while open
local drawn = 0
local realRender = ns.RenderChecklist
ns.RenderChecklist = function(...) drawn = drawn + 1; return realRender(...) end
SlashCmdList.WHYDOIHAVETHISITEM("list")
fire("BAG_UPDATE_DELAYED")
local hyjal = ns.ChecklistData().zones[1]
local checklistOk = drawn == 2 and hyjal and hyjal.name == "Mount Hyjal" and hyjal.quests == 2
if not checklistOk then failed = failed + 1 end
realprint((checklistOk and "ok  " or "FAIL") .. " checklist: drawn on open and on a bag change, " .. drawn .. "x")
SlashCmdList.WHYDOIHAVETHISITEM("list")
ns.RenderChecklist = realRender

-- a quest with no items still gets its row, with a line under it saying so
do
	local realData = ns.ChecklistData
	local function zoneWith(rows)
		return function() return { loose = {}, zones = { { key = "Zone", name = "Zone", quests = #rows, needing = 0, inBank = 0, rows = rows } } } end
	end
	local parent = CreateFrame("Frame")
	ns.ChecklistData = zoneWith({ { n = 1, questID = 1, title = "Talk To Someone", items = {} } })
	local one = ns.RenderChecklist(parent, 400)
	local said = false
	for _, f in ipairs(frames) do
		local text = rawget(f, "text")
		if f._shown and type(text) == "table" and text._text == "No items to collect" then said = true end
	end
	ns.ChecklistData = zoneWith({ { n = 1, questID = 1, title = "Talk To Someone", items = {} },
		{ n = 2, questID = 2, title = "Kill Something", items = {} } })
	local two = ns.RenderChecklist(parent, 400)
	ns.ChecklistData = realData
	local allOk = said and two > one
	if not allOk then failed = failed + 1 end
	realprint((allOk and "ok  " or "FAIL") .. " checklist: a quest with no items is listed, height " .. one .. " -> " .. two .. " for two")
end

local warned = false
local reminders = 0
for _, line in ipairs(printed) do
	if line:find("You left") then
		reminders = reminders + 1
		warned = strip(line):find("^Why%? You left 1 quest item in the bank: ") ~= nil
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
for _, line in ipairs(printed) do if line:find("Something went wrong") then errors = errors + 1; realprint("PRINTED:", strip(line)) end end
for _, line in ipairs(WhyDoIHaveThisItemDB.log) do if line:find("ERROR") then realprint("LOGGED:", line) end end
realprint("login line:", strip(printed[1] or ""))
realprint(("spots: %d | history entries: %d | errors: %d | wrong marks: %d"):format(#WhyDoIHaveThisItemDB.slots, (function() local n = 0 for _ in pairs(WhyDoIHaveThisItemDB.history) do n = n + 1 end return n end)(), errors, failed))
os.exit((errors > 0 or failed > 0) and 1 or 0)
