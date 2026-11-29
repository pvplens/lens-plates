-- Lens Plates absorb bar: a unit's total damage absorbs (shields) drawn on its health bar, as a share
-- of its maximum health. Midnight hides health and absorb values from addons; a status bar
-- can still be given them, so the amount is never read, only drawn.

local _, ns = ...
local call = ns.Call

local Absorb = { name = "Absorb" }
ns.Absorb = Absorb

local TEXTURE = "Interface\\RaidFrame\\Shield-Fill"

local function Bar(plate)
	local hb = ns.HealthBar(plate)
	if not hb then return end
	local sb = plate.lensAbsorb
	if not sb then
		sb = CreateFrame("StatusBar", nil, hb)
		sb:SetAllPoints(hb)
		sb:SetFrameLevel((hb:GetFrameLevel() or 0) + 2)
		sb:SetStatusBarTexture(TEXTURE)
		sb:SetMinMaxValues(0, 1)
		sb:SetValue(0)
		plate.lensAbsorb = sb
	end
	return sb, hb
end

local function Update(plate, unit)
	local sb = plate.lensAbsorb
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

function Absorb.Apply(plate, unit, info)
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
	if plate.lensAbsorb then plate.lensAbsorb:Hide() end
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
