-- Lens Plates borders, target and focus.
-- An own border around the health bar (width, colour), and for your target and focus:
-- a border colour, arrows either side of the bar, and (target) a taller bar.
-- Size on screen for the target is Blizzard's own setting (General: target plate size).

local _, ns = ...
local readable, call = ns.Readable, ns.Call

local Target = { name = "Target" }
ns.Target = Target

local ARROW = "Interface\\AddOns\\LensPlates\\Media\\Arrow"

local function Parts(plate)
	local uf = plate.UnitFrame
	local container = uf and uf.HealthBarsContainer
	if not container then return end
	local p = plate.lensTarget
	if p then return p, container end
	p = CreateFrame("Frame", nil, container)
	p:SetAllPoints(container)
	p:SetFrameLevel((container:GetFrameLevel() or 0) + 5)
	Target.Edges(p)
	p.left = p:CreateTexture(nil, "OVERLAY")
	p.left:SetTexture(ARROW)
	p.right = p:CreateTexture(nil, "OVERLAY")
	p.right:SetTexture(ARROW)
	p.right:SetTexCoord(1, 0, 0, 1) -- points left, at the bar
	p.top = p:CreateTexture(nil, "OVERLAY")
	p.top:SetTexture(ARROW)
	p.top:SetRotation(-math.pi / 2) -- points down, at the bar
	plate.lensTarget = p
	return p, container
end

-- Four edges (top, bottom, left, right) of a ring around box, starting inset outside it and
-- size thick. Also draws the sample in Options.
function Target.Ring(e, box, inset, size, r, g, b)
	for i = 1, 4 do ns.NoSnap(e[i]) end
	local o = inset + size
	e[1]:ClearAllPoints()
	e[1]:SetPoint("BOTTOMLEFT", box, "TOPLEFT", -o, inset)
	e[1]:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", o, inset)
	e[1]:SetHeight(size)
	e[2]:ClearAllPoints()
	e[2]:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -o, -inset)
	e[2]:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", o, -inset)
	e[2]:SetHeight(size)
	e[3]:ClearAllPoints()
	e[3]:SetPoint("TOPRIGHT", box, "TOPLEFT", -inset, inset)
	e[3]:SetPoint("BOTTOMRIGHT", box, "BOTTOMLEFT", -inset, -inset)
	e[3]:SetWidth(size)
	e[4]:ClearAllPoints()
	e[4]:SetPoint("TOPLEFT", box, "TOPRIGHT", inset, inset)
	e[4]:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", inset, -inset)
	e[4]:SetWidth(size)
	for i = 1, 4 do
		e[i]:SetColorTexture(r, g, b, 1)
		e[i]:Show()
	end
end

-- Border outside the bar; outlined = a thin black line inside and outside it, so a light
-- border still reads on a light class colour (Warrior, Priest, Rogue) and on bright ground.
-- Returns the total width drawn outside the bar.
function Target.Border(p, size, color, outlined, box)
	box = box or p
	local e, inner, outer = p.edges, p.inner, p.outer
	if not size or size <= 0 or not color then
		for i = 1, 4 do e[i]:Hide() inner[i]:Hide() outer[i]:Hide() end
		return 0
	end
	size = ns.PixelSize(p, size)
	local line = outlined and ns.PixelSize(p, 1) or 0
	Target.Ring(e, box, line, size, color.r, color.g, color.b)
	if outlined then
		Target.Ring(inner, box, 0, line, 0, 0, 0)
		Target.Ring(outer, box, line + size, line, 0, 0, 0)
	else
		for i = 1, 4 do inner[i]:Hide() outer[i]:Hide() end
	end
	return size + 2 * line
end

function Target.Edges(p)
	if p.edges then return end
	p.edges, p.inner, p.outer = {}, {}, {}
	for _, set in ipairs({ p.edges, p.inner, p.outer }) do
		for i = 1, 4 do
			local t = p:CreateTexture(nil, "OVERLAY", nil, 7)
			t:SetColorTexture(1, 1, 1, 1)
			set[i] = t
		end
	end
end

