local _, ns = ...

-- One owner of GroupLootFrame placement and the You Won toast. After Blizzard
-- lays the stack out, this file puts the windows on the handle, then List.lua
-- hangs the roll lists under those windows. Lists never SetPoint the loot
-- frames. LootAlertSystem toasts are snapped to a second handle.

local HANDLE_NAME = "LootRollTweaksHandle"
local WON_HANDLE_NAME = "LootRollTweaksWonHandle"
local AREA_W = 256
local AREA_H = 84
local WON_W = 276
local WON_H = 96
local THICK = 3
local HIT = 6
local STACK_GAP = 4
local WON_STACK_GAP = 10

local handle
local body
local edgeH
local edgeV
local coordBar
local wonHandle
local wonBody
local wonEdgeH
local wonEdgeV
local wonCoordBar
local hooked
local hookedShows = {}
local applyingCoords = false
local applyingWonCoords = false
local holdPool = {}
local lingerTicker
local knownWon = setmetatable({}, { __mode = "k" })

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

local function Pixel(value, fallback)
	value = tonumber(value)
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	value = math.floor(value + 0.5)
	if value < -2000 then
		return -2000
	end
	if value > 2000 then
		return 2000
	end
	return value
end

local function BarHasFocus(bar)
	if not bar then
		return false
	end
	return (bar.xBox and bar.xBox:HasFocus()) or (bar.yBox and bar.yBox:HasFocus())
end

local function BoxHasFocus()
	return BarHasFocus(coordBar)
end

local function WonBoxHasFocus()
	return BarHasFocus(wonCoordBar)
end

local function PaintCoordBar()
	if not ns.db or not coordBar or BoxHasFocus() then
		return
	end
	local x, y = ns.db.x, ns.db.y
	if handle and handle.IsMoving and handle:IsMoving() then
		local _, _, _, fx, fy = handle:GetPoint()
		fx = ns.ReadableNumber(fx)
		fy = ns.ReadableNumber(fy)
		if fx then
			x = fx
		end
		if fy then
			y = fy
		end
	end
	coordBar.xBox:SetText(tostring(Pixel(x, 0)))
	coordBar.yBox:SetText(tostring(Pixel(y, 0)))
end

local function SyncCoordSettings()
	if not ns.db or applyingCoords then
		return
	end
	applyingCoords = true
	if ns.xSetting then
		ns.xSetting:SetValue(ns.db.x)
	end
	if ns.ySetting then
		ns.ySetting:SetValue(ns.db.y)
	end
	applyingCoords = false
end

local function PaintWonCoordBar()
	if not ns.db or not wonCoordBar or WonBoxHasFocus() then
		return
	end
	local x, y = ns.db.wonX, ns.db.wonY
	if wonHandle and wonHandle.IsMoving and wonHandle:IsMoving() then
		local _, _, _, fx, fy = wonHandle:GetPoint()
		fx = ns.ReadableNumber(fx)
		fy = ns.ReadableNumber(fy)
		if fx then
			x = fx
		end
		if fy then
			y = fy
		end
	end
	wonCoordBar.xBox:SetText(tostring(Pixel(x, 0)))
	wonCoordBar.yBox:SetText(tostring(Pixel(y, 0)))
end

local function SyncWonCoordSettings()
	if not ns.db or applyingWonCoords then
		return
	end
	applyingWonCoords = true
	if ns.wonXSetting then
		ns.wonXSetting:SetValue(ns.db.wonX)
	end
	if ns.wonYSetting then
		ns.wonYSetting:SetValue(ns.db.wonY)
	end
	applyingWonCoords = false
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
		ns.db.x = Pixel(x, ns.db.x)
	end
	if y then
		ns.db.y = Pixel(y, ns.db.y)
	end
	PaintCoordBar()
	SyncCoordSettings()
end

