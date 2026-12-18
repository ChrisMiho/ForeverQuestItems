--[[
	Adds the quest, zone and reason to item tooltips.
--]]

local _, ns = ...
if ns.disabled then return end -- unsupported client, see Util.lua

local Log, Safe, Secret, status, EventName = ns.Log, ns.Safe, ns.Secret, ns.status, ns.EventName
local QuestLabel, Classify, IsMarkable, MARKS = ns.QuestLabel, ns.Classify, ns.IsMarkable, ns.MARKS
local Describe, Lookup = ns.Describe, ns.Lookup

local DOT, VERDICT = ns.DOT, ns.VERDICT

-- a headline: the verdict in its color, then the reason
local function Head(color, verdict, reason)
	return "|cff" .. color .. verdict .. "|r" .. DOT .. reason
end

-- the quest's name alone: Classify adds the zone in brackets after it
local function Quest(label)
	return (label:gsub(" |cffffd100%(.-%)|r$", ""))
end

local function AddTooltipLines(tooltip, itemID)
	if not ns.db or type(itemID) ~= "number" or Secret(itemID) then return end

	local slots = Lookup(itemID)
	if slots then
		for _, n in ipairs(slots) do
			local title, facts = Describe(n, itemID)
			tooltip:AddLine(title)
			if facts then
				tooltip:AddLine(facts)
			end
		end
		tooltip:Show()
	elseif ns.db.opts.unknown and IsMarkable(itemID) then
		local class = Classify(itemID)
		local mark = MARKS[class.kind]
		if not mark then
			tooltip:AddLine("|cff999999Quest item" .. DOT .. "still checking the quest database|r")
		else
			tooltip:AddLine(class.starts and Head("ffd100", VERDICT.keep, "it starts a quest")
				or class.dropped and Head("ffd100", VERDICT.keep, "from a quest you abandoned")
				or class.chain and Head("ffd100", VERDICT.keep, "a later quest in the same chain isn't finished")
				or class.leftover and (class.twin and Head("ff9a3c", VERDICT.unsure, "left over from a quest you turned in")
					or ("|cffff9a3c" .. VERDICT.probably .. " to destroy|r"))
				or class.closed and Head("ff9a3c", VERDICT.unsure, "its quests aren't open to your race or class")
				or class.confirmed and Head("ff3030", VERDICT.safe, "confirmed by players")
				or mark.tip)
		end
		for i = 1, math.min(class.quests and #class.quests or 0, 3) do
			local line = (class.reward and "Reward from " or "") .. QuestLabel(class.quests[i])
			local event = class.kind == "event" and EventName(class.quests[i])
			if event then
				line = line .. " |cffd580ff[" .. event .. "]|r"
			end
			tooltip:AddLine("   |cffffffff" .. line .. "|r")
		end
		if class.from then
			tooltip:AddLine("   |cffaaaaaaLeft over from " .. Quest(class.from) .. " (turned in)|r")
		end
		if class.leftover then
			tooltip:AddLine("   |cffaaaaaaLeft over from " .. Quest(class.label) .. " (turned in)|r")
		elseif class.label or class.note then
			tooltip:AddLine("   |cffffffff" .. (class.label or class.note) .. "|r")
		end
		if class.lookCollected then
			tooltip:AddLine("   |cffaaaaaaA quest reward, but its look is already in your collection.|r")
		end
		if class.leftover then
			tooltip:AddLine(class.twin and "   |cffaaaaaaAnother item has the same name, so it may be used again.|r"
				or "   |cffaaaaaaNothing confirms that a later quest won't use it.|r")
		end
		tooltip:Show()
	end
end

local function HookTooltip()
	if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
		status.tooltip = "data processor"
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Safe("tooltip", function(tooltip, data)
			if tooltip == GameTooltip and data then
				AddTooltipLines(tooltip, data.id)
			end
		end))
	elseif GameTooltip:HasScript("OnTooltipSetItem") then
		status.tooltip = "OnTooltipSetItem"
		GameTooltip:HookScript("OnTooltipSetItem", Safe("tooltip", function(tooltip)
			local _, link = tooltip:GetItem()
			if type(link) == "string" and not Secret(link) then
				AddTooltipLines(tooltip, tonumber(link:match("item:(%d+)")))
			end
		end))
	end
	Log("tooltip hook:", status.tooltip)
end


-- Shared with the other files
ns.HookTooltip = HookTooltip
