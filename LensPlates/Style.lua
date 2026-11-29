-- Lens Plates styling: health bar texture, name font and friendly class-coloured names.
-- Only things Midnight still lets addons change. Sizes follow Blizzard's own Nameplate Size setting.

local _, ns = ...

local Style = { name = "Style" }
ns.Style = Style

Style.TEXTURES = {
	{ "blizzard", "Blizzard default" },
	{ "flat", "Flat", "Interface\\Buttons\\WHITE8X8" },
	{ "smooth", "Smooth", "Interface\\TargetingFrame\\UI-StatusBar" },
	{ "raid", "Raid", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
}

local function TexturePath(key)
	for _, entry in ipairs(Style.TEXTURES) do
		if entry[1] == key then return entry[3] end
	end
	-- Textures from LibSharedMedia, when another addon provides it.
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	return LSM and LSM:Fetch("statusbar", key, true) or nil
end

Style.FONTS = {
	{ "blizzard", "Blizzard default" },
	{ "friz", "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
	{ "arialn", "Arial Narrow", "Fonts\\ARIALN.TTF" },
	{ "morpheus", "Morpheus", "Fonts\\MORPHEUS.TTF" },
	{ "skurri", "Skurri", "Fonts\\SKURRI.TTF" },
}

-- Font file for a choice, or nil for Blizzard's own. Fonts from LibSharedMedia too.
function Style.FontPath(key)
	if not key or key == "blizzard" then return nil end
	for _, entry in ipairs(Style.FONTS) do
		if entry[1] == key then return entry[3] end
	end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	return LSM and LSM:Fetch("font", key, true) or nil
end

local function SetShadow(text, on)
	if not text.SetShadowOffset then return end
	if text.lensOriginalShadow == nil and text.GetShadowOffset then
		local x, y = text:GetShadowOffset()
		text.lensOriginalShadow = { ns.Readable(x, "number") or 0, ns.Readable(y, "number") or 0 }
	end
	if on then
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
	elseif text.lensOriginalShadow then
		text:SetShadowOffset(text.lensOriginalShadow[1], text.lensOriginalShadow[2])
	end
end
Style.SetShadow = SetShadow

local function HealthBar(uf)
	return uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar)
end

-- The bar's frame: Blizzard's container when there is one, so the border goes too.
local function BarFrame(uf)
	return uf.HealthBarsContainer or uf.healthBar
end

-- Other-faction players you can't attack use enemy-type plates, which Blizzard's name-only
-- mode doesn't cover. Their health bar is hidden here so they look like your own allies.
local function Contains(frame, region)
	local parent = region and region:GetParent()
	for _ = 1, 10 do
		if not parent then return false end
		if parent == frame then return true end
		parent = parent:GetParent()
	end
	return false
end

local function SetBarHidden(plate, hide)
	local uf = plate.UnitFrame
	if not uf then return end
	-- Never hide a frame that holds the name, or the player vanishes entirely.
	local frame = hide and BarFrame(uf)
	if frame and Contains(frame, uf.name) then frame = uf.healthBar end
	if frame and Contains(frame, uf.name) then frame = nil end
	local previous = plate.lensBarHidden
	if previous and previous ~= frame then
		previous:SetAlpha(1)
		plate.lensBarHidden = nil
	end
	if frame then
		frame:SetAlpha(0)
		plate.lensBarHidden = frame
	end
end

local function ColorName(name)
	local color = name.lensColor
	if color then
		name.lensPainting = true
		name:SetTextColor(color.r, color.g, color.b)
		name.lensPainting = nil
	end
end

function Style.Apply(plate, unit, info)
	local s = ns.db.style
	local uf = plate.UnitFrame
	if not uf then return end
	local bar = HealthBar(uf)
	local name = uf.name

	if not s.enabled then
		Style.Clear(plate)
		return
	end

	local path = TexturePath(s.texture)
	if bar and path then
		if not bar.lensOriginalTexture then
			local tex = bar:GetStatusBarTexture()
			bar.lensOriginalTexture = tex and ns.Readable(tex:GetTexture()) or true
		end
		bar:SetStatusBarTexture(path)
		plate.lensTextured = true
	end

	local f = ns.db.friends
	-- "Friendly" here means any player you can't attack, which includes the other faction in cities.
	local ally = info.isPlayer and not info.isEnemy
	local asName = f.enabled and ally and ns.ShowsHere(f.where)
	SetBarHidden(plate, asName and f.hideBars and not ns.testMode)

	if name then
		local friendSize = asName and f.nameSize
		local face = Style.FontPath(s.font)
		if face or friendSize or (s.nameSize and s.nameSize > 0) or s.outline ~= "OUTLINE" then
			local font, size = name:GetFont()
			if not name.lensOriginalFont then name.lensOriginalFont = { font, size, select(3, name:GetFont()) } end
			font = face or ns.Readable(font) or STANDARD_TEXT_FONT
			size = friendSize or ((s.nameSize and s.nameSize > 0) and s.nameSize) or ns.Readable(size) or 10
			name:SetFont(font, size, s.outline ~= "NONE" and s.outline or "")
		end
		SetShadow(name, s.shadow)
		local color = s.friendlyClassNames and ally and info.class
			and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
		name.lensColor = color or nil
		if color then
			if not name.lensHooked then
				name.lensHooked = true
				hooksecurefunc(name, "SetTextColor", function(self)
					if not self.lensPainting then ColorName(self) end
				end)
			end
			ColorName(name)
		end
	end
end

function Style.Clear(plate)
	local uf = plate.UnitFrame
	if not uf then return end
	SetBarHidden(plate, false)
	if uf.name then
		uf.name.lensColor = nil
		local original = uf.name.lensOriginalFont
		if original and original[1] then uf.name:SetFont(original[1], original[2], original[3] or "") end
		SetShadow(uf.name, false)
	end
	local bar = HealthBar(uf)
	if bar and plate.lensTextured and type(bar.lensOriginalTexture) ~= "boolean" and bar.lensOriginalTexture then
		bar:SetStatusBarTexture(bar.lensOriginalTexture)
	end
	plate.lensTextured = nil
end

-- Friendly players as names only: Blizzard's own name-only mode hides bars on your own faction.
-- The other faction in cities counts as "enemy" to the plate toggles even when you can't attack
-- them, so enemy plates must be on as well or most of a city has no plate at all.
function Style.UpdateCVars()
	local f = ns.db.friends
	if f.enabled and ns.ShowsHere(f.where) then
		ns.WantCVars("friends", {
			nameplateShowAll = "1",
			nameplateShowEnemies = "1",
			nameplateShowFriendlyPlayers = "1",
			nameplateShowOnlyNameForFriendlyPlayerUnits = "1",
		})
	else
		ns.WantCVars("friends", nil)
	end
	-- "Always show nameplates": off, the game only gives plates to your target and units in combat.
	local s = ns.db.style
	local want
	if s.enabled then
		want = {}
		if s.alwaysShow then want.nameplateShowAll = "1" end
		-- Blizzard fades plates to 60% with distance and 40% behind walls, and shrinks them to 80%.
		if s.fullAlpha then want.nameplateMinAlpha = "1" want.nameplateOccludedAlphaMult = "1" end
		if s.fullScale then want.nameplateMinScale = "1" end
		if not next(want) then want = nil end
	end
	ns.WantCVars("style", want)
end

ns.RegisterModule(Style)
