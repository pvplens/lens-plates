-- Lens Plates totems.
-- Midnight hides totem names and NPC IDs, so totems are recognised from what is still allowed:
--  * an enemy minion that is not a player's pet is a totem (with minion/guardian plates
--    switched off in PvP, only totems are left);
--  * casting = Capacitor, channelling = Psyfiend (checked for presence only, never read);
--  * buffs: Blizzard's aura container draws the totem's "important" buff (Grounding) and
--    its other buffs (Healing Stream etc.) with their real icons, without us reading them.

local _, ns = ...
local readable, call = ns.Readable, ns.Call

local Totems = { name = "Totems" }
ns.Totems = Totems

-- Which enemy totems get a plate: "all", "important" or "none".
local function Show()
	local w = ns.db.totems.show
	return (w == "important" or w == "none") and w or "all"
end

-- The two buff options. "Important only" needs the important buff icon (it is all that tells a
-- Grounding from the rest) and never shows the others.
local function Buffs()
	if Show() == "important" then return true, false end
	return ns.db.totems.important, ns.db.totems.otherBuffs
end

local GENERIC_ICON = "Interface\\Icons\\Spell_Nature_StoneClawTotem"
local KINDS = {
	capacitor = { icon = "Interface\\Icons\\Spell_Nature_Brilliance", color = { 0.2, 0.6, 1 } },
	-- Psyfiend lives 12 seconds; its plate appears when it is summoned.
	psyfiend = { icon = "Interface\\Icons\\Spell_Priest_Psyfiend", color = { 0.49, 0, 1 }, duration = 12 },
	generic = { icon = GENERIC_ICON, color = { 0.55, 0.75, 0.55 } },
}
local IMPORTANT_COLOR = { 1, 0.35, 0.2 }
-- Test mode's sample totems (Core.lua ns.TestTotem). Grounding and Healing Stream are plain
-- totems whose buff icon covers the totem icon, as Blizzard's aura container draws it.
local TEST_KINDS = {
	psyfiend = { kind = "psyfiend" },
	capacitor = { kind = "capacitor" },
	grounding = { kind = "generic", buff = "Interface\\Icons\\Spell_Nature_GroundingTotem", important = true },
	healingStream = { kind = "generic", buff = "Interface\\Icons\\INV_Spear_04" },
}
-- Glow around totem icons (Oliver's pick, 0.3.75): a bright edge hugging the icon, Blizzard's
-- ability proc ring, drawn additively behind the icon. Important totems glow in their own colour.
-- (Until 0.3.73 this was UI-ActionButton-Border at 1.9x, whose light sat under the icon border.)
local GLOW_TEXTURE = "Interface\\SpellActivationOverlay\\IconAlert"
local GLOW_COORDS = { 0.0078125, 0.5078125, 0.53515625, 0.78515625 } -- the white inner ring
local GLOW_SCALE = 1.6 -- the ring's inner edge meets the icon's edge

local function MakeGlow(parent, anchor, blend)
	local g = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
	g:SetTexture(GLOW_TEXTURE)
	g:SetTexCoord(GLOW_COORDS[1], GLOW_COORDS[2], GLOW_COORDS[3], GLOW_COORDS[4])
	g:SetBlendMode(blend or "ADD")
	g:SetPoint("CENTER", anchor or parent, "CENTER")
	g:Hide()
	return g
end

-- "off", "important" or "all".
local function GlowWhich()
	local w = ns.db.totems.glowWhich
	return (w == "important" or w == "all") and w or "off"
end

local function ShowGlow(g, on, color)
	if not g or (g.IsForbidden and g:IsForbidden()) then return end
	if not on then
		pcall(g.Hide, g)
		return
	end
	local size = (ns.db.totems.size or 30) * GLOW_SCALE
	pcall(g.SetSize, g, size, size)
	if color then pcall(g.SetVertexColor, g, color[1], color[2], color[3], 1) end
	pcall(g.Show, g)
end

-- The settings page's sample totem uses the same glow.
Totems.MakeGlow, Totems.ShowGlow = MakeGlow, ShowGlow

local function OtherColor()
	local c = ns.db.totems.glowColor or { r = 1, g = 0.95, b = 0.8 }
	return { c.r, c.g, c.b }
end
Totems.OtherColor = OtherColor

-- Presence check only. Comparing a hidden value with nil is allowed; anything else is not.
local function Has(fn, unit)
	local ok, result = pcall(function() return fn(unit) ~= nil end)
	return ok and result == true
end

-- playerControlled is false only when the game says so: a creature's own minion (a boss's
-- add, out in the world or in a dungeon) is not a totem.
local function IsTotem(info)
	return info.isMinion and not info.isOthersPet and not info.isFriend and not info.isPlayer
		and info.playerControlled ~= false
