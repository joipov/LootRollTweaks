local _, ns = ...

-- Live loot-roll facts. Forever's C_LootHistory is the source. START_LOOT_ROLL
-- ties a drop to GroupLootFrame.rollID. Lists never roll, pass, or loot.

ns.KIND_NEED = "need"
ns.KIND_TRANSMOG = "transmog"
ns.KIND_GREED = "greed"
ns.KIND_PASS = "pass"
ns.KIND_WAITING = "waiting"

local KIND_ORDER = {
	need = 1,
	transmog = 2,
	greed = 3,
	pass = 4,
	waiting = 5,
}

ns.drops = {}

local nextDropID = 0

function ns.Now()
	if type(GetTime) ~= "function" then
		return 0
	end
	return ns.ReadableNumber(GetTime()) or 0
end

function ns.ItemID(link)
	link = ns.ReadableString(link)
	if not link then
		return nil
	end
	return tonumber(link:match("item:(%-?%d+)"))
end

-- Strips colors, player links, and a trailing realm. Forever surnames stay
-- until JoinForeverName puts them back.
function ns.PlainName(name)
	name = ns.ReadableString(name)
	if not name then
		return nil
	end
	name = name:gsub("|Hplayer:[^|]*|h%[?([^%]|]*)%]?|h", "%1")
	name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	name = name:match("^%s*(.-)%s*$")
	name = name:match("^[^-]+") or name
	if name == "" then
		return nil
	end
	return name
end

function ns.JoinForeverName(first, surname)
	first = ns.PlainName(first)
	if not first then
		return nil
	end
	surname = ns.ReadableString(surname)
	if type(surname) == "string" then
		surname = surname:match("^%s*(.-)%s*$")
	end
	if not surname or surname == "" then
		return first
	end
	local sep = " "
	local consts = Constants and Constants.CharacterNameSeparatorConsts
	if type(consts) == "table" then
		local named = ns.ReadableString(consts.CHARACTERNAME_SURNAME_SEPARATOR)
		if named then
			sep = named
		end
	end
	return first .. sep .. surname
end

-- Forever names the pick; NoRoll is "has not clicked yet". Do not treat 4 as
-- Disenchant: that slot is NoRoll on this client.
local KIND_BY_ENUM_NAME = {
	NeedMainSpec = ns.KIND_NEED,
	NeedOffSpec = ns.KIND_NEED,
	Greed = ns.KIND_GREED,
	Disenchant = ns.KIND_GREED,
	Transmog = ns.KIND_TRANSMOG,
	Pass = ns.KIND_PASS,
	NoRoll = ns.KIND_WAITING,
}

function ns.KindFromState(state)
	state = ns.ReadableNumber(state)
	if state == nil then
		return ns.KIND_WAITING
	end
	local S = Enum and Enum.EncounterLootDropRollState
	if type(S) == "table" then
		for name, value in pairs(S) do
			if value == state then
				return KIND_BY_ENUM_NAME[name] or ns.KIND_WAITING
			end
		end
		return ns.KIND_WAITING
	end
	if state == 0 or state == 1 then
		return ns.KIND_NEED
	end
	if state == 2 then
		return ns.KIND_TRANSMOG
	end
	if state == 3 then
		return ns.KIND_GREED
	end
	if state == 5 then
		return ns.KIND_PASS
	end
	return ns.KIND_WAITING
end

function ns.KindLabel(kind)
	if kind == ns.KIND_NEED then
		return "Need"
	end
	if kind == ns.KIND_TRANSMOG then
		return "Transmog"
	end
	if kind == ns.KIND_GREED then
		return "Greed"
	end
	if kind == ns.KIND_PASS then
		return "Pass"
	end
	return "…"
end

