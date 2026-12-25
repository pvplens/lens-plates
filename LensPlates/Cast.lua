-- Lens Plates cast bars.
-- Blizzard's own nameplate cast bar is kept and restyled: show/hide per side, height,
-- texture and colours, icon and text sizes, a time-left counter, and Blizzard's own
-- cast bar display switches (spell name, icon, target, highlights).
--
-- Midnight can hide whether an enemy's cast is interruptible (the bar type is a secret
-- value). Then the colour is set from Blizzard's own interruptible flag with
-- SetVertexColorFromBoolean, which never reads it; without that API Blizzard's bar is kept.

local _, ns = ...
local readable, call = ns.Readable, ns.Call

local Cast = { name = "Cast" }
ns.Cast = Cast

-- Used with a custom texture when "Own colours" is off: close to Blizzard's art.
Cast.DEFAULT_COLORS = {
	interruptible = { r = 0.2, g = 0.75, b = 0.25 },
	uninterruptible = { r = 0.55, g = 0.55, b = 0.55 },
	channel = { r = 0.2, g = 0.75, b = 0.25 },
	interrupted = { r = 0.9, g = 0.15, b = 0.15 },
	noKick = { r = 0.6, g = 0.35, b = 0.9 },
}

-- 0.3.91: always our colours (the "Own colours" switch is gone); the defaults are close to Blizzard's.
local function Colors()
	return ns.db.cast
end

-- Time left follows the cast text size (its own slider is gone).
function Cast.TimerSize()
	local t = ns.db.cast.textSize or 0
	return t > 0 and math.max(8, t - 2) or 10
end

-- Width kept clear for the time left ("10.5"): about two and a half times the text's height.
function Cast.TimerRoom()
	return ns.db.cast.timer and math.floor(Cast.TimerSize() * 2.5 + 0.5) or 0
end

local function CastBar(plate)
	local uf = plate.UnitFrame
	return uf and uf.CastBarsContainer and uf.CastBarsContainer.castBar
end

-------------------------------------------------------------------------------
-- Your kick: which interrupt you have and whether it is ready. While it isn't (on cooldown,
-- or you have none), casts you could otherwise kick on enemies get the "Kick not ready"
-- colour. Same spells and method as BBP: the cooldown is read as plain numbers where the game
-- allows, otherwise through a Cooldown frame fed the game's duration object (never read).

local KICKS = { -- best first
	1766, 2139, 6552, 47528, 57994, 96231, 106839, 116705, 147362, 187707, 183752, 351338, -- class kicks
	19647, 119910, 132409, 115781, 171138, 212619, 89766, -- warlock and pet
	78675, 97547, 15487, -- Solar Beam, Silence
}

local kick, kickReady, kickSearched
-- While your kick is on cooldown: when it is back (kickStart + kickLength, plain numbers, where
-- the game allows) or the game's duration object for it (hidden numbers, never read).
local kickStart, kickLength, kickDur
local kickCD = CreateFrame("Frame")
kickCD.cooldown = CreateFrame("Cooldown", nil, kickCD, "CooldownFrameTemplate")

local function Known(id)
	local known = IsSpellKnownOrOverridesKnown or IsPlayerSpell
	if not known then return false end
	if readable(call(known, id), "boolean") then return true end
	return UnitExists and UnitExists("pet") and readable(call(known, id, true), "boolean") == true
end

function Cast.FindKick()
	kick, kickSearched = nil, true
	for _, id in ipairs(KICKS) do
		if Known(id) then kick = id break end
	end
	return kick
end

local function Repaint()
	for _, plate in pairs(ns.plates or {}) do
		local bar = CastBar(plate)
		if bar and bar.lensOn and (bar.casting or bar.channeling) then Cast.Paint(bar) end
	end
end

local recheck
function Cast.UpdateKick()
	local was = kickReady
	if not kickSearched then Cast.FindKick() end
	kickStart, kickLength, kickDur = nil, nil, nil
	if not kick then
		kickReady = false
	else
		local ready
		local info = C_Spell and C_Spell.GetSpellCooldown and call(C_Spell.GetSpellCooldown, kick)
		local start = info and readable(info.startTime, "number")
		local duration = info and readable(info.duration, "number")
		if start and duration then
			local gcd = readable(info.isOnGCD, "boolean") == true
			local left = start + duration - GetTime()
			ready = duration == 0 or gcd or left <= 0
			if not ready then kickStart, kickLength = start, duration end
			if not ready and C_Timer and not recheck then
				recheck = true
				C_Timer.After(left + 0.05, function() recheck = nil Cast.UpdateKick() end)
			end
		elseif C_Spell and C_Spell.GetSpellCooldownDuration and kickCD.cooldown.SetCooldownFromDurationObject then
			-- Hidden numbers: the Cooldown frame shows while the kick is on cooldown (GCD ignored).
			local d = call(C_Spell.GetSpellCooldownDuration, kick, true)
			if d then pcall(kickCD.cooldown.SetCooldownFromDurationObject, kickCD.cooldown, d) end
			ready = readable(call(kickCD.cooldown.IsShown, kickCD.cooldown), "boolean") ~= true
			if not ready then kickDur = d end
		else
			ready = true
		end
		kickReady = ready
	end
	if was ~= kickReady then Repaint() end
	if Cast.KickChanged then Cast.KickChanged() end
	return kickReady
end

kickCD.cooldown:HookScript("OnCooldownDone", function() Cast.UpdateKick() end)

-- Precognition and similar can land mid-cast: repaint that unit's bar when its buffs change.
local auraWatch = CreateFrame("Frame")
auraWatch:RegisterEvent("UNIT_AURA")
auraWatch:SetScript("OnEvent", function(_, _, unit)
	if not ns.db or type(unit) ~= "string" then return end
	if unit:sub(1, 9) ~= "nameplate" then return end
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and call(C_NamePlate.GetNamePlateForUnit, unit)
	local bar = plate and CastBar(plate)
	if bar and bar.lensOn and (bar.casting or bar.channeling) then Cast.Paint(bar) end
end)
kickCD:RegisterEvent("PLAYER_ENTERING_WORLD")
kickCD:RegisterEvent("SPELLS_CHANGED")
kickCD:RegisterEvent("PLAYER_TALENT_UPDATE")
kickCD:RegisterEvent("TRAIT_CONFIG_UPDATED")
kickCD:RegisterEvent("SPELL_UPDATE_COOLDOWN")
kickCD:RegisterUnitEvent("UNIT_PET", "player")
-- Anything that shows your kick: the "not ready" colour, the ready line or the kick icon.
function Cast.WantsKick()
	local s = ns.db and ns.db.cast
	return s and (s.kickCheck or s.kickLine or (s.kickIcon or "off") ~= "off") and true or false
end

kickCD:SetScript("OnEvent", function(_, event, spellID, baseID)
	if not Cast.WantsKick() then return end
	-- Cooldown updates fire for every spell you cast; only your kick's matter (as BBP does).
	-- An update without a spell (a bulk refresh) is still checked.
	if event == "SPELL_UPDATE_COOLDOWN" then
		spellID, baseID = readable(spellID, "number"), readable(baseID, "number")
		if kick and spellID and spellID ~= kick and baseID ~= kick then return end
	end
	if event ~= "SPELL_UPDATE_COOLDOWN" then Cast.FindKick() end
	Cast.UpdateKick()
end)

-- Immune to interrupts: buffs that stop any kick landing whatever the cast is (Precognition).
-- Read only where the game lets the aura through as a plain value, which it doesn't in a match
-- (seen 2026-12-25); there the cast's own "can't be interrupted" flag and the Precognition
-- shield (below) say it.
local IMMUNE_AURAS = { 377362 } -- Precognition
local function Immune(unit)
	local get = C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID
	if not get then return false end
	for _, id in ipairs(IMMUNE_AURAS) do
		local ok, aura = pcall(get, unit, id)
		if ok and aura ~= nil and not (issecretvalue and issecretvalue(aura)) and type(aura) == "table" then
			return true
		end
	end
	return false
end

-- The colour for a cast you could kick, on enemies: "Can't be interrupted" while they have a
-- buff like Precognition, "Kick not ready" while your kick is down.
local function KickColor(bar, yes)
	local s = ns.db.cast
	if not bar.unit then return yes end
	if readable(call(UnitCanAttack, "player", bar.unit), "boolean") ~= true then return yes end
	if Immune(bar.unit) then return s.uninterruptible end
	if not s.kickCheck or kickReady ~= false then return yes end
	return s.noKick or Cast.DEFAULT_COLORS.noKick
end

-------------------------------------------------------------------------------
-- Fill texture and colour, after each time Blizzard sets its own.

local KIND = {
	uninterruptable = "uninterruptible", interrupted = "interrupted", channel = "channel",
	standard = "interruptible", applyingcrafting = "interruptible", applyingtalents = "interruptible",
}

local PaintNow
local EndKick -- below, with the layout it puts back
local function Paint(bar)
	if not bar.lensOn or bar.lensPainting then return end
	-- A live cast ends the last one's interrupted look.
	if bar.casting or bar.channeling or bar.reverseChanneling then EndKick(bar) end
	bar.lensPainting = true
	local ok, err = pcall(PaintNow, bar)
	bar.lensPainting = nil
	if not ok then ns.LogError("Cast paint", err) end
end

