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
