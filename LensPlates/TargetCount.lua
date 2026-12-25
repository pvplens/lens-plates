-- Lens Plates target count: how many of your team are targeting an enemy, as class-coloured pips
-- (one per teammate) or a number.
-- BG Lens's method: an enemy player's name stays readable through a teammate's target
-- ("raid3target"), so teammates' targets are matched to plates by name.

local _, ns = ...
local readable, call = ns.Readable, ns.Call

local Count = { name = "TargetCount" }
ns.TargetCount = Count

local MAX_PIPS = 5
local COUNT_FONT = "Interface\\AddOns\\LensPlates\\Media\\RobotoCondensed-Bold.ttf"
local EVERY = 0.5 -- seconds between counts when nothing says a target changed

-------------------------------------------------------------------------------
-- Counting

local NOBODY = {}
local counts = {} -- player key -> classes of those targeting them, you first
local hiddenTargets = {} -- { unit, class }: targets that exist but whose name is hidden

local function AddTarget(who)
	local target = who == "player" and "target" or who .. "target"
	local _, class = call(UnitClass, who)
	class = readable(class, "string") or ""
	local key = ns.UnitKey(target)
	if key then
		counts[key] = counts[key] or {}
		table.insert(counts[key], class)
	elseif readable(call(UnitExists, target), "boolean") then
		hiddenTargets[#hiddenTargets + 1] = { target, class }
	end
end

local function CountAll()
	wipe(counts)
	wipe(hiddenTargets)
	if ns.db.targets.you then AddTarget("player") end
	local raid = readable(call(IsInRaid), "boolean")
	local size = readable(call(GetNumGroupMembers), "number") or 0
	-- party1..4 leave you out; raid1..40 have you among them.
	for i = 1, raid and size or math.min(4, size - 1) do
		local unit = (raid and "raid" or "party") .. i
		if not (raid and readable(call(UnitIsUnit, unit, "player"), "boolean")) then AddTarget(unit) end
	end
end

local function Targeters(h)
	if h.sample then return Count.Samples() end
	if h.key then return counts[h.key] or NOBODY end
	-- A plate whose own name is hidden right now: ask the game directly, where it answers.
	local list = {}
	for _, t in ipairs(hiddenTargets) do
		if readable(call(UnitIsUnit, h.unit, t[1]), "boolean") then list[#list + 1] = t[2] end
	end
	return list
end

function Count.Samples()
	return ns.db.targets.you and { "MAGE", "WARRIOR", "HUNTER" } or { "WARRIOR", "HUNTER" }
end

-------------------------------------------------------------------------------
-- Drawing. Also used by the settings page's preview.

function Count.NewHolder(parent)
	local h = CreateFrame("Frame", nil, parent)
	h.bg = h:CreateTexture(nil, "BACKGROUND", nil, 0)
	h.bg:SetAllPoints()
	h.bg:SetColorTexture(0.05, 0.05, 0.055, 1)
	h.pips = {}
	for i = 1, MAX_PIPS do
		local pip = { edge = h:CreateTexture(nil, "BORDER"), fill = h:CreateTexture(nil, "ARTWORK") }
		pip.edge:SetColorTexture(0, 0, 0, 1)
		pip.fill:SetPoint("TOPLEFT", pip.edge, "TOPLEFT", 1, -1)
		pip.fill:SetPoint("BOTTOMRIGHT", pip.edge, "BOTTOMRIGHT", -1, 1)
		h.pips[i] = pip
	end
	h.text = h:CreateFontString(nil, "OVERLAY")
	h.text:SetPoint("CENTER", h, "CENTER", 0, 0)
	h:Hide()
	return h
end

function Count.Fill(h, list)
	local db = ns.db.targets
	local count = #list
	local on = count >= math.max(1, db.min)
	h:SetShown(on)
	if not on then return end
	local number, size = db.style == "number", db.size
	local shown = number and 0 or math.min(count, MAX_PIPS)
	local step, pad = size + 2, 2
	for i, pip in ipairs(h.pips) do
		pip.edge:SetShown(i <= shown)
		pip.fill:SetShown(i <= shown)
		if i <= shown then
			pip.edge:ClearAllPoints()
			pip.edge:SetPoint("LEFT", h, "LEFT", pad + (i - 1) * step, 0)
			pip.edge:SetSize(size + 2, size + 2)
			local c = db.classColors and list[i] ~= "" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[list[i]] or db.color
			pip.fill:SetColorTexture(c.r, c.g, c.b, 1)
		end
	end
	h.text:SetShown(number)
	if number then
		h.text:SetFont(COUNT_FONT, size + 6, db.badge and "" or "OUTLINE")
		h.text:SetText(tostring(count))
		h.text:SetTextColor(db.color.r, db.color.g, db.color.b)
		h:SetSize(size + (count > 9 and 15 or 8), size + 8)
	else
		h:SetSize(shown * step + pad * 2, size + 2 + pad * 2)
	end
	h.bg:SetShown(db.badge and true or false)
end

-- icon: the icon above the plate, or nil; name: the name when it sits above the bar, or nil;
-- bar: the health bar; top: what an icon would stand on.
function Count.Place(h, icon, name, bar, top)
	local db = ns.db.targets
	local place, x, y = db.place, db.x, db.y
	h:ClearAllPoints()
	if place == "bar" and bar then
		h:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x + 1, y)
	elseif place == "name" and name then
		h:SetPoint("LEFT", name, "RIGHT", x + 5, y)
	elseif not icon then
		-- No icon to go by: the count takes its place, clear of diminishing returns up there.
		local dr = ns.db.dr
		h:SetPoint("BOTTOM", top, "TOP", x, y + 4 + (dr.enabled and dr.place == "above" and dr.size + 10 or 0))
	elseif place == "corner" then
		h:SetPoint("CENTER", icon, "TOPRIGHT", x - 2, y - 2)
	else
		h:SetPoint("LEFT", icon, "RIGHT", x + 5, y)
	end
end

local function PlaceOnPlate(h)
	local uf = h.uf
	local holder = uf.lensHolder
	-- Our own frames, so whether they show is plain to read. The hidden healer cross can be
	-- there without a class icon, and is at least as big.
	local icon = holder and holder.icon
	if icon and icon.hidden and icon.hidden:IsShown() then icon = icon.hidden
	elseif not (icon and icon:IsShown()) then icon = nil end
	-- A name inside the bar spans it, and an arena number can stand in for the name.
	local name = uf.name and uf.name.lensPlace and not (holder and holder.hidName) and uf.name or nil
	Count.Place(h, icon, name, uf.HealthBarsContainer or uf.healthBar, uf.lensPlate and ns.Anchor(uf.lensPlate) or uf)
end

local function Update(h, force)
	local list = Targeters(h)
	local who = table.concat(list, ",") .. "#" .. #list
	if h.who == who and not force then return end
	h.who = who
	if #list > 0 then PlaceOnPlate(h) end
	Count.Fill(h, list)
end

-------------------------------------------------------------------------------
-- Keeping up: teammates' targets change without anything else about a plate changing.

local f = CreateFrame("Frame")
Count.frame = f
local dirty, waited, wasOn = true, 0, false

local function Recount()
	dirty, waited = false, 0
	if not ns.db then return end
	local on = ns.db.targets.enabled and ns.ShowsHere(ns.db.targets.where)
	if not on and not wasOn then return end
	wasOn = on
	if on then CountAll() else wipe(counts) wipe(hiddenTargets) end
	for _, plate in pairs(ns.plates) do
		local uf = ns.UnitFrame(plate)
		local h = uf and uf.lensTargets
		if h and h.on then
			local ok, err = pcall(Update, h)
			if not ok then ns.LogError("TargetCount", err) end
		end
	end
end
Count.Recount = Recount

f:SetScript("OnEvent", function(_, event, unit)
	if event == "UNIT_TARGET" then
		unit = readable(unit, "string")
		if not unit or not (unit == "player" or unit:find("^raid%d+$") or unit:find("^party%d$")) then return end
	end
	dirty = true
end)
-- Many targets can change in one frame (a call to swap): they are counted once.
f:SetScript("OnUpdate", function(_, elapsed)
	waited = waited + elapsed
	if dirty or waited >= EVERY then Recount() end
end)
for _, e in ipairs({ "UNIT_TARGET", "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do f:RegisterEvent(e) end

-------------------------------------------------------------------------------
-- Module

function Count.Apply(plate, unit, info)
	local uf, db = plate.UnitFrame, ns.db.targets
	local h = uf.lensTargets
	local isSample = ns.testMode and info.testTarget and not info.testTotem and true or false
	local on = db.enabled and ns.ShowsHere(db.where) and info.isEnemy and (info.isPlayer or isSample) and not info.isGhost
	if not on then
		if h then Count.Clear(plate) end
		return
	end
	if not h then
		h = Count.NewHolder(uf)
		h:SetFrameLevel((uf:GetFrameLevel() or 0) + 25) -- over the icon, for its corner
		h.uf = uf
		uf.lensTargets = h
	end
	h.on, h.unit, h.key, h.sample = true, unit, info.key, isSample
	-- Settings such as "count yourself" change the counts themselves.
	dirty = true
	Update(h, true)
end

function Count.Clear(plate)
	local uf = ns.UnitFrame(plate)
	local h = uf and uf.lensTargets
	if not h then return end
	h.on, h.unit, h.key, h.sample, h.who = nil, nil, nil, nil, nil
	h:Hide()
end

ns.RegisterModule(Count)
