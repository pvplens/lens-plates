-- Lens Plates styling: health bar texture, name font and friendly class-coloured names.
-- Only things Midnight still lets addons change. Sizes follow Blizzard's own Nameplate Size setting.

local _, ns = ...

local Style = { name = "Style" }
local SetBarTexture
local HookNameText
ns.Style = Style
local SetStackBounds, SetBarLight -- below

-- Lens's own bars first (Media\\Lens*.tga, greyscale so the game tints them).
Style.TEXTURES = {
	{ "lenssoft", "Lens Soft", "Interface\\AddOns\\LensPlates\\Media\\LensSoft" },
	{ "lensedge", "Lens Edge", "Interface\\AddOns\\LensPlates\\Media\\LensEdge" },
	{ "lensgloss", "Lens Gloss", "Interface\\AddOns\\LensPlates\\Media\\LensGloss" },
	{ "lensbevel", "Lens Bevel", "Interface\\AddOns\\LensPlates\\Media\\LensBevel" },
	{ "lensflat", "Lens Flat", "Interface\\AddOns\\LensPlates\\Media\\LensFlat" },
	{ "blizzard", "Blizzard default" },
	{ "raid", "Raid", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
}

function Style.TexturePath(key)
	for _, entry in ipairs(Style.TEXTURES) do
		if entry[1] == key then return entry[3] end
	end
	-- Flat and Smooth were removed in 0.3.56; anything still naming them gets Lens Edge.
	if key == "flat" or key == "smooth" then return Style.TexturePath("lensedge") end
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
	{ "inter", "Inter SemiBold", MEDIA .. "Inter-SemiBold.ttf" },
	-- Every font listed here must have the Russian alphabet and every accented letter WoW
	-- names use: players from Russian realms turn up in EU battlegrounds on any client
	-- (Oliver, 2026-12-01). tests/run.py checks the files we ship.
	{ "robotocond", "Roboto Condensed Bold", MEDIA .. "RobotoCondensed-Bold.ttf" },
	{ "tektur", "Tektur Bold", MEDIA .. "Tektur-Bold.ttf" },
	{ "plexcond", "IBM Plex Sans Condensed Bold", MEDIA .. "IBMPlexSansCondensed-Bold.ttf" },
	{ "plex", "IBM Plex Sans SemiBold", MEDIA .. "IBMPlexSans-SemiBold.ttf" },
	{ "play", "Play Bold", MEDIA .. "Play-Bold.ttf" },
	{ "firacond", "Fira Sans Condensed Bold", MEDIA .. "FiraSansCondensed-Bold.ttf" },
	-- Blizzard's Arial Narrow has Russian letters (Blizzard uses it for both). Friz Quadrata,
	-- Morpheus and Skurri don't: Blizzard swaps in separate _CYR files for Russian, so they
	-- aren't offered on their own (Friz is what Blizzard default draws, with its Russian cut).
	{ "arialn", "Arial Narrow", "Fonts\\ARIALN.TTF" },
}

-- Game font files without Russian letters, kept out of the list when SharedMedia offers them.
Style.NO_CYRILLIC_FILES = { ["frizqt__.ttf"] = true, ["morpheus.ttf"] = true, ["skurri.ttf"] = true }

-- Chinese and Korean clients: only the game's language decides this, never the font in use
-- (UI addons such as ElvUI swap STANDARD_TEXT_FONT on English clients too). The fonts we ship,
-- and Arial Narrow, have no Chinese or Korean letters, so names would draw as blanks there.
local NATIVE_FONT_LOCALES = { koKR = true, zhCN = true, zhTW = true }
Style.usesNativeFont = NATIVE_FONT_LOCALES[ns.locale or (GetLocale and GetLocale()) or ""] == true