function ns.SaveWonHandlePosition()
	if not wonHandle or not ns.db then
		return
	end
	local point, _, relPoint, x, y = wonHandle:GetPoint()
	point = ns.ReadableString(point)
	relPoint = ns.ReadableString(relPoint)
	x = ns.ReadableNumber(x)
	y = ns.ReadableNumber(y)
	if point then
		ns.db.wonPoint = point
	end
	if relPoint then
		ns.db.wonRelPoint = relPoint
	end
	if x then
		ns.db.wonX = Pixel(x, ns.db.wonX)
	end
	if y then
		ns.db.wonY = Pixel(y, ns.db.wonY)
	end
	PaintWonCoordBar()
	SyncWonCoordSettings()
end

function ns.PlaceHandle()
	if not handle or not ns.db then
		return
	end
	ns.db.x = Pixel(ns.db.x, ns.defaults.x)
	ns.db.y = Pixel(ns.db.y, ns.defaults.y)
	handle:ClearAllPoints()
	handle:SetPoint(ns.db.point, UIParent, ns.db.relPoint, ns.db.x, ns.db.y)
	SetScaleIfNeeded(handle, ns.db.scale)
	PaintCoordBar()
end

function ns.PlaceWonHandle()
	if not wonHandle or not ns.db then
		return
	end
	ns.db.wonX = Pixel(ns.db.wonX, ns.defaults.wonX)
	ns.db.wonY = Pixel(ns.db.wonY, ns.defaults.wonY)
	wonHandle:ClearAllPoints()
	wonHandle:SetPoint(ns.db.wonPoint, UIParent, ns.db.wonRelPoint, ns.db.wonX, ns.db.wonY)
	SetScaleIfNeeded(wonHandle, ns.db.scale)
	PaintWonCoordBar()
end

function ns.ApplyPosition()
	ns.PlaceHandle()
	ns.PlaceWonHandle()
	ns.PlaceWonToasts()
end

function ns.ResetPosition()
	if not ns.db then
		return
	end
	ns.db.point = ns.defaults.point
	ns.db.relPoint = ns.defaults.relPoint
	ns.db.x = ns.defaults.x
	ns.db.y = ns.defaults.y
	ns.db.wonPoint = ns.defaults.wonPoint
	ns.db.wonRelPoint = ns.defaults.wonRelPoint
	ns.db.wonX = ns.defaults.wonX
	ns.db.wonY = ns.defaults.wonY
	ns.PlaceHandle()
	ns.PlaceWonHandle()
	SyncCoordSettings()
	SyncWonCoordSettings()
	ns.ApplyLayout()
end

local function HasLiveRolls()
	local live = false
	EachLootFrame(function(frame)
		if frame.IsShown and frame:IsShown() then
			live = true
		end
	end)
	if live then
		return true
	end
	return ns.HasVisibleDrops and ns.HasVisibleDrops()
end

function ns.ArmLingerWatch()
	if lingerTicker or type(C_Timer) ~= "table" or type(C_Timer.NewTicker) ~= "function" then
		return
	end
	lingerTicker = C_Timer.NewTicker(0.25, function()
		if ns.ExpireDrops then
			ns.ExpireDrops()
		end
		if ns.PruneDrops then
			ns.PruneDrops()
		end
		ns.ApplyLayout()
		if not ns.HasVisibleDrops or not ns.HasVisibleDrops() then
			if lingerTicker then
				lingerTicker:Cancel()
				lingerTicker = nil
			end
		end
	end)
end

local function ItemName(link)
	link = ns.ReadableString(link)
	if not link then
		return "?"
	end
	return link:match("%[(.-)%]") or link
end

local function QualityColor(quality)
	local row = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
	if type(row) == "table" then
		local r = ns.ReadableNumber(row.r) or 1
		local g = ns.ReadableNumber(row.g) or 1
		local b = ns.ReadableNumber(row.b) or 1
		return r, g, b
	end
	return 1, 0.82, 0
end

-- After you click, Blizzard hides GroupLootFrame. This thin bar keeps the
-- roll list on screen until the roll is done. It is not a second loot window.
local PERSIST_H = 22

