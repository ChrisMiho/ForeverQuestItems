--[[
	Themed building blocks for the addon's windows: the window with its title
	bar, icon buttons, tick boxes, zone headers, progress bars, the theme picker,
	and the dark chip that marks and quest numbers sit on. Every piece paints
	itself from the current theme and repaints when the theme changes.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local Safe, Themes = ns.Safe, ns.Themes

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"
local CHEVRON = "Interface\\ChatFrame\\ChatFrameExpandArrow" -- points right; turned down when open
local CLOSE = "\195\151" -- multiplication sign
local TITLE_HEIGHT = 24
local HANDHOLD = 120 -- how much of a window's title bar always stays on screen

-- Pieces are built once and pooled by their windows, so each one's theme registration is permanent.

local FLAT = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }

local function Fill(texture, slot, alpha)
	local r, g, b = Themes.RGB(slot)
	texture:SetColorTexture(r, g, b, alpha or 1)
end

local Ink = Themes.Ink -- text color, and a drop shadow only for light ink

local function Tint(texture, slot, alpha)
	local r, g, b = Themes.RGB(slot)
	texture:SetVertexColor(r, g, b, alpha or 1)
end

local function FlatBackdrop(frame, bgSlot, edgeSlot, bgAlpha)
	frame:SetBackdrop(FLAT)
	local r, g, b = Themes.RGB(bgSlot)
	frame:SetBackdropColor(r, g, b, bgAlpha or 1)
	r, g, b = Themes.RGB(edgeSlot)
	frame:SetBackdropBorderColor(r, g, b, 1)
end

-- a soft top-to-bottom shade, so flat themes don't look like a single painted block
local function Shade(texture, alpha)
	texture:SetColorTexture(1, 1, 1, 1)
	if texture.SetGradient and CreateColor then
		local ok = pcall(texture.SetGradient, texture, "VERTICAL", CreateColor(0, 0, 0, alpha), CreateColor(0, 0, 0, 0))
		if ok then return end
	end
	texture:SetColorTexture(0, 0, 0, alpha / 2)
end

local function Font(parent, template, layer)
	return parent:CreateFontString(nil, layer or "OVERLAY", template)
end

local function Tooltip(owner, text)
	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
	GameTooltip:SetText(text)
	GameTooltip:Show()
end

local function HideTooltip()
	GameTooltip:Hide()
end


--[[ Window ]]--

-- A movable window in the theme's background, border and title bar. frame.body is the area
-- under the title bar. Escape closes it. It starts hidden. Set frame.onMoved to hear about drags.
local function Window(name, title, width, height)
	local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
	frame:SetSize(width, height)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	-- Only a handhold must stay on screen: the middle of the title bar. With the whole window
	-- clamped, a drag stops dead at the screen's edge while the cursor goes on, and a tall window
	-- hits the top and bottom almost at once. Refit after a resize and before every drag: insets
	-- left from a taller size make the game pin the window to the top of the screen on the drag.
	function frame.fitClamp()
		if not frame.SetClampRectInsets then return end
		local w, h = frame:GetWidth() or width, frame:GetHeight() or height
		local side = math.max(0, (w - HANDHOLD) / 2)
		frame:SetClampRectInsets(side, -side, 0, math.max(0, h - TITLE_HEIGHT))
	end
	frame.fitClamp()
	frame:EnableMouse(true)
	tinsert(UISpecialFrames, name)
	-- Never register with the client's RegisterGameMenuEscHandler: an addon's entry taints the
	-- list of Escape handlers, and the game then blocks its own SpellStopCasting on every press.

	-- under the theme's art: its average color, so the text is readable before the art loads
	local base = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	local art = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
	local shade = frame:CreateTexture(nil, "BACKGROUND", nil, 2)

	local bar = CreateFrame("Frame", nil, frame)
	bar:SetHeight(TITLE_HEIGHT)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", Safe("window drag", function()
		frame.fitClamp()
		frame:StartMoving()
	end))
	bar:SetScript("OnDragStop", Safe("window drag", function()
		frame:StopMovingOrSizing()
		if frame.onMoved then frame.onMoved(frame) end
	end))
	local barBg = bar:CreateTexture(nil, "BACKGROUND")
	barBg:SetAllPoints()
	local barLine = bar:CreateTexture(nil, "BORDER")
	barLine:SetPoint("BOTTOMLEFT")
	barLine:SetPoint("BOTTOMRIGHT")
	barLine:SetHeight(1)

	local close = CreateFrame("Button", nil, bar)
	close:SetSize(TITLE_HEIGHT - 4, TITLE_HEIGHT - 4)
	close:SetPoint("RIGHT", -4, 0)
	local cross = Font(close, "GameFontNormalLarge")
	cross:SetPoint("CENTER", 0, 1)
	cross:SetText(CLOSE)
	local closeHover = false
	close:SetScript("OnClick", Safe("window close", function() frame:Hide() end))
	close:SetScript("OnEnter", Safe("window close", function()
		closeHover = true
		Ink(cross, "ACCENT")
	end))
	close:SetScript("OnLeave", Safe("window close", function()
		closeHover = false
		Ink(cross, "TITLE", 0.8)
	end))

	local text = Font(bar, "GameFontNormal")
	text:SetPoint("LEFT", 10, 0)
	text:SetPoint("RIGHT", close, "LEFT", -6, 0)
	text:SetJustifyH("LEFT")
	text:SetText(title)

	local body = CreateFrame("Frame", nil, frame)

	Themes.Register(function(theme)
		local tex = theme.textures or {}
		local inset = tex.inset or 1
		frame:SetBackdrop({
			bgFile = tex.bg, tile = tex.bg ~= nil, tileSize = 32,
			edgeFile = tex.border or WHITE, edgeSize = tex.edgeSize or 1, tileEdge = tex.border ~= nil,
			insets = { left = inset, right = inset, top = inset, bottom = inset },
		})
		frame:SetBackdropColor(1, 1, 1, tex.bg and 1 or 0)
		if tex.rawBorder then
			frame:SetBackdropBorderColor(1, 1, 1, 1)
		else
			local r, g, b = Themes.RGB("BORDER")
			frame:SetBackdropBorderColor(r, g, b, 1)
		end

		for _, texture in ipairs({ base, art, shade }) do
			texture:ClearAllPoints()
			texture:SetPoint("TOPLEFT", inset, -inset)
			texture:SetPoint("BOTTOMRIGHT", -inset, inset)
		end
		Fill(base, "BG")
		if tex.atlas then
			art:SetAtlas(tex.atlas)
			art:SetVertexColor(1, 1, 1, 1)
			art:Show()
		else
			art:Hide()
		end
		if tex.atlas or tex.bg then
			shade:Hide()
		else
			Shade(shade, 0.35)
			shade:Show()
		end

		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", inset, -inset)
		bar:SetPoint("TOPRIGHT", -inset, -inset)
		Fill(barBg, "TITLE_BG", tex.bg and 0.85 or 1)
		Fill(barLine, "DIVIDER")
		Ink(text, "TITLE")
		Ink(cross, closeHover and "ACCENT" or "TITLE", closeHover and 1 or 0.8)

		body:ClearAllPoints()
		body:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
		body:SetPoint("BOTTOMRIGHT", -inset, inset)
	end)

	frame.titleBar, frame.title, frame.closeButton, frame.body = bar, text, close, body
	frame:Hide()
	return frame