-- Winner first, then Need / Transmog / Greed / Pass / waiting. Same kind:
-- higher roll first, then name.
function ns.SortPlayers(players)
	if type(players) ~= "table" then
		return {}
	end
	local copy = {}
	for i = 1, #players do
		copy[i] = players[i]
	end
	table.sort(copy, function(a, b)
		local aw = a and a.winner == true
		local bw = b and b.winner == true
		if aw ~= bw then
			return aw
		end
		local oa = KIND_ORDER[a and a.kind] or 9
		local ob = KIND_ORDER[b and b.kind] or 9
		if oa ~= ob then
			return oa < ob
		end
		local ra = (a and a.roll) or -1
		local rb = (b and b.roll) or -1
		if ra ~= rb then
			return ra > rb
		end
		local na = (a and a.name) or ""
		local nb = (b and b.name) or ""
		return na < nb
	end)
	return copy
end

function ns.NewDrop(link)
	nextDropID = nextDropID + 1
	local drop = {
		id = nextDropID,
		link = ns.ReadableString(link),
		itemID = ns.ItemID(link),
		players = {},
		born = ns.Now(),
		open = false,
	}
	ns.drops[#ns.drops + 1] = drop
	return drop
end

function ns.ClearDrops()
	ns.drops = {}
	nextDropID = 0
end

function ns.FindDropByRollID(rollID)
	if rollID == nil then
		return nil
	end
	for i = 1, #ns.drops do
		local drop = ns.drops[i]
		if drop.rollID == rollID then
			return drop
		end
	end
	return nil
end

function ns.FindDropByHistory(enc, key)
	if enc == nil or key == nil then
		return nil
	end
	for i = 1, #ns.drops do
		local drop = ns.drops[i]
		if drop.enc == enc and drop.key == key then
			return drop
		end
	end
	return nil
end

function ns.FindOpenByItemID(itemID)
	if not itemID then
		return nil
	end
	for i = 1, #ns.drops do
		local drop = ns.drops[i]
		if drop.open and not drop.demo and drop.itemID == itemID then
			return drop
		end
	end
	return nil
end

-- After you click, Blizzard hides the window and we set open=false. History
-- still has to find that drop, or a second empty window sits around forever.
function ns.FindRecentDropByItemID(itemID)
	if not itemID then
		return nil
	end
	local found
	for i = 1, #ns.drops do
		local drop = ns.drops[i]
		if not drop.demo and not drop.dismissed and drop.itemID == itemID then
			if drop.open then
				return drop
			end
			if not drop.done then
				if not found or (drop.born or 0) > (found.born or 0) then
					found = drop
				end
			end
		end
	end
	return found
end

function ns.ApplyHistoryInfo(drop, info)
	if type(drop) ~= "table" or not ns.CanIndex(info) then
		return drop
	end
	local link = ns.ReadableString(info.itemHyperlink)
	if link then
		drop.link = link
		drop.itemID = ns.ItemID(link) or drop.itemID
	end
	local rollInfos = info.rollInfos
	if ns.CanIndex(rollInfos) then
		local players = {}
		for _, row in ipairs(rollInfos) do
			if ns.CanIndex(row) then
				local name = ns.PlainName(row.playerName)
				if name then
					players[#players + 1] = {
						name = name,
						class = ns.ReadableString(row.playerClass),
						kind = ns.KindFromState(row.state),
						roll = ns.ReadableNumber(row.roll),
						winner = row.isWinner == true,
						isSelf = row.isSelf == true or nil,
					}
				end
			end
		end
		if #players > 0 then
			drop.players = players
		end
	end
	local winner = info.winner
	if ns.CanIndex(winner) then
		local winnerName = ns.PlainName(winner.playerName)
		if winnerName then
			drop.winnerName = winnerName
			local list = drop.players or {}
			for i = 1, #list do
				local player = list[i]
				if player.name == winnerName then
					player.winner = true
				end
			end
		end
	end
	if info.allPassed == true then
		drop.allPassed = true
	end
	ns.CheckDone(drop)
	return drop
end

function ns.LingerSeconds()
	if ns.ClampLinger then
		return ns.ClampLinger(ns.db and ns.db.linger)
	end
	return 5
end

local function MarkDone(drop, at)
	if drop.done then
		return
	end
	drop.done = true
	drop.doneAt = at or ns.Now()
	if ns.ArmLingerWatch then
		ns.ArmLingerWatch()
	end
end

function ns.CheckDone(drop)
	if type(drop) ~= "table" or drop.done then
		return
	end
	if drop.winnerName or drop.allPassed then
		MarkDone(drop)
	end
end

-- The game finished this roll, even if loot history never named a winner.
-- That happens a lot on a second logged-in account.
function ns.CheckExpired(drop)
	if type(drop) ~= "table" or drop.done or drop.demo or drop.dismissed then
		return
	end
	local now = ns.Now()
	if drop.rollEnds and now >= drop.rollEnds then
		MarkDone(drop, drop.rollEnds)
		return
	end
	if not drop.rollID or drop.rollID <= 0 then
		return
	end
	if type(GetActiveLootRollIDs) ~= "function" then
		return
	end
	local ok, ids = pcall(GetActiveLootRollIDs)
	if not ok or type(ids) ~= "table" or not ns.CanIndex(ids) then
		return
	end
	if #ids == 0 then
		MarkDone(drop)
		return
	end
	local sawReadable = false
	for i = 1, #ids do
		local id = ns.ReadableNumber(ids[i])
		if id then
			sawReadable = true
			if id == drop.rollID then
				return
			end
		end
	end
	if sawReadable then
		MarkDone(drop)
	end
end

function ns.ExpireDrops()
	for i = 1, #ns.drops do
		ns.CheckExpired(ns.drops[i])
	end
end

function ns.DismissDrop(drop)
	if type(drop) ~= "table" then
		return
	end
	drop.dismissed = true
	drop.done = true
	drop.open = false
	if ns.ApplyLayout then
		ns.ApplyLayout()
	end
end

-- Still on screen: the game's window, or our name bar after you click, until
-- the winner is known plus linger seconds. An X on that bar hides it now.
function ns.IsVisibleDrop(drop)
	if type(drop) ~= "table" or drop.demo or drop.dismissed then
		return false
	end
	local now = ns.Now()
	if drop.done then
		return now - (drop.doneAt or now) <= ns.LingerSeconds()
	end
	if now - (drop.born or now) > 300 then
		return false
	end
	return true
end

function ns.HasVisibleDrops()
	for i = 1, #ns.drops do
		if ns.IsVisibleDrop(ns.drops[i]) then
			return true
		end
	end
	return false
end

function ns.PruneDrops()
	local keep = {}
	for i = 1, #ns.drops do
		local drop = ns.drops[i]
		if drop.demo or ns.IsVisibleDrop(drop) then
			keep[#keep + 1] = drop
		end
	end
	ns.drops = keep
end

local function Notify()
	if ns.ApplyLayout then
		ns.ApplyLayout()
	end
end

function ns.OnStartRoll(rollID, rollTime)
	rollID = ns.ReadableNumber(rollID)
	if not rollID then
		return
	end
	if ns.FindDropByRollID(rollID) then
		return
	end
	local link
	if type(GetLootRollItemLink) == "function" then
		local ok, value = pcall(GetLootRollItemLink, rollID)
		if ok then
			link = ns.ReadableString(value)
		end
	end
	local drop = ns.FindOpenByItemID(ns.ItemID(link))
	if not drop then
		drop = ns.NewDrop(link)
	end
	drop.rollID = rollID
	drop.open = true
	local ms = ns.ReadableNumber(rollTime)
	if not ms or ms <= 0 then
		if type(GetLootRollTimeLeft) == "function" then
			local ok, left = pcall(GetLootRollTimeLeft, rollID)
			if ok then
				ms = ns.ReadableNumber(left)
			end
		end
	end
	if ms and ms > 0 then
		drop.rollTime = ms / 1000
		drop.rollEnds = ns.Now() + drop.rollTime
	end
	if type(GetLootRollItemInfo) == "function" then
		local ok, icon, _, _, quality = pcall(GetLootRollItemInfo, rollID)
		if ok then
			icon = ns.ReadableString(icon) or ns.ReadableNumber(icon)
			if icon then
				drop.icon = icon
			end
			quality = ns.ReadableNumber(quality)
			if quality then
				drop.quality = quality
			end
		end
	end
	Notify()
end

function ns.OnRollClosed(rollID, all)
	rollID = ns.ReadableNumber(rollID)
	if rollID == nil and not all then
		return
	end
	local changed = false
	for i = 1, #ns.drops do
		local drop = ns.drops[i]
		if drop.open and (all or drop.rollID == rollID) then
			drop.open = false
			changed = true
		end
	end
	if changed then
		if ns.ArmLingerWatch then
			ns.ArmLingerWatch()
		end
		Notify()
	end
end

function ns.OnHistoryDrop(enc, key)
	enc = ns.ReadableNumber(enc) or enc
	key = ns.ReadableNumber(key) or key
	local history = C_LootHistory
	if not enc or not key or type(history) ~= "table" then
		return
	end
	if type(history.GetSortedInfoForDrop) ~= "function" then
		return
	end
	local ok, info = pcall(history.GetSortedInfoForDrop, enc, key)
	if not ok or not ns.CanIndex(info) then
		return
	end
	local drop = ns.FindDropByHistory(enc, key)
	if not drop then
		local itemID = ns.ItemID(info.itemHyperlink)
		drop = ns.FindOpenByItemID(itemID) or ns.FindRecentDropByItemID(itemID)
		if not drop then
			if ns.CanIndex(info.winner) or info.allPassed == true then
				return
			end
			drop = ns.NewDrop(ns.ReadableString(info.itemHyperlink))
			drop.open = true
		end
		drop.enc = enc
		drop.key = key
	end
	ns.ApplyHistoryInfo(drop, info)
	Notify()
end

function ns.RestoreOpenRolls()
	if type(GetActiveLootRollIDs) ~= "function" then
		return
	end
	local ok, ids = pcall(GetActiveLootRollIDs)
	if not ok or type(ids) ~= "table" then
		return
	end
	for i = 1, #ids do
		ns.OnStartRoll(ids[i])
	end
end

function ns.EnsureTestDrops()
	if ns.testMode then
		return
	end
	local first = ns.NewDrop("|Hitem:8140::::::::1:::::::::|h[Chromite Girdle]|h|r")
	first.demo = true
	first.open = true
	first.rollID = -1
	first.players = {
		{ name = "Joi Phd", class = "PRIEST", kind = ns.KIND_NEED, roll = 65, winner = true },
		{ name = "Joi Goth", class = "WARLOCK", kind = ns.KIND_GREED, roll = 28 },
	}
	local second = ns.NewDrop("|Hitem:7909::::::::1:::::::::|h[Aquamarine]|h|r")
	second.demo = true
	second.open = true
	second.rollID = -2
	second.players = {
		{ name = "Joi Phd", class = "PRIEST", kind = ns.KIND_GREED, roll = 58, winner = true },
		{ name = "Joi Goth", class = "WARLOCK", kind = ns.KIND_GREED, roll = 28 },
		{ name = "Naxia Jera", class = "MAGE", kind = ns.KIND_PASS },
	}
	ns.testMode = true
end

function ns.SetTestDrops()
	ns.EnsureTestDrops()
	Notify()
end

function ns.RemoveTestDrops()
	if not ns.testMode then
		return
	end
	ns.testMode = false
	local keep = {}
	for i = 1, #ns.drops do
		if not ns.drops[i].demo then
			keep[#keep + 1] = ns.drops[i]
		end
	end
	ns.drops = keep
end

function ns.ClearTestDrops()
	ns.RemoveTestDrops()
	Notify()
end
