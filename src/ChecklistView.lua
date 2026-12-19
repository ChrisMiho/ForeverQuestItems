--[[
	The checklist drawn as themed rows: a header per zone, a row per quest with
	its number on a chip, and under it a row per item (icon, name, progress,
	where it is). Then the quest items that belong to no quest, one section per
	mark. The rows are pooled per parent and reused on every redraw.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local Safe, Tag, ItemLink, MARKS = ns.Safe, ns.Tag, ns.ItemLink, ns.MARKS
local Plural, JoinFacts = ns.Plural, ns.JoinFacts
local Themes, Skin = ns.Themes, ns.Skin

local WHITE = "Interface\\Buttons\\WHITE8X8"
local QUESTION = 134400 -- the game's question-mark icon, while an item's own icon is unknown
local ELLIPSIS = "\226\128\166"
local LOOSE = "\001" -- prefix of the loose sections' keys; cannot collide with a zone name
local LOOSE_LABEL = "Quest items with no active quest"
local NO_ITEMS = "No items to collect"
local EMPTY = "No quests yet. Pick some up and their items show up here."
local READY = "|cff7dff5aReady to turn in|r"
local BANK = "|cffff5050%d in bank|r"
local TAKE = "|cffffd200Take %d|r" -- the bank chip while the bank is open: a click moves the item to the bags
local TAKE_ALL = "|cffffd200Take all|r" -- on a zone header while the bank is open
local TAKE_TIP = "Move it from the bank into your bags"
local TAKE_ALL_TIP = "Move this zone's quest items from the bank into your bags"
local NOTHING_TO_TAKE = "None of that is in the bank right now."
local PUT_ALL = "|cffffd200Put all in bank|r" -- on the strip at the top of the list while the bank is open
local PUT_ALL_TIP = "Move the quest items in your bags into the bank, most useful first"
local BANK_OPEN = "Bank open"
local NOTHING_TO_PUT = "No quest items in your bags to put in the bank."
local BANKBAR_H = 22
local DESTROYED = "|cffff5050destroyed|r" -- in the bank chip's place: the last of it was destroyed by the player
local USED = "used" -- a crossed-out item: held for this quest, used up since
local USED_ALPHA = 0.45 -- its icon, faded
local WAITING = { mark = "|cff999999" .. ELLIPSIS .. "|r", name = "Still checking" .. ELLIPSIS }

-- The grid every row follows (x from the left edge, in pixels)
local PAD = 8          -- left and right margin
local CHIP_X = 31      -- center of the chip column: quest numbers and marks, in rows and mark headers
local CHIP_MIN = 30    -- quest number chips are at least this wide, so titles line up
local MARK_MIN = 22    -- mark chips are at least this wide; clear of the header's chevron (x 5 to 17)
local INDENT = 52      -- quest titles, item icons and mark header titles start here
local ICON = 16
local TEXT_X = INDENT + ICON + 6 -- item names, source and note lines
local COUNT_W = 56     -- the count column ("9/15", "3 in bags")
local BAR_W, BAR_H = 54, 4
local BANK_W = 64      -- the bank chip column, reserved when any row in the section has one
local HEADER_H, QUEST_H, ITEM_H = 20, 20, 20
local QUEST_GAP = 4    -- under a quest's last line; a hairline and the same gap again part it from the next quest
local RULE_ALPHA = 0.55 -- the hairline between quests: the theme's divider color, fainter
local FADE_TIME = 0.12 -- a section's rows fading in when its header is clicked open

-- Data strings can carry the game's color codes (QuestLabel's gold zone): the view colors them itself
local function Plain(text)
	if type(text) ~= "string" then return text end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local Ink = Themes.Ink -- text color, and a drop shadow only for light ink


--[[ Item details ]]--

local function ItemIcon(itemID)
	if C_Item and C_Item.GetItemIconByID then
		local icon = C_Item.GetItemIconByID(itemID)
		if icon then return icon end
	end
	local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	local icon = f and select(5, f(itemID))
	return icon or QUESTION
end

-- the quality's color for uncommon and better; nil for poor and common, or while the data loads
local function QualityColor(itemID)
	local quality
	if C_Item and C_Item.GetItemQualityByID then
		quality = C_Item.GetItemQualityByID(itemID)
	end
	if not quality then
		local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		quality = f and select(3, f(itemID))
	end
	if type(quality) ~= "number" or quality <= 1 then return end
	if C_Item and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color then return color.r, color.g, color.b end
end


--[[ Fading a section in ]]--

-- The section whose header was just clicked open: its rows fade in on the next draw.
-- Any other redraw (a count changed, a quest arrived) shows its rows at once.
local opened
local fading, fadeTime = {}, 0
local fader = CreateFrame("Frame")

local function EndFade()
	fader:SetScript("OnUpdate", nil)
	for i = #fading, 1, -1 do
		fading[i]:SetAlpha(1)
		fading[i] = nil
	end
end

local FadeStep = Safe("checklist header", function(_, elapsed)
	fadeTime = fadeTime + (tonumber(elapsed) or FADE_TIME)
	local t = math.min(fadeTime / FADE_TIME, 1)
	if t >= 1 then
		EndFade()
		return
	end
	for _, piece in ipairs(fading) do
		piece:SetAlpha(t)
	end
end)

local function StartFade()
	if #fading == 0 then return end
	fadeTime = 0
	for _, piece in ipairs(fading) do
		piece:SetAlpha(0)
	end
	fader:SetScript("OnUpdate", FadeStep)
end


--[[ Pieces: built once per parent, then reused ]]--

local function Font(frame, template)
	local text = frame:CreateFontString(nil, "OVERLAY", template)
	text:SetJustifyH("LEFT")
	return text
end

-- A chip in a fixed-width column: at least minWidth wide, centered on its point
local function SetChip(chip, text, minWidth)
	chip:SetChip(text)
	if minWidth and chip:GetWidth() < minWidth then
		chip:SetWidth(minWidth)
	end
	chip:Show()
end

-- A zone or mark header. A mark header carries the mark on a chip before its title; a title
-- too long for the header is cut short and shown whole in a tooltip.
local function NewHeader(parent, width)
	local header = Skin.Header(parent, width)
	header:SetHeight(HEADER_H)
	header.chip = Skin.Chip(header)
	header.chip:SetPoint("CENTER", header, "LEFT", CHIP_X, 0)
	header.title:SetWordWrap(false)
	header.take = Skin.Chip(header, true)
	header.take:SetPoint("RIGHT", -8, 0)
	header.take:SetChip(TAKE_ALL)
	header.take:Hide()
	header.Take = function()
		if header.takeIDs and ns.TakeFromBank(header.takeIDs) == 0 then
			print(ns.PREFIX .. NOTHING_TO_TAKE)
		end
	end

	local tipShown = false
	header:SetScript("OnClick", Safe("checklist header", function(self)
		if self.key then
			ns.db.collapsed[self.key] = not ns.db.collapsed[self.key] or nil
			opened = not ns.db.collapsed[self.key] and self.key or nil
			ns.RefreshList()
		end
	end))
	header:HookScript("OnEnter", Safe("checklist header", function(self)
		if self.title.IsTruncated and self.title:IsTruncated() then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.title:GetText(), 1, 1, 1, 1, true)
			GameTooltip:Show()
			tipShown = true
		end
	end))
	header:HookScript("OnLeave", Safe("checklist header", function()
		if tipShown then
			GameTooltip:Hide()
			tipShown = false
		end
	end))
	return header