end


--[[ Buttons and tick boxes ]]--

-- A small square icon button with a tooltip. Its icon is drawn in the title color, or in
-- the accent color while active (the page it opens is showing).
local function IconButton(parent, texture, tooltipText, onClick)
	local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
	button:SetSize(TITLE_HEIGHT - 4, TITLE_HEIGHT - 4)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 3, -3)
	icon:SetPoint("BOTTOMRIGHT", -3, 3)
	if type(texture) ~= "string" or texture:find("[\\/]") then -- a path or a file ID, else an atlas
		icon:SetTexture(texture)
	else
		icon:SetAtlas(texture)
	end
	icon:SetDesaturated(true) -- one-color icons, in the theme's colors

	local active, hover = false, false
	local function Paint()
		if active or hover then
			FlatBackdrop(button, "BUTTON_BG", active and "ACCENT" or "BUTTON_EDGE", 0.9)
		else
			button:SetBackdrop(nil)
		end
		Tint(icon, active and "ACCENT" or "TITLE", (active or hover) and 1 or 0.8)
	end

	button:SetScript("OnClick", Safe("button", function(self, ...) onClick(self, ...) end))
	button:SetScript("OnEnter", Safe("button", function(self)
		hover = true
		Paint()
		Tooltip(self, tooltipText)
	end))
	button:SetScript("OnLeave", Safe("button", function()
		hover = false
		Paint()
		HideTooltip()
	end))

	function button.SetActive(_, on)
		active = on and true or false
		Paint()
	end

	Themes.Register(Paint)
	return button
