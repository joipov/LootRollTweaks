local ADDON_NAME, ns = ...

-- Single event frame. API work at load is only this frame plus ADDON_LOADED.

local eventFrame = CreateFrame("Frame")
local handlers = {}

local LOOT_EVENTS = {
	"START_LOOT_ROLL",
	"CANCEL_LOOT_ROLL",
	"CANCEL_ALL_LOOT_ROLLS",
	"LOOT_HISTORY_UPDATE_DROP",
	"LOOT_ITEM_ROLL_WON",
	"SHOW_LOOT_TOAST",
	"PLAYER_ENTERING_WORLD",
}

local function AddOnLoaded(name)
	if type(C_AddOns) ~= "table" or type(C_AddOns.IsAddOnLoaded) ~= "function" then
		return false
	end
	local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
	return ok and loaded == true
end

function ns.WarnConflicts()
	if AddOnLoaded("Need") then
		ns.Print("Disable Need. Loot Roll Tweaks already shows who rolled.")
	end
	if AddOnLoaded("LootRollMover") then
		ns.Print("Disable LootRollMover. Loot Roll Tweaks already moves the roll windows.")
	end
end

function handlers.ADDON_LOADED(name)
	if name ~= ADDON_NAME then
		return
	end
	eventFrame:UnregisterEvent("ADDON_LOADED")
	local saved = _G.LootRollTweaksDB
	_G.LootRollTweaksDB = ns.LoadDB(saved)
	ns.db = _G.LootRollTweaksDB
	if ns.firstRun then
		ns.ImportLootRollMover(ns.db, _G.LRMDB)
	end
	ns.InitHooks()
	ns.InitOptions()
	eventFrame:RegisterEvent("PLAYER_LOGIN")
	for i = 1, #LOOT_EVENTS do
		pcall(eventFrame.RegisterEvent, eventFrame, LOOT_EVENTS[i])
	end
end

function handlers.PLAYER_LOGIN()
	ns.CreateMinimapButton()
	ns.SetEnabled()
	ns.Welcome()
	ns.WarnConflicts()
end

function handlers.START_LOOT_ROLL(rollID, rollTime)
	ns.OnStartRoll(rollID, rollTime)
end

function handlers.CANCEL_LOOT_ROLL(rollID)
	ns.OnRollClosed(rollID)
end

function handlers.CANCEL_ALL_LOOT_ROLLS()
	ns.OnRollClosed(nil, true)
end

function handlers.LOOT_HISTORY_UPDATE_DROP(enc, key)
	ns.OnHistoryDrop(enc, key)
end

function handlers.LOOT_ITEM_ROLL_WON()
	if ns.PlaceWonToasts then
		ns.PlaceWonToasts()
	end
	if ns.RefreshMover then
		ns.RefreshMover()
	end
end

function handlers.SHOW_LOOT_TOAST()
	if ns.PlaceWonToasts then
		ns.PlaceWonToasts()
	end
	if ns.RefreshMover then
		ns.RefreshMover()
	end
end

function handlers.PLAYER_ENTERING_WORLD()
	ns.RestoreOpenRolls()
	ns.ApplyLayout()
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local handler = handlers[event]
	if handler then
		handler(...)
	end
end)
eventFrame:RegisterEvent("ADDON_LOADED")
