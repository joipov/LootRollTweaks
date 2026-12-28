-- Unit tests for the client-free parts of Loot Roll Tweaks.
--   luajit tests/run.lua
--   lua5.1 tests/run.lua
-- Files that create frames are not loaded.

local root = (arg and arg[0] or "tests/run.lua"):match("^(.*)[/\\]tests[/\\]") or "."

issecretvalue = function() return false end
canaccessvalue = function() return true end
issecrettable = function() return false end
canaccesstable = function() return true end
GetTime = function() return 100 end
Enum = {
	EncounterLootDropRollState = {
		NeedMainSpec = 0,
		NeedOffSpec = 1,
		Transmog = 2,
		Greed = 3,
		NoRoll = 4,
		Pass = 5,
	},
}
Constants = {
	CharacterNameSeparatorConsts = {
		CHARACTERNAME_SURNAME_SEPARATOR = " ",
	},
}

local ns = {}
local function load(file)
	local chunk, err = loadfile(root .. "/" .. file)
	assert(chunk, err)
	chunk("LootRollTweaks", ns)
end

load("Secrets.lua")
load("Database.lua")
load("Profile.lua")
load("Rolls.lua")

local passed, failed = 0, 0

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

test("LoadDB fills defaults and reports a first run", function()
	local db = ns.LoadDB(nil)
	eq(ns.firstRun, true, "firstRun")
	eq(db.enabled, true, "enabled")
	eq(db.showMinimapButton, true, "showMinimapButton")
	eq(db.showLists, true, "showLists")
	eq(db.lockPosition, true, "lockPosition")
	eq(db.scale, 1, "scale")
	eq(db.point, "BOTTOM", "point")
	eq(db.relPoint, "BOTTOM", "relPoint")
	eq(db.x, 0, "x")
	eq(db.y, 200, "y")
	eq(db.wonPoint, "TOP", "wonPoint")
	eq(db.wonRelPoint, "TOP", "wonRelPoint")
	eq(db.wonX, 0, "wonX")
	eq(db.wonY, -200, "wonY")
	eq(db.linger, 5, "linger")
	eq(db.version, ns.DB_VERSION, "version")
	eq(db.minimapIcon.minimapPos, 250, "minimapPos")
end)

test("LoadDB reports an existing save", function()
	ns.LoadDB({})
	eq(ns.firstRun, false, "firstRun")
end)

test("LoadDB keeps an explicit disabled state", function()
	eq(ns.LoadDB({ enabled = false }).enabled, false)
end)

test("LoadDB clamps scale and offsets", function()
	local db = ns.LoadDB({ scale = 9, x = 5000, y = -9000, wonX = 4000, wonY = -5000 })
	eq(db.scale, 2, "scale")
	eq(db.x, 2000, "x")
	eq(db.y, -2000, "y")
	eq(db.wonX, 2000, "wonX")
	eq(db.wonY, -2000, "wonY")
	db = ns.LoadDB({ x = 12.6, y = -20.4, wonX = 8.6, wonY = -11.4 })
	eq(db.x, 13, "round x")
	eq(db.y, -20, "round y")
	eq(db.wonX, 9, "round wonX")
	eq(db.wonY, -11, "round wonY")
end)

test("LoadDB clamps linger seconds", function()
	eq(ns.LoadDB({ linger = 99 }).linger, 60, "max")
	eq(ns.LoadDB({ linger = -3 }).linger, 0, "min")
	eq(ns.ClampLinger(5.6), 6, "round")
end)

test("LoadDB rejects a bad anchor point", function()
	local db = ns.LoadDB({ point = "NOWHERE", relPoint = "", wonPoint = "NOWHERE", wonRelPoint = "" })
	eq(db.point, "BOTTOM", "point")
	eq(db.relPoint, "BOTTOM", "relPoint")
	eq(db.wonPoint, "TOP", "wonPoint")
	eq(db.wonRelPoint, "TOP", "wonRelPoint")
end)

test("LoadDB clamps the minimap position", function()
	eq(ns.LoadDB({ minimapIcon = { minimapPos = 400 } }).minimapIcon.minimapPos, 360, "minimapPos")
end)

test("ImportLootRollMover copies the loot anchor", function()
	local db = ns.LoadDB(nil)
	ns.ImportLootRollMover(db, {
		scale = 1.25,
		LootRollMoverAnchor_Frame = {
			point = "CENTER",
			relativePoint = "CENTER",
			xOfs = 330,
			yOfs = -19,
		},
	})
	eq(db.point, "CENTER", "point")
	eq(db.relPoint, "CENTER", "relPoint")
	eq(db.x, 330, "x")
	eq(db.y, -19, "y")
	eq(db.scale, 1.25, "scale")
end)

