--[[
	Stamps numbers and marks on bag and bank buttons (Bagnon and the default
	UI), counts what is in the bags, and keeps track of the bank's contents.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local Color, Container, CountKeys = ns.Color, ns.Container, ns.CountKeys
local Log, PREFIX, Safe, Secret, buttons = ns.Log, ns.PREFIX, ns.Safe, ns.Secret, ns.buttons
local classCache, lookupCache, status, Classify = ns.classCache, ns.lookupCache, ns.status, ns.Classify
local IsMarkable, MARKS, Lookup = ns.IsMarkable, ns.MARKS, ns.Lookup


--[[ Stamps on item buttons ]]--

-- The sizes a stamp can be drawn in (the "size" option): the font's height and its outline.
-- A thick outline swallows small digits, so the small size gets the thin one.
local SIZES = {
	small = { 10, "OUTLINE" },
	normal = { 14, "THICKOUTLINE" },
	large = { 18, "THICKOUTLINE" },
}
local SIZE_ORDER = { "small", "normal", "large" }

local function StampSize()
	local name = ns.db and ns.db.opts.size
	return SIZES[name] and name or "normal"
end

local function Decorate(button, itemID)
	if Secret(itemID) or type(itemID) ~= "number" then
		itemID = nil
	end

	local state = buttons[button]
	local slots = itemID and ns.db and Lookup(itemID)
	local text

	if slots then
		if ns.db.opts.bags then -- numbers on items switched off: no stamp, and no mark in its place
			local parts = {}
			for i = 1, math.min(#slots, 2) do
				parts[i] = ("|cff%s%d|r"):format(Color(slots[i]), slots[i])
			end
			text = table.concat(parts, "|cffaaaaaa/|r") .. (#slots > 2 and "|cffaaaaaa+|r" or "")
		end
	elseif itemID and ns.db and ns.db.opts.unknown and IsMarkable(itemID) then
		local mark = MARKS[Classify(itemID).kind]
		text = mark and mark.mark -- no mark while the database is still loading
	end

	-- Remember every button that holds an item, marked or not: its answer can change
	-- later (the database finishes loading, a quest is accepted) without the bag redrawing.
	if not state then
		if not itemID then return end
		state = {}
		buttons[button] = state
	end
	state.itemID = itemID

	if text and not state.holder then
		local holder = CreateFrame("Frame", nil, button)
		holder:SetAllPoints(button)
		holder:SetFrameLevel(button:GetFrameLevel() + 6)

		local label = holder:CreateFontString(nil, "OVERLAY")
		label:SetPoint("TOPLEFT", 2, -2)

		local shade = holder:CreateTexture(nil, "ARTWORK")
		shade:SetColorTexture(0, 0, 0, .65)
		shade:SetPoint("TOPLEFT", label, -2, 2)
		shade:SetPoint("BOTTOMRIGHT", label, 2, -1)

		state.holder, state.label = holder, label
	end

	if text then
		local size = StampSize()
		if state.size ~= size then -- the shade is anchored to the label, so it follows the new size
			state.label:SetFont(STANDARD_TEXT_FONT, SIZES[size][1], SIZES[size][2])
			state.size = size
		end
		state.label:SetText(text)
		state.holder:Show()
	elseif state.holder then
		state.holder:Hide()
	end
end

local function RefreshButtons()
	for button, state in pairs(buttons) do
		Decorate(button, state.itemID)
	end
end

function ns.OnIndexBuilt()
	ns.bankSpots = nil
	wipe(lookupCache)
	wipe(classCache)
	RefreshButtons()
	ns.RefreshList()
end


--[[ Hooking the bag and bank frames ]]--

local function HookBagnon()
	local Item = _G.Bagnon and _G.Bagnon.Item
	if status.bagnon or not (Item and Item.Update) then return end
	status.bagnon = "hooked"
	Log("Bagnon item buttons hooked")

	hooksecurefunc(Item, "Update", Safe("Bagnon button", function(button)
		Decorate(button, button.info and button.info.itemID)
	end))
end

local function HookBlizzard()
	if status.blizzard then return end

	if type(ContainerFrame_Update) == "function" then -- classic style bags
		status.blizzard = "classic bags"
		hooksecurefunc("ContainerFrame_Update", Safe("bag update", function(frame)
			local bag, name = frame:GetID(), frame:GetName()
			for i = 1, frame.size or 0 do
				local button = _G[name .. "Item" .. i]
				if button then
					Decorate(button, Container.GetContainerItemID(bag, button:GetID()))
				end
			end
		end))
	else -- modern style bags
		local count = 0
		local function hook(frame)
			if frame and frame.UpdateItems and frame.EnumerateValidItems then
				count = count + 1
				hooksecurefunc(frame, "UpdateItems", Safe("bag update", function(self)
					for a, b in self:EnumerateValidItems() do
						local button = type(a) == "table" and a or b
						local bag = button and button.GetBagID and button:GetBagID()
						if bag then
							Decorate(button, Container.GetContainerItemID(bag, button:GetID()))
						end
					end
				end))
			end
		end

		hook(_G.ContainerFrameCombinedBags)
		for i = 1, 13 do
			hook(_G["ContainerFrame" .. i])
		end
		status.blizzard = ("modern bags (%d frames)"):format(count)
	end

	if type(BankFrameItemButton_Update) == "function" then
		status.blizzard = status.blizzard .. " + bank"
		hooksecurefunc("BankFrameItemButton_Update", Safe("bank button", function(button)
			if not button.isBag then
				local bag = button:GetParent() and button:GetParent():GetID()
				if bag then
					Decorate(button, Container.GetContainerItemID(bag, button:GetID()))
				end
			end
		end))
	end
	-- modern bank window: one panel whose buttons are reused for every tab
	local panel = _G.BankPanel
	if panel and (panel.EnumerateValidItems or panel.itemButtonPool) then
		status.blizzard = status.blizzard .. " + bank panel"

		local function stampPanel()
			local seen = 0
			local function visit(button)
				if type(button) ~= "table" then return end
				local bag = (button.GetBankTabID and button:GetBankTabID()) or (button.GetBagID and button:GetBagID())
				local slot = (button.GetContainerSlotID and button:GetContainerSlotID()) or (button.GetID and button:GetID())
				if type(bag) == "number" and type(slot) == "number" and slot > 0 then
					seen = seen + 1
					Decorate(button, Container.GetContainerItemID(bag, slot))
				end
			end

			if panel.EnumerateValidItems then
				for a, b in panel:EnumerateValidItems() do
					visit(type(a) == "table" and a or b)
				end
			elseif panel.itemButtonPool.EnumerateActive then
				for button in panel.itemButtonPool:EnumerateActive() do
					visit(button)
				end
			end
			if status.bankButtons ~= seen then
				status.bankButtons = seen
				Log("default bank buttons seen:", seen)
			end
		end

		-- the buttons change item whenever you switch tab or move something, so
		-- keep them right while the bank is open; this only ticks while it is shown
		local ticker = CreateFrame("Frame", nil, panel)
		local elapsed = 0
		local tick = Safe("bank panel", stampPanel)
		ticker:SetScript("OnUpdate", function(_, delta)
			elapsed = elapsed + delta
			if elapsed > .3 then
				elapsed = 0
				tick()
			end
		end)
	end
	Log("default bags:", status.blizzard)
end


--[[ Counting what is where ]]--

local function NumBags()
	return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function CountContainer(bag, counts)
	local ok, size = pcall(Container.GetContainerNumSlots, bag)
	if not ok or type(size) ~= "number" then
		return 0
	end

	local slots = 0
	for slot = 1, size do
		slots = slots + 1
		local info = Container.GetContainerItemInfo(bag, slot)
		local itemID = type(info) == "table" and info.itemID
		if type(itemID) == "number" and not Secret(itemID) then
			local count = info.stackCount
			if type(count) ~= "number" or Secret(count) then
				count = 1
			end
			counts[itemID] = (counts[itemID] or 0) + count
		end
	end
	return slots
end

local function CountBags()
	local counts = {}
	for bag = 0, NumBags() do
		CountContainer(bag, counts)
	end
	if KEYRING_CONTAINER then
		CountContainer(KEYRING_CONTAINER, counts)
	end
	return counts
end


--[[ The bank ]]--

-- Bagnon (BagBrother) remembers the bank between sessions: use it when it is there
local function ReadBagnonBank()
	local bagnon = _G.Bagnon
	local cache = bagnon and bagnon.player and bagnon.player.cache
	local bags = bagnon and bagnon.BankBags
	if type(cache) ~= "table" or type(bags) ~= "table" then return end

	local counts, known = {}, false
	for _, bag in ipairs(bags) do
		local data = cache[bag]
		if type(data) == "table" and type(data.items) == "table" then
			known = true
			for _, item in pairs(data.items) do -- "itemID", "itemID:more:link:data" or either with ";count"
				if type(item) == "string" then
					local itemID = tonumber(item:match("^(%d+)"))
					if itemID then
						counts[itemID] = (counts[itemID] or 0) + (tonumber(item:match(";(%d+)$")) or 1)
					end
				end
			end
		end
	end
	return known and counts or nil
end

local function AdoptBagnonBank(reason)
	local counts = ReadBagnonBank()
	if counts then
		ns.db.bank = counts
		ns.bankSpots = nil
		Log("bank contents taken from Bagnon (" .. reason .. "):", CountKeys(counts), "different items")
		return true
	end
end

-- spot number -> true for every quest that has an item in the bank
local function BankSpots()
	if not ns.bankSpots then
		ns.bankSpots = {}
		for itemID in pairs(ns.db.bank) do
			for _, n in ipairs(Lookup(itemID) or {}) do
				ns.bankSpots[n] = true
			end
		end
	end
	return ns.bankSpots
end

-- The bank's containers: the bank itself where the client has one, then its bags (or tabs).
-- Forever has no BANK_CONTAINER: there, container -1 is not the bank (its "empty" slots refuse
-- every item), and Bagnon leaves it out too.
local function BankContainers()
	local list = { BANK_CONTAINER }
	for bag = NumBags() + 1, NumBags() + (NUM_BANKBAGSLOTS
		or (Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumCharacterBankSlots) or 7) do
		list[#list + 1] = bag
	end
	return list
end

local function ScanBank()
	if not ns.bankOpen then return end

	local counts = {}
	local slots = 0
	for _, bag in ipairs(BankContainers()) do
		slots = slots + CountContainer(bag, counts)
	end

	if slots == 0 then -- nothing readable: keep what we knew rather than forgetting the bank
		Log("bank scan saw no slots, keeping the previous bank contents")
		return
	end

	ns.db.bank = counts
	ns.bankSpots = nil
	ns.scannedThisSession = true
	if status.bankSlots ~= slots then
		status.bankSlots = slots
		Log("bank scanned:", slots, "slots,", CountKeys(counts), "different items")
	end
end

-- One line in chat when the bank closes on items that quests in the log use: how many kinds
-- are still in there, and the first two by name. The checklist has the rest.
local function WarnLeftInBank()
	if not ns.db.opts.warn then return end

	local links = {}
	for itemID in pairs(ns.db.bank) do
		if Lookup(itemID) then
			links[#links + 1] = { id = itemID, text = ns.ItemLink(itemID) or ns.ItemName(itemID) or ("item " .. itemID) }
		end
	end
	if #links == 0 then return end

	sort(links, function(a, b) return a.id < b.id end)
	local shown = {}
	for i, entry in ipairs(links) do
		shown[i] = entry.text
	end
	print(("%sYou left %s in the bank: %s."):format(PREFIX, ns.Plural(#links, "quest item"), ns.ListWithMore(shown, 2)))
end


--[[ Moving between bank and bags ]]--

-- The only moves the addon makes, and only on the player's click in the checklist: a quest's
-- items from the open bank into the bags (Take), or the bags' quest items into the bank (Put all
-- in bank). One stack at a time, each into an empty slot of a plain container. Never between
-- bags, never on its own.

local MOVE_GAP = 0.15 -- seconds between stacks; the pace Mastercraft uses on this client
local STALLED = 2     -- seconds with no step: the run died (an error), so a new click starts it again

-- What goes into the bank first when it cannot hold everything: the owner's order.
-- "number" is an item for a quest in the log; the rest are MARKS kinds.
local DEPOSIT_GROUP = {
	access = 1, look = 1,
	number = 2, future = 2,
	again = 3,
	event = 4,
	unknown = 5, unsure = 5, wait = 5,
	safe = 6,
}
local GROUP_NAMES = { "keys and kept rewards", "quest items", "repeatable hand-ins", "seasonal items",
	"unsure and no data", "safe to destroy" }

local queue, queued = {}, {} -- stacks still to move { bag, slot, itemID, toBank, group }, and "bag:slot" -> true
local reserved = {}           -- "bag:slot" already aimed at during this run
local refused = {}            -- containers the game would not put a stack into during this run
local moving, lastStep = false, 0
local took, put = 0, 0

local function ItemAt(bag, slot)
	local info = Container.GetContainerItemInfo(bag, slot)
	if type(info) ~= "table" then return end
	local itemID = info.itemID
	if type(itemID) ~= "number" or Secret(itemID) then return end
	local locked = info.isLocked
	return itemID, not Secret(locked) and locked == true
end

local function Slots(bag)
	local ok, size = pcall(Container.GetContainerNumSlots, bag)
	return (ok and type(size) == "number" and not Secret(size)) and size or 0
end

local function BagContainers()
	local list = {}
	for bag = 0, NumBags() do
		list[#list + 1] = bag
	end
	return list
end

-- An empty slot in one of the containers that takes any item (not a profession bag), not already aimed at
local function FreeSlot(containers)
	for _, bag in ipairs(containers) do
		local family = 0
		if Container.GetContainerNumFreeSlots then
			local _, kind = Container.GetContainerNumFreeSlots(bag)
			family = (type(kind) == "number" and not Secret(kind)) and kind or 0
		end
		if family == 0 and not refused[bag] then
			for slot = 1, Slots(bag) do
				if not reserved[bag .. ":" .. slot] and not Container.GetContainerItemInfo(bag, slot) then
					return bag, slot
				end
			end
		end
	end
end

local function CursorEmpty()
	if not GetCursorInfo then return true end
	return GetCursorInfo() == nil
end

local function EndMove(message)
	local left, stuck = #queue, queue[1]
	wipe(queue)
	wipe(queued)
	wipe(reserved)
	wipe(refused)
	moving = false
	if took > 0 then
		print(("%sTook %s from the bank."):format(PREFIX, ns.Plural(took, "stack")))
	end
	if put > 0 then
		print(("%sPut %s in the bank."):format(PREFIX, ns.Plural(put, "stack")))
	end
	if message then
		local where = stuck and stuck.toBank and "in your bags" or "in the bank"
		local from = stuck and stuck.group and (" (from " .. GROUP_NAMES[stuck.group] .. " on)") or ""
		print(("%s%s: %s left %s%s."):format(PREFIX, message, ns.Plural(left, "stack"), where, from))
	end
	Log("bank moves ended:", took, "taken,", put, "put,", left, "left", message or "")
	took, put = 0, 0
	ns.RefreshList()
end

local function Step()
	lastStep = GetTime()
	if not ns.bankOpen then
		EndMove("The bank closed")
		return
	end
	local entry = queue[1]
	if not entry then
		EndMove()
		return
	end

	local itemID, locked = ItemAt(entry.bag, entry.slot)
	if itemID == entry.itemID and not locked then -- the same stack still there, and free to move
		if not CursorEmpty() then
			EndMove("Your cursor is holding something")
			return
		end
		local bag, slot = FreeSlot(entry.toBank and BankContainers() or BagContainers())
		if not bag then
			EndMove(entry.toBank and "The bank is full" or "Your bags are full")
			return
		end
		reserved[bag .. ":" .. slot] = true
		Container.PickupContainerItem(entry.bag, entry.slot)
		Container.PickupContainerItem(bag, slot)
		if not CursorEmpty() then
			-- the game refused that container ("That item doesn't go in that container"): put the
			-- stack back, aim elsewhere from now on, and try this stack again
			if ClearCursor then ClearCursor() end
			refused[bag] = true
			Log("bank move: container", bag, "refused item", entry.itemID)
			ns.After(MOVE_GAP, "bank move", Step)
			return
		elseif entry.toBank then
			put = put + 1
		else
			took = took + 1
		end
	end
	table.remove(queue, 1)
	queued[entry.bag .. ":" .. entry.slot] = nil
	ns.After(MOVE_GAP, "bank move", Step)
end

-- Adds stacks to the queue (never one twice) and starts the run. Returns how many were added.
local function Enqueue(entries)
	local added = 0
	for _, entry in ipairs(entries) do
		local key = entry.bag .. ":" .. entry.slot
		if not queued[key] then
			queued[key] = true
			queue[#queue + 1] = entry
			added = added + 1
		end
	end
	if added > 0 and (not moving or GetTime() - lastStep > STALLED) then
		moving, took, put = true, 0, 0
		Step()
	end
	return added
end

-- Moves every bank stack of the given items (itemID -> true) into the bags.
-- Returns how many stacks it queued; 0 when the bank is closed or holds none of them.
local function TakeFromBank(itemIDs)
	if not ns.bankOpen or not Container.PickupContainerItem then return 0 end
	local entries = {}
	for _, bag in ipairs(BankContainers()) do
		for slot = 1, Slots(bag) do
			local itemID = ItemAt(bag, slot)
			if itemID and itemIDs[itemID] then
				entries[#entries + 1] = { bag = bag, slot = slot, itemID = itemID }
			end
		end
	end
	return Enqueue(entries)
end

-- Which deposit group an item in the bags is in, or nil when it stays: not a quest item, or
-- needed by a quest that is ready to turn in
local function DepositGroup(itemID)
	local spots = Lookup(itemID)
	if spots then
		for _, n in ipairs(spots) do
			local slot = ns.db.slots[n]
			if slot and ns.QuestIsReady(slot.id) then return end
		end
		return DEPOSIT_GROUP.number
	end
	if IsMarkable(itemID) then
		return DEPOSIT_GROUP[Classify(itemID).kind]
	end
end

-- Moves the quest items in the bags into the bank, most useful first (DEPOSIT_GROUP), so that
-- a bank too small for all of them keeps the ones that matter. Returns how many stacks it queued.
local function PutInBank()
	if not ns.bankOpen or not Container.PickupContainerItem then return 0 end
	local entries, order = {}, 0
	for _, bag in ipairs(BagContainers()) do
		for slot = 1, Slots(bag) do
			local itemID = ItemAt(bag, slot)
			local group = itemID and DepositGroup(itemID)
			if group then
				order = order + 1
				entries[#entries + 1] = { bag = bag, slot = slot, itemID = itemID, toBank = true, group = group, order = order }
			end
		end
	end
	table.sort(entries, function(a, b)
		if a.group ~= b.group then return a.group < b.group end
		return a.order < b.order
	end)
	return Enqueue(entries)
end


--[[ Destroyed items ]]--

-- A record of what the player destroyed and what the addon was saying about it at that moment.
-- An X on an item that was still needed is a gap in the data: this is how it gets found.
-- The addon only records. It never blocks a destroy, and never destroys anything itself.

local DESTROYED_LIMIT = 50

local cursorItem, cursorHad, cursorGone -- the item last seen on the cursor, how many the player had, when it left

local function Held(itemID)
	return (CountBags()[itemID] or 0) + (ns.db.bank[itemID] or 0)
end

-- Called whenever the cursor may have changed: the game only says an item is destroyed, not which
local function NoteCursor()
	if not ns.db then return end
	local kind, itemID
	if GetCursorInfo then
		kind, itemID = GetCursorInfo()
	end
	if not Secret(kind) and kind == "item" and type(itemID) == "number" and not Secret(itemID) then
		if cursorItem ~= itemID or cursorGone then
			cursorItem, cursorHad, cursorGone = itemID, Held(itemID), nil
		end
	elseif cursorItem and not cursorGone then
		cursorGone = GetTime()
	end
end

-- What the addon says about an item right now: its quests' numbers, or its mark
local function Verdict(itemID)
	local slots = Lookup(itemID)
	if slots then
		local spots, parts = {}, {}
		for i, n in ipairs(slots) do
			local slot = ns.db.slots[n]
			spots[n] = slot and slot.id
			parts[i] = ("#%d %s (quest %s)"):format(n, tostring(slot and slot.title), tostring(slot and slot.id))
		end
		return "number", table.concat(parts, ", "), ns.db.opts.bags and true or false, spots
	end
	if IsMarkable(itemID) then
		local class = Classify(itemID)
		return class.kind, class.states or "", ns.db.opts.unknown and MARKS[class.kind] ~= nil or false
	end
end

-- One record as a line of text, for the log and /why dump
local function DestroyedLine(entry)
	return ("%s  %sx %s %s, %s left | it showed: %s%s%s"):format(tostring(entry.time),
		entry.count and tostring(entry.count) or "?", tostring(entry.id), tostring(entry.name), tostring(entry.left),
		entry.mark == "number" and "a quest number" or tostring(entry.mark),
		entry.detail and entry.detail ~= "" and (" - " .. tostring(entry.detail)) or "",
		entry.shown and "" or " (not drawn: that stamp is switched off, or was still loading)")
end

-- Runs after the game's DeleteCursorItem: the item that was on the cursor is gone
local function OnDestroy()
	NoteCursor()
	local itemID, had = cursorItem, cursorHad or 0
	local fresh = itemID and (not cursorGone or GetTime() - cursorGone < 1)
	cursorItem, cursorHad, cursorGone = nil, nil, nil
	if not fresh or not ns.db then return end

	local mark, detail, shown, spots = Verdict(itemID)
	if not mark then return end -- not an item this addon says anything about

	-- the bags catch up a moment later: then it is known how many went, and whether any are left
	ns.After(1.5, "destroyed item", function()
		local left = Held(itemID)
		local entry = {
			time = date("%Y-%m-%d %H:%M"), id = itemID, name = ns.ItemName(itemID),
			count = had > left and had - left or nil, left = left,
			mark = mark, detail = detail, shown = shown,
		}
		local list = ns.db.destroyed
		list[#list + 1] = entry
		while #list > DESTROYED_LIMIT do
			table.remove(list, 1)
		end
		Log("destroyed", DestroyedLine(entry))

		if left == 0 and spots then
			ns.NoteDestroyed(itemID, spots)
		end
		ns.RefreshList()
	end)
end

local destroyHooked

local function HookDestroy()
	if destroyHooked or not DeleteCursorItem then return end
	destroyHooked = true
	hooksecurefunc("DeleteCursorItem", Safe("destroyed item", OnDestroy))
	Log("destroyed items are recorded")
end


-- Shared with the other files
ns.NoteCursor = NoteCursor
ns.HookDestroy = HookDestroy
ns.DestroyedLine = DestroyedLine
ns.RefreshButtons = RefreshButtons
ns.SIZE_ORDER = SIZE_ORDER
ns.StampSize = StampSize
ns.CountBags = CountBags
ns.BankSpots = BankSpots
ns.HookBagnon = HookBagnon
ns.HookBlizzard = HookBlizzard
ns.AdoptBagnonBank = AdoptBagnonBank
ns.ScanBank = ScanBank
ns.WarnLeftInBank = WarnLeftInBank
ns.TakeFromBank = TakeFromBank
ns.PutInBank = PutInBank
