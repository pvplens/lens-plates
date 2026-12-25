-- Lens Plates auras: crowd control, defensives and buffs on player plates.
-- Off by default. Each kind has its own switch, and sits in one shared group or in a spot of
-- its own (<kind>Own) with its own position and size.
--
-- Addons can't read auras in PvP (Midnight). Blizzard's 12.1 aura container is given the unit
-- and one filter per kind, and Blizzard's own code finds the auras and draws them into our
-- frames, with the time left. Proven on enemy players in arena and battlegrounds (2026-12-12).

local _, ns = ...

local Auras = { name = "Auras" }
ns.Auras = Auras

-- Kind, setting, filter. Border colours are settings (<kind>Color). Negations keep one aura in one kind, in this order.
-- "important" is Blizzard's own flag. Power Infusion and Innervate don't carry it (MiniAuras'
-- in-game scan, 12.1), and a spell ID filter is refused for buffs on enemies, so those two can
-- only come in as purgeable magic: see Filter.
Auras.KINDS = {
	{ key = "cc", filter = "HARMFUL|CROWD_CONTROL",
		sample = "Interface\\Icons\\Ability_Rogue_KidneyShot" },
	{ key = "big", filter = "HELPFUL|BIG_DEFENSIVE",
		sample = "Interface\\Icons\\Spell_Holy_DivineShield" },
	{ key = "external", filter = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE",
		sample = "Interface\\Icons\\Spell_Holy_PainSupression" },
	{ key = "important", filter = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE",
		sample = "Interface\\Icons\\Spell_Holy_AvengineWrath" },
	-- Short buffs only: without a cap every hour-long buff (Mark of the Wild, Fortitude,
	-- Arcane Intellect) shows, and those crowd out what is worth a purge.
	{ key = "purge",
		sample = "Interface\\Icons\\Spell_Holy_PowerInfusion" },
}

Auras.PURGE_WHICH = {
	{ "all", "Every purgeable buff" },
	{ "important", "Only important ones" },
}

-- Where a spot sits: which side of the health bar, and which way it grows.
Auras.PLACES = {
	{ "right", "Right of the health bar" },
	{ "left", "Left of the health bar" },
	{ "above", "Above the name" },
	{ "aboveEnd", "Above the name, from the right end" },
	{ "below", "Below the health bar" },
	{ "belowEnd", "Below the health bar, from the right end" },
}
local PLACE = {
	right = { point = "LEFT", rel = "RIGHT", x = 4, y = 0, grow = "Right" },
	left = { point = "RIGHT", rel = "LEFT", x = -4, y = 0, grow = "Left" },
	above = { point = "BOTTOMLEFT", rel = "TOPLEFT", x = 0, y = 22, grow = "Right" },
	aboveEnd = { point = "BOTTOMRIGHT", rel = "TOPRIGHT", x = 0, y = 22, grow = "Left" },
	below = { point = "TOPLEFT", rel = "BOTTOMLEFT", x = 0, y = -22, grow = "Right" },
	belowEnd = { point = "TOPRIGHT", rel = "BOTTOMRIGHT", x = 0, y = -22, grow = "Left" },
}

local function Settings() return ns.db.auras end

-- Enemies only: on an ally the wide filter would show every heal over time.
local function PurgeAll(s, isEnemy) return s.purge and s.purgeAll and isEnemy and true or false end

-- The filter of a kind. Purgeable depends on settings: whether someone in the group must be
-- able to purge the buff, and whether every such buff shows or only the ones Blizzard marks as
-- important. A buff that is both goes to one kind: purgeable when it shows only those, important
-- otherwise. There is no list of spell IDs: the game refuses those for buffs on enemies
-- (AuraContainerUtil.CanApplyIdentityCandidateFilters).
local function Filter(kind, s, purgeAll)
	local token = purgeAll and "DISPELLABLE" or "RAID_PLAYER_DISPELLABLE"
	local only = s.purge and s.purgeWhich == "important"
	if kind.key == "purge" then
		local filter = "HELPFUL|" .. token .. "|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE"
		if only then return filter .. "|IMPORTANT" end
		return s.important and filter .. "|!IMPORTANT" or filter
	elseif kind.key == "important" and only then
		return kind.filter .. "|!" .. token
	end
	return kind.filter
end

-- MiniAuras draws the same Blizzard groups on nameplates (two bars a side). Its settings are only
-- read, never changed: MiniAurasDB.Modules.Nameplates, as of 5.50. Anything we don't recognise
-- counts as not showing, so our icon stays.
local MINI_FLAG = { cc = "ShowCrowdControl", big = "ShowDefensives", external = "ShowDefensives", important = "ShowImportant" }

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