function PaintNow(bar)
	local s = ns.db.cast
	local path = s.texture ~= "blizzard" and ns.Style.TexturePath(s.texture) or nil
	-- Blizzard's cast art is already coloured; own colours need a plain texture under them.
	path = path or "Interface\\TargetingFrame\\UI-StatusBar"
	local colors = Colors()
	-- Interrupted or failed. In PvP the bar type is hidden, so it can't say so; this flag, set when
	-- Blizzard plays its interrupt animation, does. Without it the bar kept the colour of the cast
	-- that was kicked.
	if bar.lensKicked then
		local c = colors.interrupted
		bar:SetStatusBarTexture(path)
		bar:SetStatusBarColor(c.r, c.g, c.b)
		return
	end
	local raw = bar.barType
	local hidden = issecretvalue and issecretvalue(raw)
	local barType = not hidden and (readable(raw, "string") or "standard") or nil
	if barType then
		local kind = KIND[barType]
		if not kind then return end -- empowered casts draw their own stages
		if path then bar:SetStatusBarTexture(path) end
		local c = colors[kind]
		if kind == "interruptible" or kind == "channel" then c = KickColor(bar, c) end
		bar:SetStatusBarColor(c.r, c.g, c.b)
		return
	end
	-- Hidden bar type: the colour comes from the game's own "can't be interrupted" flag,
	-- handed straight to SetVertexColorFromBoolean, which never reads it. The flag is taken
	-- from the cast itself (UnitCastingInfo / UnitChannelInfo), so every hidden cast gets our
	-- texture and colours instead of falling back to Blizzard's art.
	local i, u = colors.interruptible, colors.uninterruptible
	-- The game said mid-cast that the cast's state changed (an interrupt immunity like
	-- Precognition started or ended). The event's own name says which, as a plain value; the
	-- cast info can still give the old state then, which left kickable casts grey to the end.
	-- Blizzard's bar goes by the event too.
	if bar.lensNotInt ~= nil and bar.unit then
		local channel = bar.channeling and true or false
		local c = bar.lensNotInt and u or KickColor(bar, channel and colors.channel or i)
		if path then bar:SetStatusBarTexture(path) end
		bar:SetStatusBarColor(c.r, c.g, c.b)
		return
	end
	local probe = bar:GetStatusBarTexture()
	if probe and probe.SetVertexColorFromBoolean and CreateColor and bar.unit then
		pcall(function()
			local notInterruptible = select(8, UnitCastingInfo(bar.unit))
			local channel = false
			if type(notInterruptible) == "nil" then
				notInterruptible = select(7, UnitChannelInfo(bar.unit))
				channel = true
			end
			if type(notInterruptible) == "nil" then return end
			local yes = KickColor(bar, channel and colors.channel or i)
			if path then bar:SetStatusBarTexture(path) end
			local fill = bar:GetStatusBarTexture()
			bar:SetStatusBarColor(1, 1, 1)
			fill:SetVertexColorFromBoolean(notInterruptible,
				CreateColor(u.r, u.g, u.b, 1), CreateColor(yes.r, yes.g, yes.b, 1))
		end)
	end
	-- Without that API Blizzard's art stays: it shows interruptible or not correctly.
end
Cast.Paint = Paint

-------------------------------------------------------------------------------
-- Sizes Blizzard sets on each layout pass; ours are put back after.

-- Blizzard anchors the bar to the top and bottom of its container when the spell name is
-- inside the bar, so the bar's own height is ignored and the container sets it. The container
-- is sized too (as BBP does): Blizzard's total (bar, plus the icon row when the name is under
-- the bar) with our bar height in place of Blizzard's.
local function BlizzBarHeight()
	return NamePlateSetupOptions and readable(NamePlateSetupOptions.castBarHeight, "number")
end

-- In PvP Blizzard's sizes in NamePlateSetupOptions come out as secret numbers (they are worked
-- out from a nameplate setting the game hides there), so nothing here may depend on reading
-- them: the container is our bar height, plus the icon row when the name sits under the bar.
local function ContainerHeight(container)
	local bar = container.castBar
	if not (bar and bar.lensHeight) then return nil end
	local opts = NamePlateSetupOptions
	if opts and readable(opts.spellNameInsideCastBar, "boolean") == false then
		local icon = readable(opts.castIconHeight, "number")
			or (bar.Icon and readable(call(bar.Icon.GetHeight, bar.Icon), "number"))
		-- Name under the bar: the bar has its own height there; without the icon row's size
		-- the container is left alone rather than squeezing the icon and name.
		if not icon then return nil end
		return bar.lensHeight + icon
	end
	return bar.lensHeight
end

local function SizeContainer(container)
	if not container or container.lensSizing then return end
	local h = ContainerHeight(container)
	if not h then return end
	container.lensSizing = true
	pcall(container.SetHeight, container, h)
	container.lensSizing = nil
end

local function KeepHeight(bar, height)
	local had = bar.lensHeight
	bar.lensHeight = (height and height > 0) and height or nil
	local container = bar:GetParent()
	if container and container.castBar ~= bar then container = nil end
	-- Back to Blizzard's height without a /reload. Blizzard's value goes straight back in, even
	-- when it is hidden (PvP); it is only read to add the icon row.
	if had and not bar.lensHeight then
		local opts = NamePlateSetupOptions
		local raw = opts and opts.castBarHeight
		if raw ~= nil then
			pcall(bar.SetHeight, bar, raw)
			if container then
				local blizz = BlizzBarHeight()
				if readable(opts.spellNameInsideCastBar, "boolean") == false then
					local icon = readable(opts.castIconHeight, "number")
					if blizz and icon then pcall(container.SetHeight, container, blizz + icon) end
				else
					pcall(container.SetHeight, container, raw)
				end
			end
		end
	end
	if not bar.lensHeightHooked then
		bar.lensHeightHooked = true
		hooksecurefunc(bar, "SetHeight", function(self)
			if self.lensHeight and not self.lensSizing then
				self.lensSizing = true
				self:SetHeight(self.lensHeight)
				self.lensSizing = nil
			end
		end)
	end
	if container and not container.lensHeightHooked then
		container.lensHeightHooked = true
		hooksecurefunc(container, "SetHeight", SizeContainer)
	end
	if bar.lensHeight then
		bar.lensSizing = true
		bar:SetHeight(bar.lensHeight)
		bar.lensSizing = nil
		SizeContainer(container)
	end
end

-- Width: Blizzard stretches the cast bar across the whole plate. With a width set, the bar
-- is centred on the plate at that width instead, re-applied after each Blizzard layout pass.
-- It is anchored the way Blizzard anchors it (to the plate, or on top of the spell icon when
-- the spell name sits under the bar), so no anchor points the other way.
local function PlaceWidth(bar)
	local w = bar.lensWidth
	if not w or bar.lensWidthPlacing then return end
	local parent = bar:GetParent()
	if not parent then return end
	bar.lensWidthPlacing = true
	pcall(function()
		local opts = NamePlateSetupOptions
		local inside = not opts or readable(opts.spellNameInsideCastBar, "boolean") ~= false
		bar:ClearAllPoints()
		if inside or not bar.Icon then
			bar:SetPoint("TOPLEFT", parent, "TOP", -w / 2, 0)
			bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOM", w / 2, 0)
		else
			bar:SetPoint("BOTTOM", bar.Icon, "TOP", 0, 0)
			bar:SetPoint("LEFT", parent, "BOTTOM", -w / 2, 0)
			bar:SetPoint("RIGHT", parent, "BOTTOM", w / 2, 0)
		end
	end)
	bar.lensWidthPlacing = nil
end

-- Blizzard's own anchors (NamePlateCastingBarMixin:ApplyStyleAndAnchoring, modern styles), put
-- back by us. Calling Blizzard's function from here would run it as Lens Plates: the values it
-- stores on the bar (classic style, hide icon when not interruptible) become tainted, and from
-- then on Blizzard's cast code errors at every cast on that plate: no spell name, no icon, and
-- the bar keeps the last cast's colour, so a cast you can't kick looked kickable.
local function BlizzardAnchors(bar, which)
	local opts = NamePlateSetupOptions
	if not opts or readable(opts.useClassicCastBar, "boolean") ~= false then return end
	local parent, icon = bar:GetParent(), bar.Icon
	if not parent then return end
	local inside = readable(opts.spellNameInsideCastBar, "boolean") == true
	if which == "bar" then
		bar:ClearAllPoints()
		if inside or not icon then
			bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
			bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
		else
			bar:SetPoint("BOTTOM", icon, "TOP", 0, 0)
			bar:SetPoint("LEFT", parent, "BOTTOMLEFT", 0, 0)
			bar:SetPoint("RIGHT", parent, "BOTTOMRIGHT", 0, 0)
		end
	else
		if icon then
			icon:ClearAllPoints()
			if inside then icon:SetPoint("LEFT", bar, "LEFT", 0, 0)
			else icon:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0) end
		end
		if bar.Text and icon then
			bar.Text:ClearAllPoints()
			bar.Text:SetPoint("LEFT", icon, "RIGHT", 2, 0)
			local justify = bar.Text.lensJustify
			if justify and bar.Text.SetJustifyH then bar.Text:SetJustifyH(justify) end
		end
	end
end
Cast.BlizzardAnchors = BlizzardAnchors

local function KeepWidth(bar, width)
	local had = bar.lensWidth
	bar.lensWidth = (width and width > 0) and width or nil
	if bar.lensWidth and not bar.lensWidthHooked then
		bar.lensWidthHooked = true
		hooksecurefunc(bar, "SetPoint", PlaceWidth)
	end
	if bar.lensWidth then
		PlaceWidth(bar)
	elseif had then
		-- Back to the full plate width.
		pcall(BlizzardAnchors, bar, "bar")
	end
end

-- Spell name, icon, target and the two highlights, each switched on the bar itself. Blizzard
-- shows and hides them as casts come and go, so a hidden piece is hidden again after.
local function HideAgain(self) if self.lensHidden then self:SetAlpha(0) end end
local function ShowPiece(region, on)
	if not region then return end
	region.lensHidden = not on or nil
	if not region.lensHideHooked then
		region.lensHideHooked = true
		hooksecurefunc(region, "Show", HideAgain)
		hooksecurefunc(region, "SetAlpha", function(self, a)
			if self.lensHidden and not self.lensHiding then
				self.lensHiding = true
				self:SetAlpha(0)
				self.lensHiding = nil
			end
		end)
	end
	region:SetAlpha(on and 1 or 0)
