-- Take from the bank: the checklist's bank chip turns into a Take button while the bank is open,
-- a zone header gets Take all, and a click moves the bank stacks into empty bag slots.
-- The fixture's bank (bag 5) holds a stack of Bear Paw, for quest 100 in Mount Hyjal.
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
local fire, ok = env.fire, env.ok
fire("ADDON_LOADED", "WhyDoIHaveThisItem"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); fire("QUEST_LOG_UPDATE")
env.runTimers()
fire("BAG_UPDATE_DELAYED")
env.runTimers()

local parent = CreateFrame("Frame")
ns.RefreshList = function() ns.RenderChecklist(parent, 410) end

-- the shown chips (frames with a text field) whose text reads `label`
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

local function Errors()
	local n = 0
	for _, line in ipairs(env.printed) do
		if line:find("Something went wrong") then n = n + 1; env.realprint("  " .. line) end
	end
	return n
end

-- the bank closed: the plain red chip, no buttons
fire("BANKFRAME_OPENED"); fire("BANKFRAME_CLOSED"); env.runTimers()
ns.RefreshList()
ok("bank closed: the chip says 2 in bank", #Chips("2 in bank") == 1)
ok("bank closed: no Take button", #Chips("Take 2") == 0 and #Chips("Take all") == 0)

-- the bank open: the chip is a Take button, and the zone header has Take all
fire("BANKFRAME_OPENED")
ns.RefreshList()
local take, all = Chips("Take 2")[1], Chips("Take all")[1]
ok("bank open: the chip says Take 2", take ~= nil and #Chips("2 in bank") == 0)
ok("bank open: the zone header has Take all", all ~= nil)

-- no empty bag slot: nothing moves, and chat says so
env.sizes[1] = 0
take._scripts.OnClick(take)
env.runTimers()
ok("bags full: the stack stays in the bank", env.containers[5][1] == 501 and env.cursor() == nil)
ok("bags full: chat says so", Printed("Your bags are full: 1 stack left in the bank%."))

-- an empty slot in bag 1: the stack moves there
env.sizes[1] = 4
ns.RefreshList()
take = Chips("Take 2")[1]
take._scripts.OnClick(take)
env.runTimers()
ok("Take: the stack left the bank", env.containers[5][1] == nil)
ok("Take: the stack is in bag 1", env.containers[1] and env.containers[1][1] == 501)
ok("Take: nothing left on the cursor", env.cursor() == nil)
ok("Take: chat says how many", Printed("Took 1 stack from the bank%."))

-- Take all: every bank stack of the zone's items, two stacks of Bear Paw
env.containers[5][1], env.containers[5][2] = 501, 501
env.containers[1][1] = nil
fire("BAG_UPDATE_DELAYED"); env.runTimers()
all = Chips("Take all")[1]
ok("Take all shown again with the bank refilled", all ~= nil)
if all then
	all._scripts.OnClick(all)
	env.runTimers()
end
ok("Take all: both stacks left the bank", env.containers[5][1] == nil and env.containers[5][2] == nil)
ok("Take all: both are in bag 1", env.containers[1][1] == 501 and env.containers[1][2] == 501)
ok("Take all: chat says 2 stacks", Printed("Took 2 stacks from the bank%."))

-- the bank closing stops a run: nothing is picked up once it is closed
env.containers[5][1] = 501
env.containers[1][1], env.containers[1][2] = nil, nil
fire("BAG_UPDATE_DELAYED"); env.runTimers()
fire("BANKFRAME_CLOSED")
ok("bank closed: Take moves nothing", ns.TakeFromBank({ [501] = true }) == 0 and env.containers[5][1] == 501)

-- a leftover with no active quest in the bank: listed, never a Take button
env.containers[5][2] = 509
fire("BANKFRAME_OPENED"); env.runTimers()
ns.RefreshList()
ok("leftover in the bank: shown as 2 in bank, not Take", #Chips("2 in bank") == 1 and #Chips("Take 2") == 1)

ok("no errors", Errors() == 0)
env.Finish()
