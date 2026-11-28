-- Lua 5.1, explicit WoW globals. Same layout in every Joipov addon.
std = "lua51"
max_line_length = false
self = false

exclude_files = {
	".release/",
	".annotations/",
	"assets/",
}

files["tests/"] = {
	std = "lua51",
	globals = {
		"issecretvalue",
		"canaccessvalue",
		"issecrettable",
		"canaccesstable",
		"C_AddOns",
		"C_LootHistory",
		"C_Timer",
		"Enum",
		"Constants",
		"GetTime",
		"UnitName",
		"UnitClass",
		"GetNumGroupMembers",
		"IsInRaid",
		"GetLootRollItemLink",
		"GetActiveLootRollIDs",
		"GetLootRollItemInfo",
		"GetLootRollTimeLeft",
		"GetItemIcon",
		"print",
	},
}

globals = {
	"LootRollTweaksDB",
	"LootRollTweaks_OnAddonCompartmentClick",
	"LootRollTweaks_OnAddonCompartmentEnter",
	"LootRollTweaks_OnAddonCompartmentLeave",
	"SLASH_LRT1",
	"SLASH_LRT2",
	SlashCmdList = { fields = { "LRT" } },
}

read_globals = {
	"issecretvalue",
	"canaccessvalue",
	"issecrettable",
	"canaccesstable",

	"C_AddOns",
	"C_LootHistory",
	"C_Timer",
	"Enum",
	"Constants",
	"LibStub",

	"CreateFrame",
	"hooksecurefunc",
	"GetTime",
	"UnitName",
	"UnitClass",
	"GetNumGroupMembers",
	"IsInRaid",
	"GetLootRollItemLink",
	"GetActiveLootRollIDs",
	"GetLootRollItemInfo",
	"GetLootRollTimeLeft",
	"GetItemIcon",
	"RAID_CLASS_COLORS",
	"ITEM_QUALITY_COLORS",
	"GameFontNormal",
	"NUM_GROUP_LOOT_FRAMES",
	"UIPARENT_MANAGED_FRAME_POSITIONS",
	"GroupLootContainer_Update",
	"GroupLootContainer_RemoveFrame",
	"GroupLootFrame_OnShow",
	"AlertFrame",
	"LootAlertSystem",
	"LootWonAlertFrame_SetUp",
	"UIParent",
	"GameTooltip",
	"GetCursorPosition",
	"Minimap",

	"Settings",
	"SettingsPanel",
	"CreateSettingsButtonInitializer",
	"MinimalSliderWithSteppersMixin",
	"GameFontHighlightSmall",

	"print",
}
