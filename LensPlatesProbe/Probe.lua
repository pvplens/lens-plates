-- Lens Plates Probe (phase 0)
-- Records, per context (arena, battleground, Blitz, world, city; in or out of combat),
-- whether each game API we want to build on returns a usable value, a secret value, or nothing.
-- It never compares or does maths on a value until it has checked the value is not secret.

local ADDON = ...
local VERSION = "0.3.0"
local MAX_SAMPLES = 1500
local TICK_SECONDS = 2
local MAX_PLATES_PER_TICK = 40

local issecret = issecretvalue or function() return false end

local db

local function Print(msg)
	print("|cff00c0ffLens Plates Probe|r: " .. msg)
end

-- Classify one value without ever touching a secret.
local function Classify(v)
	if v == nil then return "nil" end
	if issecret(v) then return "secret" end
	return "ok"
end

-- Call fn safely. Returns status ("ok", "secret", "nil", "err", "missing") and the value
-- only when it is plain (not secret) and printable.
local function Probe(fn, ...)
	if type(fn) ~= "function" then return "missing" end
	local ok, a = pcall(fn, ...)
	if not ok then return "err" end
	local status = Classify(a)
	if status == "ok" then return status, a end
	return status
end

-- Same as Probe but returns the Nth return value.
local function ProbeNth(n, fn, ...)
	if type(fn) ~= "function" then return "missing" end
	local results = { pcall(fn, ...) }
	if not results[1] then return "err" end
	local v = results[n + 1]
	local status = Classify(v)
	if status == "ok" then return status, v end
	return status
end

local function Short(v)
	local t = type(v)
	if t == "string" or t == "number" or t == "boolean" then return v end
	if t == "table" then return "table" end
	return t
end

-------------------------------------------------------------------------------
-- Context

local function GetContext()
	local _, instanceType = IsInInstance()
	local where = instanceType or "none"
	if where == "pvp" then
		local soloRBG = C_PvP and C_PvP.IsSoloRBG and select(2, Probe(C_PvP.IsSoloRBG))
		where = (soloRBG == true) and "blitz" or "bg"
	elseif where == "arena" then
		local shuffle = C_PvP and C_PvP.IsSoloShuffle and select(2, Probe(C_PvP.IsSoloShuffle))
		where = (shuffle == true) and "shuffle" or "arena"
	elseif where == "none" then
		where = IsResting() and "city" or "world"
	end
	local combat = InCombatLockdown() and "combat" or "nocombat"
	return where .. ":" .. combat, where
end

-------------------------------------------------------------------------------
-- Recording

local function Count(ctx, api, status)
	local c = db.contexts[ctx]
	if not c then
		c = {}
		db.contexts[ctx] = c
	end
	local row = c[api]
	if not row then
		row = { ok = 0, secret = 0, ["nil"] = 0, err = 0, missing = 0 }
		c[api] = row
	end
	row[status] = (row[status] or 0) + 1
end