-- Those clients get the game's own fonts for their language instead, listed after ours and
-- named the way BG Lens names them, so Sync Lens styling finds the same font both ways.
-- English clients never see these.
Style.NATIVE_FONTS = {
	zhCN = {
		{ "arhei", "暴雪黑体", "Fonts\\ARHei.ttf" },
		{ "arkai_t", "暴雪楷体", "Fonts\\ARKai_T.ttf" },
		{ "arkai_c", "暴雪战斗字体", "Fonts\\ARKai_C.ttf" },
	},
	zhTW = {
		{ "bhei01b", "暴雪黑體 (粗)", "Fonts\\bHEI01B.ttf" },
		{ "blei00d", "暴雪預設 (儷宋)", "Fonts\\bLEI00D.ttf" },
		{ "bhei00m", "暴雪黑體 (細)", "Fonts\\bHEI00M.ttf" },
		{ "bkai00m", "暴雪楷體", "Fonts\\bKAI00M.ttf" },
	},
	koKR = {
		{ "2002b", "블리자드 굵은 글꼴 (2002 Bold)", "Fonts\\2002B.TTF" },
		{ "2002", "블리자드 기본 (2002)", "Fonts\\2002.TTF" },
		{ "k_damage", "블리자드 전투 글꼴", "Fonts\\K_Damage.TTF" },
		{ "k_pagetext", "블리자드 퀘스트 글꼴", "Fonts\\K_Pagetext.TTF" },
	},
}
if Style.usesNativeFont then
	for _, entry in ipairs(Style.NATIVE_FONTS[ns.locale] or {}) do
		Style.FONTS[#Style.FONTS + 1] = { entry[1], entry[2], entry[3], native = true }
	end
end

-- Fonts SharedMedia lists that only make sense on Korean and Chinese clients: their Latin
-- letters are a poor fit for names, so they're left out of the list (except on those clients).
local CJK_FONTS = { ["2002.ttf"] = true, ["2002b.ttf"] = true, ["arhei.ttf"] = true, ["arkai_c.ttf"] = true,
	["arkai_t.ttf"] = true, ["k_pagetext.ttf"] = true, ["k_damage.ttf"] = true }

-- Whether a font file loads: the game's SetFont returns false for a missing or broken file
-- (e.g. an addon that registered it was removed but SharedMedia still lists it).
local fontProbe, fontWorks = nil, {}
function Style.FontWorks(path)
	if type(path) ~= "string" or path == "" then return false end
	local key = path:lower():gsub("/", "\\")
	if fontWorks[key] == nil then
		local file = key:match("([^\\]+)$")
		if key:find("^fonts\\") and CJK_FONTS[file] and not Style.usesNativeFont then
			fontWorks[key] = false
		else
			fontProbe = fontProbe or (UIParent and UIParent:CreateFontString(nil, "BACKGROUND"))
			if not fontProbe then return true end -- too early to test; ask again later
			local ok, result = pcall(fontProbe.SetFont, fontProbe, path, 12, "")
			fontWorks[key] = ok and result ~= false
		end
	end
	return fontWorks[key]
end

-- Font file for a choice, or nil for Blizzard's own. Fonts from LibSharedMedia too.
-- The fonts we list have no Korean or Chinese letters: names would show blank there, so
-- those clients draw Blizzard's own font for them. The saved choice is left as it is.
local function Usable(entry)
	if Style.usesNativeFont and not entry.native then return nil end
	return entry[3]
end

-- True for a font we list that Chinese and Korean clients can't draw (see Usable).
function Style.LatinOnlyFont(key)
	for _, entry in ipairs(Style.FONTS) do
		if entry[1] == key or entry[2] == key then return entry[3] ~= nil and not entry.native end
	end
	return false
end

-- Fonts we no longer offer, and the one that replaces each in saved settings.
-- PT Sans went in 0.3.71; Saira and Atkinson (no Russian letters) and the game fonts
-- without them in 0.3.76.
Style.FONT_RENAMED = {
	ptsans = "robotocond", ["PT Sans Narrow Bold"] = "robotocond",
	saira = "tektur", atkinson = "plexcond",
	friz = "blizzard", morpheus = "blizzard", skurri = "blizzard",
}

-- Blizzard's nameplate font is a font family: Friz Quadrata for Latin letters, its Russian cut
-- for Cyrillic, and Korean and Chinese fonts. SetFont with one file drops the others, so
-- Russian names drew blank under "Blizzard default". This builds the same family with the
-- outline the player picked (one per outline), or nil where the game can't.
local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }
local families, familyCount = {}, 0
function Style.BlizzardFamily(base, flags)
	base = base or rawget(_G, "SystemFont_NamePlate")
	local create = rawget(_G, "CreateFontFamily")
	if not (base and base.GetFontObjectForAlphabet and create) then return nil end
	local id = tostring(base.GetName and base:GetName() or base) .. "|" .. (flags or "")
	if families[id] ~= nil then return families[id] or nil end
	local members = {}
	for _, alphabet in ipairs(ALPHABETS) do
		local ok, member = pcall(base.GetFontObjectForAlphabet, base, alphabet)
		if ok and member and member.GetFont then
			local file, height = member:GetFont()
			file, height = ns.Readable(file, "string"), ns.Readable(height, "number")
			if file then members[#members + 1] = { alphabet = alphabet, file = file, height = height or 12, flags = flags or "" } end
		end
	end
	local font
	if #members > 1 then
		familyCount = familyCount + 1
		local ok, made = pcall(create, "LensPlatesBlizzardName" .. familyCount, members)
		font = ok and made or nil
	end
	families[id] = font or false
	return font
end

-- Put Blizzard's font family (with this outline) on a text; false when the game can't.
-- A font object brings its own colour, so the text keeps the one it had.
function Style.SetBlizzardFont(text, base, flags)
	local family = Style.BlizzardFamily(base, flags)
	if not (family and text.SetFontObject) then return false end
	local ok = pcall(function()
		local r, g, b = text:GetTextColor()
		text:SetFontObject(family)
		r, g, b = ns.Readable(r, "number"), ns.Readable(g, "number"), ns.Readable(b, "number")
		if r and g and b then text:SetTextColor(r, g, b) end
	end)
	return ok
end

function Style.FontPath(key)
	if not key or key == "blizzard" then return nil end
	for _, entry in ipairs(Style.FONTS) do
		if entry[1] == key then return entry[3] and Usable(entry) end
	end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	local path = LSM and LSM:Fetch("font", key, true)
	if path and Style.FontWorks(path) then return path end
	-- A font we ship, named the way other addons name it ("PT Sans Narrow Bold"), works
	-- without the addon that registered it.
	for _, entry in ipairs(Style.FONTS) do
		if entry[2] == key then return entry[3] and Usable(entry) end
	end
	-- A font we dropped, e.g. named by BG Lens or an old profile: use its replacement.
	local renamed = Style.FONT_RENAMED[key]
	if renamed then return Style.FontPath(renamed) end
	return nil
end

-------------------------------------------------------------------------------
-- Raise plates: Blizzard stacks the cast bar, health bar and name upward from the bottom of the
-- plate, which sits at the character's head; moving the bottom piece up moves the whole stack,
-- so big plates on far-away characters don't cover them.

local function PlaceStack(uf)
	local c = uf.CastBarsContainer
	if not c or uf.lensRaising then return end
	uf.lensRaising = true
	pcall(function()
		local inset = (NamePlateSetupOptions and ns.Readable(NamePlateSetupOptions.insetWidth, "number")) or 0
		local y = uf.lensRaise or 0
		c:ClearAllPoints()
		c:SetPoint("BOTTOMLEFT", uf, "BOTTOMLEFT", inset, y)
		c:SetPoint("BOTTOMRIGHT", uf, "BOTTOMRIGHT", -inset, y)
	end)
	uf.lensRaising = nil
end

function Style.RaisePlate(uf, y)
	local had = uf.lensRaise
	uf.lensRaise = (y and y > 0) and y or nil
	if uf.lensRaise and not uf.lensRaiseHooked and uf.UpdateAnchors then
		uf.lensRaiseHooked = true
		hooksecurefunc(uf, "UpdateAnchors", function(self) if self.lensRaise then PlaceStack(self) end end)
	end
	if uf.lensRaise or had then PlaceStack(uf) end
end

-------------------------------------------------------------------------------
-- Sync Lens styling (with BG Lens): use the bar texture and font of the BG Lens profile in use. Read each time
-- they are used, so a change in BG Lens shows here on the next plate update.

-- BG Lens font names that Lens Plates ships itself (same files), so they work without SharedMedia.
local BGLENS_FONTS = {
	["Lens Bold"] = "lens", ["Inter SemiBold"] = "inter",
	["Friz Quadrata"] = "blizzard", ["Blizzard"] = "blizzard", [""] = "blizzard",
}

function Style.BGLensLook()
	local db = rawget(_G, "LensBattlegroundsDB")
	local profile = type(db) == "table" and type(db.profiles) == "table" and db.profiles[db.active]
	local look = type(profile) == "table" and profile.appearance
	if type(look) ~= "table" then return end
	return look.barTexture, look.font
end

function Style.HasBGLens()
	return Style.BGLensLook() ~= nil or (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("LensBattlegrounds")) == true
end

-- The health bar texture and font in use: the profile's own, or BG Lens's when matching it.
-- BG Lens names its "Blizzard meter" bar and "Blizzard" font "", and draws them too when the
-- addon that supplied a texture or font is gone, so both of those mean Blizzard's here as well.
function Style.BarTextureKey()
	local s = ns.db.style
	if s.matchBGLens then
		local texture = Style.BGLensLook()
		if type(texture) == "string" then
			return texture ~= "" and Style.TexturePath(texture) and texture or "blizzard"
		end
	end
	return s.texture
end

function Style.FontKey()
	local s = ns.db.style
	if s.matchBGLens then
		local _, font = Style.BGLensLook()
		if type(font) == "string" then
			return BGLENS_FONTS[font] or (Style.FontPath(font) and font) or "blizzard"
		end
	end
	return s.font
end

-- For the settings: is BG Lens here, who leads, and the bar and font this makes the plates use.
-- leader: "bglens" (we follow it, also when both sides sync), "lensplates" (it follows us) or nil.
function Style.SyncState()
	local installed = Style.HasBGLens()
	local db = rawget(_G, "LensBattlegroundsDB")
	local profile = installed and type(db) == "table" and type(db.profiles) == "table" and db.profiles[db.active]
	local theirs = type(profile) == "table" and type(profile.appearance) == "table" and profile.appearance.matchLensPlates
	local look = ns.API.Look()
	return {
		installed = installed,
		leader = installed and (ns.db.style.matchBGLens and "bglens" or theirs and "lensplates") or nil,
		textureName = look.textureName, fontName = look.fontName,
	}
end

-- BG Lens has no signal for "my look changed", so it is checked once a second (Core.lua): a new
-- bar, font or profile there restyles the plates already on screen, not only the next ones.
local syncedLook
function Style.CheckSync()
	local look = ns.db.style.matchBGLens and Style.HasBGLens()
		and tostring(Style.BarTextureKey()) .. "|" .. tostring(Style.FontKey()) or nil
	if look == syncedLook then return false end
	syncedLook = look
	-- Sync just turned off: the settings page has already restyled the plates.
	if look then ns.RefreshAll() end
	return look ~= nil
end

-- Health bar texture. Blizzard sets its bar art (an atlas) again on every layout pass, which
-- used to undo ours straight away; ours is put back each time. nil gives Blizzard's art back.
local BLIZZARD_BAR_ATLAS = "UI-HUD-CoolDownManager-Bar"

local function PaintBarTexture(fill)
	local path = fill.lensPath
	if not path or fill.lensPainting then return end
	fill.lensPainting = true
	-- Through the status bar, as Blizzard's own code does: setting the fill texture directly
	-- can be undone by the bar, which keeps its own idea of its texture.
	local bar = fill.lensStatusBar
	if not (bar and bar.SetStatusBarTexture and pcall(bar.SetStatusBarTexture, bar, path)) then
		fill:SetTexture(path)
	end
	fill.lensPainting = nil
end

SetBarTexture = function(bar, path) -- also Style.SetBarTextureForTest
	local fill = bar.barTexture
	if type(fill) ~= "table" then fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture() end
	if type(fill) ~= "table" then return end
	local had = fill.lensPath
	fill.lensPath = path
	fill.lensStatusBar = bar
	if path and not fill.lensTextureHooked then
		fill.lensTextureHooked = true
		hooksecurefunc(fill, "SetAtlas", PaintBarTexture)
		hooksecurefunc(fill, "SetTexture", PaintBarTexture)
	end
	if path then
		PaintBarTexture(fill)
	elseif had then
		fill.lensPainting = true
		if bar.SetStatusBarTexture then pcall(bar.SetStatusBarTexture, bar, BLIZZARD_BAR_ATLAS) end
		fill:SetAtlas(BLIZZARD_BAR_ATLAS, true)
		fill.lensPainting = nil
	end
end

Style.SetBarTextureForTest = function(...) return SetBarTexture(...) end
Style.SetBarLightForTest = function(...) return SetBarLight(...) end

-- Plates that stand out on dark ground: a lighter shade for the empty part of the bar, drawn
-- over Blizzard's dark background, and a soft additive light over the coloured fill.
-- "Bar contrast" (0.3.91): Blizzard's see-through empty bar, solid dark, or brighter (a
-- lighter empty bar and lifted colours, for dark class colours on dark ground).
local CONTRAST = { blizzard = { 0, 0, false }, solid = { 0, 0, true }, brighter = { 30, 20, false } }
function Style.Contrast(s)
	local c = CONTRAST[s.contrast] or CONTRAST.solid
	return c[1], c[2], c[3]
