-- The main window, its drawer (guide and settings pages), the commands that open them and the minimap button
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
-- an old save that had swapped /why to the checklist
WhyDoIHaveThisItemDB.opts = { whyList = true }
env.fire("ADDON_LOADED", "WhyDoIHaveThisItem"); env.fire("PLAYER_LOGIN"); env.fire("PLAYER_ENTERING_WORLD")
env.runTimers()
-- the checklist rows are drawn by ChecklistView.lua; stand in for it when it isn't there
ns.RenderChecklist = ns.RenderChecklist or function() return 40 end

-- every scroll area is taller than its view, so each one shows its thumb
local realCreateFrame = CreateFrame
function CreateFrame(kind, ...)
	local f = realCreateFrame(kind, ...)
	if kind == "ScrollFrame" then
		rawset(f, "GetVerticalScrollRange", function() return 50 end)
	end
	return f
end

local why = SlashCmdList.WHYDOIHAVETHISITEM
local function shown(name) return _G[name] ~= nil and _G[name]:IsShown() end
local function page() return ns.DrawerPage and ns.DrawerPage() end
local function errors()
	local n = 0
	for _, line in ipairs(env.printed) do
		if line:find("Something went wrong") then n = n + 1; env.realprint("  " .. env.strip(line)) end
	end
	return n
end

why("")
local opened = shown("WhyDoIHaveThisItemFrame")
why("")
env.ok("/why opens and closes", opened and not shown("WhyDoIHaveThisItemFrame"))
env.ok("old swap save", opened and errors() == 0)

why("guide")
local guideOut = shown("WhyDoIHaveThisItemFrame") and shown("WhyDoIHaveThisItemDrawer") and page() == "guide"
why("options")
local switched = shown("WhyDoIHaveThisItemFrame") and shown("WhyDoIHaveThisItemDrawer") and page() == "settings"
why("options")
env.ok("guide page", guideOut and switched and not shown("WhyDoIHaveThisItemFrame"))

why("")
env.ok("reopens closed", shown("WhyDoIHaveThisItemFrame") and not shown("WhyDoIHaveThisItemDrawer") and page() == nil)
why("")

local printedBefore = #env.printed
why("swap")
env.ok("swap says so", env.strip(env.printed[printedBefore + 1] or "")
	== "Why? /why always opens the checklist now. The guide is behind the book button."
	and not shown("WhyDoIHaveThisItemFrame"))

why("settings")
local night
for _, f in ipairs(env.frames) do
	local label = rawget(f, "label")
	if label and label._text == "Night" then night = f end
end
-- the theme picker: one button that drops the list of themes, and a row there picks one
local picker
for _, f in ipairs(env.frames) do
	if rawget(f, "list") then picker = f end
end
local listOpens = false
if picker then
	picker.list:Hide()
	picker._scripts.OnClick(picker)
	listOpens = picker.list:IsShown()
end
if night then night._scripts.OnClick(night) end
env.ok("theme picker opens its list", listOpens)
env.ok("theme picker sets theme", night ~= nil and ns.db.opts.theme == "night"
	and picker ~= nil and not picker.list:IsShown())
why("settings")

local frame = WhyDoIHaveThisItemFrame
local dragStop = frame and frame._scripts.OnDragStop
if dragStop then dragStop(frame) end
env.ok("position saved", dragStop ~= nil and type(ns.db.window) == "table" and ns.db.window.point ~= nil)

local minimap = WhyDoIHaveThisItemMinimapButton
minimap._scripts.OnClick(minimap, "RightButton")
env.ok("minimap right-click", shown("WhyDoIHaveThisItemFrame") and shown("WhyDoIHaveThisItemDrawer")
	and page() == "settings")
minimap._scripts.OnClick(minimap, "LeftButton")
env.ok("minimap left-click closes", not shown("WhyDoIHaveThisItemFrame"))

-- the title bar's book button: opens the guide, and closes the drawer when pressed again
why("")
local book
for _, f in ipairs(env.frames) do
	if rawget(f, "SetActive") and f._scripts.OnClick and not book then book = f end
end
book._scripts.OnClick(book)
local bookOpens = page() == "guide"
book._scripts.OnClick(book)
env.ok("book button", bookOpens and page() == nil and shown("WhyDoIHaveThisItemFrame"))
why("")

-- a drawer page that is switched away takes its scroll thumb with it
local function strayThumbs()
	local n = 0
	for _, f in ipairs(env.frames) do
		local thumb = rawget(f, "thumb")
		if thumb and thumb:IsShown() and not f:IsShown() then n = n + 1 end
	end
	return n
end
why("settings")
why("guide")
local afterGuide = strayThumbs()
why("settings")
env.ok("a hidden page hides its scroll thumb", afterGuide == 0 and strayThumbs() == 0)
why("")

-- Escape or the close button: the window hides itself, and its OnHide shuts the drawer
why("guide")
frame:Hide()
frame._scripts.OnHide(frame)
why("")
env.ok("escape closes the drawer", shown("WhyDoIHaveThisItemFrame") and not shown("WhyDoIHaveThisItemDrawer")
	and page() == nil)
why("")

