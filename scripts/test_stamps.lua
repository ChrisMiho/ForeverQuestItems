-- The stamps on item buttons: the switch that hides the quest numbers, and the size setting
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
WhyDoIHaveThisItemDB.opts = { minimap = true } -- a save from before these two settings existed
env.fire("ADDON_LOADED", "WhyDoIHaveThisItem"); env.fire("PLAYER_LOGIN"); env.fire("PLAYER_ENTERING_WORLD")
env.fire("QUEST_LOG_UPDATE")
env.runTimers()
ns.RenderChecklist = ns.RenderChecklist or function() return 40 end

local why = SlashCmdList.WHYDOIHAVETHISITEM
local function stamp(id)
	local button = env.widget("button"); rawset(button, "info", { itemID = id })
	Bagnon.Item.Update(button)
	return button
end
local function showing(button)
	local state = ns.buttons[button]
	return state ~= nil and state.holder ~= nil and state.holder:IsShown()
end
local function size(button)
	local state = ns.buttons[button]
	return state and state.size
end
local function said() return env.strip(env.printed[#env.printed] or "") end

env.ok("old save gets the defaults", ns.db.opts.bags == true and ns.db.opts.size == "normal")

-- 501 is for quest #1 in the log; 503 is a leftover that gets a mark
local numbered, marked = stamp(501), stamp(503)
env.ok("number and mark shown, normal size", showing(numbered) and showing(marked)
	and size(numbered) == "normal" and size(marked) == "normal")

why("bags")
env.ok("/why bags hides the number, not the mark", ns.db.opts.bags == false
	and not showing(numbered) and showing(marked))
env.ok("/why bags says so", said() == "Why? Numbers on your items: off")
local late = stamp(501)
env.ok("no number on a bag drawn while it is off, and no mark instead", not showing(late))
env.ok("the button is still remembered", ns.buttons[late] ~= nil)
why("items")
env.ok("back on: every button gets its number again", ns.db.opts.bags == true and showing(numbered) and showing(late))

why("size small")
env.ok("/why size small", ns.db.opts.size == "small" and size(numbered) == "small" and size(marked) == "small"
	and said() == "Why? Numbers and marks on your items: small.")
why("size big")
env.ok("/why size big means large", ns.db.opts.size == "large" and size(numbered) == "large")
why("size huge")
env.ok("an unknown size changes nothing", ns.db.opts.size == "large"
	and said() == "Why? Type /why size small, /why size normal or /why size large.")
why("size")
env.ok("/why size alone lists the sizes", ns.db.opts.size == "large"
	and said() == "Why? Type /why size small, /why size normal or /why size large.")

-- a damaged save: the stamps fall back to the normal size
ns.db.opts.size = 7
env.ok("a damaged size reads as normal", ns.StampSize() == "normal")
ns.RefreshButtons()
env.ok("and is drawn as normal", size(numbered) == "normal")

-- the settings page: a dropdown under the theme's shows the size in use, and a row in its list sets it
ns.db.opts.size = "normal"
why("settings")
local dropdown, small
for _, f in ipairs(env.frames) do
	if rawget(f, "menu") then dropdown = f end
	local label = rawget(f, "label")
	if label and label._text == "Small" then small = f end
end
env.ok("the dropdown shows the size in use", dropdown ~= nil and dropdown.value._text == "Normal")
dropdown.menu:Hide()
dropdown._scripts.OnClick(dropdown)
local opens = dropdown.menu:IsShown()
small._scripts.OnClick(small)
env.ok("the dropdown opens, and a row sets the size", opens and not dropdown.menu:IsShown()
	and ns.db.opts.size == "small" and size(numbered) == "small" and dropdown.value._text == "Small")
why("size large")
env.ok("the dropdown follows /why size", dropdown.value._text == "Large")
why("settings")

local errors = 0
for _, line in ipairs(env.printed) do
	if line:find("Something went wrong") then errors = errors + 1; env.realprint("  " .. env.strip(line)) end
end
env.ok("no errors", errors == 0)
env.Finish()