end

function SetBarLight(bar, shade, brighten, path, solid)
	shade, brighten = shade or 0, brighten or 0
	-- Solid: Blizzard's empty-bar background is see-through; this one is opaque and dark.
	if solid and shade <= 0 then shade = 6 end
	if shade > 0 then
		if not bar.lensShade then
			bar.lensShade = bar:CreateTexture(nil, "BACKGROUND", nil, 7)
			bar.lensShade:SetAllPoints(bar)
		end
		local v = shade / 100
		bar.lensShade:SetColorTexture(v, v, v, 1)
		bar.lensShade:Show()
	elseif bar.lensShade then
		bar.lensShade:Hide()
	end
	local fill = bar.barTexture
	if type(fill) ~= "table" then fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture() end
	if brighten > 0 and type(fill) == "table" then
		if not bar.lensLight then
			bar.lensLight = bar:CreateTexture(nil, "ARTWORK", nil, 7)
			bar.lensLight:SetBlendMode("ADD")
		end
		local light = bar.lensLight
		light:ClearAllPoints()
		light:SetAllPoints(fill)
		light:SetTexture(path or "Interface\\Buttons\\WHITE8X8")
		light:SetVertexColor(1, 1, 1, brighten / 100)
		light:Show()
	elseif bar.lensLight then
		bar.lensLight:Hide()
	end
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
	-- The guard flag must always be cleared, or one failure would stop every later placement.
	local ok, err = pcall(function()
		local a = place.point or ALIGN[place.align] or ALIGN.CENTER
		name:ClearAllPoints()
		name:SetPoint(a[1], place.bar, a[2], a[3] or 0, place.y)
		if name.SetJustifyH then name:SetJustifyH(place.align or "CENTER") end
		-- 0 = whole name; otherwise long names are cut to this width.
		if name.SetWidth then name:SetWidth(place.width or 0) end
	end)
	name.lensPlacing = nil
	if not ok then ns.LogError("name place", err) end
