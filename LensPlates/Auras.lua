-- Lens Plates and MiniAuras. MiniAuras draws crowd control, defensives and important buffs on
-- nameplates; Lens Plates has no icons of its own for those and fits in with it instead.
-- Its settings (MiniAurasDB.Modules.Nameplates, as of 5.50) are only read, except from a button.

local _, ns = ...

local Auras = { name = "Auras" }
ns.Auras = Auras

function Auras.HasMiniAuras()
	return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("MiniAuras")) == true
end

-- Its nameplate settings, or nil when they aren't where we know them.
local function MiniNameplates()
	local db = rawget(_G, "MiniAurasDB")
	local np = type(db) == "table" and type(db.Modules) == "table" and db.Modules.Nameplates
	return type(np) == "table" and np or nil
end

-- The one MiniAuras setting we change, and only from a button: without it, its icons keep to
-- Blizzard's plate box and miss a bar we have made wider, narrower or taller.
function Auras.LineUpMiniAuras()
	local L, np = ns.L, MiniNameplates()
	if not np or type(np.AnchorToHealthBar) ~= "boolean" then
		return ns.Print(L["Couldn't find that setting. In MiniAuras, open Nameplates and turn on Anchor to Health Bar."])
	end
	if np.AnchorToHealthBar then return ns.Print(L["MiniAuras already follows your health bars."]) end
	np.AnchorToHealthBar = true
	ns.Print(L["MiniAuras now follows your health bars. Type /reload to move the icons already on screen."])
end

function Auras.OpenMiniAuras()
	local open = SlashCmdList and SlashCmdList.MINIAURAS
	if open and not InCombatLockdown() then pcall(open, "") end
end

-- Whether its nameplate icons are on in this kind of place. Outside PvP,
-- test mode shows it as it would be in an arena.
local function MiniActive(where)
	if type(where) ~= "table" then return false end
	local _, instance = IsInInstance()
	return (where.Always or where[instance == "pvp" and "BattleGrounds" or "Arena"]) and true or false
end

-- Test mode shows a friendly target as an enemy, but MiniAuras' own test only draws on real
-- enemies. So its enemy bars are sketched on that target, where and as big as its settings say.
local MINI_SAMPLES = {
	{ "ShowCrowdControl", "Interface\\Icons\\Ability_Rogue_KidneyShot" },
	{ "ShowDefensives", "Interface\\Icons\\Spell_Holy_DivineShield" },
	{ "ShowImportant", "Interface\\Icons\\Spell_Holy_AvengineWrath" },
}
local MINI_GROW = {
	LEFT = { "RIGHT", "LEFT", -1, 0 }, RIGHT = { "LEFT", "RIGHT", 1, 0 }, CENTER = { "CENTER", "CENTER", 1, 0 },
	DOWN = { "TOP", "BOTTOM", 0, -1 }, UP = { "BOTTOM", "TOP", 0, 1 },
}

local function MiniBar(f, bar, rel)
	local icons = type(bar.Icons) == "table" and bar.Icons or {}
	local offset = type(bar.Offset) == "table" and bar.Offset or {}
	local size, gap = tonumber(icons.Size) or 35, tonumber(icons.Spacing) or 2
	local g = MINI_GROW[bar.Grow] or MINI_GROW.CENTER
	local shown = {}
	for _, sample in ipairs(MINI_SAMPLES) do if bar[sample[1]] then shown[#shown + 1] = sample[2] end end
	-- A centred row spreads both ways.
	local start = g == MINI_GROW.CENTER and -(#shown - 1) * (size + gap) / 2 or 0
	for i, texture in ipairs(shown) do
		local icon = f.samples[i]
		if not icon then
			icon = f:CreateTexture(nil, "ARTWORK")
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			f.samples[i] = icon
		end
		local step = start + (i - 1) * (size + gap)
		icon:SetTexture(texture)
		icon:SetSize(size, size)
		icon:ClearAllPoints()
		icon:SetPoint(g[1], rel, g[2], (tonumber(offset.X) or 0) + g[3] * step, (tonumber(offset.Y) or 0) + g[4] * step)
		icon:Show()
	end
	for i = #shown + 1, #f.samples do f.samples[i]:Hide() end
end

local function MiniSamples(plate, unit, info)
	local uf = ns.UnitFrame(plate)
	local h = uf and uf.lensMini
	local np = ns.testMode and info and info.isEnemy and not info.testTotem and Auras.HasMiniAuras() and MiniNameplates()
	local friend = np and ns.Readable(ns.Call(UnitIsFriend, "player", unit), "boolean")
	if not (friend and type(np.Enemy) == "table" and MiniActive(np.Enabled)) then
		if h then h:Hide() end
		return
	end
	if not uf then return end
	if not h then
		h = CreateFrame("Frame", nil, uf)
		h:SetAllPoints(uf)
		h.bars = {}
		uf.lensMini = h
	end
	h:SetFrameLevel((uf:GetFrameLevel() or 0) + 10)
	local rel = np.AnchorToHealthBar and uf.HealthBarsContainer or plate
	for _, key in ipairs({ "Bar1", "Bar2" }) do
		local bar, f = np.Enemy[key], h.bars[key]
		if type(bar) == "table" and bar.Enabled then
			if not f then
				f = CreateFrame("Frame", nil, h)
				f:SetAllPoints(h)
				f.samples = {}
				h.bars[key] = f
			end
			if f.SetIgnoreParentScale then f:SetIgnoreParentScale(np.ScaleWithNameplate == false) end
			MiniBar(f, bar, rel)
			f:Show()
		elseif f then
			f:Hide()
		end
	end
	h:Show()
end

Auras.Apply = MiniSamples
Auras.Clear = function(plate) MiniSamples(plate) end

ns.RegisterModule(Auras)
