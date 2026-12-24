-- Lens Plates auras: crowd control and defensives on player plates, as one group of icons.
-- Off by default. Each kind has its own switch; the group can be moved.
--
-- Addons can't read auras in PvP (Midnight). Blizzard's 12.1 aura container is given the unit
-- and one filter per kind, and Blizzard's own code finds the auras and draws them into our
-- frames, with the time left. Proven on enemy players in arena and battlegrounds (2026-12-12).

local _, ns = ...

local Auras = { name = "Auras" }
ns.Auras = Auras

-- Kind, setting, filter, border colour. Negations keep one aura in one kind, in this order.
-- "important" is Blizzard's own flag. Power Infusion and Innervate don't carry it (MiniAuras'
-- in-game scan, 12.1), and a spell ID filter is refused for buffs on enemies, so those two can
-- only come in as purgeable magic: see Filter.
Auras.KINDS = {
	{ key = "cc", filter = "HARMFUL|CROWD_CONTROL", color = { 0.9, 0.16, 0.16 },
		sample = "Interface\\Icons\\Ability_Rogue_KidneyShot" },
	{ key = "big", filter = "HELPFUL|BIG_DEFENSIVE", color = { 1, 0.59, 0.08 },
		sample = "Interface\\Icons\\Spell_Holy_DivineShield" },
	{ key = "external", filter = "HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE", color = { 0.24, 0.86, 0.35 },
		sample = "Interface\\Icons\\Spell_Holy_PainSupression" },
	{ key = "important", filter = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", color = { 0.78, 0.35, 1 },
		sample = "Interface\\Icons\\Spell_Holy_AvengineWrath" },
	-- Short buffs only: without a cap every hour-long buff (Mark of the Wild, Fortitude,
	-- Arcane Intellect) shows, and those crowd out what is worth a purge.
	{ key = "purge", filter = "HELPFUL|RAID_PLAYER_DISPELLABLE|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", color = { 0.2, 0.55, 1 },
		candidates = { maxDuration = 60 }, sample = "Interface\\Icons\\Spell_Holy_PowerInfusion" },
}
local BORDER = 2
local GAP = 2
local MAX_PER_KIND = 4

-- Where the group sits: which side of the health bar, and which way it grows.
Auras.PLACES = {
	{ "right", "Right of the health bar" },
	{ "left", "Left of the health bar" },
	{ "above", "Above the name" },
}
local PLACE = {
	right = { point = "LEFT", rel = "RIGHT", x = 4, y = 0, grow = "Right" },
	left = { point = "RIGHT", rel = "LEFT", x = -4, y = 0, grow = "Left" },
	above = { point = "BOTTOMLEFT", rel = "TOPLEFT", x = 0, y = 22, grow = "Right" },
}

local function Settings() return ns.db.auras end

-- Enemies only: on an ally the wide filter would show every heal over time.
local function PurgeAll(s, isEnemy) return s.purge and s.purgeAll and isEnemy and true or false end

-- The purge filter depends on two settings: whether someone in the group must be able to purge
-- the buff, and whether important buffs already have a kind of their own.
local function Filter(kind, s, purgeAll)
	if kind.key ~= "purge" then return kind.filter end
	local filter = kind.filter
	if purgeAll then filter = filter:gsub("RAID_PLAYER_DISPELLABLE", "DISPELLABLE") end
	if s.important then filter = filter .. "|!IMPORTANT" end
	return filter
end