end

-- Put the name back the way Blizzard's UpdateAnchors draws it. Anchor only to the bar
-- container, which is always shown: on name-only plates Blizzard hides the health bar, and a
-- name anchored to anything inside a hidden frame stops following the plate and is left
-- behind on screen.
local INSIDE = 1
local function RestoreName(uf, fallback)
	local name = uf.name
	local container = uf.HealthBarsContainer or fallback
	if not (name and container) then return end
	local opts = NamePlateSetupOptions
	local style = (opts and ns.Readable(opts.unitNameAnchorStyle, "number")) or INSIDE
	local onlyName = uf.IsShowOnlyName and ns.Readable(ns.Call(uf.IsShowOnlyName, uf), "boolean")
	local bar = container.healthBar
	local text = bar and ns.Readable(ns.Call(bar.IsShown, bar), "boolean") ~= false and bar.Text
	name.lensPlacing = true
	local ok, err = pcall(function()
	name:ClearAllPoints()
	if style == INSIDE then
		name:SetPoint("LEFT", container, "LEFT", 4, 0)
		if text and not onlyName then
			name:SetPoint("RIGHT", text, "LEFT", -2, 0)
		else
			name:SetPoint("RIGHT", container, "RIGHT", -4, 0)
		end
		if name.SetJustifyH then name:SetJustifyH((onlyName and "CENTER") or "LEFT") end
	elseif onlyName then
		name:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 4, 2)
		name:SetPoint("BOTTOMRIGHT", container, "TOPRIGHT", -4, 2)
		if name.SetJustifyH then name:SetJustifyH("CENTER") end
	else
		name:SetPoint("BOTTOM", container, "TOP", 0, (opts and ns.Readable(opts.healthBarToNameAboveSpacing, "number")) or 2)
		if name.SetJustifyH then name:SetJustifyH("CENTER") end
	end
	end)
	name.lensPlacing = nil
	if not ok then ns.LogError("name restore", err) end
end

-- place: { bar, align, y, width, point } or nil for Blizzard's own placement.
local function SetNamePlace(uf, place)
	local name = uf.name
	local bar = place and place.bar
	if bar then
		name.lensPlace = place
		if not name.lensPlaceHooked then
			name.lensPlaceHooked = true
			-- Blizzard re-anchors the name on its own updates; put it back each time.
			hooksecurefunc(name, "SetPoint", PlaceName)
		end
		PlaceName(name)
	elseif name.lensPlace then
		local fallback = name.lensPlace.bar
		name.lensPlace = nil
		RestoreName(uf, fallback)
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
	local previous = uf.lensBarHidden
	if previous and previous ~= frame then
		previous:SetAlpha(1)
		uf.lensBarHidden = nil
	end
	if frame then
		frame:SetAlpha(0)
		uf.lensBarHidden = frame
	end
end

-------------------------------------------------------------------------------
-- Health bar height (per plate, enemy or friendly) and plate width (one value for all
-- plates: the game sizes every nameplate the same).

local function SetBarHeight(uf, height)
	local container = uf.HealthBarsContainer
	if not container then return end
	local had = container.lensHeight
	container.lensHeight = (height and height > 0) and height or nil
	-- Back to Blizzard's height without a /reload.
	if had and not container.lensHeight then
		local blizz = NamePlateSetupOptions and ns.Readable(NamePlateSetupOptions.healthBarHeight, "number")
		if blizz then
			container.lensSizing = true
			container:SetHeight(blizz)
			container.lensSizing = nil
		end
	end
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

-- Narrowest plate we set: the slider passes through tiny widths on its way down to 0.
local MIN_WIDTH = 60
local widthSet -- we changed the game's plate size this session

local function BlizzardSize()
	local driver = NamePlateDriverFrame
	if not (driver and driver.GetNamePlateHeight and driver.GetNamePlateScale and CVarCallbackRegistry) then return end
	local style = ns.Call(CVarCallbackRegistry.GetCVarNumberOrDefault, CVarCallbackRegistry, "nameplateStyle")
	local scale = style and ns.Call(driver.GetNamePlateScale, driver, style)
	return driver, style, scale
end

function Style.ApplyWidth()
	local s = ns.db.style
	local width = s.enabled and s.plateWidth or 0
	if InCombatLockdown() or not (C_NamePlate and C_NamePlate.SetNamePlateSize) then return end
	local driver, style, scale = BlizzardSize()
	if width <= 0 then
		-- Back to Blizzard's size. Only read Blizzard's numbers and set the size ourselves: calling
		-- Blizzard's UpdateNamePlateSize from addon code would run it tainted.
		if widthSet and driver and scale and driver.GetNamePlateWidth then
			widthSet = nil
			local w = ns.Readable(ns.Call(driver.GetNamePlateWidth, driver, style, scale), "number")
			local h = ns.Readable(ns.Call(driver.GetNamePlateHeight, driver, style, scale), "number")
			if w and h then pcall(C_NamePlate.SetNamePlateSize, w, h) end
		end
		return
	end
	local height = scale and ns.Readable(ns.Call(driver.GetNamePlateHeight, driver, style, scale), "number")
	widthSet = true
	pcall(C_NamePlate.SetNamePlateSize, math.max(width, MIN_WIDTH), height or 45)
