-- The main window, its drawer (guide and settings pages), the commands that open them and the minimap button
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
-- an old save that had swapped /why to the checklist
WhyDoIHaveThisItemDB.opts = { whyList = true }
env.fire("ADDON_LOADED", "WhyDoIHaveThisItem"); env.fire("PLAYER_LOGIN"); env.fire("PLAYER_ENTERING_WORLD")
env.runTimers()
-- the checklist rows are drawn by ChecklistView.lua; stand in for it when it isn't there
ns.RenderChecklist = ns.RenderChecklist or function() return 40 end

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
if night then night._scripts.OnClick(night) end
env.ok("swatch sets theme", night ~= nil and ns.db.opts.theme == "night")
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

env.ok("no errors", errors() == 0)
env.Finish()
