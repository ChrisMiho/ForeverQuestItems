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