end

local function ShowTexts(bar, s)
	-- A kick's "Interrupted" shows even with spell names off.
	-- With the kick's icon, the name takes the words' place.
	ShowPiece(bar.Text, bar.lensKickMode ~= "icon" and (s.showName or bar.lensKickMode))
	-- Not on a kicked cast: next to "Interrupted", the spell's target would read as the kicker.
	ShowPiece(bar.CastTargetNameText, s.showTarget and not bar.lensKicked)
end

local function ShowPieces(bar, s)
	local on = s or { showName = true, showIcon = true, showTarget = true, highlightImportant = true, highlightOnMe = true }
	ShowTexts(bar, on)
	ShowPiece(bar.Icon, on.showIcon)
	ShowPiece(bar.ImportantCastIndicator, on.highlightImportant)
	ShowPiece(bar.CastTargetIndicator, on.highlightOnMe)
	-- Blizzard's small shield on every cast you can't kick: the grey bar says that already, and
	-- the only shield is ours, for Precognition. The classic cast bar's border is part of it.
	local opts = NamePlateSetupOptions
	ShowPiece(bar.BorderShield, not s or (opts and readable(opts.useClassicCastBar, "boolean") == true))
end

-- Blizzard swaps the spell icon for its shield on casts you can't kick. With that shield gone
-- the icon stays. Whether it was hidden may be a hidden value, so it is just shown again.
local function KeepIconShown(icon)
	if icon.lensShownHooked then return end
	icon.lensShownHooked = true
	hooksecurefunc(icon, "SetShown", function(self)
		local bar = self.lensBar
		if bar and bar.lensOn and ns.db.cast.showIcon and (bar.casting or bar.channeling or bar.reverseChanneling) then
			self:Show()
		end
	end)
end
Cast.ShowPieces = ShowPieces
Cast.ShowPiece = ShowPiece

local function KeepIconSize(icon, size)
	local had = icon.lensSize
	icon.lensSize = (size and size > 0) and size or nil
	-- Back to Blizzard's size (its values go straight in, hidden or not).
	if had and not icon.lensSize and NamePlateSetupOptions then
		local w, h = NamePlateSetupOptions.castIconWidth, NamePlateSetupOptions.castIconHeight
		if w ~= nil and h ~= nil then pcall(icon.SetSize, icon, w, h) end
	end
	if not icon.lensSizeHooked then
		icon.lensSizeHooked = true
		hooksecurefunc(icon, "SetSize", function(self)
			if self.lensSize and not self.lensSizing then
				self.lensSizing = true
				self:SetSize(self.lensSize, self.lensSize)
				self.lensSizing = nil
			end
		end)
	end
	if icon.lensSize then
		icon.lensSizing = true
		icon:SetSize(icon.lensSize, icon.lensSize)
		icon.lensSizing = nil
	end
end

-- Cast bar font and outline: "names" follows the Names tab's font, "blizzard" keeps the game's.
function Cast.FontPath()
	local key = ns.db.cast.font or "names"
	if key == "names" then return ns.Style.FontPath(ns.Style.FontKey()) end
	return ns.Style.FontPath(key)
end

function Cast.Flags()
	return ns.FontFlags(ns.db.cast.outline or "OUTLINE")
end

local function SetTextSize(text, size)
	if not text then return end
	if not text.lensOriginalFont then
		local f, h, fl = text:GetFont()
		text.lensOriginalFont = { f, h, fl, text.GetFontObject and text:GetFontObject() }
	end
	local original = text.lensOriginalFont
	local path = Cast.FontPath()
	local face = path or ns.Readable(original[1]) or STANDARD_TEXT_FONT
	local outline = ns.db.cast.outline or "OUTLINE"
	if (size and size > 0) or path or outline ~= "OUTLINE" then
		-- Blizzard's font: keep its family, so Russian target names still draw.
		if path or not ns.Style.SetBlizzardFont(text, original[4], Cast.Flags()) then
			text:SetFont(face, (size and size > 0) and size or ns.Readable(original[2]) or 10, Cast.Flags())
		end
		ns.KeepTextHeight(text, (size and size > 0) and size or nil)
		text.lensFont = true
	elseif text.lensFont and original[4] and text.SetFontObject then
		text:SetFontObject(original[4])
		ns.KeepTextHeight(text, nil)
		text.lensFont = nil
	elseif text.lensFont and original[1] then
		text:SetFont(original[1], original[2], original[3] or "")
		ns.KeepTextHeight(text, nil)
		text.lensFont = nil
	end
end

-------------------------------------------------------------------------------
-- Layout: spell icon outside the bar (left or right), spell name centred on the bar.
-- Blizzard places both on every layout pass; ours is put back after.

local function PlaceIcon(icon)
	local bar = icon.lensBar
	local place = bar and bar.lensIconPlace
	if not place or icon.lensPlacing then return end
	-- With the spell name under the bar, Blizzard stacks the bar on top of the icon; anchoring
	-- the icon to the bar then loops and breaks the whole plate's layout. Leave it there.
	local opts = NamePlateSetupOptions
	if opts and readable(opts.spellNameInsideCastBar, "boolean") ~= true then return end
	icon.lensPlacing = true
	pcall(function()
		icon:ClearAllPoints()
		if place == "right" then icon:SetPoint("LEFT", bar, "RIGHT", 2, 0)
		else icon:SetPoint("RIGHT", bar, "LEFT", -2, 0) end
	end)
	icon.lensPlacing = nil
end

