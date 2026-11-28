local _, ns = ...

-- Saved variables: defaults, one-time migrations, load-time validation.
-- Plain Lua so tests/run.lua can exercise it without a client.

local DB_VERSION = 1
local MINIMAP_POS = 250

local POINTS = {
	CENTER = true,
	LEFT = true,
	RIGHT = true,
	TOP = true,
	BOTTOM = true,
	TOPLEFT = true,
	TOPRIGHT = true,
	BOTTOMLEFT = true,
	BOTTOMRIGHT = true,
}

-- Scalars only. Tables are built fresh in EnsureTables.
local defaults = {
	enabled = true,
	showMinimapButton = true,
	showLists = true,
	lockPosition = true,
	scale = 1,
	point = "BOTTOM",
	relPoint = "BOTTOM",
	x = 0,
	y = 200,
	wonPoint = "TOP",
	wonRelPoint = "TOP",
	wonX = 0,
	wonY = -200,
	linger = 5,
}

local LINGER_MIN = 0
local LINGER_MAX = 60

function ns.ClampLinger(value)
	value = tonumber(value)
	if type(value) ~= "number" or value ~= value then
		return defaults.linger
	end
	value = math.floor(value + 0.5)
	if value < LINGER_MIN then
		return LINGER_MIN
	end
	if value > LINGER_MAX then
		return LINGER_MAX
	end
	return value
end

local function ClampNumber(value, lo, hi, fallback)
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	if value < lo then
		return lo
	end
	if value > hi then
		return hi
	end
	return value
end

local function EnsurePoint(value, fallback)
	if type(value) == "string" and POINTS[value] then
		return value
	end
	return fallback
end

local function EnsureTables(db)
	if type(db.minimapIcon) ~= "table" then
		db.minimapIcon = {}
	end
	db.minimapIcon.minimapPos = ClampNumber(db.minimapIcon.minimapPos, 0, 360, MINIMAP_POS)
end

local function CopyDefaults(db)
	for key, value in pairs(defaults) do
		if type(db[key]) ~= type(value) then
			db[key] = value
		end
	end
	EnsureTables(db)
end

local function Validate(db)
	db.scale = ClampNumber(db.scale, 0.5, 2, defaults.scale)
	db.x = math.floor(ClampNumber(db.x, -2000, 2000, defaults.x) + 0.5)
	db.y = math.floor(ClampNumber(db.y, -2000, 2000, defaults.y) + 0.5)
	db.point = EnsurePoint(db.point, defaults.point)
	db.relPoint = EnsurePoint(db.relPoint, defaults.relPoint)
	db.wonX = math.floor(ClampNumber(db.wonX, -2000, 2000, defaults.wonX) + 0.5)
	db.wonY = math.floor(ClampNumber(db.wonY, -2000, 2000, defaults.wonY) + 0.5)
	db.wonPoint = EnsurePoint(db.wonPoint, defaults.wonPoint)
	db.wonRelPoint = EnsurePoint(db.wonRelPoint, defaults.wonRelPoint)
	db.linger = ns.ClampLinger(db.linger)
end

local function MigrateDB(db)
	db.version = DB_VERSION
end

function ns.ImportLootRollMover(db, lrmdb)
	if type(db) ~= "table" or type(lrmdb) ~= "table" then
		return db
	end
	local layout = lrmdb.LootRollMoverAnchor_Frame
	if type(layout) ~= "table" then
		layout = lrmdb["LootRollMoverAnchor_Frame"]
	end
	if type(layout) == "table" then
		if type(layout.point) == "string" then
			db.point = layout.point
		end
		if type(layout.relativePoint) == "string" then
			db.relPoint = layout.relativePoint
		end
		if type(layout.xOfs) == "number" then
			db.x = layout.xOfs
		end
		if type(layout.yOfs) == "number" then
			db.y = layout.yOfs
		end
	end
	if type(lrmdb.scale) == "number" then
		db.scale = lrmdb.scale
	end
	Validate(db)
	return db
end

function ns.LoadDB(saved)
	ns.firstRun = type(saved) ~= "table"
	local db = ns.firstRun and {} or saved
	MigrateDB(db)
	CopyDefaults(db)
	Validate(db)
	return db
end

ns.defaults = defaults
ns.DB_VERSION = DB_VERSION
