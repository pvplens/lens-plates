-- Lens Plates diminishing returns: whether the next crowd control on an enemy lasts full, half
-- or not at all, and how long until it is back to full.
-- Two sources, because the game shares DR in arenas only:
--  * Arena: Blizzard's own DR icons on its arena frames, which count everyone's crowd control.
--    What they show may be hidden from addons, so it goes from their icons straight into ours
--    and is never read. All we learn is when an icon changes.
--  * Elsewhere: your own targeted crowd control, counted from your casts as BG Lens does.
--    DRList says which spells share a DR.

local _, ns = ...
local readable, call = ns.Readable, ns.Call
local issecret = issecretvalue or function() return false end

local DR = { name = "DR" }
ns.DR = DR

-- Patch 12.1: back to full 20 seconds after the crowd control ends (it was 16; DRList still
-- says 16.5, so its number isn't used). A little extra, so it never says "full" too early.
local RESET = 20.3
-- Longest crowd control lasts on players. The game doesn't say when yours ends outside arena,
-- so the full length is assumed: the time shown can only run long.
local CC_LENGTH = 8
local CHANNEL_HOLD = 60
local MAX_SLOTS = 6

local WHITE = "Interface\\Buttons\\WHITE8X8"
local MARK_FONT = "Interface\\AddOns\\LensPlates\\Media\\RobotoCondensed-Bold.ttf"

-- A record: { icon, immune (may be hidden), endAt, start (nil while the crowd control still
-- runs: no time to show yet), order }.
local arena = {} -- arena number -> list of records
local casts = {} -- player key -> category -> record

-------------------------------------------------------------------------------
-- Drawing

local function Slot(h, i)
	local s = h.slots[i]
	if s then return s end
	s = CreateFrame("Frame", nil, h)
	s.edge = s:CreateTexture(nil, "BACKGROUND", nil, 0)
	s.edge:SetColorTexture(0, 0, 0, 1)
	s.border = s:CreateTexture(nil, "BACKGROUND", nil, 1)
	s.border:SetTexture(WHITE)
	s.tex = s:CreateTexture(nil, "ARTWORK")
	s.tex:SetAllPoints()
	s.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	s.border:SetPoint("TOPLEFT", s, "TOPLEFT", -2, 2)
	s.border:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 2, -2)
	s.edge:SetPoint("TOPLEFT", s, "TOPLEFT", -3, 3)
	s.edge:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 3, -3)
	local cd = CreateFrame("Cooldown", nil, s, "CooldownFrameTemplate")
	cd:SetAllPoints()
	cd:SetReverse(true)
	cd:SetDrawEdge(false)
	cd:SetDrawBling(false)
	if cd.EnableMouse then cd:EnableMouse(false) end
	s.cd = cd
	-- Two marks in the same corner; which one is seen follows the (maybe hidden) immune flag.
	s.marks = {}
	for _, key in ipairs({ "half", "immune" }) do
		local m = CreateFrame("Frame", nil, s)
		m:SetFrameLevel((s:GetFrameLevel() or 0) + 5)
		m:SetPoint("CENTER", s, "BOTTOMRIGHT", 0, 1)
		m.edge = m:CreateTexture(nil, "BACKGROUND", nil, 0)
		m.edge:SetAllPoints()
		m.edge:SetColorTexture(0, 0, 0, 1)
		m.bg = m:CreateTexture(nil, "BACKGROUND", nil, 1)
		m.bg:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -1)
		m.bg:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -1, 1)
		m.text = m:CreateFontString(nil, "OVERLAY")
		m.text:SetFont(MARK_FONT, 10, "")
		m.text:SetPoint("CENTER", m, "CENTER", 0, 0)
		m.text:SetText(key == "half" and "\194\189" or "X")
		if key == "half" then m.text:SetTextColor(0, 0, 0) else m.text:SetTextColor(1, 1, 1) end
		s.marks[key] = m
	end
	h.slots[i] = s
	return s
