--[[
	The window themes: each one's named color slots and game textures, which
	theme is in use (db.opts.theme), and the repaint list that every themed
	frame joins. Themes color the windows only: the marks and quest numbers
	keep their own colors and never read a slot.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local Safe = ns.Safe

local DEFAULT = "parchment"

local SLOTS = {
	"BG", "BORDER", "TITLE_BG", "TITLE", "TEXT", "MUTED", "HEADER_BG", "HEADER_TEXT", "ROW_HOVER",
	"DIVIDER", "BAR_TRACK", "BAR_FILL", "BAR_DONE", "SOURCE", "DRAWER_BG", "BUTTON_BG", "BUTTON_EDGE", "ACCENT",
}

-- textures, all optional:
--   atlas      an atlas stretched over the window's inside (drawn instead of `bg`)
--   bg         a file tiled over the window's inside
--   border     an edge file; edgeSize is its size, inset how far the inside starts from the window's edge
--   rawBorder  draw the edge in its own colors instead of tinting it with BORDER
-- For a textured theme, BG is the texture's rough average color: the contrast test reads it,
-- and it is painted under the texture so text stays readable while the art loads.
local LIST = {
	{
		id = "parchment",
		name = "Parchment",
		colors = {
			BG = "d2bc90", BORDER = "6b4a24", TITLE_BG = "3a2612", TITLE = "ffd36a", TEXT = "2a1a0a",
			MUTED = "5e4a32", HEADER_BG = "6b4a26", HEADER_TEXT = "ffe4a8", ROW_HOVER = "bfa572",
			DIVIDER = "9c8058", BAR_TRACK = "a48c64", BAR_FILL = "8a561a", BAR_DONE = "3c7a1c",
			SOURCE = "1c3c8a", DRAWER_BG = "cab384", BUTTON_BG = "e4d4ae", BUTTON_EDGE = "7a5a30",
			ACCENT = "e8a83c",
		},
		textures = { -- the quest log's paper, in a tooltip-style edge tinted brown
			atlas = "QuestBG-Parchment",
			border = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16, inset = 4,
		},
	},
	{
		id = "stone",
		name = "Stone",
		colors = {
			BG = "2a2826", BORDER = "c9a24a", TITLE_BG = "141210", TITLE = "ffd100", TEXT = "ece4d4",
			MUTED = "a39a8a", HEADER_BG = "3a332a", HEADER_TEXT = "ffd36b", ROW_HOVER = "3d372e",
			DIVIDER = "5a4f3c", BAR_TRACK = "141210", BAR_FILL = "c9a24a", BAR_DONE = "5fc24a",
			SOURCE = "7fb8ff", DRAWER_BG = "201e1c", BUTTON_BG = "1a1816", BUTTON_EDGE = "8a7440",
			ACCENT = "ffd100",
		},
		textures = { -- the game's dialog boxes: dark stone, gold trim
			bg = "Interface\\DialogFrame\\UI-DialogBox-Background",
			border = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 32, inset = 11,
			rawBorder = true,
		},
	},
	{
		id = "night",
		name = "Night",
		colors = { -- one hue family: violet-black ink, dusky muted bars, moonlight text, lavender only as accent
			BG = "13111f", BORDER = "4a4270", TITLE_BG = "0b0a14", TITLE = "e6e1ff", TEXT = "dcd8ea",
			MUTED = "8e88a8", HEADER_BG = "262040", HEADER_TEXT = "d8ccff", ROW_HOVER = "221d38",
			DIVIDER = "2e2848", BAR_TRACK = "0a0912", BAR_FILL = "9c88e8", BAR_DONE = "7fd6a8",
			SOURCE = "9fb4ff", DRAWER_BG = "100e1a", BUTTON_BG = "1b1830", BUTTON_EDGE = "4a4270",
			ACCENT = "b9a4ff",
		},
	},
	{
		id = "horde",
		name = "Horde",
		colors = { -- dark iron, blood red, bone-white text
			BG = "1a1514", BORDER = "7a1a14", TITLE_BG = "3a0d0a", TITLE = "f2e6cf", TEXT = "ece2cc",
			MUTED = "a39484", HEADER_BG = "5a1410", HEADER_TEXT = "f4e3c4", ROW_HOVER = "3a1e1a",
			DIVIDER = "4a2a24", BAR_TRACK = "0e0b0a", BAR_FILL = "c0281e", BAR_DONE = "6fcf4a",
			SOURCE = "8fb4e8", DRAWER_BG = "141010", BUTTON_BG = "241a18", BUTTON_EDGE = "6e2a20",
			ACCENT = "ff4a36",
		},
	},
	{
		id = "alliance",
		name = "Alliance",
		colors = { -- navy, gold headings and accents
			BG = "0e1a33", BORDER = "b8902e", TITLE_BG = "0a1428", TITLE = "ffd56a", TEXT = "e8ecf5",
			MUTED = "98a6c4", HEADER_BG = "1b2d55", HEADER_TEXT = "ffd56a", ROW_HOVER = "1f3462",
			DIVIDER = "2c4170", BAR_TRACK = "081226", BAR_FILL = "d4a83a", BAR_DONE = "6fcf6a",
			SOURCE = "8cc4ff", DRAWER_BG = "0b1630", BUTTON_BG = "13234a", BUTTON_EDGE = "8a6d2a",
			ACCENT = "ffd56a",
		},
	},
}

local BY_ID = {}
for _, theme in ipairs(LIST) do
	BY_ID[theme.id] = theme
end

local painters = {} -- repaint functions, each already wrapped in Safe

-- the theme in use; an unknown or missing saved id is the default
local function Current()
	local id = ns.db and ns.db.opts and ns.db.opts.theme
	return BY_ID[id] or BY_ID[DEFAULT]
end

local function Hex(slot)
	local colors = Current().colors
	return colors[slot] or colors.TEXT
end

local function ToRGB(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local function RGB(slot)
	return ToRGB(Hex(slot))
end

-- Colors a font string from a slot. The game fonts draw a black drop shadow, which smudges dark
-- ink on a light background (Parchment's paper, its row hover): dark ink is drawn without one,
-- light ink keeps the usual shadow. Call it from a painter, so the shadow follows the theme.
local function Ink(fontString, slot, alpha)
	local r, g, b = RGB(slot)
	fontString:SetTextColor(r, g, b, alpha or 1)
	if 0.299 * r + 0.587 * g + 0.114 * b < 0.5 then
		fontString:SetShadowOffset(0, 0)
	else
		fontString:SetShadowColor(0, 0, 0, 1)
		fontString:SetShadowOffset(1, -1)
	end
end

-- fn(theme) runs now and again on every theme change
local function Register(fn)
	local safe = Safe("theme", fn)
	painters[#painters + 1] = safe
	safe(Current())
end

local function Set(id)
	if ns.db and ns.db.opts then
		ns.db.opts.theme = BY_ID[id] and id or DEFAULT
	end
	local theme = Current()
	for _, paint in ipairs(painters) do
		paint(theme)
	end
end

ns.Themes = {
	DEFAULT = DEFAULT,
	SLOTS = SLOTS,
	LIST = LIST,
	Current = Current,
	Set = Set,
	Hex = Hex,
	RGB = RGB,
	ToRGB = ToRGB,
	Ink = Ink,
	Register = Register,
}
