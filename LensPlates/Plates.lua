-- Lens Plates icons: one icon slot per plate, with a fixed priority so icons never stack:
--   flag/orb carrier  >  healer  >  class / spec / role.
-- Plus arena numbers on arena opponents.

local _, ns = ...
local readable, call = ns.Readable, ns.Call

local Icons = { name = "Icons" }
ns.Icons = Icons

-------------------------------------------------------------------------------
-- Textures

local function AtlasExists(atlas)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
end

local function FirstAtlas(...)
	for i = 1, select("#", ...) do
		local atlas = select(i, ...)
		if AtlasExists(atlas) then return atlas end
	end
end

-- Blizzard's full-size ringed role art first: the micro versions turn blurry when scaled up.
local ROLE_ATLAS = {
	HEALER = { "UI-LFG-RoleIcon-Healer", "UI-LFG-RoleIcon-Healer-Micro", "roleicon-tiny-healer" },
	TANK = { "UI-LFG-RoleIcon-Tank", "UI-LFG-RoleIcon-Tank-Micro", "roleicon-tiny-tank" },
	DAMAGER = { "UI-LFG-RoleIcon-DPS", "UI-LFG-RoleIcon-DPS-Micro", "roleicon-tiny-dps" },
}

-- Flag and orb icons (the game's own), keyed by PvP unit classification.
local CARRIER = {}
do
	local enum = Enum and Enum.PvPUnitClassification or {}
	local function add(name, fallback, kind, icon)
		local value = enum[name]
		if value == nil then value = fallback end
		CARRIER[value] = { kind = kind, icon = icon }
	end
	add("FlagCarrierHorde", 0, "flag", 132485)
	add("FlagCarrierAlliance", 1, "flag", 132486)
	add("FlagCarrierNeutral", 2, "flag", 132487)
	add("OrbCarrierBlue", 7, "orb", 1119885)
	add("OrbCarrierGreen", 8, "orb", 1119886)
	add("OrbCarrierOrange", 9, "orb", 1119887)
	add("OrbCarrierPurple", 10, "orb", 1119888)
end
ns.CARRIER = CARRIER

local function SetClassIcon(tex, class)
	local atlas = FirstAtlas("classicon-" .. class:lower())
	if atlas then
		tex:SetAtlas(atlas)
		return true
	end
	local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	if not coords then return false end
	tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
	tex:SetTexCoord(unpack(coords))
	return true
end

local function SetRoleIcon(tex, role)
	local list = ROLE_ATLAS[role]
	local atlas = list and FirstAtlas(unpack(list))
	if not atlas then return false end
	tex:SetAtlas(atlas)
	return true
end

-------------------------------------------------------------------------------
-- Widgets

local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GLOW = "Interface\\AddOns\\LensPlates\\Media\\Glow"

-- A soft halo behind healer crosses: a blurred light, drawn additively so it brightens what is
-- behind it, reaching well past the icon, and optionally pulsing.
function Icons.MakeGlow(parent)
	local glow = parent:CreateTexture(nil, "BACKGROUND", nil, -2)
	glow:SetTexture(GLOW)
	glow:SetBlendMode("ADD")
	glow:Hide()
	local pulse = glow:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.35)
	fade:SetDuration(0.9)
	fade:SetSmoothing("IN_OUT")
	glow.pulse = pulse
	return glow
end

function Icons.ShowGlow(glow, anchor, size, on)
	if not on then
		glow.pulse:Stop()
		glow:Hide()
		return
	end
	local h = ns.db.healer
	local c = h.glowColor or { r = 0.3, g = 1, b = 0.45 }
	glow:ClearAllPoints()
	glow:SetPoint("CENTER", anchor, "CENTER")
	glow:SetSize(size * 2, size * 2)
	glow:SetVertexColor(c.r, c.g, c.b, 1)
	glow:Show()
	glow.pulse:Stop()
	glow:SetAlpha(1)
end

