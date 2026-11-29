-- Run: python3 tests/run.py  (loads the addon files in TOC order against stub_wow.lua)
local ns = ...
local handler = FRAMES[1].scripts.OnEvent -- Core's event frame is created first
local core = FRAMES[1]
local function fire(e, a) handler(core, e, a) end
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1 print("FAIL: " .. msg) else print("ok:   " .. msg) end end

fire("ADDON_LOADED", "LensPlates")
check(LensPlatesDB.icons.enabled == true, "defaults loaded")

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
check(p1.lensHolder.number.shown and p1.lensHolder.number.text == "2", "arena number 2 on matched enemy plate")
check(p1.UnitFrame.name.alpha == 0, "name replaced by arena number")
check(p1.lensHolder.icon.shown and p1.lensHolder.icon.tex.texture == "secret-spec-2", "enemy arena icon falls back to Blizzard-drawn spec when class is hidden")
LensPlatesDB.icons.enemyKind = "spec"; ns.RefreshAll()
check(p1.lensHolder.icon.tex.texture == "secret-spec-2", "enemy arena spec drawn by Blizzard helper")
check(p2.lensHolder.icon.shown and (p2.lensHolder.icon.tex.atlas or ""):find("Healer"), "friendly healer icon")
check(p3.lensHolder.totem.shown and p3.lensHolder.totem.tex.texture:find("StoneClaw"), "generic totem icon")
check(p4.lensHolder.totem.tex.texture:find("Brilliance"), "casting totem = Capacitor")
check(C_CVar.GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits") == "1", "friendly players shown as names")
check(p2.UnitFrame.name.font and p2.UnitFrame.name.font[2] == 20, "friendly name enlarged")
check(C_CVar.GetCVar("nameplateShowEnemyMinions") == "0" and C_CVar.GetCVar("nameplateShowEnemyTotems") == "1", "PvP totem CVars set")
check(p2.UnitFrame.name.textColor ~= nil, "friendly name class coloured")

-- Turning features off hides them.
LensPlatesDB.arena.enabled = false; LensPlatesDB.healer.enabled = false; ns.RefreshAll()
check(not p1.lensHolder.number.shown and p1.UnitFrame.name.alpha == 1, "arena numbers off restores the name")
check(p2.lensHolder.icon.shown and (p2.lensHolder.icon.atlas or p2.lensHolder.icon.tex.atlas or ""):find("classicon"), "healer off falls back to class icon")
LensPlatesDB.arena.enabled = true; LensPlatesDB.healer.enabled = true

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
check(PLATES.nameplate1.lensHolder.icon.tex.texture == 132486, "enemy flag carrier icon via arena unit name match")
check((PLATES.nameplate2.lensHolder.icon.tex.atlas or ""):find("Healer"), "enemy healer from scoreboard role")
check(PLATES.nameplate3.lensHolder.icon.tex.texture == 1119885, "friendly orb carrier from own plate")
check(not PLATES.nameplate1.lensHolder.number.shown, "no arena numbers in BGs")

-- City: PvP icons hidden by default, CVars restored.
WORLD.instance, WORLD.resting = "none", true
fire("PLAYER_ENTERING_WORLD")
check(not PLATES.nameplate2.lensHolder.icon.shown, "icons hidden in city by default")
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
check(p4c.UnitFrame.name.font and p4c.UnitFrame.name.font[2] == 20 and p4c.UnitFrame.name.textColor, "other-faction player gets big class-coloured name")
LensPlatesDB.friends.enabled = false; ns.UpdateCVars(); ns.RefreshAll()
check(p4c.UnitFrame.healthBar.alpha == 1, "friends off brings the bar back")
check(C_CVar.GetCVar("nameplateShowEnemies") == "0", "friends off restores the enemy plate setting")
LensPlatesDB.friends.enabled = true; ns.UpdateCVars(); ns.RefreshAll()
-- If the name lives inside the bar, hiding the bar would hide the player: leave it.
p4c.UnitFrame.name.parent = p4c.UnitFrame.healthBar
ns.RefreshAll()
check(p4c.UnitFrame.healthBar.alpha == 1, "bar that holds the name is never hidden")
LensPlatesDB.style.alwaysShow = false; LensPlatesDB.friends.enabled = false; ns.UpdateCVars()
check(C_CVar.GetCVar("nameplateShowAll") == "0", "Always show off restores the player's setting")
LensPlatesDB.style.alwaysShow = true; LensPlatesDB.friends.enabled = true; ns.UpdateCVars()
WORLD.units.nameplate4 = nil

-- Strangers in a city: role from the tooltip spec line.
LensPlatesDB.icons.where = "always"; LensPlatesDB.icons.friendlyKind = "role"
WORLD.units.nameplate5 = { player = true, friend = true, name = "Shadowguy", class = "PRIEST", classID = 5, tipSpec = "Shadow Priest" }
WORLD.units.nameplate6 = { player = true, friend = true, name = "Holyguy", class = "PRIEST", classID = 5, tipSpec = "Holy Priest" }
WORLD.units.nameplate7 = { player = true, friend = true, name = "Nospec", class = "PRIEST", classID = 5 }
for _, u in ipairs({ "nameplate5", "nameplate6", "nameplate7" }) do fire("NAME_PLATE_UNIT_ADDED", u) end
check((PLATES.nameplate5.lensHolder.icon.tex.atlas or ""):find("DPS"), "city stranger: DPS role from tooltip spec")
check((PLATES.nameplate6.lensHolder.icon.tex.atlas or ""):find("Healer"), "city stranger: healer role from tooltip spec")
check((PLATES.nameplate7.lensHolder.icon.tex.atlas or ""):find("classicon"), "no spec in tooltip falls back to class")
LensPlatesDB.icons.roles.DAMAGER = false; LensPlatesDB.icons.roleFallback = false; ns.RefreshAll()
check(not PLATES.nameplate5.lensHolder.icon.shown, "healers only: DPS icon hidden")
check(PLATES.nameplate6.lensHolder.icon.shown, "healers only: healer icon still shown")
check(not PLATES.nameplate7.lensHolder.icon.shown, "healers only: unknown role shows nothing when fallback is off")
LensPlatesDB.icons.roles.DAMAGER = true; LensPlatesDB.icons.roleFallback = true
for _, u in ipairs({ "nameplate5", "nameplate6", "nameplate7" }) do WORLD.units[u] = nil end
LensPlatesDB.icons.where = "pvp"; LensPlatesDB.icons.friendlyKind = "class"

-- Fonts: chosen face and shadow on names, back to Blizzard's when style is off.
WORLD.units.nameplate5 = { player = true, friend = true, name = "Fonty", class = "MAGE" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
LensPlatesDB.style.font = "arialn"; LensPlatesDB.style.shadow = true; ns.RefreshAll()
local nm = PLATES.nameplate5.UnitFrame.name
check(nm.font and nm.font[1]:find("ARIALN") and nm.shadow and nm.shadow[1] == 1, "font face and shadow applied to names")
LensPlatesDB.style.enabled = false; ns.RefreshAll()
check(nm.shadow[1] == 0 and not nm.font[1]:find("ARIALN"), "style off restores font and shadow")
LensPlatesDB.style.enabled = true; LensPlatesDB.style.font = "blizzard"; LensPlatesDB.style.shadow = false
WORLD.units.nameplate5 = nil

-- Names above the bar on enemy/NPC plates, survive Blizzard re-anchoring, restore when off.
WORLD.units.nameplate5 = { name = "Training Dummy" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
local dn = PLATES.nameplate5.UnitFrame.name
check(dn.points[1] and dn.points[1][1] == "BOTTOM" and dn.points[1][3] == "TOP", "name sits above the bar, centred")
LensPlatesDB.style.nameAlign = "LEFT"; ns.RefreshAll()
check(dn.points[1][1] == "BOTTOMLEFT" and dn.justify == "LEFT", "name aligned left")
dn:ClearAllPoints(); dn:SetPoint("CENTER", PLATES.nameplate5.UnitFrame.healthBar, "CENTER")
check(dn.points[1][1] == "BOTTOMLEFT", "Blizzard re-anchor is undone")
LensPlatesDB.style.nameAbove = false; ns.RefreshAll()
check(dn.points[1] == nil or dn.points[1][1] ~= "BOTTOMLEFT", "name above off gives the name back")
LensPlatesDB.style.nameAbove = true; LensPlatesDB.style.nameAlign = "CENTER"
WORLD.units.nameplate5 = nil

-- Personal resource display: never touched.
WORLD.units.nameplate9 = { player = true, friend = true, self = true, name = "Davethemage", class = "MAGE" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate9")
check(PLATES.nameplate9.UnitFrame.healthBar.alpha == 1 and not PLATES.nameplate9.UnitFrame.name.font, "own plate left alone (bar shown, font untouched)")
WORLD.units.nameplate9 = nil

-- Test mode shows samples anywhere.
WORLD.units.nameplate3.carrier = nil
SlashCmdList.LENSPLATES("test")
check(PLATES.nameplate3.lensHolder.icon.shown, "test mode shows samples in city")
check((PLATES.nameplate3.lensHolder.icon.tex.atlas or ""):find("mage"), "test mode keeps the real class (mage), samples only fill gaps")
SlashCmdList.LENSPLATES("test")

-- Options window: builds, every row becomes a control, settings write by path, tabs reset.
MinimalSliderWithSteppersMixin = { Label = { Right = 1 }, Event = { OnValueChanged = 1 } }
UISpecialFrames = {}
ns.Options.Build()
check(ns.Options.Open() == true, "options window opens")
local rows = 0
for _, tab in ipairs(ns.Options.TABS) do
  for _, row in ipairs(tab.rows) do if row[1] then rows = rows + 1 end end
end
check(#ns.Options.controls == rows and rows > 50, "every option row has a working control (" .. rows .. ")")
ns.Options.SetValue("icons.roles.TANK", false)
check(LensPlatesDB.icons.roles.TANK == false, "nested setting writes")
ns.Options.SetValue("style.nameSize", 18)
for _, tab in ipairs(ns.Options.TABS) do if tab.key == "names" then ns.Options.ResetTab(tab) end end
check(LensPlatesDB.style.nameSize == 0 and LensPlatesDB.icons.roles.TANK == false, "reset only touches its own tab")
for _, tab in ipairs(ns.Options.TABS) do ns.Options.SelectTab(tab.key) end
check(#(LensPlatesDB.errors or {}) == 0, "no errors building tabs and previews: " .. tostring((LensPlatesDB.errors or {})[1]))
ns.Options.SetValue("icons.roles.TANK", true)

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
return fails
