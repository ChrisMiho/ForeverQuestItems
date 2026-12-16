-- An item a quest hands over and uses up: crossed out as "used" once it is gone, "destroyed" when
-- the player destroyed it, and back to normal when it is held again. Every destroy is recorded.
local M = dofile((arg[1] or ".") .. "/scripts/mock.lua")
local ns, env = M.Load(arg[1] or ".")
local fire = env.fire

local cursor -- the item on the mock cursor
function GetCursorInfo() if cursor then return "item", cursor end end
local function removeFromBag(id)
	for i = #env.bag, 1, -1 do
		if env.bag[i] == id then table.remove(env.bag, i) end
	end
end
function DeleteCursorItem() removeFromBag(cursor); cursor = nil end

fire("ADDON_LOADED", "WhyDoIHaveThisItem"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); fire("QUEST_LOG_UPDATE")
env.runTimers()
fire("BANKFRAME_OPENED") -- quest 100's Bear Paws are in the bank, so only the vial can make it need items

-- quest 100 hands over an Empty Vial (520), which its objective does not count
env.ITEMS[520] = { "Empty Vial", 12 }
local n = ns.slotOf[100]
local slot = ns.db.slots[n]
slot.items[520] = true
ns.RebuildIndex()

local function Vial()
	for _, zone in ipairs(ns.ChecklistData().zones) do
		for _, row in ipairs(zone.rows) do
			if row.questID == 100 then
				for _, item in ipairs(row.items) do
					if item.itemID == 520 then return item, zone end
				end
			end
		end
	end
end

local function Errors()
	local count = 0
	for _, line in ipairs(env.printed) do
		if line:find("wrong") then count = count + 1; env.realprint("  " .. line) end
	end
	return count
end

-- the item a quest hands over on accept counts as held without ever being seen: gone means used
local given
for _, z in ipairs(ns.ChecklistData().zones) do
	for _, r in ipairs(z.rows) do
		for _, item in ipairs(r.items) do
			if item.itemID == 518 then given = item end
		end
	end
end
env.ok("handed over on accept, now gone", given ~= nil and given.used == true and given.missing == false)

-- never held: still to get, not crossed out
local vial, zone = Vial()
vial = vial or {}
env.ok("never held is still to get", vial.missing == true and vial.used == nil and vial.destroyed == nil
	and zone and zone.needing == 2)

-- held: an ordinary row
env.bag[#env.bag + 1] = 520
fire("BAG_UPDATE_DELAYED")
vial = Vial() or {}
env.ok("held", vial.inBags == 2 and vial.used == nil and slot.held[520] == true)

-- gone without a destroy: used, and the quest no longer needs it
removeFromBag(520)
fire("BAG_UPDATE_DELAYED")
vial, zone = Vial()
vial = vial or {}
env.ok("used once it is gone", vial.used == true and vial.missing == false and vial.source == nil)
env.ok("a used item is not needed", zone and zone.needing == 1) -- only quest 101's Wolf Fang

-- the row is crossed out
local parent = CreateFrame("Frame")
ns.RefreshList = function() ns.RenderChecklist(parent, 410) end
local function VialRow()
	for _, frame in ipairs(env.frames) do
		if frame._shown and type(rawget(frame, "name")) == "table" and frame.name._text == "Empty Vial" then return frame end
	end
end
ns.RenderChecklist(parent, 410)
local row = VialRow()
env.ok("crossed out", row ~= nil and row.strike:IsShown() and row.count._text == "used" and not row.bank:IsShown())

-- held again: no longer crossed out
env.bag[#env.bag + 1] = 520
fire("BAG_UPDATE_DELAYED")
ns.RenderChecklist(parent, 410)
row = VialRow()
env.ok("back again", (Vial() or {}).used == nil and row ~= nil and not row.strike:IsShown() and row.count._text == "2 in bags")

-- destroyed: not crossed out, still needed, and recorded with what it showed
cursor = 520
fire("CURSOR_CHANGED")
fire("DELETE_ITEM_CONFIRM", "Empty Vial")
DeleteCursorItem()
fire("CURSOR_CHANGED")
fire("BAG_UPDATE_DELAYED")
env.runTimers()
vial = Vial() or {}
env.ok("destroyed is not used", vial.destroyed == true and vial.used == nil and vial.missing == true)
local entry = ns.db.destroyed[#ns.db.destroyed] or {}
env.ok("destroy recorded", #ns.db.destroyed == 1 and entry.id == 520 and entry.count == 2 and entry.left == 0
	and entry.mark == "number" and entry.detail:find("#" .. n, 1, true) ~= nil and entry.shown == true)
ns.RenderChecklist(parent, 410)
row = VialRow()
env.ok("destroyed row", row ~= nil and not row.strike:IsShown() and row.bank:IsShown() and row.count._text == "none yet")

-- held again after a destroy: an ordinary row, and gone after that reads as used
env.bag[#env.bag + 1] = 520
fire("BAG_UPDATE_DELAYED")
env.ok("destroyed clears when held again", (Vial() or {}).destroyed == nil and slot.destroyed[520] == nil)

-- a leftover with an X is recorded with its mark: the paper trail for a wrong X
cursor = 503 -- Old Thing: its only quest is finished
fire("CURSOR_CHANGED")
DeleteCursorItem()
env.runTimers()
entry = ns.db.destroyed[#ns.db.destroyed] or {}
env.ok("an X is recorded as an X", entry.id == 503 and entry.mark == "safe" and entry.shown == true)

-- an item the addon says nothing about is not recorded
local before = #ns.db.destroyed
cursor = 507 -- Linen Cloth
fire("CURSOR_CHANGED")
DeleteCursorItem()
env.runTimers()
env.ok("ordinary items are not recorded", #ns.db.destroyed == before)

-- a destroy with nothing seen on the cursor does nothing, and raises nothing
DeleteCursorItem()
env.runTimers()
env.ok("no cursor item", #ns.db.destroyed == before)

-- the dump lists the record
local shown
for _, frame in ipairs(env.frames) do
	if rawget(frame, "edit") then shown = frame end
end
SlashCmdList.WHYDOIHAVETHISITEM("dump")
for _, frame in ipairs(env.frames) do
	if rawget(frame, "edit") then shown = frame end
end
local text = shown and shown.edit._text or ""
env.ok("dump lists destroyed items", text:find("503 Old Thing", 1, true) ~= nil and text:find("it showed: safe", 1, true) ~= nil)

-- a save from before this version, or a damaged one, still draws
slot.held, slot.destroyed = nil, "broken"
local ok = pcall(ns.ChecklistData)
fire("BAG_UPDATE_DELAYED")
env.ok("old saves", ok and Errors() == 0)

env.Finish()