local function Holder(plate)
	local h = plate.lensHolder
	if h then return h end
	local parent = plate.UnitFrame or plate
	h = CreateFrame("Frame", nil, parent)
	h:SetAllPoints(parent)
	h:SetFrameLevel((parent:GetFrameLevel() or 0) + 20)
	plate.lensHolder = h

	local icon = CreateFrame("Frame", nil, h)
	icon.glow = Icons.MakeGlow(icon)
	icon.border = icon:CreateTexture(nil, "BACKGROUND")
	icon.border:SetColorTexture(0, 0, 0, 1)
	icon.tex = icon:CreateTexture(nil, "ARTWORK")
	icon.tex:SetPoint("CENTER")
	icon.mask = icon:CreateMaskTexture()
	icon.mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	icon.mask:SetAllPoints(icon.tex)
	icon.borderMask = icon:CreateMaskTexture()
	icon.borderMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	icon.borderMask:SetAllPoints(icon.border)
	-- The healer cross's dark disc, inside its own border ring.
	icon.disc = icon:CreateTexture(nil, "BACKGROUND", nil, 2)
	icon.discMask = icon:CreateMaskTexture()
	icon.discMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	icon.discMask:SetAllPoints(icon.disc)
	icon.disc:AddMaskTexture(icon.discMask)
	icon.disc:Hide()
	icon:Hide()
	h.icon = icon

	h.number = h:CreateFontString(nil, "OVERLAY")
	h.number:Hide()
	return h
end
Icons.Holder = Holder
Icons.SetClassIcon = SetClassIcon
Icons.SetRoleIcon = SetRoleIcon

-- One look for role icons and healer crosses (icons.roleStyle):
--   "ring"   Blizzard's role art with its gold ring (the default);
--   "dark"   our shaded symbols (Media/Role*.tga) on a dark disc, in the icon shape;
--   "plain"  our coloured symbols (Media/Role*Flat.tga) with no background.
-- The icon border (icons.border*) goes round all of them, in the icon shape. The art comes
-- from tools/role_art.py.
local MEDIA = "Interface\\AddOns\\LensPlates\\Media\\"
local ROLE_ART = { HEALER = "RoleHealer", TANK = "RoleTank", DAMAGER = "RoleDamager" }
local function MaskIf(tex, mask, on)
	if on then tex:AddMaskTexture(mask) else tex:RemoveMaskTexture(mask) end
end
-- parts: tex, mask, border, borderMask, disc, discMask. The caller places tex; the border and
-- disc centre on it. Returns true when something was drawn.
function Icons.DrawRole(parts, role, size)
	local s = ns.IconDB()
	local style = s.roleStyle
	local tex = parts.tex
	tex:RemoveMaskTexture(parts.mask)
	tex:SetTexCoord(0, 1, 0, 1)
	local art = ROLE_ART[role]
	local disc = style == "dark" and art ~= nil
	local own = (style == "dark" or style == "plain") and art ~= nil
	if own then
		tex:SetTexture(MEDIA .. art .. (disc and "" or "Flat"))
	elseif not SetRoleIcon(tex, role) then
		return false
	end
	-- Blizzard's ringed icons are round whatever the shape.
	local round = s.shape == "circle" or not own
	local edge = s.border and (s.borderSize or 2) or 0
	local inner = size - edge * 2
	tex:SetSize(disc and inner * 0.74 or inner, disc and inner * 0.74 or inner)
	local bc = s.borderColor or { r = 0, g = 0, b = 0 }
	parts.border:SetColorTexture(bc.r, bc.g, bc.b, 1)
	parts.border:ClearAllPoints()
	parts.border:SetPoint("CENTER", tex, "CENTER")
	parts.border:SetSize(size, size)
	MaskIf(parts.border, parts.borderMask, round)
	parts.border:SetShown(edge > 0)
	parts.disc:SetColorTexture(0.07, 0.07, 0.08, 0.92)
	parts.disc:ClearAllPoints()
	parts.disc:SetPoint("CENTER", tex, "CENTER")
	parts.disc:SetSize(inner, inner)
	MaskIf(parts.disc, parts.discMask, round)
	parts.disc:SetShown(disc)
	return true
end

