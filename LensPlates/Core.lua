-- Lens Plates core: settings, safe value helpers, context and the plate registry.
-- Rule for the whole addon: never compare, test or do maths on a value until ns.Readable
-- has confirmed it is not secret. Secret values may only be handed to Blizzard widgets.

local ADDON, ns = ...
LensPlates = ns -- handy for /dump while testing

ns.version = "0.1.0"

local issecret = issecretvalue or function() return false end

-------------------------------------------------------------------------------
-- Safe helpers

-- Returns value when it is plain and (optionally) of the given type, otherwise nil.
function ns.Readable(value, kind)
	if value == nil or issecret(value) then return nil end
	if kind and type(value) ~= kind then return nil end
	return value
end

-- pcall wrapper that returns the function's results, or nothing on error or missing function.
function ns.Call(fn, ...)
	if type(fn) ~= "function" then return end
	local results = { pcall(fn, ...) }
	if not results[1] then return end
	return unpack(results, 2, 9)
end

local readable, call = ns.Readable, ns.Call

local localRealm
local function LocalRealm()
	if not localRealm then
		localRealm = (readable(call(GetNormalizedRealmName), "string") or readable(call(GetRealmName), "string") or "")
			:gsub("[%s%-]", ""):lower()
	end
	return localRealm
end

-- A lower-case "name-realm" key for a player, or nil when the name is hidden.
function ns.NameKey(name, realm)
	name = readable(name, "string")
	if not name or name == "" or name == UNKNOWNOBJECT then return nil end
	local base, nameRealm = name:match("^([^%-]+)%-(.+)$")
	base = base or name
	realm = nameRealm or readable(realm, "string")
	if not realm or realm == "" then realm = LocalRealm() end
	return (base .. "-" .. realm:gsub("[%s%-]", "")):lower()
end

function ns.UnitKey(unit)
	if not unit then return nil end
	if readable(call(UnitIsPlayer, unit), "boolean") ~= true then return nil end
	return ns.NameKey(call(UnitName, unit))
end

-------------------------------------------------------------------------------
-- Context: where the player is right now.

function ns.Context()
	local _, instanceType = call(IsInInstance)
	instanceType = readable(instanceType, "string") or "none"
	if instanceType == "arena" then return "arena" end
	if instanceType == "pvp" then
		if C_PvP and readable(call(C_PvP.IsSoloRBG), "boolean") then return "blitz" end
		return "bg"
	end
	if instanceType == "party" then return "dungeon" end
	if instanceType == "raid" then return "raid" end
	if readable(call(IsResting), "boolean") then return "city" end
	return "world"
end

-- "Show in" choices used by every feature.
ns.WHERE = {
	{ "pvp", "Arena, battlegrounds and Blitz" },
	{ "arena", "Arena only" },
	{ "bgs", "Battlegrounds and Blitz only" },
	{ "pvpworld", "PvP and open world" },
	{ "always", "Everywhere" },
}
local WHERE_MATCH = {
	pvp = { arena = true, bg = true, blitz = true },
	arena = { arena = true },
	bgs = { bg = true, blitz = true },
	pvpworld = { arena = true, bg = true, blitz = true, world = true },
	always = { arena = true, bg = true, blitz = true, world = true, city = true, dungeon = true, raid = true },
}
function ns.ShowsHere(where)
	if ns.testMode then return true end
	local match = WHERE_MATCH[where or "pvp"] or WHERE_MATCH.pvp
	return match[ns.context or ns.Context()] == true
end

-------------------------------------------------------------------------------
-- Settings. Every feature can be switched off and customised.

ns.defaults = {
	icons = {
		enabled = true, where = "pvp",
		friendly = true, friendlyKind = "class",
		enemy = true, enemyKind = "class",
		size = 26, x = 0, y = 4, shape = "circle", border = true,
	},
	healer = {
		enabled = true, where = "pvp", friendly = true, enemy = true, size = 30,
	},
	arena = {
		enabled = true, mode = "replace", size = 18, x = 0, y = 0, colorByClass = false,
	},
	carriers = {
		enabled = true, where = "bgs", flags = true, orbs = true, size = 34,
	},
	totems = {
		enabled = true, where = "pvp", size = 30, x = 0, y = 4, colorBar = true,
		important = true, otherBuffs = true, manageCVars = true,
	},
	style = {
		enabled = true, texture = "blizzard", nameSize = 0, outline = "OUTLINE",
		friendlyClassNames = true,
	},
}

