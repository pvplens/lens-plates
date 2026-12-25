-- Lens Plates data: who is who, from sources Midnight still allows.
--  * Battleground scoreboard (by player name): enemy class, and role when shown.
--  * arena1..5 units: arena numbers and spec in arenas; flag/orb carriers in battlegrounds
--    (the method BG Lens uses). Units are matched to nameplates by player name, because
--    UnitIsUnit against arena units does not match in Midnight.

local _, ns = ...
local readable, call = ns.Readable, ns.Call

local Data = {}
ns.Data = Data

local roster = {}       -- name key -> { class, role, team }
local arenaByKey = {}   -- name key -> arena index
local partyByKey = {}   -- name key -> party index (your team in arena)
local carrierByKey = {} -- name key -> PvP classification number
local lastScoreRequest = 0
local lastScoreRead
-- Roles seen this match, by name key: { role, class }. The scoreboard and group roles can
-- come back empty or hidden partway through a match; a role once seen is kept until the
-- next zone (as BG Lens does), so healer crosses don't drop off mid-game.
local confirmed = {}

-- Specs read from unit tooltips (see TooltipSpec below).
local specByKey = {}   -- name key -> specID, or false when the tooltip had none
local triedAt = {}     -- name key -> time of the last attempt

local ASSIGNED_ROLES = { [2] = "TANK", [4] = "HEALER", [8] = "DAMAGER" }

-- Spec ID -> role, used for arena opponents when their spec is readable.
local function SpecRole(specID)
	specID = readable(specID, "number")
	if not specID or specID <= 0 then return nil end
	local _, _, _, _, role = call(GetSpecializationInfoByID, specID)
	role = readable(role, "string")
	if role == "HEALER" or role == "TANK" or role == "DAMAGER" then return role end
end
Data.SpecRole = SpecRole

local SpecRoleByName -- defined below, with the tooltip spec helpers

local function ReadScoreboard()
	-- One empty or hidden read must not blank what we know: entries are only added or
	-- updated here, and cleared on zone change.
	local count = readable(call(GetNumBattlefieldScores), "number") or 0
	for index = 1, count do
		local score = C_PvP and C_PvP.GetScoreInfo and call(C_PvP.GetScoreInfo, index)
		if readable(score, "table") then
			local key = ns.NameKey(score.name)
			if key then
				local assigned = readable(score.roleAssigned, "number")
				-- Hidden during a match: kept only to hand to the game for drawing (Plates.lua,
				-- hidden healers). Never compared or tested.
				local hiddenRole = issecretvalue and issecretvalue(score.roleAssigned) and true or false
				local entry = roster[key]
				if not entry then
					entry = {}
					roster[key] = entry
				end
				local class = readable(score.classToken, "string")
				-- The lowest bit is the leader flag.
				local role = assigned and ASSIGNED_ROLES[assigned - assigned % 2]
				-- The spec name, when readable, says the role even where none was assigned.
				role = role or SpecRoleByName(class, readable(score.talentSpec, "string"))
				entry.class = class or entry.class
				entry.role = role or entry.role
				if hiddenRole then entry.secretRole, entry.hasSecretRole = score.roleAssigned, true end
			end
		end
	end
end

local function ReadArenaUnits(where)
	wipe(arenaByKey)
	wipe(carrierByKey)
	wipe(partyByKey)
	if where == "arena" then
		-- Your team: party1, party2 ... numbered the way Blizzard's party frames are.
		for index = 1, 4 do
			local token = "party" .. index
			if readable(call(UnitExists, token), "boolean") then
				local key = ns.UnitKey(token)
				if key then partyByKey[key] = index end
			end
		end
	end
	for index = 1, 5 do
		local token = "arena" .. index
		if readable(call(UnitExists, token), "boolean") then
			local key = ns.UnitKey(token)
			if key then
				if where == "arena" then
					arenaByKey[key] = index
				else
					local kind = readable(call(UnitPvpClassification, token), "number")
					if kind then carrierByKey[key] = kind end
				end
			end
		end
	end
end