local function CreateHold()
	local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	frame:SetSize(AREA_W, PERSIST_H)
	frame:SetFrameStrata("HIGH")
	frame:SetFrameLevel(10)
	if frame.SetBackdrop then
		frame:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			edgeSize = 1,
		})
		frame:SetBackdropColor(0.05, 0.05, 0.07, 0.92)
		frame:SetBackdropBorderColor(0.35, 0.32, 0.28, 0.9)
	end
	local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	name:SetPoint("LEFT", 8, 0)
	name:SetPoint("RIGHT", frame, "RIGHT", -22, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	frame.name = name
	local close = CreateFrame("Button", nil, frame)
	close:SetSize(16, 16)
	close:SetPoint("RIGHT", -4, 0)
	close:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local closeText = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	closeText:SetPoint("CENTER", 0, 1)
	closeText:SetText("x")
	local function Dismiss()
		if frame.drop and ns.DismissDrop then
			ns.DismissDrop(frame.drop)
		end
	end
	close:SetScript("OnEnter", function(self)
		if not GameTooltip then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Close")
		GameTooltip:AddLine("Right-click the bar to close.", 1, 1, 1)
		GameTooltip:Show()
	end)
	close:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	close:SetScript("OnClick", Dismiss)
	frame.close = close
	frame:EnableMouse(true)
	frame:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			Dismiss()
		end
	end)
	frame:SetScript("OnEnter", function(self)
		if not self.drop or not GameTooltip then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.drop.link then
			GameTooltip:SetHyperlink(self.drop.link)
		end
		GameTooltip:AddLine("Right-click to close.", 1, 1, 1)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	return frame
end

-- Layout runs every 0.25s while drops linger. A bar stays with its drop and
-- stays shown between passes, since hiding it under the mouse closes its tooltip.
local function AcquireHold(drop)
	local free
	for i = 1, #holdPool do
		local frame = holdPool[i]
		if not frame.inUse then
			if frame.drop == drop then
				frame.inUse = true
				return frame
			end
			if not free and not frame.drop then
				free = frame
			end
		end
	end
	if free then
		free.inUse = true
		return free
	end
	local frame = CreateHold()
	frame.inUse = true
	holdPool[#holdPool + 1] = frame
	return frame
end

local function MarkHoldsUnused()
	for i = 1, #holdPool do
		holdPool[i].inUse = false
	end
end

local function HideUnusedHolds()
	for i = 1, #holdPool do
		local frame = holdPool[i]
		if not frame.inUse and frame.drop then
			frame.drop = nil
			frame:Hide()
			frame:ClearAllPoints()
		end
	end
end

local function ReleaseHolds()
	MarkHoldsUnused()
	HideUnusedHolds()
end

local function FillHold(frame, drop)
	frame.drop = drop
	local r, g, b = QualityColor(drop.quality)
	frame.name:SetText(ItemName(drop.link))
	frame.name:SetTextColor(r, g, b)
	if ns.db then
		SetScaleIfNeeded(frame, ns.db.scale)
	end
	frame:Show()
end

local function LiveFrameForDrop(drop)
	if not drop or drop.rollID == nil then
		return nil
	end
	local found
	EachLootFrame(function(frame)
		if found then
			return
		end
		if frame.IsShown and frame:IsShown() and ns.ReadRollID(frame) == drop.rollID then
			found = frame
		end
	end)
	return found
end

function ns.MoverHangParent()
	if body and body:IsShown() then
		return body
	end
	return handle
end

local function LockFromClick(_, button)
	if button ~= "RightButton" or not ns.db or ns.db.lockPosition then
		return
	end
	if ns.lockSetting then
		ns.lockSetting:SetValue(true)
		return
	end
	ns.db.lockPosition = true
	ns.ApplyLock()
end

local function OnEdgeEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Drag to move.")
	GameTooltip:AddLine("Right-click to lock.", 1, 1, 1)
	GameTooltip:Show()
end

local function OnEdgeLeave()
	GameTooltip:Hide()
end

-- GameTooltip is shared with the whole UI. Only close it when a mover owns it.
local function HideMoverTooltip()
	local owner = GameTooltip:GetOwner()
	if not owner then
		return
	end
	if owner == body or owner == edgeH or owner == edgeV
		or owner == wonBody or owner == wonEdgeH or owner == wonEdgeV then
		GameTooltip:Hide()
	end
end

local function OnEdgeDragStart(self)
	local mover = self.mover
	if not mover or not mover.handle or not ns.db or ns.db.lockPosition or not ns.db.enabled then
		return
	end
	GameTooltip:Hide()
	mover.handle:StartMoving()
	mover.handle:SetScript("OnUpdate", mover.paint)
end

local function OnEdgeDragStop(self)
	local mover = self.mover
	if not mover or not mover.handle then
		return
	end
	mover.handle:SetScript("OnUpdate", nil)
	mover.handle:StopMovingOrSizing()
	if mover.save then
		mover.save()
	end
	if mover.afterMove then
		mover.afterMove()
	end
end

local function CommitCoordBar()
	if not ns.db or not coordBar then
		return
	end
	ns.db.x = Pixel(coordBar.xBox:GetText(), ns.db.x)
	ns.db.y = Pixel(coordBar.yBox:GetText(), ns.db.y)
	ns.PlaceHandle()
	SyncCoordSettings()
	ns.ApplyLayout()
end

local function CommitWonCoordBar()
	if not ns.db or not wonCoordBar then
		return
	end
	ns.db.wonX = Pixel(wonCoordBar.xBox:GetText(), ns.db.wonX)
	ns.db.wonY = Pixel(wonCoordBar.yBox:GetText(), ns.db.wonY)
	ns.PlaceWonHandle()
	SyncWonCoordSettings()
	ns.PlaceWonToasts()
end

local function CreateCoordBar(parent, level, anchorBody, commit, paint)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(168, 18)
	bar:SetPoint("BOTTOMLEFT", anchorBody, "TOPLEFT", 0, 4)
	bar:SetFrameLevel(level + 5)
	bar:EnableMouse(true)
	local function MakeBox(labelText)
		local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetText(labelText)
		local box = CreateFrame("EditBox", nil, bar)
		box:SetSize(52, 16)
		box:SetAutoFocus(false)
		box:SetMaxLetters(7)
		box:SetFontObject(GameFontHighlightSmall)
		box:SetJustifyH("CENTER")
		box:SetTextInsets(2, 2, 0, 0)
		local bg = box:CreateTexture(nil, "BACKGROUND")
		bg:SetColorTexture(0, 0, 0, 0.65)
		bg:SetAllPoints()
		box:SetScript("OnEnterPressed", function(self)
			commit()
			self:ClearFocus()
		end)
		box:SetScript("OnEscapePressed", function(self)
			self.reverting = true
			self:ClearFocus()
			self.reverting = false
			paint()
		end)
		box:SetScript("OnEditFocusLost", function(self)
			if self.reverting then
				return
			end
			commit()
		end)
		return label, box
	end
	local xLabel, xBox = MakeBox("X")
	local yLabel, yBox = MakeBox("Y")
	xLabel:SetPoint("LEFT", bar, "LEFT", 0, 0)
	xBox:SetPoint("LEFT", xLabel, "RIGHT", 4, 0)
	yLabel:SetPoint("LEFT", xBox, "RIGHT", 8, 0)
	yBox:SetPoint("LEFT", yLabel, "RIGHT", 4, 0)
	bar.xBox = xBox
	bar.yBox = yBox
	return bar
end

local function CreateOverlay(parent, alpha, mover)
	local frame = CreateFrame("Frame", nil, parent)
	frame.mover = mover
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnEnter", OnEdgeEnter)
	frame:SetScript("OnLeave", OnEdgeLeave)
	frame:SetScript("OnDragStart", OnEdgeDragStart)
	frame:SetScript("OnDragStop", OnEdgeDragStop)
	frame:SetScript("OnMouseUp", LockFromClick)
	local tex = frame:CreateTexture(nil, "BACKGROUND")
	tex:SetColorTexture(0.05, 0.05, 0.07, alpha)
	tex:SetAllPoints()
	return frame
end

local function RememberWonToast(frame)
	if FrameUsable(frame) then
		knownWon[frame] = true
	end
end

local function EachWonToast(fn)
	local seen = {}
	local function visit(frame)
		if not FrameUsable(frame) or seen[frame] then
			return
		end
		seen[frame] = true
		fn(frame)
	end
	local system = _G.LootAlertSystem
	if type(system) == "table" then
		local pool = system.alertFramePool
		if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
			local ok, iter, invariant, var = pcall(pool.EnumerateActive, pool)
			if ok and type(iter) == "function" then
				for frame in iter, invariant, var do
					visit(frame)
				end
			end
		end
	end
	for frame in pairs(knownWon) do
		visit(frame)
	end
end

local function HasLiveWonToasts()
	local live = false
	EachWonToast(function(frame)
		if live then
			return
		end
		if frame.IsShown and frame:IsShown() then
			live = true
		end
	end)
	return live
end

function ns.PlaceWonToasts()
	if not ns.db or not ns.db.enabled or not wonHandle then
		return
	end
	local scale = ns.db.scale
	SetScaleIfNeeded(wonHandle, scale)
	local prev
	EachWonToast(function(frame)
		if not (frame.IsShown and frame:IsShown()) then
			return
		end
		frame:ClearAllPoints()
		if prev then
			frame:SetPoint("BOTTOM", prev, "TOP", 0, WON_STACK_GAP)
		else
			frame:SetPoint("BOTTOM", wonHandle, "BOTTOM", 0, 0)
		end
		SetScaleIfNeeded(frame, scale)
		prev = frame
	end)
end

function ns.ShowTestWonToast()
	local system = _G.LootAlertSystem
	if type(system) ~= "table" or type(system.AddAlert) ~= "function" then
		return false
	end
	local link = "|Hitem:8140::::::::1:::::::::|h[Chromite Girdle]|h|r"
	local ok = pcall(system.AddAlert, system, link, 1, 1, 65)
	ns.PlaceWonToasts()
	if ns.RefreshMover then
		ns.RefreshMover()
	end
	return ok
end

local function RefreshWonMover()
	if not wonHandle or not ns.db then
		return
	end
	local locked = ns.db.lockPosition
	local live = HasLiveWonToasts()
	local show = ns.db.enabled and not locked
	wonHandle:SetMovable(not locked)
	if wonBody then
		wonBody:EnableMouse(show and not live)
		wonBody:SetShown(show and not live)
	end
	if wonEdgeH then
		wonEdgeH:EnableMouse(show)
		wonEdgeH:SetShown(show)
	end
	if wonEdgeV then
		wonEdgeV:EnableMouse(show)
		wonEdgeV:SetShown(show)
	end
	if wonCoordBar then
		wonCoordBar:SetShown(show)
	end
	if show then
		PaintWonCoordBar()
	end
end

function ns.RefreshMover()
	if not handle or not ns.db then
		return
	end
	local locked = ns.db.lockPosition
	local live = HasLiveRolls()
	local show = ns.db.enabled and not locked
	handle:SetMovable(not locked)
	if body then
		body:EnableMouse(show and not live)
		body:SetShown(show and not live)
	end
	if edgeH then
		edgeH:EnableMouse(show)
		edgeH:SetShown(show)
	end
	if edgeV then
		edgeV:EnableMouse(show)
		edgeV:SetShown(show)
	end
	if coordBar then
		coordBar:SetShown(show)
	end
	if locked then
		HideMoverTooltip()
	else
		PaintCoordBar()
	end
	if show and not live then
		if ns.EnsureTestDrops then
			ns.EnsureTestDrops()
		end
	elseif ns.testMode and ns.RemoveTestDrops then
		ns.RemoveTestDrops()
	end
	RefreshWonMover()
end

function ns.ApplyLock()
	if ns.db and ns.db.enabled then
		ns.ApplyLayout()
		return
	end
	ns.RefreshMover()
end

local function CreateHandle()
	if handle then
		return
	end
	handle = CreateFrame("Frame", HANDLE_NAME, UIParent)
	handle:SetSize(1, 1)
	handle:SetFrameStrata("HIGH")
	handle:SetClampedToScreen(true)
	handle:EnableMouse(false)
	local rollMover = {
		handle = handle,
		paint = PaintCoordBar,
		save = ns.SaveHandlePosition,
		afterMove = ns.ApplyLayout,
	}
	local level = handle:GetFrameLevel()
	body = CreateOverlay(handle, 0.55, rollMover)
	body:SetSize(AREA_W, AREA_H)
	body:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, 0)
	body:SetFrameLevel(level + 1)
	edgeH = CreateOverlay(handle, 0.9, rollMover)
	edgeV = CreateOverlay(handle, 0.9, rollMover)
	edgeH:SetSize(AREA_W, THICK)
	edgeH:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, 0)
	edgeV:SetSize(THICK, AREA_H)
	edgeV:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, 0)
	edgeH:SetHitRectInsets(-HIT, -HIT, -HIT, -HIT)
	edgeV:SetHitRectInsets(-HIT, -HIT, -HIT, -HIT)
	edgeH:SetFrameLevel(level + 3)
	edgeV:SetFrameLevel(level + 3)
	coordBar = CreateCoordBar(handle, level, body, CommitCoordBar, PaintCoordBar)
	ns.handle = handle
	ns.moverBody = body
	ns.PlaceHandle()
	ns.RefreshMover()
