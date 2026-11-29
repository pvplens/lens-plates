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

local function HealthBar(uf)
	return uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar)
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

	if name then
		local f = ns.db.friends
		-- "Friendly" here means any player you can't attack, which includes the other faction in cities.
		local ally = info.isPlayer and not info.isEnemy
		local friendSize = f.enabled and ally and ns.ShowsHere(f.where) and f.nameSize
		if friendSize or (s.nameSize and s.nameSize > 0) or s.outline ~= "OUTLINE" then
			local font, size = name:GetFont()
			if not name.lensOriginalFont then name.lensOriginalFont = { font, size, select(3, name:GetFont()) } end
			font = ns.Readable(font) or STANDARD_TEXT_FONT
			size = friendSize or ((s.nameSize and s.nameSize > 0) and s.nameSize) or ns.Readable(size) or 10
			name:SetFont(font, size, s.outline ~= "NONE" and s.outline or "")
		end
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
	if uf.name then
		uf.name.lensColor = nil
		local original = uf.name.lensOriginalFont
		if original and original[1] then uf.name:SetFont(original[1], original[2], original[3] or "") end
	end
	local bar = HealthBar(uf)
	if bar and plate.lensTextured and type(bar.lensOriginalTexture) ~= "boolean" and bar.lensOriginalTexture then
		bar:SetStatusBarTexture(bar.lensOriginalTexture)
	end
	plate.lensTextured = nil
end

-- Friendly players as names only: Blizzard's own name-only mode does the hiding, so it works
-- wherever the game allows friendly plates.
function Style.UpdateCVars()
	local f = ns.db.friends
	if f.enabled and ns.ShowsHere(f.where) then
		ns.WantCVars("friends", {
			nameplateShowFriends = "1",
			nameplateShowFriendlyPlayers = "1",
			nameplateShowOnlyNameForFriendlyPlayerUnits = "1",
		})
	else
		ns.WantCVars("friends", nil)
	end
end

ns.RegisterModule(Style)
