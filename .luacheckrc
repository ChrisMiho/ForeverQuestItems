std = "lua51"
max_line_length = 120
codes = true

exclude_files = {
	".release/",
	".lua/",      -- Lua installed by CI (leafo/gh-actions-lua)
	".luarocks/", -- LuaRocks installed by CI (leafo/gh-actions-luarocks)
	".luacheckrc",
	"scripts/", -- the smoke test fakes the game's globals on purpose
}

-- Globals this addon creates
globals = {
	"WhyDoIHaveThisItemDB",
	"WhyDoIHaveThisItem_OnAddonCompartmentClick",
	"WhyDoIHaveThisItem_OnAddonCompartmentEnter",
	"WhyDoIHaveThisItem_OnAddonCompartmentLeave",
	"SlashCmdList",
	"SLASH_WHYDOIHAVETHISITEM1",
	"SLASH_WHYDOIHAVETHISITEM2",
}

-- WoW API this addon reads. Add each new API here as it is used,
-- so a typo in an API name fails lint instead of failing in game.
read_globals = {
	"BANK_CONTAINER",
	"BankFrameItemButton_Update",
	"C_AddOns",
	"C_Container",
	"C_Item",
	"C_Map",
	"C_QuestLog",
	"C_Timer",
	"C_TransmogCollection",
	"ChatEdit_InsertLink",
	"ChatFontNormal",
	"Constants",
	"CreateColor",
	"ClearCursor",
	"ContainerFrame_Update",
	"CreateFrame",
	"DeleteCursorItem",
	"Enum",
	"GameFontHighlightLarge",
	"GameTooltip",
	"GetBuildInfo",
	"GetCursorInfo",
	"GetCursorPosition",
	"GetItemInfo",
	"GetItemInfoInstant",
	"GetLibQuestieDB",
	"GetLocale",
	"GetNumQuestLogEntries",
	"GetQuestLogTitle",
	"GetRealZoneText",
	"GetTime",
	"ITEM_QUALITY_COLORS",
	"InterfaceOptions_AddCategory",
	"IsQuestFlaggedCompleted",
	"IsShiftKeyDown",
	"KEYRING_CONTAINER",
	"Minimap",
	"NUM_BAG_SLOTS",
	"NUM_BANKBAGSLOTS",
	"NUM_TOTAL_EQUIPPED_BAG_SLOTS",
	"QuestLogQuests_Update",
	"QuestLog_Update",
	"STANDARD_TEXT_FONT",
	"Settings",
	"TooltipDataProcessor",
	"UIParent",
	"UISpecialFrames",
	"UnitClass",
	"UnitRace",
	"WOW_PROJECT_ID",
	"date",
	"debugstack",
	"hooksecurefunc",
	"issecretvalue",
	"sort",
	"strtrim",
	"tContains",
	"tinsert",
	"wipe",
}

-- One item per line reads better than wrapped lines
files["KnownItems.lua"] = {
	max_line_length = false,
}
