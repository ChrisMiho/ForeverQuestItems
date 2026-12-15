--[[
	The words the addon shows the player, in one place: the chat prefix, the
	verdict names, and the small helpers that build counts and lists.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local CHAT = "|cffffd100Why?|r "
local DOT = " \194\183 " -- space, middle dot, space

local VERDICT = {
	safe = "Safe to destroy",
	probably = "Probably safe",
	keep = "Keep",
	unsure = "Not sure",
	nodata = "No data",
}

-- "1 quest", "2 quests"; pass `many` when adding an s is wrong
local function Plural(count, one, many)
	return count .. " " .. (count == 1 and one or many or one .. "s")
end

-- the non-empty strings, joined with a middle dot
local function JoinFacts(list)
	local parts = {}
	for _, text in ipairs(list) do
		if text ~= "" then parts[#parts + 1] = text end
	end
	return table.concat(parts, DOT)
end

-- "A", "A and B", "A, B and 2 more": the first `shown` items, then how many were left out
local function ListWithMore(items, shown)
	local total = #items
	if total <= shown then
		if total <= 1 then return items[1] or "" end
		return table.concat(items, ", ", 1, total - 1) .. " and " .. items[total]
	end
	return table.concat(items, ", ", 1, shown) .. " and " .. (total - shown) .. " more"
end

ns.CHAT = CHAT
ns.DOT = DOT
ns.VERDICT = VERDICT
ns.Plural = Plural
ns.JoinFacts = JoinFacts
ns.ListWithMore = ListWithMore