end

-------------------------------------------------------------------------------
-- Widgets

local function TotemFrame(plate)
	local h = ns.Icons.Holder(plate)
	local t = h.totem
	if t then return t end
	t = CreateFrame("Frame", nil, h)
	t.border = t:CreateTexture(nil, "BACKGROUND")
	t.border:SetPoint("TOPLEFT", -2, 2)
	t.border:SetPoint("BOTTOMRIGHT", 2, -2)
	t.tex = t:CreateTexture(nil, "ARTWORK")
	t.tex:SetAllPoints()
	t.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	t.glow = MakeGlow(t)
	-- Time left, as a clock sweep over the icon, for totems whose length is known.
	local ok, cd = pcall(CreateFrame, "Cooldown", nil, t, "CooldownFrameTemplate")
	if ok and cd then
		cd:SetAllPoints(t.tex)
		if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
		if cd.SetDrawEdge then cd:SetDrawEdge(false) end
		t.cd = cd
	end
	t:Hide()
	h.totem = t
	return t
end

local function InitAuraIcon(auraFrame, t, important, glows)
	auraFrame:SetAllPoints(t)
	auraFrame:SetFrameLevel(t:GetFrameLevel() + (important and 4 or 3))
	local icon = auraFrame:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(auraFrame)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if auraFrame.SetIcon then auraFrame:SetIcon(icon) end
	if important then
		local border = auraFrame:CreateTexture(nil, "BACKGROUND")
		border:SetPoint("TOPLEFT", -2, 2)
		border:SetPoint("BOTTOMRIGHT", 2, -2)
		border:SetColorTexture(unpack(IMPORTANT_COLOR))
		-- Shown with the aura, so only totems with an important buff (Grounding) glow.
		-- Normal blend, not additive: it sits over the totem's own glow and replaces its colour.
		local glow = MakeGlow(auraFrame, nil, "BLEND")
		ShowGlow(glow, GlowWhich() ~= "off", IMPORTANT_COLOR)
		-- Kept on our totem frame: Blizzard's aura frames can turn forbidden in PvP, and walking
		-- the container's children then errors ("calling SetSize on bad self").
		glows[#glows + 1] = glow
	end
	auraFrame.lensTotem = t
	if auraFrame.SetCancelAuraButtons then auraFrame:SetCancelAuraButtons(nil) end
	if auraFrame.SetHideTooltipInCombat then auraFrame:SetHideTooltipInCombat(true) end
end

-- Blizzard's aura container shows buffs that addons can't read. A container's slots are fixed
-- when it is made, so there is one per choice of the two buff options ("Important totem buffs",
-- "Other totem buffs"), made the first time a plate needs it; only the one matching the
-- options is ever switched on.
local function AuraContainer(t)
	local important, others = Buffs()
	local key = (important and "i" or "") .. (others and "o" or "")
	if key == "" then return nil end
	t.auraSets = t.auraSets or {}
	local set = t.auraSets[key]
	if set ~= nil then return set or nil end
	t.auraSets[key] = false
	if not (AuraUtil and AuraUtil.AuraFilters and AuraUtil.CreateFilterString) then return nil end
	local AF = AuraUtil.AuraFilters
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, t, "CustomAuraContainerTemplate")
	if not ok or not container then return nil end
	container:SetSize(1, 1)
	container:SetPoint("CENTER", t, "CENTER")
	container:SetFrameLevel(t:GetFrameLevel() + 2)
	if container.SetEditModePreviewEnabled then container:SetEditModePreviewEnabled(false) end
	local glows = {}
	local added = pcall(function()
		if important then
			container:AddAuraSlot("Important", AuraUtil.CreateFilterString(AF.Helpful, AF.Important), {
				initializeFrame = function(auraFrame) InitAuraIcon(auraFrame, t, true, glows) end,
			})
		end
		if others then
			container:AddAuraSlot("Others", AuraUtil.CreateFilterString(AF.Helpful, "!" .. AF.Important), {
				initializeFrame = function(auraFrame) InitAuraIcon(auraFrame, t, false, glows) end,
			})
		end
	end)
	if not added then
		pcall(container.Hide, container)
		return nil
	end
	container.lensGlows = glows
	t.auraSets[key] = container
	return container
end

local function SetAuras(t, unit)
	local want = unit and AuraContainer(t) or nil
	-- Every other container on this plate goes off: the options changed, or the plate no longer
	-- shows a plain totem.
	for _, container in pairs(t.auraSets or {}) do
		if container and container ~= want then
			pcall(container.SetEnabled, container, false)
			pcall(container.Hide, container)
		end
	end
	t.auras = want
	if want then
		pcall(want.SetUnit, want, unit)
		pcall(want.SetEnabled, want, true)
		pcall(want.Show, want)
	end