test("ImportLootRollMover ignores a missing save", function()
	local db = ns.LoadDB(nil)
	ns.ImportLootRollMover(db, nil)
	eq(db.point, "BOTTOM", "point")
end)

test("PlainName strips colors, links, and realm", function()
	eq(ns.PlainName("|Hplayer:x|h[Joi]|h"), "Joi")
	eq(ns.PlainName("|cff123456Joi-Realm|r"), "Joi")
	eq(ns.PlainName("  Joi Goth  "), "Joi Goth")
	eq(ns.PlainName(""), nil)
end)

test("ItemID reads the item number", function()
	eq(ns.ItemID("|Hitem:8140::::::::42:::::::::|h[Chromite Girdle]|h|r"), 8140)
	eq(ns.ItemID("not a link"), nil)
end)

test("KindFromState maps Forever roll states", function()
	eq(ns.KindFromState(0), ns.KIND_NEED, "main")
	eq(ns.KindFromState(1), ns.KIND_NEED, "off")
	eq(ns.KindFromState(2), ns.KIND_TRANSMOG, "mog")
	eq(ns.KindFromState(3), ns.KIND_GREED, "greed")
	eq(ns.KindFromState(4), ns.KIND_WAITING, "noroll")
	eq(ns.KindFromState(5), ns.KIND_PASS, "pass")
	eq(ns.KindFromState(nil), ns.KIND_WAITING, "nil")
end)

test("SortPlayers puts Need 65 ahead of Greed 94", function()
	local sorted = ns.SortPlayers({
		{ name = "GreedHigh", kind = ns.KIND_GREED, roll = 94 },
		{ name = "NeedLow", kind = ns.KIND_NEED, roll = 65 },
	})
	eq(sorted[1].name, "NeedLow")
	eq(sorted[2].name, "GreedHigh")
end)

test("SortPlayers puts the winner first", function()
	local sorted = ns.SortPlayers({
		{ name = "GreedHigh", kind = ns.KIND_GREED, roll = 94 },
		{ name = "NeedWin", kind = ns.KIND_NEED, roll = 65, winner = true },
	})
	eq(sorted[1].name, "NeedWin")
	eq(sorted[1].winner, true)
end)

test("SortPlayers orders the same kind by roll then name", function()
	local sorted = ns.SortPlayers({
		{ name = "B", kind = ns.KIND_GREED, roll = 10 },
		{ name = "A", kind = ns.KIND_GREED, roll = 10 },
		{ name = "C", kind = ns.KIND_GREED, roll = 50 },
	})
	eq(sorted[1].name, "C")
	eq(sorted[2].name, "A")
	eq(sorted[3].name, "B")
end)

