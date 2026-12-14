--[[
	The addon's own windows: the checklist, the guide, the debug dump, and the
	minimap button that opens them.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local CountKeys, ItemLink, ItemName, Safe, VERSION = ns.CountKeys, ns.ItemLink, ns.ItemName, ns.Safe, ns.VERSION
local buttons, status, QuestLabel, Classify = ns.buttons, ns.status, ns.QuestLabel, ns.Classify
local IsMarkable, KnownReport, MARKS, MARK_ORDER = ns.IsMarkable, ns.KnownReport, ns.MARKS, ns.MARK_ORDER
local Lookup, CountBags, RefreshButtons = ns.Lookup, ns.CountBags, ns.RefreshButtons
local BANK_ICON, StampQuestLog = ns.BANK_ICON, ns.StampQuestLog
local RefreshQuestieTracker = ns.RefreshQuestieTracker
local Secret, Tag, ItemSource = ns.Secret, ns.Tag, ns.ItemSource

local listFrame, dumpFrame, guideFrame, optionsFrame, minimapButton


--[[ Checklist: one collapsible section per zone, like the quest log ]]--

local OTHER = "\001" -- prefix of the section keys for items that match no quest; cannot collide with a zone name
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"
local LIST_WIDTH = 410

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

-- Returns the sections to show, in order: { key, title, summary, text }
local function ChecklistSections()
	local bags = CountBags()
	local zones, order = {}, {}

	local spots = {}
	for n in pairs(ns.db.slots) do
		spots[#spots + 1] = n
	end
	sort(spots)

	for _, n in ipairs(spots) do
		local slot = ns.db.slots[n]
		local zone = slot.zone or "Other quests"
		local section = zones[zone]
		if not section then
			section = { key = zone, title = zone, quests = 0, need = 0, bank = 0, empty = 0, lines = {} }
			zones[zone] = section
			order[#order + 1] = zone
		end
		section.quests = section.quests + 1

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

		local progress = ObjectiveProgress(slot.id)
		local itemLines, shownNames, questNeeds = {}, {}, false
		for itemID in pairs(ids) do
			local name = ItemName(itemID)
			if name then
				shownNames[name] = true
			elseif C_Item and C_Item.RequestLoadItemDataByID then
				C_Item.RequestLoadItemDataByID(itemID)
			end

			local counted = name and progress[name]
			local inBags, inBank = bags[itemID] or 0, ns.db.bank[itemID] or 0
			local state
			if counted then
				local done = counted.have >= counted.need
				state = ("|cff%s%d/%d|r"):format(done and "7dff5a" or "aaaaaa", counted.have, counted.need)
			elseif inBags > 0 then
				state = ("|cff7dff5ain bags %d|r"):format(inBags)
			else
				state = "|cff777777none|r"
			end
			if inBank > 0 then
				state = state .. ("  |cffff5050%d in bank|r"):format(inBank)
				section.bank = section.bank + 1
			end

			local line = ("      %s   %s"):format(ItemLink(itemID) or name or ("item " .. itemID), state)
			local missing = (counted and counted.have < counted.need) or (not counted and inBags == 0)
			if missing and inBank == 0 then
				questNeeds = true
				local from = ItemSource(itemID)
				if from then
					line = line .. "\n            |cff6fb7ff" .. from .. "|r"
				end
			end
			itemLines[#itemLines + 1] = line
		end
		for name in pairs(slot.names or {}) do
			if not shownNames[name] then
				local counted = progress[name]
				itemLines[#itemLines + 1] = ("      %s   |cff777777%s|r"):format(name,
					counted and (counted.have .. "/" .. counted.need) or "none")
				questNeeds = questNeeds or not counted or counted.have < counted.need
			end
		end

		if #itemLines == 0 then
			section.empty = section.empty + 1
		else
			sort(itemLines)
			local ready = QuestIsReady(slot.id)
			section.lines[#section.lines + 1] = ("%s  |cffffffff%s|r%s"):format(Tag(n), slot.title or ("Quest " .. slot.id),
				ready and "  |cff7dff5aready|r" or "")
			for _, line in ipairs(itemLines) do
				section.lines[#section.lines + 1] = line
			end
			if questNeeds and not ready then
				section.need = section.need + 1
			end
		end
	end

	-- the zone you are in first, then the rest by name
	local here = CurrentZone()
	sort(order, function(a, b)
		if (a == here) ~= (b == here) then
			return a == here
		end
		return a < b
	end)

	local sections = {}
	for _, zone in ipairs(order) do
		local section = zones[zone]
		if section.empty > 0 then
			section.lines[#section.lines + 1] = ("|cff777777+ %d %s with no items|r"):format(section.empty,
				section.empty == 1 and "quest" or "quests")
		end
		local summary = ("%d %s"):format(section.quests, section.quests == 1 and "quest" or "quests")
		if section.need > 0 then
			summary = summary .. (", %d still need items"):format(section.need)
		end
		if section.bank > 0 then
			summary = summary .. (", |cffff5050%d in bank|r"):format(section.bank)
		end
		sections[#sections + 1] = { key = zone, title = zone, summary = summary, text = table.concat(section.lines, "\n") }
	end

	-- quest items that belong to nothing in the log, grouped by mark
	local groups, listed = { wait = {} }, {}
	for _, source in ipairs({ bags, ns.db.bank }) do
		for itemID in pairs(source) do
			if not listed[itemID] and IsMarkable(itemID) and not Lookup(itemID) then
				listed[itemID] = true
				local class = Classify(itemID)
				local inBags, inBank = bags[itemID] or 0, ns.db.bank[itemID] or 0
				local where = (inBags > 0 and ("|cff7dff5ain bags %d|r"):format(inBags) or "")
					.. (inBank > 0 and ("  |cffff5050%d in bank|r"):format(inBank) or "")
				local line = ("      %s   %s"):format(ItemLink(itemID) or ItemName(itemID) or ("item " .. itemID), where)
				if class.note then
					line = line .. "\n            |cffaaaaaa" .. class.note .. "|r"
				elseif class.quests and class.quests[1] then
					line = line .. "\n            |cffaaaaaa" .. (class.starts and "starts " or "") ..
						(class.reward and "reward from " or "") ..
						QuestLabel(class.starts or class.quests[1]) .. "|r"
				elseif class.label then
					line = line .. "\n            |cffaaaaaa" .. class.label .. "|r"
				end
				groups[class.kind] = groups[class.kind] or {}
				tinsert(groups[class.kind], line)
			end
		end
	end
	-- one section per mark, so each kind can be folded away by itself
	local first = true
	for _, kind in ipairs(MARK_ORDER) do
		local lines = groups[kind]
		if lines then
			sort(lines)
			sections[#sections + 1] = {
				key = OTHER .. kind,
				title = MARKS[kind].mark .. "  " .. MARKS[kind].name,
				summary = ("%d %s"):format(#lines, #lines == 1 and "item" or "items"),
				text = table.concat(lines, "\n"),
				label = first and "Quest items with no active quest" or nil,
			}
			first = false
		end
	end
	if #groups.wait > 0 then
		sections[#sections + 1] = {
			key = OTHER .. "wait", title = "|cff999999Still checking...|r",
			summary = ("%d %s"):format(#groups.wait, #groups.wait == 1 and "item" or "items"),
			text = table.concat(groups.wait, "\n"),
			label = first and "Quest items with no active quest" or nil,
		}
	end
	return sections
end

local headers, bodies, labels = {}, {}, {}

local function SectionHeader(parent, index)
	local header = headers[index]
	if header then return header end

	header = CreateFrame("Button", nil, parent)
	header:SetSize(LIST_WIDTH, 22)

	local shade = header:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints(header)
	shade:SetColorTexture(1, 1, 1, .07)
	local glow = header:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints(header)
	glow:SetColorTexture(1, 1, 1, .08)

	header.icon = header:CreateTexture(nil, "ARTWORK")
	header.icon:SetSize(14, 14)
	header.icon:SetPoint("LEFT", 4, 0)
	header.title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	header.title:SetPoint("LEFT", 24, 0)
	header.count = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	header.count:SetPoint("RIGHT", -6, 0)

	-- this is our own frame, so keeping the section key on it taints nothing
	header:SetScript("OnClick", Safe("checklist section", function(self)
		if self.key then
			ns.db.collapsed[self.key] = not ns.db.collapsed[self.key] or nil
			ns.RefreshList()
		end
	end))
	headers[index] = header
	return header
end

local function SectionBody(parent, index)
	local body = bodies[index]
	if not body then
		body = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		body:SetWidth(LIST_WIDTH - 26)
		body:SetJustifyH("LEFT")
		body:SetSpacing(3)
		bodies[index] = body
	end
	return body
end

function ns.RefreshList()
	if not (listFrame and listFrame:IsShown()) then return end

	local sections = ChecklistSections()
	local child, y = listFrame.child, -4
	listFrame.empty:SetShown(#sections == 0)

	local labelCount = 0
	for index, section in ipairs(sections) do
		if section.label then -- a plain line that introduces the sections after it
			labelCount = labelCount + 1
			local label = labels[labelCount]
			if not label then
				label = child:CreateFontString(nil, "OVERLAY", "GameFontDisable")
				labels[labelCount] = label
			end
			label:SetText(section.label)
			label:ClearAllPoints()
			label:SetPoint("TOPLEFT", 4, y - 10)
			label:Show()
			y = y - 32
		end
		local collapsed = ns.db.collapsed[section.key]
		local header = SectionHeader(child, index)
		header.key = section.key
		header.icon:SetTexture(collapsed and PLUS or MINUS)
		header.title:SetText(section.title)
		header.count:SetText(section.summary)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", 0, y)
		header:Show()
		y = y - 26

		local body = SectionBody(child, index)
		if collapsed then
			body:Hide()
		else
			body:SetText(section.text)
			body:ClearAllPoints()
			body:SetPoint("TOPLEFT", 22, y)
			body:Show()
			y = y - (body:GetStringHeight() or 0) - 12
		end
	end
	for index = #sections + 1, #headers do
		headers[index]:Hide()
		bodies[index]:Hide()
	end
	for index = labelCount + 1, #labels do
		labels[index]:Hide()
	end
	child:SetHeight(-y + 10)
end

local function NewWindow(name, title, width, height)
	local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
	f:SetSize(width, height)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true) -- clicking a window brings it in front of the other
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()

	local label = f.TitleText
	if not label then
		label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		label:SetPoint("TOP", 0, -6)
	end
	label:SetText(title)

	local scroll = CreateFrame("ScrollFrame", name .. "Scroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -32)
	scroll:SetPoint("BOTTOMRIGHT", -32, 12)
	f.scroll = scroll

	tinsert(UISpecialFrames, name)
	return f
end

-- The checklist, the guide and the options sit in the same place: only one of them at a time.
local function HideOthers(keep)
	for _, frame in ipairs({ listFrame or false, guideFrame or false, optionsFrame or false }) do
		if frame and frame ~= keep then
			frame:Hide()
		end
	end
end

local function ToggleList()
	if not listFrame then
		local f = NewWindow("WhyDoIHaveThisItemFrame", "Why Do I Have This Item? - checklist", 460, 480)

		local child = CreateFrame("Frame", nil, f.scroll)
		child:SetSize(LIST_WIDTH, 10)
		f.scroll:SetScrollChild(child)

		local empty = child:CreateFontString(nil, "OVERLAY", "GameFontDisable")
		empty:SetPoint("TOPLEFT", 4, -4)
		empty:SetText("Your quest log is empty.")
		empty:Hide()

		-- the way back to the guide and its options, in the left corner of the title bar
		local guide = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		guide:SetSize(58, 18)
		guide:SetPoint("TOPLEFT", 6, -2)
		guide:SetText("Guide")
		guide:SetScript("OnClick", Safe("checklist guide", function()
			ns.ToggleGuide() -- which also closes this window
		end))

		f.child, f.empty = child, empty
		listFrame = f
	end

	listFrame:SetShown(not listFrame:IsShown())
	if listFrame:IsShown() then
		HideOthers(listFrame)
	end
	ns.RefreshList()
end


--[[ Debug dump (text that can be selected and copied) ]]--

local function BuildDumpText()
	local out = {}
	local version, build, _, interface = GetBuildInfo()

	out[#out + 1] = ("WhyDoIHaveThisItem %s | client %s (%s) interface %s | project %s"):format(VERSION,
		tostring(version), tostring(build), tostring(interface), tostring(WOW_PROJECT_ID))
	out[#out + 1] = ("Questie: %s | Bagnon: %s | default bags: %s | quest log: %s"):format(tostring(status.questie),
		tostring(status.bagnon), tostring(status.blizzard), tostring(status.questLog))
	out[#out + 1] = ("quest log buttons numbered: %s | item buttons tracked: %d | settled: %s | secret values: %s"):format(
		tostring(status.stampCount), CountKeys(buttons), tostring(ns.settled), tostring(issecretvalue ~= nil))
	local knownLine, knownProblems = KnownReport()
	out[#out + 1] = knownLine
	for _, problem in ipairs(knownProblems) do
		out[#out + 1] = "   " .. problem
	end
	out[#out + 1] = "item index: " .. (ns.needIndex and (CountKeys(ns.needIndex) .. " items")
		or ns.indexBuilding and "building" or ns.indexFailed and "failed" or "not built")
	for _, source in ipairs({ CountBags(), ns.db.bank }) do
		for itemID in pairs(source) do
			if IsMarkable(itemID) and not Lookup(itemID) then
				local class = Classify(itemID)
				out[#out + 1] = ("unmatched quest item %d %s -> %s (quests: %s)"):format(itemID, tostring(ItemName(itemID)),
					class.kind, class.states or "")
			end
		end
	end
	out[#out + 1] = ""

	local order = {}
	for n in pairs(ns.db.slots) do
		order[#order + 1] = n
	end
	sort(order)
	for _, n in ipairs(order) do
		local slot = ns.db.slots[n]
		local ids = {}
		for itemID in pairs(slot.items or {}) do
			ids[#ids + 1] = itemID
		end
		sort(ids)
		local names = {}
		for name in pairs(slot.names or {}) do
			names[#names + 1] = name
		end
		sort(names)
		out[#out + 1] = ("#%d quest %d [%s] %s | ids: %s | names: %s"):format(n, slot.id, tostring(slot.zone),
			tostring(slot.title), table.concat(ids, ","), table.concat(names, "; "))
	end

	out[#out + 1] = ""
	out[#out + 1] = "--- log (oldest first) ---"
	for _, line in ipairs(ns.db.log) do
		out[#out + 1] = line
	end
	return table.concat(out, "\n")
end

local function ShowDump()
	if not dumpFrame then
		local f = NewWindow("WhyDoIHaveThisItemDump", "Why Do I Have This Item? - debug (Ctrl+A, Ctrl+C to copy)", 620, 460)

		local edit = CreateFrame("EditBox", nil, f.scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(ChatFontNormal)
		edit:SetWidth(560)
		edit:SetScript("OnEscapePressed", function() f:Hide() end)
		f.scroll:SetScrollChild(edit)

		f.edit = edit
		dumpFrame = f
	end

	dumpFrame.edit:SetText(BuildDumpText())
	dumpFrame:Show()
	dumpFrame.edit:SetFocus()
	dumpFrame.edit:HighlightText()
end


--[[ Guide and minimap button ]]--

local function UpdateMinimapButton()
	if not minimapButton then return end

	local angle = math.rad(tonumber(ns.db.opts.minimapAngle) or 215)
	local radius = (Minimap:GetWidth() or 140) / 2 + 6
	minimapButton:ClearAllPoints()
	minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
	minimapButton:SetShown(ns.db.opts.minimap)
end

local function SetOption(key, value)
	ns.db.opts[key] = value and true or false
	RefreshButtons()
	StampQuestLog()
	RefreshQuestieTracker()
	UpdateMinimapButton()
	if optionsFrame and optionsFrame:IsShown() then
		optionsFrame:Refresh()
	end
end


--[[ Options ]]--

-- Every option, in the order the window shows them: a heading, then { key, label, what it does }.
local OPTIONS = {
	{ "Numbers",
		{ "questlog", "Numbers in the quest log", "Each quest's number, to the left of its title." },
		{ "tracker", "Numbers on Questie's tracker", "The same number on Questie's list of tracked quests." } },
	{ "Marks",
		{ "unknown", "Marks on other quest items (X  !  ?)", "For quest items that no quest in your log uses." } },
	{ "Bank",
		{ "warn", "Reminder when quest items stay in the bank", "One line in chat when you close the bank." } },
	{ "Shortcuts",
		{ "whyList", "/why opens the checklist", "Instead of the guide. /why guide still opens the guide." },
		{ "minimap", "Minimap button", "Left-click for the guide, right-click for the checklist." } },
}

local ToggleGuide -- defined below: the two windows link to each other

local function WindowButton(parent, label, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 24)
	button:SetText(label)
	button:SetScript("OnClick", Safe("window button", onClick))
	return button
end

local function ToggleOptions()
	if not optionsFrame then
		local f = NewWindow("WhyDoIHaveThisItemOptions", "Why Do I Have This Item? - options", 460, 400)
		f.scroll:Hide() -- everything fits: the window is sized to its rows instead

		local boxes, captions, names = {}, {}, {}
		local y = -36
		for _, group in ipairs(OPTIONS) do
			local heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			heading:SetPoint("TOPLEFT", 18, y)
			heading:SetText(group[1])
			y = y - 20

			for i = 2, #group do
				local key, label, about = group[i][1], group[i][2], group[i][3]
				local box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
				box:SetSize(24, 24)
				box:SetPoint("TOPLEFT", 24, y)
				local template = box.Text or box.text -- the template's own caption sits elsewhere: not used
				if template then
					template:SetText("")
				end
				box:SetScript("OnClick", Safe("option", function(self)
					SetOption(key, self:GetChecked())
				end))

				local caption = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
				caption:SetPoint("TOPLEFT", 52, y - 3)
				caption:SetText(label)
				local note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
				note:SetPoint("TOPLEFT", 52, y - 19)
				note:SetText(about)

				boxes[key], captions[key], names[key] = box, caption, label
				y = y - 40
			end
			y = y - 6
		end

		local guide = WindowButton(f, "Guide", 110, function() ToggleGuide() end)
		guide:SetPoint("BOTTOMLEFT", 16, 16)
		local list = WindowButton(f, "Checklist", 110, function() ToggleList() end)
		list:SetPoint("LEFT", guide, "RIGHT", 8, 0)
		f:SetHeight(-y + 16 + 24 + 16)

		function f.Refresh()
			for key, box in pairs(boxes) do
				box:SetChecked(ns.db.opts[key] and true or false)
			end
			-- nothing to number without Questie's tracker: show the option, but grayed out
			local hasTracker = status.questieTracker and true or false
			if boxes.tracker.SetEnabled then
				boxes.tracker:SetEnabled(hasTracker)
			end
			captions.tracker:SetText(hasTracker and names.tracker
				or ("|cff808080" .. names.tracker .. " (Questie not found)|r"))
		end
		optionsFrame = f
	end

	optionsFrame:SetShown(not optionsFrame:IsShown())
	if optionsFrame:IsShown() then
		HideOthers(optionsFrame)
	end
	optionsFrame:Refresh()
end


--[[ Guide ]]--

local function GuideText()
	local function row(mark, text)
		return ("   %s   |cffffffff%s|r"):format(mark, text)
	end

	local lines = {
		"|cffffd100On your items|r   |cffaaaaaaX = destroy    ! = keep (the color says why)    ? = no data|r",
		row("|cff40c8ff3|r", "This item is for quest #3 in your quest log."),
		row("|cff40c8ff3|r|cffaaaaaa/|r|cffe68cff5|r", "This item is for both quest #3 and quest #5."),
	}
	for _, kind in ipairs(MARK_ORDER) do
		lines[#lines + 1] = row(MARKS[kind].mark, MARKS[kind].guide)
	end
	for _, line in ipairs({
		"   |cffaaaaaaHover over an item to see its quest and zone. The addon never deletes anything.|r",
		"",
		"|cffffd100In your quest log|r",
		row("|cff40c8ff#3|r", "The quest's number, kept until you turn in or drop the quest."),
		"   |cffaaaaaaQuestie's tracker shows the same number on the quest's title.|r",
		row(BANK_ICON, "One of the quest's items is in your bank."),
		"",
		"|cffffd100Chat commands|r |cffaaaaaa(optional)|r",
		"   /why guide |cffffffffthis window|r     /why list |cffffffffchecklist|r     /why options |cffffffffoptions|r"
			.. "     /why help |cffffffffall commands|r",
	}) do
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end

function ToggleGuide()
	if not guideFrame then
		local f = NewWindow("WhyDoIHaveThisItemGuide", "Why Do I Have This Item? - guide", 640, 400)
		f.scroll:Hide() -- everything fits: the window is sized to its text instead

		local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		text:SetPoint("TOPLEFT", 18, -38)
		text:SetWidth(604)
		text:SetJustifyH("LEFT")
		text:SetSpacing(5)
		text:SetText(GuideText())
		f:SetHeight(38 + (text:GetStringHeight() or 300) + 16 + 24 + 16)

		local list = WindowButton(f, "Open checklist", 150, function() ToggleList() end)
		list:SetPoint("BOTTOMRIGHT", -16, 16)
		local options = WindowButton(f, "Options", 110, function() ToggleOptions() end)
		options:SetPoint("RIGHT", list, "LEFT", -8, 0)

		guideFrame = f
	end

	guideFrame:SetShown(not guideFrame:IsShown())
	if guideFrame:IsShown() then
		HideOthers(guideFrame)
	end
end

local function CreateMinimapButton()
	if minimapButton or not Minimap then return end

	local b = CreateFrame("Button", "WhyDoIHaveThisItemMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = b:CreateTexture(nil, "BACKGROUND")
	-- round, with clear corners; drawn by scripts/make_listing_images.py
	icon:SetTexture("Interface\\AddOns\\WhyDoIHaveThisItem\\media\\minimap.png")
	icon:SetSize(20, 20)
	icon:SetPoint("TOPLEFT", 7, -5)

	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	b:SetScript("OnClick", Safe("minimap button", function(_, mouseButton)
		if mouseButton == "RightButton" then
			ToggleList()
		else
			ToggleGuide()
		end
	end))
	b:SetScript("OnEnter", Safe("minimap button", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Why Do I Have This Item?")
		GameTooltip:AddLine("Left-click: what the marks mean", 1, 1, 1)
		GameTooltip:AddLine("Right-click: checklist of quests and their items", 1, 1, 1)
		GameTooltip:AddLine("Drag: move this button", .6, .6, .6)
		GameTooltip:Show()
	end))
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	-- dragging slides the button around the edge of the minimap
	local follow = Safe("minimap drag", function()
		local mx, my = Minimap:GetCenter()
		local px, py = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()
		if mx and my and px and py and scale and scale > 0 then
			ns.db.opts.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
			UpdateMinimapButton()
		end
	end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", follow)
	end)
	b:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)

	minimapButton = b
	UpdateMinimapButton()
end

-- the addon list button next to the minimap (named in the .toc)
function WhyDoIHaveThisItem_OnAddonCompartmentClick(_, mouseButton)
	if not ns.db then return end
	Safe("addon list button", mouseButton == "RightButton" and ToggleList or ToggleGuide)()
end


-- Shared with the other files
ns.ToggleList = ToggleList
ns.ChecklistSections = ChecklistSections -- for the smoke test
ns.ShowDump = ShowDump
ns.SetOption = SetOption
ns.ToggleGuide = ToggleGuide
ns.ToggleOptions = ToggleOptions
ns.CreateMinimapButton = CreateMinimapButton