local function PlaceText(text)
	local bar = text.lensBar
	if not bar or not bar.lensTextAlign or text.lensPlacing then return end
	text.lensPlacing = true
	pcall(function()
		text:ClearAllPoints()
		-- The kicker's name at the bar's right end leaves the left for "Interrupted".
		local align = bar.lensKickMode == "end" and "LEFT" or bar.lensTextAlign
		local icon = bar.Icon
		-- Both ends are pinned inside the bar, so a long spell name can never run past the
		-- plate: it is shrunk to fit (FitText), and cut with "..." if it still doesn't.
		local iconOnBar = icon and not bar.lensIconPlace and not icon.lensHidden
		-- Room kept for the time left at the right end, so a long name never runs under it.
		-- A centred name gives up the same room on the left, to stay centred on the bar.
		local room = bar.lensTimerRoom or 0
		-- The Precognition shield's space, open only on casts you can't kick (see ShieldGap).
		local gap = not bar.lensKicked and bar.lensGap
		if gap and bar.lensKickMode ~= "bar" then
			text:SetPoint("LEFT", gap.fill, "RIGHT", align == "LEFT" and -1 or room - 1, 0)
		elseif align == "LEFT" then
			-- Icon on the bar and shown: the name starts after it (as Blizzard's does); otherwise
			-- at the bar's left end.
			if iconOnBar then
				text:SetPoint("LEFT", icon, "RIGHT", 2, 0)
			else
				text:SetPoint("LEFT", bar, "LEFT", 3, 0)
			end
		elseif bar.lensKickMode ~= "bar" then
			text:SetPoint("LEFT", bar, "LEFT", 3 + room, 0)
		end
		if bar.lensKickMode ~= "bar" then
			text:SetPoint("RIGHT", bar, "RIGHT", -3 - room, 0)
		elseif align ~= "LEFT" then
			-- "Interrupted by Name": pinned at one point only, so the name is never cut.
			text:SetPoint("CENTER", bar, "CENTER", 0, 0)
		end
		if text.SetWordWrap then text:SetWordWrap(false) end
		if text.SetJustifyH then
			if text.lensJustify == nil and text.GetJustifyH then text.lensJustify = text:GetJustifyH() or false end
			text:SetJustifyH(align)
		end
	end)
	text.lensPlacing = nil
	Cast.FitText(text)
end

-- Shrink the spell name until it fits the bar, down to 70% of its size; past that it is cut
-- with "...". Only where the game lets us measure: a hidden spell name (secret text in some
-- PvP casts) can't be measured, and is cut to the bar instead.
local MIN_TEXT_SCALE = 0.7
function Cast.FitText(text)
	if not (text and text.SetTextScale and text.GetUnboundedStringWidth) then return end
	local bar = text.lensBar
	if not bar or not bar.lensTextAlign then
		if text.lensScaled then text:SetTextScale(1) text.lensScaled = nil end
		return
	end
	pcall(function()
		text:SetTextScale(1)
		text.lensScaled = nil
		if bar.lensKickMode == "bar" then return end -- free to run past the bar's end
		local need = readable(text:GetUnboundedStringWidth(), "number")
		-- In a match the bar's width can be hidden; then use the width we gave it, or the plate's.
		local plateWidth = ns.db.style.enabled and (ns.db.style.plateWidth or 0) > 0 and ns.db.style.plateWidth or nil
		local barWidth = readable(bar:GetWidth(), "number") or bar.lensWidth or plateWidth
		if not (need and need > 0 and barWidth and barWidth > 0) then return end
		local timerRoom = bar.lensTimerRoom or 0
		local room = barWidth - 6 - timerRoom
		local icon = bar.Icon
		if bar.lensTextAlign == "LEFT" and icon and not bar.lensIconPlace and not icon.lensHidden then
			room = room - (readable(icon:GetWidth(), "number") or 0) - 2
		elseif bar.lensTextAlign ~= "LEFT" then
			room = room - timerRoom
		end
		if room > 0 and need > room then
			text:SetTextScale(math.max(MIN_TEXT_SCALE, room / need))
			text.lensScaled = true
		end
	end)
end

-- Spell target: on the bar it shares the space with the spell name and gets cut short, so
-- by default it goes under the bar, at one end, with nothing limiting its width.
local function PlaceTarget(text)
	local bar = text.lensBar
	local place = bar and bar.lensTargetPlace
	if not place or text.lensPlacing then return end
	text.lensPlacing = true
	pcall(function()
		text:ClearAllPoints()
		if place == "left" then
			text:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
			if text.SetJustifyH then text:SetJustifyH("LEFT") end
		else
			text:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
			if text.SetJustifyH then text:SetJustifyH("RIGHT") end
		end
	end)
	text.lensPlacing = nil
end

local function SetTargetPlace(bar, place)
	local text = bar.CastTargetNameText
	if not text then return end
	local had = bar.lensTargetPlace
	bar.lensTargetPlace = (place == "left" or place == "right") and place or nil
	text.lensBar = bar
	if bar.lensTargetPlace and not text.lensTargetHooked then
		text.lensTargetHooked = true
		hooksecurefunc(text, "SetPoint", PlaceTarget)
	end
	if bar.lensTargetPlace then
		PlaceTarget(text)
	elseif had then
		-- Back on the bar, where Blizzard puts it.
		text:ClearAllPoints()
		if bar.Text then text:SetPoint("LEFT", bar.Text, "RIGHT", 2, 0) end
		text:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
	end
end

Cast.SetTargetPlaceForTest = function(...) return SetTargetPlace(...) end

-- Icon position: "left" / "right" of the bar, or "inside" where Blizzard puts it.
local function SetLayout(bar, iconPlace, align)
	local icon, text = bar.Icon, bar.Text
	local had = bar.lensIconPlace or bar.lensTextAlign
	bar.lensIconPlace = (iconPlace == "left" or iconPlace == "right") and iconPlace or nil
	-- "blizzard" (older profiles) is Left: Blizzard's own spot is the same, except with the icon
	-- outside on the right, where Blizzard's would put the name outside the bar.
	bar.lensTextAlign = align and (align == "CENTER" and "CENTER" or "LEFT") or nil
	if icon then
		icon.lensBar = bar
		if not icon.lensPlaceHooked then
			icon.lensPlaceHooked = true
			hooksecurefunc(icon, "SetPoint", PlaceIcon)
		end
		PlaceIcon(icon)
	end
	if text then
		text.lensBar = bar
		if not text.lensPlaceHooked then
			text.lensPlaceHooked = true
			hooksecurefunc(text, "SetPoint", PlaceText)
			-- A new spell name: fit it to the bar.
			hooksecurefunc(text, "SetText", function(self) if not self.lensPlacing then Cast.FitText(self) end end)
		end
		PlaceText(text)
	end
	-- Back to Blizzard's layout.
	if had and not (bar.lensIconPlace or bar.lensTextAlign) then
		pcall(BlizzardAnchors, bar, "layout")
	end
end

-------------------------------------------------------------------------------
-- Precognition shield: before the spell name, on an enemy player's cast while they have
-- Precognition. Nothing else gets it; other casts you can't kick are only coloured.
-- In a match the game hides both the buff and whether the cast can be kicked, so neither is ever
-- read here. The game draws the shield: Blizzard's aura container shows our frame while the
-- player has a buff the game marks as important, isn't a defensive, and lasts no longer than
-- Precognition's 4 seconds (a filter by spell ID is refused for buffs on enemies). A few others
-- fit that, Grounding Totem for one, so the shield is also seen through the cast's own
-- "can't be interrupted" flag, given straight to SetAlphaFromBoolean.
-- The name moves over by the same flag: it hangs off the end of a hidden bar's fill, whose value
-- the game picks.

local SHIELD_ATLAS = "ui-castingbar-shield" -- Blizzard's big cast bar shield, coloured gold
local SHIELD_COLOR = { 1, 0.8, 0.15 }
local SHIELD_ART = 20 -- drawn at this size, then scaled to the bar
local PRECOG_FILTER, PRECOG_SECONDS = "HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE", 4.5

local function DrawShield(frame)
	local tex = frame:CreateTexture(nil, "ARTWORK")
	tex:SetAllPoints(frame)
	tex:SetAtlas(SHIELD_ATLAS)
	tex:SetDesaturated(true)
	tex:SetVertexColor(SHIELD_COLOR[1], SHIELD_COLOR[2], SHIELD_COLOR[3])
	return tex
end

local function ShieldParts(bar)
	local p = bar.lensShield
	if p then return p end
	p = CreateFrame("Frame", nil, bar)
	p:SetFrameLevel((readable(call(bar.GetFrameLevel, bar), "number") or 0) + 2)
	p:SetSize(SHIELD_ART, SHIELD_ART)
	p:Hide()
	bar.lensShield = p
	return p
end

-- Blizzard's container for one bar, made once, the first time an enemy player's plate needs it.
local function PrecogContainer(p)
	if p.container ~= nil then return p.container end
	p.container = false
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, p, "CustomAuraContainerTemplate")
	if not ok or not c then return false end
	c:SetSize(1, 1)
	c:SetPoint("LEFT", p, "LEFT", 0, 0)
	if c.SetEditModePreviewEnabled then pcall(c.SetEditModePreviewEnabled, c, false) end
	local layout = { elementWidth = SHIELD_ART, elementHeight = SHIELD_ART }
	local added, err = pcall(c.AddAuraGroup, c, "precog", PRECOG_FILTER, {
		maxFrameCount = 1,
		candidateFilters = { maxDuration = PRECOG_SECONDS },
		layout = layout,
		initializeFrame = function(f)
			pcall(f.SetSize, f, SHIELD_ART, SHIELD_ART)
			DrawShield(f)
			if f.SetCancelAuraButtons then pcall(f.SetCancelAuraButtons, f, nil) end
			if f.SetMouseMotionEnabled then pcall(f.SetMouseMotionEnabled, f, false) end
			if f.SetMouseClickEnabled then pcall(f.SetMouseClickEnabled, f, false) end
		end,
	})
	if not added then
		c:Hide()
		ns.LogError("Precognition shield", err)
		return false
	end
	pcall(c.SetFlowLayoutAnchorPoint, c, "LEFT")
	p.container = c
	return c
end

-- The space for the shield: a hidden bar from where the name starts, one pixel full normally and
-- full to its end on a cast you can't kick.
local function ShieldGap(bar, size)
	local g = bar.lensGapBar
	if not g then
		g = CreateFrame("StatusBar", nil, bar)
		g:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		g.fill = g:GetStatusBarTexture()
		g.fill:SetAlpha(0)
		g:SetHeight(1)
		bar.lensGapBar = g
	end
	local width = math.floor(size + 0.5) + 3
	g:SetWidth(1 + width)
	-- From 0 to 1: the value comes from a game function that only gives out colour parts.
	g:SetMinMaxValues(0, 1)
	g.closed = 1 / (1 + width)
	g:SetValue(g.closed)
	g:ClearAllPoints()
	local icon = bar.Icon
	if icon and not bar.lensIconPlace and not icon.lensHidden then
		g:SetPoint("LEFT", icon, "RIGHT", 2, 0)
	else
		g:SetPoint("LEFT", bar, "LEFT", 3, 0)
	end
	bar.lensGap = g
	return g
end

-- True, false, the game's hidden flag, or nil when there is no cast.
local function CantKick(bar)
	if bar.lensNotInt ~= nil then return bar.lensNotInt end
	local raw = bar.barType
	if not (issecretvalue and issecretvalue(raw)) and raw == "uninterruptable" then return true end
	if not bar.unit then return nil end
	local flag = select(8, UnitCastingInfo(bar.unit))
	if type(flag) == "nil" then flag = select(7, UnitChannelInfo(bar.unit)) end
	return flag
end

local function UpdateShieldNow(bar)
	local p, g = bar.lensShield, bar.lensGap
	if not (p and g) then return end
	local flag
	if bar.lensOn and not bar.lensKicked and (bar.casting or bar.channeling or bar.reverseChanneling) then
		flag = CantKick(bar)
	end
	if type(flag) == "nil" then
		p:Hide()
		g:SetValue(g.closed)
		return
	end
	if issecretvalue and issecretvalue(flag) then
		p:SetAlphaFromBoolean(flag, 1, 0)
		g:SetValue(C_CurveUtil.EvaluateColorValueFromBoolean(flag, 1, g.closed))
	else
		p:SetAlpha(flag and 1 or 0)
		g:SetValue(flag and 1 or g.closed)
	end
	p:Show()
end

local function UpdateShield(bar)
	local ok, err = pcall(UpdateShieldNow, bar)
	if ok then return end
	if bar.lensShield then bar.lensShield:Hide() end
	ns.LogError("Precognition shield", err)
end
Cast.UpdateShield = UpdateShield

-- Size and place for the bar's height. False when this bar gets no shield.
local function PlaceShield(bar, height, on)
	if not on then
		bar.lensGap = nil
		if bar.lensShield then bar.lensShield:Hide() end
		return false
	end
	local size = math.max(8, height * 0.75)
	local p = ShieldParts(bar)
	local g = ShieldGap(bar, size)
	p:SetScale(size / SHIELD_ART)
	p:ClearAllPoints()
	p:SetPoint("LEFT", g, "LEFT", 0, 0)
	return true
end

local function SetShield(bar, unit, on)
	local height = bar.lensHeight or (NamePlateSetupOptions and readable(NamePlateSetupOptions.castBarHeight, "number")) or 12
	local c = bar.lensShield and bar.lensShield.container
	if PlaceShield(bar, height, on) then
		c = PrecogContainer(bar.lensShield)
		if c then
			pcall(c.SetUnit, c, unit)
			pcall(c.SetEnabled, c, true)
		else
			-- This game version has no such container: no space kept for a shield that can't show.
			PlaceShield(bar, height, false)
		end
	elseif c then
		pcall(c.SetEnabled, c, false)
	end
	UpdateShield(bar)
end