end

local function CreateWonHandle()
	if wonHandle then
		return
	end
	wonHandle = CreateFrame("Frame", WON_HANDLE_NAME, UIParent)
	wonHandle:SetSize(WON_W, WON_H)
	wonHandle:SetFrameStrata("HIGH")
	wonHandle:SetClampedToScreen(true)
	wonHandle:EnableMouse(false)
	local wonMover = {
		handle = wonHandle,
		paint = PaintWonCoordBar,
		save = ns.SaveWonHandlePosition,
		afterMove = ns.PlaceWonToasts,
	}
	local level = wonHandle:GetFrameLevel()
	wonBody = CreateOverlay(wonHandle, 0.55, wonMover)
	wonBody:SetSize(WON_W, WON_H)
	wonBody:SetPoint("TOPLEFT", wonHandle, "TOPLEFT", 0, 0)
	wonBody:SetFrameLevel(level + 1)
	wonEdgeH = CreateOverlay(wonHandle, 0.9, wonMover)
	wonEdgeV = CreateOverlay(wonHandle, 0.9, wonMover)
	wonEdgeH:SetSize(WON_W, THICK)
	wonEdgeH:SetPoint("TOPLEFT", wonHandle, "TOPLEFT", 0, 0)
	wonEdgeV:SetSize(THICK, WON_H)
	wonEdgeV:SetPoint("TOPLEFT", wonHandle, "TOPLEFT", 0, 0)
	wonEdgeH:SetHitRectInsets(-HIT, -HIT, -HIT, -HIT)
	wonEdgeV:SetHitRectInsets(-HIT, -HIT, -HIT, -HIT)
	wonEdgeH:SetFrameLevel(level + 3)
	wonEdgeV:SetFrameLevel(level + 3)
	wonCoordBar = CreateCoordBar(wonHandle, level, wonBody, CommitWonCoordBar, PaintWonCoordBar)
	ns.wonHandle = wonHandle
	ns.PlaceWonHandle()
	RefreshWonMover()
