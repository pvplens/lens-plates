tinsert = table.insert
strmatch = string.match
GetSpellInfo = function(id) return "spell" .. id end
GetLocale = GetLocale or function() return "enUS" end
WOW_PROJECT_ID, WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC, WOW_PROJECT_BURNING_CRUSADE_CLASSIC, WOW_PROJECT_WRATH_CLASSIC, WOW_PROJECT_CATACLYSM_CLASSIC, WOW_PROJECT_MISTS_CLASSIC = 1, 1, 2, 5, 11, 14, 19
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
-- Minimal fake WoW API for smoke tests. Secret values are a sentinel that errors on any use.
SECRET = setmetatable({}, {
  __tostring = function() error("touched a secret value") end,
  __eq = function() error("compared a secret value") end,
  __lt = function() error("compared a secret value") end,
  __concat = function() error("concatenated a secret value") end,
})
issecretvalue = function(v) return rawequal(v, SECRET) end
issecure = function() return false end
unpack = unpack or table.unpack
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
GetTime = os.clock
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
UNKNOWNOBJECT = "Unknown"
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 0.5, b = 0 } end })
CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, 0.25, 0, 0.25 } end })
Enum = { PvPUnitClassification = { FlagCarrierHorde = 0, FlagCarrierAlliance = 1, FlagCarrierNeutral = 2,
  OrbCarrierBlue = 7, OrbCarrierGreen = 8, OrbCarrierOrange = 9, OrbCarrierPurple = 10 } }
