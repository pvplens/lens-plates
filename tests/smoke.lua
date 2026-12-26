-- Run: python3 tests/run.py  (loads the addon files in TOC order against stub_wow.lua)
local ns = ...
local handler = FRAMES[1].scripts.OnEvent -- Core's event frame is created first
local core = FRAMES[1]
local function fire(e, a) handler(core, e, a) end
-- /reload: the settings that must not change mid-game are written at logout.
local function reload() fire("PLAYER_LOGOUT") ns.loggingOut = nil end
local fails = 0
-- Size a name is drawn at: SetTextHeight wins over the size given to SetFont, as in game.
local function TextSize(t) return t.textHeight or (t.font and t.font[2]) end
local function check(cond, msg) if not cond then fails = fails + 1 print("FAIL: " .. msg) else print("ok:   " .. msg) end end

LensPlatesDB = { icons = { size = 33 }, friends = { nameSize = 16 }, style = { font = "ptsans" }, cast = { font = "saira" }, savedCVars = {} } -- a 0.1.x save
fire("ADDON_LOADED", "LensPlates")
check(LensPlatesDB.profiles.Default.icons.size == 33 and LensPlatesDB.icons == nil, "old settings moved into the Default profile")
check(ns.db == LensPlatesDB.profiles.Default and ns.db.friends.nameSize == 20, "Default active, old migrations still apply")
ns.db.icons.size = 26
check(ns.db.icons.enabled == true, "defaults loaded")
check(ns.db.totems.show == "important", "totem plates: important only by default, for older profiles too")
ns.db.totems.show = "all" -- the totem tests below need every kind of totem on screen
check(ns.db.style.font == "robotocond" and ns.db.cast.font == "tektur", "dropped fonts (PT Sans, Saira) move to their replacements")
ns.db.style.font, ns.db.cast.font = "blizzard", "names"