end

-- A themed tick box with a caption and a one-line note under it. onClick(self, checked).
local function Check(parent, label, note, onClick)
	local check = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
	check:SetSize(16, 16)
	-- the tick, and a faded one for a grayed-out box (a disabled box hides the normal tick)
	local function Tick()
		local tick = check:CreateTexture(nil, "ARTWORK")
		tick:SetPoint("TOPLEFT", -3, 3)
		tick:SetPoint("BOTTOMRIGHT", 3, -3)
		tick:SetTexture(CHECK)
		tick:SetDesaturated(true)
		return tick
	end
	local mark, dimMark = Tick(), Tick()
	check:SetCheckedTexture(mark)
	check:SetDisabledCheckedTexture(dimMark)

	local caption = Font(check, "GameFontHighlight")
	caption:SetPoint("LEFT", check, "RIGHT", 8, 0)
	caption:SetJustifyH("LEFT")
	caption:SetText(label)
	local hint = Font(check, "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -2)
	hint:SetJustifyH("LEFT")
	hint:SetText(note or "")
	check:SetHitRectInsets(0, -(caption:GetStringWidth() + 12), 0, 0) -- the caption ticks it too

	local enabled = true
	local function Paint()
		FlatBackdrop(check, "BUTTON_BG", enabled and "BUTTON_EDGE" or "DIVIDER")
		Tint(mark, "TEXT")
		Tint(dimMark, "TEXT", 0.4)
		Ink(caption, enabled and "TEXT" or "MUTED", enabled and 1 or 0.55)
		Ink(hint, "MUTED", enabled and 1 or 0.55)
	end

	check:SetScript("OnClick", Safe("tick box", function(self)
		onClick(self, self:GetChecked() and true or false)
	end))
	check:SetScript("OnEnter", Safe("tick box", function(self)
		if enabled then
			local r, g, b = Themes.RGB("ACCENT")
			self:SetBackdropBorderColor(r, g, b, 1)
		end
	end))
	check:SetScript("OnLeave", Safe("tick box", Paint))

	local baseSetEnabled = check.SetEnabled
	function check:SetEnabled(on)
		enabled = on and true or false
		baseSetEnabled(self, enabled)
		Paint()
	end
	function check:Enable() self:SetEnabled(true) end
	function check:Disable() self:SetEnabled(false) end

	check.caption, check.note = caption, hint
	Themes.Register(Paint)
	return check
end

--[[ Chips, bars, headers, the theme picker ]]--

-- The dark chip that marks, quest numbers and the bank and ready tags sit on. It is the same
-- in every theme, so their fixed colors read the same everywhere. Pass colored text.
-- Rounded: the tooltip's background and its round-cornered edge, drawn small.
local CHIP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8,
	insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

-- A clickable chip (clickable set) is a button: SetAction(tooltipText, onClick) makes it one,
-- with an accent edge on hover; SetAction(nil) makes it a plain chip again that ignores the mouse.
local function Chip(parent, clickable)
	local chip = CreateFrame(clickable and "Button" or "Frame", nil, parent, "BackdropTemplate")
	chip:SetBackdrop(CHIP)
	chip:SetBackdropColor(0, 0, 0, 0.8)
	chip:SetBackdropBorderColor(1, 1, 1, 0.15)
	chip:SetHeight(16)
	local text = Font(chip, "GameFontHighlightSmall")
	text:SetPoint("CENTER", 0, 0)

	function chip:SetChip(value)
		text:SetText(value)
		self:SetWidth(math.floor(text:GetStringWidth() + 0.5) + 8)
	end

	if clickable then
		local tip, action
		local function Edge(hover)
			if hover and action then
				local r, g, b = Themes.RGB("ACCENT")
				chip:SetBackdropBorderColor(r, g, b, 1)
			else
				chip:SetBackdropBorderColor(1, 1, 1, action and 0.45 or 0.15)
			end
		end
		chip:SetScript("OnClick", Safe("chip", function(self)
			if action then action(self) end
		end))
		chip:SetScript("OnEnter", Safe("chip", function(self)
			Edge(true)
			if tip then Tooltip(self, tip) end
		end))
		chip:SetScript("OnLeave", Safe("chip", function(self)
			Edge(false)
			if GameTooltip:IsOwned(self) then HideTooltip() end
		end))
		function chip.SetAction(_, tooltipText, onClick)
			tip, action = tooltipText, onClick
			chip:EnableMouse(onClick ~= nil)
			Edge(false)
		end
		chip:SetAction(nil)
	end

	chip.text = text
	return chip
end

-- A thin progress bar: the done color once it is full. SetProgress(have, need, slide) with slide
-- set glides the fill from where it stands to the new count; without it the fill jumps there.
local BAR_SLIDE = 0.3

local function Bar(parent, width, height)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(width, height)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	local fill = bar:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT")
	fill:SetPoint("BOTTOMLEFT")

	local part = 0 -- how full the bar is drawn, 0 to 1
	local from, to, time = 0, 0, 0
	local function Paint()
		Fill(track, "BAR_TRACK")
		local done = part >= 1
		if part <= 0 then
			fill:Hide()
		else
			local full = bar:GetWidth() -- read now: the bar may have been resized since it was built
			if not full or full <= 0 then full = width end
			fill:SetWidth(math.max(1, full * part))
			Fill(fill, done and "BAR_DONE" or "BAR_FILL")
			fill:Show()
		end
	end

	local Step = Safe("bar", function(self, elapsed)
		time = time + (tonumber(elapsed) or BAR_SLIDE)
		local t = math.min(time / BAR_SLIDE, 1)
		part = from + (to - from) * (1 - (1 - t) ^ 3)
		if t >= 1 then
			part = to
			self:SetScript("OnUpdate", nil)
		end
		Paint()
	end)

	function bar:SetProgress(h, n, slide)
		local have, need = tonumber(h) or 0, tonumber(n) or 0
		local target = (need <= 0 or have >= need) and 1 or math.max(have, 0) / need
		if slide and target ~= part then
			from, to, time = part, target, 0
			self:SetScript("OnUpdate", Step)
		else
			part, to = target, target
			self:SetScript("OnUpdate", nil)
			Paint()
		end
	end

	Themes.Register(Paint)
	return bar
end

-- A zone header: a band with a chevron, the title on the left and a summary on the right
local function Header(parent, width)
	local header = CreateFrame("Button", nil, parent)
	header:SetSize(width, 20)
	local band = header:CreateTexture(nil, "BACKGROUND")
	band:SetAllPoints()
	local chevron = header:CreateTexture(nil, "ARTWORK")
	chevron:SetSize(12, 12)
	chevron:SetPoint("LEFT", 5, 0)
	chevron:SetTexture(CHEVRON)
	local title = Font(header, "GameFontNormal")
	title:SetPoint("LEFT", chevron, "RIGHT", 5, 0)
	title:SetJustifyH("LEFT")
	local summary = Font(header, "GameFontHighlightSmall")
	summary:SetPoint("RIGHT", -8, 0)
	summary:SetJustifyH("RIGHT")
	title:SetPoint("RIGHT", summary, "LEFT", -8, 0)

	local hover = false
	local function Paint()
		Fill(band, hover and "ROW_HOVER" or "HEADER_BG", 0.95)
		local slot = hover and "TEXT" or "HEADER_TEXT"
		Ink(title, slot)
		Ink(summary, slot, 0.85)
		Tint(chevron, slot)
	end

	header:SetScript("OnEnter", Safe("header", function() hover = true; Paint() end))
	header:SetScript("OnLeave", Safe("header", function() hover = false; Paint() end))

	function header.SetCollapsed(_, collapsed)
		chevron:SetRotation(collapsed and 0 or -math.pi / 2)
	end

	header.title, header.summary = title, summary
	header:SetCollapsed(false)
	Themes.Register(Paint)
	return header
end

-- A theme's sample: a small square in its background, header and accent colors, stacked as bands.
-- Its edge is a hairline in the theme's own border color; SetTheme repaints it for another theme.
local function Sample(parent, size)
	local sample = parent:CreateTexture(nil, "ARTWORK") -- the edge; the bands sit 1px inside it
	sample:SetSize(size, size)
	local bands = {}
	local split = { { "BG", 0, 0.55 }, { "HEADER_BG", 0.55, 0.78 }, { "ACCENT", 0.78, 1 } }
	for i, part in ipairs(split) do
		local band = parent:CreateTexture(nil, "ARTWORK", nil, 1)
		local inner = size - 2
		band:SetPoint("TOPLEFT", sample, "TOPLEFT", 1, -1 - math.floor(inner * part[2] + 0.5))
		band:SetPoint("BOTTOMRIGHT", sample, "TOPRIGHT", -1, -1 - math.floor(inner * part[3] + 0.5))
		bands[i] = { band, part[1] }
	end
	function sample.SetTheme(_, theme)
		local r, g, b = Themes.ToRGB(theme.colors.BORDER)
		sample:SetColorTexture(r, g, b, 1)
		for _, entry in ipairs(bands) do
			r, g, b = Themes.ToRGB(theme.colors[entry[2]])
			entry[1]:SetColorTexture(r, g, b, 1)
		end
	end
	return sample
end

local PICKER_HEIGHT, PICK_ROW = 26, 22

-- The theme picker: one button showing the theme in use (its sample, its name, an arrow), which
-- drops a list of every theme over what is under it. onPick(themeID) is called with the choice.
-- The list hangs from UIParent: inside the settings page it would be clipped by the page's scroll.
local function ThemePicker(parent, width, onPick)
	local picker = CreateFrame("Button", nil, parent, "BackdropTemplate")
	picker:SetSize(width, PICKER_HEIGHT)
	local sample = Sample(picker, 16)
	sample:SetPoint("LEFT", 6, 0)
	local name = Font(picker, "GameFontHighlight")
	name:SetPoint("LEFT", sample, "RIGHT", 8, 0)
	local arrow = picker:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -7, 0)
	arrow:SetTexture(CHEVRON)

	local list = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	list:SetFrameStrata("DIALOG") -- above the window, which is HIGH
	list:SetToplevel(true)
	list:EnableMouse(true)
	list:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -2)
	list:SetWidth(width)
	list:SetHeight(#Themes.LIST * PICK_ROW + 6)
	list:Hide()

	local hover = false
	local function Paint()
		local theme = Themes.Current()
		local open = list:IsShown()
		FlatBackdrop(picker, "BUTTON_BG", (hover or open) and "ACCENT" or "BUTTON_EDGE")
		sample:SetTheme(theme)
		name:SetText(theme.name)
		Ink(name, "TEXT")
		Tint(arrow, (hover or open) and "ACCENT" or "MUTED")
		arrow:SetRotation(open and math.pi / 2 or -math.pi / 2) -- down when shut, up when open
	end

	local rows = {}
	for i, theme in ipairs(Themes.LIST) do
		local row = CreateFrame("Button", nil, list)
		row:SetHeight(PICK_ROW)
		row:SetPoint("TOPLEFT", 3, -3 - (i - 1) * PICK_ROW)
		row:SetPoint("TOPRIGHT", -3, -3 - (i - 1) * PICK_ROW)
		local glow = row:CreateTexture(nil, "BACKGROUND")
		glow:SetAllPoints()
		glow:Hide()
		local rowSample = Sample(row, 14)
		rowSample:SetPoint("LEFT", 5, 0)
		rowSample:SetTheme(theme) -- each row always shows its own theme
		local label = Font(row, "GameFontHighlightSmall")
		label:SetPoint("LEFT", rowSample, "RIGHT", 8, 0)
		label:SetText(theme.name)
		local tick = row:CreateTexture(nil, "ARTWORK")
		tick:SetSize(14, 14)
		tick:SetPoint("RIGHT", -5, 0)
		tick:SetTexture(CHECK)

		local rowHover = false
		local function PaintRow()
			local current = Themes.Current().id == theme.id
			Fill(glow, "ROW_HOVER")
			glow:SetShown(rowHover)
			Ink(label, (current or rowHover) and "TEXT" or "MUTED")
			Tint(tick, "ACCENT")
			tick:SetShown(current)
		end
		row:SetScript("OnEnter", Safe("theme swatch", function() rowHover = true; PaintRow() end))
		row:SetScript("OnLeave", Safe("theme swatch", function() rowHover = false; PaintRow() end))
		row:SetScript("OnClick", Safe("theme swatch", function()
			list:Hide()
			onPick(theme.id)
		end))
		row.label = label -- our own frame: a field here taints nothing
		rows[i] = PaintRow
	end

	local function PaintList()
		FlatBackdrop(list, "DRAWER_BG", "ACCENT")
		for _, paintRow in ipairs(rows) do
			paintRow()
		end
	end

	picker:SetScript("OnClick", Safe("theme swatch", function()
		list:SetShown(not list:IsShown())
	end))
	picker:SetScript("OnEnter", Safe("theme swatch", function() hover = true; Paint() end))
	picker:SetScript("OnLeave", Safe("theme swatch", function() hover = false; Paint() end))
	-- the list never outlives its button: closing the page, the drawer or the window shuts it
	picker:SetScript("OnHide", Safe("theme swatch", function() list:Hide() end))
	-- a click anywhere else shuts it, like the game's own dropdowns (where the client has the event)
	local hearsClicks = pcall(list.RegisterEvent, list, "GLOBAL_MOUSE_DOWN")
	if hearsClicks then
		list:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	end
	list:SetScript("OnEvent", Safe("theme swatch", function(self)
		if not (self:IsMouseOver() or picker:IsMouseOver()) then
			self:Hide()
		end
	end))
	list:SetScript("OnShow", Safe("theme swatch", function(self)
		if hearsClicks then self:RegisterEvent("GLOBAL_MOUSE_DOWN") end
		PaintList()
		Paint()
	end))
	list:SetScript("OnHide", Safe("theme swatch", function(self)
		if hearsClicks then self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
		Paint()
	end))

	Themes.Register(function()
		Paint()
		PaintList()
	end)
	picker.list = list
	return picker
end

-- A dropdown for a setting with a few named values, built to look like the theme picker: one
-- button showing the value in use and an arrow, which drops the list of every value over what is
-- under it. onPick(index) is called with the choice; SetValue(index) shows which one is in use.
local function Dropdown(parent, width, labels, onPick)
	local picker = CreateFrame("Button", nil, parent, "BackdropTemplate")
	picker:SetSize(width, PICKER_HEIGHT)
	local name = Font(picker, "GameFontHighlight")
	name:SetPoint("LEFT", 8, 0)
	local arrow = picker:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -7, 0)
	arrow:SetTexture(CHEVRON)

	local list = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	list:SetFrameStrata("DIALOG") -- above the window, which is HIGH
	list:SetToplevel(true)
	list:EnableMouse(true)
	list:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -2)
	list:SetWidth(width)
	list:SetHeight(#labels * PICK_ROW + 6)
	list:Hide()

	local value = 1
	local hover = false
	local function Paint()
		local open = list:IsShown()
		FlatBackdrop(picker, "BUTTON_BG", (hover or open) and "ACCENT" or "BUTTON_EDGE")
		name:SetText(labels[value])
		Ink(name, "TEXT")
		Tint(arrow, (hover or open) and "ACCENT" or "MUTED")
		arrow:SetRotation(open and math.pi / 2 or -math.pi / 2) -- down when shut, up when open
	end

	local rows = {}
	for i, text in ipairs(labels) do
		local row = CreateFrame("Button", nil, list)
		row:SetHeight(PICK_ROW)
		row:SetPoint("TOPLEFT", 3, -3 - (i - 1) * PICK_ROW)
		row:SetPoint("TOPRIGHT", -3, -3 - (i - 1) * PICK_ROW)
		local glow = row:CreateTexture(nil, "BACKGROUND")
		glow:SetAllPoints()
		glow:Hide()
		local label = Font(row, "GameFontHighlightSmall")
		label:SetPoint("LEFT", 5, 0)
		label:SetText(text)
		local tick = row:CreateTexture(nil, "ARTWORK")
		tick:SetSize(14, 14)
		tick:SetPoint("RIGHT", -5, 0)
		tick:SetTexture(CHECK)

		local rowHover = false
		local function PaintRow()
			local current = value == i
			Fill(glow, "ROW_HOVER")
			glow:SetShown(rowHover)
			Ink(label, (current or rowHover) and "TEXT" or "MUTED")
			Tint(tick, "ACCENT")
			tick:SetShown(current)
		end
		row:SetScript("OnEnter", Safe("dropdown", function() rowHover = true; PaintRow() end))
		row:SetScript("OnLeave", Safe("dropdown", function() rowHover = false; PaintRow() end))
		row:SetScript("OnClick", Safe("dropdown", function()
			list:Hide()
			onPick(i)
		end))
		row.label = label -- our own frame: a field here taints nothing
		rows[i] = PaintRow
	end

	local function PaintList()
		FlatBackdrop(list, "DRAWER_BG", "ACCENT")
		for _, paintRow in ipairs(rows) do
			paintRow()
		end
	end

	picker:SetScript("OnClick", Safe("dropdown", function()
		list:SetShown(not list:IsShown())
	end))
	picker:SetScript("OnEnter", Safe("dropdown", function() hover = true; Paint() end))
	picker:SetScript("OnLeave", Safe("dropdown", function() hover = false; Paint() end))
	-- the list never outlives its button: closing the page, the drawer or the window shuts it
	picker:SetScript("OnHide", Safe("dropdown", function() list:Hide() end))
	-- a click anywhere else shuts it, like the game's own dropdowns (where the client has the event)
	local hearsClicks = pcall(list.RegisterEvent, list, "GLOBAL_MOUSE_DOWN")
	if hearsClicks then
		list:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	end
	list:SetScript("OnEvent", Safe("dropdown", function(self)
		if not (self:IsMouseOver() or picker:IsMouseOver()) then
			self:Hide()
		end
	end))
	list:SetScript("OnShow", Safe("dropdown", function(self)
		if hearsClicks then self:RegisterEvent("GLOBAL_MOUSE_DOWN") end
		PaintList()
		Paint()
	end))
	list:SetScript("OnHide", Safe("dropdown", function(self)
		if hearsClicks then self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
		Paint()
	end))

	function picker.SetValue(_, index)
		value = labels[index] and index or 1
		Paint()
		PaintList()
	end

	Themes.Register(function()
		Paint()
		PaintList()
	end)
	picker.menu, picker.value = list, name
	return picker
end

-- A themed button with a centered label. onClick(self). Set button.onLeave to hear the mouse leave.
local function TextButton(parent, width, label, onClick)
	local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
	button:SetSize(width, PICKER_HEIGHT)
	local text = Font(button, "GameFontHighlight")
	text:SetPoint("CENTER")
	text:SetText(label)

	local hover = false
	local function Paint()
		FlatBackdrop(button, "BUTTON_BG", hover and "ACCENT" or "BUTTON_EDGE")
		Ink(text, "TEXT")
	end

	button:SetScript("OnClick", Safe("text button", function(self) onClick(self) end))
	button:SetScript("OnEnter", Safe("text button", function()
		hover = true
		Paint()
	end))
	button:SetScript("OnLeave", Safe("text button", function(self)
		hover = false
		Paint()
		if self.onLeave then self.onLeave() end
	end))

	function button.SetLabel(_, value)
		text:SetText(value)
	end

	button.label = text
	Themes.Register(Paint)
	return button
end

ns.Skin = {
	TITLE_HEIGHT = TITLE_HEIGHT,
	Window = Window,
	IconButton = IconButton,
	Check = Check,
	TextButton = TextButton,
	Dropdown = Dropdown,
	Chip = Chip,
	Bar = Bar,
	Header = Header,
	ThemePicker = ThemePicker,
	PICKER_HEIGHT = PICKER_HEIGHT,
}