end

if NamePlateDriverFrame and NamePlateDriverFrame.UpdateNamePlateSize then
	-- Blizzard resizes plates when its own options change; put our width back afterwards.
	hooksecurefunc(NamePlateDriverFrame, "UpdateNamePlateSize", function() Style.ApplyWidth() end)
end

-- /lensplates name: step-by-step check of name placement on the target's plate.
function Style.Diagnose()
	local P = ns.Print
	if not UnitExists("target") then P("no target: target the player or NPC whose plate is missing first.") return end
	local info = ns.UnitInfo("target")
	local _, faction = ns.Call(UnitFactionGroup, "target")
	P("target: player " .. tostring(info.isPlayer) .. ", friend " .. tostring(info.isFriend) .. ", attackable "
		.. tostring(info.isEnemy) .. ", faction " .. tostring(ns.Readable(faction, "string")) .. ", ghost " .. tostring(info.isGhost))
	local plate = ns.GetPlate("target")
	if not plate then
		-- Blizzard made no plate (or a protected one): nothing of ours is on it to hide it.
		local any = C_NamePlate and ns.Call(C_NamePlate.GetNamePlateForUnit, "target", true)
		P(any and "the game made a protected plate for your target: addons can't change it."
			or "the game made no plate for your target (too far away, or its Nameplates settings don't show this kind of unit).")
		for _, cvar in ipairs({ "nameplateShowFriendlyPlayers", "nameplateShowEnemies", "nameplateShowAll", "nameplateMaxDistance" }) do
			P(cvar .. " = " .. tostring(ns.GetCVarValue(cvar)))
		end
		return
	end
	local uf = plate.UnitFrame
	local name = uf and uf.name
	local function alpha(region)
		return region and tostring(ns.Readable(ns.Call(region.GetAlpha, region), "number")) or "none"
	end
	P("alpha: plate " .. alpha(plate) .. ", frame " .. alpha(uf) .. ", name " .. alpha(name)
		.. ", bar " .. alpha(uf and (uf.HealthBarsContainer or uf.healthBar))
		.. ", name hidden by us " .. tostring(name and name.lensNpcHidden == true))
	P("plate ok, UnitFrame " .. tostring(uf ~= nil) .. ", name " .. tostring(name ~= nil)
		.. ", container " .. tostring(uf and uf.HealthBarsContainer ~= nil))
	if not name then return end
	local s = ns.db.style
	P("style on " .. tostring(s.enabled) .. ", name above " .. tostring(s.nameAbove) .. ", align " .. tostring(s.nameAlign))
	P("show only name: " .. tostring(ns.Call(uf.IsShowOnlyName, uf)) .. ", bar hidden by us: " .. tostring(uf.lensBarHidden ~= nil))
	P("placement set: " .. tostring(name.lensPlace ~= nil) .. ", hooked: " .. tostring(name.lensPlaceHooked == true))
	-- Never read the name's anchors: Midnight forbids measuring nameplate regions
	-- (GetPoint errors with "Can't measure restricted regions").
	local container = uf.HealthBarsContainer or HealthBar(uf)
	local good, err = pcall(function()
		name:ClearAllPoints()
		name:SetPoint("BOTTOM", container, "TOP", 0, 2)
	end)
	P("test move above bar: " .. (good and "ok" or ("error " .. tostring(err))))
	local list = ns.state.errors or {}
	for i = 1, math.min(3, #list) do P("recent error: " .. list[i]) end
	ns.RefreshAll()
end

local WHITE = { r = 1, g = 1, b = 1 }

-- Rewrites the name without the realm on plates marked lensShortName. UnitName's first
-- value is the bare name; it may be a secret value, which SetText accepts as it is.
local nameHooked
HookNameText = function()
	if nameHooked or not CompactUnitFrame_UpdateName then return end
	nameHooked = true
	hooksecurefunc("CompactUnitFrame_UpdateName", function(frame)
		if not (frame and (frame.lensShortName or frame.lensStarName) and frame.unit and frame.name) then return end
		if ns.Readable(ns.Call(frame.name.IsShown, frame.name), "boolean") == false then return end
		Style.WriteName(frame)
	end)
end

-- Enemies (realm hidden): the bare name. Allies from other realms: "Name*" instead of
-- Blizzard's "Name (*)". A name the game keeps secret is left as Blizzard wrote it.
function Style.WriteName(frame, unit)
	local name, realm = ns.Call(UnitName, unit or frame.unit)
	if name == nil then return end
	if frame.lensShortName then
		frame.name:SetText(name)
		return
	end
	name, realm = ns.Readable(name, "string"), ns.Readable(realm, "string")
	if name and realm and realm ~= "" then frame.name:SetText(name .. "*") end
end

-------------------------------------------------------------------------------
-- Health number beside the bar. Midnight hides health from addons, so this moves
-- Blizzard's own health text (value and percent, see Health text) outside the bar.

local function PlaceHealthTexts(bar)
	local place = bar.lensHealthPlace
	if not place or bar.lensHealthPlacing then return end
	local value, percent = bar.RightText, bar.LeftText
	if not (value and percent) then return end
	bar.lensHealthPlacing = true
	local ok = pcall(function()
	value:ClearAllPoints()
	percent:ClearAllPoints()
	-- Blizzard anchors the value to the percent on every layout pass, so the percent must
	-- never hang off the value: that loop makes Blizzard's layout fail and the plate vanish.
	if place == "left" then
		percent:SetPoint("RIGHT", bar, "LEFT", -4, 0)
		value:SetPoint("RIGHT", percent, "LEFT", -3, 0)
	elseif place == "right" then
		percent:SetPoint("LEFT", bar, "RIGHT", 4, 0)
		value:SetPoint("LEFT", percent, "RIGHT", 3, 0)
	else -- back inside, as Blizzard draws it
		percent:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
		value:SetPoint("RIGHT", percent, "LEFT", -2, 0)
	end
	end)
	bar.lensHealthPlacing = nil
end

local function SetHealthTexts(bar, place, size)
	if not (bar and bar.RightText and bar.LeftText) then return end
	local was = bar.lensHealthPlace
	bar.lensHealthPlace = (place == "left" or place == "right") and place or nil
	if bar.lensHealthPlace and not bar.lensHealthHooked then
		bar.lensHealthHooked = true
		local function Again() PlaceHealthTexts(bar) end
		hooksecurefunc(bar.RightText, "SetPoint", Again)
		hooksecurefunc(bar.LeftText, "SetPoint", Again)
	end
	if bar.lensHealthPlace then
		PlaceHealthTexts(bar)
	elseif was then
		bar.lensHealthPlace = "inside"
		PlaceHealthTexts(bar)
		bar.lensHealthPlace = nil
	end
	for _, text in ipairs({ bar.RightText, bar.LeftText }) do
		if not text.lensOriginalFont then text.lensOriginalFont = { text:GetFont() } end
		local o = text.lensOriginalFont
		if size and size > 0 then
			local face = Style.FontPath(Style.FontKey()) or ns.Readable(o[1]) or STANDARD_TEXT_FONT
			text:SetFont(face, size, ns.FontFlags("OUTLINE"))
			ns.KeepTextHeight(text, size)
			text.lensFont = true
		elseif text.lensFont and o[1] then
			text:SetFont(o[1], o[2], o[3] or "")
			ns.KeepTextHeight(text, nil)
			text.lensFont = nil
		end
	end
end
Style.SetHealthTexts = SetHealthTexts

local function ColorName(name)
	local color = name.lensColor
	if color then
		name.lensPainting = true
		-- An arena enemy's class colour is hidden numbers (Data.HiddenClassColor): a game version
		-- that refuses them leaves the name as Blizzard coloured it.
		pcall(name.SetTextColor, name, color.r, color.g, color.b)
		name.lensPainting = nil
	end
end

-- Stacking zone: what pushes other plates away. "plate" is Blizzard's whole plate box;
-- "name" is the bar plus the name above it, so names never sit on a neighbour's bar;
-- "bar" is the health bar alone, for the tightest stacks.
function SetStackBounds(plate, mode)
	local uf = plate.UnitFrame
	if not (plate.SetStackingBoundsFrame and uf and uf.HealthBarsContainer) then return end
	local hbc = uf.HealthBarsContainer
	if mode == "bar" then
		if pcall(plate.SetStackingBoundsFrame, plate, hbc) then plate.lensStackMode = mode end
	elseif mode == "name" then
		local zone = uf.lensStackZone
		if not zone then
			zone = CreateFrame("Frame", nil, uf)
			uf.lensStackZone = zone
		end
		local s = ns.db.style
		local above = (s.nameAbove and (s.nameY or 0) or 0) + math.max(s.nameSize or 14, 8) + 4
		zone:ClearAllPoints()
		zone:SetPoint("BOTTOMLEFT", hbc, "BOTTOMLEFT", 0, 0)
		zone:SetPoint("TOPRIGHT", hbc, "TOPRIGHT", 0, above)
		if pcall(plate.SetStackingBoundsFrame, plate, zone) then plate.lensStackMode = mode end
	elseif plate.lensStackMode then
		if pcall(plate.SetStackingBoundsFrame, plate, plate) then plate.lensStackMode = nil end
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

	SetStackBounds(plate, s.stackBy)

	local path = Style.TexturePath(Style.BarTextureKey())
	if bar then
		local ok, err = pcall(SetBarTexture, bar, path)
		if not ok then ns.LogError("Style texture", err) end
		plate.lensTextured = path and true or nil
		local ok2, err2 = pcall(function() local shade, bright, solid = Style.Contrast(s) SetBarLight(bar, shade, bright, path, solid) end)
		if not ok2 then ns.LogError("Style visibility", err2) end
	end

	if uf.HealthBarsContainer then
		local height = info.isEnemy and s.enemyHeight or s.friendlyHeight
		-- A taller bar on your target, so it stands out in a crowd.
		local t = ns.db.target
		if t.enabled and (t.height or 0) > 0 and ns.Target and ns.Target.Is(unit, "target") then height = t.height end
		local ok, err = pcall(SetBarHeight, uf, height)
		if not ok then ns.LogError("Style bar height", err) end
		ok, err = pcall(Style.RaisePlate, uf, s.raise)
		if not ok then ns.LogError("Style raise", err) end
	end


	-- Test mode's stand-in enemy gets an enemy-coloured bar (class colour with that option on).
	if bar then
		local testColor
		if info.testEnemy and not info.testTotem then
			local cc = s.enemyClassBars and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
			testColor = cc and { cc.r, cc.g, cc.b } or { 0.9, 0.1, 0.1 }
		end
		bar.lensTestColor = testColor
		if testColor and not bar.lensTestHooked then
			bar.lensTestHooked = true
			hooksecurefunc(bar, "SetStatusBarColor", function(self)
				local c = self.lensTestColor
				if c and not self.lensTinting then
					self.lensTinting = true
					self:SetStatusBarColor(c[1], c[2], c[3])
					self.lensTinting = nil
				end
			end)
		end
		if testColor then
			bar.lensTinting = true
			bar:SetStatusBarColor(testColor[1], testColor[2], testColor[3])
			bar.lensTinting = nil
		end
	end

	do
		local ok, err = pcall(SetHealthTexts, bar, s.healthTextPos, s.healthTextSize)
		if not ok then ns.LogError("Style health text", err) end
	end

	local f = ns.db.friends
	-- "Friendly" here means any player you can't attack, which includes the other faction in cities.
	local ally = info.isPlayer and not info.isEnemy
	local asName = f.enabled and ally and ns.ShowsHere(f.where)
	-- Bars off on allies works on its own too (names stay); with names-only it also covers
	-- the other faction, which Blizzard's own names-only mode leaves with a bar.
	SetBarHidden(plate, ally and f.hideBars and ns.ShowsHere(f.where) and not ns.testMode)

	if name then
		-- Ally name size: allies drawn as names, and allies whose bar is hidden.
		local friendSize = (asName or (ally and uf.lensBarHidden)) and f.nameSize
		-- NPCs can have their own size; 0 follows the enemy name size.
		if not friendSize and not info.isPlayer and (s.npcNameSize or 0) > 0 then friendSize = s.npcNameSize end
		local face = Style.FontPath(Style.FontKey())
		-- Once we have set a font, "Blizzard default" must put Blizzard's back: the name's
		-- current font is our last pick, so it comes from the copy taken before we changed it.
		if face or name.lensOriginalFont or friendSize or (s.nameSize and s.nameSize > 0) or s.outline ~= "OUTLINE" then
			local font, size = name:GetFont()
			if not name.lensOriginalFont then
				name.lensOriginalFont = { font, size, select(3, name:GetFont()), name.GetFontObject and name:GetFontObject() }
			end
			local original = name.lensOriginalFont
			size = friendSize or ((s.nameSize and s.nameSize > 0) and s.nameSize) or ns.Readable(size) or 10
			if not face and Style.SetBlizzardFont(name, original[4], ns.FontFlags(s.outline)) then
				ColorName(name)
			else
				font = face or ns.Readable(original[1], "string") or ns.Readable(font, "string") or STANDARD_TEXT_FONT
				name:SetFont(font, size, ns.FontFlags(s.outline))
			end
			ns.KeepTextHeight(name, size)
		end
		local ok, err = pcall(SetShadow, name, s.shadow)
		if not ok then ns.LogError("Style shadow", err) end
		-- Only plates that show a bar: name-only plates keep Blizzard's placement.
		-- Blizzard switches plates to and from names-only on its own (e.g. when the setting
		-- changes); place the name again each time it does.
		if uf.UpdateShowOnlyName and not uf.lensOnlyNameHooked then
			uf.lensOnlyNameHooked = true
			hooksecurefunc(uf, "UpdateShowOnlyName", function(self)
				local unit = self.lensPlate and self.lensPlate.lensUnit
				if unit then ns.RefreshUnit(unit) end
			end)
		end
		local onlyName = uf.IsShowOnlyName and ns.Readable(ns.Call(uf.IsShowOnlyName, uf), "boolean")
		local barShown = bar and not uf.lensBarHidden and not onlyName
		-- Player names are never cut short. Blizzard pins a name between two points (the plate's
		-- edges, or the health text), which cuts long or large names with "..."; player names get
		-- a single anchor in the same place instead, so the whole name always shows.
		local container = uf.HealthBarsContainer or bar
		local place
		if s.nameAbove and barShown then
			place = { bar = container, align = s.nameAlign, y = s.nameY, width = (not info.isPlayer) and s.nameWidth or 0 }
		elseif info.isPlayer and container then
			local opts = NamePlateSetupOptions
			local inside = ((opts and ns.Readable(opts.unitNameAnchorStyle, "number")) or 1) == 1
			if inside and barShown then
				place = { bar = container, align = "LEFT", y = 0, point = { "LEFT", "LEFT", 4 } }
			elseif inside then
				place = { bar = container, align = "CENTER", y = 0, point = { "CENTER", "CENTER" } }
			else
				place = { bar = container, align = "CENTER", y = (opts and ns.Readable(opts.healthBarToNameAboveSpacing, "number")) or 2 }
			end
		end
		ok, err = pcall(SetNamePlace, uf, place)
		if not ok then ns.LogError("Style name place", err) end
		local color = s.friendlyClassNames and ally and info.class
			and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
		if info.isPlayer and info.isEnemy then
			if s.enemyNameColor == "class" and info.class then
				color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
			elseif s.enemyNameColor == "class" then
				local r, g, b = ns.Data.HiddenClassColor(info)
				if type(r) ~= "nil" then color = { r = r, g = g, b = b } end
			elseif s.enemyNameColor == "white" then
				color = WHITE
			end
		end
		name.lensColor = color or nil
		-- Enemy realms: Blizzard writes the name with the realm on every update; write it again
		-- without. Allies are covered by Blizzard's own setting (see UpdateCVars).
		local shortName = s.hideEnemyRealm and info.isPlayer and info.isEnemy
		local starName = not shortName and s.hideAllyRealm and info.isPlayer and not info.isEnemy
		if shortName or starName then
			uf.lensShortName = shortName or nil
			uf.lensStarName = starName or nil
			HookNameText()
			if ns.Readable(ns.Call(name.IsShown, name), "boolean") ~= false then Style.WriteName(uf, unit) end
		elseif uf.lensShortName or uf.lensStarName then
			uf.lensShortName, uf.lensStarName = nil, nil
			ns.Call(CompactUnitFrame_UpdateName, uf)
		end
		-- NPC names only on your target.
		local hideName = (s.hideNpcNames and not info.isPlayer
			and not ns.Readable(ns.Call(UnitIsUnit, unit, "target"), "boolean"))
			or (s.hideGhosts and info.isPlayer and info.isGhost)
		if hideName then
			name:SetAlpha(0)
			name.lensNpcHidden = true
		elseif name.lensNpcHidden then
			name:SetAlpha(1)
			name.lensNpcHidden = nil
		end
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
	SetStackBounds(plate, nil)
	SetBarHidden(plate, false)
	if uf.HealthBarsContainer then pcall(SetBarHeight, uf, 0) end
	if uf.lensRaise then pcall(Style.RaisePlate, uf, 0) end
	if uf.name and uf.name.lensNpcHidden then
		uf.name:SetAlpha(1)
		uf.name.lensNpcHidden = nil
	end
	if uf.lensShortName or uf.lensStarName then
		uf.lensShortName, uf.lensStarName = nil, nil
		ns.Call(CompactUnitFrame_UpdateName, uf)
	end
	if uf.name then
		uf.name.lensColor = nil
		local original = uf.name.lensOriginalFont
		if original and original[4] and uf.name.SetFontObject then
			uf.name:SetFontObject(original[4])
		elseif original and original[1] then
			uf.name:SetFont(original[1], original[2], original[3] or "")
		end
		if uf.name.lensTextHeight then ns.KeepTextHeight(uf.name, nil) end
		SetShadow(uf.name, false)
		SetNamePlace(uf, nil)
	end
	local bar = HealthBar(uf)
	pcall(SetHealthTexts, bar, nil, 0)
	if bar then pcall(SetBarTexture, bar, nil) pcall(SetBarLight, bar, 0, 0) end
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
			-- Written only at logout or /reload (ns.RELOAD_CVARS); until then our own bar hiding
			-- covers allies.
			nameplateShowOnlyNameForFriendlyPlayerUnits = "1",
		})
	else
		ns.WantCVars("friends", nil)
	end
	-- Test mode: plates on everything near you, so there is something to look at in a quiet
	-- city. Put back when test mode goes off. Friendly NPC plates are left to the game's own
	-- switch: changing them mid-game breaks Blizzard's cast bars (see ns.RELOAD_CVARS).
	ns.WantCVars("test", ns.testMode and {
		nameplateShowAll = "1",
		nameplateShowEnemies = "1",
		nameplateShowFriendlyPlayers = "1",
	} or nil)
	-- "Always show nameplates": off, the game only gives plates to your target and units in combat.
	local s = ns.db.style
	local want
	if s.enabled then
		want = {}
		if s.alwaysShow then want.nameplateShowAll = "1" end
		-- Blizzard fades plates to 60% with distance and 40% behind walls, and shrinks them to 80%.
		if s.fullAlpha then want.nameplateMinAlpha = "1" want.nameplateOccludedAlphaMult = "1" end
		-- Same size for every plate: no shrinking with distance, no bigger elites and bosses.
		if s.fullAlpha then want.nameplateMinScale = "1" want.nameplateMaxScale = "1" want.nameplateLargerScale = "1" end
		-- Sliders pass through tiny values on their way down to 0 ("Blizzard's"); a plate at 5%
		-- size or opacity is as good as gone, so neither ever goes that low.
		if (s.targetScale or 0) > 0 then
			want.nameplateSelectedScale = string.format("%.2f", math.max(s.targetScale, 80) / 100)
		end
		if (s.nonTargetAlpha or 0) > 0 then
			want.nameplateNotSelectedAlpha = string.format("%.2f", math.max(s.nonTargetAlpha, 30) / 100)
		end
		if s.hideFriendlyNpcs then want.nameplateShowFriendlyNpcs = "0" end
		-- Stacking spacing: 0 leaves Blizzard's. Below half a plate, stacks jitter.
		if (s.overlapV or 0) > 0 then want.nameplateOverlapV = string.format("%.2f", math.max(s.overlapV, 50) / 100) end
		if s.hideAllyRealm then want.nameplateShowFriendlyRealmName = "0" end
		-- Both ways: off means plain reaction colours (red enemies, green allies). The game's
		-- default is class colours, so only setting "1" left "off" doing nothing.
		-- Blizzard's own plate look (Modern, Block, Legacy...). "mine" leaves the player's.
		want.nameplateShowClassColor = s.enemyClassBars and "1" or "0"
		want.nameplateShowFriendlyClassColor = s.friendlyClassBars and "1" or "0"
		if not next(want) then want = nil end
	end
	ns.WantCVars("style", want)
	Style.ApplyHealthText()
	Style.ApplyStacking()