end

function ns.EnsureHandle()
	CreateHandle()
	CreateWonHandle()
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

	MarkHoldsUnused()
	local slots = {}
	local seen = {}
	local unmatchedFrames = {}
	EachLootFrame(function(frame)
		if not (frame.IsShown and frame:IsShown()) then
			return
		end
		local rollID = ns.ReadRollID(frame)
		local drop = rollID and ns.FindDropByRollID(rollID)
		if drop then
			slots[#slots + 1] = { parent = frame, drop = drop, live = true }
			seen[drop] = true
		else
			unmatchedFrames[#unmatchedFrames + 1] = frame
		end
	end)
	-- Forever can hide rollID. Pair leftover live windows with open drops
	-- instead of drawing a second empty bar on top of the real one.
	if ns.drops then
		local openUnseen = {}
		for i = 1, #ns.drops do
			local drop = ns.drops[i]
			if not seen[drop] and drop.open and not drop.demo then
				openUnseen[#openUnseen + 1] = drop
			end
		end
		local paired = math.min(#unmatchedFrames, #openUnseen)
		for i = 1, paired do
			slots[#slots + 1] = { parent = unmatchedFrames[i], drop = openUnseen[i], live = true }
			seen[openUnseen[i]] = true
		end
		for i = paired + 1, #unmatchedFrames do
			slots[#slots + 1] = { parent = unmatchedFrames[i], drop = nil, live = true }
		end
		for i = 1, #ns.drops do
			local drop = ns.drops[i]
			if not seen[drop] and ns.IsVisibleDrop and ns.IsVisibleDrop(drop) then
				if not LiveFrameForDrop(drop) then
					local hold = AcquireHold(drop)
					FillHold(hold, drop)
					slots[#slots + 1] = { parent = hold, drop = drop, live = false }
					seen[drop] = true
				end
			end
		end
	else
		for i = 1, #unmatchedFrames do
			slots[#slots + 1] = { parent = unmatchedFrames[i], drop = nil, live = true }
		end
	end

	HideUnusedHolds()

	local offset = 0
	for i = 1, #slots do
		local slot = slots[i]
		local frame = slot.parent
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", handle, "TOPLEFT", 0, -offset)
		SetScaleIfNeeded(frame, scale)
		local height = 0
		if frame.GetHeight then
			height = ns.ReadableNumber(frame:GetHeight()) or 0
		end
		if height < 1 then
			height = AREA_H
		end
		local listHeight = 0
		if slot.drop and ns.ListHeightForDrop then
			listHeight = ns.ListHeightForDrop(slot.drop) + 2
		elseif slot.live and ns.ListHeightForFrame then
			listHeight = ns.ListHeightForFrame(frame)
		end
		offset = offset + height + listHeight + STACK_GAP
	end
	ns.stackSlots = slots
end

function ns.ApplyLayout()
	if not ns.db or not ns.db.enabled then
		return
	end
	ns.EnsureHandle()
	if ns.ExpireDrops then
		ns.ExpireDrops()
	end
	if ns.PrepareLists then
		ns.PrepareLists()
	end
	PositionWindows()
	ns.RefreshMover()
	if ns.AttachLists then
		ns.AttachLists()
	end
	ns.PlaceWonToasts()
	RefreshWonMover()
end

function ns.SetEnabled()
	if not ns.db then
		return
	end
	if ns.db.enabled then
		ns.TakeOverContainer()
		ns.EnsureHandle()
		if handle then
			handle:Show()
		end
		if wonHandle then
			wonHandle:Show()
		end
		ns.ApplyLayout()
		return
	end
	if lingerTicker then
		lingerTicker:Cancel()
		lingerTicker = nil
	end
	ReleaseHolds()
	ns.stackSlots = nil
	if ns.HideLists then
		ns.HideLists()
	end
	if ns.RemoveTestDrops then
		ns.RemoveTestDrops()
	end
	if handle then
		handle:Hide()
	end
	if wonHandle then
		wonHandle:Hide()
	end
	if type(GroupLootContainer_Update) == "function" then
		pcall(GroupLootContainer_Update, _G.GroupLootContainer)
	end
	local alertFrame = _G.AlertFrame
	if type(alertFrame) == "table" and type(alertFrame.UpdateAnchors) == "function" then
		pcall(alertFrame.UpdateAnchors, alertFrame)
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
	local function OnWonLayout()
		ns.PlaceWonToasts()
		RefreshWonMover()
	end
	local alertFrame = _G.AlertFrame
	if type(alertFrame) == "table" and type(alertFrame.UpdateAnchors) == "function" then
		hooksecurefunc(alertFrame, "UpdateAnchors", OnWonLayout)
	end
	if type(LootWonAlertFrame_SetUp) == "function" then
		hooksecurefunc("LootWonAlertFrame_SetUp", function(frame)
			RememberWonToast(frame)
			OnWonLayout()
		end)
	end
end
