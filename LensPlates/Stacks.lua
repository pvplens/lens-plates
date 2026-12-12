-- Lens Plates carrier stacks: the stack count of a carrier's debuff drawn on its flag or orb
-- icon, so you can see how fast the carrier will die.
--   Orb of Power (Temple of Kotmogu): more damage taken the longer the orb is held.
--   Focused Assault / Brutal Assault (flag carriers): +10% damage taken per stack.
--
-- Addons can't read auras on enemy players in PvP (Midnight). Blizzard's aura container is
-- given the unit and the spell IDs; Blizzard's own code finds the debuff and writes its stack
-- count into our font string (SetApplicationCount), without the addon ever reading it. Same
-- method as the CC and defensives row (Auras.lua).

local _, ns = ...

local Stacks = {}
ns.Stacks = Stacks

local SPELLS = {
	[121164] = true, [121175] = true, [121176] = true, [121177] = true, -- Orb of Power
	[46392] = true, -- Focused Assault
	[46393] = true, -- Brutal Assault
}
Stacks.SPELLS = SPELLS

local function Settings() return ns.db.carriers end

-- Text size: 0 follows the icon (a bit over half its height).
function Stacks.TextSize(iconSize)
	local s = Settings()
	if s.stackSize and s.stackSize > 0 then return s.stackSize end
	return math.max(8, math.floor((iconSize or 34) * 0.6 + 0.5))
end

local function Font()
	local style = ns.db.style
	return (style.enabled and ns.Style.FontPath(ns.Style.FontKey())) or (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
end

local function Dress(fs, iconSize)
	fs:SetFont(Font(), Stacks.TextSize(iconSize), ns.FontFlags("THICKOUTLINE"))
	fs:SetTextColor(1, 1, 1, 1)
	fs:SetJustifyH("CENTER")
	fs:ClearAllPoints()
	fs:SetPoint("CENTER", 0, 1)
end

local function Holder(icon)
	local h = icon.lensStacks
	if h then return h end
	h = CreateFrame("Frame", nil, icon)
	h:SetAllPoints(icon)
	h:SetFrameLevel((icon:GetFrameLevel() or 0) + 5)
	h.sample = h:CreateFontString(nil, "OVERLAY")
	h.sample:Hide()
	icon.lensStacks = h
	return h
end

-- The container: one group, these debuffs only, one frame the size of the icon that shows
-- nothing but the count.
local function Container(h, size)
	local key = size .. "|" .. Stacks.TextSize(size) .. "|" .. tostring(Font())
	if h.container and h.containerKey == key then return h.container end
	if h.container then
		pcall(h.container.SetEnabled, h.container, false)
		h.container:Hide()
		h.container = nil
	end
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
	if not ok or not c then return nil end
	c:SetSize(size, size)
	c:SetPoint("CENTER", h, "CENTER")
	if c.SetEditModePreviewEnabled then pcall(c.SetEditModePreviewEnabled, c, false) end
	local layout = { elementSpacing = 0, lineSpacing = 0, groupLineSpacing = 0,
		elementWidth = size, elementHeight = size, maximumLineSize = math.huge }
	local added = pcall(c.AddAuraGroup, c, "stacks", "HARMFUL", {
		maxFrameCount = 1,
		layout = layout,
		candidateFilters = { includeSpellIDs = SPELLS },
		initializeFrame = function(auraFrame)
			pcall(auraFrame.SetSize, auraFrame, size, size)
			local fs = auraFrame:CreateFontString(nil, "OVERLAY")
			Dress(fs, size)
			if auraFrame.SetApplicationCount then pcall(auraFrame.SetApplicationCount, auraFrame, fs) end
			if auraFrame.SetHideTooltipInCombat then pcall(auraFrame.SetHideTooltipInCombat, auraFrame, true) end
			if auraFrame.SetMouseMotionEnabled then pcall(auraFrame.SetMouseMotionEnabled, auraFrame, false) end
			if auraFrame.SetMouseClickEnabled then pcall(auraFrame.SetMouseClickEnabled, auraFrame, false) end
		end,
	})
	if not added then
		ns.LogError("Stacks", "carrier stack group could not be made")
		c:Hide()
		return nil
	end
	if c.SetAuraGroupLayout then pcall(c.SetAuraGroupLayout, c, "stacks", layout) end
	if AnchorUtil and AnchorUtil.FlowDirection then
		pcall(c.SetFlowLayoutAnchorPoint, c, "CENTER")
	end
	pcall(c.SetEnabled, c, false)
	h.container, h.containerKey = c, key
	return c
end

function Stacks.Hide(icon)
	local h = icon.lensStacks
	if not h then return end
	if h.container then pcall(h.container.SetEnabled, h.container, false) end
	h.sample:Hide()
	h:Hide()
end

-- Called after the carrier icon is laid out. sample: a test-mode count to draw instead.
function Stacks.Show(icon, unit, size, sample)
	if not Settings().stacks then return Stacks.Hide(icon) end
	local h = Holder(icon)
	h:Show()
	if sample then
		if h.container then pcall(h.container.SetEnabled, h.container, false) end
		Dress(h.sample, size)
		h.sample:SetText(tostring(sample))
		h.sample:Show()
		return
	end
	h.sample:Hide()
	local c = Container(h, size)
	if not c then return end
	c:Show()
	pcall(c.SetUnit, c, unit)
	pcall(c.SetEnabled, c, true)
end