end

-- Health text is a bitfield setting (percent and value bits). Originals are kept and
-- put back when the option returns to Blizzard's.
local HEALTH_BITS = { percent = 1, value = 2 }
local HEALTH_MODES = { none = {}, percent = { percent = true }, value = { value = true }, both = { percent = true, value = true } }

function Style.ApplyHealthText()
	if InCombatLockdown() or not (C_CVar and C_CVar.SetCVarBitfield and C_CVar.GetCVarBitfield) then return end
	local db, s = ns.state, ns.db.style
	db.savedBits = db.savedBits or {}
	local mode = s.enabled and HEALTH_MODES[s.healthText]
	local enum = Enum and Enum.NamePlateInfoDisplay
	for key, fallback in pairs(HEALTH_BITS) do
		local index = enum and enum[key == "percent" and "CurrentHealthPercent" or "CurrentHealthValue"] or fallback
		local saveKey = "nameplateInfoDisplay." .. index
		if mode then
			if db.savedBits[saveKey] == nil then
				db.savedBits[saveKey] = ns.Readable(ns.Call(C_CVar.GetCVarBitfield, "nameplateInfoDisplay", index), "boolean") or false
			end
			-- Only on a real change, and only at logout or /reload (see ns.SetCVarBit).
			ns.SetCVarBit("nameplateInfoDisplay", index, mode[key] == true)
		elseif db.savedBits[saveKey] ~= nil then
			ns.SetCVarBit("nameplateInfoDisplay", index, db.savedBits[saveKey])
			if ns.pendingCVars[saveKey] == nil then db.savedBits[saveKey] = nil end
		end
	end
