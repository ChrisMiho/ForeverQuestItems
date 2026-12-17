-- The words the player sees: tooltip lines, chat messages. Driven through the mock like the smoke test.
local repo = arg[1] or "."
local M = dofile(repo .. "/scripts/mock.lua")

local function Start(seen, old)
	local ns, env = M.Load(repo)
	if seen then WhyDoIHaveThisItemDB.seenVersion = ns.VERSION end
	if old then -- a save from 1.2.0, which kept no seenVersion
		WhyDoIHaveThisItemDB.slots = { [1] = { id = 100 } }
		WhyDoIHaveThisItemDB.opts = { minimap = true }
	end
	env.fire("ADDON_LOADED", "WhyDoIHaveThisItem"); env.fire("PLAYER_LOGIN"); env.fire("PLAYER_ENTERING_WORLD")
	env.fire("QUEST_LOG_UPDATE")
	env.runTimers()
	return ns, env
end

local ns, env = Start(false)
local strip, printed = env.strip, env.printed
local loginLines = 0
for _, line in ipairs(printed) do
	if strip(line) == "Why Do I Have This Item? " .. ns.VERSION .. " \194\183 Type /why to get started." then
		loginLines = loginLines + 1
	end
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

ns.Safe("tick box", function() error("boom3") end)()
local settingsLine
for _, l in ipairs(printed) do
	if strip(l) == "Why? Something went wrong in the settings. Type /why dump to copy a report." then settingsLine = l end
end
env.ok("tick box error says settings", settingsLine ~= nil)

-- a later login on the same version: the welcome line again, and nothing about an update
local ns2, env2 = Start(true)
local welcomes, updates = 0, 0
for _, l in ipairs(env2.printed) do
	local s = env2.strip(l)
	if s:find("to get started") then welcomes = welcomes + 1 end
	if s:find("Updated to") then updates = updates + 1 end
end
env2.ok("welcome at every login", welcomes == 1 and updates == 0)

-- /why welcome turns it off, and the next login is silent
SlashCmdList.WHYDOIHAVETHISITEM("welcome")
env2.ok("/why welcome turns it off", ns2.db.opts.welcome == false
	and env2.strip(env2.printed[#env2.printed]) == "Why? Welcome line at login: off")
local before = #env2.printed
env2.fire("PLAYER_LOGIN")
env2.ok("no welcome when turned off", #env2.printed == before)
env2.ok("version remembered", WhyDoIHaveThisItemDB.seenVersion == ns2.VERSION)

-- a save from before seenVersion existed: an update, not a first install
local ns3, env3 = Start(false, true)
local updated, ready = 0, 0
for _, l in ipairs(env3.printed) do
	local s = env3.strip(l)
	if s:find("^Why Do I Have This Item%? Updated to " .. ns3.VERSION:gsub("%p", "%%%0") .. ": ") then updated = updated + 1 end
	if s:find("to get started") then ready = ready + 1 end
end
env3.ok("login update from an old save", updated == 1 and ready == 0 and WhyDoIHaveThisItemDB.seenVersion == ns3.VERSION)

-- without QuestieDB: the warning shows once per version, not at every login
local function NoQuestieDB(warned)
	local nsN, envN = M.Load(repo)
	GetLibQuestieDB = nil
	if warned then WhyDoIHaveThisItemDB.warnedNoQuestieDB = nsN.VERSION end
	envN.fire("ADDON_LOADED", "WhyDoIHaveThisItem"); envN.fire("PLAYER_LOGIN"); envN.fire("PLAYER_ENTERING_WORLD")
	envN.runTimers()
	local n = 0
	for _, l in ipairs(envN.printed) do
		if envN.strip(l):find("^Why%? QuestieDB isn't installed%.") then n = n + 1 end
	end
	return n, nsN, envN
end
local first, ns4, env4 = NoQuestieDB(false)
env4.ok("QuestieDB warning the first time", first == 1 and WhyDoIHaveThisItemDB.warnedNoQuestieDB == ns4.VERSION)
local again, _, env5 = NoQuestieDB(true)
env5.ok("QuestieDB warning not repeated on the same version", again == 0)
env3.failed = env.failed + env2.failed + env3.failed + env4.failed + env5.failed -- each load counts its own
env3.Finish()