-- Samples (test mode and the settings page): their third cast is under Precognition.
function Cast.SampleShield(bar, height, precog)
	local on = PlaceShield(bar, height, ns.db.cast.precogShield)
	if on then
		local p = bar.lensShield
		if not p.sample then
			p.sample = CreateFrame("Frame", nil, p)
			p.sample:SetSize(SHIELD_ART, SHIELD_ART)
			p.sample:SetPoint("LEFT", p, "LEFT", 0, 0)
			DrawShield(p.sample)
		end
		p:SetShown(precog and true or false)
		bar.lensGap:SetValue(precog and 1 or bar.lensGap.closed)
	end
	if bar.Text then PlaceText(bar.Text) end
end

-------------------------------------------------------------------------------
-- A kicked cast: "Interrupted" and who did it. Blizzard's own text is "Interrupted by Name"
-- with the name in class colour; ours can show the kick's icon and the name instead, or put the
-- name under the bar or at its right end.
-- In PvP the kicker is a secret value: it is only ever handed from one game function to the
-- next (GUID to name and class, class to colour), never read or compared.

-- The kick's icon, over the spell's. The game says who interrupted but not with what, so it is
-- the usual kick of their class: a cell of our own sheet, picked by the (secret) class ID. A cell
-- with no picture leaves the spell's icon in view.
local KICK_SHEET, KICK_ROWS, KICK_COLUMNS = "Interface\\AddOns\\LensPlates\\Media\\KickIcons", 4, 4
local function KickIcon(bar, classID)
	local icon = bar.lensKickIcon
	if icon then icon:Hide() end
	if type(classID) == "nil" or not bar.Icon or not ns.db.cast.showIcon then return end
	if not icon then
		icon = bar:CreateTexture(nil, "OVERLAY", nil, 3)
		icon:SetAllPoints(bar.Icon)
		icon:SetTexture(KICK_SHEET)
		bar.lensKickIcon = icon
	end
	if pcall(icon.SetSpriteSheetCell, icon, classID, KICK_ROWS, KICK_COLUMNS) then icon:Show() end
end

local function KickerText(bar)
	local name = bar.lensKicker
	if not name then
		name = bar:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlateCastBar")
		if name.SetDrawLayer then name:SetDrawLayer("OVERLAY", 4) end
		if name.SetWordWrap then name:SetWordWrap(false) end
		bar.lensKicker = name
	end
	local target = bar.CastTargetNameText
	local size = ns.db.cast.textSize or 0
	if size <= 0 and target then size = readable(select(2, target:GetFont()), "number") or 0 end
	SetTextSize(name, size > 0 and size or 10)
	name:ClearAllPoints()
	if bar.lensKickMode == "icon" then
		name:SetPoint("CENTER", bar, "CENTER", 0, 0) -- one point: never cut short
	elseif bar.lensKickMode == "end" then
		name:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
	elseif ns.db.cast.targetPlace == "left" then
		name:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
	else
		name:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
	end
	return name
end

-- name and color may be secret. color: a table with r, g, b, or nil for white.
function Cast.ShowKick(bar, name, color, classID)
	local mode = ns.db.cast.whoKicked or "icon"
	bar.lensKicked = true
	bar.lensKickMode = mode
	if bar.Text then
		-- "bar" keeps the text Blizzard has just written.
		if mode ~= "bar" then bar.Text:SetText(INTERRUPTED or "Interrupted") end
		PlaceText(bar.Text)
	end
	if mode == "icon" then KickIcon(bar, classID) end
	if mode == "icon" or mode == "under" or mode == "end" then
		local text = KickerText(bar)
		text:SetText(name)
		if color then text:SetTextColor(color.r, color.g, color.b) else text:SetTextColor(1, 1, 1) end
		text:Show()
	end
	ShowTexts(bar, ns.db.cast)
end

-- After Blizzard has handled the event that ended the cast. No kicker (moved, line of sight,
-- failed): Blizzard's own words stay as they are.
local function ShowKicker(bar, guid)
	if type(guid) == "nil" then return ShowTexts(bar, ns.db.cast) end
	local name = UnitNameFromGUID and call(UnitNameFromGUID, guid)
	if type(name) == "nil" then return ShowTexts(bar, ns.db.cast) end
	local color, classID
	pcall(function()
		local _, class, id = UnitClassFromGUID(guid)
		classID = id
		if type(class) ~= "nil" then color = C_ClassColor.GetClassColor(class) end
	end)
	Cast.ShowKick(bar, name, color, classID)
end

function EndKick(bar)
	if not bar.lensKicked and not bar.lensKickMode then return end
	local mode = bar.lensKickMode
	bar.lensKicked, bar.lensKickMode, bar.lensKickNew = nil, nil, nil
	pcall(function()
		if bar.lensKicker then bar.lensKicker:Hide() end
		if bar.lensKickIcon then bar.lensKickIcon:Hide() end
		if mode and bar.Text then PlaceText(bar.Text) end
		ShowTexts(bar, ns.db.cast)
	end)
end
Cast.EndKick = EndKick
Cast.PlaceText = PlaceText

-------------------------------------------------------------------------------
-- Edge marker: Blizzard's pip at the moving end of the bar, stretched to the bar's full height
-- (as BBP does), optionally with a soft glow behind it. Blizzard moves the pip as the cast runs
-- and sizes it on each layout pass; our size is put back after.

local GLOW = "Interface\\CastingBar\\UI-CastingBar-Spark" -- Blizzard's classic spark, a soft glow

local function SparkHeight(bar)
	return bar.lensHeight or (NamePlateSetupOptions and readable(NamePlateSetupOptions.castBarHeight, "number")) or 12
end

local function SizeSpark(spark)
	local bar = spark.lensBar
	if not bar or not bar.lensSpark or spark.lensSizing then return end
	spark.lensSizing = true
	local h = SparkHeight(bar)
	pcall(spark.SetSize, spark, 4, h)
	if bar.lensGlow then bar.lensGlow:SetSize(28, h * 2.2) end
	spark.lensSizing = nil
end

local function SyncGlow(spark)
	local bar = spark.lensBar
	local glow = bar and bar.lensGlow
	if not glow then return end
	glow:SetShown(bar.lensSpark == "glow" and readable(call(spark.IsShown, spark), "boolean") == true)
end

local function SetSpark(bar, mode)
	local spark = bar.Spark
	if not spark then return end
	local had = bar.lensSpark
	bar.lensSpark = (mode == "pip" or mode == "glow") and mode or nil
	spark.lensBar = bar
	if bar.lensSpark and not spark.lensSparkHooked then
		spark.lensSparkHooked = true
		hooksecurefunc(spark, "SetSize", SizeSpark)
		hooksecurefunc(spark, "SetHeight", SizeSpark)
		hooksecurefunc(spark, "Show", SyncGlow)
		hooksecurefunc(spark, "Hide", SyncGlow)
		hooksecurefunc(spark, "SetShown", SyncGlow)
	end
	if bar.lensSpark == "glow" and not bar.lensGlow then
		local glow = bar:CreateTexture(nil, "OVERLAY")
		glow:SetTexture(GLOW)
		glow:SetBlendMode("ADD")
		glow:SetPoint("CENTER", spark, "CENTER", 0, 0)
		bar.lensGlow = glow
	end
	if bar.lensSpark then
		SizeSpark(spark)
	elseif had then
		-- Blizzard's size: 4 wide, the bar's height plus a little.
		local h = (NamePlateSetupOptions and readable(NamePlateSetupOptions.castBarHeight, "number")) or 8
		pcall(spark.SetSize, spark, 4, h + (CAST_BAR_SPARK_EXTRA_HEIGHT or 4))
	end
	SyncGlow(spark)
end
Cast.SetSpark = SetSpark

-------------------------------------------------------------------------------
-- Time left. Blizzard keeps the cast's elapsed time and length as plain numbers on the bar.

local function UpdateTimer(bar)
	local timer = bar.lensTimer
	if not timer or not timer:IsShown() then return end
	local value, max = readable(bar.value, "number"), readable(bar.maxValue, "number")
	local left
	if value and max then
		if bar.casting or bar.reverseChanneling then left = max - value
		elseif bar.channeling then left = value end
	end
	-- Written only when the number shown changes (tenths of a second), not on every frame.
	local tenths = (left and left > 0) and math.floor(left * 10 + 0.5) or -1
	if tenths == timer.lensTenths then return end
	timer.lensTenths = tenths
	if tenths >= 0 then
		timer:SetText(string.format("%.1f", tenths / 10))
	else
		timer:SetText("")
	end
end

local function SetTimer(bar, on, size)
	if on and not bar.lensTimer then
		bar.lensTimer = bar:CreateFontString(nil, "OVERLAY")
		bar.lensTimer:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
		bar.lensTimer:SetJustifyH("RIGHT")
		bar:HookScript("OnUpdate", UpdateTimer)
	end
	local timer = bar.lensTimer
	if not timer then return end
	if on then
		local face = Cast.FontPath() or STANDARD_TEXT_FONT
		timer:SetFont(face, size or 10, Cast.Flags())
		timer.lensTenths = nil
		timer:Show()
	else
		timer:Hide()
	end
end

-------------------------------------------------------------------------------
-- Kick timing, on enemy casts: a line on the bar where your kick comes off cooldown, and your
-- kick's icon beside the bar with its cooldown. No line on the bar: your kick won't be back
-- before the cast ends.
-- The line is placed by the game, as Plater does it. A hidden bar of ours covers the cast bar
-- and runs from the cast's start to its end (plain numbers Blizzard keeps on the bar); its value
-- is the moment your kick is back, which in a match is a hidden number that a bar takes without
-- anyone reading it. The line sits just past the end of that bar's fill. When your kick is back
-- only after the cast, the fill is full and the line falls just outside the cast bar, where a
-- clip frame the size of the bar hides it. Nothing here measures a plate region.

local WHITE = "Interface\\Buttons\\WHITE8X8"