-- Everything that needs another container when it changes.
local function BuildKey(s, purgeAll)
	local parts = { s.size, purgeAll and "all" or "group" }
	for _, k in ipairs(Auras.KINDS) do parts[#parts + 1] = s[k.key] and k.key or "-" end
	return table.concat(parts, "|")
end

-- Kept on the unit frame, never on the plate: Blizzard hands plates another unit frame between
-- units (see ns.UnitFrame).
local function Holder(plate)
	local parent = ns.UnitFrame(plate) or plate
	local h = parent.lensAuras
	if h then return h end
	h = CreateFrame("Frame", nil, parent)
	h:SetSize(1, 1)
	h:SetFrameLevel((parent:GetFrameLevel() or 0) + 25)
	h.samples = {}
	parent.lensAuras = h
	return h
end

local function Place(h, plate)
	local s = Settings()
	local p = PLACE[s.place] or PLACE.right
	local uf = plate.UnitFrame
	local rel = (uf and uf.HealthBarsContainer) or ns.HealthBar(plate) or uf or plate
	h:ClearAllPoints()
	h:SetPoint(p.point, rel, p.rel, p.x + (s.x or 0), p.y + (s.y or 0))
	return p
end

-- One aura frame. Made by Blizzard's container; ours to dress, once, before it is locked.
local function InitFrame(auraFrame, kind, size)
	pcall(auraFrame.SetSize, auraFrame, size, size)
	local border = auraFrame:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints(auraFrame)
	border:SetColorTexture(kind.color[1], kind.color[2], kind.color[3], 1)
	local icon = auraFrame:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", BORDER, -BORDER)
	icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if auraFrame.SetIcon then pcall(auraFrame.SetIcon, auraFrame, icon) end
	local ok, cd = pcall(CreateFrame, "Cooldown", nil, auraFrame, "CooldownFrameTemplate")
	if ok and cd then
		cd:SetAllPoints(icon)
		pcall(cd.SetDrawSwipe, cd, false)
		pcall(cd.SetDrawEdge, cd, false)
		pcall(cd.SetDrawBling, cd, false)
		pcall(cd.SetHideCountdownNumbers, cd, not Settings().timer)
		if cd.EnableMouse then pcall(cd.EnableMouse, cd, false) end
		if auraFrame.SetDurationCooldown then pcall(auraFrame.SetDurationCooldown, auraFrame, cd) end
	end
	if auraFrame.SetCancelAuraButtons then pcall(auraFrame.SetCancelAuraButtons, auraFrame, nil) end
	if auraFrame.SetHideTooltipInCombat then pcall(auraFrame.SetHideTooltipInCombat, auraFrame, true) end
	if auraFrame.SetMouseMotionEnabled then pcall(auraFrame.SetMouseMotionEnabled, auraFrame, false) end
	if auraFrame.SetMouseClickEnabled then pcall(auraFrame.SetMouseClickEnabled, auraFrame, false) end
end

-- The container, built for the current kinds and size. A settings change builds a new one
-- (Blizzard's aura groups can't be taken out again); the old one is switched off, hidden and
-- kept, since a frame can go back and forth between an enemy and an ally.
local function Container(h, p, isEnemy)
	local s = Settings()
	local purgeAll = PurgeAll(s, isEnemy)
	local key = BuildKey(s, purgeAll) .. "|" .. p.grow .. "|" .. tostring(s.timer)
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
	local size = s.size
	local layout = { elementSpacing = GAP, lineSpacing = GAP, groupLineSpacing = GAP,
		elementWidth = size, elementHeight = size, maximumLineSize = math.huge }
	for _, kind in ipairs(Auras.KINDS) do
		if s[kind.key] then
			local filter = Filter(kind, s, purgeAll)
			local opts = {
				maxFrameCount = MAX_PER_KIND,
				sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Expiration or nil,
				sortDirection = AuraContainerSortDirection and AuraContainerSortDirection.Normal or nil,
				layout = layout,
				candidateFilters = kind.candidates,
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
local function Sample(h, kind, i)
	local f = h.samples[i]
	if not f then
		f = CreateFrame("Frame", nil, h)
		f.border = f:CreateTexture(nil, "BACKGROUND")
		f.border:SetAllPoints(f)
		f.icon = f:CreateTexture(nil, "ARTWORK")
		f.icon:SetPoint("TOPLEFT", BORDER, -BORDER)
		f.icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
		f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		f.time = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		f.time:SetPoint("CENTER", f.icon, "CENTER", 0, 0)
		h.samples[i] = f
	end
	f.border:SetColorTexture(kind.color[1], kind.color[2], kind.color[3], 1)
	f.icon:SetTexture(kind.sample)
	f.time:SetText(tostring(2 + i * 2))
	f.time:SetShown(Settings().timer and true or false)
	return f
end

local function ShowSamples(h, p)
	local s = Settings()
	local n, step = 0, (s.size + GAP) * (p.grow == "Left" and -1 or 1)
	for _, kind in ipairs(Auras.KINDS) do
		if s[kind.key] then
			n = n + 1
			local f = Sample(h, kind, n)
			f:SetSize(s.size, s.size)
			f:ClearAllPoints()
			f:SetPoint(p.grow == "Left" and "RIGHT" or "LEFT", h, "CENTER", (n - 1) * step, 0)
			f:Show()
		end
	end
	for i = n + 1, #h.samples do h.samples[i]:Hide() end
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
		h:SetSize(1, 1)
		h.samples = {}
		p.auraHolder = h
	end
	local place = PLACE[s.place] or PLACE.right
	h:ClearAllPoints()
	h:SetPoint(place.point, p.bar:IsShown() and p.bar or p.name, place.rel, place.x + (s.x or 0), place.y + (s.y or 0))
	h:Show()
	ShowSamples(h, place)
end

local function HideSamples(h)
	for _, f in ipairs(h.samples) do f:Hide() end
end

local function Off(plate)
	local uf = ns.UnitFrame(plate)
	local h = uf and uf.lensAuras
	if not h then return end
	if h.container then pcall(h.container.SetEnabled, h.container, false) end
	HideSamples(h)
	h:Hide()
end

local function AnyKind(s)
	for _, kind in ipairs(Auras.KINDS) do if s[kind.key] then return true end end
	return false
end

function Auras.Apply(plate, unit, info)
	local s = Settings()
	local side = (info.isEnemy and s.enemy) or (info.isFriend and s.friendly)
	if not (s.enabled and AnyKind(s) and side and (info.isPlayer or ns.testMode) and not info.testTotem and ns.ShowsHere(s.where)) then
		return Off(plate)
	end
	local h = Holder(plate)
	local p = Place(h, plate)
	h:Show()
	if ns.testMode then
		if h.container then pcall(h.container.SetEnabled, h.container, false) end
		return ShowSamples(h, p)
	end
	HideSamples(h)
	local c = Container(h, p, info.isEnemy)
	if not c then return end
	c:Show()
	pcall(c.SetUnit, c, unit)
	pcall(c.SetEnabled, c, true)
end

function Auras.Clear(plate)
	Off(plate)
end

ns.RegisterModule(Auras)