end

-- A quest: its number on a chip, its title, and "Ready to turn in" on the right. Above it, a
-- hairline from the title column to the right edge, shown when another quest comes before it.
local function NewQuest(parent)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(QUEST_H)
	row.number = Skin.Chip(row)
	row.number:SetPoint("CENTER", row, "LEFT", CHIP_X, 0)
	row.ready = Skin.Chip(row)
	row.ready:SetPoint("RIGHT", -PAD, 0)
	row.ready:SetChip(READY)
	row.title = Font(row, "GameFontNormal")
	row.title:SetWordWrap(false)
	row.rule = row:CreateTexture(nil, "ARTWORK")
	row.rule:SetHeight(1)
	row.rule:SetPoint("TOPLEFT", INDENT, QUEST_GAP + 1)
	row.rule:SetPoint("TOPRIGHT", -PAD, QUEST_GAP + 1)
	Themes.Register(function()
		Ink(row.title, "TEXT")
		local r, g, b = Themes.RGB("DIVIDER")
		row.rule:SetColorTexture(r, g, b, RULE_ALPHA)
	end)
	return row
end

-- An item: (a mark chip,) its icon in a border of its quality's color, its name, a progress
-- bar, a count, and a red bank chip. Hover shows the game's tooltip, shift-click links it.
local function NewItem(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ITEM_H)
	local hover = row:CreateTexture(nil, "BACKGROUND")
	hover:SetPoint("TOPLEFT", 2, 0)
	hover:SetPoint("BOTTOMRIGHT", -2, 0)
	hover:Hide()

	row.mark = Skin.Chip(row)
	row.mark:SetPoint("CENTER", row, "LEFT", CHIP_X, 0)
	row.border = row:CreateTexture(nil, "BORDER")
	row.border:SetSize(ICON + 2, ICON + 2)
	row.border:SetPoint("LEFT", INDENT - 1, 0)
	row.border:SetTexture(WHITE)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("CENTER", row.border, "CENTER")
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim the icon's own frame
	row.name = Font(row, "GameFontHighlight")
	row.name:SetWordWrap(false)
	row.strike = row:CreateTexture(nil, "OVERLAY") -- the line through a used item's name
	row.strike:SetHeight(1)
	row.strike:SetPoint("LEFT", row.name, "LEFT", 0, 0)
	row.strike:Hide()
	row.bar = Skin.Bar(row, BAR_W, BAR_H)
	row.count = Font(row, "GameFontHighlightSmall")
	row.count:SetWidth(COUNT_W)
	row.count:SetJustifyH("RIGHT")
	row.count:SetWordWrap(false)
	row.bank = Skin.Chip(row, true)
	row.bank:SetPoint("RIGHT", -PAD, 0)
	row.Take = function()
		if row.itemID and ns.TakeFromBank({ [row.itemID] = true }) == 0 then
			print(ns.PREFIX .. NOTHING_TO_TAKE)
		end
	end

	-- what the paint reads; set by the layout
	row.nameSlot, row.countSlot = "TEXT", "TEXT"
	local function Paint()
		local r, g, b = Themes.RGB("ROW_HOVER")
		hover:SetColorTexture(r, g, b, 1)
		Ink(row.name, row.nameSlot)
		Ink(row.count, row.countSlot)
		r, g, b = Themes.RGB("MUTED")
		row.strike:SetColorTexture(r, g, b, 1)
		if not row.quality then
			r, g, b = Themes.RGB("DIVIDER")
			row.border:SetVertexColor(r, g, b, 1)
		end
	end
	row.Paint = Paint
	Themes.Register(Paint)

	row:SetScript("OnEnter", Safe("checklist item", function(self)
		hover:Show()
		if self.itemID then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(self.itemID)
			GameTooltip:Show()
		end
	end))
	row:SetScript("OnLeave", Safe("checklist item", function(self)
		hover:Hide()
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end))
	row:SetScript("OnClick", Safe("checklist item", function(self)
		if self.itemID and IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
			local link = ItemLink(self.itemID)
			if link then ChatEdit_InsertLink(link) end
		end
	end))
	return row