end

-- Test mode's stand-in for a buff Blizzard's aura container would draw on a real totem.
local function SetSampleBuff(t, sample)
	local important, others = Buffs()
	local want = sample and sample.buff and ((sample.important and important) or (not sample.important and others))
	if not want then
		if t.sample then t.sample:Hide() end
		return
	end
	local b = t.sample
	if not b then
		b = CreateFrame("Frame", nil, t)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.border = b:CreateTexture(nil, "BACKGROUND")
		b.border:SetPoint("TOPLEFT", -2, 2)
		b.border:SetPoint("BOTTOMRIGHT", 2, -2)
		b.border:SetColorTexture(unpack(IMPORTANT_COLOR))
		b.glow = MakeGlow(b, nil, "BLEND")
		t.sample = b
	end
	b:SetAllPoints(t)
	b:SetFrameLevel(t:GetFrameLevel() + (sample.important and 4 or 3))
	b.icon:SetTexture(sample.buff)
	b.border:SetShown(sample.important and true or false)
	ShowGlow(b.glow, sample.important and GlowWhich() ~= "off", IMPORTANT_COLOR)
	b:Show()
end

-- Health bar tint that survives Blizzard's own colour updates.
local function BarTexture(plate)
	return ns.HealthBar(plate)
end

local function TintBar(plate, color)
	local bar = BarTexture(plate)
	if not bar then return end
	bar.lensTotemColor = color
	if not bar.lensHooked then
		bar.lensHooked = true
		hooksecurefunc(bar, "SetStatusBarColor", function(self)
			local c = self.lensTotemColor
			if c then
				local tex = self:GetStatusBarTexture()
				if tex then tex:SetVertexColor(c[1], c[2], c[3]) end
			end
		end)
	end
	if color then
		local tex = bar:GetStatusBarTexture()
		if tex then tex:SetVertexColor(color[1], color[2], color[3]) end
	end
end

-- "Important only" and "None" hide a totem's plate piece by piece, not the whole unit frame: our
-- icon (and the buff Blizzard draws on it) hangs from that frame and has to stay visible, and
-- Range.lua fades it. A raid marker stays too: someone put it there on purpose.
-- Kept on the unit frame, because those are pooled (see ns.UnitFrame).
local function SetHidden(plate, hide)
	local uf = ns.UnitFrame(plate)
	if not uf or not (hide or uf.lensTotemHidden) then return end
	uf.lensTotemHidden = hide or nil
	local bar, name = uf.HealthBarsContainer or uf.healthBar, uf.name
	-- What Style.lua hides for its own reasons stays hidden.
	if bar then bar:SetAlpha((hide or uf.lensBarHidden == bar) and 0 or 1) end
	if name then name:SetAlpha((hide or name.lensNpcHidden) and 0 or 1) end
	for _, key in ipairs({ "AurasFrame", "ClassificationFrame" }) do
		if uf[key] then pcall(uf[key].SetAlpha, uf[key], hide and 0 or 1) end
	end
	-- An unseen plate must not push the others around. Style.lua, which runs before us, puts the
	-- plate's own stacking zone back as soon as it is no longer hidden (lensStackMode).
	if hide and plate.SetStackingBoundsFrame and bar then
		local zone = uf.lensTotemZone
		if not zone then
			zone = CreateFrame("Frame", nil, uf)
			zone:SetSize(1, 1)
			zone:SetPoint("CENTER", bar, "CENTER")
			uf.lensTotemZone = zone
		end
		if pcall(plate.SetStackingBoundsFrame, plate, zone) then plate.lensStackMode = "totem" end
	end
end

-------------------------------------------------------------------------------