end

-- Which plates stack (push apart) is a bitfield setting, one bit for enemies and one for
-- friends. Originals are kept and put back when the plate look is switched off.
function Style.ApplyStacking()
	local enum = Enum and Enum.NamePlateStackType
	if InCombatLockdown() or not (enum and C_CVar and C_CVar.SetCVarBitfield and C_CVar.GetCVarBitfield) then return end
	local db, s = ns.state, ns.db.style
	db.savedBits = db.savedBits or {}
	for key, enumKey in pairs({ stackEnemies = "Enemy", stackFriends = "Friendly" }) do
		local index = enum[enumKey]
		if index ~= nil then
			local saveKey = "nameplateStackingTypes." .. index
			local current = ns.Readable(ns.Call(C_CVar.GetCVarBitfield, "nameplateStackingTypes", index), "boolean")
			if s.enabled then
				if db.savedBits[saveKey] == nil then db.savedBits[saveKey] = current or false end
				local want = s[key] == true
				if current ~= want then pcall(C_CVar.SetCVarBitfield, "nameplateStackingTypes", index, want) end
			elseif db.savedBits[saveKey] ~= nil then
				if current ~= db.savedBits[saveKey] then pcall(C_CVar.SetCVarBitfield, "nameplateStackingTypes", index, db.savedBits[saveKey]) end
				db.savedBits[saveKey] = nil
			end
		end
	end
end

ns.RegisterModule(Style, true)