end

-- A line of small text: the source or note under an item, "No items to collect",
-- the loose items' label (with a rule after it), the empty state
local function NewLine(parent)
	local line = CreateFrame("Frame", nil, parent)
	line.text = Font(line, "GameFontHighlightSmall")
	line.text:SetPoint("TOPLEFT")
	line.rule = line:CreateTexture(nil, "ARTWORK")
	line.rule:SetHeight(1)
	line.rule:SetPoint("LEFT", line.text, "RIGHT", 8, 0)
	line.rule:SetPoint("RIGHT", line, "RIGHT", 0, 0)
	line.slot = "MUTED"
	Themes.Register(function()
		Ink(line.text, line.slot)
		local r, g, b = Themes.RGB("DIVIDER")
		line.rule:SetColorTexture(r, g, b, 1)
	end)
	return line
end

-- The strip at the top of the list while the bank is open: "Bank open", and Put all in bank
local function NewBankBar(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(BANKBAR_H)
	bar.label = Font(bar, "GameFontHighlightSmall")
	bar.label:SetPoint("LEFT", PAD, 0)
	bar.label:SetText(BANK_OPEN)
	bar.put = Skin.Chip(bar, true)
	bar.put:SetPoint("RIGHT", -PAD, 0)
	bar.put:SetChip(PUT_ALL)
	bar.put:SetAction(PUT_ALL_TIP, function()
		if ns.PutInBank() == 0 then
			print(ns.PREFIX .. NOTHING_TO_PUT)
		end
	end)
	Themes.Register(function()
		Ink(bar.label, "MUTED")
	end)
	return bar
end

local BUILD = { header = NewHeader, quest = NewQuest, item = NewItem, line = NewLine, bankbar = NewBankBar }

local pools = setmetatable({}, { __mode = "k" }) -- parent -> kind -> { pieces, used }

local function Pools(parent)
	local mine = pools[parent]
	if not mine then
		mine = {}
		for kind in pairs(BUILD) do
			mine[kind] = { used = 0 }
		end
		pools[parent] = mine
	end
	for _, pool in pairs(mine) do
		pool.used = 0
	end
	return mine
end

local function Acquire(pool, kind, parent, width)
	pool.used = pool.used + 1
	local piece = pool[pool.used]
	if not piece then
		piece = BUILD[kind](parent, width)
		pool[pool.used] = piece
	end
	piece:ClearAllPoints()
	piece:SetWidth(width)
	piece:Show()
	return piece
end

local function ReleaseRest(mine)
	for _, pool in pairs(mine) do
		for i = pool.used + 1, #pool do
			if GameTooltip:IsOwned(pool[i]) then -- a hidden row never hears the mouse leave
				GameTooltip:Hide()
			end
			pool[i].itemID = nil -- an item row forgets its item, so its bar starts fresh next time
			pool[i]:Hide()
		end
	end
end


--[[ Layout ]]--

-- takeIDs (itemID -> true): the zone's items in the bank, for its Take all button; nil for none
local function PlaceHeader(header, key, title, summary, mark, takeIDs)
	header.key = key -- our own frame: a field here taints nothing
	header.title:SetText(Plain(title))
	header.summary:SetText(summary)
	header.takeIDs = takeIDs
	header.summary:ClearAllPoints()
	if takeIDs then
		header.take:SetAction(TAKE_ALL_TIP, header.Take)
		header.take:Show()
		header.summary:SetPoint("RIGHT", header.take, "LEFT", -8, 0)
	else
		header.take:SetAction(nil)
		header.take:Hide()
		header.summary:SetPoint("RIGHT", -8, 0)
	end
	header.title:ClearAllPoints()
	if mark then
		SetChip(header.chip, mark, MARK_MIN)
		header.title:SetPoint("LEFT", INDENT, 0)
	else
		header.chip:Hide()
		header.title:SetPoint("LEFT", 22, 0)
	end
	header.title:SetPoint("RIGHT", header.summary, "LEFT", -10, 0)
	header:SetCollapsed(ns.db.collapsed[key] and true or false)
end

-- One item row. bankColumn reserves room on the right so counts line up down the section.
-- takeable: a quest's item, whose bank chip turns into a Take button while the bank is open.
local function PlaceItem(row, item, mark, bankColumn, takeable)
	local sameItem = row.itemID ~= nil and row.itemID == item.itemID -- a new count for the item it showed
	row.itemID = item.itemID
	if mark then
		SetChip(row.mark, mark, MARK_MIN)
	else
		row.mark:Hide()
	end

	if item.itemID then
		row.icon:SetTexture(ItemIcon(item.itemID))
		row.quality = nil
		local r, g, b = QualityColor(item.itemID)
		if r then
			row.quality = true
			row.border:SetVertexColor(r, g, b, 1)
		end
		row.icon:Show()
		row.border:Show()
	else -- an objective that names an item the player has never held: no icon to show
		row.icon:Hide()
		row.border:Hide()
	end

	if item.name then
		row.name:SetText(Plain(item.name))
		row.nameSlot = "TEXT"
	else
		row.name:SetText("Loading" .. ELLIPSIS)
		row.nameSlot = "MUTED"
	end

	local used = item.used and true or false
	local fade = used and USED_ALPHA or 1
	row.icon:SetDesaturated(used)
	row.icon:SetAlpha(fade)
	row.border:SetAlpha(fade)
	if used then
		row.nameSlot = "MUTED"
	end

	local right = -PAD
	row.bank:SetAction(nil)
	if (item.inBank or 0) > 0 then
		if takeable and ns.bankOpen and item.itemID then
			SetChip(row.bank, TAKE:format(item.inBank))
			row.bank:SetAction(TAKE_TIP, row.Take)
		else
			SetChip(row.bank, BANK:format(item.inBank))
		end
	elseif item.destroyed then
		SetChip(row.bank, DESTROYED)
	else
		row.bank:Hide()
	end
	right = right - bankColumn

	row.count:ClearAllPoints()
	row.count:SetPoint("RIGHT", row, "RIGHT", right, 0)
	row.countSlot = "TEXT"
	local nameRight = right - COUNT_W - 8
	if item.need then
		row.count:SetText(item.have .. "/" .. item.need)
		row.bar:ClearAllPoints()
		row.bar:SetPoint("RIGHT", row, "RIGHT", right - COUNT_W - 6, 0)
		row.bar:SetProgress(item.have, item.need, sameItem)
		row.bar:Show()
		nameRight = right - COUNT_W - 6 - BAR_W - 10
	elseif (item.inBags or 0) > 0 then
		row.count:SetText(item.inBags .. " in bags")
		row.bar:Hide()
	elseif (item.inBank or 0) > 0 then
		row.count:SetText("")
		row.bar:Hide()
	else
		row.count:SetText(used and USED or "none yet")
		row.countSlot = "MUTED"
		row.bar:Hide()
	end

	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row, "LEFT", item.itemID and TEXT_X or INDENT, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", nameRight, 0)
	if used then -- as long as the name, or as the room the name has when it is cut short
		local nameLeft = item.itemID and TEXT_X or INDENT
		local room = row:GetWidth() + nameRight - nameLeft
		row.strike:SetWidth(math.max(1, math.min(row.name:GetStringWidth(), room)))
		row.strike:Show()
	else
		row.strike:Hide()
	end
	row.Paint()

	-- a reused row under the cursor: its tooltip follows the item it now shows
	if GameTooltip:IsOwned(row) then
		if item.itemID then
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(item.itemID)
			GameTooltip:Show()
		else
			GameTooltip:Hide()
		end
	end
end

local function PlaceLine(line, text, slot, width, opts)
	line.slot = slot
	line.text:SetText(text)
	line.text:SetWidth(width)
	line.text:SetWordWrap(opts and opts.wrap or false)
	line.text:SetJustifyH(opts and opts.center and "CENTER" or "LEFT")
	if opts and opts.rule then
		line.text:SetWidth(line.text:GetStringWidth() + 1)
		line.rule:Show()
	else
		line.rule:Hide()
	end
	Ink(line.text, slot)
	local height = opts and opts.wrap and math.ceil(line.text:GetStringHeight()) or 14
	line:SetHeight(math.max(height, 1))
	return height
end

local function NeedsColumn(items)
	for _, item in ipairs(items) do
		if (item.inBank or 0) > 0 or item.destroyed then return BANK_W end
	end
	return 0
end

local function ZoneSummary(zone)
	return JoinFacts({
		Plural(zone.quests, "quest"),
		zone.needing > 0 and (zone.needing .. (zone.needing == 1 and " needs items" or " need items")) or "",
		zone.inBank > 0 and (zone.inBank .. " in bank") or "",
	})
end

-- The zone's quest items in the bank (itemID -> true), or nil when there are none
local function BankItems(zone)
	local ids, any = {}, false
	for _, quest in ipairs(zone.rows) do
		for _, item in ipairs(quest.items) do
			if item.itemID and (item.inBank or 0) > 0 then
				ids[item.itemID], any = true, true
			end
		end
	end
	return any and ids or nil
end

-- Draws the checklist into parent (a scroll child) and returns the height it takes
local function RenderChecklist(parent, width)
	local data = ns.ChecklistData()
	local mine = Pools(parent)
	local y = -4
	EndFade()
	local fadeKey, fadeIn = opened, false
	opened = nil

	local function Put(kind, x, w)
		local piece = Acquire(mine[kind], kind, parent, w or width)
		piece:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, y)
		if fadeIn then
			fading[#fading + 1] = piece
		end
		return piece
	end

	local function Line(text, slot, x, opts, gapAfter)
		local w = width - x - (opts and opts.center and x or PAD)
		local line = Put("line", x, w)
		local height = PlaceLine(line, text, slot, w, opts)
		y = y - height - (gapAfter or 0)
		return line
	end

	if ns.bankOpen then
		Put("bankbar")
		y = y - BANKBAR_H - 4
	end

	if #data.zones == 0 and #data.loose == 0 then
		y = y - 56
		Line(EMPTY, "MUTED", 40, { wrap = true, center = true }, 56)
		ReleaseRest(mine)
		return -y
	end

	for _, zone in ipairs(data.zones) do
		local header = Put("header")
		PlaceHeader(header, zone.key, zone.name, ZoneSummary(zone), nil, ns.bankOpen and BankItems(zone) or nil)
		y = y - HEADER_H - 4

		if not ns.db.collapsed[zone.key] then
			fadeIn = zone.key == fadeKey
			for i, quest in ipairs(zone.rows) do
				if i > 1 then
					y = y - QUEST_GAP - 1 -- room for the hairline over this quest
				end
				local row = Put("quest")
				row.rule:SetShown(i > 1)
				SetChip(row.number, Tag(quest.n), CHIP_MIN)
				row.title:SetText(Plain(quest.title))
				row.title:ClearAllPoints()
				row.title:SetPoint("LEFT", INDENT, 0)
				if quest.ready then
					row.ready:Show()
					row.title:SetPoint("RIGHT", row.ready, "LEFT", -8, 0)
				else
					row.ready:Hide()
					row.title:SetPoint("RIGHT", -PAD, 0)
				end
				y = y - QUEST_H

				if #quest.items == 0 then
					Line(NO_ITEMS, "MUTED", INDENT, nil, 2)
				end
				local column = NeedsColumn(quest.items)
				for _, item in ipairs(quest.items) do
					PlaceItem(Put("item"), item, nil, column, true)
					y = y - ITEM_H
					if item.missing and item.source then
						Line(Plain(item.source), "SOURCE", TEXT_X, nil, 2)
					end
				end
				y = y - QUEST_GAP
			end
			fadeIn = false
		end
		y = y - 8
	end

	if #data.loose > 0 then
		y = y - 6
		Line(LOOSE_LABEL, "MUTED", PAD, { rule = true }, 8)
		for _, group in ipairs(data.loose) do
			local mark = MARKS[group.kind] or WAITING
			local key = LOOSE .. group.kind
			PlaceHeader(Put("header"), key, mark.name, Plural(#group.items, "item"), mark.mark)
			y = y - HEADER_H - 4
			if not ns.db.collapsed[key] then
				fadeIn = key == fadeKey
				local column = NeedsColumn(group.items)
				for _, item in ipairs(group.items) do
					PlaceItem(Put("item"), item, mark.mark, column)
					y = y - ITEM_H
					if item.note then
						Line(Plain(item.note), "MUTED", TEXT_X, nil, 3)
					end
				end
				fadeIn = false
			end
			y = y - 8
		end
	end

	ReleaseRest(mine)
	StartFade()
	return -y + 2
end

ns.RenderChecklist = RenderChecklist
ns.ChecklistFader = fader -- for the tests