local function SetArrows(p, size, color, gap, place)
	if not size or not color then
		p.left:Hide()
		p.right:Hide()
		p.top:Hide()
		return
	end
	-- One arrow in the middle of the bar, pointing down, so it never covers the name above.
	if place ~= "sides" then
		p.left:Hide()
		p.right:Hide()
		local h = math.floor(size * 0.6 + 0.5)
		p.top:ClearAllPoints()
		local t = ns.db.target
		p.top:SetPoint("CENTER", p, "CENTER", t.arrowX or 0, t.arrowY or 0)
		p.top:SetSize(h, size)
		p.top:SetVertexColor(color.r, color.g, color.b, 1)
		p.top:Show()
		return
	end
	p.top:Hide()
	-- A health number beside the bar sits where an arrow would go; that arrow moves out past it.
	-- The number can't be measured (Midnight hides it), so its width is taken from its size:
	-- "100%" is about three times as wide as the text is tall.
	local s = ns.db.style
	local text = s.healthText ~= "none" and s.healthTextPos
	local clear = ((s.healthTextSize or 0) > 0 and s.healthTextSize or 10) * 3 + 6
	local left = (gap or 2) + (text == "left" and clear or 0)
	local right = (gap or 2) + (text == "right" and clear or 0)
	-- Offsets: x moves both arrows outward (minus: inward), y moves both up.
	local t = ns.db.target
	local ox, oy = t.arrowX or 0, t.arrowY or 0
	p.left:ClearAllPoints()
	p.left:SetPoint("RIGHT", p, "LEFT", -left - ox, oy)
	p.right:ClearAllPoints()
	p.right:SetPoint("LEFT", p, "RIGHT", right + ox, oy)
	for _, t in ipairs({ p.left, p.right }) do
		t:SetSize(size, size)
		t:SetVertexColor(color.r, color.g, color.b, 1)
		t:Show()
	end
end

-- Is this plate your target / focus? Used by Style for the target's bar height too.
function Target.Is(unit, which)
	return readable(call(UnitIsUnit, unit, which), "boolean") == true
end

-- Lift: your target's whole plate (bar, name, cast bar, icons) eases up a few pixels when you
-- target it and back down when you don't. Blizzard pins plate.UnitFrame to the plate with
-- SetAllPoints when the plate is set up; we move those same two points by y, so the engine's
-- own plate stays where it is (stacking, clicks on the unit are unchanged) and Blizzard's next
-- SetAllPoints on a reused frame simply replaces ours.
local lifting = {} -- plate -> { uf, from, to, start }
local liftDriver = CreateFrame("Frame")
liftDriver:Hide()
Target.liftDriver = liftDriver

local function PlaceAt(plate, uf, y)
	if InCombatLockdown() and uf:IsProtected() then return false end
	local ok
	if y == 0 then
		ok = pcall(uf.SetAllPoints, uf, plate)
	else
		ok = pcall(uf.SetPoint, uf, "TOPLEFT", plate, "TOPLEFT", 0, y)
			and pcall(uf.SetPoint, uf, "BOTTOMRIGHT", plate, "BOTTOMRIGHT", 0, y)
	end
	if ok then plate.lensLiftY = y end
	return ok
end

-- Smooth start and smooth stop (smoothstep), so it never jumps at either end.
local function Ease(x) return x * x * (3 - 2 * x) end

liftDriver:SetScript("OnUpdate", function(self)
	local now = GetTime()
	local any = false
	for plate, a in pairs(lifting) do
		if plate.UnitFrame ~= a.uf then
			lifting[plate] = nil
		else
			local x = a.time > 0 and math.min(1, (now - a.start) / a.time) or 1
			PlaceAt(plate, a.uf, a.from + (a.to - a.from) * Ease(x))
			if x >= 1 then lifting[plate] = nil else any = true end
		end
	end
	if not any then self:Hide() end
end)