function Totems.Apply(plate, unit, info)
	local s, show = ns.db.totems, Show()
	if not (IsTotem(info) and ns.ShowsHere(s.where)) or (show == "all" and not s.enabled) then
		Totems.Clear(plate)
		return
	end
	-- A totem you target or focus always has its plate. (Test mode's sample is your target, and
	-- has to show what the setting does.)
	local picked = not info.testTotem and (info.sigTarget or info.sigFocus)
	if show == "none" then
		-- The game's own setting (UpdateCVars) takes these plates away. This covers the ones
		-- already up while that waits for combat to end.
		Totems.Clear(plate)
		SetHidden(plate, not picked)
		return
	end
	local t = TotemFrame(plate)
	-- First seen = summoned: the plate appears with the totem.
	-- A test totem counts as summoned each time the sample changes.
	local seen = unit .. (info.testTotem or "")
	if plate.lensTotemUnit ~= seen then
		plate.lensTotemUnit, plate.lensTotemSince, plate.lensTotemKind = seen, GetTime(), nil
	end
	local kind = "generic"
	local sample = info.testTotem and TEST_KINDS[info.testTotem]
	if sample then
		kind = sample.kind
	elseif Has(UnitChannelInfo, unit) then
		kind = "psyfiend"
	elseif Has(UnitCastingInfo, unit) then
		kind = "capacitor"
	end
	-- A totem seen casting stays what it was: a Capacitor that has gone off, or a Psyfiend
	-- between channels, used to drop back to the plain totem icon.
	if not sample then
		if kind == "generic" then kind = plate.lensTotemKind or kind else plate.lensTotemKind = kind end
	end
	local k = KINDS[kind]
	-- Placed by the plate as it is when shown: ns.Anchor skips a bar or name at no opacity, so
	-- the icon of a hidden plate would sit elsewhere. Hidden again below.
	SetHidden(plate, false)
	t:ClearAllPoints()
	t:SetPoint("BOTTOM", ns.Anchor(plate), "TOP", s.x, s.y)
	t:SetSize(s.size, s.size)
	t.tex:SetTexture(k.icon)
	local important = kind ~= "generic"
	-- "Important only": a totem that isn't casting may still be a Grounding, which only
	-- Blizzard's buff icon can show. So its plate and plain icon go, and the buff icon stays
	-- ready on top of them.
	local plain = show == "important" and not important
	t.tex:SetShown(not plain)
	t.border:SetShown(not plain)
	SetHidden(plate, plain and not picked)
	-- The border and glow take the totem's own colour (Psyfiend purple, Capacitor blue).
	t.border:SetColorTexture(unpack(important and k.color or { 0, 0, 0 }))
	local which = GlowWhich()
	ShowGlow(t.glow, not plain and (which == "all" or (important and which == "important")), important and k.color or OtherColor())
	for _, container in pairs(t.auraSets or {}) do
		for _, glow in ipairs(container and container.lensGlows or {}) do
			ShowGlow(glow, which ~= "off", IMPORTANT_COLOR)
		end
	end
	if t.cd then
		if s.timer and k.duration then
			t.cd:SetCooldown(plate.lensTotemSince, k.duration)
			t.cd:Show()
		else
			t.cd:Hide()
		end
	end
	t:Show()
	SetAuras(t, (kind == "generic" and not sample) and unit or nil)
	SetSampleBuff(t, sample)
	if s.colorBar then
		TintBar(plate, important and IMPORTANT_COLOR or k.color)
	else
		TintBar(plate, nil)
	end
end

function Totems.Clear(plate)
	local uf = ns.UnitFrame(plate)
	local h = uf and uf.lensHolder
	SetHidden(plate, false)
	plate.lensTotemUnit, plate.lensTotemSince, plate.lensTotemKind = nil, nil, nil
	if h and h.totem then
		h.totem:Hide()
		SetAuras(h.totem, nil)
		SetSampleBuff(h.totem, nil)
	end
	local bar = uf and (uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar))
	if bar and bar.lensTotemColor then
		bar.lensTotemColor = nil
		-- Let Blizzard repaint its own colour. (A plate whose unit left has no frame to repaint;
		-- Blizzard colours it for its next unit.)
		if plate.UnitFrame and CompactUnitFrame_UpdateHealthColor then pcall(CompactUnitFrame_UpdateHealthColor, uf) end
	end
end

-------------------------------------------------------------------------------
-- Nameplate settings in PvP: enemy totems on (off with "None"), other minions off, restored on
-- the way out.

local CVARS = {
	nameplateShowEnemyTotems = "1",
	nameplateShowEnemyMinions = "0",
	nameplateShowEnemyGuardians = "0",
	nameplateShowEnemyMinus = "0",
}

function Totems.UpdateCVars()
	local s, show = ns.db.totems, Show()
	local where = ns.context
	local inPvP = where == "arena" or where == "bg" or where == "blitz"
	local values
	if ns.ShowsHere(s.where) then
		if (s.enabled or show ~= "all") and s.manageCVars and inPvP then
			values = {}
			for name, value in pairs(CVARS) do values[name] = value end
		end
		if show == "none" then
			values = values or {}
			values.nameplateShowEnemyTotems = "0"
		end
	end
	ns.WantCVars("totems", values)
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_STOP" }) do
	events:RegisterEvent(e)
end
-- Only plates that show a totem: every player's casts fire these too, and redoing a whole
-- plate for each one was a lot of wasted work in a big fight.
events:SetScript("OnEvent", function(_, _, unit)
	local plate = type(unit) == "string" and ns.plates[unit]
	if plate and plate.lensTotemUnit then ns.RefreshUnit(unit) end
end)

ns.RegisterModule(Totems)