C_Texture = { GetAtlasInfo = function(a) return {} end }
GameFontNormal = { GetFont = function() return STANDARD_TEXT_FONT, 12, "" end }
-- Font families (Blizzard's nameplate font: Friz for Latin, its Russian cut for Cyrillic).
local function FontObj(file, h, flags) return { GetFont = function() return file, h, flags end } end
local plateMembers = { roman = FontObj("Fonts\\FRIZQT__.TTF", 12, "SLUG"), russian = FontObj("Fonts\\FRIZQT___CYR.TTF", 12, "SLUG") }
SystemFont_NamePlate = { GetName = function() return "SystemFont_NamePlate" end,
  GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "SLUG" end,
  GetFontObjectForAlphabet = function(self, a) return plateMembers[a] end }
FONT_FAMILIES = {}
function CreateFontFamily(name, members)
  local fam = { name = name, members = members, GetFont = function() return members[1].file, members[1].height, members[1].flags end }
  FONT_FAMILIES[name] = fam
  return fam
end
hooksecurefunc = function(t, name, fn)
  local orig = t[name]
  t[name] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
end
InCombatLockdown = function() return false end
C_Timer = { NewTicker = function(every, fn) if every == 0.5 then TICK = fn end return { Cancel = function() end } end, After = function() end }
LOG = {}

local function Region(kind)
  local r = { kind = kind, shown = true, points = {}, alpha = 1 }
  local m = {}
  function m:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function m:ClearAllPoints() self.points = {} end
  function m:SetAllPoints() end
  function m:SetSize(w, h) self.w, self.h = w, h end
  function m:SetHeight(h) self.h = h end
  function m:GetHeight() return self.h or 0 end
  function m:Show() self.shown = true end
  function m:Hide() self.shown = false end
  function m:SetShown(v) self.shown = v and true or false end
  function m:IsShown() return self.shown end
  function m:IsVisible() return self.shown end
  function m:SetAlpha(a) self.alpha = a end
  function m:GetAlpha() return self.alpha end
  function m:SetTexture(t) self.texture = t end
  function m:GetTexture() return self.texture end
  function m:SetAtlas(a) self.atlas = a self.texture = nil end
  function m:SetTexCoord() end
  function m:SetBlendMode(b) self.blend = b end
  function m:HookScript(k, fn) self.hookedScripts = self.hookedScripts or {} self.hookedScripts[k] = fn end
  function m:SetVertexColor(...) self.color = { ... } end
  function m:SetColorTexture(...) self.color = { ... } end
  function m:SetDesaturated() end
  function m:AddMaskTexture() end
  function m:RemoveMaskTexture() end
  function m:SetFont(f, s, o) self.font = { f, s, o } self.fontObject = nil end
  function m:SetFontObject(obj) self.fontObject = obj local f, s, o = obj.GetFont() self.font = { f, s, o } self.textColor = { 1, 1, 1 } end
  function m:GetFontObject() return self.fontObject end
  function m:SetTextHeight(h) self.textHeight = h end
  function m:GetTextColor() return unpack(self.textColor or { 1, 1, 1 }) end
  function m:GetFont() return (self.font or {})[1] or STANDARD_TEXT_FONT, (self.font or {})[2] or 10, (self.font or {})[3] or "" end
  function m:SetText(t) self.text = t end
  function m:SetTextColor(r, g, b) self.textColor = { r, g, b } end
  function m:CreateTexture() return Region("Texture") end
  function m:CreateMaskTexture() return Region("Mask") end
  function m:CreateFontString() return Region("FontString") end
  function m:SetFrameLevel(l) self.level = l end
  function m:GetFrameLevel() return self.level or 1 end
  function m:GetParent() return self.parent end
  function m:SetShadowOffset(x, y) self.shadow = { x, y } end
  function m:GetShadowOffset() return 0, 0 end
  function m:SetShadowColor() end
  function m:GetNumPoints() return #self.points end
  function m:GetPoint(i) return unpack(self.points[i]) end
  function m:SetJustifyH(j) self.justify = j end
  function m:GetJustifyH() return self.justify or "CENTER" end
  function m:RegisterEvent(e) end
  function m:UnregisterEvent() end
  function m:SetScript(k, fn) self.scripts = self.scripts or {} self.scripts[k] = fn end
  function m:IsForbidden() return false end
  function m:SetStatusBarTexture(t) self.barTexture = t end
  function m:GetStatusBarTexture() self.fill = self.fill or Region("Texture") return self.fill end
  function m:SetStatusBarColor() end
  function m:SetValue(v) self.value = v end
  function m:GetValue() return self.value or 0 end
  function m:SetMinMaxValues(a, b) self.min, self.max = a, b end
  function m:SetEditModePreviewEnabled() end
  function m:AddAuraSlot(name, filter, opts) self.slots = (self.slots or 0) + 1 end
  function m:SetUnit(u) self.unit = u end
  function m:SetEnabled(v) self.enabled = v end
  function m:SetCooldown(start, dur) self.cooldown = { start, dur } end
  function m:Clear() self.cooldown = nil end
  function m:SetAlphaFromBoolean(v, a, b) self.alphaFrom = { v, a, b } end
  function m:SetVertexColorFromBoolean(v, a, b) self.colorFrom = { v, a, b } end
  -- Anything else a widget is asked to do is accepted and ignored.
  return setmetatable(r, { __index = function(_, k) if m[k] then return m[k] end
    if k == "CreateAnimationGroup" or k == "CreateAnimation" then return function() return Region("Animation") end end
    if k == "Play" or k == "IsPlaying" then return function() end end
    if type(k) == "string" and (k:match("^Set%u") or k:match("^Get%u") or k:match("^Enable") or k:match("^Register")
    or k:match("^Start") or k:match("^Stop") or k:match("^Init") or k:match("^Generate") or k:match("^Setup")
    or k:match("^Add") or k:match("^Highlight") or k:match("^Remove") or k:match("^Create")) then return function() end end end })
end
FRAMES = {}
CreateFrame = function(kind, name, parent, template)
  local f = Region(kind)
  FRAMES[#FRAMES + 1] = f
  return f
end

-- World state the tests change.
WORLD = { instance = "none", resting = true, solo = false, units = {}, arena = {}, scores = {} }
IsInInstance = function() return WORLD.instance ~= "none", WORLD.instance end
GetInstanceInfo = function() return "Somewhere", WORLD.instance, 0, "", 0, 0, false, WORLD.instanceID or (WORLD.instance == "none" and 0 or 529) end
GetClassInfo = function(id) local t = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID" } return t[id], t[id], id end
IsResting = function() return WORLD.resting end
C_PvP = {
  IsSoloRBG = function() return WORLD.solo end,
  GetScoreInfo = function(i) return WORLD.scores[i] end,
}
GetNumBattlefieldScores = function() return #WORLD.scores end
RequestBattlefieldScoreData = function() end
GetNormalizedRealmName = function() return "Silvermoon" end
local function U(unit) return WORLD.units[unit] or WORLD.arena[unit] or {} end
UnitExists = function(u) return WORLD.units[u] ~= nil or WORLD.arena[u] ~= nil end
UnitIsDeadOrGhost = function(u) return U(u).ghost or false end
UnitIsUnit = function(a, b) return b == "player" and U(a).self or false end
UnitIsPlayer = function(u) return U(u).player or false end
UnitIsFriend = function(_, u) return U(u).friend or false end
UnitCanAttack = function(_, u) return not (U(u).friend or U(u).peaceful) end
UnitIsMinion = function(u) return U(u).minion or false end
UnitIsOtherPlayersPet = function(u) return U(u).pet or false end
UnitName = function(u) return U(u).name, nil end
-- The localised class name is the token in title case ("Priest"), as on an English client.
UnitClass = function(u)
  local c = U(u).class
  local shown = (type(c) == "string" and c ~= "") and (c:sub(1, 1) .. c:sub(2):lower()) or "x"
  return shown, c, U(u).classID
end
UnitGroupRolesAssigned = function(u) return U(u).role or "NONE" end
UnitPvpClassification = function(u) return U(u).carrier end
UnitCastingInfo = function(u) return U(u).casting end
UnitChannelInfo = function(u) return U(u).channel end
GetArenaOpponentSpec = function(i) return SECRET end
GetSpecializationInfoByID = function(id)
  if id == 258 then return 258, "Shadow", "", 136207, "DAMAGER" end
  if id == 257 then return 257, "Holy", "", 237542, "HEALER" end
  return id, "Spec", "", 12345, "HEALER" end
GetNumSpecializationsForClassID = function(c) return c == 5 and 3 or 0 end
GetSpecializationInfoForClassID = function(c, i) return ({ 256, 257, 258 })[i], ({ "Discipline", "Holy", "Shadow" })[i] end
C_TooltipInfo = { GetUnit = function(u) return { lines = { { leftText = U(u).name }, { leftText = "Level 90 Void Elf (Player)" }, U(u).tipSpec and { leftText = U(u).tipSpec } or nil } } end }
-- As Blizzard's: specPortrait gets the spec's icon; roleIcon gets the caller's art for the role
-- (WORLD.arenaRoles) and is shown only when there is one.
UnitFrameUtil = { UpdateArenaOpponentSpecDisplay = function(elements, i, map)
  if elements.specPortrait then elements.specPortrait:SetTexture("secret-spec-" .. i) end
  if elements.roleIcon then
    local role = WORLD.arenaRoles and WORLD.arenaRoles[i]
    if role then elements.roleIcon:SetTexture(map[role]) end
    elements.roleIcon:SetShown(role ~= nil)
    elements.roleIcon:SetSize(12, 12)
  end
end }
AuraUtil = { AuraFilters = { Helpful = "HELPFUL", Important = "IMPORTANT" },
  CreateFilterString = function(...) return table.concat({ ... }, "|") end }
C_CVar = { GetCVar = function(n) CVARS = CVARS or {} return CVARS[n] or ((n == "nameplateShowEnemies" or n == "nameplateShowAll") and "0") or "1" end,
  SetCVar = function(n, v) CVARS = CVARS or {} CVARS[n] = v end }
Settings = nil -- options panel not exercised here
print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end io.write(table.concat(t, " "), "\n") end

PLATES = {}
C_NamePlate = { GetNamePlateForUnit = function(unit)
  if not WORLD.units[unit] then return nil end
  local p = PLATES[unit]
  if not p then
    p = Region("NamePlate")
    p.UnitFrame = Region("Frame")
    p.UnitFrame.name = Region("FontString")
    p.UnitFrame.healthBar = Region("StatusBar")
    p.UnitFrame.name:SetPoint("CENTER", p.UnitFrame.healthBar, "CENTER")
    p.UnitFrame.CastBarsContainer = Region("Frame")
    p.UnitFrame.CastBarsContainer.castBar = Region("StatusBar")
    p.UnitFrame.CastBarsContainer.castBar:Hide()
    PLATES[unit] = p
  end
  return p
end, GetNamePlates = function() local t = {} for _, p in pairs(PLATES) do t[#t + 1] = p end return t end }
SlashCmdList = {}
