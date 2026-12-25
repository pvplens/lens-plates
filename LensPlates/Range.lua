-- Lens Plates range: plates of enemies you can't reach fade, so the ones you can stand out.
-- Range is read the way BG Lens reads it: is this enemy in range of one of your own spells.
-- (The game tells addons no distances to enemies.) Anything the game can't answer, such as an
-- enemy who can't be attacked right now, leaves the plate bright.

local _, ns = ...
local readable, call = ns.Readable, ns.Call
local issecret = issecretvalue or function() return false end

local Range = { name = "Range" }
ns.Range = Range

local TICK = 0.1
-- Checks in a row an enemy must fail before the plate fades. Someone standing right on the edge
-- of your range would flicker otherwise. Back in range shows at once.
local MISSES = 3
-- A plate never gets fainter than this, whatever else fades it.
local FLOOR = 0.3

-- BG Lens's list (Range.lua there): a ranged spell every spec of the class has, best first. The
-- base spell, because a proc that swaps the button often reads as unknown.
local SPELLS = {
	DEATHKNIGHT = { 47541, 49184, 49576 }, -- Death Coil, Howling Blast, Death Grip
	DEMONHUNTER = { 185123, 204157 }, -- Throw Glaive
	DRUID = { 5176, 8921 }, -- Wrath, Moonfire
	EVOKER = { 361469, 362969 }, -- Living Flame, Azure Strike
	HUNTER = { 185358, 193455, 259495 }, -- Arcane Shot, Cobra Shot, Wildfire Bomb
	MAGE = { 30451, 133, 116 }, -- Arcane Blast, Fireball, Frostbolt
	MONK = { 117952, 115546 }, -- Crackling Jade Lightning, Provoke
	PALADIN = { 20271, 275779 }, -- Judgment
	PRIEST = { 589, 585 }, -- Shadow Word: Pain, Smite
	ROGUE = { 185565, 185763, 114014 }, -- Poisoned Knife, Pistol Shot, Shuriken Toss
	SHAMAN = { 188196, 196840 }, -- Lightning Bolt, Frost Shock
	WARLOCK = { 686, 172, 29722 }, -- Shadow Bolt, Corruption, Incinerate
	WARRIOR = { 57755, 355 }, -- Heroic Throw, Taunt
}

local function Known(id)
	if readable(call(IsPlayerSpell, id), "boolean") then return true end
	return readable(call(C_SpellBook and C_SpellBook.IsSpellKnown, id), "boolean") == true
end

function Range.MainSpell()
	local _, class = UnitClass("player")
	for _, id in ipairs(SPELLS[readable(class, "string") or ""] or {}) do
		local info = Known(id) and call(C_Spell and C_Spell.GetSpellInfo, id)
		if type(info) == "table" then
			local low, high = readable(info.minRange, "number"), readable(info.maxRange, "number")
			-- A minimum range would fade enemies standing next to you.
			if low == 0 and high and high >= 20 then return id end
		end
	end
end

local spell, searched
-- The spell range is measured with; nil when this character has none (nothing fades then).
function Range.Spell()
	if not searched then
		searched = true
		spell = ns.db.range.by == "kick" and ns.Cast.FindKick() or Range.MainSpell()
	end
	return spell
end

function Range.Forget() spell, searched = nil, nil end

-------------------------------------------------------------------------------
-- Fading

-- Everything about a plate's fade is kept on its UnitFrame (they are pooled, see ns.UnitFrame).
-- r.on: Lens Plates fades this one now. r.touched: something of Blizzard's needs putting back.
local function Bright(uf)
	local r = uf.lensRange
	if not (r and r.touched) then return end
	r.touched = nil
	uf:SetAlpha(1)
	local casts = uf.CastBarsContainer
	if casts then
		casts:SetIgnoreParentAlpha(false)
		casts:SetAlpha(1)
	end
end

-- inRange: false, or a hidden value, which only the game itself can look at.
local function Fade(plate, uf, inRange)
	local db = ns.db.range
	uf.lensRange.touched = true
	-- What the game itself fades the plate to ("Other plates' opacity", walls and distance). Our
	-- fade goes on top of it, and the two together stop at the floor.
	local engine = readable(call(plate.GetAlpha, plate), "number") or 1
	local alpha = math.max(FLOOR, (db.alpha or 50) / 100)
	if engine > 0 then alpha = math.min(1, math.max(alpha, FLOOR / engine)) end
	if issecret(inRange) then
		uf:SetAlphaFromBoolean(inRange, 1, alpha)
	else
		uf:SetAlpha(alpha)
	end
	-- Casts stay as bright as they would be in range: free of our fade, still under the game's.
	local casts = uf.CastBarsContainer
	if casts then
		casts:SetIgnoreParentAlpha(db.keepCasts and true or false)
		casts:SetAlpha(db.keepCasts and engine or 1)
	end
end

local function Check(plate, uf)
	local r, db = uf.lensRange, ns.db.range
	if r.sample then
		-- Test mode, on this settings page: your target walks out of range and back.
		if math.floor(GetTime() / 2) % 2 == 1 then Fade(plate, uf, false) else Bright(uf) end
		return
	end
	local id = Range.Spell()
	if not id or (db.keepTarget and ns.Target.Is(r.unit, "target"))
		or readable(call(UnitIsDeadOrGhost, "player"), "boolean") then
		r.misses = 0
		return Bright(uf)
	end
	local inRange = call(C_Spell and C_Spell.IsSpellInRange, id, r.unit)
	if issecret(inRange) then return Fade(plate, uf, inRange) end
	if inRange ~= false then
		r.misses = 0
		return Bright(uf)
	end
	r.misses = (r.misses or 0) + 1
	-- Every time, not only on a change: Blizzard now and then sets the plate back to full.
	if r.misses >= MISSES then Fade(plate, uf, false) end
end

local ticker
local function Tick()
	local any = false
	for _, plate in pairs(ns.plates) do
		local uf = plate.UnitFrame
		local r = uf and uf.lensRange
		if r and r.on then
			any = true
			local ok, err = pcall(Check, plate, uf)
			if not ok then ns.LogError("Range", err) end
		end
	end
	if not any and ticker then
		ticker:Cancel()
		ticker = nil
	end
end
Range.Tick = Tick

-------------------------------------------------------------------------------
-- Module

function Range.Apply(plate, unit, info)
	local uf, db = plate.UnitFrame, ns.db.range
	local sample = ns.testMode and info.testTarget and ns.previewTab == "range" or false
	if not (db.enabled and info.isEnemy and ns.ShowsHere(db.where)) then return Range.Clear(plate) end
	local r = uf.lensRange
	if not r then
		r = {}
		uf.lensRange = r
	end
	-- A plate that has just appeared is judged at once: nothing to flicker yet.
	if not r.on or r.unit ~= unit then r.misses = MISSES - 1 end
	r.on, r.unit, r.sample = true, unit, sample
	Check(plate, uf)
	if not ticker then ticker = C_Timer.NewTicker(TICK, Tick) end
end

function Range.Clear(plate)
	local uf = ns.UnitFrame(plate)
	local r = uf and uf.lensRange
	if not r then return end
	Bright(uf)
	r.on, r.unit, r.sample, r.misses = nil, nil, nil, nil
end

-- Settings changed: "Measured with" may name another spell now.
Range.UpdateCVars = Range.Forget

local f = CreateFrame("Frame")
Range.frame = f
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do f:RegisterEvent(e) end
f:RegisterUnitEvent("UNIT_PET", "player")
f:SetScript("OnEvent", Range.Forget)

ns.RegisterModule(Range)