local function ResetTexture(tex)
	tex:SetTexture(nil)
	tex:SetTexCoord(0, 1, 0, 1)
	tex:SetVertexColor(1, 1, 1, 1)
	tex:SetDesaturated(false)
end

local function IconSize()
	return ns.IconDB().size
end
Icons.Size = IconSize

-- Places the icon. framed: true for class and spec icons, which get the icon border in the
-- chosen shape; false for flag and orb carriers, drawn as they are. Role icons and healer
-- crosses are placed unframed, then Icons.DrawRole adds their own border.
local function LayoutIcon(icon, plate, size, x, y, framed)
	local s = ns.IconDB()
	icon.disc:Hide()
	icon:ClearAllPoints()
	icon:SetPoint("BOTTOM", ns.Anchor(plate), "TOP", x or 0, y or 0)
	icon:SetSize(size, size)
	icon.lensSize = size
	local circle = framed and s.shape == "circle"
	if circle then icon.tex:AddMaskTexture(icon.mask) else icon.tex:RemoveMaskTexture(icon.mask) end
	if circle then
		icon.border:AddMaskTexture(icon.borderMask)
	else
		icon.border:RemoveMaskTexture(icon.borderMask)
	end
	-- The border goes inside the icon's size, so class, spec and role icons all take up the
	-- same space whichever is shown.
	local edge = (framed and s.border) and (s.borderSize or 2) or 0
	icon.tex:SetSize(size - edge * 2, size - edge * 2)
	local bc = s.borderColor
	if bc then icon.border:SetColorTexture(bc.r, bc.g, bc.b, 1) end
	icon.border:ClearAllPoints()
	icon.border:SetPoint("CENTER")
	icon.border:SetSize(size, size)
	icon.border:SetShown(edge > 0)
end

-------------------------------------------------------------------------------
-- Choosing what the slot shows

local function SideAllowed(info, friendlyOn, enemyOn)
	if info.isFriend then return friendlyOn end
	return enemyOn
end

-- Returns true when something was drawn.
local function DrawCarrier(icon, plate, info)
	local s = ns.db.carriers
	-- Carriers only exist in battlegrounds and Blitz, so there is no "where" setting.
	if not (s.enabled and info.carrier ~= nil) then return false end
	local entry = CARRIER[info.carrier]
	if not entry or (entry.kind == "flag" and not s.flags) or (entry.kind == "orb" and not s.orbs) then return false end
	ResetTexture(icon.tex)
	icon.tex:SetTexture(entry.icon)
	LayoutIcon(icon, plate, s.size, ns.IconDB().x, ns.IconDB().y, false)
	icon.isCarrier = true
	return true
end

local function DrawHealer(icon, plate, info)
	local s = ns.db.healer
	if not (s.enabled and info.role == "HEALER" and ns.ShowsHere(s.where)) then return false end
	if not SideAllowed(info, s.friendly, s.enemy) then return false end
	ResetTexture(icon.tex)
	-- Size 0 follows the class/role icon size, so healers match everyone else.
	local size = (s.size and s.size > 0) and s.size or IconSize()
	LayoutIcon(icon, plate, size, ns.IconDB().x, ns.IconDB().y, false)
	if not Icons.DrawRole(icon, "HEALER", size) then return false end
	icon.isHealer = true
	return true
end

-- Which roles get a role icon (icons.roleShow). A role left out shows no icon at all.
local ROLE_SETS = {
	all = { TANK = true, HEALER = true, DAMAGER = true },
	healers = { HEALER = true },
	healtank = { HEALER = true, TANK = true },
	none = {},
}
function Icons.RoleShown(role, preview)
	local set = ROLE_SETS[ns.IconDB(preview).roleShow] or ROLE_SETS.all
	if role == nil then return ns.IconDB(preview).roleShow == "all" or ROLE_SETS[ns.IconDB(preview).roleShow] == nil end
	return set[role] and true or false
end

