local ADDON_NAME, ns = ...

-- Secret-value guards. Forever hands addons numbers and strings that look
-- like normal Lua values but cannot be compared, added, or used as table
-- keys. type() and truthiness on non-booleans are allowed.

ns.TITLE = "Loot Roll Tweaks"

local issecretvalue = issecretvalue
local canaccessvalue = canaccessvalue
local issecrettable = issecrettable
local canaccesstable = canaccesstable

local function Chat(text)
	print("|cff8b5cf6Joipov|r " .. ns.TITLE .. ": " .. tostring(text or ""))
end

function ns.Print(text)
	Chat(text)
end

-- Login line. Name and version come from the TOC, so they never drift.
function ns.Welcome()
	local title = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Title") or ns.TITLE
	local version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"
	print(string.format(
		"|cff8b5cf6Joipov|r %s (|cff22d3eev%s|r). Type |cffffffff/lrt|r to open settings.",
		title,
		version
	))
end

function ns.SecretBlocked(value)
	return issecretvalue(value) and not canaccessvalue(value)
end
local SecretBlocked = ns.SecretBlocked

function ns.ReadableString(value)
	if type(value) ~= "string" or SecretBlocked(value) then
		return nil
	end
	if value == "" then
		return nil
	end
	return value
end

function ns.ReadableNumber(value)
	if type(value) ~= "number" or SecretBlocked(value) then
		return nil
	end
	return value
end

function ns.CanIndex(value)
	if value == nil or SecretBlocked(value) then
		return false
	end
	if issecrettable(value) and not canaccesstable(value) then
		return false
	end
	return true
end