local function TimingWanted(s) return s.kickLine or (s.kickIcon or "off") ~= "off" end

local function TimingParts(bar)
	local t = bar.lensKT
	if t then return t end
	t = {}
	local level = (readable(call(bar.GetFrameLevel, bar), "number") or 0)
	local clip = CreateFrame("Frame", nil, bar)
	clip:SetAllPoints(bar)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(level + 2)
	local ready = CreateFrame("StatusBar", nil, clip)
	ready:SetAllPoints(clip)
	ready:SetStatusBarTexture(WHITE)
	ready:GetStatusBarTexture():SetAlpha(0)
	-- A 2px line with a dark pixel either side, so it shows on any bar colour.
	t.line = ready:CreateTexture(nil, "OVERLAY", nil, 2)
	t.line:SetTexture(WHITE)
	t.edgeA = ready:CreateTexture(nil, "OVERLAY", nil, 1)
	t.edgeB = ready:CreateTexture(nil, "OVERLAY", nil, 1)
	for _, e in ipairs({ t.edgeA, t.edgeB }) do e:SetColorTexture(0, 0, 0, 0.9) end
	t.clip, t.ready = clip, ready

	local icon = CreateFrame("Frame", nil, bar)
	icon:SetFrameLevel(level + 3)
	icon.border = icon:CreateTexture(nil, "BACKGROUND")
	icon.border:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
	icon.border:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
	icon.border:SetColorTexture(0, 0, 0, 1)
	icon.tex = icon:CreateTexture(nil, "ARTWORK")
	icon.tex:SetAllPoints()
	icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon.cd = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
	icon.cd:SetAllPoints()
	icon.cd:SetDrawEdge(false)
	icon.cd:SetDrawBling(false)
	if icon.cd.SetHideCountdownNumbers then icon.cd:SetHideCountdownNumbers(false) end
	if icon.cd.EnableMouse then icon.cd:EnableMouse(false) end
	icon:Hide()
	t.icon = icon
	bar.lensKT = t
	return t
end

-- Which way the line faces: casts fill to the right, channels drain to the left.
local function AnchorLine(t, drain)
	if t.drain == drain then return end
	t.drain = drain
	local fill = t.ready:GetStatusBarTexture()
	t.ready:SetReverseFill(drain and true or false)
	local from, to, dir = "RIGHT", "LEFT", 1 -- line to the right of the fill's right end
	if not drain then from, to = "LEFT", "RIGHT" else dir = -1 end
	for i, part in ipairs({ t.edgeA, t.line, t.edgeB }) do
		local x = ({ 0, 1, 3 })[i] * dir
		part:ClearAllPoints()
		part:SetPoint("TOP" .. from, fill, "TOP" .. to, x, 0)
		part:SetPoint("BOTTOM" .. from, fill, "BOTTOM" .. to, x, 0)
		part:SetWidth(i == 2 and 2 or 1)
	end
end

local function LineColor(t)
	local c = ns.db.cast.kickLineColor or { r = 1, g = 0.95, b = 0.7 }
	t.line:SetVertexColor(c.r, c.g, c.b, 1)
end

-- Places the line for a running cast. False when it can't be placed or, with plain numbers,
-- when your kick won't be back before the cast ends.
local function PlaceLine(bar, t)
	local value, max = readable(bar.value, "number"), readable(bar.maxValue, "number")
	if not (value and max and max > 0) then return false end
	local drain = (bar.channeling and not bar.reverseChanneling) and true or false
	local now = GetTime()
	local first, last
	if drain then last = now + value first = last - max else first = now - value last = first + max end
	AnchorLine(t, drain)
	LineColor(t)
	t.ready:SetMinMaxValues(first, last)
	if kickStart then
		local back = kickStart + kickLength
		if back >= last then return false end
		t.ready:SetValue(back)
		return true
	end
	if not (kickDur and kickDur.GetEndTime) then return false end
	return (pcall(function() t.ready:SetValue(kickDur:GetEndTime()) end))
end

local function IconHeight(bar)
	return bar.lensKTHeight or bar.lensHeight
		or (NamePlateSetupOptions and readable(NamePlateSetupOptions.castBarHeight, "number")) or 12
end

-- Beside the bar; next to the spell icon when that is outside the bar on the same side.
local function PlaceKickIcon(bar, t)
	local s = ns.db.cast
	local icon = t.icon
	local size = (s.kickIconSize or 0) > 0 and s.kickIconSize or IconHeight(bar)
	icon:SetSize(size, size)
	local side = s.kickIconPlace == "left" and "left" or "right"
	local opts = NamePlateSetupOptions
	local outside = bar.Icon and s.showIcon and bar.lensIconPlace == side
		and (not opts or readable(opts.spellNameInsideCastBar, "boolean") == true)
	local to = outside and bar.Icon or bar
	icon:ClearAllPoints()
	if side == "left" then icon:SetPoint("RIGHT", to, "LEFT", -3, 0)
	else icon:SetPoint("LEFT", to, "RIGHT", 3, 0) end
	local text = icon.cd.GetCountdownFontString and icon.cd:GetCountdownFontString()
	if text then
		pcall(text.SetFont, text, Cast.FontPath() or STANDARD_TEXT_FONT, math.max(8, math.floor(size * 0.55)), "OUTLINE")
	end
end

local function KickTexture()
	local tex = kick and C_Spell and C_Spell.GetSpellTexture and call(C_Spell.GetSpellTexture, kick)
	return tex or 132219 -- Kick
end

-- Hidden on casts that can't be kicked. The flag may be hidden: it then goes straight to
-- SetAlphaFromBoolean, which never reads it.
local function KickableAlpha(bar, t)
	local n = bar.lensNotInt
	if n == nil then
		local raw = bar.barType
		if not (issecretvalue and issecretvalue(raw)) and type(raw) == "string" then
			n = raw == "uninterruptable"
		end
	end
	if n ~= nil then
		t.clip:SetAlpha(n and 0 or 1)
		t.icon:SetAlpha(n and 0 or 1)
		return
	end
	local ok = pcall(function()
		local flag = select(8, UnitCastingInfo(bar.unit))
		if type(flag) == "nil" then flag = select(7, UnitChannelInfo(bar.unit)) end
		if type(flag) == "nil" then error("no cast") end
		t.clip:SetAlphaFromBoolean(flag, 0, 1)
		t.icon:SetAlphaFromBoolean(flag, 0, 1)
	end)
	if not ok then t.clip:SetAlpha(1) t.icon:SetAlpha(1) end
end

local function UpdateTimingNow(bar)
	local s = ns.db.cast
	local t = bar.lensKT
	local on = bar.lensOn and s.enabled and TimingWanted(s) and kick and bar.unit and not bar.lensKicked
		and (bar.casting or bar.channeling or bar.reverseChanneling)
		and readable(call(UnitCanAttack, "player", bar.unit), "boolean") == true
	if not on then
		if t then t.clip:Hide() t.icon:Hide() end
		return
	end
	t = TimingParts(bar)
	local down = kickReady == false
	local line = s.kickLine and down and PlaceLine(bar, t)
	t.clip:SetShown(line and true or false)
	local mode = s.kickIcon or "off"
	if mode == "always" or (mode == "cooldown" and down) then
		PlaceKickIcon(bar, t)
		t.icon.tex:SetTexture(KickTexture())
		if down and kickStart then
			t.icon.cd:SetCooldown(kickStart, kickLength)
		elseif down and kickDur and t.icon.cd.SetCooldownFromDurationObject then
			pcall(t.icon.cd.SetCooldownFromDurationObject, t.icon.cd, kickDur)
		else
			t.icon.cd:Clear()
		end
		t.icon:Show()
	else
		t.icon:Hide()
	end
	KickableAlpha(bar, t)
end

local function UpdateTiming(bar)
	if not (ns.db and bar) then return end
	local ok, err = pcall(UpdateTimingNow, bar)
	if not ok then ns.LogError("Kick timing", err) end
end
Cast.UpdateTiming = UpdateTiming

-- Your kick went on or came off cooldown, or its cooldown changed.
function Cast.KickChanged()
	for _, plate in pairs(ns.plates or {}) do
		local bar = CastBar(plate)
		if bar and (bar.lensKT or (bar.lensOn and (bar.casting or bar.channeling or bar.reverseChanneling))) then
			UpdateTiming(bar)
		end
	end
end

-- Samples (test mode and the settings page): your kick is back 70% of the way through the
-- cast, so the line and the icon's cooldown can be seen without anyone casting.
local SAMPLE_BACK = 0.7
function Cast.SampleTiming(bar, t, length, kicked, height)
	local s = ns.db.cast
	local parts = bar.lensKT
	if not TimingWanted(s) or kicked then
		if parts then parts.clip:Hide() parts.icon:Hide() end
		bar.lensKTLast = nil
		return
	end
	parts = TimingParts(bar)
	bar.lensKTHeight = height
	local back = length * SAMPLE_BACK
	local down = t < back
	if s.kickLine and down then
		AnchorLine(parts, false)
		LineColor(parts)
		parts.ready:SetMinMaxValues(0, length)
		parts.ready:SetValue(back)
		parts.clip:Show()
	else
		parts.clip:Hide()
	end
	local mode = s.kickIcon or "off"
	if mode == "always" or (mode == "cooldown" and down) then
		PlaceKickIcon(bar, parts)
		parts.icon.tex:SetTexture(KickTexture())
		-- A new run of the sample cast starts the cooldown again.
		if not bar.lensKTLast or t < bar.lensKTLast then parts.icon.cd:SetCooldown(GetTime() - t, back) end
		parts.icon:Show()
	else
		parts.icon:Hide()
	end
	bar.lensKTLast = t
end

-------------------------------------------------------------------------------
-- Test mode: a sample cast on your target's plate, drawn with the settings above, so the
-- cast bar can be tuned without anyone casting. Blizzard's bar takes over when a real cast starts.