local function DrawIdentity(icon, plate, info)
	local s = ns.IconDB()
	if not (s.enabled and info.isPlayer and ns.ShowsHere(s.where)) then return false end
	if not SideAllowed(info, s.friendly, s.enemy) then return false end
	local kind = info.isFriend and s.friendlyKind or s.enemyKind
	ResetTexture(icon.tex)
	local drawn = false
	if kind == "role" then
		if info.role then
			-- Roles switched off show nothing, so "healers only" really means only healers.
			if not Icons.RoleShown(info.role) then return false end
			LayoutIcon(icon, plate, IconSize(), s.x, s.y, false)
			if Icons.DrawRole(icon, info.role, IconSize()) then
				icon.isHealer = info.role == "HEALER"
				return true
			end
		elseif not Icons.RoleShown(nil) then
			return false
		end
	end
	local function BlizzardSpec()
		-- The arena spec is hidden from addons; Blizzard's helper can still draw it.
		-- Only for a real arena opponent: test mode's sample numbers have no spec behind them.
		if not (info.arenaIndex and not info.sampleArena and UnitFrameUtil and UnitFrameUtil.UpdateArenaOpponentSpecDisplay) then return false end
		if not pcall(UnitFrameUtil.UpdateArenaOpponentSpecDisplay, { specPortrait = icon.tex }, info.arenaIndex) then return false end
		-- Nothing drawn (no texture set) shows as an empty circle; treat it as no icon.
		local tex = icon.tex:GetTexture()
		if issecretvalue and issecretvalue(tex) then return true end
		return tex ~= nil
	end
	if kind == "spec" then
		if info.specID then
			local _, _, _, specIcon = call(GetSpecializationInfoByID, info.specID)
			specIcon = readable(specIcon)
			if specIcon then
				icon.tex:SetTexture(specIcon)
				icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim the icon's own dark edge
				drawn = true
			end
		else
			drawn = BlizzardSpec()
		end
	end
	if not drawn and info.class then drawn = SetClassIcon(icon.tex, info.class) end
	-- Arena enemies' class is hidden too; their spec portrait still shows who they are.
	if not drawn then drawn = BlizzardSpec() end
	if not drawn then return false end
	LayoutIcon(icon, plate, IconSize(), s.x, s.y, true)
	return true
end

-------------------------------------------------------------------------------
-- Arena numbers