-- Whether its nameplate icons are on in this kind of place. preview: as it would be in an arena.
local function MiniActive(where, preview)
	if type(where) ~= "table" then return false end
	local _, instance = IsInInstance()
	local raid = IsInRaid and IsInRaid()
	local place = instance == "arena" and "Arena" or instance == "pvp" and "BattleGrounds"
		or preview and "Arena" or raid and "Raid" or instance == "none" and "World" or "Dungeons"
	return (where.Always or where[place]) and true or false
end

-- True when MiniAuras shows this kind on this side.
local function InMiniAuras(s, kind, isEnemy, preview)
	if not s.skipMiniAuras or not Auras.HasMiniAuras() then return false end
	local flag = MINI_FLAG[kind.key]
	if kind.key == "purge" and s.purgeWhich == "important" then flag = MINI_FLAG.important end
	if not flag then return false end
	local np = MiniNameplates()
	local side = np and np[isEnemy and "Enemy" or "Friendly"]
	if type(side) ~= "table" or not MiniActive(np.Enabled, preview) then return false end
	for _, bar in ipairs({ "Bar1", "Bar2" }) do
		local b = side[bar]
		if type(b) == "table" and b.Enabled and b[flag] then return true end
	end
	return false
end

-- Where the kinds that are on go: first the group, then each kind that has a spot of its own.
local function Spots(s, skip)
	local group = { id = "group", kinds = {}, place = PLACE[s.place] or PLACE.right, x = s.x or 0, y = s.y or 0, size = s.size }
	local spots = { group }
	for _, kind in ipairs(Auras.KINDS) do
		local k = kind.key
		if skip and skip(kind) then
			-- MiniAuras has it.
		elseif s[k] and s[k .. "Own"] then
			spots[#spots + 1] = { id = k, kinds = { kind }, place = PLACE[s[k .. "Place"]] or PLACE.right,
				x = s[k .. "X"] or 0, y = s[k .. "Y"] or 0, size = s[k .. "Size"] or s.size }
		elseif s[k] then
			group.kinds[#group.kinds + 1] = kind
		end
	end
	return spots
end

local function Color(s, kind)
	local c = s[kind.key .. "Color"]
	return c.r, c.g, c.b
end

-- Everything that needs another container when it changes.
local function BuildKey(s, spot, purgeAll)
	local parts = { spot.size, spot.place.grow, tostring(s.timer), s.max, s.gap, s.border, purgeAll and "all" or "group", s.important and "i" or "-",
		s.purge and s.purgeWhich or "-", s.purgeMax }
	for _, kind in ipairs(spot.kinds) do
		parts[#parts + 1] = kind.key .. string.format(":%.3f:%.3f:%.3f", Color(s, kind))
	end
	return table.concat(parts, "|")
end

-- One frame per spot, made when it is first needed.
local function SpotFrame(h, id)
	local f = h.spots[id]
	if not f then
		f = CreateFrame("Frame", nil, h)
		f:SetSize(1, 1)
		f.samples = {}
		h.spots[id] = f
	end
	return f
end

-- Kept on the unit frame, never on the plate: Blizzard hands plates another unit frame between
-- units (see ns.UnitFrame).
local function Holder(plate)
	local parent = ns.UnitFrame(plate) or plate
	local h = parent.lensAuras
	if h then return h end
	h = CreateFrame("Frame", nil, parent)
	h:SetAllPoints(parent)
	h:SetFrameLevel((parent:GetFrameLevel() or 0) + 25)
	h.spots = {}
	parent.lensAuras = h
	return h
end

local function Place(f, spot, rel)
	local p = spot.place
	f:ClearAllPoints()
	f:SetPoint(p.point, rel, p.rel, p.x + spot.x, p.y + spot.y)
end

local function Inset(icon, border)
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", border, -border)
	icon:SetPoint("BOTTOMRIGHT", -border, border)
end

-- One aura frame. Made by Blizzard's container; ours to dress, once, before it is locked.
local function InitFrame(auraFrame, kind, size)
	local s = Settings()
	pcall(auraFrame.SetSize, auraFrame, size, size)
	local border = auraFrame:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints(auraFrame)
	local red, green, blue = Color(s, kind)
	border:SetColorTexture(red, green, blue, 1)
	local icon = auraFrame:CreateTexture(nil, "ARTWORK")
	Inset(icon, s.border)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if auraFrame.SetIcon then pcall(auraFrame.SetIcon, auraFrame, icon) end
	local ok, cd = pcall(CreateFrame, "Cooldown", nil, auraFrame, "CooldownFrameTemplate")
	if ok and cd then
		cd:SetAllPoints(icon)
		pcall(cd.SetDrawSwipe, cd, false)
		pcall(cd.SetDrawEdge, cd, false)
		pcall(cd.SetDrawBling, cd, false)
		pcall(cd.SetHideCountdownNumbers, cd, not s.timer)
		if cd.EnableMouse then pcall(cd.EnableMouse, cd, false) end
		if auraFrame.SetDurationCooldown then pcall(auraFrame.SetDurationCooldown, auraFrame, cd) end
	end
	if auraFrame.SetCancelAuraButtons then pcall(auraFrame.SetCancelAuraButtons, auraFrame, nil) end
	if auraFrame.SetHideTooltipInCombat then pcall(auraFrame.SetHideTooltipInCombat, auraFrame, true) end
	if auraFrame.SetMouseMotionEnabled then pcall(auraFrame.SetMouseMotionEnabled, auraFrame, false) end
	if auraFrame.SetMouseClickEnabled then pcall(auraFrame.SetMouseClickEnabled, auraFrame, false) end
end

-- While a slider or the colour picker is dragged every step is another setting; containers can't
-- be thrown away, so the old ones stay until the settings have been still for a moment.
local SETTLE = 0.4
local settled, waiting
local function Signature(s)
	local parts = {}
	for _, spot in ipairs(Spots(s)) do parts[#parts + 1] = spot.id .. "=" .. BuildKey(s, spot, s.purgeAll) end
	return table.concat(parts, ";")
end

local function Settled(s)
	local now = Signature(s)
	if settled == nil or settled == now or not (C_Timer and C_Timer.After) then
		settled, waiting = now, nil
		return true
	end
	if waiting ~= now then
		waiting = now
		C_Timer.After(SETTLE, function()
			if waiting ~= now then return end
			settled, waiting = now, nil
			ns.RefreshAll()
		end)
	end
	return false
end

-- The container of a spot, built for its current kinds and size. A settings change builds a new one
-- (Blizzard's aura groups can't be taken out again); the old one is switched off, hidden and
-- kept, since a frame can go back and forth between an enemy and an ally.
local function Container(h, spot, isEnemy)
	local s = Settings()
	local p = spot.place
	local purgeAll = PurgeAll(s, isEnemy)
	local key = BuildKey(s, spot, purgeAll)
	if h.container and h.containerKey == key then return h.container end
	if h.container then
		pcall(h.container.SetEnabled, h.container, false)
		h.container:Hide()
		h.container = nil
	end
	h.containers = h.containers or {}
	if h.containers[key] then
		h.container, h.containerKey = h.containers[key], key
		return h.container
	end
	if not (AnchorUtil and AnchorUtil.FlowDirection) then return nil end
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
	if not ok or not c then return nil end
	c:SetSize(1, 1)
	c:SetPoint(p.grow == "Left" and "RIGHT" or "LEFT", h, "CENTER")
	if c.SetEditModePreviewEnabled then pcall(c.SetEditModePreviewEnabled, c, false) end
	local size = spot.size
	local layout = { elementSpacing = s.gap, lineSpacing = s.gap, groupLineSpacing = s.gap,
		elementWidth = size, elementHeight = size, maximumLineSize = math.huge }
	for _, kind in ipairs(spot.kinds) do
		local filter = Filter(kind, s, purgeAll)
		local opts = {
			maxFrameCount = s.max,
			sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Expiration or nil,
			sortDirection = AuraContainerSortDirection and AuraContainerSortDirection.Normal or nil,
			layout = layout,
			candidateFilters = kind.key == "purge" and { maxDuration = s.purgeMax } or nil,
			initializeFrame = function(auraFrame) InitFrame(auraFrame, kind, size) end,
		}
		local added = pcall(c.AddAuraGroup, c, kind.key, filter, opts)
		-- A game version without that candidate filter: the group without it beats no group.
		if not added and opts.candidateFilters then
			opts.candidateFilters = nil
			added = pcall(c.AddAuraGroup, c, kind.key, filter, opts)
		end
		if added and c.SetAuraGroupLayout then pcall(c.SetAuraGroupLayout, c, kind.key, layout) end
		if not added then ns.LogError("Auras", "aura group " .. kind.key .. " could not be made") end
	end
	local F = AnchorUtil.FlowDirection
	pcall(c.SetFlowLayoutAnchorPoint, c, p.grow == "Left" and "RIGHT" or "LEFT")
	pcall(c.SetFlowLayoutGrowthDirection, c, p.grow == "Left" and F.Left or F.Right, F.Up)
	pcall(c.SetFlowLayoutMaximumLineSize, c, math.huge)
	pcall(c.SetEnabled, c, false)
	h.container, h.containerKey, h.containers[key] = c, key, c
	return c
end

-- Test mode: real auras can't be faked, so one sample icon of each kind that is on stands in,
-- to judge size and place anywhere.
local function Sample(f, kind, i)
	local s = Settings()
	local icon = f.samples[i]
	if not icon then
		icon = CreateFrame("Frame", nil, f)
		icon.border = icon:CreateTexture(nil, "BACKGROUND")
		icon.border:SetAllPoints(icon)
		icon.icon = icon:CreateTexture(nil, "ARTWORK")
		icon.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon.time = icon:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		icon.time:SetPoint("CENTER", icon.icon, "CENTER", 0, 0)
		f.samples[i] = icon
	end
	Inset(icon.icon, s.border)
	local r, g, b = Color(s, kind)
	icon.border:SetColorTexture(r, g, b, 1)
	icon.icon:SetTexture(kind.sample)
	icon.time:SetText(tostring(2 + i * 2))
	icon.time:SetShown(s.timer and true or false)
	return icon
end

-- A kind MiniAuras shows in a match is faded: it won't be drawn there.
local function ShowSamples(f, spot, isEnemy)
	local left = spot.place.grow == "Left"
	local step = (spot.size + Settings().gap) * (left and -1 or 1)
	for i, kind in ipairs(spot.kinds) do
		local icon = Sample(f, kind, i)
		icon:SetSize(spot.size, spot.size)
		icon:SetAlpha(InMiniAuras(Settings(), kind, isEnemy, true) and 0.3 or 1)
		icon:ClearAllPoints()
		icon:SetPoint(left and "RIGHT" or "LEFT", f, "CENTER", (i - 1) * step, 0)
		icon:Show()
	end
	for i = #spot.kinds + 1, #f.samples do f.samples[i]:Hide() end
end

local function SpotOff(f)
	if f.container then pcall(f.container.SetEnabled, f.container, false) end
	for _, icon in ipairs(f.samples) do icon:Hide() end
	f:Hide()
end

-- Draws each spot in use with draw(frame, spot) and switches the others off.
local function DrawSpots(h, rel, draw, skip)
	local used = {}
	for _, spot in ipairs(Spots(Settings(), skip)) do
		if #spot.kinds > 0 then
			used[spot.id] = true
			local f = SpotFrame(h, spot.id)
			Place(f, spot, rel)
			f:Show()
			draw(f, spot)
		end
	end
	for id, f in pairs(h.spots) do if not used[id] then SpotOff(f) end end
	h:Show()
end

-- The same samples on the settings page's preview plates (Options.lua).
function Auras.DrawPreview(p, sample, on)
	local s = Settings()
	local h = p.auraHolder
	on = on and s.enabled and (sample.friendly and s.friendly or not sample.friendly and s.enemy)
	if not on then
		if h then h:Hide() end
		return
	end
	if not h then
		h = CreateFrame("Frame", nil, p)
		h:SetAllPoints(p)
		h.spots = {}
		p.auraHolder = h
	end
	DrawSpots(h, p.bar:IsShown() and p.bar or p.name, function(f, spot) ShowSamples(f, spot, not sample.friendly) end)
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
	if not (friend and type(np.Enemy) == "table" and MiniActive(np.Enabled, true)) then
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

local function Off(plate)
	local uf = ns.UnitFrame(plate)
	local h = uf and uf.lensAuras
	if not h then return end
	for _, f in pairs(h.spots) do SpotOff(f) end
	h:Hide()
end

local function AnyKind(s)
	for _, kind in ipairs(Auras.KINDS) do if s[kind.key] then return true end end
	return false
end

function Auras.Apply(plate, unit, info)
	local s = Settings()
	MiniSamples(plate, unit, info)
	local side = (info.isEnemy and s.enemy) or (info.isFriend and s.friendly)
	if not (s.enabled and AnyKind(s) and side and (info.isPlayer or ns.testMode) and not info.testTotem and ns.ShowsHere(s.where)) then
		return Off(plate)
	end
	local h = Holder(plate)
	local uf = plate.UnitFrame
	local rel = (uf and uf.HealthBarsContainer) or ns.HealthBar(plate) or uf or plate
	if ns.testMode then
		return DrawSpots(h, rel, function(f, spot)
			if f.container then pcall(f.container.SetEnabled, f.container, false) end
			ShowSamples(f, spot, info.isEnemy)
		end)
	end
	if not Settled(s) then
		for _, f in pairs(h.spots) do
			for _, icon in ipairs(f.samples) do icon:Hide() end
		end
		return
	end
	DrawSpots(h, rel, function(f, spot)
		for _, icon in ipairs(f.samples) do icon:Hide() end
		local c = Container(f, spot, info.isEnemy)
		if not c then return end
		c:Show()
		pcall(c.SetUnit, c, unit)
		pcall(c.SetEnabled, c, true)
	end, function(kind) return InMiniAuras(s, kind, info.isEnemy) end)
end

function Auras.Clear(plate)
	Off(plate)
	MiniSamples(plate)
end

ns.RegisterModule(Auras)