local SAMPLE_LENGTH = 2.5

-- Samples (here and on the settings page) run one cast to the end, then one that gets kicked
-- by you, then (with the shield on) one under Precognition. Returns the cast's time, whether it
-- is showing as kicked, and whether it is the Precognition one.
local KICKED_AT, KICKED_HOLD = 0.7, 1.5
function Cast.SampleStep(bar, elapsed, length)
	local kickedCast = length * KICKED_AT + KICKED_HOLD
	local shield = ns.db.cast.precogShield and true or false
	local t = ((bar.t or 0) + elapsed) % (length + kickedCast + (shield and length or 0))
	bar.t = t
	if t < length then return t, false, false end
	t = t - length
	if t < length * KICKED_AT then return t, false, false end
	if t < kickedCast then return length, true, false end
	return t - kickedCast, false, true
end

-- Starts or ends a sample's kicked look, when it changes. spell: its spell name.
function Cast.SampleKick(bar, kicked, spell)
	if kicked == (bar.lensKicked or false) then return false end
	if kicked then
		local name = readable(call(UnitName, "player"), "string") or ""
		local _, class, classID = call(UnitClass, "player")
		class = readable(class, "string")
		local color = class and RAID_CLASS_COLORS[class]
		if ns.db.cast.whoKicked == "bar" then
			bar.Text:SetText((SPELL_INTERRUPTED_BY or "Interrupted by %s"):format(
				color and color.WrapTextInColorCode and color:WrapTextInColorCode(name) or name))
		end
		Cast.ShowKick(bar, name, color, classID)
	else
		bar.Text:SetText(spell)
		EndKick(bar)
	end
	return true
end

local function SampleTick(sample, elapsed)
	local t, kicked, precog = Cast.SampleStep(sample, elapsed, SAMPLE_LENGTH)
	if precog ~= (sample.lensPrecog or false) then
		sample.lensPrecog = precog
		sample.barType = precog and "uninterruptable" or "standard"
		Cast.SampleShield(sample, sample.lensKTHeight, precog)
		Paint(sample)
	end
	if Cast.SampleKick(sample, kicked, ns.L["Shadow Bolt"]) then
		Paint(sample)
		sample.spark:SetShown(not kicked)
		sample.glow:SetShown(not kicked and ns.db.cast.spark == "glow")
		sample.timer:SetShown(not kicked and ns.db.cast.timer and true or false)
	end
	sample:SetValue(t)
	Cast.SampleTiming(sample, t, SAMPLE_LENGTH, kicked or precog, sample.lensKTHeight)
	if sample.spark:IsShown() then
		sample.spark:ClearAllPoints()
		sample.spark:SetPoint("CENTER", sample, "LEFT", (sample:GetWidth() or 0) * t / SAMPLE_LENGTH, 0)
	end
	if sample.timer:IsShown() then sample.timer:SetText(string.format("%.1f", SAMPLE_LENGTH - t)) end
	local real = sample.realBar
	sample:SetAlpha((real and readable(call(real.IsShown, real), "boolean") == true) and 0 or 1)
end

local function DrawSample(plate, bar, on)
	local uf = plate.UnitFrame
	local sample = uf.lensCastSample
	if not on then
		if sample then sample:Hide() end
		return
	end
	local anchor = uf.HealthBarsContainer or ns.HealthBar(plate)
	if not anchor then return end
	local s = ns.db.cast
	if not sample then
		sample = CreateFrame("StatusBar", nil, uf)
		sample:SetMinMaxValues(0, SAMPLE_LENGTH)
		sample.bg = sample:CreateTexture(nil, "BACKGROUND")
		sample.bg:SetAllPoints()
		sample.bg:SetColorTexture(0, 0, 0, 0.6)
		sample.icon = sample:CreateTexture(nil, "OVERLAY", nil, 2) -- above the fill, as Blizzard's icon is
		sample.icon:SetTexture(136197) -- Shadow Bolt
		sample.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		sample.text = sample:CreateFontString(nil, "OVERLAY")
		sample.timer = sample:CreateFontString(nil, "OVERLAY")
		sample.glow = sample:CreateTexture(nil, "OVERLAY")
		sample.glow:SetTexture(GLOW)
		sample.glow:SetBlendMode("ADD")
		sample.spark = sample:CreateTexture(nil, "OVERLAY", nil, 1)
		sample.spark:SetAtlas("ui-castingbar-pip")
		sample.glow:SetPoint("CENTER", sample.spark, "CENTER", 0, 0)
		sample:SetScript("OnUpdate", SampleTick)
		uf.lensCastSample = sample
	end
	sample.realBar = bar
	EndKick(sample) -- drawn afresh as a running cast; the next tick puts a kick back
	sample:SetFrameLevel((anchor:GetFrameLevel() or 0) + 3)
	-- Use the same resolved dimensions as the live bar. An idle Blizzard
	-- cast container can be collapsed, so retain the health-bar anchor.
	local height = bar.lensHeight
		or (NamePlateSetupOptions and readable(NamePlateSetupOptions.castBarHeight, "number")) or 10
	local width = bar.lensWidth
	sample:ClearAllPoints()
	if width then
		sample:SetPoint("TOPLEFT", anchor, "BOTTOM", -width / 2, -3)
		sample:SetPoint("TOPRIGHT", anchor, "BOTTOM", width / 2, -3)
	else
		sample:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
		sample:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -3)
	end
	sample:SetHeight(height)
	sample.lensKTHeight, sample.lensKTLast = height, nil
	-- Run the same fill painter on an independent, non-secret sample.
	-- Never simulate a cast by changing Blizzard's protected bar state.
	sample.lensOn, sample.barType = true, "standard"
	Paint(sample)
	local iconSize = (s.iconSize or 0) > 0 and s.iconSize or bar.lensHeight
		or (bar.Icon and readable(call(bar.Icon.GetWidth, bar.Icon), "number")) or height
	if iconSize <= 0 then iconSize = height end
	sample.icon:SetSize(iconSize, iconSize)
	sample.icon:ClearAllPoints()
	sample.icon:SetPoint("LEFT", sample, "LEFT", 0, 0)
	sample.text:ClearAllPoints()
	sample.text:SetPoint("LEFT", sample.icon, "RIGHT", 2, 0)
	-- Share the live helpers for the same alignment and icon placement.
	sample.Icon, sample.Text = sample.icon, sample.text
	sample.lensIconPlace = (s.iconPlace == "left" or s.iconPlace == "right") and s.iconPlace or nil
	sample.lensTextAlign = s.textAlign == "CENTER" and "CENTER" or "LEFT"
	sample.icon.lensBar, sample.text.lensBar = sample, sample
	sample.icon.lensHidden = not s.showIcon or nil
	sample.lensTimerRoom = Cast.TimerRoom()
	sample.lensPrecog = nil -- the next tick puts a Precognition cast back
	PlaceIcon(sample.icon)
	Cast.SampleShield(sample, height, false)
	local function CopyFont(dest, source, fallback)
		local face, size, flags
		if source then face, size, flags = call(source.GetFont, source) end
		dest:SetFont(Cast.FontPath() or readable(face, "string") or STANDARD_TEXT_FONT,
			readable(size, "number") or fallback, Cast.Flags())
	end
	CopyFont(sample.text, bar.Text, (s.textSize or 0) > 0 and s.textSize or 10)
	sample.text:SetText(ns.L["Shadow Bolt"])
	ShowPiece(sample.text, s.showName) -- by alpha, as on the live bar: a kick shows it again
	sample.icon:SetShown(s.showIcon and true or false)
	CopyFont(sample.timer, bar.lensTimer, Cast.TimerSize())
	sample.timer:ClearAllPoints()
	sample.timer:SetPoint("RIGHT", sample, "RIGHT", -3, 0)
	sample.timer:SetJustifyH("RIGHT")
	sample.timer:SetShown(s.timer and true or false)
	if not sample.target then sample.target = sample:CreateFontString(nil, "OVERLAY") end
	sample.CastTargetNameText = sample.target
	CopyFont(sample.target, bar.CastTargetNameText, (s.textSize or 0) > 0 and s.textSize or 10)
	sample.target:SetText(ns.L["Target"])
	sample.target:ClearAllPoints()
	sample.target:SetPoint("LEFT", sample.text, "RIGHT", 2, 0)
	sample.target:SetPoint("RIGHT", sample, "RIGHT", -4, 0)
	sample.lensTargetPlace = (s.targetPlace == "left" or s.targetPlace == "right") and s.targetPlace or nil
	sample.target.lensBar = sample
	PlaceTarget(sample.target)
	ShowPiece(sample.target, s.showTarget)
	sample.spark:SetSize(4, (s.spark == "pip" or s.spark == "glow") and height
		or height + (CAST_BAR_SPARK_EXTRA_HEIGHT or 4))
	sample.spark:Show()
	sample.glow:SetSize(28, height * 2.2)
	sample.glow:SetShown(s.spark == "glow")
	-- Hide immediately when a live cast is present, not just on the next tick.
	sample:SetAlpha(readable(call(bar.IsShown, bar), "boolean") == true and 0 or 1)
	sample:Show()
end

-------------------------------------------------------------------------------