local function ShowArenaNumber(h, plate, info)
	local s = ns.db.arena
	local name = plate.UnitFrame and plate.UnitFrame.name
	-- Enemies show their arena1-3 number; your team shows its party number, with a position
	-- of its own (their plates are often names only, with no health bar to sit beside).
	local ally = info.isFriend and not info.isEnemy
	local index
	if ally then
		index = s.allies and (info.partyIndex or (info.sampleArena and info.arenaIndex)) or nil
	else
		index = info.arenaIndex
	end
	-- Arena only: real numbers need an arena, sample ones test mode outside battlegrounds.
	local here = ns.context == "arena" and not info.sampleArena or ns.testMode and info.sampleArena
	if not (s.enabled and index and here) then
		if h.hidName and name then name:SetAlpha(1) end
		h.hidName = nil
		h.number:Hide()
		return
	end
	local mode = ally and s.allyMode or s.mode
	local x, y = s.x, s.y
	local style = ns.db.style
	local font = (style.enabled and ns.Style.FontPath(ns.Style.FontKey())) or (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
	h.number:SetFont(font, s.size, ns.FontFlags("OUTLINE"))
	ns.Style.SetShadow(h.number, style.enabled and style.shadow)
	h.number:SetText(tostring(index))
	local color = s.colorByClass and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
	if color then h.number:SetTextColor(color.r, color.g, color.b) else h.number:SetTextColor(1, 0.82, 0) end
	h.number:ClearAllPoints()
	if mode == "replace" and name then
		name:SetAlpha(0)
		h.hidName = true
		h.number:SetPoint("CENTER", name, "CENTER", x, y)
	else
		if h.hidName and name then name:SetAlpha(1) end
		h.hidName = nil
		-- Next to the name when it sits above the bar (its box is then as wide as the text);
		-- a name inside the bar spans the whole bar, so the number goes left of the bar.
		local bar = plate.UnitFrame and (plate.UnitFrame.HealthBarsContainer or ns.HealthBar(plate))
		-- A names-only teammate's name box can be far wider than the text, so measure the
		-- text and sit just left of it (names are centred on their plate).
		local barShown = bar and ns.Readable(ns.Call(bar.IsVisible, bar), "boolean") ~= false
		local textWidth = ally and not barShown and name and ns.Readable(ns.Call(name.GetStringWidth, name), "number")
		if textWidth and textWidth > 0 and ns.Readable(ns.Call(name.IsVisible, name), "boolean") ~= false then
			h.number:SetPoint("RIGHT", name, "CENTER", -textWidth / 2 + x - 2, y)
		elseif name and name.lensPlace then
			h.number:SetPoint("RIGHT", name, "LEFT", x - 2, y)
		elseif barShown then
			h.number:SetPoint("RIGHT", bar, "LEFT", x - 4, y)
		elseif name then
			h.number:SetPoint("RIGHT", name, "LEFT", x - 2, y)
		else
			h.number:SetPoint("BOTTOM", ns.Anchor(plate), "TOP", x, y)
		end
	end
	h.number:Show()
end

-------------------------------------------------------------------------------
-- Test mode: sample data on every plate so settings can be tuned anywhere.

local SAMPLE_CLASSES = { "WARRIOR", "PRIEST", "MAGE", "DRUID", "SHAMAN", "ROGUE", "PALADIN", "WARLOCK" }
-- Real data wins; samples only fill what the game doesn't give us, so each plate looks different.
local function ApplyTestData(unit, info)
	local n = tonumber(unit:match("(%d+)$")) or 1
	info.isPlayer = true
	info.class = info.class or SAMPLE_CLASSES[(n - 1) % #SAMPLE_CLASSES + 1]
	if not info.role then info.role = (n % 3 == 0) and "HEALER" or "DAMAGER" end
	if not info.arenaIndex and ns.TestShowsArenaNumbers() then
		info.arenaIndex = (n - 1) % 3 + 1
		info.sampleArena = true
	end
	if info.carrier == nil and n % 4 == 0 and ns.TestShowsCarriers() then
		info.carrier = (n % 8 == 0) and 7 or 0
		info.sampleStacks = (n % 8 == 0) and 6 or 3
	end
	-- On the Battlegrounds page your target carries a flag (an orb with flags switched off).
	if info.testTarget and ns.previewTab == "bgs" and info.carrier == nil then
		info.carrier = ns.db.carriers.flags and 0 or 7
		info.sampleStacks = 4
	end
end

-------------------------------------------------------------------------------

function Icons.Apply(plate, unit, info)
	if ns.testMode and not info.testTotem then ApplyTestData(unit, info) end
	local h = Holder(plate)
	local icon = h.icon
	local shown = false
	icon.isHealer = false
	icon.isCarrier = false
	local ghostHidden = info.isGhost and info.isPlayer and ns.db.style.hideGhosts
	if not info.isMinion and not ghostHidden then
		shown = DrawCarrier(icon, plate, info) or DrawHealer(icon, plate, info) or DrawIdentity(icon, plate, info)
	end
	icon:SetShown(shown)
	-- Stack count of the carrier's debuff (Orb of Power, Focused/Brutal Assault).
	if shown and icon.isCarrier then
		ns.Stacks.Show(icon, unit, icon.lensSize, info.sampleStacks)
	else
		ns.Stacks.Hide(icon)
	end
	-- Optional glow behind healer crosses.
	local glow = shown and ns.db.healer.glow and icon.isHealer
	Icons.ShowGlow(icon.glow, icon, icon.lensSize or IconSize(), glow and true or false)
	ShowArenaNumber(h, plate, info)
end

function Icons.Clear(plate)
	local h = plate.lensHolder
	if not h then return end
	h.icon:Hide()
	h.number:Hide()
	if h.hidName and plate.UnitFrame and plate.UnitFrame.name then plate.UnitFrame.name:SetAlpha(1) end
	h.hidName = nil
end

ns.RegisterModule(Icons)
