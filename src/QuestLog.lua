--[[
	Puts each quest's number on its title row in the quest log, and on the
	quest's title in Questie's tracker.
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

local function Height(region)
	local height = region and region.GetHeight and region:GetHeight()
	if type(height) == "number" and not Secret(height) then
		return height
	end
end

-- Modern quest log: the list on the side of the world map. Checked against Blizzard's own
-- QuestMapFrame.lua and .xml for this client: title rows come from QuestScrollFrame.titleFramePool
-- and carry .questID and .Text. Objective rows come from another pool and carry a questID too,
-- which is why this must not walk every child of the list.
--
-- A row's title starts 31 wide from the row's left edge. That margin is where the game puts a
-- quest's map pin, and in this client it is nearly always empty, so the number goes there, with
-- the banker icon under it: the title keeps its full width and wraps no more than it did.
local gutters = setmetatable({}, { __mode = "k" }) -- title row -> { number, bank }: our own font strings

local function Gutter(row)
	local gutter = gutters[row]
	if not gutter and row.CreateFontString and row.Text then
		local number = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		number:SetPoint("TOPRIGHT", row.Text, "TOPLEFT", -4, 0)
		local bank = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		bank:SetPoint("TOPRIGHT", number, "BOTTOMRIGHT", 0, -2)
		gutter = { number = number, bank = bank }
		gutters[row] = gutter
	end
	return gutter
end

-- The rows whose margin is taken: the game anchors a quest's map pin there and notes the row
-- on the pin as .parent (QuestLogQuests_AddQuestButton).
local function RowsWithPin(contents, rows)
	local taken = {}
	if contents and contents.GetChildren then
		for _, child in ipairs({ contents:GetChildren() }) do
			local row = child.parent
			if type(row) == "table" and rows[row] and child.IsShown and child:IsShown() then
				taken[row] = true
			end
		end
	end
	return taken
end

-- Where the margin is taken, the number goes in front of the title instead. Blizzard sizes a
-- row from its title before that is added (8 + Text height + objectives + 6), so a title pushed
-- onto another line would run its objectives into the next quest: the row then grows or shrinks
-- by what the title did, and the list is laid out again.
local function StampModernLog()
	local scrollFrame = _G.QuestScrollFrame
	local pool = scrollFrame and scrollFrame.titleFramePool
	if not (pool and pool.EnumerateActive) then return 0 end

	local rows = {}
	for row in pool:EnumerateActive() do
		rows[row] = true
	end
	local taken = RowsWithPin(scrollFrame.Contents, rows)

	local enabled = ns.db.opts.questlog
	local count, resized = 0, false
	for row in pairs(rows) do
		local questID = row.questID
		if type(questID) == "number" and not Secret(questID) then
			local n = enabled and slotOf[questID] or nil
			local gutter = not taken[row] and Gutter(row) or gutters[row]
			local inMargin = n and gutter and not taken[row]

			if gutter then
				gutter.number:SetText(inMargin and Tag(n) or "")
				gutter.bank:SetText(inMargin and BankSpots()[n] and BANK_ICON or "")
			end

			local before = Height(row.Text)
			if StampText(row, row.Text, not inMargin and LogPrefix(n) or nil) or inMargin then
				count = count + 1
			end
			local after, rowHeight = Height(row.Text), Height(row)
			if before and after and rowHeight and row.SetHeight and math.abs(after - before) > .5 then
				row:SetHeight(rowHeight + after - before)
				resized = true
			end
		end
	end

	local contents = resized and scrollFrame.Contents
	if contents and type(contents.Layout) == "function" then
		contents:Layout()
		if status.logRelaid ~= true then
			status.logRelaid = true
			Log("quest log rows resized for wrapped titles")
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


--[[ Questie's tracker ]]--

local questieTracker    -- Questie's tracker module, once its titles carry numbers
local trackerSignature  -- which quest had which number when the tracker was last redrawn

-- Questie builds every tracker title with TrackerData.GetColoredQuestName and sizes the line
-- from what that returns, so the number is added there: Questie then wraps and measures the
-- title with the number already in it. The same function names the quest in the tracker's
-- tooltip and menu, which get the number too.
local function NumberedTitle(quest, name)
	if type(name) == "string" and type(quest) == "table" and ns.db and ns.db.opts.tracker then
		local n = type(quest.Id) == "number" and slotOf[quest.Id]
		if n then
			return Tag(n) .. " " .. name
		end
	end
	return name
end

local function HookQuestieTracker()
	if status.questieTracker ~= nil then return end
	status.questieTracker = false

	local loader = _G.QuestieLoader
	if not (type(loader) == "table" and type(loader.ImportModule) == "function") then return end

	local okData, data = pcall(loader.ImportModule, loader, "TrackerData")
	local okTracker, tracker = pcall(loader.ImportModule, loader, "QuestieTracker")
	if not (okData and type(data) == "table" and type(data.GetColoredQuestName) == "function") then
		Log("Questie is here, but its tracker titles were not found: no numbers there")
		return
	end

	local original = data.GetColoredQuestName
	data.GetColoredQuestName = function(quest, ...)
		local name = original(quest, ...)
		local ok, numbered = pcall(NumberedTitle, quest, name)
		return ok and numbered or name -- whatever goes wrong here, Questie gets its own title back
	end

	questieTracker = okTracker and type(tracker) == "table" and type(tracker.Update) == "function" and tracker or nil
	status.questieTracker = true
	Log("Questie tracker hooked:", questieTracker and "titles carry numbers" or "titles carry numbers, no redraw")
end

-- Has Questie draw its tracker again, when the numbers on it would come out differently.
local function RefreshQuestieTracker()
	if not (questieTracker and ns.db) then return end

	local signature = ns.db.opts.tracker and 1 or 0
	if ns.db.opts.tracker then
		for questID, n in pairs(slotOf) do
			signature = signature + questID * 131 + n * 7919
		end
	end
	if signature ~= trackerSignature then
		trackerSignature = signature
		questieTracker:Update()
	end
end


-- Shared with the other files
ns.StampQuestLog = StampQuestLog
ns.HookQuestLog = HookQuestLog
ns.HookQuestieTracker = HookQuestieTracker
ns.RefreshQuestieTracker = RefreshQuestieTracker
ns.BANK_ICON = BANK_ICON
