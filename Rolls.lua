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

function ns.KindFromState(state)
	state = ns.ReadableNumber(state)
	if state == nil then
		return ns.KIND_WAITING
	end
	local S = (Enum and Enum.EncounterLootDropRollState) or {}
	local needMain = S.NeedMainSpec or 0
	local needOff = S.NeedOffSpec or 1
	if state == needMain or state == needOff then
		return ns.KIND_NEED
	end
	if state == (S.Transmog or 2) then
		return ns.KIND_TRANSMOG
	end
	if state == (S.Greed or 3) or state == (S.Disenchant or 4) then
		return ns.KIND_GREED
	end
	if state == (S.Pass or 5) then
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
	return drop
end

local function Notify()
	if ns.ApplyLayout then
		ns.ApplyLayout()
	end
end

function ns.OnStartRoll(rollID)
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
		drop = ns.FindOpenByItemID(itemID)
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

function ns.SetTestDrops()
	ns.ClearDrops()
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
	Notify()
end

function ns.ClearTestDrops()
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
	Notify()
end
