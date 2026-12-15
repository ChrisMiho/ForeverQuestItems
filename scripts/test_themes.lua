local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
env.fire("ADDON_LOADED", "WhyDoIHaveThisItem")

local Themes, Skin = ns.Themes, ns.Skin

-- WCAG relative luminance and contrast ratio of two "rrggbb" colors
local function Luminance(hex)
	local sum = 0
	for i, weight in ipairs({ 0.2126, 0.7152, 0.0722 }) do
		local c = tonumber(hex:sub(i * 2 - 1, i * 2), 16) / 255
		c = c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
		sum = sum + weight * c
	end
	return sum
end

local function Contrast(a, b)
	local la, lb = Luminance(a), Luminance(b)
	if la < lb then la, lb = lb, la end
	return (la + 0.05) / (lb + 0.05)
end

-- every theme has every slot
local allSlots = true
for _, theme in ipairs(Themes.LIST) do
	for _, slot in ipairs(Themes.SLOTS) do
		local value = theme.colors[slot]
		if type(value) ~= "string" or not value:find("^%x%x%x%x%x%x$") then
			allSlots = false
			env.realprint("  " .. theme.id .. " is missing " .. slot)
		end
	end
end
env.ok("every theme has every slot", allSlots and #Themes.SLOTS == 18)

-- five themes in order
local ids, names = {}, {}
for _, theme in ipairs(Themes.LIST) do
	ids[#ids + 1], names[#names + 1] = theme.id, theme.name
end
env.ok("five themes in order", table.concat(ids, ",") == "parchment,stone,night,horde,alliance"
	and table.concat(names, ",") == "Parchment,Stone,Night,Horde,Alliance")

-- text contrast: body text 4.5, everything else 3
local PAIRS = {
	{ "TEXT", "BG", 4.5 }, { "TEXT", "DRAWER_BG", 4.5 }, { "TEXT", "ROW_HOVER", 4.5 },
	{ "MUTED", "BG", 3 }, { "MUTED", "DRAWER_BG", 3 }, { "SOURCE", "BG", 3 },
	{ "HEADER_TEXT", "HEADER_BG", 3 }, { "TITLE", "TITLE_BG", 3 }, { "ACCENT", "TITLE_BG", 3 },
}
local readable = true
for _, theme in ipairs(Themes.LIST) do
	for _, pair in ipairs(PAIRS) do
		local ratio = Contrast(theme.colors[pair[1]] or "000000", theme.colors[pair[2]] or "000000")
		if ratio < pair[3] then
			readable = false
			env.realprint(("  %s: %s on %s is %.2f, needs %.1f"):format(theme.id, pair[1], pair[2], ratio, pair[3]))
		end
	end
end
env.ok("text contrast", readable)

env.ok("default theme saved", ns.db.opts.theme == "parchment")

-- bad saved theme falls back
local printedBefore = #env.printed
ns.db.opts.theme = "nope"
env.ok("bad saved theme falls back", Themes.Current().id == "parchment" and #env.printed == printedBefore)
ns.db.opts.theme = nil
env.ok("missing theme falls back", Themes.Current().id == "parchment")

-- set repaints
local calls, seen = 0, nil
Themes.Register(function(theme) calls = calls + 1; seen = theme.id end)
local afterRegister = calls
Themes.Set("night")
env.ok("set repaints", afterRegister == 1 and calls == 2 and seen == "night" and ns.db.opts.theme == "night"
	and Themes.Current().id == "night")
env.ok("hex and rgb", Themes.Hex("BG") == Themes.LIST[3].colors.BG and select(1, Themes.RGB("BG")) <= 1)

-- skin pieces build
local built, why = pcall(function()
	local window = Skin.Window("WhyDoIHaveThisItemTestWindow", "Test", 460, 480)
	assert(window.titleBar and window.body, "window parts")
	assert(tContains(UISpecialFrames, "WhyDoIHaveThisItemTestWindow"), "escape closes it")
	local icon = Skin.IconButton(window.titleBar, "Interface\\Icons\\INV_Misc_Book_09", "Guide", function() end)
	icon:SetActive(true); icon:SetActive(false)
	local check = Skin.Check(window.body, "Numbers", "In the quest log", function() end)
	assert(check.caption and check.note, "check parts")
	check:SetEnabled(false); check:SetEnabled(true)
	check:Disable(); check:Enable()
	Skin.Chip(window.body):SetChip("3")
	local bar = Skin.Bar(window.body, 80, 4)
	bar:SetProgress(9, 15); bar:SetProgress(15, 15); bar:SetProgress(0, 0)
	local header = Skin.Header(window.body, 400)
	assert(header.title and header.summary, "header parts")
	header:SetCollapsed(true); header:SetCollapsed(false)
	local picker = Skin.ThemePicker(window.body, 188, function() end)
	picker._scripts.OnClick(picker)
	assert(picker.list:IsShown(), "picker opens its list")
	picker.list._scripts.OnShow(picker.list)
	picker._scripts.OnHide(picker)
	assert(not picker.list:IsShown(), "the list shuts with its button")
	for _, theme in ipairs(Themes.LIST) do Themes.Set(theme.id) end -- every piece repaints in every theme
end)
local errors = 0
for _, line in ipairs(env.printed) do
	if line:find("error") or line:find("wrong") then errors = errors + 1; env.realprint("  " .. line) end
end
if not built then env.realprint("  " .. tostring(why)) end
env.ok("skin pieces build", built and errors == 0)

-- dark ink on Parchment's paper has no drop shadow; light ink on Night keeps it
local shadowCheck = Skin.Check(UIParent, "Shadow", "note", function() end)
Themes.Set("parchment")
local onPaper = rawget(shadowCheck.caption, "_shadow")
Themes.Set("night")
local onNight = rawget(shadowCheck.caption, "_shadow")
env.ok("no shadow on parchment", onPaper and onPaper[1] == 0 and onPaper[2] == 0)
env.ok("shadow on night", onNight and onNight[1] == 1 and onNight[2] == -1)

-- a grayed-out ticked box still shows its tick
env.ok("disabled box keeps its tick", rawget(shadowCheck, "_disabledChecked") ~= nil)

env.Finish()