function Cast.Apply(plate, unit, info)
	local s = ns.db.cast
	local uf = plate.UnitFrame
	local bar = CastBar(plate)
	if not (bar and uf) then return end
	if not s.enabled then
		Cast.Clear(plate)
		return
	end

	-- Shown on this side?
	local show = (info.isEnemy and s.enemy) or (not info.isEnemy and s.friendly) or ns.testMode
	uf.CastBarsContainer:SetAlpha(show and 1 or 0)
	uf.lensCastHidden = not show or nil

	local height, width = s.height, s.width
	local ok, err = pcall(KeepHeight, bar, height)
	if not ok then ns.LogError("Cast height", err) end
	ok, err = pcall(KeepWidth, bar, width)
	if not ok then ns.LogError("Cast width", err) end
	-- Icon size 0 = as tall as the bar when the bar has its own height (Blizzard's icon is
	-- sized for Blizzard's bar), otherwise Blizzard's.
	local iconSize = (s.iconSize or 0) > 0 and s.iconSize or ((height or 0) > 0 and height) or 0
	if bar.Icon then pcall(KeepIconSize, bar.Icon, iconSize) end
	pcall(ShowPieces, bar, s)
	pcall(SetTextSize, bar.Text, s.textSize)
	pcall(SetTextSize, bar.CastTargetNameText, s.textSize)
	pcall(SetTimer, bar, s.timer, Cast.TimerSize())
	bar.lensTimerRoom = Cast.TimerRoom()
	bar.lensOn = true
	pcall(SetLayout, bar, s.iconPlace, s.textAlign)
	if bar.Icon then KeepIconShown(bar.Icon) end
	ok, err = pcall(SetShield, bar, unit, s.precogShield and info.isEnemy and info.isPlayer and not ns.testMode)
	if not ok then ns.LogError("Precognition shield", err) end
	if bar.Text then PlaceText(bar.Text) end
	pcall(SetTargetPlace, bar, s.targetPlace)
	pcall(SetSpark, bar, s.spark)

	if not bar.lensPaintHooked and bar.UpdateBarFillTexture then
		bar.lensPaintHooked = true
		hooksecurefunc(bar, "UpdateBarFillTexture", Paint)
		-- Blizzard also swaps the fill art outside UpdateBarFillTexture (cast start, the
		-- interruptible flag changing), which put its own art back until something else
		-- repainted, so one cast changed colour halfway through. Paint again after any swap.
		hooksecurefunc(bar, "SetStatusBarTexture", function(self)
			if self.casting or self.channeling then Paint(self) end
		end)
		-- As BBP does: after Blizzard handles each of the bar's own events (cast start, the
		-- interruptible flag changing, delays), paint straight away, in the same frame, so the
		-- wrong colour never shows even for a moment.
		-- A plate handed to another unit starts with no remembered state (Blizzard calls its
		-- own OnEvent directly then, so the hook below doesn't see it).
		if bar.SetUnit then
			hooksecurefunc(bar, "SetUnit", function(self)
				self.lensNotInt = nil
				EndKick(self)
				if self.lensOn and (self.casting or self.channeling) then Paint(self) end
				UpdateTiming(self)
				UpdateShield(self)
			end)
		end
		if bar.PlayInterruptAnims then
			hooksecurefunc(bar, "PlayInterruptAnims", function(self)
				self.lensKicked, self.lensKickNew = true, true
				Paint(self)
				UpdateTiming(self)
				UpdateShield(self)
			end)
		end
		bar:HookScript("OnEvent", function(self, event, _, _, _, by, empoweredBy)
			if self.IsForbidden and self:IsForbidden() then return end
			-- This event ended the cast early; it also says who did it, if anyone.
			if self.lensKickNew then
				self.lensKickNew = nil
				if self.lensOn then
					if event == "UNIT_SPELLCAST_EMPOWER_STOP" then by = empoweredBy
					elseif event == "UNIT_SPELLCAST_FAILED" then by = nil end
					local okk, e = pcall(ShowKicker, self, by)
					if not okk then ns.LogError("Cast interrupted by", e) end
				end
			end
			-- Remember a mid-cast change of the interruptible state for this cast only.
			if event == "UNIT_SPELLCAST_INTERRUPTIBLE" then
				self.lensNotInt = false
			elseif event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
				self.lensNotInt = true
			elseif type(event) == "string" and (event:find("_START", 1, true) or event:find("_STOP", 1, true)
				or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED"
				or event == "PLAYER_ENTERING_WORLD") then
				self.lensNotInt = nil
			end
			if self.casting or self.channeling then Paint(self) end
			UpdateTiming(self)
			UpdateShield(self)
		end)
	end
	if bar.casting or bar.channeling then Paint(bar) end
	UpdateTiming(bar)
	-- Not on the Totems page, where the target stands in for a totem.
	local wantSample = ns.testMode and show and not info.testTotem and ns.Target and ns.Target.Is(unit, "target")
	ok, err = pcall(DrawSample, plate, bar, wantSample)
	if not ok then ns.LogError("Cast sample", err) end
end

function Cast.Clear(plate)
	local uf = plate.UnitFrame
	local bar = CastBar(plate)
	if not (bar and uf) then return end
	if uf.lensCastHidden then
		uf.CastBarsContainer:SetAlpha(1)
		uf.lensCastHidden = nil
	end
	bar.lensOn = nil
	pcall(SetShield, bar, nil, false)
	EndKick(bar)
	UpdateTiming(bar)
	if uf.lensCastSample then uf.lensCastSample:Hide() end
	pcall(KeepHeight, bar, 0)
	if bar.lensWidth then pcall(KeepWidth, bar, 0) end
	pcall(ShowPieces, bar, nil)
	if bar.Icon and bar.Icon.lensSize then pcall(KeepIconSize, bar.Icon, 0) end
	pcall(SetTimer, bar, false)
	bar.lensTimerRoom = nil
	pcall(SetLayout, bar, false, nil)
	pcall(SetTargetPlace, bar, nil)
	pcall(SetSpark, bar, nil)
	for _, text in ipairs({ bar.Text, bar.CastTargetNameText }) do
		if text and text.lensFont and text.lensOriginalFont and text.lensOriginalFont[1] then
			local o = text.lensOriginalFont
			if o[4] and text.SetFontObject then text:SetFontObject(o[4]) else text:SetFont(o[1], o[2], o[3] or "") end
			ns.KeepTextHeight(text, nil)
			text.lensFont = nil
		end
	end
end

-------------------------------------------------------------------------------
-- Blizzard's cast bar display switches (one account-wide bitfield setting). The values
-- before Lens Plates changed them are kept and put back when the tab is switched off.

local BITS = {
	showName = "SpellName", showIcon = "SpellIcon", showTarget = "SpellTarget",
	highlightImportant = "HighlightImportantCasts", highlightOnMe = "HighlightWhenCastTarget",
}
local FALLBACK_INDEX = { SpellName = 1, SpellIcon = 2, SpellTarget = 3, HighlightImportantCasts = 4, HighlightWhenCastTarget = 5 }
local CVAR = "nameplateCastBarDisplay"

-- Writing this setting makes Blizzard re-lay every cast bar from inside our code and leaves
-- its cached copy tainted, which breaks every cast bar until /reload. So it goes through
-- ns.SetCVarBit, which only writes at logout or /reload. Turning a piece off or on in the
-- meantime is done on the bar itself (ShowPieces).
function Cast.UpdateCVars()
	if InCombatLockdown() or not (C_CVar and C_CVar.SetCVarBitfield and C_CVar.GetCVarBitfield) then return end
	local db, s = ns.state, ns.db.cast
	db.savedBits = db.savedBits or {}
	local enum = Enum and Enum.NamePlateCastBarDisplay
	for _, enumKey in pairs(BITS) do
		local index = (enum and enum[enumKey]) or FALLBACK_INDEX[enumKey]
		local saveKey = CVAR .. "." .. index
		if s.enabled then
			if db.savedBits[saveKey] == nil then
				db.savedBits[saveKey] = readable(call(C_CVar.GetCVarBitfield, CVAR, index), "boolean") or false
			end
			ns.SetCVarBit(CVAR, index, true)
		elseif db.savedBits[saveKey] ~= nil then
			ns.SetCVarBit(CVAR, index, db.savedBits[saveKey])
			if ns.pendingCVars[saveKey] == nil then db.savedBits[saveKey] = nil end
		end
	end
end

-- /lensplates cast: the cast bar sizes on your target's plate (or any plate), as the game reports
-- them, to see what keeps a bar from taking its height.
function Cast.Diagnose()
	local function show(v)
		if v == nil then return "nil" end
		if issecretvalue and issecretvalue(v) then return "hidden" end
		if type(v) == "number" then return string.format("%.1f", v) end
		return tostring(v)
	end
	local opts = NamePlateSetupOptions or {}
	ns.Print("cast: setting height " .. show(ns.db.cast.height) .. ", Blizzard bar height " .. show(opts.castBarHeight)
		.. ", icon " .. show(opts.castIconHeight) .. ", name inside bar " .. show(opts.spellNameInsideCastBar)
		.. ", classic " .. show(opts.useClassicCastBar))
	local found
	for unit, plate in pairs(ns.plates or {}) do
		local isTarget = readable(call(UnitIsUnit, unit, "target"), "boolean")
		if isTarget or not found then
			local bar = CastBar(plate)
			if bar then
				local c = bar:GetParent() or {}
				local _, bh = pcall(bar.GetHeight, bar)
				local _, ch = pcall(c.GetHeight or function() end, c)
				local points = {}
				for i = 1, (readable(call(bar.GetNumPoints, bar), "number") or 0) do
					local okp, p, rel, rp = pcall(bar.GetPoint, bar, i)
					if okp then
						local relName = rel == c and "container" or (rel == bar.Icon and "icon") or "other"
						points[#points + 1] = show(p) .. ">" .. relName .. "." .. show(rp)
					end
				end
				ns.Print("cast " .. unit .. (isTarget and " (target)" or "") .. ": ours " .. show(bar.lensHeight)
					.. ", bar " .. show(bh) .. ", container " .. show(ch) .. ", on " .. show(bar.lensOn)
					.. ", hooks " .. show(bar.lensHeightHooked) .. "/" .. show(c.lensHeightHooked)
					.. ", points " .. table.concat(points, " "))
				found = true
				if isTarget then break end
			end
		end
	end
	if not found then ns.Print("cast: no plates to check.") end
end

ns.RegisterModule(Cast)