-- Only a new instance (a new match) forgets who is who. Zone and resting events also fire
-- inside a match, and must not throw away what was learned.
local lastInstance
function Data.OnZone()
	local _, kind, _, _, _, _, _, instanceID = call(GetInstanceInfo)
	local here = tostring(readable(kind, "string")) .. ":" .. tostring(readable(instanceID, "number"))
	if here == lastInstance and kind ~= "none" then return end
	lastInstance = here
	wipe(roster)
	wipe(confirmed)
	wipe(arenaByKey)
	wipe(carrierByKey)
	wipe(partyByKey)
	-- Specs learned from tooltips go with the match too, so the list can't grow all session.
	wipe(specByKey)
	wipe(triedAt)
	lastScoreRequest = 0
	lastScoreRead = nil
end

function Data.Update()
	local where = ns.context
	if where == "bg" or where == "blitz" then
		local now = GetTime()
		if now - lastScoreRequest > 5 then
			lastScoreRequest = now
			call(RequestBattlefieldScoreData)
		end
		-- The scoreboard is read when the game says it changed, and otherwise once a second:
		-- this runs on every refresh, and a full battleground has 80 entries.
		if Data.scoreDirty or not lastScoreRead or now - lastScoreRead >= 1 then
			Data.scoreDirty = nil
			lastScoreRead = now
			ReadScoreboard()
		end
		ReadArenaUnits(where)
	elseif where == "arena" then
		ReadArenaUnits(where)
	end
end

-------------------------------------------------------------------------------
-- Spec from the unit tooltip ("Shadow Priest"), for players outside your group and
-- battlegrounds, where the game gives no role. Only used when the line is readable.

local specNames = {}   -- classID -> { { name, specID }, ... }

local function SpecsForClass(classID)
	local list = specNames[classID]
	if list then return list end
	list = {}
	local count = readable(call(GetNumSpecializationsForClassID, classID), "number") or 0
	for i = 1, count do
		local id, name = call(GetSpecializationInfoForClassID, classID, i)
		id, name = readable(id, "number"), readable(name, "string")
		if id and name then list[#list + 1] = { name, id } end
	end
	specNames[classID] = list
	return list
end

local function TooltipSpec(unit)
	if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
	local className, _, classID = call(UnitClass, unit)
	className, classID = readable(className, "string"), readable(classID, "number")
	if not classID then return nil end
	local specs = SpecsForClass(classID)
	if #specs == 0 then return nil end
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
	-- The spec line is the spec's name with the class ("Shadow Priest", in any word order). The
	-- first line is the player's name, and a guild's name can start with a spec's ("Frost
	-- Wolves" on a mage), so a line only counts when it is the spec's name alone or has the
	-- class in it as well.
	for index, line in ipairs(data.lines) do
		local text = index > 1 and readable(line.leftText, "string")
		if text then
			for _, spec in ipairs(specs) do
				local name = spec[1]
				if text == name or (className and text:find(name, 1, true) and text:find(className, 1, true)) then
					return spec[2]
				end
			end
		end
	end
	return false
end

function Data.LearnSpec(unit, force)
	local key = ns.UnitKey(unit)
	if not key then return end
	if specByKey[key] and not force then return specByKey[key] end
	local now = GetTime()
	if not force and triedAt[key] and now - triedAt[key] < 10 then return specByKey[key] end
	triedAt[key] = now
	local spec = TooltipSpec(unit)
	if spec ~= nil then specByKey[key] = spec or specByKey[key] or false end
	return specByKey[key]
end

-- "Restoration" for a DRUID -> HEALER, from the spec names the game lists for that class.
local CLASS_IDS = {}
SpecRoleByName = function(class, spec)
	if not (class and spec and spec ~= "") then return nil end
	if not next(CLASS_IDS) then
		for id = 1, 20 do
			local _, token = call(GetClassInfo, id)
			token = readable(token, "string")
			if token then CLASS_IDS[token] = id end
		end
	end
	local classID = CLASS_IDS[class]
	if not classID then return nil end
	for _, entry in ipairs(SpecsForClass(classID)) do
		if entry[1] == spec then return SpecRole(entry[2]) end
	end
end
Data.SpecRoleByName = SpecRoleByName

-- Classes with a healing spec: a hidden role on any other class is never a healer.
local HEALING_CLASS = { PRIEST = true, MONK = true, PALADIN = true, SHAMAN = true, DRUID = true, EVOKER = true }

-- An enemy whose role the game hides. Nothing here learns the role: info.hiddenRole only says
-- which of the game's own ways can draw a healer cross for them.
--   "arena"  Blizzard's arena helper draws it from the arena number (since 12.1.5 it is the
--            only way: GetArenaOpponentSpec is always hidden there);
--   "score"  the scoreboard's hidden role picks a picture from a sprite sheet (BG Lens's way).
local function FindHiddenRole(info, entry)
	if info.role or info.isFriend then return end
	if info.arenaIndex then
		if issecretvalue and issecretvalue(call(GetArenaOpponentSpec, info.arenaIndex)) then info.hiddenRole = "arena" end
	elseif entry and entry.hasSecretRole and (not info.class or HEALING_CLASS[info.class]) then
		info.hiddenRole, info.secretRole = "score", entry.secretRole
	end