-- Arena: names readable, arena tokens readable by name, enemy class hidden, spec hidden.
WORLD.instance, WORLD.resting = "arena", false
WORLD.arena = {
  arena1 = { player = true, name = "Enemyone", class = SECRET },
  arena2 = { player = true, name = "Enemytwo", class = SECRET },
}
WORLD.units = {
  nameplate1 = { player = true, name = "Enemytwo", class = SECRET, role = SECRET },
  nameplate2 = { player = true, friend = true, name = "Healbot", class = "PRIEST", role = "HEALER" },
  nameplate3 = { minion = true, name = SECRET },
  nameplate4 = { minion = true, name = SECRET, casting = SECRET },
}
fire("PLAYER_ENTERING_WORLD")
for u in pairs(WORLD.units) do fire("NAME_PLATE_UNIT_ADDED", u) end
TICK()
local p1, p2, p3, p4 = PLATES.nameplate1, PLATES.nameplate2, PLATES.nameplate3, PLATES.nameplate4
check(p1.UnitFrame.lensHolder.number.shown and p1.UnitFrame.lensHolder.number.text == "2", "arena number 2 on matched enemy plate")
check(p1.UnitFrame.name.alpha == 0, "name replaced by arena number")
check(p1.UnitFrame.lensHolder.icon.shown and p1.UnitFrame.lensHolder.icon.tex.texture == "secret-spec-2", "enemy arena icon falls back to Blizzard-drawn spec when class is hidden")
ns.db.icons.enemyKind = "spec"; ns.RefreshAll()
check(p1.UnitFrame.lensHolder.icon.tex.texture == "secret-spec-2", "enemy arena spec drawn by Blizzard helper")
check(p2.UnitFrame.lensHolder.icon.shown and (p2.UnitFrame.lensHolder.icon.tex.atlas or ""):lower():find("healer"), "friendly healer icon")
check(p3.UnitFrame.lensHolder.totem.shown and p3.UnitFrame.lensHolder.totem.tex.texture:find("StoneClaw"), "generic totem icon")
check(p4.UnitFrame.lensHolder.totem.tex.texture:find("Brilliance"), "casting totem = Capacitor")
check(C_CVar.GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits") == "1", "friendly players shown as names")
check(TextSize(p2.UnitFrame.name) == 20, "friendly name enlarged")
check(C_CVar.GetCVar("nameplateShowEnemyMinions") == "0" and C_CVar.GetCVar("nameplateShowEnemyTotems") == "1", "PvP totem CVars set")
check(p2.UnitFrame.name.textColor ~= nil, "friendly name class coloured")

-- Turning features off hides them.
ns.db.arena.enabled = false; ns.db.healer.enabled = false; ns.RefreshAll()
check(not p1.UnitFrame.lensHolder.number.shown and p1.UnitFrame.name.alpha == 1, "arena numbers off restores the name")
check(p2.UnitFrame.lensHolder.icon.shown and (p2.UnitFrame.lensHolder.icon.atlas or p2.UnitFrame.lensHolder.icon.tex.atlas or ""):find("classicon"), "healer off falls back to class icon")
ns.db.arena.enabled = true; ns.db.healer.enabled = true
-- Battleground: enemy class from scoreboard; carriers via arena units, matched by name.
WORLD.instance = "pvp"
WORLD.scores = {
  { name = "Flagguy-Ragnaros", classToken = "WARRIOR", faction = 0, roleAssigned = 8 },
  { name = "Druidheals-Ragnaros", classToken = "DRUID", faction = 0, roleAssigned = 4 },
}
WORLD.arena = { arena1 = { player = true, name = "Flagguy-Ragnaros", carrier = 1 } }
WORLD.units = {
  nameplate1 = { player = true, name = "Flagguy-Ragnaros", class = SECRET, role = SECRET, carrier = nil },
  nameplate2 = { player = true, name = "Druidheals-Ragnaros", class = SECRET, role = SECRET },
  nameplate3 = { player = true, friend = true, name = "Orbby", class = "MAGE", role = "DAMAGER", carrier = 7 },
}
fire("PLAYER_ENTERING_WORLD")
for u in pairs(WORLD.units) do fire("NAME_PLATE_UNIT_ADDED", u) end
fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
check(PLATES.nameplate1.UnitFrame.lensHolder.icon.tex.texture == 132486, "enemy flag carrier icon via arena unit name match")
check((PLATES.nameplate2.UnitFrame.lensHolder.icon.tex.atlas or ""):lower():find("healer"), "enemy healer from scoreboard role")
check(PLATES.nameplate3.UnitFrame.lensHolder.icon.tex.texture == 1119885, "friendly orb carrier from own plate")
check(not PLATES.nameplate1.UnitFrame.lensHolder.number.shown, "no arena numbers in BGs")
ns.testMode = true; ns.RefreshAll()
for u in pairs(WORLD.units) do check(not PLATES[u].UnitFrame.lensHolder.number.shown, "test mode: no sample arena numbers in BGs (" .. u .. ")") end
ns.previewTab = "arena"; ns.RefreshAll()
for u in pairs(WORLD.units) do check(not PLATES[u].UnitFrame.lensHolder.number.shown, "test mode on Arena page in a BG: still no numbers (" .. u .. ")") end
ns.previewTab = nil; ns.testMode = false; ns.RefreshAll()
-- Mid-match the scoreboard can come back empty or hidden, and zone/resting events fire
-- inside the match: a healer once seen keeps the cross.
do
  local scores = WORLD.scores
  WORLD.scores = {}
  fire("ZONE_CHANGED_NEW_AREA")
  fire("PLAYER_UPDATE_RESTING")
  ns.Data.Update(); ns.RefreshAll()
  check(PLATES.nameplate2.UnitFrame.lensHolder.icon.shown and (PLATES.nameplate2.UnitFrame.lensHolder.icon.tex.atlas or ""):lower():find("healer"), "healer cross stays when the scoreboard goes blank mid-match")
  WORLD.scores = scores
end

-- City: PvP icons hidden by default, CVars restored.
WORLD.instance, WORLD.resting = "none", true
fire("PLAYER_ENTERING_WORLD")
check(not PLATES.nameplate2.UnitFrame.lensHolder.icon.shown, "icons hidden in city by default")
check(C_CVar.GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits") == "1", "friendly names stay on in city (Show in: everywhere)")
check(CVARS.nameplateShowEnemyMinions == "1", "CVars restored after PvP")
check(C_CVar.GetCVar("nameplateShowEnemies") == "1", "enemy-type plates on so the other faction gets plates")
check(C_CVar.GetCVar("nameplateShowAll") == "1", "Always show nameplates on, so plates aren't only on the target")
check(C_CVar.GetCVar("nameplateMinAlpha") == "1" and C_CVar.GetCVar("nameplateMinScale") == "1", "distant plates kept bright and full size")

-- Other faction in a city: enemy-type plate, not attackable -> name only, bar hidden.
WORLD.units.nameplate4 = { player = true, peaceful = true, name = "Alliguy", class = "PALADIN" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
local p4c = PLATES.nameplate4
check(p4c.UnitFrame.healthBar.alpha == 0, "other-faction player's health bar hidden")
check(TextSize(p4c.UnitFrame.name) == 20 and p4c.UnitFrame.name.textColor, "other-faction player gets big class-coloured name")
ns.db.friends.enabled = false; ns.UpdateCVars(); ns.RefreshAll()
check(p4c.UnitFrame.healthBar.alpha == 0, "hide bars on allies works without names-only")
check(TextSize(p4c.UnitFrame.name) == ns.db.friends.nameSize, "ally name size applies to allies with the bar hidden")
ns.db.friends.hideBars = false; ns.RefreshAll()
check(p4c.UnitFrame.healthBar.alpha == 1, "hide bars off brings the bar back")
ns.db.friends.hideBars = true
check(C_CVar.GetCVar("nameplateShowEnemies") == "0", "friends off restores the enemy plate setting")
ns.db.friends.enabled = true; ns.UpdateCVars(); ns.RefreshAll()
-- If the name lives inside the bar, hiding the bar would hide the player: leave it.
p4c.UnitFrame.name.parent = p4c.UnitFrame.healthBar
ns.RefreshAll()
check(p4c.UnitFrame.healthBar.alpha == 1, "bar that holds the name is never hidden")
ns.db.style.alwaysShow = false; ns.db.friends.enabled = false; ns.UpdateCVars()
check(C_CVar.GetCVar("nameplateShowAll") == "0", "Always show off restores the player's setting")
ns.db.style.alwaysShow = true; ns.db.friends.enabled = true; ns.UpdateCVars()
WORLD.units.nameplate4 = nil

-- Strangers in a city: role from the tooltip spec line.
ns.db.icons.where = "always"; ns.db.icons.friendlyKind = "role"
WORLD.units.nameplate5 = { player = true, friend = true, name = "Shadowguy", class = "PRIEST", classID = 5, tipSpec = "Shadow Priest" }
WORLD.units.nameplate6 = { player = true, friend = true, name = "Holyguy", class = "PRIEST", classID = 5, tipSpec = "Holy Priest" }
WORLD.units.nameplate7 = { player = true, friend = true, name = "Nospec", class = "PRIEST", classID = 5 }
for _, u in ipairs({ "nameplate5", "nameplate6", "nameplate7" }) do fire("NAME_PLATE_UNIT_ADDED", u) end
check((PLATES.nameplate5.UnitFrame.lensHolder.icon.tex.atlas or ""):find("DPS"), "city stranger: DPS role from tooltip spec")
check((PLATES.nameplate6.UnitFrame.lensHolder.icon.tex.atlas or ""):lower():find("healer"), "city stranger: healer role from tooltip spec")
check((PLATES.nameplate7.UnitFrame.lensHolder.icon.tex.atlas or ""):find("classicon"), "no spec in tooltip falls back to class")
ns.db.icons.roleShow = "healers"; ns.RefreshAll()
check(not PLATES.nameplate5.UnitFrame.lensHolder.icon.shown, "healers only: DPS icon hidden")
check(PLATES.nameplate6.UnitFrame.lensHolder.icon.shown, "healers only: healer icon still shown")
check(not PLATES.nameplate7.UnitFrame.lensHolder.icon.shown, "healers only: unknown role shows nothing")
ns.db.icons.roleShow = "all"
for _, u in ipairs({ "nameplate5", "nameplate6", "nameplate7" }) do WORLD.units[u] = nil end
ns.db.icons.where = "pvp"; ns.db.icons.friendlyKind = "class"

-- Fonts: chosen face and shadow on names, back to Blizzard's when style is off.
WORLD.units.nameplate5 = { player = true, friend = true, name = "Fonty", class = "MAGE" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
ns.db.style.font = "arialn"; ns.db.style.shadow = true; ns.RefreshAll()
local nm = PLATES.nameplate5.UnitFrame.name
check(nm.font and nm.font[1]:find("ARIALN") and nm.shadow and nm.shadow[1] == 1, "font face and shadow applied to names")
ns.db.style.enabled = false; ns.RefreshAll()
check(nm.shadow[1] == 0 and not nm.font[1]:find("ARIALN"), "style off restores font and shadow")
ns.db.style.enabled = true; ns.db.style.font = "arialn"; ns.RefreshAll()
ns.db.style.font = "blizzard"; ns.RefreshAll()
check(nm.font and not nm.font[1]:find("ARIALN"), "Blizzard default puts Blizzard's font back on a live plate")
local fam = nm.fontObject
local russian
for _, m in ipairs(fam and fam.members or {}) do if m.alphabet == "russian" then russian = m end end
check(russian and russian.file:find("FRIZQT___CYR") and russian.flags:find("OUTLINE"),
  "Blizzard default keeps Blizzard's Russian font (font family), with our outline")
ns.db.style.enabled = true; ns.db.style.font = "blizzard"; ns.db.style.shadow = false
WORLD.units.nameplate5 = nil

-- Names above the bar on enemy/NPC plates, survive Blizzard re-anchoring, restore when off.
WORLD.units.nameplate5 = { name = "Training Dummy" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
local dn = PLATES.nameplate5.UnitFrame.name
check(dn.points[1] and dn.points[1][1] == "BOTTOM" and dn.points[1][3] == "TOP", "name sits above the bar, centred")
ns.db.style.nameAlign = "LEFT"; ns.RefreshAll()
check(dn.points[1][1] == "BOTTOMLEFT" and dn.justify == "LEFT", "name aligned left")
dn:ClearAllPoints(); dn:SetPoint("CENTER", PLATES.nameplate5.UnitFrame.healthBar, "CENTER")
check(dn.points[1][1] == "BOTTOMLEFT", "Blizzard re-anchor is undone")
ns.db.style.nameAbove = false; ns.RefreshAll()
check(dn.points[1] == nil or dn.points[1][1] ~= "BOTTOMLEFT", "name above off gives the name back")
ns.db.style.nameAbove = true; ns.db.style.nameAlign = "CENTER"
WORLD.units.nameplate5 = nil

-- A plate that had its name moved above the bar, reused for a name-only ally: Blizzard hides
-- the health bar there, so the name must not stay anchored to anything inside it.
WORLD.units.nameplate11 = { name = "Training Dummy" }
do
  local p = C_NamePlate.GetNamePlateForUnit("nameplate11")
  local uf = p.UnitFrame
  uf.HealthBarsContainer = CreateFrame("Frame")
  uf.HealthBarsContainer.healthBar = uf.healthBar
  uf.healthBar.Text = uf.HealthBarsContainer:CreateFontString()
  uf.healthBar.GetParent = function() return uf.HealthBarsContainer end
  fire("NAME_PLATE_UNIT_ADDED", "nameplate11")
  check(uf.name.points[1] and uf.name.points[1][2] == uf.HealthBarsContainer, "name above anchors to the bar container")
  uf.showOnly = true
  uf.IsShowOnlyName = function(self) return self.showOnly end
  uf.healthBar:Hide()
  WORLD.units.nameplate11 = { player = true, friend = true, name = "Nightus", class = "MONK" }
  fire("NAME_PLATE_UNIT_ADDED", "nameplate11")
  local inside = false
  for _, pt in ipairs(uf.name.points) do
    if pt[2] == uf.healthBar or pt[2] == uf.healthBar.Text then inside = true end
  end
  check(#uf.name.points > 0 and not inside, "name-only plate: name not anchored inside the hidden bar")
  WORLD.units.nameplate11 = nil
end

-- Enemy realms: the name is written again without the realm.
WORLD.units.nameplate12 = { player = true, name = "Bust", class = "WARRIOR" }
do
  local p = C_NamePlate.GetNamePlateForUnit("nameplate12")
  p.UnitFrame.name:SetText("Bust-Blackmoore")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate12")
  check(p.UnitFrame.name.text == "Bust", "enemy realm hidden")
  ns.db.style.hideEnemyRealm = false; ns.RefreshAll()
  check(not p.UnitFrame.lensShortName, "enemy realm option off stops rewriting")
  ns.db.style.hideEnemyRealm = true
  WORLD.units.nameplate12 = nil
end

-- One icon size everywhere; icons sit above a name that was moved above the bar.
do
  local saved, savedCtx = WORLD.instance, ns.context
  ns.db.icons.size = 46
  WORLD.instance = "pvp"; ns.context = nil
  local inBg = ns.Icons.Size()
  WORLD.instance = "none"; ns.context = nil
  check(inBg == 46 and ns.Icons.Size() == 46, "icon size is the same in battlegrounds")
  ns.db.icons.size = 26
  WORLD.instance, ns.context = saved, savedCtx
  WORLD.units.nameplate13 = { name = "Training Dummy" }
  fire("NAME_PLATE_UNIT_ADDED", "nameplate13")
  local p = PLATES.nameplate13
  check(ns.Anchor(p) == p.UnitFrame.name, "icons anchor above a name that sits above the bar")
  WORLD.units.nameplate13 = nil
end

-- Cast bars: Blizzard's bar kept, restyled; hidden per side; colours by cast type.
do
  local bits = {}
  C_CVar.GetCVarBitfield = function(n, i) return bits[n .. i] or false end
  C_CVar.SetCVarBitfield = function(n, i, v) bits[n .. i] = v end
  WORLD.units.nameplate14 = { player = true, name = "Bladefury", class = "WARRIOR" }
  local p = C_NamePlate.GetNamePlateForUnit("nameplate14")
  local uf = p.UnitFrame
  uf.CastBarsContainer = CreateFrame("Frame")
  local bar = CreateFrame("StatusBar")
  uf.CastBarsContainer.castBar = bar
  bar.Icon = bar:CreateTexture()
  bar.Text = bar:CreateFontString()
  bar.CastTargetNameText = bar:CreateFontString()
  bar.HookScript = function(self, k, fn) self.hooks = self.hooks or {} self.hooks[k] = fn end
  bar.SetHeight = function(self, h) self.height = h end
  local color
  bar.SetStatusBarColor = function(self, r, g, b) color = { r, g, b } end
  bar.UpdateBarFillTexture = function(self) self:SetStatusBarTexture("atlas") self:SetStatusBarColor(1, 1, 1) end
  ns.db.cast.height = 14; ns.db.cast.texture = "lensflat"
  ns.db.cast.showIcon = false
  bar:Hide()
  ns.UpdateCVars()
  fire("NAME_PLATE_UNIT_ADDED", "nameplate14")
  check(bar.height == 14 and uf.CastBarsContainer.alpha == 1, "enemy cast bar shown at chosen height")
  check(not bits["nameplateCastBarDisplay2"] and ns.pendingCVars["nameplateCastBarDisplay.2"] == true, "Blizzard's cast bar setting never written mid-game")
  reload()
  check(bits["nameplateCastBarDisplay2"] == true and bar.Icon.alpha == 0 and bar.Text.alpha == 1, "spell icon switched off on the bar, not through Blizzard's setting")
  bar.Icon:SetAlpha(1) -- Blizzard showing it again
  check(bar.Icon.alpha == 0, "spell icon stays hidden after Blizzard shows it")
  bar.barType = "uninterruptable"; bar.casting = true; bar.value = 0.6; bar.maxValue = 2
  bar:UpdateBarFillTexture()
  local u = ns.db.cast.uninterruptible
  check(bar.barTexture == "Interface\\AddOns\\LensPlates\\Media\\LensFlat" and color[1] == u.r and color[3] == u.b, "uninterruptible cast gets its colour and texture")
  bar.barType = "channel"; bar:UpdateBarFillTexture()
  check(color[2] == ns.db.cast.channel.g, "channel colour")
  bar.lensTimer:Show(); bar.hooks.OnUpdate(bar)
  check(bar.lensTimer.text == "1.4", "time left shown: " .. tostring(bar.lensTimer.text))
  ns.db.cast.enemy = false; ns.RefreshAll()
  check(uf.CastBarsContainer.alpha == 0, "cast bars off on enemies hides them")
  bar:Show()
  -- Hidden cast type (enemy players in Midnight): colour from the cast's own flag, both ways.
  ns.db.cast.enemy = true; ns.RefreshAll()
  local fill = bar:GetStatusBarTexture()
  local picked
  fill.SetVertexColorFromBoolean = function(self, flag, yes, no) picked = flag and yes or no end
  CreateColor = CreateColor or function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
  bar.unit = "nameplate14"; bar.barType = SECRET; bar.channeling = nil
  WORLD.units.nameplate14.casting = "Holy Light"
  local realCI = UnitCastingInfo
  local kickable = true
  UnitCastingInfo = function() return "Holy Light", "", 1, 0, 1, false, 1, not kickable end
  bar:UpdateBarFillTexture()
  check(picked and picked.g == ns.db.cast.interruptible.g, "hidden cast you can kick: kick colour")
  kickable = false
  bar:UpdateBarFillTexture()
  check(picked and picked.r == ns.db.cast.uninterruptible.r and picked.g == ns.db.cast.uninterruptible.g, "hidden cast you can't kick: grey")
  -- Kick not ready: casts you could kick on enemies turn the "Kick not ready" colour, both ways.
  local known, cdStart, cdDur = { [2139] = true }, 0, 0
  IsSpellKnownOrOverridesKnown = function(id) return known[id] == true end
  C_Spell = C_Spell or {}
  C_Spell.GetSpellCooldown = function() return { startTime = cdStart, duration = cdDur, isOnGCD = false } end
  ns.db.cast.noKick = { r = 0.1, g = 0.2, b = 0.3 }
  kickable = true
  check(ns.Cast.FindKick() == 2139 and ns.Cast.UpdateKick() == true, "your kick found (Counterspell) and ready")
  bar:UpdateBarFillTexture()
  check(picked and picked.g == ns.db.cast.interruptible.g, "kick ready: kick colour")
  cdStart, cdDur = GetTime(), 24
  ns.Cast.UpdateKick() -- the cooldown event repaints casting bars itself
  check(picked and picked.b == 0.3, "kick on cooldown: casts you could kick get the 'Kick not ready' colour mid-cast")
  kickable = false; bar:UpdateBarFillTexture()
  check(picked and picked.r == ns.db.cast.uninterruptible.r, "kick on cooldown: can't-kick casts keep their own colour")
  kickable = true
  ns.db.cast.kickCheck = false; bar:UpdateBarFillTexture()
  check(picked and picked.g == ns.db.cast.interruptible.g, "option off: kick colour while your kick is down")
  ns.db.cast.kickCheck = true
  cdStart, cdDur = 0, 0; ns.Cast.UpdateKick()
  check(picked and picked.g == ns.db.cast.interruptible.g, "kick back: kick colour again mid-cast")
  known = {}; ns.Cast.FindKick(); ns.Cast.UpdateKick()
  check(picked and picked.b == 0.3, "no kick at all: 'Kick not ready' colour")
  WORLD.units.nameplate14.friend = true; bar:UpdateBarFillTexture()
  check(picked and picked.g == ns.db.cast.interruptible.g, "allies' casts never greyed for your kick")
  WORLD.units.nameplate14.friend = nil
  known = { [2139] = true }; ns.Cast.FindKick(); ns.Cast.UpdateKick()
  -- Kick timing: a line where your kick is back, and your kick's icon beside the bar.
  do
    local errs = #(ns.state.errors or {})
    local c = ns.db.cast
    c.kickLine, c.kickIcon = true, "always"
    bar.lensNotInt = nil
    bar.casting, bar.value, bar.maxValue = true, 1, 2.5
    local now = GetTime()
    cdStart, cdDur = now, 1; ns.Cast.UpdateKick()
    local t = bar.lensKT
    check(t and t.clip.shown and t.ready.value == now + 1 and math.abs(t.ready.min - (now - 1)) < 0.01
      and math.abs(t.ready.max - (now + 1.5)) < 0.01, "kick timing: line where your kick is back, on the cast's own time")
    check(t.line.points[1][1] == "TOPLEFT" and t.line.points[1][3] == "TOPRIGHT" and t.line.points[1][2] == t.ready:GetStatusBarTexture(),
      "kick timing: line just past the end of the hidden fill")
    check(t.icon.shown and t.icon.cd.cooldown and t.icon.cd.cooldown[2] == 1, "kick icon: shown with its cooldown")
    cdDur = 5; ns.Cast.UpdateKick()
    check(not t.clip.shown and t.icon.shown, "kick timing: back after the cast ends, no line")
    cdStart, cdDur = 0, 0; ns.Cast.UpdateKick()
    check(not t.clip.shown and t.icon.shown and not t.icon.cd.cooldown, "kick ready: no line, icon without cooldown")
    c.kickIcon = "cooldown"; ns.Cast.UpdateKick()
    check(not t.icon.shown, "kick icon only while on cooldown: hidden when ready")
    c.kickIcon = "always"
    -- Channels drain to the left: the line sits left of a fill drawn from the right.
    bar.casting, bar.channeling = nil, true
    cdStart, cdDur = now, 1; ns.Cast.UpdateKick()
    check(t.clip.shown and t.line.points[1][1] == "TOPRIGHT" and t.line.points[1][3] == "TOPLEFT"
      and math.abs(t.ready.max - (now + 1)) < 0.01, "kick timing: channels")
    bar.casting, bar.channeling = true, nil
    -- Hidden cooldown (a match): the end time goes to the bar unread.
    C_Spell.GetSpellCooldown = function() return { startTime = SECRET, duration = SECRET, isOnGCD = SECRET } end
    C_Spell.GetSpellCooldownDuration = function() return { GetEndTime = function() return SECRET end } end
    ns.Cast.UpdateKick()
    check(t.clip.shown and rawequal(t.ready.value, SECRET), "kick timing: a hidden cooldown is placed by the bar, unread")
    -- Casts you can't kick: both hidden by the cast's own (hidden) flag.
    local flagged
    t.clip.SetAlphaFromBoolean = function(self, f, a, b) flagged = true self.alpha = f and a or b end
    t.icon.SetAlphaFromBoolean = t.clip.SetAlphaFromBoolean
    kickable = false; ns.Cast.UpdateTiming(bar)
    check(flagged and t.clip.alpha == 0 and t.icon.alpha == 0, "kick timing: hidden on casts that can't be kicked")
    kickable = true; ns.Cast.UpdateTiming(bar)
    check(t.clip.alpha == 1, "kick timing: shown on casts that can")
    WORLD.units.nameplate14.friend = true; ns.Cast.UpdateTiming(bar)
    check(not t.clip.shown and not t.icon.shown, "kick timing: never on allies' casts")
    WORLD.units.nameplate14.friend = nil
    c.kickLine, c.kickIcon = false, "off"; ns.Cast.UpdateTiming(bar)
    check(not t.clip.shown and not t.icon.shown, "kick timing: both off")
    c.kickLine, c.kickIcon = true, "always"
    bar.casting = nil; ns.Cast.UpdateTiming(bar)
    check(not t.clip.shown and not t.icon.shown, "kick timing: gone when the cast ends")
    -- The sample: your kick back 70% of the way through.
    local sample = CreateFrame("StatusBar")
    ns.Cast.SampleTiming(sample, 0.5, 2.5, false, 12)
    local st = sample.lensKT
    check(st and st.clip.shown and st.ready.value == 1.75 and st.icon.shown and st.icon.h == 12, "kick timing sample: line at 70%, icon at bar height")
    ns.Cast.SampleTiming(sample, 2, 2.5, false, 12)
    check(not st.clip.shown and st.icon.shown, "kick timing sample: line gone once the kick is back")
    ns.Cast.SampleTiming(sample, 2, 2.5, true, 12)
    check(not st.icon.shown, "kick timing sample: nothing on the kicked cast")
    C_Spell.GetSpellCooldown = function() return { startTime = cdStart, duration = cdDur, isOnGCD = false } end
    C_Spell.GetSpellCooldownDuration = nil
    cdStart, cdDur = 0, 0; ns.Cast.UpdateKick()
    check(#(ns.state.errors or {}) == errs, "kick timing: no errors")
  end
  UnitCastingInfo = realCI
  bar.barType = nil
  -- Edge marker: Blizzard's pip as tall as the bar, kept after Blizzard sizes it; glow follows it.
  bar.Spark = bar:CreateTexture()
  ns.db.cast.height = 20; ns.db.cast.spark = "pip"; ns.RefreshAll()
  check(bar.Spark.h == 20, "edge marker as tall as the bar")
  bar.Spark:SetSize(4, 12) -- Blizzard's layout pass
  check(bar.Spark.h == 20 and not bar.lensGlow, "edge marker keeps its height after Blizzard's layout")
  ns.db.cast.spark = "glow"; ns.RefreshAll()
  bar.Spark:Show()
  check(bar.lensGlow and bar.lensGlow.shown and bar.lensGlow.blend == "ADD", "glow shown with the marker")
  bar.Spark:Hide()
  check(not bar.lensGlow.shown, "glow hides with the marker")
  ns.db.cast.spark = "blizzard"; ns.RefreshAll()
  check(bar.Spark.h ~= 20 and not bar.lensGlow.shown, "Blizzard's small pip back")
  bar.Spark:SetSize(4, 12)
  check(bar.Spark.h == 12, "Blizzard sizes its pip again once the option is off")
  ns.db.cast.spark = "pip"; ns.db.cast.height = 14; ns.RefreshAll()
  -- Width and layout back to Blizzard's without running Blizzard's layout code from ours.
  NamePlateSetupOptions = { useClassicCastBar = false, spellNameInsideCastBar = true }
  local blizzCalled
  bar.ApplyStyleAndAnchoring = function() blizzCalled = true end
  bar.GetParent = function() return uf.CastBarsContainer end
  ns.db.cast.width = 120; ns.db.cast.textAlign = "LEFT"; ns.RefreshAll()
  ns.db.cast.width = 0; ns.db.cast.textAlign = "LEFT"; ns.db.cast.iconPlace = "inside"; ns.db.cast.showIcon = true; ns.RefreshAll()
  local tp = bar.Text.points[1]
  check(not blizzCalled and tp and tp[1] == "LEFT" and tp[2] == (bar.lensGap and bar.lensGap.fill or bar.Icon) and bar.points[1] and bar.points[1][1] == "TOPLEFT",
    "width and layout reset by us, not by calling Blizzard's layout (that tainted every cast bar)")
  NamePlateSetupOptions = nil
  ns.db.cast.enabled = false; ns.UpdateCVars()
  check(bits["nameplateCastBarDisplay2"] == true, "Blizzard's setting waits for /reload")
  reload()
  bar:Hide(); ns.UpdateCVars(); ns.RefreshAll()
  check(uf.CastBarsContainer.alpha == 1 and bits["nameplateCastBarDisplay2"] == false and not bar.lensOn and bar.Icon.alpha == 1, "cast bars off gives Blizzard's back")
  for k, v in pairs(ns.defaults.cast) do ns.db.cast[k] = type(v) == "table" and { r = v.r, g = v.g, b = v.b } or v end
  ns.UpdateCVars()
  WORLD.units.nameplate14 = nil
end

-- Target and focus: border, arrows, taller bar; own border on other bars when on.
do
  WORLD.units.nameplate16 = { player = true, name = "Bladefury", class = "WARRIOR" }
  WORLD.units.nameplate17 = { player = true, name = "Stabbs", class = "ROGUE" }
  local who = { target = "nameplate16", focus = "nameplate17" }
  local realIsUnit = UnitIsUnit
  UnitIsUnit = function(a, b) if who[b] then return who[b] == a end return realIsUnit(a, b) end
  local plates = {}
  for _, u in ipairs({ "nameplate16", "nameplate17" }) do
    local p = C_NamePlate.GetNamePlateForUnit(u)
    p.UnitFrame.HealthBarsContainer = CreateFrame("Frame")
    p.UnitFrame.HealthBarsContainer.healthBar = p.UnitFrame.healthBar
    p.UnitFrame.HealthBarsContainer.SetHeight = function(self, h) self.height = h end
    p.UnitFrame.healthBar.selectedBorder = p.UnitFrame.healthBar:CreateTexture()
    plates[u] = p
  end
  ns.db.target.height = 22
  fire("NAME_PLATE_UNIT_ADDED", "nameplate16")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate17")
  local t, f = plates.nameplate16.UnitFrame.lensTarget, plates.nameplate17.UnitFrame.lensTarget
  check(t and t.edges[1].shown and t.left.shown and t.right.shown and not t.top.shown, "target gets a border and arrows at each end")
  check(t.inner[1].shown and t.outer[4].shown and t.outer[1].color[1] == 0, "target border has a black outline inside and out")
  check(plates.nameplate16.UnitFrame.HealthBarsContainer.height == 22, "target bar is taller")
  check(plates.nameplate16.UnitFrame.healthBar.selectedBorder.alpha == 0, "Blizzard's target outline hidden under ours")
  check(f and f.edges[1].shown and not f.left.shown, "focus gets its border, no arrows by default")
  who.target, who.focus = nil, nil
  ns.RefreshAll()
  check(not t.edges[1].shown and not t.left.shown, "no border once it's not the target")
  ns.db.style.border = true; ns.RefreshAll()
  check(t.edges[1].shown and t.edges[1].h == nil or t.edges[1].shown, "own border on every bar")
  ns.db.style.border = false; ns.db.target.height = 0
  UnitIsUnit = realIsUnit
  WORLD.units.nameplate16, WORLD.units.nameplate17 = nil, nil
end

-- Class-coloured bars switch both ways: off is plain red, even though the game defaults to on.
ns.db.style.enemyClassBars = true; ns.UpdateCVars(); reload()
ns.db.style.enemyClassBars = false; ns.UpdateCVars()
check(CVARS.nameplateShowClassColor == "1", "class colour setting not written mid-game (it re-lays every plate tainted)")
reload()
check(CVARS.nameplateShowClassColor == "0", "enemy class colour off sets plain red bars")
ns.db.style.enemyClassBars = true; ns.UpdateCVars(); reload()
check(CVARS.nameplateShowClassColor == "1", "enemy class colour on")
ns.db.style.enemyClassBars = false; ns.UpdateCVars(); reload()

-- Health number beside the bar, compact cast layout, shield bar, presets.
do
  WORLD.units.nameplate18 = { player = true, name = "Shamage", class = "SHAMAN" }
  UnitHealthMax = function() return 500 end
  UnitGetTotalAbsorbs = function() return 120 end
  local p = C_NamePlate.GetNamePlateForUnit("nameplate18")
  local hb = p.UnitFrame.healthBar
  hb.RightText = hb:CreateFontString(); hb.LeftText = hb:CreateFontString()
  p.UnitFrame.CastBarsContainer = CreateFrame("Frame")
  local cb = CreateFrame("StatusBar")
  p.UnitFrame.CastBarsContainer.castBar = cb
  cb.Icon = cb:CreateTexture(); cb.Text = cb:CreateFontString()
  cb.HookScript = function() end
  ns.db.style.healthTextPos = "left"
  fire("NAME_PLATE_UNIT_ADDED", "nameplate18")
  local pt, vt = hb.LeftText.points[1], hb.RightText.points[1]
  check(pt and pt[1] == "RIGHT" and pt[2] == hb and pt[3] == "LEFT", "health number sits left of the bar")
  -- Blizzard anchors the value to the percent; the percent must never hang off the value.
  check(vt and vt[2] == hb.LeftText, "health value hangs off the percent, never the other way round")
  hb.RightText:SetPoint("CENTER", hb, "CENTER")
  check(hb.RightText.points[1][3] == "LEFT", "Blizzard re-anchoring the health number is undone")
  check(cb.Icon.points[1][1] == "RIGHT" and cb.Icon.points[1][3] == "LEFT", "cast icon outside the bar on the left")
  -- Pinned inside both ends of the bar (so a long name can't run past it) and centred between them.
  check(cb.Text.points[1][1] == "LEFT" and cb.Text.points[2][1] == "RIGHT" and cb.Text.justify == "CENTER",
    "spell name centred on the cast bar: " .. tostring(cb.Text.justify))
  -- Blizzard's over-absorb glow starts 4 px inside the bar's end and sticks out past it.
  local glow = hb:CreateTexture()
  hb.overAbsorbGlow = glow
  glow:SetPoint("TOPLEFT", hb, "TOPRIGHT", -4, 1)
  ns.Absorb.GlowsInside(p.UnitFrame)
  check(#glow.points == 2 and glow.points[1][1] == "TOPRIGHT" and glow.points[1][3] == "TOPRIGHT" and glow.points[1][4] == 0,
    "over-absorb glow kept inside the bar's right end")
  local sb = p.UnitFrame.lensAbsorb
  check(sb and sb.shown ~= false and sb.value == 120, "shield bar shows the absorb amount: " .. tostring(sb and sb.value))
  ns.db.style.healthTextPos = "inside"; ns.RefreshAll()
  check(hb.LeftText.points[1][3] == "RIGHT", "health number back on the bar")
  local before = ns.Profiles.Current()
  local name = ns.Profiles.FromPreset("arena")
  check(name == "Arena" and ns.Profiles.Current() == "Arena" and ns.db.icons.enemyKind == "spec" and ns.db.style.healthTextPos == "left",
    "Arena preset makes and switches to its own profile")
  check(ns.Profiles.MatchesPreset("arena"), "an untouched preset profile matches its preset")
  ns.Profiles.Use(before)
  ns.Profiles.FromPreset("arena")
  check(ns.Profiles.Current() == "Arena" and not ns.state.profiles["Arena (old)"], "pressing a preset again just switches, no copy")
  ns.db.icons.size = 41 -- the player's own change to the Arena profile
  check(not ns.Profiles.MatchesPreset("arena"), "a changed preset profile no longer matches")
  ns.Profiles.FromPreset("arena")
  check(ns.db.icons.size == 41 and not ns.state.profiles["Arena (old)"], "switching keeps your changes")
  ns.Profiles.FromPreset("arena", true)
  check(ns.state.profiles["Arena (old)"] and ns.state.profiles["Arena (old)"].icons.size == 41 and ns.db.icons.size ~= 41,
    "starting over keeps the old profile with its changes")
  ns.db.icons.size = 42
  ns.Profiles.FromPreset("arena", true)
  check(ns.state.profiles["Arena (old)"].icons.size == 42 and not ns.state.profiles["Arena (old 2)"], "one (old) copy, never numbered")
  ns.state.profiles["Arena (old)"] = nil
  ns.state.profiles["Arena (old 2)"] = ns.Profiles.PresetProfile and select(2, ns.Profiles.PresetProfile("arena"))
  local dropped = ns.Profiles.DropSameBackups()
  check(#dropped == 1 and not ns.state.profiles["Arena (old 2)"], "identical backups are tidied away")
  ns.Profiles.Use(before); ns.Profiles.Delete("Arena"); ns.Profiles.Delete("Arena (old)")
  check(ns.Profiles.Current() == before, "previous profile kept")
  local bname, blitz = ns.Profiles.PresetProfile(ns.DEFAULT_PRESET)
  check(bname == "Default" and blitz.style.texture == "lensedge" and blitz.style.plateWidth == 185 and blitz.style.font == "tektur", "new installs start on the Default preset")
  local _, b1 = ns.Profiles.PresetProfile("blitz")
  b1.target.arrowColor.r = 0
  local _, b2 = ns.Profiles.PresetProfile("blitz")
  check(b2.target.arrowColor.r > 0.8, "editing a preset profile's colour leaves the preset alone")
  -- Match BG Lens: its active profile's bar texture and font are used, and followed live.
  LensBattlegroundsDB = { active = "Main", profiles = { Main = { appearance = { barTexture = "lensflat", font = "Inter SemiBold" } } } }
  ns.db.style.matchBGLens = true
  check(ns.Style.BarTextureKey() == "lensflat" and ns.Style.FontKey() == "inter", "match BG Lens uses its bar and font")
  LensBattlegroundsDB.profiles.Main.appearance.font = "Lens Bold"
  check(ns.Style.FontKey() == "lens", "match BG Lens follows changes made in BG Lens")
  do -- Plates already on screen are restyled when the look changes in BG Lens, and only then.
    local appearance, real, redone = LensBattlegroundsDB.profiles.Main.appearance, ns.RefreshAll, 0
    ns.RefreshAll = function() redone = redone + 1 end
    ns.Style.CheckSync() redone = 0
    ns.Style.CheckSync()
    check(redone == 0, "sync: nothing changed, nothing redone")
    appearance.barTexture = "lenssoft"
    ns.Style.CheckSync() ns.Style.CheckSync()
    check(redone == 1, "sync: a new bar in BG Lens restyles the plates once")
    appearance.barTexture = ""
    ns.Style.CheckSync()
    check(redone == 2 and ns.Style.BarTextureKey() == "blizzard", "sync: BG Lens's Blizzard meter gives Blizzard's bar")
    appearance.barTexture, appearance.font = "Gone Texture", "Gone Font"
    check(ns.Style.BarTextureKey() == "blizzard" and ns.Style.FontKey() == "blizzard", "sync: a missing texture or font draws Blizzard's, as in BG Lens")
    LensBattlegroundsDB.profiles.Other = { appearance = { barTexture = "lensflat", font = "Tektur Bold" } }
    LensBattlegroundsDB.active = "Other"
    redone = 0 ns.Style.CheckSync()
    check(redone == 1, "sync: another BG Lens profile restyles the plates")
    appearance = LensBattlegroundsDB.profiles.Other.appearance
    appearance.matchLensPlates = true
    local state = ns.Style.SyncState()
    check(state.leader == "bglens" and state.fontName == "Tektur Bold", "sync state: both on, BG Lens leads")
    ns.db.style.matchBGLens = false
    check(ns.Style.SyncState().leader == "lensplates", "sync state: only BG Lens syncing, Lens Plates leads")
    appearance.matchLensPlates = false
    check(ns.Style.SyncState().leader == nil and ns.Style.SyncState().installed, "sync state: both off, nobody leads")
    redone = 0 ns.Style.CheckSync()
    check(redone == 0, "sync: off, BG Lens changes are ignored")
    ns.RefreshAll = real
  end
  ns.db.style.matchBGLens = false
  check(ns.Style.FontKey() == ns.db.style.font, "match off uses the profile's own font")
  LensBattlegroundsDB = nil
  WORLD.units.nameplate18 = nil
end

-- Every preset setting is a real setting of the right type.
do
  local bad = {}
  local all = {}
  for _, p in ipairs(ns.PRESETS) do all[#all + 1] = p end
  for _, p in ipairs(ns.DEFAULT_PRESETS) do all[#all + 1] = p end
  for _, preset in ipairs(all) do
    for path, value in pairs(preset.set) do
      local t = ns.defaults
      for part in path:gmatch("[^%.]+") do if type(t) == "table" then t = t[part] else t = nil end end
      if type(t) ~= type(value) then bad[#bad + 1] = preset.key .. ":" .. path end
    end
  end
  check(#bad == 0, "preset settings all exist: " .. table.concat(bad, ", "))
end

-- Ghosts: invisible teammates keep a plate; their name and icon are hidden.
WORLD.units.nameplate10 = { player = true, friend = true, ghost = true, name = "Penance", class = "PRIEST", role = "HEALER" }
ns.db.healer.where = "always"; ns.db.style.hideGhosts = true
fire("NAME_PLATE_UNIT_ADDED", "nameplate10")
check(PLATES.nameplate10.UnitFrame.name.alpha == 0 and not PLATES.nameplate10.UnitFrame.lensHolder.icon.shown, "ghost's name and icon hidden")
WORLD.units.nameplate10.ghost = false; ns.RefreshUnit("nameplate10")
check(PLATES.nameplate10.UnitFrame.name.alpha == 1 and PLATES.nameplate10.UnitFrame.lensHolder.icon.shown, "back when alive")
WORLD.units.nameplate10 = nil; ns.db.healer.where = "pvp"

-- Personal resource display: never touched.
WORLD.units.nameplate9 = { player = true, friend = true, self = true, name = "Davethemage", class = "MAGE" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate9")
check(PLATES.nameplate9.UnitFrame.healthBar.alpha == 1 and not PLATES.nameplate9.UnitFrame.name.font, "own plate left alone (bar shown, font untouched)")
WORLD.units.nameplate9 = nil

-- Test mode shows samples anywhere.
WORLD.units.nameplate3.carrier = nil
CVARS.nameplateShowFriendlyNpcs = "0"
local namesOnlyBefore = CVARS.nameplateShowOnlyNameForFriendlyPlayerUnits
SlashCmdList.LENSPLATES("test")
check(PLATES.nameplate3.UnitFrame.lensHolder.icon.shown, "test mode shows samples in city")
check((PLATES.nameplate3.UnitFrame.lensHolder.icon.tex.atlas or ""):find("mage"), "test mode keeps the real class (mage), samples only fill gaps")
-- Blizzard's plate frames listen to these two: test mode must never write them mid-game.
check(CVARS.nameplateShowOnlyNameForFriendlyPlayerUnits == namesOnlyBefore, "test mode leaves names-only allies alone (no cast bar taint)")
check(CVARS.nameplateShowFriendlyNpcs == "0", "test mode leaves friendly NPC plates to the game's switch (no cast bar taint)")
do
  WORLD.units.nameplate16 = { friend = true, name = "PvP Training Dummy" }
  local realIsUnit = UnitIsUnit
  UnitIsUnit = function(a, b) if b == "target" then return a == "nameplate16" end return realIsUnit(a, b) end
  local tinted
  local p = C_NamePlate.GetNamePlateForUnit("nameplate16")
  p.UnitFrame.healthBar.SetStatusBarColor = function(self, r, g, b) tinted = { r, g, b } end
  fire("NAME_PLATE_UNIT_ADDED", "nameplate16")
  check(tinted and tinted[1] > 0.8 and tinted[2] < 0.2, "test mode: a targeted friendly dummy is drawn as an enemy")
  UnitIsUnit = realIsUnit
  WORLD.units.nameplate16 = nil
end
do
  WORLD.units.nameplate15 = { player = true, friend = true, name = "Gronckowski", class = "DEATHKNIGHT" }
  local realIsUnit = UnitIsUnit
  UnitIsUnit = function(a, b) if b == "target" then return a == "nameplate15" end return realIsUnit(a, b) end
  local tinted
  local p = C_NamePlate.GetNamePlateForUnit("nameplate15")
  p.UnitFrame.healthBar.SetStatusBarColor = function(self, r, g, b) tinted = { r, g, b } end
  fire("NAME_PLATE_UNIT_ADDED", "nameplate15")
  check(p.UnitFrame.healthBar.alpha == 1 and tinted and tinted[1] > 0.8 and tinted[2] < 0.2, "test mode: targeted ally drawn as an enemy (red bar shown)")
  check(not (PLATES.nameplate15.UnitFrame.lensHolder.number and PLATES.nameplate15.UnitFrame.lensHolder.number.shown), "test mode: no arena number unless the Arena page is open")
  ns.previewTab = "arena"; ns.RefreshAll()
  check(PLATES.nameplate15.UnitFrame.lensHolder.number and PLATES.nameplate15.UnitFrame.lensHolder.number.shown, "test mode on the Arena page: targeted ally gets an arena number")
  ns.previewTab = "names"; ns.RefreshAll()
  check(not PLATES.nameplate15.UnitFrame.lensHolder.number.shown, "test mode: leaving the Arena page hides the sample arena numbers")
  ns.previewTab = nil; ns.RefreshAll()
  check(PLATES.nameplate15.UnitFrame.lensCastSample and PLATES.nameplate15.UnitFrame.lensCastSample.shown, "test mode: sample cast bar on the target's plate")
  -- The preview should honour the same resolved width, height and alignment as the live bar.
  local castSettings = ns.db.cast
  local oldWidth, oldHeight, oldAlign = castSettings.width, castSettings.height, castSettings.textAlign
  castSettings.width, castSettings.height, castSettings.textAlign = 124, 18, "LEFT"
  ns.Cast.Apply(p, "nameplate15", { isEnemy = true })
  local preview = p.UnitFrame.lensCastSample
  local live = p.UnitFrame.CastBarsContainer.castBar
  check(preview.points[1][4] == -62 and preview.points[2][4] == 62 and live.lensWidth == 124,
    "cast preview respects the configured live width")
  check(live.lensHeight == 18 and preview.text.points[1][1] == "LEFT" and preview.text.points[1][2] == preview.lensGap.fill
    and preview.lensGap.points[1][4] == 3,
    "cast preview shares live height setting and text placement")
  check(preview.target and preview.target.shown == castSettings.showTarget,
    "cast preview honours cast target visibility")
  castSettings.width, castSettings.height, castSettings.textAlign = oldWidth, oldHeight, oldAlign
  ns.Cast.Apply(p, "nameplate15", { isEnemy = true })
  -- Its second cast gets kicked by you, in each of the looks.
  local tick, errs = preview.scripts.OnUpdate, #(ns.state.errors or {})
  preview.GetWidth = preview.GetWidth or function() return 100 end
  for _, mode in ipairs({ "icon", "under", "end", "bar", "off" }) do
    castSettings.whoKicked, preview.t = mode, 0
    tick(preview, 2.5 * 1.7 + 0.1)
    local k = preview.lensKicker
    check(preview.lensKicked and not preview.timer.shown and ((mode ~= "bar" and mode ~= "off") == (k ~= nil and k.shown)),
      "cast preview: kicked look, " .. mode)
    tick(preview, 1.5)
    check(not preview.lensKicked and preview.text.text == "Shadow Bolt" and not (k and k.shown), "cast preview: running again after " .. mode)
  end
  castSettings.whoKicked = "icon"
  check(#(ns.state.errors or {}) == errs, "cast preview: no errors")
  check(PLATES.nameplate15.UnitFrame.lensAbsorb == nil or (PLATES.nameplate15.UnitFrame.lensAbsorb.value == 0.3), "test mode: sample shield on the plate")
  UnitIsUnit = realIsUnit
  WORLD.units.nameplate15 = nil
end
-- 0.3.72: the target stands for the settings page that is open.
do
  WORLD.units.nameplate17 = { friend = true, name = "PvP Training Dummy" }
  local realIsUnit, realTime = UnitIsUnit, GetTime
  UnitIsUnit = function(a, b) if b == "target" then return a == "nameplate17" end return realIsUnit(a, b) end
  local p = C_NamePlate.GetNamePlateForUnit("nameplate17")
  ns.previewTab = "totems"
  local clock = 0
  GetTime = function() return clock end
  fire("NAME_PLATE_UNIT_ADDED", "nameplate17")
  local t = p.UnitFrame.lensHolder.totem
  check(t and t.shown and (t.tex.texture or ""):find("Psyfiend"), "test mode, Totems page: target is a Psyfiend")
  check(t.cd and t.cd.shown, "test mode, Totems page: Psyfiend shows its time left")
  check(ns.db.totems.glowWhich == "all" and t.glow.shown, "totem glow: Psyfiend glows")
  ns.db.totems.glowWhich = "off"
  ns.RefreshAll()
  check(not t.glow.shown, "totem glow off: no glow")
  ns.db.totems.glowWhich = "all"
  ns.RefreshAll()
  check(not p.UnitFrame.lensHolder.icon.shown, "test mode, Totems page: no class icon on the totem")
  check(not (p.UnitFrame.lensCastSample and p.UnitFrame.lensCastSample.shown), "test mode, Totems page: no sample cast on the totem")
  clock = ns.TEST_TOTEM_SECONDS * 2
  ns.RefreshAll()
  check(t.shown and t.sample and t.sample.shown and (t.sample.icon.texture or ""):find("Grounding"), "test mode, Totems page: Grounding buff with its glow")
  check(t.sample.glow.shown and t.glow.shown, "totem glow all: Grounding glows (own colour on top)")
  ns.db.totems.glowWhich = "important"
  clock = ns.TEST_TOTEM_SECONDS * 3
  ns.RefreshAll()
  check(t.shown and not t.glow.shown, "totem glow important only: Healing Stream totem has no glow")
  ns.db.totems.glowWhich = "all"
  ns.RefreshAll()
  check(t.glow.shown, "totem glow all: Healing Stream totem glows")
  clock = ns.TEST_TOTEM_SECONDS * 2
  ns.RefreshAll()
  ns.db.totems.important = false
  ns.RefreshAll()
  check(not t.sample.shown, "test mode, Totems page: important buffs off hides the Grounding sample")
  ns.db.totems.important = true
  ns.previewTab = "bgs"
  ns.RefreshAll()
  check(not t.shown and p.UnitFrame.lensHolder.icon.shown, "test mode, Battlegrounds page: target is a player again, with a carrier icon")
  ns.previewTab = nil
  ns.RefreshAll()
  UnitIsUnit, GetTime = realIsUnit, realTime
  WORLD.units.nameplate17 = nil
end
SlashCmdList.LENSPLATES("test")
check(CVARS.nameplateShowOnlyNameForFriendlyPlayerUnits == namesOnlyBefore, "test mode off: allies still names only")
check(CVARS.nameplateShowFriendlyNpcs == "0", "test mode off: friendly NPC plates untouched")
CVARS.nameplateShowFriendlyNpcs = "1"
ns.db.style.hideFriendlyNpcs = true
SlashCmdList.LENSPLATES("test")
check(CVARS.nameplateShowFriendlyNpcs == "1", "hide friendly NPC plates waits for /reload (no live write)")
SlashCmdList.LENSPLATES("test")
reload()
check(CVARS.nameplateShowFriendlyNpcs == "0", "hide friendly NPC plates applies at /reload")
ns.db.style.hideFriendlyNpcs = false
ns.Style.UpdateCVars(); ns.ApplyCVars()
check(CVARS.nameplateShowFriendlyNpcs == "0", "hide friendly NPC plates off: still no live write")
reload()
check(CVARS.nameplateShowFriendlyNpcs == "1", "hide friendly NPC plates off gives the player's setting back at /reload")
CVARS.nameplateShowFriendlyNpcs = nil
do
  -- Plate width back to 0 lets Blizzard size the plates again; tiny widths are clamped.
  local sizes, restored = {}, 0
  local realSize, realDriver, realReg = C_NamePlate.SetNamePlateSize, NamePlateDriverFrame, CVarCallbackRegistry
  C_NamePlate.SetNamePlateSize = function(w, h) sizes[#sizes + 1] = w end
  CVarCallbackRegistry = { GetCVarNumberOrDefault = function() return 2 end }
  NamePlateDriverFrame = { GetNamePlateScale = function() return { horizontal = 1, vertical = 1 } end,
    GetNamePlateHeight = function() return 40 end, GetNamePlateWidth = function() return 110 end,
    UpdateNamePlateSize = function() restored = restored + 1 end }
  local ns = LensPlates
  ns.db.style.plateWidth = 5
  ns.Style.ApplyWidth()
  check(sizes[#sizes] == 60, "plate width never set below 60")
  ns.db.style.plateWidth = 0
  ns.Style.ApplyWidth()
  check(sizes[#sizes] == 110, "plate width 0 puts Blizzard's size back")
  check(restored == 0, "Blizzard's UpdateNamePlateSize is never called from our code")
  C_NamePlate.SetNamePlateSize, NamePlateDriverFrame, CVarCallbackRegistry = realSize, realDriver, realReg
end
do
  -- Audit 0.3.58: realm names wait for /reload (Blizzard listens to that setting).
  local ns = LensPlates
  check(ns.RELOAD_CVARS.nameplateShowFriendlyRealmName == true, "ally realm setting is logout-only")
  -- Errors carry version and time, and the same error is stored once.
  ns.state.errors = {}
  ns.LogError("Test", "boom")
  ns.LogError("Test", "boom")
  check(#ns.state.errors == 1 and ns.state.errors[1]:find("^%[") and ns.state.errors[1]:find("Test: boom", 1, true),
    "errors are stamped and not repeated")
  ns.state.errors = {}
  -- Korean/Chinese clients keep Blizzard's font instead of our Latin-only ones.
  -- The game's language is read once at load (tests/translations.py loads a Chinese client in full).
  ns.Style.usesNativeFont = true
  check(ns.Style.FontPath("lens") == nil and ns.Style.FontPath("arialn") == nil, "no Latin-only font on Korean clients")
  ns.Style.usesNativeFont = false
  check(ns.Style.FontPath("lens") ~= nil, "Lens font on English clients")
  check(ns.Style.FontPath("saira"):find("Tektur") and ns.Style.FontPath("atkinson"):find("IBMPlexSansCondensed")
    and ns.Style.FontPath("friz") == nil, "fonts without Russian letters fall back to their replacements")
  check(ns.Style.FontPath("ptsans"):find("RobotoCondensed") and ns.Style.FontPath("PT Sans Narrow Bold"):find("RobotoCondensed"),
    "old PT Sans settings draw Roboto Condensed")
end
do
  -- Blizzard re-sets its bar atlas on every layout pass; our texture must come back.
  local bar = CreateFrame("StatusBar")
  local fill = CreateFrame("Frame"):CreateTexture()
  local set
  fill.SetTexture = function(self, p) set = p end
  fill.SetAtlas = function(self, a) set = a end
  bar.SetStatusBarTexture = function(self, p) set = p end
  bar.barTexture = fill
  LensPlates.Style.SetBarTextureForTest(bar, "Interface\\Buttons\\WHITE8X8")
  fill:SetAtlas("UI-HUD-CoolDownManager-Bar", true)
  check(set == "Interface\\Buttons\\WHITE8X8", "bar texture kept after Blizzard sets its atlas")
  LensPlates.Style.SetBarTextureForTest(bar, nil)
  check(set == "UI-HUD-CoolDownManager-Bar", "Blizzard's bar art back when the texture is Blizzard default")
end
do
  -- Dragging a slider down to 0 passes through tiny values: plates must never vanish, and 0
  -- gives the player's own setting back.
  local ns = LensPlates
  CVARS.nameplateNotSelectedAlpha = "0.5"
  ns.db.style.nonTargetAlpha = 5; ns.UpdateCVars()
  check(CVARS.nameplateNotSelectedAlpha == "0.30", "other plates' opacity never below 30%")
  ns.db.style.nonTargetAlpha = 0; ns.UpdateCVars()
  check(CVARS.nameplateNotSelectedAlpha == "0.5", "opacity 0 gives your own setting back")
  ns.db.style.targetScale = 5; ns.UpdateCVars()
  check(CVARS.nameplateSelectedScale == "0.80", "target size never below 80%")
  ns.db.style.targetScale = 0; ns.UpdateCVars()
  check(#ns.cvarLog > 0, "game setting changes are logged for /lensplates cvars")
end
do
  -- Blizzard sizes nameplate text with SetTextHeight; our size must win over it.
  local t = CreateFrame("Frame"):CreateFontString()
  local heights = {}
  t.SetTextHeight = function(self, h) heights[#heights + 1] = h end
  LensPlates.KeepTextHeight(t, 15)
  t:SetTextHeight(9) -- Blizzard's layout pass
  check(heights[#heights] == 15, "text size kept after Blizzard sets its text height")
  LensPlates.KeepTextHeight(t, nil)
  t:SetTextHeight(9)
  check(heights[#heights] == 9, "text size back to Blizzard's when set to 0")
end

-- New options: NPC name size, NPC names only on target, CVar-backed options, health text bits.
local bits = {}
C_CVar.SetCVarBitfield = function(n, i, v) bits[n .. i] = v end
C_CVar.GetCVarBitfield = function(n, i) return bits[n .. i] or false end
WORLD.units.nameplate8 = { name = "Dummy" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate8")
ns.db.style.npcNameSize = 9; ns.db.style.hideNpcNames = true
ns.db.style.targetScale = 150; ns.db.style.hideFriendlyNpcs = true; ns.db.style.healthText = "percent"
ns.UpdateCVars(); ns.RefreshAll()
local dn8 = PLATES.nameplate8.UnitFrame.name
check(TextSize(dn8) == 9, "NPC name size applies")
check(dn8.alpha == 0, "NPC name hidden when not targeted")
check(C_CVar.GetCVar("nameplateSelectedScale") == "1.50", "target size CVar set")
reload()
check(C_CVar.GetCVar("nameplateShowFriendlyNpcs") == "0", "friendly NPC CVar set at /reload")
do -- Stacking: which plates stack, spacing, and stacking by the bar only.
  Enum.NamePlateStackType = Enum.NamePlateStackType or { Enemy = 0, Friendly = 1 }
  CVARS.nameplateOverlapV = "1.10"
  ns.db.style.stackFriends = true; ns.db.style.overlapV = 20; ns.db.style.stackBy = "bar"
  local p = PLATES.nameplate8
  local bounds
  p.UnitFrame.HealthBarsContainer = p.UnitFrame.HealthBarsContainer or CreateFrame("Frame")
  p.SetStackingBoundsFrame = function(self, f) bounds = f end
  ns.UpdateCVars(); ns.RefreshAll()
  check(bits["nameplateStackingTypes1"] == true and bits["nameplateStackingTypes0"] == true, "enemy and friendly stacking on")
  check(CVARS.nameplateOverlapV == "0.50", "stacking spacing set, never below half a plate")
  check(bounds and bounds == p.UnitFrame.HealthBarsContainer, "plates stack by the health bar")
  ns.db.style.stackFriends = false; ns.db.style.overlapV = 0; ns.db.style.stackBy = "plate"
  ns.UpdateCVars(); ns.RefreshAll()
  check(bits["nameplateStackingTypes1"] == false, "friendly stacking off")
  check(CVARS.nameplateOverlapV == "1.10", "spacing 0 gives Blizzard's back")
  check(bounds == p, "stacking zone back to the whole plate")
end
reload()
check(bits["nameplateInfoDisplay1"] == true and not bits["nameplateInfoDisplay2"], "health text percent only")
ns.db.style.npcNameSize = 0; ns.db.style.hideNpcNames = false
ns.db.style.targetScale = 0; ns.db.style.hideFriendlyNpcs = false; ns.db.style.healthText = "blizzard"
ns.UpdateCVars(); reload(); ns.RefreshAll()
check(dn8.alpha == 1 and bits["nameplateInfoDisplay1"] == false and CVARS.nameplateShowFriendlyNpcs ~= "0", "options off restore names, bits and CVars")
WORLD.units.nameplate8 = nil

-- Profiles: new copies the current one, switching changes ns.db, export/import round-trips,
-- bad strings are refused, delete falls back to Default.
local P = ns.Profiles
ns.db.arena.size = 23
check(P.New("Arena") and P.Current() == "Arena" and ns.db.arena.size == 23, "new profile copies current settings")
ns.db.arena.size = 30
P.Use("Default")
check(ns.db.arena.size == 23, "switching profile switches settings")
P.Use("Arena")
local str = P.Export()
check(str:find("^LensPlates1:{") ~= nil, "export string")
local ok, name = P.Import(str, "Arena")
check(ok and name == "Arena 2" and ns.db.arena.size == 30 and P.Current() == "Arena 2", "import round-trips into a new profile")
check(not P.Import("LensPlates1:{arena={size=os.exit()}}"), "code in an import string is refused")
check(not P.Import("hello"), "non-profile string refused")
local ok2 = P.Import('LensPlates1:{arena={size="big",mode="prefix"},bogus=1}', "Weird")
check(ok2 and ns.db.arena.size == ns.defaults.arena.size and ns.db.arena.mode == "prefix" and ns.db.bogus == nil, "wrong types and unknown keys are dropped")
P.Delete("Weird"); P.Delete("Arena 2"); P.Delete("Arena")
check(P.Current() == "Default" and #P.List() == 1, "deleting falls back to Default")

-- Options window: builds, every row becomes a control, settings write by path, tabs reset.
MinimalSliderWithSteppersMixin = { Label = { Right = 1 }, Event = { OnValueChanged = 1 } }
UISpecialFrames = {}
local registered, opened = {}, nil
Settings = {
  RegisterCanvasLayoutCategory = function(frame, name) local c = { ID = name, frame = frame } registered[#registered + 1] = c return c end,
  RegisterCanvasLayoutSubcategory = function(parent, frame, name) local c = { ID = name, frame = frame, parent = parent } registered[#registered + 1] = c return c end,
  RegisterAddOnCategory = function(c) registered.addon = c end,
  OpenToCategory = function(id) opened = id end,
}
ColorPickerFrame = nil
check(ns.Options.Build() == true, "settings pages register: " .. tostring((ns.state.errors or {})[1]))
check(#registered == #ns.Options.TABS and registered.addon == registered[1] and registered[1].ID == "Lens Plates",
  "one page per tab under Options > AddOns > Lens Plates")
check(ns.Options.Open("cast") == true and opened == "Cast bars", "/lensplates opens the settings on a page")
do
  -- In combat the game blocks opening its options window: wait for combat to end.
  local realCombat = InCombatLockdown
  opened = nil
  InCombatLockdown = function() return true end
  check(ns.Options.Open("names") == true and opened == nil, "/lensplates in combat doesn't open the settings (blocked action)")
  InCombatLockdown = realCombat
  fire("PLAYER_REGEN_ENABLED")
  check(opened == "Names", "settings open once combat ends")
  opened = nil
  fire("PLAYER_REGEN_ENABLED")
  check(opened == nil, "only once")
end
local rows = 0
for _, tab in ipairs(ns.Options.TABS) do
  for _, row in ipairs(tab.rows) do if (row[1] or row.profile) and not (row.when and not row.when()) then rows = rows + 1 end end
end
check(#ns.Options.controls == 0, "settings pages are not built until they are opened")
for _, tab in ipairs(ns.Options.TABS) do ns.Options.Page(tab.key) end
check(#ns.Options.controls == rows and rows > 50, "every option row has a working control (" .. rows .. ")")
do
  -- A dropdown pick runs its change after Blizzard's menu has closed, never inside it.
  local realAfter, later = C_Timer.After, nil
  C_Timer.After = function(_, fn) later = fn end
  local before = ns.db.style.healthText
  local refreshed = 0
  local realRefresh = ns.RefreshAll
  ns.RefreshAll = function(...) refreshed = refreshed + 1 return realRefresh(...) end
  ns.Options.SetValueAfterMenu("style.healthText", "both")
  check(ns.db.style.healthText == "both" and refreshed == 0 and later, "dropdown pick waits for the menu to close")
  later()
  check(refreshed == 1, "then applies")
  ns.RefreshAll, C_Timer.After = realRefresh, realAfter
  ns.Options.SetValue("style.healthText", before)
end
ns.Options.SetValue("target.borderColor.r", 0.5)
check(ns.db.target.borderColor.r == 0.5, "nested setting writes")
ns.Options.SetValue("style.nameSize", 18)
for _, tab in ipairs(ns.Options.TABS) do if tab.key == "names" then ns.Options.ResetTab(tab) end end
check(ns.db.style.nameSize == 14 and ns.db.target.borderColor.r == 0.5, "reset only touches its own tab")
for _, tab in ipairs(ns.Options.TABS) do
  local page = ns.Options.Page(tab.key)
  page:Show(); page.scripts.OnShow(page)
  page.OnDefault()
  page:Hide(); page.scripts.OnHide(page)
end
ns.db.cast.texture = "lensflat"
do local page = ns.Options.Page("cast") page:Show() page.scripts.OnShow(page) end
do
  -- The pages were sorted anew in 0.5.7: every setting is on exactly one of them.
  local seen, twice, n = {}, nil, 0
  for _, tab in ipairs(ns.Options.TABS) do for _, row in ipairs(tab.rows) do if row[1] then
    if seen[row[1]] then twice = row[1] end
    seen[row[1]] = true n = n + 1
  end end end
  local missing
  for group, settings in pairs(ns.defaults) do for key in pairs(settings) do
    if not seen[group .. "." .. key] and not (group == "style" and key == "enabled") then missing = group .. "." .. key end
  end end
  check(n == 187 and not twice and not missing, "every setting is on one page (" .. n .. ", twice: " .. tostring(twice) .. ", missing: " .. tostring(missing) .. ")")
  check(ns.Options.Page("bgs") == ns.Options.Page("matches") and ns.Options.Page("auras") == ns.Options.Page("control"), "old page names open the page they went to")
  -- The preview draws an arena enemy, a flag carrier and a teammate side by side.
  local page = ns.Options.Page("matches") page:Show() page.scripts.OnShow(page)
  check(page.preview.carrier and page.preview.enemy.number.shown and not page.preview.carrier.number.shown, "arena and battlegrounds page previews both")
  page:Hide() page.scripts.OnHide(page)
  -- Links: the address goes in a box to copy.
  local realShow, realDialogs, shown = StaticPopup_Show, StaticPopupDialogs, nil
  StaticPopupDialogs = {}
  StaticPopup_Show = function(which) shown = which end
  ns.Options.ShowLink("BG Lens", "https://www.curseforge.com/wow/addons/lens-bg")
  local text
  local box = { SetMaxLetters = function() end, SetText = function(_, t) text = t end, HighlightText = function() end, SetFocus = function() end, GetText = function() return text end }
  StaticPopupDialogs.LENSPLATES_LINK.OnShow({ editBox = box })
  check(shown == "LENSPLATES_LINK" and text == "https://www.curseforge.com/wow/addons/lens-bg", "a link button shows the address to copy")
  text = "typed over"
  StaticPopupDialogs.LENSPLATES_LINK.EditBoxOnTextChanged(box)
  check(text == "https://www.curseforge.com/wow/addons/lens-bg", "typing over a link puts it back")
  StaticPopup_Show, StaticPopupDialogs = realShow, realDialogs
end
check(#(ns.state.errors or {}) == 0, "no errors building tabs and previews: " .. tostring((ns.state.errors or {})[1]))
ns.Options.SetValue("target.borderColor.r", 1)
-- Edit on screen: the same settings in a small window; changes reach the real plates.
do
  local before = #ns.Options.controls
  check(ns.Options.OpenLive("icons") == true, "on-screen editor opens: " .. tostring((ns.state.errors or {})[1]))
  local live = ns.Options.Live()
  check(live and live.shown and live.tab.key == "icons", "on-screen editor shows the icons page")
  check(#ns.Options.controls > before, "on-screen editor has working controls")
  ns.Options.OpenLive("names")
  check(live.tab.key == "names", "on-screen editor switches page")
  ns.Options.SetValue("style.nameSize", 20)
  check(ns.db.style.nameSize == 20, "on-screen edit writes the setting")
  ns.Options.SetValue("style.nameSize", 14)
  SlashCmdList.LENSPLATES("edit")
  check(not live.shown, "/lensplates edit toggles the on-screen editor")
  check(#(ns.state.errors or {}) == 0, "no errors in the on-screen editor: " .. tostring((ns.state.errors or {})[1]))
end

do -- For other addons (BG Lens): sample plates drawn by the settings preview's own code.
  local api = LensPlates.API
  check(api and api.version == 1, "public API is there")
  local holder = CreateFrame("Frame", nil, UIParent)
  local enemy, ally = api.CreateSamplePlate(holder), api.CreateSamplePlate(holder)
  check(api.DrawSamplePlate(enemy, "enemy") == true and api.DrawSamplePlate(ally, "ally") == true,
    "sample plates draw: " .. tostring((ns.state.errors or {})[1]))
  check(enemy.name.text == "Bladefury" and ally.name.text == "Healbot", "sample plates carry the sample names")
  check(api.DrawSamplePlate({}, "enemy") == false, "a bad plate is refused, not an error")
  local saved = { ns.db.style.texture, ns.db.style.font, ns.db.style.matchBGLens }
  ns.db.style.texture, ns.db.style.font, ns.db.style.matchBGLens = "lenssoft", "robotocond", false
  local look = api.Look()
  check(look.texture == "Interface\\AddOns\\LensPlates\\Media\\LensSoft" and look.textureName == "Lens Soft", "API look: own texture by path and name")
  check(look.font and look.font:find("RobotoCondensed") and look.fontName == "Roboto Condensed Bold" and look.syncing == false, "API look: own font by path and name")
  ns.db.style.texture, ns.db.style.font = "blizzard", "blizzard"
  look = api.Look()
  check(look.texture == nil and look.font == nil and look.textureName == "Blizzard default", "API look: Blizzard's bar and font are nil")
  ns.db.style.texture, ns.db.style.font, ns.db.style.matchBGLens = saved[1], saved[2], saved[3]
  check(#(ns.state.errors or {}) == 0, "no errors drawing sample plates: " .. tostring((ns.state.errors or {})[1]))
end

do -- Visibility: lighter empty bar and brighter fill, both off at 0.
  local bar = CreateFrame("StatusBar")
  bar.barTexture = bar:CreateTexture()
  LensPlates.Style.SetBarLightForTest(bar, 30, 15, nil)
  check(bar.lensShade and bar.lensShade.shown and bar.lensLight and bar.lensLight.shown, "empty bar shade and bar light shown")
  LensPlates.Style.SetBarLightForTest(bar, 0, 0)
  check(not bar.lensShade.shown and not bar.lensLight.shown, "both gone at 0")
  LensPlates.Style.SetBarLightForTest(bar, 0, 0, nil, true)
  check(bar.lensShade.shown and bar.lensShade.color[4] == 1 and bar.lensShade.color[1] < 0.1, "solid empty bar is opaque and dark")
  LensPlates.Style.SetBarLightForTest(bar, 0, 0)
end

do -- Spell target under the cast bar, uncut.
  local bar = CreateFrame("StatusBar")
  bar.Text = bar:CreateFontString(); bar.CastTargetNameText = bar:CreateFontString()
  LensPlates.Cast.SetTargetPlaceForTest(bar, "right")
  local pt = bar.CastTargetNameText.points[1]
  check(pt and pt[1] == "TOPRIGHT" and pt[2] == bar and pt[3] == "BOTTOMRIGHT" and #bar.CastTargetNameText.points == 1, "spell target under the bar, one anchor")
  bar.CastTargetNameText:SetPoint("LEFT", bar.Text, "RIGHT", 2, 0) -- Blizzard's layout pass
  pt = bar.CastTargetNameText.points[1]
  check(pt and pt[1] == "TOPRIGHT" and #bar.CastTargetNameText.points == 1, "spell target stays under the bar after Blizzard's layout")
end

-- 0.3.34: edits stay in a profile across switches; rename keeps settings and characters.
do
  local P = ns.Profiles
  local start = P.Current()
  check(P.New("Edit A"), "made a profile to edit")
  ns.db.icons.size = 37
  P.Use(start)
  check(ns.db.icons.size ~= 37 or start == "Edit A", "switching shows the other profile's settings")
  P.Use("Edit A")
  check(ns.db.icons.size == 37, "edits survive switching away and back")
  local ok, name = P.Rename("Edit A", "  Edit B ")
  check(ok and name == "Edit B" and P.Current() == "Edit B" and ns.db.icons.size == 37 and not ns.state.profiles["Edit A"],
    "rename keeps the settings and the character on it")
  check(not P.Rename("Edit B", start), "rename refuses a name already used")
  check(not P.Rename("Edit B", "   "), "rename refuses an empty name")
  local fb = P.Fallback()
  P.Use(fb)
  local ok2 = P.Rename(fb, fb .. " renamed")
  check(ok2 and P.Fallback() == fb .. " renamed" and P.Current() == fb .. " renamed", "renaming the default profile keeps it the default")
  P.Rename(fb .. " renamed", fb)
  check(P.Fallback() == fb, "renamed back")
  P.Use(start); P.Delete("Edit B")
  check(ns.Options.ApplyPreset and ns.Options.Confirm, "preset and delete ask before replacing a profile")
end

-- 0.3.48: role icons and healer crosses share one look: role style, shape and border.
do
  local ic = ns.db.icons
  local was = { ic.border, ic.borderSize, ic.roleStyle, ic.shape }
  local f = CreateFrame("Frame")
  local parts = { tex = f:CreateTexture(), mask = f:CreateMaskTexture(), border = f:CreateTexture(),
    borderMask = f:CreateMaskTexture(), disc = f:CreateTexture(), discMask = f:CreateMaskTexture() }
  ic.border, ic.borderSize, ic.roleStyle, ic.shape = true, 3, "dark", "square"
  check(ns.Icons.DrawRole(parts, "HEALER", 30), "healer cross drawn in the role look")
  check(parts.tex.w < 24 and parts.border:IsShown() and parts.disc:IsShown(), "dark: healer cross on a dark disc inside the border")
  ns.Icons.DrawRole(parts, "TANK", 30)
  check(parts.tex.w < 24 and parts.disc:IsShown(), "dark: tanks get the disc too")
  ic.roleStyle = "ring"
  ns.Icons.DrawRole(parts, "HEALER", 30)
  check(parts.tex.w == 24 and not parts.disc:IsShown(), "gold ring: Blizzard's icon, no disc")
  check(ns.defaults.icons.roleStyle == "ring", "gold ring is the default role style")
  ic.roleStyle = "plain"
  ns.Icons.DrawRole(parts, "TANK", 30)
  check(not parts.disc:IsShown(), "symbol only has no backdrop")
  ic.border = false
  ns.Icons.DrawRole(parts, "TANK", 30)
  check(parts.tex.w == 30 and not parts.border:IsShown(), "no border: symbol fills the icon")
  check(ns.defaults.healer.style == nil and ns.defaults.healer.border == nil, "no separate healer style or border")
  ic.border, ic.borderSize, ic.roleStyle, ic.shape = was[1], was[2], was[3], was[4]
end

-- 0.3.48: Icons page options grey out when they can't change anything.
do
  local O = ns.Options
  local ic, hl = ns.db.icons, ns.db.healer
  local was = { ic.friendly, ic.enemy, hl.enabled }
  local rows = {}
  for _, tab in ipairs(O.TABS or {}) do for _, row in ipairs(tab.rows or {}) do if row[1] then rows[row[1]] = row end end end
  if rows["icons.roleStyle"] then
    ic.friendly, ic.enemy, hl.enabled = false, false, true
    check(rows["icons.roleShow"].disabled(), "role icons on greys out with no sides ticked")
    check(not rows["icons.roleStyle"].disabled() and not rows["icons.shape"].disabled(), "style and shape stay live for the healer cross")
    hl.enabled = false
    check(rows["icons.roleStyle"].disabled() and rows["icons.shape"].disabled() and rows["icons.border"].disabled(), "nothing to draw: style, shape and border grey out")
  else
    check(false, "options rows reachable for the grey-out test")
  end
  ic.friendly, ic.enemy, hl.enabled = was[1], was[2], was[3]
end

-- 0.3.36: role icon sets; the target arrow sits in the middle of the bar.
do
  local ic = ns.db.icons
  local was = ic.roleShow
  ic.roleShow = "healtank"
  check(ns.Icons.RoleShown("TANK") and ns.Icons.RoleShown("HEALER") and not ns.Icons.RoleShown("DAMAGER") and not ns.Icons.RoleShown(nil), "healers and tanks")
  ic.roleShow = "none"
  check(not ns.Icons.RoleShown("HEALER") and not ns.Icons.RoleShown(nil), "no one gets role icons")
  ic.roleShow = "all"
  check(ns.Icons.RoleShown("DAMAGER") and ns.Icons.RoleShown(nil), "everyone, with class fallback")
  ic.roleShow = was
  check(ns.defaults.target.arrowPlace == "sides", "arrows default to each end of the bar (0.3.65)")
end

-- 0.3.38: border widths are exact screen pixels.
do
  local savedPS = GetPhysicalScreenSize
  GetPhysicalScreenSize = function() return 1920, 1080 end
  local f = { GetEffectiveScale = function() return 0.8 end }
  local one = ns.PixelSize(f, 1)
  check(math.abs(one * 1080 * 0.8 / 768 - 1) < 1e-6, "1 px border is one screen pixel at this scale")
  check(math.abs(ns.PixelSize(f, 3) - 3 * one) < 1e-6, "3 px is three screen pixels")
  GetPhysicalScreenSize = savedPS
end

-- 0.3.41: cast bar width. (The separate ally size went in 0.3.91: one size for every cast bar.)
do
  local c = ns.db.cast
  check(c.width == 0 and c.friendlyHeight == nil and c.friendlyWidth == nil, "cast bar width exists, off by default; no ally size left over")
  local plate = PLATES.nameplate1
  local bar = plate.UnitFrame.CastBarsContainer.castBar
  bar.parent = plate.UnitFrame.CastBarsContainer
  c.width = 120
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  local pt = bar.points[1]
  check(pt and pt[1] == "TOPLEFT" and pt[3] == "TOP" and pt[4] == -60, "enemy cast bar centred at its width")
  bar:SetPoint("TOPLEFT", bar.parent, "TOPLEFT", 0, 0) -- Blizzard's layout pass
  check(bar.points[1][4] == -60 and #bar.points == 2, "width survives Blizzard's layout")
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = false })
  check(bar.points[1][4] == -60, "ally cast bars use the same width")
  c.width = 0
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  check(not bar.lensWidth, "width off gives the bar back")
end

-- 0.3.42: hidden alpha on a plate never errors when placing icons.
do
  local p = PLATES.nameplate1
  local bar = ns.HealthBar(p)
  local name = p.UnitFrame.name
  local oldA, oldN, oldP = bar.GetAlpha, name.GetAlpha, name.lensPlace
  bar.GetAlpha = function() return SECRET end
  name.GetAlpha = function() return SECRET end
  name.lensPlace = "above"
  local ok, anchor = pcall(ns.Anchor, p)
  check(ok and anchor ~= nil, "icon anchor works when the bar's alpha is hidden")
  bar.GetAlpha, name.GetAlpha, name.lensPlace = oldA, oldN, oldP
end

-- 0.3.60: with the spell name inside the bar, Blizzard anchors the bar to its container's top
-- and bottom, so the container must take the height too or the bar stays tiny.
do
  local c = ns.db.cast
  local plate = PLATES.nameplate1
  local container = plate.UnitFrame.CastBarsContainer
  local bar = container.castBar
  bar.parent = container
  local oldOpts = NamePlateSetupOptions
  NamePlateSetupOptions = { castBarHeight = 8, castIconHeight = 10, spellNameInsideCastBar = true, useClassicCastBar = false }
  local oldH = c.height
  c.height = 18
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  check(bar.h == 18 and container.h == 18, "cast bar height also sizes its container")
  container:SetHeight(8) -- Blizzard's layout pass
  bar:SetHeight(8)
  check(bar.h == 18 and container.h == 18, "cast bar height survives Blizzard's layout")
  NamePlateSetupOptions.spellNameInsideCastBar = false
  container:SetHeight(18)
  check(container.h == 28, "container keeps room for the icon row when the name is under the bar")
  NamePlateSetupOptions.spellNameInsideCastBar = true
  c.height = 0
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  check(bar.h == 8 and container.h == 8, "height 0 gives Blizzard's size back")
  c.height = oldH
  NamePlateSetupOptions = oldOpts
end

-- 0.3.62: in PvP Blizzard's cast bar sizes are hidden; the height must still apply.
do
  local c = ns.db.cast
  local plate = PLATES.nameplate1
  local container = plate.UnitFrame.CastBarsContainer
  local bar = container.castBar
  bar.parent = container
  local oldOpts = NamePlateSetupOptions
  NamePlateSetupOptions = { castBarHeight = SECRET, castIconHeight = SECRET, spellNameInsideCastBar = true, useClassicCastBar = false }
  local oldH = c.height
  c.height = 22
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  container:SetHeight(SECRET) -- Blizzard's layout pass with hidden sizes
  check(bar.h == 22 and container.h == 22, "cast bar height applies when Blizzard's sizes are hidden (PvP)")
  local okd, errd = pcall(LensPlates.Cast.Diagnose)
  if not okd then print(errd) end
  check(okd, "/lensplates cast runs with hidden sizes")
  c.height = oldH
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  NamePlateSetupOptions = oldOpts
end

-- 0.3.63: the spell icon position is a choice (left, right, on the bar), not a left-only toggle.
do
  local c = ns.db.cast
  local plate = PLATES.nameplate1
  local container = plate.UnitFrame.CastBarsContainer
  local bar = container.castBar
  bar.parent = container
  bar.Icon = bar.Icon or Region and Region("Texture") or bar:CreateTexture()
  local oldOpts = NamePlateSetupOptions
  NamePlateSetupOptions = { castBarHeight = 8, castIconHeight = 10, spellNameInsideCastBar = true, useClassicCastBar = false }
  local old = c.iconPlace
  c.iconPlace = "right"
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  local pt = bar.Icon.points[1]
  check(pt and pt[1] == "LEFT" and pt[2] == bar and pt[3] == "RIGHT", "spell icon can sit right of the bar")
  c.iconPlace = "left"
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  pt = bar.Icon.points[1]
  check(pt and pt[1] == "RIGHT" and pt[3] == "LEFT", "spell icon can sit left of the bar")
  c.iconPlace = old
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  NamePlateSetupOptions = oldOpts
  check(c.iconOutside == nil, "old icon toggle is gone from the profile")
end

-- 0.3.67: cast bar font and outline of their own; Left never puts the name outside the bar.
do
  local c = ns.db.cast
  local plate = PLATES.nameplate1
  local container = plate.UnitFrame.CastBarsContainer
  local bar = container.castBar
  bar.parent = container
  bar.Text = bar.Text or bar:CreateFontString()
  bar.Icon = bar.Icon or bar:CreateTexture()
  local oldOpts = NamePlateSetupOptions
  NamePlateSetupOptions = { castBarHeight = 8, castIconHeight = 10, spellNameInsideCastBar = true, useClassicCastBar = false }
  local oF, oO, oP, oA = c.font, c.outline, c.iconPlace, c.textAlign
  c.font, c.outline, c.iconPlace, c.textAlign = "tektur", "THICKOUTLINE", "right", "LEFT"
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  check(bar.Text.font and tostring(bar.Text.font[1]):find("Tektur") and tostring(bar.Text.font[3]):find("THICKOUTLINE"),
    "cast bar text uses its own font and outline")
  local tp = bar.Text.points[1]
  check(tp and tp[1] == "LEFT" and tp[2] == bar, "Left name stays on the bar with the icon outside on the right")
  c.font, c.outline, c.iconPlace, c.textAlign = oF, oO, oP, oA
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  NamePlateSetupOptions = oldOpts
end

-- 0.3.69: icon size 0 follows the bar height, on real bars and the test-mode sample alike.
do
  local c = ns.db.cast
  local plate = PLATES.nameplate1
  local bar = plate.UnitFrame.CastBarsContainer.castBar
  bar.Icon = bar.Icon or bar:CreateTexture()
  local oS, oH = c.iconSize, c.height
  c.iconSize, c.height = 0, 24
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  check(bar.Icon.w == 24 and bar.Icon.h == 24, "icon size 0 matches a custom bar height")
  c.iconSize = 16
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
  check(bar.Icon.w == 16, "icon size setting wins")
  c.iconSize, c.height = oS, oH
  LensPlates.Cast.Apply(plate, "nameplate1", { isEnemy = true })
end

-- 0.3.73: your target's plate glides up target.lift pixels over target.liftTime, and back down.
do
  local ns = LensPlates
  WORLD.units.nameplate18 = { enemy = true, name = "Lifted" }
  local realIsUnit, realTime = UnitIsUnit, GetTime
  local targeted = false
  UnitIsUnit = function(a, b) if b == "target" then return targeted and a == "nameplate18" end return realIsUnit(a, b) end
  local clock = 100
  GetTime = function() return clock end
  local p = C_NamePlate.GetNamePlateForUnit("nameplate18")
  local uf = p.UnitFrame
  local function Y()
    local last
    for _, pt in ipairs(uf.points) do if pt[1] == "TOPLEFT" then last = pt[5] end end
    return p.lensLiftY, last
  end
  fire("NAME_PLATE_UNIT_ADDED", "nameplate18")
  check((p.lensLiftY or 0) == 0, "lift: untargeted plate stays put")
  targeted = true
  fire("PLAYER_TARGET_CHANGED")
  local drv = ns.Target.liftDriver
  check(drv.shown, "lift: targeting starts the glide")
  clock = clock + 0.2
  drv.scripts.OnUpdate(drv)
  local mid = Y()
  check(mid > 0 and mid < 10, "lift: half-way through it is part-way up (" .. tostring(mid) .. ")")
  clock = clock + 0.3
  drv.scripts.OnUpdate(drv)
  local y, pointY = Y()
  check(y == 10 and pointY == 10 and not drv.shown, "lift: ends 10px up and stops updating")
  targeted = false
  fire("PLAYER_TARGET_CHANGED")
  clock = clock + 1
  drv.scripts.OnUpdate(drv)
  check(Y() == 0, "lift: back down when no longer targeted")
  ns.db.target.lift = 0
  targeted = true
  fire("PLAYER_TARGET_CHANGED")
  check(Y() == 0 and not drv.shown, "lift 0: target stays where Blizzard puts it")
  ns.db.target.lift = 10
  fire("PLAYER_TARGET_CHANGED")
  clock = clock + 1
  drv.scripts.OnUpdate(drv)
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate18")
  check(Y() == 0, "lift: a removed plate is put back")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate18")
  check(Y() == 10 and not drv.shown, "lift: a plate that appears already targeted is lifted at once")
  targeted = false
  fire("PLAYER_TARGET_CHANGED")
  clock = clock + 1
  drv.scripts.OnUpdate(drv)
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate18")
  UnitIsUnit, GetTime = realIsUnit, realTime
  WORLD.units.nameplate18 = nil
end

-- 0.3.96 (audit fixes).
do
  local ns = LensPlates
  -- A repeated error moves to the top with a new time, so a list of old errors doesn't hide
  -- that one of them just happened again.
  ns.state.errors = {}
  ns.LogError("A", "first")
  ns.LogError("B", "second")
  ns.LogError("A", "first")
  check(#ns.state.errors == 2 and ns.state.errors[1]:find("A: first", 1, true),
    "a repeated error is stored once, as the newest")
  ns.state.errors = {}

  -- An imported profile can't carry values outside what the settings allow.
  local before = ns.Profiles.Current()
  local ok, name = ns.Profiles.Import('LensPlates1:{icons={size=99999,shape="nonsense"},target={arrowSize=-50,borderColor={r=7,g="x",b=0.5}}}', "Audit import")
  check(ok and ns.db.icons.size <= 100 and ns.db.icons.size > 0, "import: a size past its slider is pulled into range (" .. tostring(ns.db.icons.size) .. ")")
  check(ns.db.icons.shape == ns.defaults.icons.shape, "import: an unknown choice goes back to the default")
  check(ns.db.target.arrowSize > 0, "import: a negative size is pulled into range")
  local col = ns.db.target.borderColor
  check(col.r == 1 and col.g == ns.defaults.target.borderColor.g and col.b == 0.5, "import: colours kept between 0 and 1")
  ns.Profiles.Use(before)
  ns.state.profiles[name] = nil

  -- Rows that can't do anything are greyed out.
  local function Row(path)
    for _, tab in ipairs(ns.Options.TABS) do
      for _, row in ipairs(tab.rows) do if row[1] == path then return row end end
    end
  end
  local function Off(path) local row = Row(path) return row and row.disabled and row.disabled() or false end
  local was = ns.db.cast.enabled
  ns.db.cast.enabled = false
  check(Off("cast.height") and Off("cast.texture") and not Off("cast.enabled"), "cast bars off: the page's rows grey out, the switch doesn't")
  ns.db.cast.enabled = true
  check(not Off("cast.height"), "cast bars on: rows are live again")
  ns.db.cast.enabled = was
  was = ns.db.totems.enabled
  ns.db.totems.show, ns.db.totems.enabled = "all", false
  check(Off("totems.size") and not Off("totems.show"), "totems off: the page's rows grey out, which plates show doesn't")
  ns.db.totems.show = "important"
  check(not Off("totems.size") and Off("totems.enabled") and Off("totems.otherBuffs"), "important only: icons stay adjustable, switches it overrides grey out")
  ns.db.totems.enabled, ns.db.totems.show = was, "none"
  check(Off("totems.size") and not Off("totems.show") and not Off("totems.where"), "no totem plates: nothing left to style")
  ns.db.totems.show = "all"
  was = ns.db.style.border
  ns.db.style.border = false
  check(Off("style.borderSize") and Off("style.borderColor"), "bar border off: its size and colour grey out")
  ns.db.style.border = was
  local te, fe = ns.db.target.enabled, ns.db.focus.enabled
  ns.db.target.enabled, ns.db.focus.enabled = false, false
  check(Off("target.arrowSize") and Off("target.borderColor") and Off("focus.arrowColor"), "target and focus off: their rows grey out")
  ns.db.target.enabled, ns.db.focus.enabled = te, fe

  -- Which totems get a plate (1.0.1): all, important only, none.
  do
    local s = ns.db.totems
    local keep = { s.enabled, s.where, s.important, s.otherBuffs }
    s.enabled, s.where = true, "always"
    WORLD.units.nameplate31 = { name = SECRET, minion = true }
    WORLD.units.nameplate32 = { name = SECRET, minion = true, casting = SECRET }
    WORLD.units.nameplate33 = { player = true, name = "Foe", class = "DRUID" }
    local plain, cap, foe = C_NamePlate.GetNamePlateForUnit("nameplate31"), C_NamePlate.GetNamePlateForUnit("nameplate32"), C_NamePlate.GetNamePlateForUnit("nameplate33")
    for _, p in ipairs({ plain, cap, foe }) do
      p.UnitFrame.HealthBarsContainer = CreateFrame("Frame")
      p.UnitFrame.HealthBarsContainer.healthBar = p.UnitFrame.healthBar
      p.SetStackingBoundsFrame = function(self, f) self.zone = f end
    end
    for i = 31, 33 do fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
    local function Seen(p) return p.UnitFrame.HealthBarsContainer.alpha ~= 0 and p.UnitFrame.name.alpha ~= 0 end
    local function Set(show) s.show = show ns.UpdateCVars() ns.RefreshAll() end
    local t = plain.UnitFrame.lensHolder.totem
    check(Seen(plain) and Seen(cap) and t.tex.shown, "totem plates: all shown")
    s.important, s.otherBuffs = false, true
    Set("important")
    check(not Seen(plain) and not t.tex.shown and not t.border.shown and not t.glow.shown, "important only: an ordinary totem has no plate, plain icon or glow")
    check(t.shown and t.auras and t.auras.shown and t.auras.slots == 1, "important only: the important buff icon stays ready, whatever the buff options say")
    check(plain.zone == plain.UnitFrame.lensTotemZone, "important only: a hidden plate doesn't push others away")
    check(Seen(cap) and cap.UnitFrame.lensHolder.totem.tex.shown and Seen(foe), "important only: Capacitor and players keep their plates")
    s.enabled = false ns.RefreshAll()
    check(not Seen(plain) and cap.UnitFrame.lensHolder.totem.shown, "important only: works with the icon switch off")
    s.enabled = true
    WORLD.units.nameplate31.casting = SECRET ns.RefreshAll()
    check(Seen(plain) and t.tex.shown and plain.zone ~= plain.UnitFrame.lensTotemZone, "important only: a totem that starts casting gets its plate")
    WORLD.units.nameplate31.casting = nil
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate31")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate31")
    check(not Seen(plain), "important only: the next totem on that plate starts hidden")
    local real = UnitIsUnit
    UnitIsUnit = function(a, b) if b == "target" then return a == "nameplate31" end return real(a, b) end
    ns.RefreshAll()
    check(Seen(plain), "important only: the totem you target shows its plate")
    UnitIsUnit = real ns.RefreshAll()
    -- The same frame handed to a player.
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate31")
    WORLD.units.nameplate31 = { player = true, name = "Foetwo", class = "MAGE" }
    fire("NAME_PLATE_UNIT_ADDED", "nameplate31")
    check(Seen(plain) and plain.zone ~= plain.UnitFrame.lensTotemZone, "important only: a player on a totem's old frame shows")
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate31")
    WORLD.units.nameplate31 = { name = SECRET, minion = true }
    fire("NAME_PLATE_UNIT_ADDED", "nameplate31")
    local before = C_CVar.GetCVar("nameplateShowEnemyTotems")
    Set("none")
    check(not Seen(plain) and not Seen(cap) and not t.shown and Seen(foe), "none: no totem plate or icon, players untouched")
    check(C_CVar.GetCVar("nameplateShowEnemyTotems") == "0", "none: the game's own totem plates are off")
    Set("all")
    check(Seen(plain) and Seen(cap) and t.shown and t.tex.shown, "back to all: everything returns")
    check(C_CVar.GetCVar("nameplateShowEnemyTotems") == before, "back to all: the game's setting is back")
    for i = 31, 33 do fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i) WORLD.units["nameplate" .. i] = nil end
    s.enabled, s.where, s.important, s.otherBuffs = unpack(keep, 1, 4)
    ns.UpdateCVars() ns.RefreshAll()
  end

  -- Totem buffs: each option really switches its buffs off (a container's slots are fixed
  -- when it is made, so each choice of the two options gets its own).
  local s = ns.db.totems
  local keep = { s.enabled, s.important, s.otherBuffs, s.where }
  s.enabled, s.important, s.otherBuffs, s.where = true, true, true, "always"
  WORLD.units.nameplate19 = { name = "Capacitor Totem", minion = true }
  local p = C_NamePlate.GetNamePlateForUnit("nameplate19")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate19")
  local t = p.UnitFrame.lensHolder and p.UnitFrame.lensHolder.totem
  if t and t.shown then
    local function On()
      local n, slots = 0, 0
      for _, c in pairs(t.auraSets or {}) do if c and c.shown then n = n + 1 slots = c.slots or 0 end end
      return n, slots
    end
    local n, slots = On()
    check(n == 1 and slots == 2, "totem buffs: both on, one container with both kinds (" .. n .. "/" .. slots .. ")")
    s.otherBuffs = false; ns.RefreshAll()
    n, slots = On()
    check(n == 1 and slots == 1, "totem buffs: other buffs off leaves only the important ones (" .. n .. "/" .. slots .. ")")
    s.important = false; ns.RefreshAll()
    n = On()
    check(n == 0, "totem buffs: both off, nothing shown")
    s.important, s.otherBuffs = true, false; ns.RefreshAll()
    n, slots = On()
    check(n == 1 and slots == 1, "totem buffs: back on reuses the right container")
  else
    check(false, "totem plate for the buff test (" .. tostring(t and t.shown) .. ")")
  end
  s.enabled, s.important, s.otherBuffs, s.where = keep[1], keep[2], keep[3], keep[4]
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate19")
  WORLD.units.nameplate19 = nil
end

-- 0.3.97: Blizzard's unit frames are pooled. A plate loses its UnitFrame before our REMOVED
-- event runs and gets whichever frame is free for its next unit; nothing may stay behind.
do
  local st, ic, fr, tt = ns.db.style, ns.db.icons, ns.db.friends, ns.db.totems
  local keep = { st.enabled, st.border, st.borderSize, ic.enabled, ic.enemy, ic.where, ic.enemyKind, fr.hideBars, fr.where, tt.enabled, tt.where, tt.colorBar }
  st.enabled, st.border, st.borderSize = true, true, 1
  ic.enabled, ic.enemy, ic.where, ic.enemyKind = true, true, "always", "class"
  fr.hideBars, fr.where = true, "always"
  tt.enabled, tt.where, tt.colorBar = true, "always", true
  local function Unit(token, unit)
    WORLD.units[token] = unit
    local p = C_NamePlate.GetNamePlateForUnit(token)
    local uf = p.UnitFrame
    if not uf.HealthBarsContainer then
      uf.HealthBarsContainer = CreateFrame("Frame")
      uf.HealthBarsContainer.healthBar = uf.healthBar
    end
    return p, uf
  end
  local enemy = { player = true, name = "Foe", class = "DRUID" }
  local ally = { player = true, friend = true, name = "Pal", class = "MAGE" }
  local totem = { name = "Totem", minion = true }
  local pa, ufA = Unit("nameplate21", enemy)
  local pb, ufB = Unit("nameplate22", ally)
  local pc, ufC = Unit("nameplate23", totem)
  local tokens = { "nameplate21", "nameplate22", "nameplate23" }
  for _, u in ipairs(tokens) do fire("NAME_PLATE_UNIT_ADDED", u) end
  check(ufA.lensTarget.shown and ufA.lensHolder.icon.shown and ufB.HealthBarsContainer.alpha == 0, "pooled frames: enemy bordered with an icon, ally bar hidden")
  local function Release(p, u) p.UnitFrame = nil fire("NAME_PLATE_UNIT_REMOVED", u) end
  Release(pa, "nameplate21") Release(pb, "nameplate22") Release(pc, "nameplate23")
  check(not ufC.lensHolder.totem.shown, "pooled frames: a totem's icon goes when its plate does")
  -- The enemy comes back on the ally's old frame; the frame it had stays unused and hidden.
  pa.UnitFrame = ufB
  fire("NAME_PLATE_UNIT_ADDED", "nameplate21")
  check(ufB.HealthBarsContainer.alpha == 1, "pooled frames: enemy on an ally's old frame has its bar")
  check(ufB.lensTarget and ufB.lensTarget.shown and ufB.lensTarget.edges[1].shown, "pooled frames: border drawn on the frame in use")
  check(ufB.lensHolder and ufB.lensHolder.icon.shown and ufB.lensHolder ~= ufA.lensHolder, "pooled frames: icon drawn on the frame in use")
  -- An ally on the totem's old frame, then its frame's colour hook: no totem tint left.
  pb.UnitFrame = ufC
  fire("NAME_PLATE_UNIT_ADDED", "nameplate22")
  check(ufC.healthBar.lensTotemColor == nil and not ufC.lensHolder.totem.shown, "pooled frames: no totem colour or icon left on a player")
  check(ufB.HealthBarsContainer.alpha == 1 and ufC.HealthBarsContainer.alpha == 0, "pooled frames: hiding one ally's bar leaves the enemy's alone")
  -- Swapped without an event: the twice-a-second refresh still redoes the plate.
  pa.UnitFrame = ufA
  ufA.HealthBarsContainer:SetAlpha(1) ufA.lensTarget:Hide()
  ns.RefreshAll(true)
  check(ufA.lensTarget.shown, "pooled frames: a frame swap alone redoes the plate")
  for i, p in ipairs({ pa, pb }) do Release(p, tokens[i]) end
  pa.UnitFrame, pb.UnitFrame, pc.UnitFrame = ufA, ufB, ufC
  for _, u in ipairs(tokens) do WORLD.units[u] = nil end
  st.enabled, st.border, st.borderSize, ic.enabled, ic.enemy, ic.where, ic.enemyKind, fr.hideBars, fr.where, tt.enabled, tt.where, tt.colorBar = unpack(keep, 1, 12)
end

-- Healers whose role the game hides: the cross is drawn by the game, over the class icon.
do
  local errs = #(ns.state.errors or {})
  local ic, he = ns.db.icons, ns.db.healer
  local keep = { ic.enabled, ic.enemy, ic.where, ic.enemyKind, he.enabled, he.enemy, he.where, he.size }
  ic.enabled, ic.enemy, ic.where, ic.enemyKind = true, true, "always", "spec"
  he.enabled, he.enemy, he.where, he.size = true, true, "always", 40
  WORLD.instance, WORLD.instanceID = "arena", 901
  WORLD.scores = {}
  WORLD.arenaRoles = { "DAMAGER", "HEALER" }
  WORLD.arena = { arena1 = { player = true, name = "Hidone", class = SECRET }, arena2 = { player = true, name = "Hidtwo", class = SECRET } }
  WORLD.units.nameplate31 = { player = true, name = "Hidone", class = SECRET, role = SECRET }
  WORLD.units.nameplate32 = { player = true, name = "Hidtwo", class = SECRET, role = SECRET }
  fire("PLAYER_ENTERING_WORLD")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate31") fire("NAME_PLATE_UNIT_ADDED", "nameplate32")
  TICK()
  local function Hidden(u) return PLATES[u].UnitFrame.lensHolder.icon.hidden end
  local h1, h2 = Hidden("nameplate31"), Hidden("nameplate32")
  check(h2 and h2.shown and (h2.tex.texture or ""):lower():find("healer") and h2.w == 40, "hidden healer in arena: cross drawn by the game")
  check(h1 and (h1.tex.texture or "") == "", "hidden healer in arena: nothing on a damage dealer")
  check(PLATES.nameplate32.UnitFrame.lensHolder.icon.shown, "hidden healer: spec icon stays underneath")
  he.enemy = false; ns.RefreshAll()
  check(not h2.shown, "hidden healer: off with 'On enemy healers'")
  he.enemy = true; ns.RefreshAll()
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate32")
  check(not h2.shown, "hidden healer: gone with its plate")
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate31")
  WORLD.units.nameplate31, WORLD.units.nameplate32 = nil, nil

  -- Battleground: the scoreboard's hidden role goes to a sprite sheet, only on healing classes.
  WORLD.instance, WORLD.instanceID, WORLD.arena = "pvp", 902, {}
  WORLD.scores = {
    { name = "Hidpriest", classToken = "PRIEST", faction = 0, roleAssigned = SECRET, talentSpec = SECRET },
    { name = "Hidmage", classToken = "MAGE", faction = 0, roleAssigned = SECRET, talentSpec = SECRET },
  }
  WORLD.units.nameplate31 = { player = true, name = "Hidpriest", class = SECRET, role = SECRET }
  WORLD.units.nameplate32 = { player = true, name = "Hidmage", class = SECRET, role = SECRET }
  local cells = 0
  ns.Data.scoreDirty = true
  fire("PLAYER_ENTERING_WORLD")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate31") fire("NAME_PLATE_UNIT_ADDED", "nameplate32")
  ns.Data.scoreDirty = true
  TICK()
  local b1 = Hidden("nameplate31")
  for _, name in ipairs({ "tex", "disc", "border" }) do
    b1[name].SetSpriteSheetCell = function(_, cell, rows, cols) if issecretvalue(cell) and rows == 2 and cols == 8 then cells = cells + 1 end end
  end
  ns.RefreshAll()
  check(b1.shown and cells >= 1 and (b1.tex.texture or ""):find("HiddenHealer"), "hidden healer in a battleground: sheet cell picked by the hidden role")
  local b2 = Hidden("nameplate32")
  check(not (b2 and b2.shown), "hidden healer: never on a class that can't heal")
  check(#(ns.state.errors or {}) == errs, "hidden healer: no errors", (ns.state.errors or {})[1])
  -- A game version that refuses: no cross, the class icon stays, one entry in the error list.
  b1.tex.SetSpriteSheetCell = function() error("secret value refused") end
  ns.RefreshAll()
  check(not b1.shown and PLATES.nameplate31.UnitFrame.lensHolder.icon.shown, "hidden healer: refused by the game leaves the class icon")
  ns.state.errors = {}
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate31") fire("NAME_PLATE_UNIT_REMOVED", "nameplate32")
  WORLD.units.nameplate31, WORLD.units.nameplate32, WORLD.scores, WORLD.arenaRoles = nil, nil, {}, nil
  ic.enabled, ic.enemy, ic.where, ic.enemyKind, he.enabled, he.enemy, he.where, he.size = unpack(keep, 1, 8)
end

-- A kicked cast takes the Interrupted colour when the game hides the bar's type (PvP).
do
  local bar = Region and Region("StatusBar") or CreateFrame("StatusBar")
  local got
  bar.SetStatusBarColor = function(_, r, g, b) got = { r, g, b } end
  bar.lensOn, bar.barType, bar.unit, bar.lensKicked = true, SECRET, "nameplate1", true
  ns.Cast.Paint(bar)
  local c = ns.db.cast.interrupted
  check(got and got[1] == c.r and got[2] == c.g, "kicked cast: Interrupted colour with a hidden bar type")
  bar.casting = true
  ns.Cast.Paint(bar)
  check(bar.lensKicked == nil, "kicked cast: the next cast starts clean")
end

-- Who interrupted: the real event path, with a hidden kicker (PvP) and a readable one.
do
  local keep = {}
  for _, k in ipairs({ "whoKicked", "showName", "showTarget", "textAlign", "targetPlace", "enemy", "showIcon", "iconPlace" }) do keep[k] = ns.db.cast[k] end
  local c = ns.db.cast
  c.showName, c.showTarget, c.textAlign, c.targetPlace, c.enemy = true, true, "LEFT", "right", true
  INTERRUPTED = "Interrupted"
  UnitNameFromGUID = function(g) if rawequal(g, SECRET) then return SECRET end if g == "Player-1" then return "Lozt", "Realm" end end
  UnitClassFromGUID = function(g) if rawequal(g, SECRET) then return SECRET, SECRET, SECRET end return "Rogue", "ROGUE", 4 end
  C_ClassColor = { GetClassColor = function(f) if rawequal(f, SECRET) then return { r = SECRET, g = SECRET, b = SECRET } end return { r = 1, g = 0.96, b = 0.41 } end }
  WORLD.units.nameplate34 = { player = true, name = "Holyfrost", class = "PRIEST" }
  local uf = C_NamePlate.GetNamePlateForUnit("nameplate34").UnitFrame
  uf.CastBarsContainer = CreateFrame("Frame")
  local bar = CreateFrame("StatusBar")
  uf.CastBarsContainer.castBar = bar
  bar.Icon, bar.Text, bar.CastTargetNameText = bar:CreateTexture(), bar:CreateFontString(), bar:CreateFontString()
  bar.HookScript = function(self, k, fn) self.hooks = self.hooks or {} self.hooks[k] = fn end
  bar.UpdateBarFillTexture = function() end
  bar.PlayInterruptAnims = function() end
  bar.SetUnit = function() end
  local errs = #(ns.state.errors or {})
  fire("NAME_PLATE_UNIT_ADDED", "nameplate34")
  local function cast()
    bar.casting = true
    bar.Text:SetText("Penance")
    bar.hooks.OnEvent(bar, "UNIT_SPELLCAST_START", "nameplate34", SECRET, SECRET)
  end
  -- As Blizzard's bar does it: text, casting off, animation, then our hook on the event.
  local function stop(event, by, by2)
    bar.casting = nil
    bar.Text:SetText(event == "UNIT_SPELLCAST_FAILED" and "Failed" or "Interrupted by X")
    bar:PlayInterruptAnims()
    bar.hooks.OnEvent(bar, event, "nameplate34", SECRET, SECRET, by, by2)
  end
  c.whoKicked = "under"
  cast() stop("UNIT_SPELLCAST_INTERRUPTED", SECRET)
  local k = bar.lensKicker
  check(k and k.shown and rawequal(k.text, SECRET) and rawequal(k.textColor[1], SECRET), "who interrupted: a hidden name and class colour are passed on unread")
  check(bar.Text.text == "Interrupted" and k.points[1][1] == "TOPRIGHT" and k.points[1][3] == "BOTTOMRIGHT", "who interrupted: name under the bar")
  check(bar.CastTargetNameText.alpha == 0, "who interrupted: the spell's target is hidden on a kicked cast")
  cast()
  check(not k.shown and bar.Text.text == "Penance" and bar.CastTargetNameText.alpha == 1 and not bar.lensKickMode, "who interrupted: the next cast starts clean")
  -- The kick's icon over the spell's, and the name in the middle of the bar.
  c.whoKicked, c.showIcon = "icon", true
  bar.CreateTexture = function()
    local t = CreateFrame("Frame")
    t.SetSpriteSheetCell = function(self, cell, rows, cols) self.cell, self.grid = cell, rows * cols end
    return t
  end
  stop("UNIT_SPELLCAST_INTERRUPTED", SECRET)
  local ki = bar.lensKickIcon
  check(ki and ki.shown and rawequal(ki.cell, SECRET) and ki.grid == 16, "kick icon: picked by a hidden class, unread")
  check(k.shown and rawequal(k.text, SECRET) and #k.points == 1 and k.points[1][1] == "CENTER" and bar.Text.alpha == 0, "kick icon: name centred, no other words")
  cast()
  check(not ki.shown and not k.shown and bar.Text.alpha == 1, "kick icon: gone on the next cast")
  ki.SetSpriteSheetCell = function() error("secret value refused") end
  stop("UNIT_SPELLCAST_INTERRUPTED", SECRET)
  check(not ki.shown and k.shown, "kick icon: refused by the game, the name still shows")
  cast()
  c.whoKicked = "end"
  stop("UNIT_SPELLCAST_CHANNEL_STOP", "Player-1")
  check(k.shown and k.text == "Lozt" and k.textColor[2] == 0.96 and k.points[1][1] == "RIGHT", "who interrupted: name at the right end, class coloured, no realm")
  cast() stop("UNIT_SPELLCAST_EMPOWER_STOP", false, "Player-1")
  check(k.shown and k.text == "Lozt", "who interrupted: empowered casts")
  c.whoKicked = "bar"
  cast() stop("UNIT_SPELLCAST_INTERRUPTED", SECRET)
  check(not k.shown and bar.Text.text == "Interrupted by X" and #bar.Text.points == 1, "who interrupted: Blizzard's line, free to run past the bar")
  cast()
  check(#bar.Text.points == 2, "who interrupted: the next spell name is held inside the bar again")
  c.whoKicked, c.showName = "off", false
  ns.RefreshAll()
  check(bar.Text.alpha == 0, "who interrupted: spell names off")
  stop("UNIT_SPELLCAST_INTERRUPTED", "Player-1")
  check(not k.shown and bar.Text.text == "Interrupted" and bar.Text.alpha == 1, "who interrupted off: just Interrupted, also with spell names off")
  cast()
  check(bar.Text.alpha == 0, "who interrupted: spell name hidden again on the next cast")
  c.whoKicked, c.showName = "under", true
  cast() stop("UNIT_SPELLCAST_FAILED")
  check(not k.shown and bar.Text.text == "Failed", "a cast that fails by itself names nobody")
  cast() stop("UNIT_SPELLCAST_INTERRUPTED", nil)
  check(not k.shown and bar.lensKicked, "a cast stopped by moving names nobody")
  cast() stop("UNIT_SPELLCAST_INTERRUPTED", "Player-1")
  bar:SetUnit("nameplate35")
  check(not k.shown and not bar.lensKicked, "who interrupted: gone when the plate goes to another unit")
  -- The samples: a full cast, then a kicked one.
  local t = {}
  local kicked
  for _ = 1, 40 do local _, now = ns.Cast.SampleStep(t, 0.1, 2.5) kicked = kicked or now end
  check(not kicked, "sample cast: runs once in full first")
  for _ = 1, 10 do local _, now = ns.Cast.SampleStep(t, 0.1, 2.5) kicked = kicked or now end
  check(kicked, "sample cast: then one is kicked")
  check(#(ns.state.errors or {}) == errs, "who interrupted: no errors")

  -- Precognition shield: Blizzard's container finds the buff, the cast's hidden flag does the rest.
  local keepShield, keepSecret, keepInfo, keepCurve, keepFrame = c.precogShield, issecretvalue, UnitCastingInfo, C_CurveUtil, CreateFrame
  local FLAG = setmetatable({}, { __eq = function() error("compared a hidden flag") end })
  issecretvalue = function(v) return rawequal(v, FLAG) or keepSecret(v) end
  UnitCastingInfo = function() return nil, nil, nil, nil, nil, nil, nil, FLAG end
  local asked
  C_CurveUtil = { EvaluateColorValueFromBoolean = function(f, a, b) asked = { f, a, b } return SECRET end }
  local group
  CreateFrame = function(kind, ...)
    local f = keepFrame(kind, ...)
    if kind == "AuraContainer" then f.AddAuraGroup = function(_, key, filter, opts)
      group = { key = key, filter = filter, opts = opts } opts.initializeFrame(keepFrame("Frame")) end end
    return f
  end
  uf.CastBarsContainer.castBar = bar
  bar.lensShield, bar.lensGap, bar.lensGapBar, bar.lensNotInt, bar.unit = nil, nil, nil, nil, "nameplate34"
  bar.BorderShield = bar:CreateTexture()
  c.precogShield, c.textAlign, c.iconPlace, c.showIcon, c.whoKicked = true, "LEFT", "inside", true, "icon"
  local function apply(info) ns.Cast.Apply(C_NamePlate.GetNamePlateForUnit("nameplate34"), "nameplate34", info) end
  local enemy = { isEnemy = true, isPlayer = true }
  bar.casting = nil
  apply(enemy)
  local p = bar.lensShield
  check(group and group.filter:find("IMPORTANT") and group.opts.candidateFilters.maxDuration < 5 and p.container.unit == "nameplate34",
    "precog shield: Blizzard's container looks for a short important buff")
  check(not p.shown and bar.BorderShield.alpha == 0, "precog shield: hidden without a cast, Blizzard's own shield gone")
  local through
  p.SetAlphaFromBoolean = function(_, f, a, b) through = rawequal(f, FLAG) and a == 1 and b == 0 end
  cast()
  check(p.shown and through and asked and rawequal(asked[1], FLAG) and asked[2] == 1 and asked[3] < 0.1
    and rawequal(bar.lensGap.value, SECRET), "precog shield: shown and spaced by the hidden flag, unread")
  check(bar.Text.points[1][2] == bar.lensGap.fill, "precog shield: the spell name follows the space")
  bar.Icon:SetShown(false)
  check(bar.Icon.shown, "precog shield: the spell's icon stays on casts you can't kick")
  bar.hooks.OnEvent(bar, "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "nameplate34")
  check(p.alpha == 1 and bar.lensGap.value == 1, "precog shield: Precognition gained mid-cast")
  bar.hooks.OnEvent(bar, "UNIT_SPELLCAST_INTERRUPTIBLE", "nameplate34")
  check(p.alpha == 0 and bar.lensGap.value < 0.1, "precog shield: gone when it can be kicked again")
  stop("UNIT_SPELLCAST_INTERRUPTED", "Player-1")
  check(not p.shown and bar.Text.points[1][2] ~= bar.lensGap.fill, "precog shield: gone on a kicked cast")
  bar:SetUnit("nameplate34")
  apply({ isEnemy = true, isPlayer = false })
  check(not p.shown and p.container.enabled == false and bar.lensGap == nil, "precog shield: players only")
  apply(enemy); c.precogShield = false; apply(enemy); cast()
  check(not p.shown and p.container.enabled == false and bar.lensGap == nil and bar.BorderShield.alpha == 0, "precog shield: off, no shield at all")
  -- The samples: a third cast under Precognition, only with the option on.
  local function phases()
    local s, seen = {}, false
    for _ = 1, 100 do local _, _, precog = ns.Cast.SampleStep(s, 0.1, 2.5) seen = seen or precog end
    return seen
  end
  check(not phases(), "sample cast: no Precognition cast with the shield off")
  c.precogShield = true
  check(phases(), "sample cast: a Precognition cast with the shield on")
  check(#(ns.state.errors or {}) == errs, "precog shield: no errors")
  bar.casting = nil
  c.precogShield, issecretvalue, UnitCastingInfo, C_CurveUtil, CreateFrame = keepShield, keepSecret, keepInfo, keepCurve, keepFrame
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate34")
  WORLD.units.nameplate34 = nil
  for key, v in pairs(keep) do c[key] = v end
end

-- MiniAuras: Lens Plates draws no CC or defensive icons itself, and fits in with it.
do
  check(ns.db.auras == nil and ns.defaults.auras == nil, "MiniAuras: no icon settings of our own")
  local errs = #(ns.state.errors or {})
  WORLD.instance, WORLD.instanceID = "none", nil
  WORLD.units.nameplate33 = { player = true, name = "Auraguy", class = "MAGE" }
  fire("PLAYER_ENTERING_WORLD") fire("NAME_PLATE_UNIT_ADDED", "nameplate33")
  local plate = PLATES.nameplate33
  local info = { isEnemy = true, isPlayer = true }
  local addons, inInstance = C_AddOns, IsInInstance
  C_AddOns = { IsAddOnLoaded = function(n) return n == "MiniAuras" end }
  IsInInstance = function() return true, "arena" end
  local bar1, bar2 = { Enabled = true, ShowCrowdControl = true }, { Enabled = true, ShowDefensives = true, ShowImportant = true }
  local mini = { Enabled = { Arena = true, World = false }, Enemy = { Bar1 = bar1, Bar2 = bar2 }, Friendly = {} }
  -- Test mode sketches its bars on a friendly target shown as an enemy, and only there.
  local realFriend = UnitIsFriend
  UnitIsFriend = function() return true end
  mini.Enabled.Arena, mini.Enemy.Bar1.Grow, mini.Enemy.Bar2.Grow, mini.Enemy.Bar2.Icons = true, "LEFT", "RIGHT", { Size = 30, Spacing = 3 }
  MiniAurasDB = { Modules = { Nameplates = mini } }
  ns.testMode = true
  ns.Auras.Apply(plate, "nameplate33", info)
  local sketch = plate.UnitFrame.lensMini
  check(sketch and sketch:IsShown() and #sketch.bars.Bar1.samples == 1 and #sketch.bars.Bar2.samples == 2, "MiniAuras: its bars sketched on a friendly target")
  local second = sketch and sketch.bars.Bar2.samples[2]
  check(second and second.w == 30 and second.points[1][4] == 33, "MiniAuras: at its size and spacing")
  UnitIsFriend = function() return false end
  ns.Auras.Apply(plate, "nameplate33", info)
  check(not sketch:IsShown(), "MiniAuras: nothing sketched on a real enemy")
  UnitIsFriend, ns.testMode = realFriend, false
  mini.AnchorToHealthBar, MiniAurasDB = false, { Modules = { Nameplates = mini } }
  ns.Auras.LineUpMiniAuras()
  check(mini.AnchorToHealthBar == true, "MiniAuras: the button makes it follow our bars")
  mini.AnchorToHealthBar = nil
  ns.Auras.LineUpMiniAuras()
  check(mini.AnchorToHealthBar == nil, "MiniAuras: a setting we don't know is left alone")
  C_AddOns, IsInInstance, MiniAurasDB = addons, inInstance, nil
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate33")
  WORLD.units.nameplate33 = nil
  check(#(ns.state.errors or {}) == errs, "MiniAuras: no errors")
end

-- Messages: on screen, news only while switched on, long answers in the window.
do
  local said = {}
  ns.Notice.Echo = function(t) said[#said + 1] = t end
  ns.db.messages.enabled = false
  ns.Print("news", true)
  check(#said == 0, "messages: news off")
  ns.Print("answer")
  check(#said == 1 and ns.Notice.toast.shown, "messages: answers always show")
  ns.db.messages.enabled = true
  SlashCmdList.LENSPLATES("cvars")
  check(ns.Notice.window and ns.Notice.window.shown and ns.Notice.window.text:find("nameplateShowAll"), "messages: a long answer opens in the window")
  ns.Notice.Echo = nil
end

-- Diminishing returns.
do
  local errs = #(ns.state.errors or {})
  local realTime, realSpell = GetTime, C_Spell
  local now = 1000
  GetTime = function() return now end
  -- Blizzard's tray: one icon per kind, made when needed; countdown only after the CC ends.
  local function Item()
    local item = CreateFrame("Frame")
    item.Icon, item.Cooldown = item:CreateTexture(), CreateFrame("Cooldown")
    item.UpdateState = function(self, st) if st.count then self.Cooldown:SetCooldown(SECRET, SECRET) else self.Cooldown:Clear() end end
    item.Reset = function() end
    item.Icon:SetTexture(SECRET)
    return item
  end
  local children, byKind = {}, {}
  local tray = CreateFrame("Frame")
  tray.GetChildren = function() return unpack(children) end
  tray.UpdateOrAddTrayItem = function(self, st)
    if not byKind[st.kind] then byKind[st.kind] = Item() children[#children + 1] = byKind[st.kind] end
    byKind[st.kind]:UpdateState(st)
  end
  CompactArenaFrameMember1 = { SpellDiminishStatusTray = tray }
  WORLD.instance, WORLD.instanceID = "arena", 9001
  WORLD.arena = { arena1 = { player = true, name = "Drtarget", class = SECRET } }
  WORLD.units = { nameplate41 = { player = true, name = "Drtarget", class = SECRET }, nameplate42 = { player = true, name = "Drother", class = SECRET } }
  fire("PLAYER_ENTERING_WORLD")
  local drEvent = ns.DR.frame.scripts.OnEvent
  drEvent(ns.DR.frame, "PLAYER_ENTERING_WORLD")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate41") fire("NAME_PLATE_UNIT_ADDED", "nameplate42")
  local h, other = PLATES.nameplate41.UnitFrame.lensDR, PLATES.nameplate42.UnitFrame.lensDR
  check(h and h.index == 1 and not h.shown, "DR: nothing shown at full")
  tray:UpdateOrAddTrayItem({ kind = "stun", isImmune = SECRET })
  local s = h.slots[1]
  check(h.shown and s and s.shown and s.cooldown == nil and not s.cd.cooldown, "DR arena: icon while the CC runs, no time yet")
  check(rawequal(s.tex.texture, SECRET) and rawequal(s.border.colorFrom[1], SECRET) and rawequal(s.marks.immune.alphaFrom[1], SECRET), "DR arena: hidden icon and flag passed on unread")
  check(s.marks.immune.alphaFrom[2] == 1 and s.marks.half.alphaFrom[2] == 0, "DR arena: immune shows X, half shows the half mark")
  check(not other.shown, "DR arena: only on that opponent")
  now = 1004
  tray:UpdateOrAddTrayItem({ kind = "stun", isImmune = SECRET, count = true })
  check(s.cd.cooldown and s.cd.cooldown[1] == 1004 and math.abs(s.cd.cooldown[2] - 20.3) < 0.01, "DR arena: 20 seconds from when it ended")
  tray:UpdateOrAddTrayItem({ kind = "inc", isImmune = SECRET })
  check(h.slots[2] and h.slots[2].shown, "DR arena: second kind beside the first")
  now = 1010
  byKind.stun:Reset() byKind.inc:Reset()
  ns.RefreshAll()
  check(h.slots[2].shown, "DR arena: kept when Blizzard's frame hides early")
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate41")
  check(not h.shown, "DR: cleared with the plate")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate41")
  check(h.shown and h.slots[2].shown, "DR: back with the plate")
  now = 1025
  ns.RefreshAll()
  check(h.slots[1].shown and not h.slots[2].shown, "DR: a kind that ran out goes")
  drEvent(ns.DR.frame, "ARENA_PREP_OPPONENT_SPECIALIZATIONS")
  check(not h.shown, "DR arena: a new round starts at full")

  -- Battleground: your own casts, matched by spell name and player name.
  C_Spell = setmetatable({ GetSpellName = function(id) return ({ [118] = "Polymorph", [605] = "Mind Control", [408] = "Kidney Shot" })[id] end,
    GetSpellTexture = function(id) return "tex" .. id end }, { __index = realSpell })
  WORLD.instance, WORLD.instanceID, WORLD.arena = "pvp", 9002, {}
  fire("PLAYER_ENTERING_WORLD") ns.RefreshAll()
  local function cast(id, guid, name)
    drEvent(ns.DR.frame, "UNIT_SPELLCAST_SENT", "player", name or "Drtarget", guid, id)
    drEvent(ns.DR.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", guid, id)
  end
  cast(118, "a")
  s = h.slots[1]
  check(h.shown and s.tex.texture == "tex118" and s.marks.half.alpha == 1 and s.marks.immune.alpha == 0, "DR battleground: half after one Polymorph")
  now = now + 5 cast(118, "b")
  check(s.marks.immune.alpha == 1 and s.marks.half.alpha == 0 and s.border.color[1] == ns.db.dr.immuneColor.r, "DR battleground: immune after two")
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_SENT", "player", "Drtarget", "c", 408)
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_FAILED", "player", "c", 408)
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "c", 408)
  check(not (h.slots[2] and h.slots[2].shown), "DR battleground: a failed cast doesn't count")
  cast(118, "d", "Drother")
  check(other.shown and other.slots[1].marks.half.alpha == 1, "DR battleground: each player has their own")
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_SENT", "player", SECRET, SECRET, SECRET)
  now = now + 40 ns.RefreshAll()
  check(not h.shown, "DR battleground: back to full")
  -- A channel that outlasts the usual length: time starts when it stops.
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_SENT", "player", "Drtarget", "e", 605)
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_CHANNEL_START", "player", "e", 605)
  drEvent(ns.DR.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "e", 605)
  check(h.shown and not s.cd.cooldown, "DR: no time while Mind Control channels")
  now = now + 12 drEvent(ns.DR.frame, "UNIT_SPELLCAST_CHANNEL_STOP", "player", "e", 605)
  check(s.cd.cooldown and s.cd.cooldown[1] == now, "DR: time starts when the channel stops")

  -- Under the cast bar while it shows; above the class icon; options.
  local uf = PLATES.nameplate41.UnitFrame
  uf.CastBarsContainer.castBar:Show() ns.RefreshAll()
  check(h.points[1][2] == uf.CastBarsContainer.castBar, "DR: below the cast bar")
  uf.CastBarsContainer.castBar:Hide() ns.RefreshAll()
  check(h.points[1][2] == uf.healthBar, "DR: below the health bar")
  ns.db.dr.place, ns.db.dr.mark = "above", false ns.RefreshAll()
  check(h.points[1][1] == "BOTTOM" and not s.marks.half.shown, "DR: above, without marks")
  ns.db.dr.enabled = false ns.RefreshAll()
  check(not h.shown, "DR: off")
  CVARS = CVARS or {} CVARS.spellDiminishPVPOnlyTriggerableByMe = "0"
  ns.db.dr.place, ns.db.dr.mark, ns.db.dr.enabled, ns.db.dr.mineOnly = "under", true, true, true
  ns.UpdateCVars()
  check(CVARS.spellDiminishPVPOnlyTriggerableByMe == "1", "DR: the game's own-kinds option")
  ns.db.dr.mineOnly = false
  drEvent(ns.DR.frame, "PLAYER_ENTERING_WORLD")
  check(#(ns.state.errors or {}) == errs, "DR: no errors")
  for i, e in ipairs(ns.state.errors or {}) do if i <= #ns.state.errors - errs then print(e) end end
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate41") fire("NAME_PLATE_UNIT_REMOVED", "nameplate42")
  WORLD.units, WORLD.instance = {}, "none"
  fire("PLAYER_ENTERING_WORLD")
  GetTime, C_Spell, CompactArenaFrameMember1 = realTime, realSpell, nil
end

-- Target count.
do
  local errs = #(ns.state.errors or {})
  local TC = ns.TargetCount
  local raid, size, realIs, realTest = false, 3, UnitIsUnit, ns.testMode
  ns.testMode = nil
  IsInRaid = function() return raid end
  GetNumGroupMembers = function() return size end
  UnitIsUnit = function(a, b) return a == b or (a == "raid2" and b == "player") end
  local function event(...) TC.frame.scripts.OnEvent(TC.frame, ...) end
  local function tick(t) TC.frame.scripts.OnUpdate(TC.frame, t or 0.01) end
  WORLD.instance, WORLD.instanceID, WORLD.arena = "arena", 9101, {}
  local foe = { player = true, name = "Focused", class = "MAGE" }
  local foe2 = { player = true, name = "Ignored", class = "MAGE" }
  WORLD.units = { nameplate51 = foe, nameplate52 = foe2, player = { player = true, name = "Me", class = "MAGE" },
    target = foe, party1 = { player = true, name = "A", class = "WARRIOR", friend = true }, party1target = foe,
    party2 = { player = true, name = "B", class = "HUNTER", friend = true } }
  fire("PLAYER_ENTERING_WORLD")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate51") fire("NAME_PLATE_UNIT_ADDED", "nameplate52")
  tick()
  local uf = PLATES.nameplate51.UnitFrame
  local h, h2 = uf.lensTargets, PLATES.nameplate52.UnitFrame.lensTargets
  local function pips(x) local n = 0 for _, p in ipairs(x.pips) do if p.fill.shown then n = n + 1 end end return x.shown and n or 0 end
  check(pips(h) == 2 and pips(h2) == 0, "target count: you and a teammate, nothing on the other")
  check(h.points[1][1] == "LEFT" and h.points[1][2] == uf.lensHolder.icon, "target count: beside the class icon")
  WORLD.units.party2target = foe
  event("UNIT_TARGET", "party2") tick()
  check(pips(h) == 3, "target count: a teammate swaps on")
  WORLD.units.party2target = foe2
  event("UNIT_TARGET", "nameplate52") tick()
  check(pips(h) == 3, "target count: others' targets don't trigger a count")
  tick(0.5)
  check(pips(h) == 2 and pips(h2) == 1, "target count: counted again twice a second")
  WORLD.units.party1target = { player = true, name = SECRET, class = SECRET }
  tick(0.5)
  check(pips(h) == 1, "target count: a hidden name is left out, not guessed")
  WORLD.units.party1target = foe
  -- A raid holds you as well: counted once.
  raid, size = true, 8
  WORLD.units.raid2, WORLD.units.raid2target = WORLD.units.player, foe
  for i = 1, 8 do if i ~= 2 then WORLD.units["raid" .. i] = WORLD.units.party1 WORLD.units["raid" .. i .. "target"] = foe end end
  tick(0.5)
  check(pips(h) == 5, "target count: five pips at most")
  ns.db.targets.style = "number" ns.RefreshAll() tick()
  check(h.text.shown and h.text.text == "8" and not h.pips[1].fill.shown, "target count: a number, you once")
  ns.db.targets.you = false ns.RefreshAll() tick()
  check(h.text.text == "7", "target count: without you")
  ns.db.targets.you, ns.db.targets.style, ns.db.targets.min = true, "pips", 2
  raid, size = false, 3
  ns.RefreshAll() tick()
  check(pips(h) == 2 and pips(h2) == 0, "target count: shows from two")
  ns.db.targets.min = 1
  -- Places, and what they fall back to.
  ns.db.targets.place = "corner" ns.RefreshAll()
  check(h.points[1][1] == "CENTER" and h.points[1][2] == uf.lensHolder.icon, "target count: icon corner")
  ns.db.targets.place = "bar" ns.RefreshAll()
  check(h.points[1][2] == uf.healthBar, "target count: on the bar")
  ns.db.targets.place = "name" ns.RefreshAll()
  local hid = uf.lensHolder.hidName
  check(h.points[1][2] == ((uf.name.lensPlace and not hid) and uf.name or uf.lensHolder.icon), "target count: after the name, or the icon")
  ns.db.targets.place = "icon" ns.db.icons.enabled, ns.db.healer.enabled = false, false ns.RefreshAll()
  check(h.points[1][1] == "BOTTOM", "target count: no icon, takes its place")
  ns.db.icons.enabled, ns.db.healer.enabled = true, true ns.RefreshAll()
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate51")
  check(not h.shown and not h.on, "target count: cleared with the plate")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate51") tick()
  check(pips(h) == 2, "target count: back with the plate")
  ns.db.targets.enabled = false ns.RefreshAll()
  check(not h.shown, "target count: off")
  ns.db.targets.enabled = true
  WORLD.instance = "none" fire("PLAYER_ENTERING_WORLD") ns.RefreshAll()
  check(not h.shown, "target count: PvP only by default")
  check(#(ns.state.errors or {}) == errs, "target count: no errors")
  for i, e in ipairs(ns.state.errors or {}) do if i <= #ns.state.errors - errs then print(e) end end
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate51") fire("NAME_PLATE_UNIT_REMOVED", "nameplate52")
  WORLD.units, UnitIsUnit, ns.testMode, IsInRaid, GetNumGroupMembers = {}, realIs, realTest, nil, nil
end

-- Targeted by (TargetedBy.lua)
do
  local errs = #(ns.state.errors or {})
  local By, db = ns.TargetedBy, ns.db.targetedBy
  local realIs, realEnemy, realTest, realTab, realTimer, realSpec = UnitIsUnit, UnitIsEnemy, ns.testMode, ns.previewTab, C_Timer, GetArenaOpponentSpec
  local realCurve = C_CurveUtil
  ns.testMode, ns.previewTab = nil, nil
  local onMe, tick, cancelled = {}, nil, 0
  UnitIsUnit = function(a, b) if b == "player" and a:find("target$") then return onMe[a:gsub("target$", "")] end return a == b end
  UnitIsEnemy = function(_, u) local x = WORLD.units[u] or WORLD.arena[u] return x and not x.friend or false end
  C_Timer = { NewTicker = function(_, fn) tick = fn return { Cancel = function() tick = nil cancelled = cancelled + 1 end } end, After = function() end }
  local curved
  C_CurveUtil = { EvaluateColorValueFromBoolean = function(v, a, b) curved = { v, a, b } return SECRET end }
  local function event(...) By.frame.scripts.OnEvent(By.frame, ...) end
  local function lit() local s = "" for i, spot in ipairs(By.row.spots) do s = s .. (not spot.shown and "" or rawequal(spot.alpha, SECRET) and "s" or spot.alpha == 1 and "1" or "0") end return s end

  check(ns.defaults.targetedBy.enabled == false and not (By.row and By.row.shown), "targeted by: off by default")
  WORLD.instance, WORLD.instanceID = "pvp", 9201
  local a, b = { player = true, name = "Aone", class = "MAGE" }, { player = true, name = "Btwo", class = "ROGUE" }
  WORLD.units = { nameplate1 = a, nameplate2 = b, nameplate3 = { player = true, name = "Pal", class = "PRIEST", friend = true },
    nameplate4 = { name = "Boar" }, target = a, party1target = { player = true, name = "Cfar", class = "HUNTER" } }
  fire("PLAYER_ENTERING_WORLD")
  check(not tick, "targeted by: nothing runs while it is off")
  onMe.nameplate1, onMe.nameplate2, onMe.party1target = true, false, SECRET
  ns.Options.SetValue("targetedBy.enabled", true)
  check(tick and By.row.shown and lit() == "10s", "targeted by: enemy players once each, no allies or creatures (" .. lit() .. ")")
  check(rawequal(curved[1], SECRET) and curved[2] == 1 and curved[3] == 0, "targeted by: a hidden answer goes to the game unread")
  check(By.row.spots[1].class == "MAGE" and By.row.spots[3].class == "HUNTER", "targeted by: class of each")
  check(not By.row.sample and not By.row.handle.shown, "targeted by: no samples in a match")
  -- Spots don't move when someone leaves; the next enemy takes the free one.
  WORLD.units.nameplate1, WORLD.units.target = nil, nil
  event("NAME_PLATE_UNIT_REMOVED") tick()
  check(not By.row.spots[1].shown and By.row.spots[2].class == "ROGUE", "targeted by: others keep their spot")
  WORLD.units.nameplate5 = { player = true, name = "Dnew", class = SECRET }
  onMe.nameplate5 = true
  event("NAME_PLATE_UNIT_ADDED") tick()
  check(By.row.spots[1].shown and By.row.spots[1].class == "?" and By.row.spots[1].alpha == 1, "targeted by: hidden class is grey, still lit")
  WORLD.scores = { { name = "Dnew", classToken = "DRUID" } }
  ns.Data.scoreDirty = true ns.Data.Update() event("GROUP_ROSTER_UPDATE") tick()
  check(By.row.spots[1].class == "DRUID", "targeted by: class from the scoreboard")
  WORLD.scores = {}
  -- Settings.
  ns.Options.SetValue("targetedBy.dim", 20)
  check(By.row.spots[2].alpha == 0.2 and By.row.strip.shown, "targeted by: dimmed, on a strip")
  ns.Options.SetValue("targetedBy.dim", 0)
  check(By.row.spots[2].alpha == 0 and not By.row.strip.shown, "targeted by: no strip behind hidden spots")
  ns.Options.SetValue("targetedBy.max", 1)
  check(By.row.spots[1].shown and not By.row.spots[2].shown, "targeted by: no more than asked for")
  ns.Options.SetValue("targetedBy.max", 8)
  ns.Options.SetValue("targetedBy.style", "icons")
  check(By.row.spots[2].icon.shown and not By.row.spots[2].fill.shown, "targeted by: class icons")
  ns.Options.SetValue("targetedBy.style", "squares")
  for grow, side in pairs({ RIGHT = "LEFT", LEFT = "RIGHT", UP = "BOTTOM", DOWN = "TOP" }) do
    ns.Options.SetValue("targetedBy.grow", grow)
    check(By.row.points[1][1] == side and By.row.spots[2].points[1][1] == side, "targeted by: grows " .. grow)
  end
  ns.Options.SetValue("targetedBy.grow", "RIGHT")
  -- Setting it up: samples to drag, and where it is dropped is saved.
  ns.previewTab = "targetedBy" By.Refresh()
  check(By.row.sample and not tick and By.row.handle.shown and lit() == "10010010", "targeted by: samples on its settings page (" .. lit() .. ")")
  check(By.row.spots[2].alpha == 0.2, "targeted by: hidden spots show faintly while setting up")
  local w = By.row.w
  By.row.GetCenter = function() return 500 + w / 2, 300.4 end
  By.row.GetWidth = function() return w end
  local realParent = UIParent
  UIParent = { GetCenter = function() return 800, 400 end }
  By.row.scripts.OnDragStop(By.row)
  check(db.x == -300 and db.y == -100, "targeted by: dropped place saved (" .. db.x .. ", " .. db.y .. ")")
  UIParent = realParent
  ns.previewTab = nil By.Refresh()
  check(tick and not By.row.sample, "targeted by: live again when the page closes")
  -- Arena units, one spot each even with hidden names.
  WORLD.units = {}
  WORLD.instance, WORLD.instanceID = "arena", 9202
  WORLD.arena = { arena1 = { player = true, name = SECRET, class = "MAGE" }, arena2 = { player = true, name = SECRET, class = SECRET } }
  GetArenaOpponentSpec = function() return 257 end
  onMe.arena1, onMe.arena2 = false, true
  fire("PLAYER_ENTERING_WORLD") tick()
  check(lit() == "01", "targeted by: arena opponents (" .. lit() .. ")")
  WORLD.arena, WORLD.instance = {}, "none"
  fire("PLAYER_ENTERING_WORLD")
  check(not By.row.shown and not tick, "targeted by: PvP only by default")
  local page = ns.Options.Page("targetedBy")
  page:Show() page.scripts.OnShow(page)
  check(page.preview.row and page.preview.row.shown and not page.preview.ally.shown, "targeted by: the page previews the row")
  page:Hide() page.scripts.OnHide(page)
  ns.Options.SetValue("targetedBy.enabled", false)
  check(not By.row.shown, "targeted by: off")
  check(#(ns.state.errors or {}) == errs, "targeted by: no errors")
  for i, e in ipairs(ns.state.errors or {}) do if i <= #ns.state.errors - errs then print(e) end end
  ns.db.targetedBy.x, ns.db.targetedBy.y = ns.defaults.targetedBy.x, ns.defaults.targetedBy.y
  UnitIsUnit, UnitIsEnemy, ns.testMode, ns.previewTab, C_Timer, GetArenaOpponentSpec, C_CurveUtil = realIs, realEnemy, realTest, realTab, realTimer, realSpec, realCurve
  WORLD.units = {}
end

-- Out of range (Range.lua)
do
  local realTime, realSpell, realIsUnit, realKnown, realUnitClass = GetTime, C_Spell, UnitIsUnit, IsPlayerSpell, UnitClass
  local errs = #(ns.state.errors or {})
  local now, reach, asked, dead, target = 100, {}, nil, false, nil
  GetTime = function() return now end
  IsPlayerSpell = function(id) return id == 116 or id == 2139 end
  UnitClass = function(u) if u == "player" then return "Mage", "MAGE", 8 end return realUnitClass(u) end
  UnitIsUnit = function(a, b) if b == "target" then return a == target end return realIsUnit(a, b) end
  C_Spell = setmetatable({ GetSpellInfo = function(id) return { minRange = 0, maxRange = 40 } end,
    IsSpellInRange = function(id, unit) asked = id return reach[unit] end }, { __index = realSpell })
  local realDead = UnitIsDeadOrGhost
  UnitIsDeadOrGhost = function(u) if u == "player" then return dead end return realDead(u) end
  WORLD.instance, WORLD.instanceID = "pvp", 9101
  WORLD.units = { nameplate51 = { name = "Farone", player = true, class = "MAGE" }, nameplate52 = { name = "Nearone", player = true, class = "ROGUE" },
    nameplate53 = { name = "Mate", player = true, friend = true, class = "PRIEST" } }
  reach = { nameplate51 = false, nameplate52 = true, nameplate53 = false }
  ns.Range.Forget()
  fire("PLAYER_ENTERING_WORLD")
  for i = 51, 53 do fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
  local far, near, mate = PLATES.nameplate51.UnitFrame, PLATES.nameplate52.UnitFrame, PLATES.nameplate53.UnitFrame
  local ignore
  far.CastBarsContainer.SetIgnoreParentAlpha = function(_, v) ignore = v end
  ns.RefreshAll()
  check(far.alpha == 0.5 and near.alpha == 1 and mate.alpha == 1, "range: only the enemy out of range fades")
  check(asked == 116 and ignore == true and far.CastBarsContainer.alpha == 1, "range: measured with Frostbolt, casts stay bright")
  -- The edge of range: one miss isn't enough, back in range is at once.
  reach.nameplate52 = false ns.Range.Tick()
  check(near.alpha == 1, "range: one miss doesn't fade")
  ns.Range.Tick() ns.Range.Tick()
  check(near.alpha == 0.5, "range: three misses do")
  reach.nameplate52 = true ns.Range.Tick()
  check(near.alpha == 1, "range: back in range at once")
  far.alpha = 1 ns.Range.Tick()
  check(far.alpha == 0.5, "range: Blizzard's reset is undone")
  reach.nameplate51 = nil ns.Range.Tick()
  check(far.alpha == 1 and ignore == false, "range: unknown stays bright")
  -- With the game's own fading: never below 30% in all.
  reach.nameplate51 = false
  PLATES.nameplate51.alpha = 0.5
  for _ = 1, 3 do ns.Range.Tick() end
  check(math.abs(far.alpha - 0.6) < 1e-9 and far.CastBarsContainer.alpha == 0.5, "range: stops at 30% together with the game's fading")
  PLATES.nameplate51.alpha = SECRET ns.Range.Tick()
  check(far.alpha == 0.5, "range: a hidden plate opacity is never read")
  PLATES.nameplate51.alpha = 1
  target = "nameplate51" ns.Range.Tick()
  check(far.alpha == 1, "range: your target never fades")
  ns.db.range.keepTarget = false for _ = 1, 3 do ns.Range.Tick() end
  check(far.alpha == 0.5, "range: your target fades when asked to")
  ns.db.range.keepTarget, target = true, nil
  dead = true ns.Range.Tick()
  check(far.alpha == 1, "range: nothing fades while you are dead")
  dead = false
  reach.nameplate51 = SECRET ns.Range.Tick()
  check(rawequal(far.alphaFrom[1], SECRET) and far.alphaFrom[2] == 1 and far.alphaFrom[3] == 0.5, "range: a hidden answer goes to the game unread")
  reach.nameplate51 = false
  ns.db.range.by = "kick" ns.UpdateCVars() ns.RefreshAll()
  check(asked == 2139, "range: measured with your kick")
  ns.db.range.by = "spell" ns.UpdateCVars()
  -- A pooled frame goes back clean.
  for _ = 1, 3 do ns.Range.Tick() end
  check(far.alpha == 0.5, "range: faded before its unit leaves")
  local plate = PLATES.nameplate51
  plate.UnitFrame = nil
  fire("NAME_PLATE_UNIT_REMOVED", "nameplate51")
  check(far.alpha == 1 and not far.lensRange.on, "range: a frame given back is bright")
  plate.UnitFrame = far
  fire("NAME_PLATE_UNIT_ADDED", "nameplate51")
  check(far.alpha == 0.5, "range: a new plate out of range fades at once")
  ns.db.range.enabled = false ns.RefreshAll()
  check(far.alpha == 1, "range: off")
  ns.db.range.enabled = true
  IsPlayerSpell = function() return false end
  ns.Range.Forget() ns.RefreshAll()
  check(far.alpha == 1 and ns.Range.Spell() == nil, "range: no spell to measure with, nothing fades")
  check(#(ns.state.errors or {}) == errs, "range: no errors")
  for i, e in ipairs(ns.state.errors or {}) do if i <= #ns.state.errors - errs then print(e) end end
  for i = 51, 53 do fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i) end
  WORLD.units, WORLD.instance = {}, "none"
  GetTime, C_Spell, UnitIsUnit, IsPlayerSpell, UnitClass, UnitIsDeadOrGhost = realTime, realSpell, realIsUnit, realKnown, realUnitClass, realDead
  ns.Range.Forget()
  fire("PLAYER_ENTERING_WORLD")
end

-- Settings that can't change anything right now are greyed out, and the preview shows class bars.
do
  local rows = {}
  for _, tab in ipairs(ns.Options.TABS) do for _, row in ipairs(tab.rows) do if row[1] then rows[row[1]] = row end end end
  local function off(path) return rows[path].disabled ~= nil and rows[path].disabled() and true or false end
  local s, c, f = ns.db.style, ns.db.cast, ns.db.friends
  local was = { s.stackEnemies, s.stackFriends, c.enabled, c.enemy, c.friendly, c.kickCheck, f.enabled, f.hideBars, f.where, s.enemyClassBars, s.friendlyClassBars }
  s.stackEnemies, s.stackFriends = false, false
  check(off("style.overlapV") and off("style.stackBy"), "options: stacking off greys its spacing")
  s.stackEnemies = true
  check(not off("style.overlapV") and not off("style.stackBy"), "options: stacking on wakes it")
  c.enabled, c.enemy, c.friendly, c.kickCheck = true, false, true, true
  check(off("cast.kickCheck") and off("cast.noKick") and off("cast.precogShield") and not off("cast.height"), "options: kick settings need enemy cast bars")
  c.friendly = false
  check(off("cast.height") and not off("cast.enemy") and not off("cast.friendly"), "options: no cast bars, nothing to style")
  c.enemy = true
  check(not off("cast.kickCheck") and not off("cast.noKick"), "options: kick settings wake with enemy cast bars")
  f.enabled, f.hideBars = false, false
  check(off("friends.nameSize"), "options: ally name size needs allies as names")
  f.hideBars, f.where = true, "always"
  check(off("style.friendlyClassBars") and not off("friends.nameSize"), "options: no ally bars to colour")
  local sync = rows["style.matchBGLens"]
  check((sync.when() and true or false) == ns.Style.HasBGLens(), "options: Sync Lens styling only shows with BG Lens")
  local plate = ns.API.CreateSamplePlate(UIParent)
  local r
  plate.bar.SetStatusBarColor = function(_, red) r = red end
  s.enemyClassBars = false ns.API.DrawSamplePlate(plate, "enemy")
  local plain = r
  s.enemyClassBars = true ns.API.DrawSamplePlate(plate, "enemy")
  check(plain == 0.8 and r == RAID_CLASS_COLORS.WARRIOR.r, "preview: class-coloured enemy bar")
  s.stackEnemies, s.stackFriends, c.enabled, c.enemy, c.friendly, c.kickCheck, f.enabled, f.hideBars, f.where, s.enemyClassBars, s.friendlyClassBars = unpack(was, 1, 11)
end

-- The settings preview: everything a sample draws stays inside the box and off its caption.
do
  local errs = #(ns.state.errors or {})
  local c, st, i, h = ns.db.cast, ns.db.style, ns.db.icons, ns.db.healer
  local was = { c.enabled, c.enemy, c.friendly, c.height, c.textSize, c.showTarget, c.targetPlace, c.kickIcon, c.kickIconPlace, st.plateWidth, i.size, h.size }
  c.enabled, c.enemy, c.friendly, c.showTarget, c.targetPlace, c.kickIcon, c.kickIconPlace, st.plateWidth = true, true, true, true, "right", "always", "right", 185
  local bad, moved, side
  do -- a page title stops short of the buttons, whatever its length
    local function Text(size, len)
      local t = { size = size }
      function t:GetFont() return "f", self.size, "" end
      function t:SetFont(_, s) self.size = s end
      function t:GetStringWidth() return self.size * 0.53 * len end
      return t
    end
    local page = { GetWidth = function() return 691 end }
    local normal, long = Text(16, 36), Text(16, 48)
    ns.Options.FitTitle(page, normal, Text(10, 6)) ns.Options.FitTitle(page, long, Text(10, 6))
    check(normal.size == 16, "options title: Arena and battlegrounds fits at full size")
    check(long.size < 16 and 10 + long:GetStringWidth() + 8 + 32 < 691 - 312, "options title: a longer one shrinks to fit")
  end
  for _, look in ipairs({ { 0, 0, 26, 0 }, { 30, 16, 26, 0 }, { 30, 20, 64, 64 } }) do
    c.height, c.textSize, i.size, h.size = unpack(look)
    for _, tab in ipairs(ns.Options.TABS) do if not tab.noPreview then
      local page = ns.Options.Page(tab.key) page:Show() page.scripts.OnShow(page)
      for _, p in ipairs({ page.preview.enemy, tab.key ~= "who" and page.preview.ally or nil, page.preview.carrier }) do
        local f = p.fit
        if not f or f.top > f.room / 2 - 3.9 or f.bottom < -f.room / 2 + 17.9 then bad = tab.key .. " " .. look[1] end
      end
      if tab.key ~= "matches" and page.preview.enemy.fit.right > 116.1 then bad = tab.key .. " right edge" end
      if tab.key == "names" and look[1] == 30 and look[3] == 26 then moved = page.preview.enemy.fit.scale end
      if tab.key == "matches" then
        local a, b, e = page.preview.ally.fit, page.preview.carrier.fit, page.preview.enemy.fit
        if a.from < 7.9 or b.from < a.to + 7.9 or e.from < b.to + 7.9 or e.to > e.width - 7.9 then bad = "matches side by side " .. look[1] end
        if look[1] == 30 and look[3] == 26 then side = e.scale end
      end
      page:Hide() page.scripts.OnHide(page)
    end end
  end
  check(side and side > 0.9, "preview: three samples side by side stay readable (" .. tostring(side) .. ")")
  check(not bad, "preview: samples fit in the box on every page (" .. tostring(bad) .. ")")
  check(moved == 1, "preview: Oliver's cast bar fits at full size (" .. tostring(moved) .. ")")
  check(#(ns.state.errors or {}) == errs, "preview: no errors " .. tostring((ns.state.errors or {})[1]))
  c.enabled, c.enemy, c.friendly, c.height, c.textSize, c.showTarget, c.targetPlace, c.kickIcon, c.kickIconPlace, st.plateWidth, i.size, h.size = unpack(was, 1, 12)
end

-- 0.5.8: messages move down in saved profiles, unless the player placed them. Last, as it loads another save.
LensPlatesDB = { profiles = { Default = { messages = { enabled = true, top = 150, x = 0, size = 18 } },
  Mine = { messages = { top = 150, x = 40 } }, Low = { messages = { top = 400, x = 0 } } } }
fire("ADDON_LOADED", "LensPlates")
check(ns.db.messages.top == 290 and ns.db.messages.size == 18, "messages: moved below BG Lens's, text size kept")
check(LensPlatesDB.profiles.Mine.messages.top == 150 and LensPlatesDB.profiles.Low.messages.top == 400, "messages: a place of your own is kept")
ns.db.messages.top = 150
fire("ADDON_LOADED", "LensPlates")
check(ns.db.messages.top == 150, "messages: moved once only")

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
return fails
