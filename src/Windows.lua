--[[
	The addon's own windows: the checklist, the guide, the debug dump, and the
	minimap button that opens them.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local CountKeys, ItemLink, ItemName, Safe, VERSION = ns.CountKeys, ns.ItemLink, ns.ItemName, ns.Safe, ns.VERSION
local buttons, status, QuestLabel, Classify = ns.buttons, ns.status, ns.QuestLabel, ns.Classify
local IsMarkable, KnownReport, MARKS, MARK_ORDER = ns.IsMarkable, ns.KnownReport, ns.MARKS, ns.MARK_ORDER
local Describe, Lookup, CountBags, RefreshButtons = ns.Describe, ns.Lookup, ns.CountBags, ns.RefreshButtons
local BANK_ICON, StampQuestLog = ns.BANK_ICON, ns.StampQuestLog

local listFrame, dumpFrame, guideFrame, minimapButton


--[[ Checklist ]]--

local function BuildListText()
	local bags = CountBags()
	local out = {}
	local order = {}
	for n in pairs(ns.db.slots) do
		order[#order + 1] = n
	end
	sort(order)

	local function where(itemID)
		local inBags, inBank = bags[itemID] or 0, ns.db.bank[itemID] or 0
		local parts = {}
		if inBags > 0 then
			parts[#parts + 1] = ("|cff7dff5abags %d|r"):format(inBags)
		end
		if inBank > 0 then
			parts[#parts + 1] = ("|cffff5050BANK %d|r"):format(inBank)
		end
		return #parts > 0 and table.concat(parts, "  ") or "|cff777777none|r"
	end

	for _, n in ipairs(order) do
		local slot = ns.db.slots[n]
		out[#out + 1] = Describe(n)

		local shownNames, any = {}, false
		local ids = {}
		for itemID in pairs(slot.items or {}) do
			ids[itemID] = true
		end
		for _, source in ipairs({ bags, ns.db.bank }) do -- items matched by objective name only
			for itemID in pairs(source) do
				local name = ItemName(itemID)
				if name and slot.names and slot.names[name] then
					ids[itemID] = true
				end
			end
		end

		for itemID in pairs(ids) do
			local name = ItemName(itemID)
			if name then
				shownNames[name] = true
			elseif C_Item and C_Item.RequestLoadItemDataByID then
				C_Item.RequestLoadItemDataByID(itemID)
			end
			out[#out + 1] = ("        %s   %s"):format(ItemLink(itemID) or name or ("item " .. itemID), where(itemID))
			any = true
		end
		for name in pairs(slot.names or {}) do
			if not shownNames[name] then
				out[#out + 1] = ("        %s   |cff777777none|r"):format(name)
				any = true
			end
		end
		if not any then
			out[#out + 1] = "        |cff777777no quest items known|r"
		end
	end

	if #order == 0 then
		out[1] = "|cff777777Your quest log is empty.|r"
	end

	-- quest items that belong to nothing in the log
	local groups = { wait = {} }
	local listed = {}
	for _, source in ipairs({ bags, ns.db.bank }) do
		for itemID in pairs(source) do
			if not listed[itemID] and IsMarkable(itemID) and not Lookup(itemID) then
				listed[itemID] = true
				local class = Classify(itemID)
				local line = ("        %s   %s"):format(ItemLink(itemID) or ItemName(itemID) or ("item " .. itemID), where(itemID))
				if class.note then
					line = line .. "\n              |cffaaaaaa" .. class.note .. "|r"
				elseif class.quests and class.quests[1] then
					line = line .. "\n              |cffaaaaaa" .. (class.starts and "starts " or "") ..
						(class.reward and "reward from " or "") ..
						QuestLabel(class.starts or class.quests[1]) .. "|r"
				elseif class.label then
					line = line .. "\n              |cffaaaaaa" .. class.label .. "|r"
				end
				groups[class.kind] = groups[class.kind] or {}
				tinsert(groups[class.kind], line)
			end
		end
	end
	for _, kind in ipairs(MARK_ORDER) do
		local lines = groups[kind]
		if lines then
			sort(lines)
			out[#out + 1] = ""
			out[#out + 1] = MARKS[kind].group
			for _, line in ipairs(lines) do
				out[#out + 1] = line
			end
		end
	end
	if #groups.wait > 0 then
		out[#out + 1] = ""
		out[#out + 1] = ("|cff999999Still checking %d more quest items...|r"):format(#groups.wait)
	end
	return table.concat(out, "\n")
end

function ns.RefreshList()
	if listFrame and listFrame:IsShown() then
		listFrame.text:SetText(BuildListText())
		listFrame.child:SetHeight(listFrame.text:GetStringHeight() + 10)
	end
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

local function ToggleList()
	if not listFrame then
		local f = NewWindow("WhyDoIHaveThisFrame", "Why Do I Have This? - checklist", 460, 480)

		local child = CreateFrame("Frame", nil, f.scroll)
		child:SetSize(410, 10)
		f.scroll:SetScrollChild(child)

		local text = child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		text:SetPoint("TOPLEFT", 4, -4)
		text:SetWidth(402)
		text:SetJustifyH("LEFT")
		text:SetSpacing(3)

		f.child, f.text = child, text
		listFrame = f
	end

	listFrame:SetShown(not listFrame:IsShown())
	if listFrame:IsShown() and guideFrame then
		guideFrame:Hide() -- the two windows sit in the same place: only one at a time
	end
	ns.RefreshList()
end


--[[ Debug dump (text that can be selected and copied) ]]--

local function BuildDumpText()
	local out = {}
	local version, build, _, interface = GetBuildInfo()

	out[#out + 1] = ("WhyDoIHaveThis %s | client %s (%s) interface %s | project %s"):format(VERSION,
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
		local f = NewWindow("WhyDoIHaveThisDump", "Why Do I Have This? - debug (Ctrl+A, Ctrl+C to copy)", 620, 460)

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
	UpdateMinimapButton()
	if guideFrame and guideFrame:IsShown() then
		guideFrame:Refresh()
	end
end

local function GuideText()
	local function row(mark, text)
		return ("   %s   |cffffffff%s|r"):format(mark, text)
	end

	local lines = {
		"|cffffd100On your items|r   |cffaaaaaaX = destroy    ! = keep (the colour says why)    ? = no data|r",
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
		row(BANK_ICON, "One of the quest's items is in your bank."),
		"",
		"|cffffd100Chat commands|r |cffaaaaaa(optional)|r",
		"   /why |cffffffffthis window|r     /why list |cffffffffchecklist|r     /why help |cffffffffall commands|r",
	}) do
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end

local function ToggleGuide()
	if not guideFrame then
		local f = NewWindow("WhyDoIHaveThisGuide", "Why Do I Have This? - guide", 640, 400)
		f.scroll:Hide() -- everything fits: the window is sized to its text instead

		local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		text:SetPoint("TOPLEFT", 18, -38)
		text:SetWidth(604)
		text:SetJustifyH("LEFT")
		text:SetSpacing(5)
		text:SetText(GuideText())
		f:SetHeight(38 + (text:GetStringHeight() or 300) + 16 + 74)

		local boxes = {}
		local function checkbox(key, label, x, y)
			local box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
			box:SetSize(24, 24)
			box:SetPoint("BOTTOMLEFT", x, y)
			local caption = box.Text or box.text
			if not caption then
				caption = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
				caption:SetPoint("LEFT", box, "RIGHT", 2, 0)
			end
			caption:SetText(label)
			box:SetScript("OnClick", Safe("guide option", function(self)
				SetOption(key, self:GetChecked())
			end))
			boxes[key] = box
		end
		checkbox("questlog", "Numbers in the quest log", 16, 44)
		checkbox("warn", "Warn about quest items left in the bank", 300, 44)
		checkbox("unknown", "Marks on other items (X  !  ?)", 16, 16)
		checkbox("minimap", "Minimap button", 300, 16)

		local open = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		open:SetSize(150, 24)
		open:SetPoint("BOTTOMRIGHT", -16, 16)
		open:SetText("Open checklist")
		open:SetScript("OnClick", Safe("guide checklist", function()
			if not (listFrame and listFrame:IsShown()) then
				ToggleList() -- which also closes this window
			else
				f:Hide()
			end
		end))

		function f.Refresh()
			for key, box in pairs(boxes) do
				box:SetChecked(ns.db.opts[key] and true or false)
			end
		end
		guideFrame = f
	end

	guideFrame:SetShown(not guideFrame:IsShown())
	if guideFrame:IsShown() and listFrame then
		listFrame:Hide() -- only one of the two windows at a time
	end
	guideFrame:Refresh()
end

local function CreateMinimapButton()
	if minimapButton or not Minimap then return end

	local b = CreateFrame("Button", "WhyDoIHaveThisMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = b:CreateTexture(nil, "BACKGROUND")
	-- round, with clear corners; drawn by scripts/make_listing_images.py
	icon:SetTexture("Interface\\AddOns\\WhyDoIHaveThis\\media\\minimap.png")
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
		GameTooltip:AddLine("Why Do I Have This?")
		GameTooltip:AddLine("Left-click: what the marks mean, and options", 1, 1, 1)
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
function WhyDoIHaveThis_OnAddonCompartmentClick(_, mouseButton)
	if not ns.db then return end
	Safe("addon list button", mouseButton == "RightButton" and ToggleList or ToggleGuide)()
end


-- Shared with the other files
ns.ToggleList = ToggleList
ns.ShowDump = ShowDump
ns.SetOption = SetOption
ns.ToggleGuide = ToggleGuide
ns.CreateMinimapButton = CreateMinimapButton
