--[[
	Puts each quest's number on its title row in the quest log.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local Log, LogEntry, Safe, Secret, Tag, slotOf = ns.Log, ns.LogEntry, ns.Safe, ns.Secret, ns.Tag, ns.slotOf
local stamped, status, BankSpots = ns.stamped, ns.status, ns.BankSpots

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

-- Modern quest log: the list on the side of the world map. Checked against Blizzard's own
-- QuestMapFrame.lua for this client: title rows come from QuestScrollFrame.titleFramePool and
-- carry .questID and .Text. Objective rows come from another pool and carry a questID too,
-- which is why this must not walk every child of the list.
local function StampModernLog()
	local scrollFrame = _G.QuestScrollFrame
	local pool = scrollFrame and scrollFrame.titleFramePool
	if not (pool and pool.EnumerateActive) then return 0 end

	local enabled = ns.db.opts.questlog
	local count = 0
	for row in pool:EnumerateActive() do
		local questID = row.questID
		if type(questID) == "number" and not Secret(questID) then
			if StampText(row, row.Text, LogPrefix(enabled and slotOf[questID] or nil)) then
				count = count + 1
			end
		end
	end
	return count
end

-- classic quest log: its own window with QuestLogTitle1..N rows
local function StampClassicLog()
	local enabled = ns.db.opts.questlog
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
	if not ns.db then return end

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


-- Shared with the other files
ns.StampQuestLog = StampQuestLog
ns.HookQuestLog = HookQuestLog
ns.BANK_ICON = BANK_ICON
