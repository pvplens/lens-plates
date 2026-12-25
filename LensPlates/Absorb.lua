-- Lens Plates absorb bar: a unit's total damage absorbs (shields) drawn on its health bar, as a share
-- of its maximum health. Midnight hides health and absorb values from addons; a status bar
-- can still be given them, so the amount is never read, only drawn.

local _, ns = ...
local call = ns.Call

local Absorb = { name = "Absorb" }
ns.Absorb = Absorb

local TEXTURE = "Interface\\RaidFrame\\Shield-Fill"

local function Bar(plate)
	local uf, hb = plate.UnitFrame, ns.HealthBar(plate)
	if not (uf and hb) then return end
	local sb = uf.lensAbsorb
	if not sb then
		sb = CreateFrame("StatusBar", nil, hb)
		sb:SetAllPoints(hb)
		sb:SetFrameLevel((hb:GetFrameLevel() or 0) + 2)
		sb:SetStatusBarTexture(TEXTURE)
		sb:SetMinMaxValues(0, 1)
		sb:SetValue(0)
		uf.lensAbsorb = sb
	end
	return sb, hb
end

local function Update(plate, unit)
	local sb = plate.UnitFrame and plate.UnitFrame.lensAbsorb
	if not (sb and sb:IsShown() and unit) then return end
	-- Test mode: a sample shield on every plate, so the look can be judged anywhere.
	if ns.testMode then
		sb:SetMinMaxValues(0, 1)
		sb:SetValue(0.3)
		return
	end
	-- Both may be secret values: passed straight to the bar, never compared.
	local max = call(UnitHealthMax, unit)
	local amount = call(UnitGetTotalAbsorbs, unit)
	if max == nil or amount == nil then
		sb:SetValue(0)
		return
	end
	pcall(sb.SetMinMaxValues, sb, 0, max)
	pcall(sb.SetValue, sb, amount)
end

-- Blizzard's over-absorb glows (shield bigger than missing health, and heal absorb bigger than
-- current health) are anchored 4 px inside the bar's end and then stick out past it. Blizzard's
-- own wide border hides that; a thin border or target outline doesn't, so the glow pokes out of
-- the bar. Keep both inside the bar, re-applied whenever Blizzard lays the plate out again.
local GLOW_WIDTH = 8

local function GlowsInside(uf)
	local hb = uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar or uf.healthBar
	if not hb then return end
	local over = uf.overAbsorbGlow or hb.overAbsorbGlow
	if over then
		pcall(function()
			over:ClearAllPoints()
			over:SetPoint("TOPRIGHT", hb, "TOPRIGHT", 0, 0)
			over:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", 0, 0)
			over:SetWidth(GLOW_WIDTH)
		end)
	end
	local heal = uf.overHealAbsorbGlow or hb.overHealAbsorbGlow
	if heal then
		pcall(function()
			heal:ClearAllPoints()
			heal:SetPoint("TOPLEFT", hb, "TOPLEFT", 0, 0)
			heal:SetPoint("BOTTOMLEFT", hb, "BOTTOMLEFT", 0, 0)
			heal:SetWidth(GLOW_WIDTH)
		end)
	end
end
Absorb.GlowsInside = GlowsInside

local function KeepGlowsInside(plate)
	local uf = plate.UnitFrame
	if not uf then return end
	if not uf.lensGlowHooked and uf.UpdateAnchors then
		uf.lensGlowHooked = true
		hooksecurefunc(uf, "UpdateAnchors", GlowsInside)
	end
	GlowsInside(uf)
end

function Absorb.Apply(plate, unit, info)
	KeepGlowsInside(plate)
	local s = ns.db.absorb
	if not s.enabled then
		Absorb.Clear(plate)
		return
	end
	local sb = Bar(plate)
	if not sb then return end
	sb:SetReverseFill(s.side == "right")
	local c = s.color
	sb:SetStatusBarColor(c.r, c.g, c.b, (s.alpha or 60) / 100)
	sb:Show()
	Update(plate, unit)
end

function Absorb.Clear(plate)
	local uf = ns.UnitFrame(plate)
	if uf and uf.lensAbsorb then uf.lensAbsorb:Hide() end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_MAXHEALTH" }) do
	pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, _, unit)
	if not (unit and ns.db and ns.db.absorb.enabled) then return end
	local plate = ns.plates and ns.plates[unit]
	if plate then Update(plate, unit) end
end)

ns.RegisterModule(Absorb)