-- Moves the plate toward goal pixels up; instant for plates that appear already targeted.
function Target.Lift(plate, goal, instant)
	local uf = plate.UnitFrame
	if not uf then return end
	if plate.lensLiftUF ~= uf then
		-- A new or reused unit frame starts where Blizzard put it.
		plate.lensLiftUF, plate.lensLiftY = uf, 0
		lifting[plate] = nil
		instant = true
	end
	local a = lifting[plate]
	if a and a.to == goal then return end
	local cur = plate.lensLiftY or 0
	if not a and cur == goal then return end
	local time = ((ns.db.target.liftTime or 400) / 1000)
	if instant or time <= 0 then
		lifting[plate] = nil
		PlaceAt(plate, uf, goal)
		return
	end
	-- A part-way lift turns round from where it is, at the same pace.
	lifting[plate] = { uf = uf, from = cur, to = goal, start = GetTime(),
		time = time * math.abs(goal - cur) / math.max(math.abs(goal - cur), ns.db.target.lift or 0, 1) }
	liftDriver:Show()
end

function Target.ApplyLift(plate, unit)
	local t = ns.db.target
	local goal = (t.enabled and (t.lift or 0) > 0 and Target.Is(unit, "target")) and t.lift or 0
	-- First time this plate is seen (just appeared on screen): no animation.
	Target.Lift(plate, goal, plate.lensLiftUnit ~= unit)
	plate.lensLiftUnit = unit
end

function Target.Apply(plate, unit, info)
	Target.ApplyLift(plate, unit)
	local p = Parts(plate)
	if not p then return end
	local s, t, f = ns.db.style, ns.db.target, ns.db.focus
	local bar = ns.HealthBar(plate)
	-- Nothing on plates without a visible bar (name-only allies, hidden bars).
	local barShown = bar and bar:IsShown() and not plate.lensBarHidden
	if not barShown then
		p:Hide()
		return
	end
	p:Show()
	-- Wrap the bar's outer edge: the visible bar itself, or in the classic style the frame
	-- art drawn around it. Border and arrows go outside that, never over the bar.
	local outer = bar
	if NamePlateSetupOptions and NamePlateSetupOptions.useClassicHealthBar and bar.bgTexture then outer = bar.bgTexture end
	p:ClearAllPoints()
	p:SetAllPoints(outer)
	local isTarget = t.enabled and Target.Is(unit, "target")
	local isFocus = f.enabled and not isTarget and Target.Is(unit, "focus")

	local size, color, outlined
	if s.border then size, color = s.borderSize, s.borderColor end
	if isTarget and t.border then size, color, outlined = t.borderSize, t.borderColor, t.outline
	elseif isFocus and f.border then size, color, outlined = t.borderSize, f.borderColor, t.outline end
	local drawn = Target.Border(p, size, color, outlined)

	local gap = drawn + 3
	if isTarget and t.arrows then SetArrows(p, t.arrowSize, t.arrowColor, gap, t.arrowPlace)
	elseif isFocus and f.arrows then SetArrows(p, t.arrowSize, f.arrowColor, gap, t.arrowPlace)
	else SetArrows(p) end

	-- Blizzard's own target/focus outline sits where our border goes; ours replaces it.
	if bar.selectedBorder then
		local hide = (isTarget and t.border) or (isFocus and f.border)
		bar.selectedBorder:SetAlpha(hide and 0 or 1)
	end
	-- Blizzard also lays a bright highlight over the target's bar; with our border it only
	-- washes the colour out, so it goes while the target is marked.
	local uf = plate.UnitFrame
	if uf and uf.selectionHighlight then
		uf.selectionHighlight:SetAlpha((isTarget and t.border) and 0 or 1)
	end
end

function Target.Clear(plate)
	lifting[plate] = nil
	plate.lensLiftUnit = nil
	if plate.UnitFrame and (plate.lensLiftY or 0) ~= 0 and plate.lensLiftUF == plate.UnitFrame then PlaceAt(plate, plate.UnitFrame, 0) end
	local p = plate.lensTarget
	if p then p:Hide() end
	local bar = ns.HealthBar(plate)
	if bar and bar.selectedBorder then bar.selectedBorder:SetAlpha(1) end
	local uf = plate.UnitFrame
	if uf and uf.selectionHighlight then uf.selectionHighlight:SetAlpha(1) end
end

ns.RegisterModule(Target)
