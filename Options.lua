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

-- Number boxes by settings row. Blizzard shares its row frames between addons,
-- so the box is not stored on the frame.
local pixelBoxes = {}

function ns.InitOptions()
	if ns.settingsCategory or not ns.db then
		return
	end

	local category = Settings.RegisterVerticalLayoutCategory(ns.TITLE)
	ns.settingsCategory = category
	local optionSettings = {}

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
		optionSettings[key] = setting
		local checkbox = Settings.CreateCheckbox(category, setting, tooltip)
		return checkbox, setting
	end

	local _, enabledSetting = AddCheckbox(
		"LRT_ENABLED",
		"enabled",
		"Enable Loot Roll Tweaks",
		"Move the Need / Greed windows and show who rolled under each one.",
		function()
			ns.SetEnabled()
		end
	)

	-- Grey while the addon is off. Do not indent: SetParentInitializer makes
	-- the next live row (Minimap) look like the parent of Lock, X, Y, etc.
	local function GateOn(initializer)
		if not initializer then
			return
		end
		if initializer.AddModifyPredicate then
			initializer:AddModifyPredicate(function()
				return enabledSetting:GetValue()
			end)
		end
		if initializer.AddEvaluateStateCVar then
			initializer:AddEvaluateStateCVar("LRT_ENABLED")
		end
	end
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
		"Drag either area while this is off. Type X and Y here or on an unlocked mover. Sample rolls and a You Won toast show where they will sit. Right-click a mover to lock.",
		function()
			ns.ApplyLock()
		end
	)
	ns.lockSetting = lockSetting

	local function AddPixelSetting(var, key, label, tooltip, lo, hi)
		local setting = Settings.RegisterAddOnSetting(
			category,
			var,
			key,
			ns.db,
			Settings.VarType.Number,
			label,
			ns.defaults[key]
		)
		setting:SetValueChangedCallback(function()
			ns.db[key] = math.floor((tonumber(ns.db[key]) or ns.defaults[key]) + 0.5)
			if ns.db[key] < lo then
				ns.db[key] = lo
			elseif ns.db[key] > hi then
				ns.db[key] = hi
			end
			if ns.ApplyPosition then
				ns.ApplyPosition()
			end
		end)
		optionSettings[key] = setting
		local control
		local initializer
		if Settings.CreateElementInitializer then
			initializer = Settings.CreateElementInitializer("SettingsListElementTemplate", {
				name = label,
				tooltipText = tooltip,
			})
		end
		if initializer and initializer.InitFrame then
			local origInit = initializer.InitFrame
			function initializer:InitFrame(frame)
				if not frame.cbrHandles and Settings.CreateCallbackHandleContainer then
					frame.cbrHandles = Settings.CreateCallbackHandleContainer()
				end
				origInit(self, frame)
				local box = pixelBoxes[frame]
				if not box then
					box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
					box:SetAutoFocus(false)
					box:SetSize(70, 20)
					box:SetMaxLetters(7)
					box:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
					box:SetFontObject(GameFontHighlightSmall)
					box:SetJustifyH("CENTER")
					pixelBoxes[frame] = box
				end
				-- The settings list reuses row frames, so bind this row every time.
				local function Commit()
					local n = tonumber(box:GetText())
					if type(n) == "number" and n == n then
						n = math.floor(n + 0.5)
						if n < lo then
							n = lo
						elseif n > hi then
							n = hi
						end
						setting:SetValue(n)
					else
						box:SetText(tostring(ns.db[key]))
					end
				end
				box:SetScript("OnEnterPressed", function()
					Commit()
					box:ClearFocus()
				end)
				box:SetScript("OnEscapePressed", function()
					box.reverting = true
					box:SetText(tostring(ns.db[key]))
					box:ClearFocus()
					box.reverting = false
				end)
				box:SetScript("OnEditFocusLost", function()
					if box.reverting then
						return
					end
					Commit()
				end)
				box:Show()
				if not box:HasFocus() then
					box:SetText(tostring(ns.db[key]))
				end
			end
			function initializer:Resetter(frame)
				if frame.cbrHandles then
					frame.cbrHandles:Unregister()
				end
				if pixelBoxes[frame] then
					pixelBoxes[frame]:Hide()
				end
			end
			local layout = SettingsPanel:GetLayout(category)
			layout:AddInitializer(initializer)
			control = initializer
		else
			local options = Settings.CreateSliderOptions(lo, hi, 1)
			options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
				return string.format("%.0f", value)
			end)
			control = Settings.CreateSlider(category, setting, options, tooltip)
		end
		return control, setting
	end

	local xControl, xSetting = AddPixelSetting(
		"LRT_X",
		"x",
		"X",
		"Horizontal offset in pixels. You can also type this on the unlocked mover.",
		-2000,
		2000
	)
	local yControl, ySetting = AddPixelSetting(
		"LRT_Y",
		"y",
		"Y",
		"Vertical offset in pixels. You can also type this on the unlocked mover.",
		-2000,
		2000
	)
	ns.xSetting = xSetting
	ns.ySetting = ySetting

	local wonXControl, wonXSetting = AddPixelSetting(
		"LRT_WON_X",
		"wonX",
		"Won X",
		"Horizontal offset of the You Won toast, in pixels. You can also type this on the unlocked You Won mover.",
		-2000,
		2000
	)
	local wonYControl, wonYSetting = AddPixelSetting(
		"LRT_WON_Y",
		"wonY",
		"Won Y",
		"Vertical offset of the You Won toast, in pixels. You can also type this on the unlocked You Won mover.",
		-2000,
		2000
	)
	ns.wonXSetting = wonXSetting
	ns.wonYSetting = wonYSetting

	local scaleSetting = Settings.RegisterAddOnSetting(
		category,
		"LRT_SCALE",
		"scale",
		ns.db,
		Settings.VarType.Number,
		"Scale",
		ns.defaults.scale
	)
	optionSettings.scale = scaleSetting
	scaleSetting:SetValueChangedCallback(function()
		ns.db.scale = math.floor((ns.db.scale * 20) + 0.5) / 20
		if ns.db.scale < 0.5 then
			ns.db.scale = 0.5
		elseif ns.db.scale > 2 then
			ns.db.scale = 2
		end
		ns.PlaceHandle()
		ns.PlaceWonHandle()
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
		"Size of the Need / Greed windows, the lists under them, and the You Won toast."
	)

	local lingerSetting = Settings.RegisterAddOnSetting(
		category,
		"LRT_LINGER",
		"linger",
		ns.db,
		Settings.VarType.Number,
		"Keep window after roll",
		ns.defaults.linger
	)
	optionSettings.linger = lingerSetting
	lingerSetting:SetValueChangedCallback(function()
		ns.db.linger = ns.ClampLinger(ns.db.linger)
		if ns.ApplyLayout then
			ns.ApplyLayout()
		end
	end)
	local lingerOptions = Settings.CreateSliderOptions(0, 60, 1)
	lingerOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		return string.format("%.0fs", value)
	end)
	local lingerSlider = Settings.CreateSlider(
		category,
		lingerSetting,
		lingerOptions,
		"After you click, the window stays until someone wins, then this many more seconds. 0 hides it as soon as the roll finishes."
	)

	local resetInitializer = CreateSettingsButtonInitializer(
		"Reset position",
		"Reset",
		function()
			ns.ResetPosition()
		end,
		"Put the roll windows and the You Won toast back at their default spots.",
		true
	)
	local layout = SettingsPanel:GetLayout(category)
	layout:AddInitializer(resetInitializer)
	layout:AddInitializer(CreateSettingsButtonInitializer(
		"Reset settings",
		"Reset",
		function()
			ns.ResetAllSettings()
		end,
		"Restore Loot Roll Tweaks settings to their defaults, including both positions.",
		true
	))

	GateOn(listsCheckbox)
	GateOn(lockCheckbox)
	GateOn(xControl)
	GateOn(yControl)
	GateOn(wonXControl)
	GateOn(wonYControl)
	GateOn(scaleSlider)
	GateOn(lingerSlider)

	AddCheckbox(
		"LRT_SHOW_MINIMAP",
		"showMinimapButton",
		"Minimap button",
		"Button on the minimap. Opens settings. Stays available when the addon is off.",
		function()
			ns.UpdateMinimapButton()
		end
	)

	ns.AddProfileShareButtons(category)

	Settings.RegisterAddOnCategory(category)

	function ns.ResetAllSettings()
		local db = ns.db
		local defaults = ns.defaults
		if not db or not defaults then
			return
		end
		for key, setting in pairs(optionSettings) do
			local value = defaults[key]
			if value ~= nil and setting:GetValue() ~= value then
				setting:SetValue(value)
			end
		end
		-- Dragging also changes the anchor points, which have no setting.
		ns.ResetPosition()
		ns.Print("Settings reset.")
	end
end

local function PrintHelp()
	ns.Print("/lrt opens settings. /lrt unlock shows the drag areas. Type X and Y on a mover or in settings. Right-click one to lock. /lrt reset restores both default spots. /lrt defaults restores every setting. /lrt test shows sample rolls and a You Won toast.")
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
			ns.Print("Position unlocked. Drag either area or type X and Y. Right-click a mover to lock.")
		end
		return
	end
	if msg == "reset" then
		ns.ResetPosition()
		ns.Print("Position reset.")
		return
	end
	if msg == "defaults" then
		ns.InitOptions()
		if ns.ResetAllSettings then
			ns.ResetAllSettings()
		end
		return
	end
	if msg == "test" then
		if ns.db and ns.db.lockPosition then
			if ns.lockSetting then
				ns.lockSetting:SetValue(false)
			else
				ns.db.lockPosition = false
				ns.ApplyLock()
			end
		end
		ns.SetTestDrops()
		if ns.ShowTestWonToast then
			ns.ShowTestWonToast()
		end
		ns.Print("Showing sample rolls and a You Won toast. Drag either area or type X and Y. Right-click a mover to lock.")
		return
	end
	if msg ~= "" then
		PrintHelp()
		return
	end
	ns.OpenSettings()
end
