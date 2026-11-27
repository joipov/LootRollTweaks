local _, ns = ...

-- Compact roll lists hung under GroupLootFrame. This file never SetPoint
-- the loot windows; Layout.lua owns those points.

local ROW_HEIGHT = 14
local LIST_PAD = 4
local LIST_WIDTH = 256

local pool = {}
local used = {}

local KIND_COLOR = {
	need = "|cffff7d0a",
	transmog = "|cffc41fcd",
	greed = "|cffffd100",
	pass = "|cff888888",
	waiting = "|cffaaaaaa",
}

local function ClassColor(name, class)
	local colors = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
	if type(colors) == "table" then
		local r = ns.ReadableNumber(colors.r)
		local g = ns.ReadableNumber(colors.g)
		local b = ns.ReadableNumber(colors.b)
		if r and g and b then
			return string.format(
				"|cff%02x%02x%02x%s|r",
				math.floor(r * 255 + 0.5),
				math.floor(g * 255 + 0.5),
				math.floor(b * 255 + 0.5),
				name
			)
		end
	end
	return name
end

local function KindText(kind)
	local label = ns.KindLabel(kind)
	local color = KIND_COLOR[kind] or "|cffffffff"
	return color .. label .. "|r"
end

local function RowText(player)
	local name = ClassColor(player.name or "?", player.class)
	if player.winner then
		name = name .. " |cffffd100won|r"
	end
	local kind = KindText(player.kind or ns.KIND_WAITING)
	local roll = player.roll and tostring(player.roll) or ""
	if roll ~= "" then
		return name .. "  " .. kind .. "  " .. roll
	end
	return name .. "  " .. kind
end

local function EnsureRows(list, count)
	list.rows = list.rows or {}
	while #list.rows < count do
		local fs = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetJustifyH("LEFT")
		fs:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_PAD, -LIST_PAD - (#list.rows * ROW_HEIGHT))
		fs:SetPoint("RIGHT", list, "RIGHT", -LIST_PAD, 0)
		list.rows[#list.rows + 1] = fs
	end
end

local function CreateList()
	local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	frame:SetWidth(LIST_WIDTH)
	frame:SetFrameStrata("HIGH")
	frame:SetFrameLevel(20)
	if frame.SetBackdrop then
		frame:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			edgeSize = 1,
		})
		frame:SetBackdropColor(0, 0, 0, 0.75)
		frame:SetBackdropBorderColor(0.2, 0.2, 0.2, 0.9)
	end
	frame.rows = {}
	frame:EnableMouse(true)
	frame:SetScript("OnMouseUp", function(self, button)
		if button ~= "RightButton" or not self.canDismiss or not self.drop then
			return
		end
		if ns.DismissDrop then
			ns.DismissDrop(self.drop)
		end
	end)
	return frame
end

local function Acquire()
	for i = 1, #pool do
		local frame = pool[i]
		if not frame.inUse then
			frame.inUse = true
			used[#used + 1] = frame
			return frame
		end
	end
	local frame = CreateList()
	frame.inUse = true
	pool[#pool + 1] = frame
	used[#used + 1] = frame
	return frame
end

local function ReleaseAll()
	for i = 1, #used do
		local frame = used[i]
		frame.inUse = false
		frame.drop = nil
		frame.canDismiss = false
		frame:Hide()
		frame:ClearAllPoints()
	end
	used = {}
end

function ns.HideLists()
	ReleaseAll()
end

local function ListHeight(drop)
	local players = drop and ns.SortPlayers(drop.players) or {}
	local rows = #players
	if rows == 0 then
		rows = 1
	end
	return LIST_PAD * 2 + rows * ROW_HEIGHT
end

local function FillList(frame, drop)
	local players = ns.SortPlayers(drop.players)
	local rows = #players
	if rows == 0 then
		rows = 1
	end
	EnsureRows(frame, rows)
	frame:SetHeight(ListHeight(drop))
	for i = 1, #frame.rows do
		local fs = frame.rows[i]
		local player = players[i]
		if player then
			fs:SetText(RowText(player))
			fs:Show()
		elseif i == 1 then
			fs:SetText("|cffaaaaaaWaiting for rolls…|r")
			fs:Show()
		else
			fs:SetText("")
			fs:Hide()
		end
	end
	frame.drop = drop
	if ns.db then
		frame:SetScale(ns.db.scale)
	end
	frame:Show()
end

local function HangUnder(list, parent)
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -2)
	list:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -2)
end

function ns.ListHeightForDrop(drop)
	if not ns.db or not ns.db.showLists or not drop then
		return 0
	end
	return ListHeight(drop)
end

function ns.ListHeightForFrame(frame)
	if not ns.db or not ns.db.showLists then
		return 0
	end
	local rollID = ns.ReadRollID(frame)
	local drop = rollID and ns.FindDropByRollID(rollID)
	if not drop and ns.testMode then
		return LIST_PAD * 2 + ROW_HEIGHT * 3
	end
	if not drop then
		return 0
	end
	return ListHeight(drop) + 2
end

function ns.PrepareLists()
	ReleaseAll()
end

local function DemoDrops()
	local out = {}
	for i = 1, #ns.drops do
		if ns.drops[i].demo then
			out[#out + 1] = ns.drops[i]
		end
	end
	return out
end

function ns.AttachLists()
	if not ns.db or not ns.db.enabled or not ns.db.showLists then
		ReleaseAll()
		return
	end
	local hung = 0
	local demoIndex = 0
	local slots = ns.stackSlots
	if type(slots) == "table" and #slots > 0 then
		for i = 1, #slots do
			local slot = slots[i]
			local drop = slot.drop
			if not drop and ns.testMode and slot.live then
				local demos = DemoDrops()
				demoIndex = demoIndex + 1
				drop = demos[demoIndex]
			end
			if drop then
				local list = Acquire()
				FillList(list, drop)
				list.canDismiss = slot.live == false
				HangUnder(list, slot.parent)
				hung = hung + 1
			end
		end
	else
		ns.EachLootFrame(function(frame)
			if not (frame.IsShown and frame:IsShown()) then
				return
			end
			local rollID = ns.ReadRollID(frame)
			local drop = rollID and ns.FindDropByRollID(rollID)
			if not drop and ns.testMode then
				local demos = DemoDrops()
				demoIndex = demoIndex + 1
				drop = demos[demoIndex]
			end
			if not drop then
				return
			end
			local list = Acquire()
			FillList(list, drop)
			HangUnder(list, frame)
			hung = hung + 1
		end)
	end
	if hung == 0 and ns.testMode then
		local parent = ns.MoverHangParent and ns.MoverHangParent() or ns.handle
		if not parent then
			return
		end
		local demos = DemoDrops()
		for i = 1, #demos do
			local list = Acquire()
			FillList(list, demos[i])
			HangUnder(list, parent)
			parent = list
		end
	end
end