end

-- Draws records on a holder. Also used by the settings page's preview.
local function Fill(h, list)
	local db = ns.db.dr
	local size = db.size or 20
	local mark = math.max(9, math.floor(size * 0.6 + 0.5))
	local step = size + (db.mark and math.floor(mark / 2) + 5 or 7)
	local half, immune = db.halfColor, db.immuneColor
	local count = math.min(#list, MAX_SLOTS)
	for i = 1, count do
		local r, s = list[i], Slot(h, i)
		s:SetSize(size, size)
		s:ClearAllPoints()
		s:SetPoint("LEFT", h, "LEFT", 3 + (i - 1) * step, 0)
		s.tex:SetTexture(r.icon)
		local hidden = issecret(r.immune)
		if hidden then
			s.border:SetVertexColorFromBoolean(r.immune, CreateColor(immune.r, immune.g, immune.b, 1), CreateColor(half.r, half.g, half.b, 1))
		else
			local c = r.immune and immune or half
			s.border:SetVertexColor(c.r, c.g, c.b, 1)
		end
		for key, m in pairs(s.marks) do
			local c = key == "half" and half or immune
			m:SetSize(mark, mark)
			m.bg:SetColorTexture(c.r, c.g, c.b, 1)
			m.text:SetFont(MARK_FONT, math.max(7, mark - 2), "")
			if hidden then
				m:SetAlphaFromBoolean(r.immune, key == "immune" and 1 or 0, key == "immune" and 0 or 1)
			else
				m:SetAlpha((key == "immune") == (r.immune and true or false) and 1 or 0)
			end
			m:SetShown(db.mark and true or false)
		end
		-- The number only once it counts down: while the crowd control runs there is no time yet.
		s.cd:SetHideCountdownNumbers(not db.timer)
		local text = s.cd.GetCountdownFontString and s.cd:GetCountdownFontString()
		if text then pcall(text.SetFont, text, ns.Cast.FontPath() or STANDARD_TEXT_FONT, math.max(8, math.floor(size * 0.6)), "OUTLINE") end
		if r.start then
			if s.start ~= r.start or s.endAt ~= r.endAt then s.cd:SetCooldown(r.start, r.endAt - r.start) end
		else
			s.cd:Clear()
		end
		s.start, s.endAt = r.start, r.start and r.endAt
		s:Show()
	end
	for i = count + 1, #h.slots do
		local s = h.slots[i]
		s.cd:Clear()
		s.start, s.endAt = nil, nil
		s:Hide()
	end
	h:SetSize(math.max(1, count * step), size + 6)
	h:SetShown(count > 0)
end
DR.Fill = Fill

-- Kinds in the order they first landed.
local function Live(list)
	local out, now = {}, GetTime()
	for key, r in pairs(list or {}) do
		if now >= r.endAt then list[key] = nil else out[#out + 1] = r end
	end
	table.sort(out, function(a, b) return a.order < b.order end)
	return out
end

local sample
function DR.Samples()
	local now = GetTime()
	if not sample or now >= sample[2].endAt then
		sample = {
			{ icon = "Interface\\Icons\\Ability_Rogue_KidneyShot", immune = true, start = now, endAt = now + 20, order = 1 },
			{ icon = "Interface\\Icons\\Spell_Nature_Polymorph", immune = false, start = now - 5, endAt = now + 15, order = 2 },
		}
	end
	return sample
end

-- Blizzard's arena DR icons, when the game's option for them is on.
local hooked = {}
local function GameShares()
	return ns.context == "arena" and hooked[1] and ns.GetCVarValue("spellDiminishPVPEnemiesEnabled") ~= "0" and true or false
end

local function Place(h)
	local uf, db = h.uf, ns.db.dr
	local bar = uf.HealthBarsContainer or uf.healthBar
	h:ClearAllPoints()
	if db.place == "above" then
		-- Above the class icon when there is one. That is our own frame, so its state is plain.
		local icon = uf.lensHolder and uf.lensHolder.icon
		local on = icon and icon:IsShown()
		h:SetPoint("BOTTOM", on and icon or (uf.lensPlate and ns.Anchor(uf.lensPlate)) or uf, "TOP", db.x, db.y + 4)
		return
	end
	local cast = uf.CastBarsContainer and uf.CastBarsContainer.castBar
	local casting = cast and ns.db.cast.enemy and readable(call(cast.IsShown, cast), "boolean") == true
	-- The spell's target can be written under the cast bar: the icons take the other end.
	local side = ns.db.cast.enabled and ns.db.cast.showTarget and ns.db.cast.targetPlace == "left" and "RIGHT" or "LEFT"
	h:SetPoint("TOP" .. side, casting and cast or bar or uf, "BOTTOM" .. side, db.x, db.y - 2)
end

local function Draw(h)
	local list = {}
	if h.on then
		if h.sample then list = DR.Samples()
		elseif GameShares() then list = Live(h.index and arena[h.index])
		else list = Live(h.key and casts[h.key]) end
	end
	if #list > 0 then Place(h) end
	Fill(h, list)
	-- Drawn again when the next one runs out.
	local nextEnd
	for _, r in ipairs(list) do nextEnd = math.min(nextEnd or r.endAt, r.endAt) end
	if nextEnd and h.nextEnd ~= nextEnd then
		h.nextEnd = nextEnd
		C_Timer.After(math.max(0.05, nextEnd - GetTime() + 0.05), function()
			if h.nextEnd == nextEnd then
				h.nextEnd = nil
				Draw(h)
			end
		end)
	end
end

local function Redraw(field, value)
	for _, plate in pairs(ns.plates) do
		local uf = ns.UnitFrame(plate)
		local h = uf and uf.lensDR
		if h and h.on and (not field or h[field] == value) then
			local ok, err = pcall(Draw, h)
			if not ok then ns.LogError("DR", err) end
		end
	end
end

-------------------------------------------------------------------------------
-- Arena: Blizzard's icons (SpellDiminishStatusTray on each arena frame)
-- An icon is updated when crowd control lands (its countdown is cleared) and when it ends
-- (the countdown starts). Hooks run after Blizzard's code and change nothing of Blizzard's.

local order = 0
local function Updated(index, item, state)
	local list = arena[index] or {}
	arena[index] = list
	local r = item.lensRecord
	if not r or list[r] ~= r then
		order = order + 1
		r = { order = order }
		item.lensRecord, list[r] = r, r
	end
	local now = GetTime()
	r.icon = item.Icon:GetTexture()
	r.immune = state.isImmune
	if item.lensCounting then
		r.start, r.endAt = now, now + RESET
	else
		r.start, r.endAt = nil, now + CC_LENGTH + RESET
	end
	item.lensCounting = nil
	Redraw("index", index)
end

-- Blizzard also drops its icons when its frame hides (the enemy stealths, the interface is
-- hidden), but the DR still runs: only one that has run out is dropped here.
local function Released(index, item)
	local r = item.lensRecord
	item.lensRecord, item.lensCounting = nil, nil
	if r and arena[index] and r.start and r.endAt - GetTime() < 1.5 then
		arena[index][r] = nil
		Redraw("index", index)
	end
end

local function Guard(fn)
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok then ns.LogError("DR", err) end
	end
end

local function HookItem(index, item)
	if item.lensDRHooked or not (item.Icon and item.Cooldown and item.UpdateState and item.Reset) then return false end
	item.lensDRHooked = true
	hooksecurefunc(item.Cooldown, "SetCooldown", function() item.lensCounting = true end)
	hooksecurefunc(item.Cooldown, "Clear", function() item.lensCounting = nil end)
	hooksecurefunc(item, "UpdateState", Guard(function(self, state) Updated(index, self, state) end))
	hooksecurefunc(item, "Reset", Guard(function(self) Released(index, self) end))
	return true
end

local function HookTrays()
	for index = 1, 5 do
		local frame = rawget(_G, "CompactArenaFrameMember" .. index)
		local tray = frame and frame.SpellDiminishStatusTray
		if tray and not hooked[index] and tray.UpdateOrAddTrayItem then
			hooked[index] = true
			for _, item in ipairs({ tray:GetChildren() }) do HookItem(index, item) end
			-- Blizzard makes its icons as they are needed. A new one has just been given its
			-- first state, which is always crowd control landing.
			hooksecurefunc(tray, "UpdateOrAddTrayItem", Guard(function(self, state)
				for _, item in ipairs({ self:GetChildren() }) do
					if HookItem(index, item) then Updated(index, item, state) end
				end
			end))
		end
	end
end
DR.HookTrays = HookTrays

-------------------------------------------------------------------------------
-- Everywhere else: your own casts

local DRList = LibStub and LibStub("DRList-1.0", true)
local KINDS = { stun = true, incapacitate = true, disorient = true, silence = true, root = true, disarm = true }
-- Spells that only sometimes control: Rake stuns only from stealth, Unstable Affliction
-- silences only when dispelled, Disable roots only when used again on a slowed target.
local IGNORE = { [1822] = true, [163505] = true, [196364] = true, [116706] = true }
local byName

local function SpellName(id) return readable(call(C_Spell and C_Spell.GetSpellName, id), "string") end

-- By name: the spell you cast and the effect it leaves often have different IDs.
local function Category(spellID)
	if not DRList or IGNORE[spellID] then return nil end
	if not byName then
		byName = {}
		for id, category in pairs(DRList:GetSpells()) do
			if type(category) == "table" then category = category[1] end
			local name = not IGNORE[id] and KINDS[category] and SpellName(id)
			if name and not byName[name] then byName[name] = category end
		end
		-- Holy Word: Chastise stuns with Censure and incapacitates without it.
		local chastise = SpellName(200196)
		if chastise then byName[chastise] = "incapacitate" end
	end
	local name = SpellName(spellID)
	local category = name and byName[name]
	if spellID == 88625 and readable(call(IsPlayerSpell, 200199), "boolean") then category = "stun" end
	return category
end

local function Landed(cast)
	local list = casts[cast.key] or {}
	casts[cast.key] = list
	local now = GetTime()
	local r = list[cast.category]
	if not r or now >= r.endAt then
		order = order + 1
		r = { count = 0, order = order }
	end
	r.count = r.count + 1
	r.immune = r.count >= 2
	if r.count <= 2 then r.start, r.endAt = now, now + CC_LENGTH / r.count + RESET end
	r.icon = C_Spell.GetSpellTexture(cast.spellID)
	list[cast.category] = r
	Redraw("key", cast.key)
end

-- Channelled crowd control (Mind Control) can outlast the usual length: the time starts when
-- the channel stops.
local pending, last, channel = {}, nil, nil
local function RecordOf(cast)
	local r = cast and casts[cast.key] and casts[cast.key][cast.category]
	return r and r.count <= 2 and r or nil
end
local function OpenChannel(cast)
	local r = RecordOf(cast)
	if not r then return end
	r.start, r.endAt = nil, GetTime() + CHANNEL_HOLD
	channel = cast
	Redraw("key", cast.key)
end
local function CloseChannel()
	local cast, r = channel, RecordOf(channel)
	channel = nil
	if not r then return end
	r.start, r.endAt = GetTime(), GetTime() + RESET
	Redraw("key", cast.key)
end

function DR.Forget()
	wipe(arena)
	wipe(casts)
	wipe(pending)
	last, channel = nil, nil
	Redraw()
end

-------------------------------------------------------------------------------
-- Events

local f = CreateFrame("Frame")
DR.frame = f
f:SetScript("OnEvent", function(_, event, _, arg2, arg3, arg4)
	if not ns.db then return end
	if event == "PLAYER_ENTERING_WORLD" or event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" then
		-- A new match or a new Solo Shuffle round: everyone is back to full.
		HookTrays()
		DR.Forget()
	elseif event == "ARENA_OPPONENT_UPDATE" then
		HookTrays()
	elseif event == "UNIT_SPELLCAST_SENT" then
		-- Only spells cast at a player. Area crowd control has no target, and the game doesn't
		-- say who it caught.
		local target, guid, spellID = readable(arg2, "string"), readable(arg3, "string"), readable(arg4, "number")
		local category = guid and spellID and Category(spellID)
		if not category then return end
		-- The name can be hidden in PvP; your target stands in.
		local key = target and target ~= "" and ns.NameKey(target) or ns.UnitKey("target")
		if key then pending[guid] = { key = key, category = category, spellID = spellID, guid = guid } end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local guid = readable(arg2, "string")
		local cast = guid and pending[guid]
		if not cast then return end
		pending[guid] = nil
		Landed(cast)
		last = cast
		if cast.channelling then OpenChannel(cast) end
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
		local guid = readable(arg2, "string")
		if guid and pending[guid] then pending[guid].channelling = true
		elseif guid and last and last.guid == guid then OpenChannel(last) end
	elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		CloseChannel()
	else -- failed or interrupted
		local guid = readable(arg2, "string")
		if guid then pending[guid] = nil end
	end
end)
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ARENA_PREP_OPPONENT_SPECIALIZATIONS", "ARENA_OPPONENT_UPDATE" }) do f:RegisterEvent(e) end
for _, e in ipairs({ "SENT", "SUCCEEDED", "CHANNEL_START", "CHANNEL_STOP", "FAILED", "INTERRUPTED" }) do
	f:RegisterUnitEvent("UNIT_SPELLCAST_" .. e, "player")
end
-- Blizzard makes its arena frames the first time they are needed.
if rawget(_G, "CompactArenaFrame_Generate") then hooksecurefunc("CompactArenaFrame_Generate", Guard(HookTrays)) end

-------------------------------------------------------------------------------
-- Module

function DR.Apply(plate, unit, info)
	local uf, db = plate.UnitFrame, ns.db.dr
	local h = uf.lensDR
	local isSample = ns.testMode and info.testTarget and not info.testTotem and true or false
	local on = db.enabled and ns.ShowsHere(db.where) and info.isEnemy and (info.isPlayer or isSample) and not info.isGhost
	if not on then
		if h then DR.Clear(plate) end
		return
	end
	if not h then
		h = CreateFrame("Frame", nil, uf)
		h:SetFrameLevel((uf:GetFrameLevel() or 0) + 15)
		h.slots, h.uf = {}, uf
		uf.lensDR = h
		-- Out of the way of the cast bar as it comes and goes.
		local cast = uf.CastBarsContainer and uf.CastBarsContainer.castBar
		if cast and cast.HookScript then
			local function Move() if h.on and h:IsShown() then pcall(Place, h) end end
			cast:HookScript("OnShow", Move)
			cast:HookScript("OnHide", Move)
		end
	end
	h.on, h.key, h.index, h.sample = true, info.key, info.arenaIndex, isSample
	Draw(h)
end

function DR.Clear(plate)
	local uf = ns.UnitFrame(plate)
	local h = uf and uf.lensDR
	if not h then return end
	h.on, h.key, h.index, h.sample, h.nextEnd = nil, nil, nil, nil, nil
	Fill(h, {})
end

function DR.UpdateCVars()
	local db = ns.db.dr
	ns.WantCVars("dr", db.enabled and db.mineOnly and { spellDiminishPVPOnlyTriggerableByMe = "1" } or nil)
end

-- Whether the game's own switch keeps arena DR from being shared (Options.lua's note).
function DR.GameSwitchOff()
	return ns.GetCVarValue("spellDiminishPVPEnemiesEnabled") == "0"
end

ns.RegisterModule(DR)