end

-- An arena enemy's class colour, when the game hides the class: r, g, b as hidden numbers, for
-- SetTextColor only. Blizzard gives them only while the player's "class colours" setting for PvP
-- frames is on (otherwise its answer is plain red); nil then.
function Data.HiddenClassColor(info)
	if info.class or not info.arenaIndex or info.sampleArena or info.isFriend then return nil end
	local get = UnitFrameUtil and UnitFrameUtil.GetArenaOpponentSpecDisplayInfo
	if not get or ns.GetCVarValue("pvpFramesDisplayClassColor") ~= "1" then return nil end
	local ok, shown = pcall(get, info.arenaIndex)
	if ok and type(shown) == "table" then return shown.barColorR, shown.barColorG, shown.barColorB end
end

-- The class the scoreboard gave for a player (name key), or nil.
function Data.ClassOf(key)
	return roster[key] and roster[key].class
end

-- Fill in what the nameplate unit itself could not tell us.
function Data.Enrich(unit, info)
	if not info.isPlayer then return end
	local key = info.key
	local entry = key and roster[key]
	if entry then
		info.class = info.class or entry.class
		info.role = info.role or entry.role
	end
	if key then
		info.arenaIndex = arenaByKey[key]
		info.partyIndex = partyByKey[key]
		info.carrier = carrierByKey[key]
	end
	-- Outside groups and battlegrounds the game gives no role: use the tooltip spec.
	if not info.role and not info.arenaIndex then
		local specID = Data.LearnSpec(unit)
		if specID then
			info.specID = info.specID or specID
			info.role = SpecRole(specID)
		end
	end
	-- Keep a role once seen; use the kept one when this read had none.
	if key then
		local last = confirmed[key]
		if info.role then
			confirmed[key] = { role = info.role, class = info.class }
		elseif last and (not info.class or not last.class or last.class == info.class) then
			info.role = last.role
		end
	end
	-- Friendly carriers are readable on their own plate.
	info.carrier = info.carrier or readable(call(UnitPvpClassification, unit), "number")
	if info.arenaIndex then
		local specID = readable(call(GetArenaOpponentSpec, info.arenaIndex), "number")
		if specID and specID > 0 then
			info.specID = specID
			info.role = info.role or SpecRole(specID)
		end
		if not info.class then
			local _, class = call(UnitClass, "arena" .. info.arenaIndex)
			info.class = readable(class, "string")
		end
	end
	FindHiddenRole(info, entry)
end

-- Hovering a player fills the tooltip; learn their spec then.
local hover = CreateFrame("Frame")
hover:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
hover:SetScript("OnEvent", function()
	if not readable(call(UnitIsPlayer, "mouseover"), "boolean") then return end
	if Data.LearnSpec("mouseover", true) then
		for unit in pairs(ns.plates) do
			if readable(call(UnitIsUnit, unit, "mouseover"), "boolean") then ns.RefreshUnit(unit) end
		end
	end
end)
