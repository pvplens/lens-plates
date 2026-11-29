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
local carrierByKey = {} -- name key -> PvP classification number
local lastScoreRequest = 0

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

local function ReadScoreboard()
	wipe(roster)
	local count = readable(call(GetNumBattlefieldScores), "number") or 0
	for index = 1, count do
		local score = C_PvP and C_PvP.GetScoreInfo and call(C_PvP.GetScoreInfo, index)
		if readable(score, "table") then
			local key = ns.NameKey(score.name)
			if key then
				local assigned = readable(score.roleAssigned, "number")
				roster[key] = {
					class = readable(score.classToken, "string"),
					-- The lowest bit is the leader flag.
					role = assigned and ASSIGNED_ROLES[assigned - assigned % 2],
					team = readable(score.faction, "number"),
				}
			end
		end
	end
end

local function ReadArenaUnits(where)
	wipe(arenaByKey)
	wipe(carrierByKey)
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

function Data.OnZone()
	wipe(roster)
	wipe(arenaByKey)
	wipe(carrierByKey)
	lastScoreRequest = 0
end

function Data.Update()
	local where = ns.context
	if where == "bg" or where == "blitz" then
		local now = GetTime()
		if now - lastScoreRequest > 5 then
			lastScoreRequest = now
			call(RequestBattlefieldScoreData)
		end
		ReadScoreboard()
		ReadArenaUnits(where)
	elseif where == "arena" then
		ReadArenaUnits(where)
	end
end

-------------------------------------------------------------------------------
-- Spec from the unit tooltip ("Shadow Priest"), for players outside your group and
-- battlegrounds, where the game gives no role. Only used when the line is readable.

local specByKey = {}   -- name key -> specID, or false when the tooltip had none
local triedAt = {}     -- name key -> time of the last attempt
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
	local _, _, classID = call(UnitClass, unit)
	classID = readable(classID, "number")
	if not classID then return nil end
	local specs = SpecsForClass(classID)
	if #specs == 0 then return nil end
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
	for _, line in ipairs(data.lines) do
		local text = readable(line.leftText, "string")
		if text then
			for _, spec in ipairs(specs) do
				local name = spec[1]
				if text == name or text:sub(1, #name + 1) == name .. " " then return spec[2] end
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