test("ApplyHistoryInfo fills players from loot history", function()
	local drop = { players = {} }
	ns.ApplyHistoryInfo(drop, {
		itemHyperlink = "|Hitem:7909::::::::1:::::::::|h[Aquamarine]|h|r",
		rollInfos = {
			{ playerName = "Joi Phd", playerClass = "PRIEST", state = 0, roll = 65, isWinner = true },
			{ playerName = "Joi Goth", playerClass = "WARLOCK", state = 3, roll = 28, isSelf = true },
		},
		winner = { playerName = "Joi Phd" },
	})
	eq(drop.itemID, 7909, "itemID")
	eq(drop.winnerName, "Joi Phd", "winner")
	eq(#drop.players, 2, "count")
	eq(drop.players[1].kind, ns.KIND_NEED, "kind")
	eq(drop.players[1].winner, true, "flag")
	eq(drop.done, true, "done")
end)

test("IsVisibleDrop stays until linger after the winner", function()
	ns.db = { linger = 5 }
	eq(ns.IsVisibleDrop({ born = 100 }), true, "rolling")
	eq(ns.IsVisibleDrop({ born = 100, done = true, doneAt = 96 }), true, "within linger")
	eq(ns.IsVisibleDrop({ born = 100, done = true, doneAt = 94 }), false, "linger over")
	eq(ns.IsVisibleDrop({ demo = true, born = 100 }), false, "demo")
	eq(ns.IsVisibleDrop({ born = 100, dismissed = true }), false, "dismissed")
end)

test("FindRecentDropByItemID finds a drop after you click", function()
	ns.drops = {}
	local drop = ns.NewDrop("|Hitem:7909::::::::1:::::::::|h[Aquamarine]|h|r")
	drop.open = false
	drop.rollID = 9
	eq(ns.FindOpenByItemID(7909), nil, "open")
	eq(ns.FindRecentDropByItemID(7909), drop, "closed")
end)

test("OnHistoryDrop after click still fills the same drop", function()
	ns.drops = {}
	ns.db = { linger = 5 }
	local drop = ns.NewDrop("|Hitem:7909::::::::1:::::::::|h[Aquamarine]|h|r")
	drop.open = false
	drop.rollID = 9
	C_LootHistory = {
		GetSortedInfoForDrop = function()
			return {
				itemHyperlink = "|Hitem:7909::::::::1:::::::::|h[Aquamarine]|h|r",
				winner = { playerName = "Joi Phd" },
				rollInfos = {
					{ playerName = "Joi Phd", playerClass = "PRIEST", state = 0, roll = 27, isWinner = true },
				},
			}
		end,
	}
	ns.OnHistoryDrop(0, 13856257)
	eq(drop.winnerName, "Joi Phd", "winner")
	eq(drop.done, true, "done")
	eq(#ns.drops, 1, "no duplicate")
end)

test("CheckExpired marks done when the timer ends", function()
	ns.db = { linger = 5 }
	local drop = { born = 90, rollEnds = 95 }
	local old = GetTime
	GetTime = function()
		return 96
	end
	ns.CheckExpired(drop)
	eq(drop.done, true, "done")
	eq(ns.IsVisibleDrop(drop), true, "linger")
	GetTime = function()
		return 101
	end
	eq(ns.IsVisibleDrop(drop), false, "over")
	GetTime = old
end)

test("DismissDrop hides at once", function()
	ns.db = { linger = 5 }
	local drop = { born = 100 }
	ns.DismissDrop(drop)
	eq(drop.dismissed, true, "flag")
	eq(ns.IsVisibleDrop(drop), false, "hidden")
end)

test("ApplyHistoryInfo keeps a player who has not clicked as waiting", function()
	local drop = { players = {} }
	ns.ApplyHistoryInfo(drop, {
		itemHyperlink = "|Hitem:7909::::::::1:::::::::|h[Aquamarine]|h|r",
		rollInfos = {
			{ playerName = "Joi Phd", playerClass = "PRIEST", state = 0, roll = 65 },
			{ playerName = "Joi Goth", playerClass = "WARLOCK", state = 4 },
		},
	})
	eq(drop.players[1].kind, ns.KIND_NEED, "rolled")
	eq(drop.players[2].kind, ns.KIND_WAITING, "noroll")
end)

test("profile export roundtrips settings and position", function()
	ns.db = ns.LoadDB({ x = 100, y = 50, wonX = 40, wonY = -80, scale = 1.25, linger = 8 })
	local str = ns.ExportProfile()
	eq(str:sub(1, 19), "!JPV:LootRollTweaks", "prefix")
	ns.db = ns.LoadDB(nil)
	eq(ns.db.x, 0, "reset")
	eq(ns.db.wonY, -200, "won reset")
	eq(ns.ImportProfile(str), true, "import")
	eq(ns.db.x, 100, "x")
	eq(ns.db.y, 50, "y")
	eq(ns.db.wonX, 40, "wonX")
	eq(ns.db.wonY, -80, "wonY")
	eq(ns.db.scale, 1.25, "scale")
	eq(ns.db.linger, 8, "linger")
end)

test("profile import rejects another addon", function()
	ns.db = ns.LoadDB(nil)
	eq(ns.ImportProfile("!JPV:GearStats!{x=100}"), nil, "other")
end)

test("profile import reads data and never runs code", function()
	ns.db = ns.LoadDB(nil)
	local head = "!JPV:LootRollTweaks!"
	for _, payload in ipairs({
		"{[\"x\"]=(function() return 1 end)()}",
		"{[\"x\"]=(\"y\"):rep(9)}",
		"{[\"x\"]=1}, 2",
		"{[\"x\"]=1",
		"{[\"x\"]=\"open}",
		"{[\"x\"]=nan}",
		"",
	}) do
		eq(ns.ImportProfile(head .. payload), nil, payload)
	end

	local text = "quote \" slash \\ line\nreturn\r zero\0" .. "1 {[]=,}"
	local before, seen = ns.LoadDB, nil
	ns.LoadDB = function(data)
		seen = data
		return data
	end
	ns.db = { text = text, small = -0.00001, [3] = { on = true, off = false, empty = {} } }
	local ok = ns.ImportProfile(ns.ExportProfile())
	ns.LoadDB = before
	eq(ok, true, "import")
	eq(seen.text, text, "text")
	eq(seen.small, -0.00001, "small")
	eq(seen[3].on, true, "on")
	eq(seen[3].off, false, "off")
	eq(next(seen[3].empty), nil, "empty")
end)

if failed > 0 then
	print(string.format("%d passed, %d failed", passed, failed))
	os.exit(1)
end
print(string.format("%d passed", passed))
