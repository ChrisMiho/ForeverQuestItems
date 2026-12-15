-- The words the player sees: tooltip lines, chat messages. Driven through the mock like the smoke test.
local repo = arg[1] or "."
local M = dofile(repo .. "/scripts/mock.lua")

local function Start(seen)
	local ns, env = M.Load(repo)
	if seen then WhyDoIHaveThisItemDB.seenVersion = ns.VERSION end
	env.fire("ADDON_LOADED", "WhyDoIHaveThisItem"); env.fire("PLAYER_LOGIN"); env.fire("PLAYER_ENTERING_WORLD")
	env.fire("QUEST_LOG_UPDATE")
	env.runTimers()
	return ns, env
end

local ns, env = Start(false)
local strip, printed = env.strip, env.printed
local loginLines = 0
for _, line in ipairs(printed) do
	if strip(line):find("^Why%? Ready%. Type /why to see your quest items%.$") then loginLines = loginLines + 1 end
end
env.ok("login first install", loginLines == 1 and WhyDoIHaveThisItemDB.seenVersion == ns.VERSION)

env.fire("BAG_UPDATE_DELAYED"); env.fire("QUEST_ACCEPTED", 2, 100); env.fire("QUEST_TURNED_IN", 300)
env.fire("BANKFRAME_OPENED"); env.fire("BANKFRAME_CLOSED")
env.fire("GET_ITEM_INFO_RECEIVED", 501, true)
env.runTimers()

local function hover(id)
	GameTooltip._link = "|Hitem:" .. id .. ":0|h"; rawset(GameTooltip, "_lines", nil)
	GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
	local lines = {}
	for i, l in ipairs(rawget(GameTooltip, "_lines") or {}) do lines[i] = strip(l) end
	return lines
end

local fang = hover(513)
env.ok("tooltip quest line", fang[2] == "Mount Hyjal \194\183 1/3 collected")
local leftover = hover(509)
env.ok("leftover headline", leftover[1] == "Probably safe to destroy" and leftover[2]:match("^%s*(.-)$") == "Left over from Done Quest (turned in)")

local reminders, shownLine = 0, nil
for _, line in ipairs(printed) do
	if strip(line):find("in the bank") then reminders = reminders + 1; shownLine = strip(line) end
end
env.ok("bank reminder", reminders == 1 and shownLine:find("^Why%? You left 1 quest item in the bank: %[?Bear Paw%]?%.$") ~= nil)

SlashCmdList.WHYDOIHAVETHISITEM("help")
SlashCmdList.WHYDOIHAVETHISITEM("warn")
SlashCmdList.WHYDOIHAVETHISITEM("unknown")
local dashes = {}
for _, id in ipairs(env.bag) do
	for _, l in ipairs(hover(id)) do if l:find(" - ", 1, true) then dashes[#dashes + 1] = l end end
end
for _, l in ipairs(printed) do
	if strip(l):find(" - ", 1, true) then dashes[#dashes + 1] = l end
end
env.ok("no dash separators", #dashes == 0)
local toggles = 0
for _, l in ipairs(printed) do
	local s = strip(l)
	if s == "Why? Reminder when quest items stay in the bank: off" or s:find("^Why%? Marks on items .*: off$") then
		toggles = toggles + 1
	end
end
env.ok("toggle wording", toggles == 2)

ns.Safe("tooltip", function() error("boom") end)()
local errLine
for _, l in ipairs(printed) do
	if strip(l):find("^Why%? Something went wrong in the") then errLine = strip(l) end
end
env.ok("error wording", errLine == "Why? Something went wrong in the tooltip. Type /why dump to copy a report.")

ns.Safe("BAG_UPDATE_DELAYED", function() error("boom2") end)()
local addonLine
for _, l in ipairs(printed) do
	if strip(l) == "Why? Something went wrong in the addon. Type /why dump to copy a report." then addonLine = l end
end
env.ok("event error says addon", addonLine ~= nil)

-- a second login on the same version says nothing
local ns2, env2 = Start(true)
local quiet = true
for _, l in ipairs(env2.printed) do
	local s = env2.strip(l)
	if s:find("Ready") or s:find("Updated to") then quiet = false end
end
env2.ok("login once", quiet)
env2.ok("version remembered", WhyDoIHaveThisItemDB.seenVersion == ns2.VERSION)
env2.Finish()
