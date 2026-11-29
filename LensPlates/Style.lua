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

local MEDIA = "Interface\\AddOns\\LensPlates\\Media\\"
-- Lens is Montserrat Bold (pvplens.com's headline font). WoW has no letter-spacing setting,
-- so the Tight versions are the same font with narrower spacing built into the file.
Style.FONTS = {
	{ "blizzard", "Blizzard default" },
	{ "lens", "Lens Bold", MEDIA .. "Montserrat-Bold.ttf" },
	{ "lenstight", "Lens Bold, tight", MEDIA .. "LensTight-Bold.ttf" },
	{ "lenstighter", "Lens Bold, tighter", MEDIA .. "LensTighter-Bold.ttf" },
	{ "ptsans", "PT Sans Narrow Bold", MEDIA .. "PTSansNarrow-Bold.ttf" },
	{ "inter", "Inter SemiBold", MEDIA .. "Inter-SemiBold.ttf" },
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

-------------------------------------------------------------------------------
-- Name above the health bar, aligned left, centre or right.

local ALIGN = {
	LEFT = { "BOTTOMLEFT", "TOPLEFT" },
	CENTER = { "BOTTOM", "TOP" },
	RIGHT = { "BOTTOMRIGHT", "TOPRIGHT" },
}

local function PlaceName(name)
	local place = name.lensPlace
	if not place or name.lensPlacing then return end
	name.lensPlacing = true
	local a = ALIGN[place.align] or ALIGN.CENTER
	name:ClearAllPoints()
	name:SetPoint(a[1], place.bar, a[2], 0, place.y)
	if name.SetJustifyH then name:SetJustifyH(place.align) end
	name.lensPlacing = nil
end

local function SetNamePlace(uf, bar, s)
	local name = uf.name
	if bar then
		name.lensPlace = { bar = bar, align = s.nameAlign, y = s.nameY }
		if not name.lensPlaceHooked then
			name.lensPlaceHooked = true
			-- Blizzard re-anchors the name on its own updates; put it back each time.
			hooksecurefunc(name, "SetPoint", PlaceName)
		end
		PlaceName(name)
	elseif name.lensPlace then
		-- Back inside the bar the way Blizzard's default style draws it; Blizzard's next
		-- layout pass (style change, /reload) puts it wherever its own setting says.
		local container = uf.HealthBarsContainer or name.lensPlace.bar
		local text = container.healthBar and container.healthBar.Text
		name.lensPlace = nil
		name.lensPlacing = true
		name:ClearAllPoints()
		name:SetPoint("LEFT", container, "LEFT", 4, 0)
		if text then name:SetPoint("RIGHT", text, "LEFT", -2, 0) else name:SetPoint("RIGHT", container, "RIGHT", -4, 0) end
		if name.SetJustifyH then name:SetJustifyH("LEFT") end
		name.lensPlacing = nil
	end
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

-------------------------------------------------------------------------------
-- Health bar height (per plate, enemy or friendly) and plate width (one value for all
-- plates: the game sizes every nameplate the same).

local function SetBarHeight(uf, height)
	local container = uf.HealthBarsContainer
	if not container then return end
	container.lensHeight = (height and height > 0) and height or nil
	if not container.lensHeightHooked then
		container.lensHeightHooked = true
		-- Blizzard sets the height on every layout pass; keep ours.
		hooksecurefunc(container, "SetHeight", function(self)
			if self.lensHeight and not self.lensSizing then
				self.lensSizing = true
				self:SetHeight(self.lensHeight)
				self.lensSizing = nil
			end
		end)
	end
	if container.lensHeight then
		container.lensSizing = true
		container:SetHeight(container.lensHeight)
		container.lensSizing = nil
	end
end

function Style.ApplyWidth()
	local s = ns.db.style
	local width = s.enabled and s.plateWidth or 0
	if width <= 0 or InCombatLockdown() then return end
	if not (C_NamePlate and C_NamePlate.SetNamePlateSize) then return end
	local driver = NamePlateDriverFrame
	local height
	if driver and driver.GetNamePlateHeight and CVarCallbackRegistry then
		local style = ns.Call(CVarCallbackRegistry.GetCVarNumberOrDefault, CVarCallbackRegistry, "nameplateStyle")
		local scale = style and ns.Call(driver.GetNamePlateScale, driver, style)
		height = scale and ns.Readable(ns.Call(driver.GetNamePlateHeight, driver, style, scale), "number")
	end
	pcall(C_NamePlate.SetNamePlateSize, width, height or 45)
end

if NamePlateDriverFrame and NamePlateDriverFrame.UpdateNamePlateSize then
	-- Blizzard resizes plates when its own options change; put our width back afterwards.
	hooksecurefunc(NamePlateDriverFrame, "UpdateNamePlateSize", function() Style.ApplyWidth() end)
end

-- /lens name: step-by-step check of name placement on the target's plate.
function Style.Diagnose()
	local P = ns.Print
	local plate = ns.GetPlate("target")
	if not plate then P("no target plate: target an NPC with a health bar first.") return end
	local uf = plate.UnitFrame
	local name = uf and uf.name
	P("plate ok, UnitFrame " .. tostring(uf ~= nil) .. ", name " .. tostring(name ~= nil)
		.. ", container " .. tostring(uf and uf.HealthBarsContainer ~= nil))
	if not name then return end
	local s = ns.db.style
	P("style on " .. tostring(s.enabled) .. ", name above " .. tostring(s.nameAbove) .. ", align " .. tostring(s.nameAlign))
	P("show only name: " .. tostring(ns.Call(uf.IsShowOnlyName, uf)) .. ", bar hidden by us: " .. tostring(plate.lensBarHidden ~= nil))
	P("placement set: " .. tostring(name.lensPlace ~= nil) .. ", hooked: " .. tostring(name.lensPlaceHooked == true))
	local ok, n = pcall(name.GetNumPoints, name)
	P("points: " .. (ok and tostring(n) or ("error " .. tostring(n))))
	for i = 1, (ok and n or 0) do
		local good, point, rel, relPoint, x, y = pcall(name.GetPoint, name, i)
		local relName = good and rel and (rel == uf.HealthBarsContainer and "container" or rel == HealthBar(uf) and "healthBar"
			or (rel.GetName and rel:GetName()) or "other") or "?"
		P("  " .. i .. ": " .. (good and (tostring(point) .. " -> " .. relName .. " " .. tostring(relPoint)
			.. " " .. tostring(x) .. "," .. tostring(y)) or ("error " .. tostring(point))))
	end
	local container = uf.HealthBarsContainer or HealthBar(uf)
	local good, err = pcall(function()
		name:ClearAllPoints()
		name:SetPoint("BOTTOM", container, "TOP", 0, 2)
	end)
	P("test move above bar: " .. (good and "ok" or ("error " .. tostring(err))))
	local list = ns.db.errors or {}
	for i = 1, math.min(3, #list) do P("recent error: " .. list[i]) end
	ns.RefreshAll()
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

	if uf.HealthBarsContainer then
		local height = info.isEnemy and s.enemyHeight or s.friendlyHeight
		local ok, err = pcall(SetBarHeight, uf, height)
		if not ok then ns.LogError("Style bar height", err) end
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
		local ok, err = pcall(SetShadow, name, s.shadow)
		if not ok then ns.LogError("Style shadow", err) end
		-- Only plates that show a bar: name-only plates keep Blizzard's placement.
		local onlyName = uf.IsShowOnlyName and ns.Readable(ns.Call(uf.IsShowOnlyName, uf), "boolean")
		local barShown = bar and not plate.lensBarHidden and not onlyName
		ok, err = pcall(SetNamePlace, uf, (s.nameAbove and barShown) and (uf.HealthBarsContainer or bar) or nil, s)
		if not ok then ns.LogError("Style name place", err) end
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
	if uf.HealthBarsContainer then pcall(SetBarHeight, uf, 0) end
	if uf.name then
		uf.name.lensColor = nil
		local original = uf.name.lensOriginalFont
		if original and original[1] then uf.name:SetFont(original[1], original[2], original[3] or "") end
		SetShadow(uf.name, false)
		SetNamePlace(uf, nil)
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