-- the list is as wide as its scroll area in every theme: the window's inside less 12 and 16
why("")
local render, widths, fits = ns.RenderChecklist, {}, true
ns.RenderChecklist = function(parent, width, ...)
	widths[#widths + 1] = width
	return render(parent, width, ...)
end
for _, theme in ipairs(ns.Themes.LIST) do
	widths = {}
	ns.Themes.Set(theme.id)
	local inset = (theme.textures or {}).inset or 1
	if widths[1] ~= 460 - 2 * inset - 28 then
		fits = false
		env.realprint("  " .. theme.id .. ": list width " .. tostring(widths[1]))
	end
end
ns.RenderChecklist = render
why("")
env.ok("list width follows the theme", fits)

-- the corner grip: dragging it resizes the window, re-lays the list and saves the size
why("")
local grip
for _, f in ipairs(env.frames) do
	if f._scripts.OnMouseDown and not grip then grip = f end
end
local cursorX, cursorY = 0, 0
local realCursor = GetCursorPosition
GetCursorPosition = function() return cursorX, cursorY end -- the mock's effective scale is 100
widths = {}
ns.RenderChecklist = function(parent, width, ...)
	widths[#widths + 1] = width
	return render(parent, width, ...)
end
grip._scripts.OnMouseDown(grip, "LeftButton")
cursorX, cursorY = 14000, -6000 -- 140 wider, 60 taller than the default 460 by 660
grip._scripts.OnUpdate(grip)
frame._scripts.OnSizeChanged(frame)
grip._scripts.OnMouseUp(grip)
local inset = (ns.Themes.Current().textures or {}).inset or 1
env.ok("grip resizes", frame:GetWidth() == 600 and frame:GetHeight() == 720
	and ns.db.window.width == 600 and ns.db.window.height == 720 and widths[#widths] == 600 - 2 * inset - 28)
-- only the middle 120 of the title bar is held on screen, and that follows a resize
local clamp
rawset(frame, "SetClampRectInsets", function(_, ...) clamp = { ... } end)
frame._scripts.OnSizeChanged(frame)
rawset(frame, "SetClampRectInsets", nil)
env.ok("only the title bar's middle is clamped to the screen", clamp ~= nil and clamp[1] == 240 and clamp[2] == -240
	and clamp[3] == 0 and clamp[4] == 720 - 24)
cursorX, cursorY = 0, 0
grip._scripts.OnMouseDown(grip, "LeftButton")
cursorX, cursorY = -100000, 100000 -- far past the smallest size
grip._scripts.OnUpdate(grip)
grip._scripts.OnMouseUp(grip)
env.ok("grip stops at the smallest size", frame:GetWidth() == 360 and frame:GetHeight() == 240)
GetCursorPosition, ns.RenderChecklist = realCursor, render
why("")

-- the addon list button: a tooltip on hover, without the minimap button's drag line
GameTooltip._lines = nil
WhyDoIHaveThisItem_OnAddonCompartmentEnter("WhyDoIHaveThisItem", env.widget("Button"))
local tip = table.concat(GameTooltip._lines or {}, " / ")
env.ok("addon list button tooltip", GameTooltip:IsShown()
	and tip == "Why Do I Have This Item? / Click: your quest items / Right-click: settings")
WhyDoIHaveThisItem_OnAddonCompartmentLeave()
env.ok("addon list button tooltip hides", not GameTooltip:IsShown())

-- the settings page's footer: the reset takes two clicks, and leaving the button forgets the first
local function resets()
	local n = 0
	for _, line in ipairs(env.printed) do
		if env.strip(line) == "Why? Every quest is numbered again from 1." then n = n + 1 end
	end
	return n
end
local reset
for _, f in ipairs(env.frames) do
	if rawget(f, "SetLabel") then reset = f end
end
env.ok("settings footer has the reset button", reset ~= nil and reset.label:GetText() == "Re-number quests from 1")
reset._scripts.OnClick(reset)
local asks = reset.label:GetText() == "Click again to confirm" and resets() == 0
reset._scripts.OnLeave(reset)
local forgets = reset.label:GetText() == "Re-number quests from 1"
reset._scripts.OnClick(reset)
reset._scripts.OnClick(reset)
env.ok("reset button asks first", asks and forgets and resets() == 1
	and reset.label:GetText() == "Re-number quests from 1")
why("reset")
env.ok("/why reset still works", resets() == 2)

-- the entry in the game's own options: registered under the addon's name, its button opens the settings
local category = env.optionsCategory
local open
for _, f in ipairs(env.frames) do
	if f._text == "Open the settings" then open = f end
end
env.ok("game options entry", category ~= nil and category.name == "Why Do I Have This Item?" and open ~= nil)
if shown("WhyDoIHaveThisItemFrame") then why("") end
open._scripts.OnClick(open)
local opens = shown("WhyDoIHaveThisItemFrame") and page() == "settings"
open._scripts.OnClick(open) -- a second press must not close it, unlike /why options
env.ok("game options button opens the settings", opens and shown("WhyDoIHaveThisItemFrame") and page() == "settings")
why("")

env.ok("no errors", errors() == 0)
env.Finish()
