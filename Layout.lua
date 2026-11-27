local _, ns = ...

-- One owner of GroupLootFrame placement. After Blizzard lays the stack out,
-- this file puts the windows on the handle, then List.lua hangs the roll
-- lists under those windows. Lists never SetPoint the loot frames.

local HANDLE_NAME = "LootRollTweaksHandle"
local HANDLE_WIDTH = 256
local HANDLE_HEIGHT = 28
local STACK_GAP = 4

local handle
local hooked
local hookedShows = {}

local function FrameUsable(frame)
	if type(frame) ~= "table" or not ns.CanIndex(frame) then
		return false
	end
	if not frame.GetName or not frame.ClearAllPoints or not frame.SetPoint then
		return false
	end
	return true
end

local function MaxLootFrames()
	return ns.ReadableNumber(_G.NUM_GROUP_LOOT_FRAMES) or 4
end

local function EachLootFrame(fn)
	local seen = {}
	local container = _G.GroupLootContainer
	if FrameUsable(container) and type(container.rollFrames) == "table" then
		for i = 1, #container.rollFrames do
			local frame = container.rollFrames[i]
			if FrameUsable(frame) and not seen[frame] then
				seen[frame] = true
				fn(frame)
			end
		end
	end
	for i = 1, MaxLootFrames() do
		local frame = _G["GroupLootFrame" .. i]
		if FrameUsable(frame) and not seen[frame] then
			fn(frame)
		end
	end
end

function ns.EachLootFrame(fn)
	EachLootFrame(fn)
end

function ns.ReadRollID(frame)
	if not FrameUsable(frame) then
		return nil
	end
	return ns.ReadableNumber(frame.rollID)
end

local function SetScaleIfNeeded(frame, scale)
	if not FrameUsable(frame) or not frame.GetScale or not frame.SetScale then
		return
	end
	local current = ns.ReadableNumber(frame:GetScale())
	if current ~= scale then
		frame:SetScale(scale)
	end
end

function ns.TakeOverContainer()
	local container = _G.GroupLootContainer
	if FrameUsable(container) and container.EnableMouse then
		container:EnableMouse(false)
	end
	local managed = _G.UIPARENT_MANAGED_FRAME_POSITIONS
	if type(managed) == "table" then
		managed.GroupLootContainer = nil
	end
end

function ns.SaveHandlePosition()
	if not handle or not ns.db then
		return
	end
	local point, _, relPoint, x, y = handle:GetPoint()
	point = ns.ReadableString(point)
	relPoint = ns.ReadableString(relPoint)
	x = ns.ReadableNumber(x)
	y = ns.ReadableNumber(y)
	if point then
		ns.db.point = point
	end
	if relPoint then
		ns.db.relPoint = relPoint
	end
	if x then
		ns.db.x = x
	end
	if y then
		ns.db.y = y
	end
end

function ns.PlaceHandle()
	if not handle or not ns.db then
		return
	end
	handle:ClearAllPoints()
	handle:SetPoint(ns.db.point, UIParent, ns.db.relPoint, ns.db.x, ns.db.y)
	SetScaleIfNeeded(handle, ns.db.scale)
end

function ns.ResetPosition()
	if not ns.db then
		return
	end
	ns.db.point = ns.defaults.point
	ns.db.relPoint = ns.defaults.relPoint
	ns.db.x = ns.defaults.x
	ns.db.y = ns.defaults.y
	ns.PlaceHandle()
	ns.ApplyLayout()
end

function ns.ApplyLock()
	if not handle or not ns.db then
		return
	end
	local locked = ns.db.lockPosition
	handle:EnableMouse(not locked)
	handle:SetMovable(not locked)
	if ns.db.enabled and not locked then
		handle:Show()
	else
		handle:Hide()
	end
end

local function CreateHandle()
	if handle then
		return
	end
	handle = CreateFrame("Frame", HANDLE_NAME, UIParent, "BackdropTemplate")
	handle:SetSize(HANDLE_WIDTH, HANDLE_HEIGHT)
	handle:SetFrameStrata("HIGH")
	handle:SetClampedToScreen(true)
	if handle.SetBackdrop then
		handle:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			edgeSize = 1,
		})
		handle:SetBackdropColor(0.545, 0.361, 0.965, 0.85)
		handle:SetBackdropBorderColor(0.545, 0.361, 0.965, 1)
	end
	local label = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("CENTER")
	label:SetText("Drag to move roll windows")
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function(self)
		if not ns.db or ns.db.lockPosition or not ns.db.enabled then
			return
		end
		self:StartMoving()
	end)
	handle:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns.SaveHandlePosition()
		ns.ApplyLayout()
	end)
	ns.handle = handle
	ns.PlaceHandle()
	ns.ApplyLock()
end

function ns.EnsureHandle()
	CreateHandle()
end

local function PositionWindows()
	if not handle then
		return
	end
	local scale = ns.db.scale
	local container = _G.GroupLootContainer
	if FrameUsable(container) then
		container:ClearAllPoints()
		container:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, 0)
		SetScaleIfNeeded(container, scale)
	end

	local shown = {}
	EachLootFrame(function(frame)
		if frame.IsShown and frame:IsShown() then
			shown[#shown + 1] = frame
		end
	end)

	local offset = 0
	for i = 1, #shown do
		local frame = shown[i]
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, -offset)
		SetScaleIfNeeded(frame, scale)
		local height = 0
		if frame.GetHeight then
			height = ns.ReadableNumber(frame:GetHeight()) or 0
		end
		local listHeight = 0
		if ns.ListHeightForFrame then
			listHeight = ns.ListHeightForFrame(frame) or 0
		end
		offset = offset + height + listHeight + STACK_GAP
	end
end

function ns.ApplyLayout()
	if not ns.db or not ns.db.enabled then
		return
	end
	if not handle then
		CreateHandle()
	end
	if ns.PrepareLists then
		ns.PrepareLists()
	end
	PositionWindows()
	if ns.AttachLists then
		ns.AttachLists()
	end
end

function ns.SetEnabled()
	if not ns.db then
		return
	end
	if ns.db.enabled then
		ns.TakeOverContainer()
		ns.EnsureHandle()
		ns.ApplyLock()
		ns.ApplyLayout()
		return
	end
	if ns.HideLists then
		ns.HideLists()
	end
	if handle then
		handle:Hide()
	end
	if type(GroupLootContainer_Update) == "function" then
		pcall(GroupLootContainer_Update, _G.GroupLootContainer)
	end
end

local function OnLootLayout()
	ns.ApplyLayout()
end

function ns.InitHooks()
	if hooked then
		return
	end
	hooked = true
	if type(hooksecurefunc) ~= "function" then
		return
	end
	if type(GroupLootContainer_Update) == "function" then
		hooksecurefunc("GroupLootContainer_Update", OnLootLayout)
	end
	if type(GroupLootContainer_RemoveFrame) == "function" then
		hooksecurefunc("GroupLootContainer_RemoveFrame", OnLootLayout)
	end
	if type(GroupLootFrame_OnShow) == "function" then
		hooksecurefunc("GroupLootFrame_OnShow", OnLootLayout)
	end
	EachLootFrame(function(frame)
		if hookedShows[frame] or not frame.HookScript then
			return
		end
		hookedShows[frame] = true
		frame:HookScript("OnShow", OnLootLayout)
		frame:HookScript("OnHide", OnLootLayout)
	end)
end
