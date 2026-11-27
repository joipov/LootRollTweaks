local _, ns = ...

local Settings = Settings
local CreateSettingsButtonInitializer = CreateSettingsButtonInitializer
local MinimalSliderWithSteppersMixin = MinimalSliderWithSteppersMixin

function ns.OpenSettings()
	if not ns.settingsCategory then
		ns.InitOptions()
	end
	if not ns.settingsCategory then
		ns.Print("Couldn't open settings.")
		return
	end
	Settings.OpenToCategory(ns.settingsCategory:GetID())
end

function _G.LootRollTweaks_OnAddonCompartmentClick()
	ns.OpenSettings()
end

function _G.LootRollTweaks_OnAddonCompartmentEnter(_, owner)
	if not GameTooltip then
		return
	end
	GameTooltip:SetOwner(owner or UIParent, "ANCHOR_LEFT")
	GameTooltip:AddLine(ns.TITLE)
	GameTooltip:AddLine("Click for settings.", 1, 1, 1)
	GameTooltip:Show()
end

function _G.LootRollTweaks_OnAddonCompartmentLeave()
	if GameTooltip then
		GameTooltip:Hide()
	end
end

function ns.InitOptions()
	if ns.settingsCategory or not ns.db then
		return
	end

	local category = Settings.RegisterVerticalLayoutCategory(ns.TITLE)
	ns.settingsCategory = category

	local function AddCheckbox(var, key, label, tooltip, onChanged)
		local setting = Settings.RegisterAddOnSetting(
			category,
			var,
			key,
			ns.db,
			Settings.VarType.Boolean,
			label,
			ns.defaults[key]
		)
		if onChanged then
			setting:SetValueChangedCallback(onChanged)
		end
		local checkbox = Settings.CreateCheckbox(category, setting, tooltip)
		return checkbox, setting
	end

	local enabledCheckbox, enabledSetting = AddCheckbox(
		"LRT_ENABLED",
		"enabled",
		"Enable Loot Roll Tweaks",
		"Move the Need / Greed windows and show who rolled under each one.",
		function()
			ns.SetEnabled()
		end
	)
	AddCheckbox(
		"LRT_SHOW_MINIMAP",
		"showMinimapButton",
		"Minimap button",
		"Button on the minimap. Opens settings.",
		function()
			ns.UpdateMinimapButton()
		end
	)
	local listsCheckbox = AddCheckbox(
		"LRT_SHOW_LISTS",
		"showLists",
		"Show roll lists",
		"Who Need / Greed / Passed, their rolls, and who won, under each window.",
		function()
			ns.ApplyLayout()
		end
	)
	local lockCheckbox, lockSetting = AddCheckbox(
		"LRT_LOCK",
		"lockPosition",
		"Lock position",
		"Turn this off to drag the handle and place the roll windows. Right-click is not used; lock from settings or /lrt unlock.",
		function()
			ns.ApplyLock()
		end
	)
	ns.lockSetting = lockSetting

	local scaleSetting = Settings.RegisterAddOnSetting(
		category,
		"LRT_SCALE",
		"scale",
		ns.db,
		Settings.VarType.Number,
		"Scale",
		ns.defaults.scale
	)
	scaleSetting:SetValueChangedCallback(function()
		ns.db.scale = math.floor((ns.db.scale * 20) + 0.5) / 20
		if ns.db.scale < 0.5 then
			ns.db.scale = 0.5
		elseif ns.db.scale > 2 then
			ns.db.scale = 2
		end
		ns.PlaceHandle()
		ns.ApplyLayout()
	end)
	local scaleOptions = Settings.CreateSliderOptions(0.5, 2, 0.05)
	scaleOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		return string.format("%.0f%%", value * 100)
	end)
	local scaleSlider = Settings.CreateSlider(
		category,
		scaleSetting,
		scaleOptions,
		"Size of the Need / Greed windows and the lists under them."
	)

	local resetInitializer = CreateSettingsButtonInitializer(
		"Reset position",
		"Reset",
		function()
			ns.ResetPosition()
		end,
		"Put the roll windows back at the default spot.",
		true
	)
	local layout = SettingsPanel:GetLayout(category)
	layout:AddInitializer(resetInitializer)

	local function MasterEnabled()
		return enabledSetting:GetValue()
	end
	-- The Minimap button row stays live while the addon is off (house style).
	for _, control in ipairs({ listsCheckbox, lockCheckbox, scaleSlider, resetInitializer }) do
		control:SetParentInitializer(enabledCheckbox, MasterEnabled)
	end

	Settings.RegisterAddOnCategory(category)
end

local function PrintHelp()
	ns.Print("/lrt opens settings. /lrt unlock toggles the drag handle. /lrt reset restores the default spot. /lrt test shows sample rolls.")
end

_G.SLASH_LRT1 = "/lrt"
_G.SLASH_LRT2 = "/lootroll"
_G.SlashCmdList.LRT = function(msg)
	msg = (msg and msg:match("^%s*(.-)%s*$") or ""):lower()
	if msg == "help" then
		PrintHelp()
		return
	end
	if msg == "settings" or msg == "config" or msg == "opt" then
		ns.OpenSettings()
		return
	end
	if msg == "unlock" then
		if not ns.db then
			return
		end
		local nextValue = not ns.db.lockPosition
		if ns.lockSetting then
			ns.lockSetting:SetValue(nextValue)
		else
			ns.db.lockPosition = nextValue
			ns.ApplyLock()
		end
		if ns.db.lockPosition then
			ns.Print("Position locked.")
		else
			ns.Print("Position unlocked. Drag the purple handle.")
		end
		return
	end
	if msg == "reset" then
		ns.ResetPosition()
		ns.Print("Position reset.")
		return
	end
	if msg == "test" then
		if ns.testMode then
			ns.ClearTestDrops()
			ns.Print("Sample rolls cleared.")
			return
		end
		ns.SetTestDrops()
		ns.Print("Showing sample rolls. /lrt test again clears them.")
		return
	end
	if msg ~= "" then
		PrintHelp()
		return
	end
	ns.OpenSettings()
end
