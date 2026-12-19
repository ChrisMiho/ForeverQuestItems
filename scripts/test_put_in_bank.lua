-- Put all in bank: the strip at the top of the checklist while the bank is open, and the order the
-- bags' quest items go into the bank, so a bank too small for all of them keeps the most useful.
-- The fixture's bag 0 holds every mock item; its kinds are listed in GROUPS below.
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
local fire, ok = env.fire, env.ok
fire("ADDON_LOADED", "WhyDoIHaveThisItem"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); fire("QUEST_LOG_UPDATE")
env.runTimers()
fire("BAG_UPDATE_DELAYED")
env.runTimers()

local parent = CreateFrame("Frame")
ns.RefreshList = function() ns.RenderChecklist(parent, 410) end

local function Chips(label)
	local found = {}
	for _, frame in ipairs(env.frames) do
		local text = rawget(frame, "text")
		if frame._shown and type(text) == "table" and env.strip(text._text) == label then
			found[#found + 1] = frame
		end
	end
	return found
end

local function Printed(pattern)
	for _, line in ipairs(env.printed) do
		if env.strip(line):find(pattern) then return true end
	end
	return false
end

-- the owner's order, each group in bag order
local GROUPS = {
	{ 506, 531, 532, 12344, 18629 },      -- green !: access, look
	{ 501, 508, 510, 515, 517 },          -- quests in the log, yellow !
	{ 502, 263439 },                      -- blue !: repeatable
	{ 504, 505, 509, 511, 514, 516 },     -- ? and the triangle (no seasonal item in the fixture)
	{ 503, 512, 530 },                    -- red X
}
local STAYS = { 507, 533 }                -- not quest items

local function Bank()
	local list = {}
	for s = 1, env.sizes[5] or 0 do list[#list + 1] = env.containers[5][s] end
	return list
end

local function InBags(id)
	for s = 1, env.sizes[0] or #env.containers[0] do if env.containers[0][s] == id then return true end end
	return false
end

-- the bank closed: no strip
ns.RefreshList()
ok("bank closed: no Put all in bank", #Chips("Put all in bank") == 0)

-- the backpack keeps its size as stacks leave it (a Lua list with holes would not)
env.sizes[0] = #env.containers[0]

-- On Forever BANK_CONTAINER is nil, and container -1 reports empty slots that refuse every item
-- ("That item doesn't go in that container"): it is not part of the bank. Bagnon leaves it out too.
env.containers[-1], env.sizes[-1] = {}, 32
local pickup, refusals = C_Container.PickupContainerItem, 0
C_Container.PickupContainerItem = function(b, s)
	if b == -1 and env.cursor() then refusals = refusals + 1; return end -- refused: the item stays on the cursor
	return pickup(b, s)
end

-- an empty bank of five slots
env.containers[5] = {}
env.sizes[5] = 5
fire("BANKFRAME_OPENED"); env.runTimers()
ns.RefreshList()
local put = Chips("Put all in bank")[1]
ok("bank open: Put all in bank shown", put ~= nil)
put._scripts.OnClick(put)
env.runTimers()
local bank = Bank()
local first = table.concat(bank, ",")
ok("a small bank gets the green ! first: " .. first, first == table.concat(GROUPS[1], ","))
ok("bank full: chat says how many and from where",
	Printed("The bank is full: 16 stacks left in your bags %(from quest items on%)%."))
ok("chat says how many went in", Printed("Put 5 stacks in the bank%."))

-- room for everything; quest 100 is ready to turn in, so its Bear Paw stays
C_QuestLog.IsComplete = function(q) return q == 100 end
env.sizes[5] = 40
fire("BAG_UPDATE_DELAYED"); env.runTimers()
ns.PutInBank()
env.runTimers()
local want = {}
for g = 1, #GROUPS do
	for _, id in ipairs(GROUPS[g]) do
		if id ~= 501 then want[#want + 1] = id end
	end
end
bank = Bank()
local got = {}
for _, id in ipairs(bank) do got[#got + 1] = id end
ok("everything else in the owner's order: " .. table.concat(got, ","), table.concat(got, ",") == table.concat(want, ","))
ok("Bear Paw of a quest ready to turn in stays in the bags", InBags(501))
ok("items that are not quest items stay in the bags", InBags(STAYS[1]) and InBags(STAYS[2]))
ok("nothing left on the cursor", env.cursor() == nil)

-- nothing left to put
ok("a second click with nothing to put moves nothing", ns.PutInBank() == 0)

-- a container the game refuses, listed anyway: the addon stops aiming at it and uses the next
ns.TakeFromBank(setmetatable({}, { __index = function() return true end })) -- everything back to the bags
env.runTimers()
ok("everything back in the bags", #Bank() == 0 or (Bank()[1] == nil))
BANK_CONTAINER = -1
fire("BAG_UPDATE_DELAYED"); env.runTimers()
ns.PutInBank()
env.runTimers()
BANK_CONTAINER = nil
ok("a refused container is skipped: the stacks land in bag 5", Bank()[1] == 506 and #Bank() == #want)
ok("a refused container is tried once, not slot after slot: " .. refusals, refusals == 1)
ok("nothing left on the cursor after a refusal", env.cursor() == nil)

local errors = 0
for _, line in ipairs(env.printed) do if line:find("Something went wrong") then errors = errors + 1 end end
ok("no errors", errors == 0)
env.Finish()
