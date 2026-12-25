-- Lens Plates targeted by: a movable row on screen with one square or class icon per enemy
-- player, lit while that enemy targets you. (Was Oliver's test addon Lens Targeted By.)
--
-- Midnight makes "is this enemy targeting me?" a secret. A secret can't be counted or tested,
-- but Blizzard's widgets can draw it: C_CurveUtil.EvaluateColorValueFromBoolean turns the
-- hidden yes/no into an opacity that SetAlpha accepts. So each spot in the row lights itself
-- and Lens Plates never learns the answer. That is also why lit spots can't close up together.
--
-- Which enemies: arena1-5 in arena. Elsewhere, enemies with a nameplate, your target, focus and
-- mouseover, and whatever your teammates target.

local _, ns = ...
local L = ns.L
local readable, call = ns.Readable, ns.Call
local issecret = issecretvalue or function() return false end

local By = { name = "TargetedBy" }
ns.TargetedBy = By

local TICK = 0.1 -- how often each spot asks whether its enemy is on you
local LOOK = 0.3 -- how often the list of enemies is made again when nothing says it changed
local MAX = 15
local LIMIT_X, LIMIT_Y = 1000, 600 -- the offset sliders' range
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SAMPLE = { "MAGE", "ROGUE", "PRIEST", "WARRIOR", "DRUID", "HUNTER", "PALADIN", "WARLOCK",
	"SHAMAN", "MONK", "DEATHKNIGHT", "DEMONHUNTER", "EVOKER", "MAGE", "ROGUE" }

-------------------------------------------------------------------------------
-- Which enemies

local slots = {}   -- slots[i] = { key, unit, class }: an enemy keeps their spot while around
local classOf = {} -- name key -> class, learned while readable

local function Collect()
	local found, order = {}, {}
	local function add(unit, inArena)
		if not (readable(call(UnitExists, unit), "boolean") and readable(call(UnitIsPlayer, unit), "boolean")
			and readable(call(UnitIsEnemy, "player", unit), "boolean")) then return end
		local name = ns.UnitKey(unit)
		-- By name, so one enemy seen two ways gets one spot. An arena unit is already one enemy.
		local key = not inArena and name or unit
		if found[key] then return end
		local _, class = call(UnitClass, unit)
		class = readable(class, "string")
		if not class and inArena then
			local spec = readable(call(GetArenaOpponentSpec, inArena), "number")
			if spec and spec > 0 then class = readable((select(6, call(GetSpecializationInfoByID, spec))), "string") end
		end
		if name then
			if class then classOf[name] = class end
			class = class or classOf[name] or ns.Data.ClassOf(name)
		end
		found[key] = { key = key, unit = unit, class = class }
		order[#order + 1] = key
	end
	if ns.context == "arena" then
		for i = 1, 5 do add("arena" .. i, i) end
	else
		for i = 1, 40 do add("nameplate" .. i) end
		add("target")
		add("focus")
		add("mouseover")
		local raid = readable(call(IsInRaid), "boolean")
		for i = 1, raid and 40 or 4 do add((raid and "raid" or "party") .. i .. "target") end
	end
	return found, order
end

local function Assign()
	local found, order = Collect()
	local max, placed = ns.db.targetedBy.max, {}
	for i = 1, MAX do
		local slot = slots[i]
		slots[i] = slot and i <= max and found[slot.key] or nil
		if slots[i] then placed[slot.key] = true end
	end
	local free = 1
	for _, key in ipairs(order) do
		if not placed[key] then
			while free <= max and slots[free] do free = free + 1 end
			if free > max then break end
			slots[free] = found[key]
		end
	end
end

-------------------------------------------------------------------------------
-- Drawing. Also used by the settings page's preview.

function By.NewRow(parent)
	local row = CreateFrame("Frame", nil, parent)
	row.strip = row:CreateTexture(nil, "BACKGROUND", nil, -8)
	row.strip:SetColorTexture(0.05, 0.05, 0.055, 1)
	row.strip:Hide()
	row.spots = {}
	for i = 1, MAX do
		local spot = CreateFrame("Frame", nil, row)
		spot.edge = spot:CreateTexture(nil, "BACKGROUND")
		spot.edge:SetAllPoints()
		spot.edge:SetColorTexture(0, 0, 0, 1)
		spot.edgeMask = spot:CreateMaskTexture()
		spot.edgeMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		spot.edgeMask:SetAllPoints(spot.edge)
		spot.fill = spot:CreateTexture(nil, "ARTWORK")
		spot.fill:SetPoint("TOPLEFT", 1, -1)
		spot.fill:SetPoint("BOTTOMRIGHT", -1, 1)
		spot.icon = spot:CreateTexture(nil, "ARTWORK")
		spot.icon:SetPoint("TOPLEFT", 1, -1)
		spot.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		spot.iconMask = spot:CreateMaskTexture()
		spot.iconMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		spot.iconMask:SetAllPoints(spot.icon)
		spot:Hide()
		row.spots[i] = spot
	end
	return row
end

-- The side of the row its first spot is on, and which way the next ones go.
local GROW = { RIGHT = { "LEFT", 1, 0 }, LEFT = { "RIGHT", -1, 0 }, UP = { "BOTTOM", 0, 1 }, DOWN = { "TOP", 0, -1 } }
local function Grow() return GROW[ns.db.targetedBy.grow] or GROW.RIGHT end

function By.Layout(row)
	local db = ns.db.targetedBy
	local grow, step = Grow(), db.size + db.gap
	local length = db.max * step - db.gap
	row:SetSize(grow[2] ~= 0 and length or db.size, grow[2] ~= 0 and db.size or length)
	local round = db.style == "icons" and ns.IconDB().shape == "circle"
	for i, spot in ipairs(row.spots) do
		spot:SetSize(db.size, db.size)
		spot:ClearAllPoints()
		spot:SetPoint(grow[1], row, grow[1], (i - 1) * step * grow[2], (i - 1) * step * grow[3])
		spot.fill:SetShown(db.style ~= "icons")
		spot.icon:SetShown(db.style == "icons")
		-- Off first: the same mask added twice would count twice.
		spot.edge:RemoveMaskTexture(spot.edgeMask)
		spot.icon:RemoveMaskTexture(spot.iconMask)
		if round then
			spot.edge:AddMaskTexture(spot.edgeMask)
			spot.icon:AddMaskTexture(spot.iconMask)
		end
		spot.class = nil
	end
end

local function SetClass(spot, class)
	class = class or "?"
	if spot.class == class then return end
	spot.class = class
	local c = class ~= "?" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or { r = 0.6, g = 0.6, b = 0.6 }
	spot.fill:SetColorTexture(c.r, c.g, c.b, 1)
	if ns.db.targetedBy.style == "icons" and not (class ~= "?" and ns.Icons.SetClassIcon(spot.icon, class)) then
		spot.icon:SetTexCoord(0, 1, 0, 1)
		spot.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	end
end

-- The dark strip runs behind the spots in use, whether lit or not. With dim spots hidden it
-- would be an empty bar, so it needs them.
local function Strip(row, last)
	local db = ns.db.targetedBy
	local on = db.strip and db.dim > 0 and last > 0
	row.strip:SetShown(on and true or false)
	if not on then return end
	local grow = Grow()
	local a, b = row.spots[1], row.spots[last]
	if grow[2] < 0 or grow[3] > 0 then a, b = b, a end
	row.strip:ClearAllPoints()
	row.strip:SetPoint("TOPLEFT", a, "TOPLEFT", -3, 3)
	row.strip:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
end

-- Samples: the first and every third one lit. While the row is being set up, unlit spots show
-- faintly even when they will be hidden, so its full length can be seen.
function By.DrawSamples(row, faint)
	local db = ns.db.targetedBy
	for i, spot in ipairs(row.spots) do
		spot:SetShown(i <= db.max)
		if i <= db.max then
			SetClass(spot, SAMPLE[i])
			spot:SetAlpha(i % 3 == 1 and 1 or math.max(db.dim / 100, faint or 0))
		end
	end
	Strip(row, db.max)
end

-- Lit while this enemy targets you. The answer may be hidden: it goes straight to the game.
local function Light(spot, unit)
	local dim = ns.db.targetedBy.dim / 100
	local me = call(UnitIsUnit, unit .. "target", "player")
	if issecret(me) then
		local curve = C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
		if curve then spot:SetAlpha(curve(me, 1, dim)) else spot:SetAlphaFromBoolean(me, 1, dim) end
	else
		spot:SetAlpha(me and 1 or dim)
	end
end

-------------------------------------------------------------------------------
-- The row on screen

local row, ticker
local dirty, waited = true, 0

local function Clamp(v, limit) return math.max(-limit, math.min(limit, math.floor(v + 0.5))) end

-- x and y place the first spot's outer edge from the middle of the screen, so changing the
-- size or the number of spots never moves where the row starts.
local function Place()
	local db = ns.db.targetedBy
	row:ClearAllPoints()
	row:SetPoint(Grow()[1], UIParent, "CENTER", db.x, db.y)
end

local function Dropped(self)
	self:StopMovingOrSizing()
	local grow = Grow()
	local cx, cy = self:GetCenter()
	local ux, uy = UIParent:GetCenter()
	if cx and ux then
		local db = ns.db.targetedBy
		db.x = Clamp(cx - ux - grow[2] * self:GetWidth() / 2, LIMIT_X)
		db.y = Clamp(cy - uy - grow[3] * self:GetHeight() / 2, LIMIT_Y)
	end
	Place()
	if ns.Options and ns.Options.RefreshControls then ns.Options.RefreshControls() end
end

local function Build()
	row = By.NewRow(UIParent)
	By.row = row
	row:SetFrameStrata("MEDIUM")
	row:SetClampedToScreen(true)
	row:SetMovable(true)
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", row.StartMoving)
	row:SetScript("OnDragStop", Dropped)
	row.handle = row:CreateTexture(nil, "BACKGROUND", nil, -7)
	row.handle:SetPoint("TOPLEFT", -5, 5)
	row.handle:SetPoint("BOTTOMRIGHT", 5, -5)
	row.handle:SetColorTexture(0.33, 0.73, 1, 0.25)
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.label:SetPoint("BOTTOM", row, "TOP", 0, 8)
	row.label:SetText(L["Targeted by: drag to move"])
end

local function Tick()
	if not row or row.sample then return end
	waited = waited + TICK
	if dirty or waited >= LOOK then
		dirty, waited = false, 0
		Assign()
	end
	local last = 0
	for i, spot in ipairs(row.spots) do
		local slot = slots[i]
		spot:SetShown(slot ~= nil)
		if slot then
			last = i
			SetClass(spot, slot.class)
			Light(spot, slot.unit)
		end
	end
	Strip(row, last)
end
function By.Tick()
	local ok, err = pcall(Tick)
	if not ok then ns.LogError("TargetedBy", err) end
end

-- Settings, the place you are in, test mode or the open settings page changed.
function By.Refresh()
	if not ns.db then return end
	local db = ns.db.targetedBy
	-- Setting up: on this settings page and in test mode, the row shows samples to drag.
	local sample = db.enabled and (ns.testMode or ns.PreviewShows("targetedBy")) and true or false
	local on = sample or (db.enabled and ns.ShowsHere(db.where))
	if not on then
		if ticker then ticker:Cancel() ticker = nil end
		if row then row:Hide() end
		wipe(slots)
		return
	end
	if not row then Build() end
	By.Layout(row)
	Place()
	row.sample = sample
	row:EnableMouse(sample)
	row.handle:SetShown(sample)
	row.label:SetShown(sample)
	row:Show()
	dirty = true
	if sample then
		if ticker then ticker:Cancel() ticker = nil end
		By.DrawSamples(row, 0.2)
	else
		if not ticker then ticker = C_Timer.NewTicker(TICK, By.Tick) end
		By.Tick()
	end
end

-- Called whenever a setting, the zone, the profile or test mode changes.
By.UpdateCVars = By.Refresh

local f = CreateFrame("Frame")
By.frame = f
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
	"PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT", "UNIT_TARGET", "ARENA_OPPONENT_UPDATE", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do f:RegisterEvent(e) end
f:SetScript("OnEvent", function(_, event, unit)
	if event == "UNIT_TARGET" then
		-- Only your team's targets change who can be asked about.
		unit = readable(unit, "string")
		if not unit or not (unit:find("^raid%d+$") or unit:find("^party%d$")) then return end
	end
	dirty = true
	-- A new match: arena units and names are other people now.
	if event == "PLAYER_ENTERING_WORLD" then wipe(slots) wipe(classOf) end
end)

-- The row is not on any plate.
function By.Apply() end

ns.RegisterModule(By)