local function Merge(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then target[key] = {} end
			Merge(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
end

function ns.ResetSettings()
	wipe(LensPlatesDB)
	Merge(LensPlatesDB, ns.defaults)
	ns.db = LensPlatesDB
	ns.RefreshAll()
end

function ns.Print(msg)
	print("|cff00c0ffLens Plates|r: " .. msg)
end

-------------------------------------------------------------------------------
-- Plate registry. Modules register Apply(plate, unit, info) and Clear(plate).

ns.modules = {}
ns.plates = {} -- unit token -> plate

function ns.RegisterModule(module)
	ns.modules[#ns.modules + 1] = module
end

function ns.GetPlate(unit)
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
	local plate = call(C_NamePlate.GetNamePlateForUnit, unit, issecure and issecure() or false)
	if not plate or not plate.UnitFrame then return end
	if plate.IsForbidden and plate:IsForbidden() then return end
	return plate
end

-- Facts about a unit that every module needs, read once per update.
function ns.UnitInfo(unit)
	local info = {}
	info.isPlayer = readable(call(UnitIsPlayer, unit), "boolean") == true
	info.isFriend = readable(call(UnitIsFriend, "player", unit), "boolean") == true
	info.isEnemy = readable(call(UnitCanAttack, "player", unit), "boolean") == true
	info.isMinion = readable(call(UnitIsMinion, unit), "boolean") == true
	info.isOthersPet = readable(call(UnitIsOtherPlayersPet, unit), "boolean") == true
	if info.isPlayer then
		info.key = ns.UnitKey(unit)
		local _, class = call(UnitClass, unit)
		info.class = readable(class, "string")
		local role = readable(call(UnitGroupRolesAssigned, unit), "string")
		if role == "HEALER" or role == "TANK" or role == "DAMAGER" then info.role = role end
	end
	return info
end

local function ApplyPlate(unit)
	local plate = ns.GetPlate(unit)
	if not plate then return end
	ns.plates[unit] = plate
	plate.lensUnit = unit
	local info = ns.UnitInfo(unit)
	ns.Data.Enrich(unit, info)
	for _, module in ipairs(ns.modules) do
		local ok, err = pcall(module.Apply, plate, unit, info)
		if not ok and ns.debug then ns.Print("error in " .. (module.name or "?") .. ": " .. tostring(err)) end
	end
end

local function ClearPlate(unit)
	local plate = ns.plates[unit]
	ns.plates[unit] = nil
	if not plate then return end
	plate.lensUnit = nil
	for _, module in ipairs(ns.modules) do
		if module.Clear then pcall(module.Clear, plate) end
	end
end

function ns.RefreshUnit(unit)
	if ns.plates[unit] then ApplyPlate(unit) end
end

function ns.RefreshAll()
	ns.context = ns.Context()
	ns.Data.Update()
	for unit in pairs(ns.plates) do ApplyPlate(unit) end
end

-------------------------------------------------------------------------------
-- Events

local f = CreateFrame("Frame")
ns.eventFrame = f
local ticker

local function StartTicker()
	if ticker then return end
	-- Names can be hidden for a moment (arena gates, stealth), and carriers change hands,
	-- so PvP refreshes twice a second.
	ticker = C_Timer.NewTicker(0.5, function()
		local where = ns.context
		if ns.testMode or where == "arena" or where == "bg" or where == "blitz" then ns.RefreshAll() end
	end)
end

f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		LensPlatesDB = LensPlatesDB or {}
		Merge(LensPlatesDB, ns.defaults)
		ns.db = LensPlatesDB
		self:UnregisterEvent("ADDON_LOADED")
		for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "NAME_PLATE_UNIT_ADDED",
			"NAME_PLATE_UNIT_REMOVED", "UPDATE_BATTLEFIELD_SCORE", "ARENA_OPPONENT_UPDATE",
			"GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_UPDATE_RESTING",
			"PLAYER_REGEN_ENABLED" }) do
			self:RegisterEvent(e)
		end
		if ns.Options then ns.Options.Build() end
		StartTicker()
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		ns.context = ns.context or ns.Context()
		ApplyPlate(arg1)
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		ClearPlate(arg1)
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_UPDATE_RESTING" then
		ns.context = ns.Context()
		ns.Data.OnZone()
		if ns.Totems then ns.Totems.OnZone() end
		ns.RefreshAll()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if ns.Totems then ns.Totems.OnZone() end
	else
		ns.RefreshAll()
	end
end)

-------------------------------------------------------------------------------
-- Slash commands

SLASH_LENSPLATES1 = "/lens"
SLASH_LENSPLATES2 = "/lensplates"
SlashCmdList.LENSPLATES = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "test" then
		ns.testMode = not ns.testMode
		ns.Print("test mode " .. (ns.testMode and "on: every visible plate shows sample icons." or "off."))
		ns.RefreshAll()
	elseif msg == "debug" then
		ns.debug = not ns.debug
		ns.Print("debug " .. (ns.debug and "on" or "off"))
	elseif msg == "reset" then
		ns.ResetSettings()
		ns.Print("settings reset to defaults.")
	else
		if ns.Options and ns.Options.Open() then return end
		ns.Print("/lens test, /lens reset, /lens debug")
	end
end