local function AddSample(sample)
	local s = db.samples
	s[#s + 1] = sample
	if #s > MAX_SAMPLES then table.remove(s, 1) end
end

-- What each nameplate unit tells us. Each entry: api name -> function(unit) returning status, value.
local UNIT_PROBES = {
	{ "UnitName",              function(u) return Probe(UnitName, u) end },
	{ "UnitGUID",              function(u) return Probe(UnitGUID, u) end },
	{ "UnitIsPlayer",          function(u) return Probe(UnitIsPlayer, u) end },
	{ "UnitClass",             function(u) return ProbeNth(2, UnitClass, u) end },
	{ "UnitGroupRolesAssigned",function(u) return Probe(UnitGroupRolesAssigned, u) end },
	{ "UnitIsFriend",          function(u) return Probe(UnitIsFriend, "player", u) end },
	{ "UnitCanAttack",         function(u) return Probe(UnitCanAttack, "player", u) end },
	{ "UnitPvpClassification", function(u) return Probe(UnitPvpClassification, u) end },
	{ "UnitIsMinion",          function(u) return Probe(UnitIsMinion, u) end },
	{ "UnitIsOtherPlayersPet", function(u) return Probe(UnitIsOtherPlayersPet, u) end },
	{ "UnitCreatureType",      function(u) return Probe(UnitCreatureType, u) end },
	{ "UnitHealth",            function(u) return Probe(UnitHealth, u) end },
	{ "UnitHealthPercent",     function(u) return Probe(UnitHealthPercent, u) end },
	{ "ImportantBuff",         function(u)
		if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return "missing" end
		return Probe(C_UnitAuras.GetAuraDataByIndex, u, 1, "HELPFUL|IMPORTANT")
	end },
}

local function ArenaMatch(unit, ctx, sample)
	for i = 1, 5 do
		local token = "arena" .. i
		if UnitExists(token) then
			local status, value = Probe(UnitIsUnit, unit, token)
			Count(ctx, "UnitIsUnit(arenaN)", status)
			if status == "ok" and value == true then
				sample.arena = i
			end
		end
	end
end

local function ProbeUnit(unit, reason)
	if not unit or not UnitExists(unit) then return end
	local ctx = GetContext()
	local mapName = GetInstanceInfo and select(1, GetInstanceInfo()) or "?"
	local sample = { t = time(), ctx = ctx, why = reason, map = mapName }
	for _, entry in ipairs(UNIT_PROBES) do
		local api, fn = entry[1], entry[2]
		local status, value = fn(unit)
		Count(ctx, api, status)
		-- Keep plain values that help us read the log; never names or GUIDs.
		-- (UnitIsFriend is stored as true/false so carriers can be split by side.)
		if status == "ok" and api ~= "UnitName" and api ~= "UnitGUID" then
			sample[api] = Short(value)
		else
			sample[api] = status
		end
	end
	ArenaMatch(unit, ctx, sample)
	local pc = sample.UnitPvpClassification
	if type(pc) == "number" then
		local side = (sample.UnitIsFriend == true) and "friend" or "enemy"
		local key = mapName .. " | " .. side .. " | " .. pc
		db.carriers[key] = (db.carriers[key] or 0) + 1
	end
	AddSample(sample)
end

local function ProbeCast(unit, event)
	if not unit or not unit:match("^nameplate") then return end
	local ctx = GetContext()
	local isChannel = (event == "UNIT_SPELLCAST_CHANNEL_START")
	local fn = isChannel and UnitChannelInfo or UnitCastingInfo
	local nameStatus = ProbeNth(1, fn, unit)
	-- notInterruptible is the 8th return of UnitCastingInfo, 7th of UnitChannelInfo.
	local nth = isChannel and 7 or 8
	local niStatus, niValue = ProbeNth(nth, fn, unit)
	Count(ctx, "Cast:name", nameStatus)
	Count(ctx, "Cast:notInterruptible", niStatus)
	local minionStatus, minion = Probe(UnitIsMinion, unit)
	if minionStatus == "ok" and minion == true then
		Count(ctx, "Cast:byMinion", "ok")
	end
	AddSample({ t = time(), ctx = ctx, why = "cast", castName = nameStatus,
		notInterruptible = (niStatus == "ok") and niValue or niStatus,
		minion = (minionStatus == "ok") and minion or minionStatus })
end

local function ProbeArenaSlots()
	local ctx, where = GetContext()
	if where ~= "arena" and where ~= "shuffle" then return end
	Count(ctx, "GetNumArenaOpponentSpecs", (Probe(GetNumArenaOpponentSpecs)))
	for i = 1, 5 do
		local status = Probe(GetArenaOpponentSpec, i)
		Count(ctx, "GetArenaOpponentSpec", status)
		if UnitExists("arena" .. i) then
			Count(ctx, "UnitClass(arenaN)", (ProbeNth(2, UnitClass, "arena" .. i)))
		end
	end
end


-- In battlegrounds the game exposes flag/orb carriers as arena1..5 units (BG Lens reads them
-- this way). Check that, and whether each carrier can be matched to a visible nameplate by name.
local function PlainName(unit)
	local status, name = Probe(UnitName, unit)
	if status == "ok" then return name end
end

local function ProbeBgCarriers(plates)
	local ctx, where = GetContext()
	if where ~= "bg" and where ~= "blitz" then return end
	local mapName = GetInstanceInfo and select(1, GetInstanceInfo()) or "?"
	for i = 1, 5 do
		local token = "arena" .. i
		if UnitExists(token) then
			local status, kind = Probe(UnitPvpClassification, token)
			Count(ctx, "Carrier:arenaN classification", status)
			if status == "ok" and type(kind) == "number" then
				local carrierName = PlainName(token)
				local matched = false
				if carrierName then
					for _, unit in ipairs(plates) do
						if PlainName(unit) == carrierName then matched = true break end
					end
				end
				Count(ctx, "Carrier:name readable", carrierName and "ok" or "secret")
				Count(ctx, "Carrier:matched to plate", matched and "ok" or "nil")
				local key = mapName .. " | arena unit | " .. kind .. (matched and " | on a plate" or " | no plate")
				db.carriers[key] = (db.carriers[key] or 0) + 1
			end
		end
	end
end

local function ProbeVisiblePlates()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not ok or type(plates) ~= "table" then return end
	local n, units = 0, {}
	for _, plate in ipairs(plates) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and not issecret(unit) then
			units[#units + 1] = unit
			ProbeUnit(unit, "tick")
			n = n + 1
			if n >= MAX_PLATES_PER_TICK then break end
		end
	end
	ProbeBgCarriers(units)
end

-------------------------------------------------------------------------------
-- Summary

local ORDER = {
	"UnitClass", "UnitGroupRolesAssigned", "UnitIsUnit(arenaN)", "GetArenaOpponentSpec",
	"GetNumArenaOpponentSpecs", "UnitClass(arenaN)", "UnitPvpClassification", "UnitIsMinion",
	"UnitIsOtherPlayersPet", "UnitCreatureType", "ImportantBuff", "Cast:name",
	"Cast:notInterruptible", "Cast:byMinion", "UnitIsPlayer", "UnitIsFriend", "UnitCanAttack",
	"UnitName", "UnitGUID", "UnitHealth", "UnitHealthPercent",
	"Carrier:arenaN classification", "Carrier:name readable", "Carrier:matched to plate",
}

local function SummariseContext(ctx)
	local c = db.contexts[ctx]
	if not c then
		Print("no data yet for " .. ctx)
		return
	end
	Print("|cffffd100" .. ctx .. "|r")
	for _, api in ipairs(ORDER) do
		local r = c[api]
		if r then
			print(string.format("  %-24s ok %d  secret %d  nil %d  err %d%s", api,
				r.ok, r.secret, r["nil"], r.err, (r.missing > 0) and "  MISSING" or ""))
		end
	end
end

local function Summary(all)
	local keys = {}
	for k in pairs(db.carriers) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do print("  carrier: " .. k .. " x" .. db.carriers[k]) end
	if all then
		for ctx in pairs(db.contexts) do SummariseContext(ctx) end
	else
		SummariseContext((GetContext()))
		local names = {}
		for ctx in pairs(db.contexts) do names[#names + 1] = ctx end
		table.sort(names)
		Print("contexts recorded: " .. (#names > 0 and table.concat(names, ", ") or "none"))
	end
end

SLASH_LENSPLATESPROBE1 = "/lpp"
SlashCmdList.LENSPLATESPROBE = function(msg)
	msg = (msg or ""):lower()
	if msg == "reset" then
		db.contexts, db.samples, db.carriers = {}, {}, {}
		Print("data cleared.")
	elseif msg == "all" then
		Summary(true)
	elseif msg == "now" then
		ProbeVisiblePlates()
		ProbeArenaSlots()
		Summary(false)
	else
		Summary(false)
		Print("/lpp all = every context, /lpp now = probe now, /lpp reset = clear. /reload saves the log.")
	end
end

-------------------------------------------------------------------------------
-- Events

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		LensPlatesProbeDB = LensPlatesProbeDB or {}
		db = LensPlatesProbeDB
		db.version = VERSION
		db.build = select(4, GetBuildInfo())
		db.contexts = db.contexts or {}
		db.samples = db.samples or {}
		db.carriers = db.carriers or {}
		self:UnregisterEvent("ADDON_LOADED")
		self:RegisterEvent("NAME_PLATE_UNIT_ADDED")
		self:RegisterEvent("ARENA_OPPONENT_UPDATE")
		self:RegisterEvent("ARENA_PREP_OPPONENT_SPECIALIZATIONS")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("UNIT_SPELLCAST_START")
		self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
		C_Timer.NewTicker(TICK_SECONDS, ProbeVisiblePlates)
		Print("loaded. Play some arena, Blitz and BGs, then type /lpp.")
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		ProbeUnit(arg1, "added")
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
		ProbeCast(arg1, event)
	else
		ProbeArenaSlots()
	end
end)
