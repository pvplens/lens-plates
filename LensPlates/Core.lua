-- Lens Plates core: settings, safe value helpers, context and the plate registry.
-- Rule for the whole addon: never compare, test or do maths on a value until ns.Readable
-- has confirmed it is not secret. Secret values may only be handed to Blizzard widgets.

local ADDON, ns = ...
local L = ns.L
LensPlates = ns -- handy for /dump while testing

-- Read from the .toc, so the version shown in Options never goes stale.
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
ns.version = (GetMeta and GetMeta(ADDON, "Version")) or "1.0.1"

local issecret = issecretvalue or function() return false end

-------------------------------------------------------------------------------
-- Safe helpers

-- Returns value when it is plain and (optionally) of the given type, otherwise nil.
function ns.Readable(value, kind)
	if issecret(value) or type(value) == "nil" then return nil end
	if kind and type(value) ~= kind then return nil end
	return value
end

-- pcall wrapper that returns the function's results, or nothing on error or missing function.
function ns.Call(fn, ...)
	if type(fn) ~= "function" then return end
	local results = { pcall(fn, ...) }
	if not results[1] then return end
	return unpack(results, 2, 9)
end

local readable, call = ns.Readable, ns.Call

local localRealm
local function LocalRealm()
	if not localRealm then
		localRealm = (readable(call(GetNormalizedRealmName), "string") or readable(call(GetRealmName), "string") or "")
			:gsub("[%s%-]", ""):lower()
	end
	return localRealm
end

-- A lower-case "name-realm" key for a player, or nil when the name is hidden.
function ns.NameKey(name, realm)
	name = readable(name, "string")
	if not name or name == "" or name == UNKNOWNOBJECT then return nil end
	local base, nameRealm = name:match("^([^%-]+)%-(.+)$")
	base = base or name
	realm = nameRealm or readable(realm, "string")
	if not realm or realm == "" then realm = LocalRealm() end
	return (base .. "-" .. realm:gsub("[%s%-]", "")):lower()
end

function ns.UnitKey(unit)
	if not unit then return nil end
	if readable(call(UnitIsPlayer, unit), "boolean") ~= true then return nil end
	return ns.NameKey(call(UnitName, unit))
end

-------------------------------------------------------------------------------
-- Context: where the player is right now.

function ns.Context()
	local _, instanceType = call(IsInInstance)
	instanceType = readable(instanceType, "string") or "none"
	if instanceType == "arena" then return "arena" end
	if instanceType == "pvp" then
		if C_PvP and readable(call(C_PvP.IsSoloRBG), "boolean") then return "blitz" end
		return "bg"
	end
	if instanceType == "party" then return "dungeon" end
	if instanceType == "raid" then return "raid" end
	if readable(call(IsResting), "boolean") then return "city" end
	return "world"
end

-- "Show in" choices used by every feature.
ns.WHERE = {
	{ "pvp", "Arena, battlegrounds and Blitz" },
	{ "arena", "Arena only" },
	{ "bgs", "Battlegrounds and Blitz only" },
	{ "pvpworld", "PvP and open world" },
	{ "always", "Everywhere" },
}
local WHERE_MATCH = {
	pvp = { arena = true, bg = true, blitz = true },
	arena = { arena = true },
	bgs = { bg = true, blitz = true },
	pvpworld = { arena = true, bg = true, blitz = true, world = true },
	always = { arena = true, bg = true, blitz = true, world = true, city = true, dungeon = true, raid = true },
}
function ns.ShowsHere(where)
	if ns.testMode then return true end
	local match = WHERE_MATCH[where or "pvp"] or WHERE_MATCH.pvp
	return match[ns.context or ns.Context()] == true
end

-- Which features the open settings page shows samples of (ns.previewTab is the page's key).
local PAGE_SHOWS = { show = { range = true }, who = { targets = true, targetedBy = true }, matches = { arena = true, bgs = true } }

-- Arena numbers only mean something in an arena (Solo Shuffle included). Test mode's sample
-- numbers show only while the Arena settings page is open, and never in a battleground or
-- Blitz; in an arena only the real numbers show.
function ns.PreviewShows(feature)
	local page = ns.previewTab
	if page == nil then return false end
	local more = PAGE_SHOWS[page]
	return page == feature or (more ~= nil and more[feature] == true)
end

function ns.TestShowsArenaNumbers()
	local where = ns.context
	if where == "arena" or where == "bg" or where == "blitz" then return false end
	return ns.PreviewShows("arena")
end

-- The icon slot's settings. Arenas use the Icons page like everywhere else (0.3.91).
function ns.IconDB()
	return ns.db.icons
end

-- Test mode previews one kind of match. Flag and orb carriers belong to battlegrounds, so
-- their samples show in a battleground or Blitz, on the Battlegrounds settings page, or when
-- arena numbers are off. An arena setup (arena numbers on) previews arena numbers only.
function ns.TestShowsCarriers()
	local where = ns.context
	if where == "bg" or where == "blitz" then return true end
	if where == "arena" then return false end
	if ns.PreviewShows("bgs") then return true end
	return not (ns.db and ns.db.arena and ns.db.arena.enabled)
end

-- On the Totems page, test mode turns your target into an enemy totem. It steps through each
-- kind the page has settings for, a few seconds each: Psyfiend (purple, time left), Capacitor
-- (blue), a totem with an important buff (Grounding, warm glow) and one with another buff.
local TEST_TOTEMS = { "psyfiend", "capacitor", "grounding", "healingStream" }
ns.TEST_TOTEM_SECONDS = 4
function ns.TestTotem()
	local step = math.floor(GetTime() / ns.TEST_TOTEM_SECONDS)
	return TEST_TOTEMS[step % #TEST_TOTEMS + 1]
end

-------------------------------------------------------------------------------
-- Settings. Every feature can be switched off and customised.

ns.defaults = {
	icons = {
		enabled = true, where = "pvp",
		friendly = true, friendlyKind = "class",
		enemy = true, enemyKind = "class",
		size = 26, x = 0, y = 4, shape = "circle", border = true,
		borderSize = 2, borderColor = { r = 0, g = 0, b = 0 },
		roleShow = "all", roleStyle = "ring",
	},
	cast = {
		enabled = true, enemy = true, friendly = true, height = 0, width = 0, texture = "blizzard",
		showName = true, showTarget = true, showIcon = true, textSize = 0, iconSize = 0,
		timer = true, highlightImportant = true, highlightOnMe = true, spark = "pip",
		iconPlace = "left", textAlign = "CENTER", targetPlace = "right", whoKicked = "icon", font = "names", outline = "OUTLINE",
		interruptible = { r = 0.2, g = 0.75, b = 0.25 },
		uninterruptible = { r = 0.55, g = 0.55, b = 0.55 },
		channel = { r = 0.2, g = 0.75, b = 0.25 },
		interrupted = { r = 0.9, g = 0.15, b = 0.15 },
		kickCheck = true, noKick = { r = 0.6, g = 0.35, b = 0.9 },
		kickLine = true, kickLineColor = { r = 1, g = 0.95, b = 0.7 },
		kickIcon = "always", kickIconPlace = "right", kickIconSize = 0,
		precogShield = true,
	},
	target = {
		enabled = true, height = 0, border = true, borderSize = 2, borderColor = { r = 1, g = 1, b = 1 }, outline = true,
		arrows = true, arrowPlace = "sides", arrowSize = 16, arrowColor = { r = 1, g = 1, b = 1 },
		lift = 10,
	},
	focus = {
		enabled = true, border = true, borderColor = { r = 0.75, g = 0.35, b = 1 },
		arrows = false, arrowColor = { r = 0.75, g = 0.35, b = 1 },
	},
	absorb = {
		enabled = true, side = "right", color = { r = 1, g = 1, b = 1 }, alpha = 60,
	},
	healer = {
		enabled = true, where = "pvp", friendly = true, enemy = true, size = 0, glow = false, glowColor = { r = 0.3, g = 1, b = 0.45 },
	},
	arena = {
		enabled = true, mode = "replace", size = 18, x = 0, y = 0, colorByClass = false,
		-- Your team's plates often have no health bar (names only), so their numbers have
		-- their own position.
		allies = true, allyMode = "prefix",
	},
	-- Diminishing returns on enemies (DR.lua).
	dr = {
		enabled = true, where = "pvp", place = "under", size = 20, x = 0, y = 0, mark = true, timer = true,
		mineOnly = false,
		halfColor = { r = 1, g = 0.59, b = 0.12 }, immuneColor = { r = 0.94, g = 0.16, b = 0.16 },
	},
	-- How many of your team are on an enemy (TargetCount.lua).
	targets = {
		enabled = true, where = "pvp", you = true, min = 1, style = "pips", place = "icon", size = 9, x = 0, y = 0,
		classColors = true, color = { r = 1, g = 0.73, b = 0.37 }, badge = true,
	},
	-- Enemies out of range fade (Range.lua).
	range = { enabled = true, where = "pvp", alpha = 50, by = "spell", keepCasts = true, keepTarget = true },
	-- Which enemies are targeting you, as a row on screen (TargetedBy.lua).
	targetedBy = {
		enabled = false, where = "pvp", style = "squares", dim = 0, strip = true, size = 14, gap = 4, max = 8,
		grow = "RIGHT", x = -70, y = -140,
	},
	-- Our own messages on screen (Notice.lua).
	messages = { enabled = true, top = 290, x = 0, size = 14 },
	carriers = {
		enabled = true, flags = true, orbs = true, size = 34,
	},
	totems = {
		-- show: which enemy totems get a plate at all: all, important or none.
		show = "important",
		enabled = true, where = "pvp", size = 30, x = 0, y = 4, colorBar = true,
		important = true, otherBuffs = true, manageCVars = true, timer = true,
		glowWhich = "all", glowColor = { r = 1, g = 0.95, b = 0.8 },
	},
	style = {
		enabled = true, texture = "blizzard", font = "blizzard", matchBGLens = false, raise = 0, nameSize = 14, outline = "OUTLINE", shadow = false,
		nameAbove = true, nameAlign = "CENTER", nameY = 2, nameWidth = 0,
		plateWidth = 0, enemyHeight = 0, friendlyHeight = 0,
		npcNameSize = 13, enemyNameColor = "blizzard", hideNpcNames = false,
		targetScale = 0, nonTargetAlpha = 0, hideFriendlyNpcs = false,
		healthText = "blizzard", healthTextPos = "inside", healthTextSize = 0,
		enemyClassBars = false, friendlyClassBars = false,
		hideGhosts = false, hideAllyRealm = true, hideEnemyRealm = true,
		border = false, borderSize = 1, borderColor = { r = 0, g = 0, b = 0 },
		friendlyClassNames = true, alwaysShow = true, fullAlpha = true,
		stackEnemies = true, stackFriends = false, overlapV = 0, stackBy = "name",
		contrast = "solid",
	},
	friends = {
		-- Friendly players as big class-coloured names, no health bar (the look BBP gave).
		enabled = true, where = "always", nameSize = 20, hideBars = true,
	},
}

local function Merge(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then target[key] = {} end
			Merge(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
end

-- Settings live in profiles. ns.state is the account-wide saved table (profiles, which
-- character uses which, saved Blizzard settings, errors); ns.db is the active profile.
local function CharKey()
	local name = UnitName and UnitName("player") or "?"
	local realm = GetRealmName and GetRealmName() or "?"
	return tostring(name) .. "-" .. tostring(realm)
end

local Profiles = {}
ns.Profiles = Profiles

function Profiles.List()
	local list = {}
	for name in pairs(ns.state.profiles) do list[#list + 1] = name end
	table.sort(list)
	return list
end

-- The profile characters use until they pick one: "Default" (from the Default preset) on new installs.
function Profiles.Fallback()
	local name = ns.state.defaultProfile
	if name and ns.state.profiles[name] then return name end
	return "Default"
end

function Profiles.Current()
	return ns.state.chars[CharKey()] or Profiles.Fallback()
end

local function Activate(name)
	ns.state.profiles[name] = ns.state.profiles[name] or {}
	Merge(ns.state.profiles[name], ns.defaults)
	ns.state.chars[CharKey()] = name
	ns.db = ns.state.profiles[name]
end

-- The settings waiting for a /reload, as one string, to tell when a change added to them.
function ns.PendingKey()
	local keys = {}
	for key, value in pairs(ns.pendingCVars or {}) do keys[#keys + 1] = key .. "=" .. tostring(value) end
	table.sort(keys)
	return table.concat(keys, ",")
end

function Profiles.Use(name)
	if not name or name == "" then return end
	local waiting = ns.PendingKey()
	Activate(name)
	ns.UpdateCVars()
	ns.RefreshAll()
	if ns.Options and ns.Options.OnProfileChanged then ns.Options.OnProfileChanged() end
	-- The new profile differs in something the game only picks up after a reload.
	if ns.Options and ns.Options.OfferReloadIfWaiting then ns.Options.OfferReloadIfWaiting(waiting) end
end

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end

-- One-click starting points. Each makes a new profile from the defaults plus these
-- settings and switches to it; the old profile is kept, so it can be picked again.
-- Minimal, Blitz and Default are copies of Oliver's own profiles ("Minimal use this",
-- "Blitz Default", "This is default"), taken on 2026-11-30.
ns.PRESETS = {
	{ key = "minimal", name = "Minimal", text = "Just the plates: class-coloured enemy bars with a thin border, Lens Bold names with a shadow, slim cast bars with no icon or timer, and your target bordered. No icons, health text, absorbs or target arrows.", set = {
		["absorb.enabled"] = false, ["arena.enabled"] = false, ["carriers.enabled"] = false, ["cast.height"] = 15, ["dr.enabled"] = false, ["range.enabled"] = false, ["targets.enabled"] = false,
		["cast.showIcon"] = false, ["cast.timer"] = false, ["friends.nameSize"] = 14, ["healer.enabled"] = false,
		["icons.enabled"] = false, ["style.border"] = true, ["style.enemyClassBars"] = true, ["style.font"] = "lens",
		["style.healthText"] = "none", ["style.healthTextPos"] = "left", ["style.healthTextSize"] = 11,
		["style.nameY"] = 5, ["style.npcNameSize"] = 14, ["style.shadow"] = true, ["target.arrows"] = false,
	} },
	{ key = "arena", name = "Arena", text = "Bars on your team too, spec icons on both teams, class-coloured arena numbers next to names, big totem icons, a taller target bar with arrows, purple arrows on your focus, absorbs and a cast timer.", set = {
		["friends.enabled"] = false, ["friends.hideBars"] = false, ["style.friendlyClassBars"] = true,
		["icons.where"] = "always", ["icons.friendlyKind"] = "spec", ["icons.enemyKind"] = "spec", ["icons.size"] = 30,
		["healer.where"] = "always", ["arena.enabled"] = true, ["arena.mode"] = "prefix", ["arena.colorByClass"] = true, ["arena.size"] = 22,
		["totems.size"] = 34, ["style.enemyClassBars"] = true, ["style.healthText"] = "percent", ["style.healthTextPos"] = "left",
		["style.healthTextSize"] = 12, ["style.border"] = true, ["style.borderSize"] = 2, ["style.texture"] = "lenssoft", ["style.font"] = "lens",
		["style.nameSize"] = 15, ["target.height"] = 18, ["target.arrows"] = true, ["focus.arrows"] = true,
		["cast.timer"] = true, ["cast.textSize"] = 11, ["absorb.enabled"] = true,
		["style.nameAbove"] = true, ["style.nameAlign"] = "CENTER", ["style.hideEnemyRealm"] = true, ["style.hideAllyRealm"] = true,
	} },
	{ key = "blitz", name = "Blitz", text = "Built for Blitz and battlegrounds: class-coloured enemy bars, your team as class-coloured names, Roboto Condensed names with a shadow, class icons on both teams, big healer crosses, bigger flag and orb icons, your target enlarged with light blue arrows, and NPC names, friendly NPCs and ghosts hidden.", set = {
		["arena.enabled"] = false, ["carriers.size"] = 39, ["cast.height"] = 18, ["cast.showIcon"] = false,
		["cast.textAlign"] = "LEFT", ["cast.textSize"] = 14, ["cast.texture"] = "lenssoft", ["cast.timer"] = false,
		["friends.nameSize"] = 16, ["healer.glowColor"] = { r = 0.627, g = 0.933, b = 1 },
		["healer.size"] = 49, ["healer.where"] = "always", ["icons.border"] = false,
		["icons.borderColor"] = { r = 1, g = 0.737, b = 0.388 }, ["icons.borderSize"] = 3,
		["icons.roleShow"] = "healers", ["icons.size"] = 43, ["icons.where"] = "always", ["icons.y"] = 7,
		["style.contrast"] = "brighter", ["style.border"] = true, ["style.enemyClassBars"] = true,
		["style.enemyHeight"] = 13, ["style.font"] = "robotocond", ["style.friendlyClassBars"] = true,
		["style.healthText"] = "none", ["style.healthTextPos"] = "left", ["style.healthTextSize"] = 11,
		["style.hideFriendlyNpcs"] = true, ["style.hideGhosts"] = true, ["style.hideNpcNames"] = true,
		["style.nameSize"] = 16, ["style.shadow"] = true, ["style.stackBy"] = "bar", ["style.stackFriends"] = true,
		["style.targetScale"] = 120, ["target.arrowColor"] = { r = 0.816, g = 0.882, b = 1 },
		["target.arrowSize"] = 19, ["target.borderSize"] = 1, ["target.height"] = 14,
	} },
}
-- What new installs start on. Not a button: it is the "Default" profile everyone begins with.
ns.DEFAULT_PRESETS = {
	-- Oliver's own "Dave" profile, taken on 2026-12-03 (the texture is Lens Edge when BG Lens
	-- isn't installed; with it, "Match BG Lens" takes BG Lens's bar and font).
	{ key = "default", name = "Default", set = {
		["arena.allyMode"] = "replace",
		["arena.size"] = 21, ["arena.y"] = 8,
		["carriers.size"] = 49,
		["cast.channel"] = { r = 0, g = 0.506, b = 0.043 }, ["cast.font"] = "blizzard", ["cast.height"] = 30,
		["cast.iconPlace"] = "inside", ["cast.interruptible"] = { r = 0, g = 0.506, b = 0.043 },
		["cast.noKick"] = { r = 0.6, g = 0.35, b = 0.9 }, ["cast.textAlign"] = "LEFT", ["cast.textSize"] = 16,
		["cast.texture"] = "lensedge", ["cast.uninterruptible"] = { r = 0.439, g = 0.439, b = 0.439 },
		["friends.nameSize"] = 18, ["healer.where"] = "always",
		-- Class icons are on for new users (decided 2026-11-30), at the standard size and in PvP
		-- only. The Dave profile had them off; its big size was only ever seen on healer crosses,
		-- which keep it through healer.size.
		["healer.size"] = 64, ["icons.border"] = false, ["icons.x"] = 1, ["icons.y"] = 9,
		["style.border"] = true, ["style.enemyClassBars"] = true, ["style.enemyHeight"] = 10, ["style.font"] = "tektur",
		["style.friendlyClassBars"] = true, ["style.matchBGLens"] = true, ["style.nameSize"] = 13, ["style.nameY"] = 8,
		["style.plateWidth"] = 185, ["style.shadow"] = true, ["style.texture"] = "lensedge",
		["target.arrowPlace"] = "center", ["target.arrowSize"] = 19, ["target.height"] = 15,
		["totems.size"] = 43, ["totems.y"] = 17,
	} },
}
ns.DEFAULT_PRESET = "default"

local function SetPath(root, path, value)
	local t = root
	local parts = {}
	for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
	for i = 1, #parts - 1 do
		t[parts[i]] = type(t[parts[i]]) == "table" and t[parts[i]] or {}
		t = t[parts[i]]
	end
	t[parts[#parts]] = value
end

-- New profile, copied from the current one.
local function PresetProfile(key)
	local preset
	for _, p in ipairs(ns.PRESETS) do if p.key == key then preset = p end end
	for _, p in ipairs(ns.DEFAULT_PRESETS) do if p.key == key then preset = p end end
	if not preset then return end
	local profile = Copy(ns.defaults)
	-- Copy colour tables, so editing a profile's colour never changes the preset itself.
	for path, value in pairs(preset.set) do SetPath(profile, path, Copy(value)) end
	return preset.name, profile
end
Profiles.PresetProfile = PresetProfile

-- True when every setting in want has the same value in have (colours within rounding).
-- Settings have no longer uses (left over from older versions) don't count.
local function SameSettings(want, have)
	if type(want) ~= "table" then
		if type(want) == "number" and type(have) == "number" then return math.abs(want - have) < 0.002 end
		return want == have
	end
	if type(have) ~= "table" then return false end
	for k, v in pairs(want) do
		if not SameSettings(v, have[k]) then return false end
	end
	return true
end
Profiles.SameSettings = SameSettings

-- True when the preset's profile exists and still holds exactly what the preset sets.
function Profiles.MatchesPreset(key)
	local name, profile = PresetProfile(key)
	local existing = name and ns.state.profiles[name]
	if not existing then return false end
	local merged = Copy(existing)
	Merge(merged, ns.defaults)
	return SameSettings(profile, merged)
end

-- Pressing a preset switches to its profile. Only when that profile has been changed and
-- you choose to start over is the changed one kept, as "<name> (old)", replacing any
-- earlier "(old)" copy, so backups never pile up.
function Profiles.FromPreset(key, startOver)
	local name, profile = PresetProfile(key)
	if not name then return false end
	local existing = ns.state.profiles[name]
	if existing and not startOver then
		Profiles.Use(name)
		return name
	end
	if existing and not Profiles.MatchesPreset(key) then
		local kept = name .. " (old)"
		ns.state.profiles[kept] = existing
		ns.Print(L["your changed %s profile is kept as \"%s\" (pick it under Profile to go back)."]:format(name, kept))
	end
	ns.state.profiles[name] = profile
	Profiles.Use(name)
	return name
end

-- Backups ("Arena (old)", "Arena (old 2)") that hold exactly what their profile holds are
-- clutter, not backups; they are removed unless a character uses one.
function Profiles.DropSameBackups()
	local profiles, used = ns.state.profiles, {}
	for _, name in pairs(ns.state.chars or {}) do used[name] = true end
	if ns.state.defaultProfile then used[ns.state.defaultProfile] = true end
	local removed = {}
	for name, profile in pairs(profiles) do
		local base = type(name) == "string" and (name:match("^(.-) %(old%)$") or name:match("^(.-) %(old %d+%)$"))
		if base and profiles[base] and not used[name] and type(profile) == "table" then
			local a, b = Copy(profile), Copy(profiles[base])
			Merge(a, ns.defaults)
			Merge(b, ns.defaults)
			if SameSettings(a, b) and SameSettings(b, a) then removed[#removed + 1] = name end
		end
	end
	for _, name in ipairs(removed) do profiles[name] = nil end
	return removed
end

function Profiles.New(name)
	if not name or name == "" or ns.state.profiles[name] then return false end
	ns.state.profiles[name] = Copy(ns.db)
	Profiles.Use(name)
	return true
end

-- Rename keeps the same settings table, so nothing changes but the name. Characters on the
-- old name follow it, and so does the default profile for new characters.
function Profiles.Rename(old, new)
	if type(new) ~= "string" then return false, L["no name given"] end
	new = new:gsub("^%s+", ""):gsub("%s+$", "")
	if new == "" then return false, L["no name given"] end
	if not ns.state.profiles[old] then return false, L["no profile called %s"]:format(tostring(old)) end
	if new == old then return true, new end
	if ns.state.profiles[new] then return false, L["a profile called %s already exists"]:format(new) end
	local wasFallback = Profiles.Fallback() == old
	ns.state.profiles[new], ns.state.profiles[old] = ns.state.profiles[old], nil
	for char, used in pairs(ns.state.chars) do
		if used == old then ns.state.chars[char] = new end
	end
	if wasFallback then ns.state.defaultProfile = new end
	Profiles.Use(Profiles.Current())
	return true, new
end

function Profiles.Delete(name)
	if name == Profiles.Fallback() or not ns.state.profiles[name] then return false end
	ns.state.profiles[name] = nil
	for char, used in pairs(ns.state.chars) do
		if used == name then ns.state.chars[char] = Profiles.Fallback() end
	end
	Profiles.Use(Profiles.Current())
	return true
end

-- Export/import as text. Only keys and value types Lens Plates knows are read back.
local function Serialize(t)
	local keys = {}
	for k in pairs(t) do if type(k) == "string" then keys[#keys + 1] = k end end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do
		local v, out = t[k], nil
		if type(v) == "table" then out = Serialize(v)
		elseif type(v) == "string" then out = '"' .. v:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
		elseif type(v) == "number" or type(v) == "boolean" then out = tostring(v) end
		if out then parts[#parts + 1] = k .. "=" .. out end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function Parse(text)
	local pos = 1
	local function Skip() pos = text:find("[^%s]", pos) or #text + 1 end
	local Value
	local function Table()
		local out = {}
		pos = pos + 1
		Skip()
		if text:sub(pos, pos) == "}" then pos = pos + 1 return out end
		while true do
			Skip()
			local key = text:match("^[%w_]+", pos)
			if not key then error("bad key at " .. pos) end
			pos = pos + #key
			Skip()
			if text:sub(pos, pos) ~= "=" then error("expected = at " .. pos) end
			pos = pos + 1
			Skip()
			out[key] = Value()
			Skip()
			local c = text:sub(pos, pos)
			pos = pos + 1
			if c == "}" then return out end
			if c ~= "," then error("expected , at " .. pos) end
		end
	end
	function Value()
		local c = text:sub(pos, pos)
		if c == "{" then return Table() end
		if c == '"' then
			local buf, i = {}, pos + 1
			while i <= #text do
				local ch = text:sub(i, i)
				if ch == "\\" then buf[#buf + 1] = text:sub(i + 1, i + 1) i = i + 2
				elseif ch == '"' then pos = i + 1 return table.concat(buf)
				else buf[#buf + 1] = ch i = i + 1 end
			end
			error("unclosed string")
		end
		local word = text:match("^[%w%.%-]+", pos)
		if not word then error("bad value at " .. pos) end
		pos = pos + #word
		if word == "true" then return true end
		if word == "false" then return false end
		local n = tonumber(word)
		if n == nil then error("bad value " .. word) end
		return n
	end
	Skip()
	if text:sub(pos, pos) ~= "{" then error("not a Lens Plates profile") end
	return Table()
end

-- Copies only what matches the defaults' shape, so a bad string can't break settings.
local function Filter(source, shape)
	local out = {}
	for k, def in pairs(shape) do
		local v = source[k]
		if type(def) == "table" then
			out[k] = Filter(type(v) == "table" and v or {}, def)
		elseif type(v) == type(def) then
			out[k] = v
		end
	end
	return out
end

local EXPORT_PREFIX = "LensPlates1:"

function Profiles.Export()
	return EXPORT_PREFIX .. Serialize(Filter(ns.db, ns.defaults))
end

function Profiles.Import(text, name)
	if type(text) ~= "string" then return false, L["nothing to import"] end
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	if text:sub(1, #EXPORT_PREFIX) ~= EXPORT_PREFIX then return false, L["not a Lens Plates profile string"] end
	local ok, data = pcall(Parse, text:sub(#EXPORT_PREFIX + 1))
	if not ok then return false, tostring(data) end
	name = (name and name ~= "") and name or "Imported"
	local base, n = name, 2
	while ns.state.profiles[name] do name = base .. " " .. n n = n + 1 end
	local profile = Filter(data, ns.defaults)
	Merge(profile, ns.defaults)
	-- Sizes into their sliders' ranges and choices onto their lists (Options.Sanitize).
	if ns.Options and ns.Options.Sanitize then ns.Options.Sanitize(profile) end
	ns.state.profiles[name] = profile
	Profiles.Use(name)
	return true, name
end

function ns.ResetSettings()
	ns.state.profiles[Profiles.Current()] = {}
	Profiles.Use(Profiles.Current())
end

-- Shows on screen, never in chat (see Notice.lua). news: said without being asked.
function ns.Print(msg, news)
	ns.Notice.Say(msg, news)
end

-------------------------------------------------------------------------------
-- Game nameplate settings (CVars). Features ask for values while they're active; the player's
-- own values are saved the first time and put back when no feature wants them any more.
-- Changes wait until out of combat.

local cvarWants = {} -- owner -> { cvar = value }

local function GetCVarValue(name)
	return readable(call(C_CVar and C_CVar.GetCVar or GetCVar, name), "string")
end

-- Settings that Blizzard's own plate code caches or re-lays every plate from. Changing one
-- from addon code runs that Blizzard code as Lens Plates (tainted): its cached copy and the
-- shared plate options stay tainted, and from then on every cast bar errors on its hidden
-- cast data (no spell name, no icon, the last cast's colour). So these are only written while
-- the UI shuts down (logout or /reload), when nothing is left to break; until then the change
-- waits and the player is told once to /reload.
-- Blizzard's plate frames also listen to the cached settings below (CVarCallbackRegistry):
-- friendly NPC plates and names-only allies rewrite every cast bar's state from our call, the
-- same way (proven 2026-11-30: CastingBarFrame IsInterruptable / ShouldIconBeShown errors).
local RELOAD_CVARS = {
	nameplateShowClassColor = true, nameplateShowFriendlyClassColor = true,
	nameplateCastBarDisplay = true, nameplateInfoDisplay = true,
	nameplateShowFriendlyNpcs = true, nameplateShowOnlyNameForFriendlyPlayerUnits = true,
	-- Plate frames register UpdateNameRealmDisplay for this one (CVarCallbackRegistry).
	nameplateShowFriendlyRealmName = true,
}
ns.RELOAD_CVARS = RELOAD_CVARS
ns.pendingCVars = {} -- "name" or "name.bit" -> value, waiting for /reload

local reloadNoted
local function Wait(key, value)
	ns.pendingCVars[key] = value
	if not reloadNoted and ns.Print then
		reloadNoted = true
		ns.Print(L["a setting you changed (class colours, health text, cast bar parts, friendly NPC plates, ally names or ally realms) shows after /reload. Changing it mid-game would break Blizzard's cast bars until then."], true)
	end
end

-- Every game setting Lens Plates changes, newest last, for /lensplates cvars.
ns.cvarLog = {}
local function SetCVarValue(name, value, why)
	local old = GetCVarValue(name)
	if old == value then
		ns.pendingCVars[name] = nil
		return
	end
	if RELOAD_CVARS[name] and not ns.loggingOut then return Wait(name, value) end
	ns.pendingCVars[name] = nil
	call(C_CVar and C_CVar.SetCVar or SetCVar, name, value)
	local log = ns.cvarLog
	log[#log + 1] = string.format("%s %s: %s -> %s (%s)", date and date("%H:%M:%S") or "", name, tostring(old), tostring(value), why or "")
	if #log > 30 then table.remove(log, 1) end
end
ns.GetCVarValue = GetCVarValue

-- One bit of a bitfield setting (health text, cast bar parts, stacking). Same rule as above.
function ns.SetCVarBit(name, index, value)
	if not (C_CVar and C_CVar.SetCVarBitfield and C_CVar.GetCVarBitfield) then return end
	local key = name .. "." .. index
	if readable(call(C_CVar.GetCVarBitfield, name, index), "boolean") == value then
		ns.pendingCVars[key] = nil
		return
	end
	if RELOAD_CVARS[name] and not ns.loggingOut then return Wait(key, value) end
	ns.pendingCVars[key] = nil
	pcall(C_CVar.SetCVarBitfield, name, index, value)
end

function ns.ApplyCVars()
	if not ns.db then return end
	-- In combat the change waits; it is made when combat ends (ns.cvarsWaiting).
	if InCombatLockdown() then ns.cvarsWaiting = true return end
	ns.cvarsWaiting = nil
	local db = ns.state
	db.savedCVars = db.savedCVars or {}
	local wanted = {}
	for owner, values in pairs(cvarWants) do
		if owner ~= "test" then
			for name, value in pairs(values) do wanted[name] = value end
		end
	end
	-- Test mode wins over every other feature while it is on.
	for name, value in pairs(cvarWants.test or {}) do wanted[name] = value end
	for name, value in pairs(wanted) do
		local current = GetCVarValue(name)
		if current ~= nil then
			if db.savedCVars[name] == nil then db.savedCVars[name] = current end
			SetCVarValue(name, value, "wanted")
		end
	end
	for name, original in pairs(db.savedCVars) do
		if wanted[name] == nil then
			SetCVarValue(name, original, "your setting back")
			if ns.pendingCVars[name] == nil then db.savedCVars[name] = nil end
		end
	end
end

-- values = { cvar = "value" } while the feature is active, nil when it isn't.
function ns.WantCVars(owner, values)
	cvarWants[owner] = values
end

-------------------------------------------------------------------------------
-- Plate registry. Modules register Apply(plate, unit, info) and Clear(plate).

ns.modules = {}
ns.plates = {} -- unit token -> plate

-- first: runs before the others. Style does, because it hides and shows the health bar and moves
-- the name, and borders, icons and arena numbers are placed by what it did. (Run last, an enemy
-- on a frame an ally had just used was still read as having no bar, so it got no border, and
-- nothing redid it until something else about it changed.)
function ns.RegisterModule(module, first)
	table.insert(ns.modules, first and 1 or #ns.modules + 1, module)
end

function ns.GetPlate(unit)
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
	local plate = call(C_NamePlate.GetNamePlateForUnit, unit, issecure and issecure() or false)
	if not plate or not plate.UnitFrame then return end
	if plate.IsForbidden and plate:IsForbidden() then return end
	return plate
end

-- Blizzard's unit frames are pooled: a plate gives its UnitFrame back when its unit leaves and
-- takes whichever is free for the next one, so the same plate shows through different unit
-- frames during a match. Everything we draw or change on a unit frame is therefore remembered
-- on that frame, never on the plate. (Up to 0.3.96 it was kept on the plate: icons and borders
-- stayed behind on a frame that was no longer shown, and a health bar hidden for an ally stayed
-- hidden when its frame went to an enemy.)
-- While a plate is being cleared Blizzard has already taken its frame; this still finds it.
function ns.UnitFrame(plate)
	return plate.UnitFrame or plate.lensUF
end

-- What our widgets hang from. Blizzard draws the plate through its UnitFrame (the base plate
-- frame can be hidden on name-only plates), so parent to the UnitFrame and anchor to the
-- health bar when it is showing, otherwise to the name.
function ns.HealthBar(plate)
	local uf = plate.UnitFrame
	return uf and (uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar))
end

function ns.Anchor(plate)
	local uf = plate.UnitFrame
	local bar = ns.HealthBar(plate)
	-- The container, not the bar inside it: Blizzard hides the bar itself on name-only plates,
	-- and anything anchored inside a hidden frame stops following the plate.
	-- With the name moved above the bar, icons go above the name so they don't cover it.
	-- Visibility and alpha can be hidden values on a plate (Midnight): a hidden one counts as
	-- showing, never compared, so this can't error and leave icons where they were.
	local function Showing(region)
		if not region then return false end
		if readable(call(region.IsVisible, region), "boolean") == false then return false end
		local alpha = readable(call(region.GetAlpha, region), "number")
		return alpha == nil or alpha > 0
	end
	local name = uf and uf.name
	if name and name.lensPlace and Showing(name) then return name end
	if bar and Showing(bar) then return (uf and uf.HealthBarsContainer) or bar end
	if name and readable(call(name.IsVisible, name), "boolean") ~= false then return name end
	return uf or plate
end

-- Facts about a unit that every module needs, read once per update.
function ns.UnitInfo(unit)
	local info = {}
	info.isPlayer = readable(call(UnitIsPlayer, unit), "boolean") == true
	info.isFriend = readable(call(UnitIsFriend, "player", unit), "boolean") == true
	info.isEnemy = readable(call(UnitCanAttack, "player", unit), "boolean") == true
	-- In arenas and battlegrounds a player is only an ally when the game says so. "Can't attack"
	-- alone can be true for a moment on an enemy (a plate just shown, a passing state), and an
	-- enemy styled as an ally flashes up with the big ally name and no bar.
	if info.isPlayer and not info.isEnemy then
		local where = ns.context or ns.Context()
		if where == "arena" or where == "bg" or where == "blitz" then
			local friend = readable(call(UnitIsFriend, "player", unit), "boolean")
			local enemy = readable(call(UnitIsEnemy, "player", unit), "boolean")
			if friend == false or enemy == true then info.isEnemy = true end
		end
	end
	info.isMinion = readable(call(UnitIsMinion, unit), "boolean") == true
	info.isOthersPet = readable(call(UnitIsOtherPlayersPet, unit), "boolean") == true
	-- false only when the game says so: a creature's own minion (a boss's add), never a totem.
	info.playerControlled = readable(call(rawget(_G, "UnitPlayerControlled"), unit), "boolean")
	-- Dead and released players: ghosts are invisible to the living but keep their plate.
	info.isGhost = readable(call(UnitIsDeadOrGhost, unit), "boolean") == true
	if info.isPlayer then
		info.key = ns.UnitKey(unit)
		local _, class = call(UnitClass, unit)
		info.class = readable(class, "string")
		local role = readable(call(UnitGroupRolesAssigned, unit), "string")
		if role == "HEALER" or role == "TANK" or role == "DAMAGER" then info.role = role end
	end
	return info
end

-- Module errors are caught so one feature can't break the others. The last few are kept in
-- the saved variables (written on /reload or logout) so they can be read afterwards.
-- Blizzard sizes nameplate text with SetTextHeight, which wins over the size given to SetFont,
-- and sets it again whenever its plate options change. So a size is applied both ways and kept.
-- size nil puts Blizzard's height back.
function ns.KeepTextHeight(text, size)
	if not (text and text.SetTextHeight) then return end
	text.lensTextHeight = (size and size > 0) and size or nil
	if not text.lensTextHeightHooked then
		text.lensTextHeightHooked = true
		hooksecurefunc(text, "SetTextHeight", function(self, h)
			if self.lensTextHeightSetting then return end
			if not self.lensTextHeight then self.lensBlizzHeight = h return end
			self.lensTextHeightSetting = true
			pcall(self.SetTextHeight, self, self.lensTextHeight)
			self.lensTextHeightSetting = nil
		end)
	end
	local h = text.lensTextHeight or text.lensBlizzHeight
	if not h and NamePlateSetupOptions then h = readable(NamePlateSetupOptions.healthBarFontHeight, "number") end
	if h then
		text.lensTextHeightSetting = true
		pcall(text.SetTextHeight, text, h)
		text.lensTextHeightSetting = nil
	end
end

-- Border widths are set in screen pixels: n pixels in a frame's own units, from its scale
-- and the screen height. Nameplates are scaled (target size, UI scale), so a width in UI
-- units can land between pixels and vanish or double; this keeps 1 px exactly 1 px.
function ns.PixelSize(frame, px)
	if not px or px <= 0 then return 0 end
	local scale
	if frame and frame.GetEffectiveScale then
		local ok, s = pcall(frame.GetEffectiveScale, frame)
		scale = ok and readable(s, "number")
	end
	local ui = UIParent and UIParent.GetEffectiveScale and readable(UIParent:GetEffectiveScale(), "number")
	if not scale then scale = ui end
	-- A plate's scale can be tiny for a moment (just shown, or mid-animation); a border sized
	-- then came out many times too thick and stayed that way until the next update. Plates are
	-- never drawn below 75% of the UI scale, so a smaller reading is treated as that.
	if scale and ui and ui > 0 and scale < ui * 0.75 then scale = ui * 0.75 end
	local h = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
	h = readable(h, "number")
	if not (scale and scale > 0 and h and h > 0) then return px end
	return px * 768 / (h * scale)
end

-- No pixel snapping on border pieces: snapping is what rounds a thin edge down to nothing.
function ns.NoSnap(tex)
	if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid, tex, false) end
	if tex.SetTexelSnappingBias then pcall(tex.SetTexelSnappingBias, tex, 0) end
end

-- Font flags for plate text. Midnight draws nameplate text with "SLUG" (sharp vector text
-- that stays crisp at any plate size); Blizzard's own nameplate fonts carry it, and a font
-- set without it is drawn as a scaled bitmap, which looks soft. Added whenever the game's
-- own nameplate font uses it.
local slug
function ns.FontFlags(outline)
	if slug == nil then
		slug = false
		local font = rawget(_G, "SystemFont_NamePlate")
		if font and font.GetFont then
			local _, _, flags = font:GetFont()
			slug = type(flags) == "string" and flags:find("SLUG") ~= nil
		end
	end
	outline = (outline and outline ~= "NONE") and outline or ""
	if not slug then return outline end
	return outline == "" and "SLUG" or (outline .. ", SLUG")
end

function ns.LogError(where, err)
	err = (where or "?") .. ": " .. tostring(err)
	if ns.debug then ns.Print("error in " .. err) end
	-- Version and time first, so old entries can be told apart from new ones.
	local version = ns.version or "?"
	local stamp = date and date("%Y-%m-%d %H:%M") or ""
	local entry = string.format("[%s %s] %s", tostring(version), stamp, err)
	local db = ns.state
	if not db then return end
	db.errors = db.errors or {}
	-- The same error again is not stored twice: the entry moves to the top with the version and
	-- time it was last seen, so the list shows whether an old error still happens.
	for i, seen in ipairs(db.errors) do
		if seen == err or seen:gsub("^%[[^%]]*%] ", "", 1) == err then
			if i == 1 and seen == entry then return end
			table.remove(db.errors, i)
			break
		end
	end
	table.insert(db.errors, 1, entry)
	db.errors[11] = nil
end

-- What the PvP refresh can change on a plate. Same as last time = nothing to redo.
local SIG_FIELDS = { "isEnemy", "isFriend", "isPlayer", "isGhost", "isMinion", "isOthersPet", "key",
	"class", "role", "hiddenRole", "specID", "arenaIndex", "partyIndex", "carrier", "testEnemy", "testTarget", "testTotem",
	"sigTarget", "sigFocus" }
local function Signature(info)
	local parts = {}
	for i, field in ipairs(SIG_FIELDS) do
		local ok, text = pcall(tostring, readable(info[field]))
		parts[i] = ok and text or "?"
	end
	return table.concat(parts, "|")
end

local function ApplyPlate(unit, onlyIfChanged)
	local plate = ns.GetPlate(unit)
	if not plate then return end
	ns.plates[unit] = plate
	plate.lensUnit = unit
	local uf = plate.UnitFrame
	plate.lensUF, uf.lensPlate = uf, plate
	-- Mind control, duels and other reaction changes: Blizzard redoes the plate from
	-- UNIT_FACTION (OnUnitFactionChanged). Redo ours right after it, and again a moment later
	-- (see ns.RecheckReaction), or a plate styled while the unit was friendly stays friendly.
	if uf.OnUnitFactionChanged and not uf.lensFactionHooked then
		uf.lensFactionHooked = true
		hooksecurefunc(uf, "OnUnitFactionChanged", function(self)
			local u = self.lensPlate and self.lensPlate.lensUnit
			if u then
				ns.RefreshUnit(u)
				ns.RecheckReaction(u)
			end
		end)
	end
	-- Your own plate (the personal resource display) is left entirely to Blizzard.
	if readable(call(UnitIsUnit, unit, "player"), "boolean") then
		for _, module in ipairs(ns.modules) do
			if module.Clear then pcall(module.Clear, plate) end
		end
		return
	end
	local info = ns.UnitInfo(unit)
	-- Test mode: whatever you target (a player or a training dummy) is drawn as an enemy,
	-- so enemy settings can be tuned anywhere (a city, a friendly zone).
	local isTarget = ns.testMode and readable(call(UnitIsUnit, unit, "target"), "boolean") == true
	if isTarget and not info.isEnemy then
		info.isEnemy, info.isFriend, info.testEnemy = true, false, true
	end
	ns.Data.Enrich(unit, info)
	-- The target stands for the settings page that is open: on Totems it becomes an enemy
	-- totem, cycling through the kinds that page can change (see ns.TestTotem).
	if isTarget then
		info.testTarget = true
		local kind = ns.previewTab == "totems" and ns.TestTotem()
		if kind then
			info.testTotem, info.isEnemy, info.isFriend, info.testEnemy = kind, true, false, true
			info.isPlayer, info.isMinion, info.isOthersPet, info.isGhost = false, true, false, false
			info.class, info.role, info.specID, info.arenaIndex, info.partyIndex, info.carrier = nil, nil, nil, nil, nil, nil
		end
	end
	-- Target and focus are part of what a plate looks like, so changing target redoes only
	-- the old and new target's plates, not every plate on screen.
	info.sigTarget = readable(call(UnitIsUnit, unit, "target"), "boolean") == true
	info.sigFocus = readable(call(UnitIsUnit, unit, "focus"), "boolean") == true
	local sig = Signature(info)
	if onlyIfChanged and plate.lensSig == sig and plate.lensSigUnit == unit and plate.lensSigUF == uf then return end
	plate.lensSig, plate.lensSigUnit, plate.lensSigUF = sig, unit, uf
	for _, module in ipairs(ns.modules) do
		local ok, err = pcall(module.Apply, plate, unit, info)
		if not ok then ns.LogError(module.name, err) end
	end
end

-- Friend or foe can be read a moment before the game has caught up (mind control ending,
-- a duel starting): UNIT_FACTION and UNIT_FLAGS fire, the plate is redone, and the unit still
-- reads as friendly. So the plate is checked again 0.2 s and 1 s later (BBP does the same at
-- 0.2 s). One pair of checks per unit at a time; a newer change restarts them.
local recheckToken = {}
function ns.RecheckWaiting(unit) return recheckToken[unit] ~= nil end
function ns.RecheckReaction(unit)
	local token = (recheckToken[unit] or 0) + 1
	recheckToken[unit] = token
	C_Timer.After(0.2, function()
		if recheckToken[unit] == token and ns.plates[unit] then ApplyPlate(unit, true) end
	end)
	C_Timer.After(1, function()
		if recheckToken[unit] ~= token then return end
		recheckToken[unit] = nil
		local plate = ns.plates[unit]
		if not plate then return end
		ApplyPlate(unit, true)
		-- Blizzard's own friend/enemy flag drives names-only mode. If it still disagrees with
		-- the game a second later, note it (/lensplates errors) so it can be told apart from ours.
		local uf = plate.UnitFrame
		local blizzFriend = uf and readable(uf.isFriend, "boolean")
		local friend = readable(call(UnitIsFriend, "player", unit), "boolean")
		if blizzFriend ~= nil and friend ~= nil and blizzFriend ~= friend then
			ns.LogError("Reaction", "Blizzard's plate still shows " .. (blizzFriend and "friendly" or "hostile")
				.. " after a reaction change (game says " .. (friend and "friendly" or "hostile") .. ")")
		end
	end)
end

local function ClearPlate(unit)
	local plate = ns.plates[unit]
	ns.plates[unit] = nil
	if not plate then return end
	plate.lensUnit, plate.lensSig = nil, nil
	for _, module in ipairs(ns.modules) do
		if module.Clear then pcall(module.Clear, plate) end
	end
	local uf = plate.lensUF
	if uf and uf.lensPlate == plate then uf.lensPlate = nil end
	plate.lensUF = nil
end

-- Each module may have an UpdateCVars() that calls ns.WantCVars for the current context.
function ns.UpdateCVars()
	for _, module in ipairs(ns.modules) do
		if module.UpdateCVars then pcall(module.UpdateCVars) end
	end
	ns.ApplyCVars()
end

function ns.RefreshUnit(unit, onlyIfChanged)
	if ns.plates[unit] then ApplyPlate(unit, onlyIfChanged) end
end

function ns.RefreshAll(onlyIfChanged)
	ns.context = ns.Context()
	ns.Data.Update()
	for unit in pairs(ns.plates) do ApplyPlate(unit, onlyIfChanged) end
end

-------------------------------------------------------------------------------
-- Events

local f = CreateFrame("Frame")
ns.eventFrame = f
local ticker

local function StartTicker()
	if ticker then return end
	-- Names can be hidden for a moment (arena gates, stealth), and carriers change hands,
	-- so PvP refreshes twice a second.
	-- Only plates whose class, role, arena number or carrier changed are redone each tick (40-player
	-- battlegrounds have a lot of plates); every 2 seconds all of them are, as before.
	ticker = C_Timer.NewTicker(0.5, function()
		local where = ns.context
		if ns.testMode or where == "arena" or where == "bg" or where == "blitz" then
			-- Only plates whose signature changed. (Up to 0.3.89 every plate was fully restyled
			-- every 2 seconds as a safety net; Blizzard resets are caught by hooks instead.)
			ns.RefreshAll(true)
		end
	end)
	-- Sync Lens styling: follow changes made in BG Lens.
	C_Timer.NewTicker(1, function() ns.Style.CheckSync() end)
end

f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		LensPlatesDB = LensPlatesDB or {}
		-- 0.1.2: friendly names were too small at 16; move untouched settings to the new default.
		local f = LensPlatesDB.friends
		if f and f.nameSize == 16 and not LensPlatesDB.migrated012 then f.nameSize = 20 end
		LensPlatesDB.migrated012 = true
		-- 0.1.6: healer icon size 0 = same as the other icons; move the old default over.
		local h = LensPlatesDB.healer
		if h and h.size == 30 and not LensPlatesDB.migrated016 then h.size = 0 end
		LensPlatesDB.migrated016 = true
		-- 0.2.0: the "Style nameplates" master switch and the healer role toggle are gone;
		-- each tab has its own switches, and healers always show their cross in role mode.
		if not LensPlatesDB.migrated020 then
			if LensPlatesDB.style then LensPlatesDB.style.enabled = true end
			-- (roles moved to icons.roleShow in 0.3.29)
			LensPlatesDB.migrated020 = true
		end
		-- 0.2.1: settings move into profiles; what was there becomes "Default".
		local fresh = false
		if not LensPlatesDB.profiles then
			local default = {}
			for key in pairs(ns.defaults) do
				if LensPlatesDB[key] ~= nil then default[key] = LensPlatesDB[key] LensPlatesDB[key] = nil end
			end
			fresh = next(default) == nil
			LensPlatesDB.profiles = { Default = default }
		end
		-- New installs start on the Default preset (Blitz from 0.3.18, Default from 0.3.52).
		if fresh then
			local name, profile = Profiles.PresetProfile(ns.DEFAULT_PRESET)
			if name then
				LensPlatesDB.profiles = { [name] = profile }
				LensPlatesDB.defaultProfile = name
			end
			-- Nothing here is older than this version, so the upgrade steps below have nothing
			-- to move. (Left to run, 0.3.65's step changed the Default preset's target arrow.)
			for _, flag in ipairs({ "migrated318", "migrated023", "migrated030", "migrated037", "migrated038",
				"migrated0391", "migrated0383", "migrated034", "migrated363", "migrated367", "migrated365", "migrated375" }) do
				LensPlatesDB[flag] = true
			end
		end
		-- 0.3.18: the Battlegrounds preset became Blitz; Clean is no longer a preset but stays
		-- as an ordinary profile for anyone using it.
		if not LensPlatesDB.migrated318 then
			local profiles = LensPlatesDB.profiles
			if profiles.Battlegrounds and not profiles.Blitz then
				profiles.Blitz, profiles.Battlegrounds = profiles.Battlegrounds, nil
				for char, used in pairs(LensPlatesDB.chars or {}) do
					if used == "Battlegrounds" then LensPlatesDB.chars[char] = "Blitz" end
				end
			end
			LensPlatesDB.migrated318 = true
		end
		-- 0.2.3: "hide dead players" was shipped on as a fix for floating names, which it
		-- wasn't (that was the name anchor); it is an opt-in option now.
		if not LensPlatesDB.migrated023 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				if type(profile) == "table" and type(profile.style) == "table" then profile.style.hideGhosts = false end
			end
			LensPlatesDB.migrated023 = true
		end
		-- 0.3.0: cast bar settings get their own tab.
		if not LensPlatesDB.migrated030 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local st = type(profile) == "table" and profile.style
				if type(st) == "table" then
					profile.cast = type(profile.cast) == "table" and profile.cast or {}
					if type(st.castHeight) == "number" then profile.cast.height = st.castHeight end
					if st.hideCastIcon == true then profile.cast.showIcon = false end
					st.castHeight, st.hideCastIcon = nil, nil
				end
			end
			LensPlatesDB.migrated030 = true
		end
		-- 0.3.7: presets used to make a numbered copy on every click; remove the copies and
		-- old preset profiles that no character uses.
		if not LensPlatesDB.migrated037 and LensPlatesDB.profiles then
			local used = {}
			for _, name in pairs(LensPlatesDB.chars or {}) do used[name] = true end
			for name in pairs(LensPlatesDB.profiles) do
				local base, num = name:match("^(.-) (%d+)$")
				local root = num and base or name
				local preset = root == "Starter" or root == "Battlegrounds" or root == "Arena" or root == "Pre-Midnight look"
				if preset and (num or root == "Starter" or root == "Pre-Midnight look") and not used[name] then
					LensPlatesDB.profiles[name] = nil
				end
			end
			LensPlatesDB.migrated037 = true
		end
		-- 0.3.8: a numbered preset copy still in use takes over its preset's name.
		if not LensPlatesDB.migrated038 and LensPlatesDB.profiles then
			local chars = LensPlatesDB.chars or {}
			for name, profile in pairs(LensPlatesDB.profiles) do
				local base = name:match("^(.-) %d+$")
				if base == "Battlegrounds" or base == "Arena" or base == "Starter" or base == "Pre-Midnight look" then
					local target = base == "Starter" and "Clean" or base
					if base == "Pre-Midnight look" then target = "Default" end
					if target ~= "Default" then LensPlatesDB.profiles[target] = profile end
					LensPlatesDB.profiles[name] = nil
					for char, used in pairs(chars) do if used == name then chars[char] = target end end
				end
			end
			LensPlatesDB.migrated038 = true
		end
		-- 0.3.17: name sizes are kept in range; 0 no longer means Blizzard's. 0.3.82: the minimum is 8 (was 13).
		if LensPlatesDB.profiles then
			local function clamp(v, fallback)
				v = tonumber(v) or 0
				if v <= 0 then v = fallback end
				return math.max(8, math.min(30, v))
			end
			for _, profile in pairs(LensPlatesDB.profiles) do
				local st = type(profile) == "table" and profile.style
				if type(st) == "table" then
					st.nameSize = clamp(st.nameSize, 14)
					st.npcNameSize = clamp(st.npcNameSize, st.nameSize)
				end
				local fr = type(profile) == "table" and profile.friends
				if type(fr) == "table" then fr.nameSize = clamp(fr.nameSize, 20) end
			end
		end
		-- 0.3.16: "Lens Bold, tighter" removed (hard to read); its users move to "tight".
		if LensPlatesDB.profiles then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local st = type(profile) == "table" and profile.style
				if type(st) == "table" and st.font == "lenstighter" then st.font = "lenstight" end
				-- 0.3.71: PT Sans Narrow is no longer shipped; Roboto Condensed is the closest fit.
				-- 0.3.76: Saira and Atkinson (no Russian letters) and Friz/Morpheus/Skurri go too.
				local gone = ns.Style.FONT_RENAMED
				if type(st) == "table" and gone[st.font] then st.font = gone[st.font] end
				local ca = type(profile) == "table" and profile.cast
				if type(ca) == "table" and gone[ca.font] then ca.font = gone[ca.font] end
				-- 0.3.23: one icon size everywhere; the separate battleground size is gone.
				local ic = type(profile) == "table" and profile.icons
				if type(ic) == "table" then ic.bgSize = nil end
				-- 0.3.39: one icon border for every icon in the slot; the separate healer border
				-- (0.3.35) folds into it.
				local hl = type(profile) == "table" and profile.healer
				if type(hl) == "table" then
					if hl.border and type(ic) == "table" and not ic.border then
						ic.border, ic.borderSize, ic.borderColor = true, hl.borderSize or ic.borderSize, hl.borderColor or ic.borderColor
					end
					hl.border, hl.borderSize, hl.borderColor = nil, nil, nil
					-- 0.3.48: healer crosses take the role icon style; their own style folds into it.
					if (hl.style == "plain" or hl.style == "ring") and type(ic) == "table" then ic.roleStyle = hl.style end
					hl.style = nil
				end
				-- 0.3.50: role styles are now gold ring (default), dark disc and symbol only; the
				-- "classic" look (healer cross on a disc) and 0.3.47's "clean" move to the gold ring.
				if type(ic) == "table" and (ic.roleStyle == "classic" or ic.roleStyle == "clean") then ic.roleStyle = "ring" end
				-- 0.3.56: the old Flat and Smooth bars are gone; bars move to Lens Edge, cast bars to Lens Soft.
				if type(st) == "table" and (st.texture == "flat" or st.texture == "smooth") then st.texture = "lensedge" end
				local cb = type(profile) == "table" and profile.cast
				if type(cb) == "table" and (cb.texture == "flat" or cb.texture == "smooth") then cb.texture = "lenssoft" end
				-- 0.3.36: the arrow above the bar covered the name; it now sits on the bar.
				local tg = type(profile) == "table" and profile.target
				if type(tg) == "table" and tg.arrowPlace == "above" then tg.arrowPlace = "center" end
				-- 0.3.29: one "Role icons on" choice replaces three role checkboxes.
				if type(ic) == "table" and type(ic.roles) == "table" then
					ic.roleShow = (ic.roles.TANK == false and ic.roles.DAMAGER == false) and "healers" or "all"
					ic.roles, ic.roleFallback = nil, nil
				end
				-- 0.3.29: one switch keeps distant plates both bright and full size.
				if type(st) == "table" and st.fullScale ~= nil then
					if st.fullScale and st.fullAlpha == false then st.fullAlpha = true end
					st.fullScale = nil
				end
				if type(st) == "table" then st.overlapH = nil end
				-- 0.3.31: "stack by the bar only" became a three-way choice.
				if type(st) == "table" and st.stackByBar ~= nil then
					if st.stackByBar then st.stackBy = "bar" end
					st.stackByBar = nil
				end
				-- 0.3.29: focus border and arrows use the target's sizes.
				local fo = type(profile) == "table" and profile.focus
				if type(fo) == "table" then fo.borderSize, fo.arrowSize = nil, nil end
			end
		end
		-- 0.3.91: three bar settings (empty bar brightness, solid empty bar, brighten colours)
		-- become one "Bar contrast" choice; each profile keeps the look closest to its own.
		if not LensPlatesDB.migrated0391 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local st = type(profile) == "table" and profile.style
				if type(st) == "table" and st.contrast == nil then
					if (tonumber(st.barShade) or 0) > 0 or (tonumber(st.brighten) or 0) > 0 then st.contrast = "brighter"
					elseif st.solidBack == false then st.contrast = "blizzard"
					else st.contrast = "solid" end
				end
			end
			LensPlatesDB.migrated0391 = true
		end
		-- 0.5.8: messages moved down, clear of BG Lens's; a place of the player's own is kept.
		if not LensPlatesDB.migrated058 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local m = type(profile) == "table" and profile.messages
				if type(m) == "table" and m.top == 150 and (m.x or 0) == 0 then m.top = nil end
			end
			LensPlatesDB.migrated058 = true
		end
		-- 0.3.83: "Kick not ready" was the same grey as "Can't be interrupted"; it gets its own colour.
		if not LensPlatesDB.migrated0383 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local c = type(profile) == "table" and profile.cast
				local nk = type(c) == "table" and c.noKick
				if type(nk) == "table" then
					local u = type(c.uninterruptible) == "table" and c.uninterruptible or { r = 0.55, g = 0.55, b = 0.55 }
					local grey = nk.r == nk.g and nk.g == nk.b
					if grey or (nk.r == u.r and nk.g == u.g and nk.b == u.b) then c.noKick = nil end
				end
			end
			LensPlatesDB.migrated0383 = true
		end
		-- 0.3.4: cast bars green when kickable, grey when not (the old defaults were Blizzard-like).
		if not LensPlatesDB.migrated034 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local c = type(profile) == "table" and profile.cast
				if type(c) == "table" and c.colors == false and type(c.interruptible) == "table"
					and c.interruptible.r == 1 and c.interruptible.g == 0.7 then
					c.colors = nil
					c.interruptible, c.uninterruptible, c.channel = nil, nil, nil
				end
			end
			LensPlatesDB.migrated034 = true
		end
		-- 0.3.63: "Icon outside the bar, on the left" (on/off) becomes a position: on the bar,
		-- left of the bar or right of the bar.
		if not LensPlatesDB.migrated363 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local c = type(profile) == "table" and profile.cast
				if type(c) == "table" then
					if c.iconPlace == nil and c.iconOutside ~= nil then
						c.iconPlace = c.iconOutside and "left" or "inside"
					end
					c.iconOutside = nil
				end
			end
			LensPlatesDB.migrated363 = true
		end
		-- 0.3.67: spell name position "Blizzard's" and "Left" were the same; one "Left" stays.
		if not LensPlatesDB.migrated367 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local c = type(profile) == "table" and profile.cast
				if type(c) == "table" and c.textAlign == "blizzard" then c.textAlign = "LEFT" end
			end
			LensPlatesDB.migrated367 = true
		end
		-- 0.3.65: Oliver picked the outlined target look; it puts the arrows beside the bar,
		-- because one arrow in the middle sat on the bar, white on pale class colours.
		if not LensPlatesDB.migrated365 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local t = type(profile) == "table" and profile.target
				-- Offsets were tuned for the single middle arrow, so they start fresh.
				if type(t) == "table" and t.arrowPlace == "center" then t.arrowPlace = "sides" end
			end
			LensPlatesDB.migrated365 = true
		end
		-- 0.3.75: "Glow on important totems" (on/off) becomes Totem glow: off, important or all.
		-- Oliver asked for a glow on every totem, so profiles that had it on now glow on all.
		if not LensPlatesDB.migrated375 then
			for _, profile in pairs(LensPlatesDB.profiles) do
				local t = type(profile) == "table" and profile.totems
				if type(t) == "table" then
					if t.glowWhich == nil and t.glow ~= nil then t.glowWhich = t.glow and "all" or "off" end
					t.glow = nil
				end
			end
			LensPlatesDB.migrated375 = true
		end
		LensPlatesDB.chars = LensPlatesDB.chars or {}
		ns.state = LensPlatesDB
		-- 0.3.66: pressing a preset again used to make another "(old)" copy each time.
		local dropped = Profiles.DropSameBackups()
		if #dropped > 0 then
			table.sort(dropped)
			C_Timer.After(3, function() ns.Print(L["removed duplicate profile copies: %s (each was identical to the profile it backed up)."]:format(table.concat(dropped, ", ")), true) end)
		end
		Activate(Profiles.Current())
		self:UnregisterEvent("ADDON_LOADED")
		for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "NAME_PLATE_UNIT_ADDED",
			"NAME_PLATE_UNIT_REMOVED", "UPDATE_BATTLEFIELD_SCORE", "ARENA_OPPONENT_UPDATE",
			"GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_UPDATE_RESTING",
			"PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_FLAGS", "UNIT_FACTION",
			"PLAYER_LOGOUT" }) do
			self:RegisterEvent(e)
		end
		if ns.Options then ns.Options.Build() end
		StartTicker()
	elseif event == "UNIT_FLAGS" or event == "UNIT_FACTION" then
		-- A plate's unit turning friend or foe (mind control on or off, duels, PvP flag).
		if type(arg1) == "string" and arg1:find("^nameplate") then
			if ns.plates[arg1] then
				if event == "UNIT_FACTION" then
					ns.RefreshUnit(arg1)
					ns.RecheckReaction(arg1)
				else
					-- Flags change all the time in a fight (combat, stealth, PvP): the plate is
					-- only redone when something on it changed, and one pair of later checks
					-- runs at a time.
					ns.RefreshUnit(arg1, true)
					if not ns.RecheckWaiting(arg1) then ns.RecheckReaction(arg1) end
				end
			end
		elseif arg1 == "player" and event == "UNIT_FACTION" then
			-- Your own side changed (PvP flag, faction): every plate is checked.
			ns.RefreshAll(true)
		end
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		ns.context = ns.context or ns.Context()
		ApplyPlate(arg1)
		-- A plate handed out while a reaction is changing can read the old side.
		if ns.plates[arg1] then ns.RecheckReaction(arg1) end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		ClearPlate(arg1)
	elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_UPDATE_RESTING" then
		ns.context = ns.Context()
		ns.Data.OnZone()
		ns.UpdateCVars()
		ns.RefreshAll()
	elseif event == "PLAYER_LOGOUT" then
		-- Logout or /reload: the settings that must not change mid-game are written now.
		ns.loggingOut = true
		ns.UpdateCVars()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if ns.Options and ns.Options.OpenPending then ns.Options.OpenPending() end
		-- Only when a change was waiting for combat to end. Done after every fight, this put
		-- plates back on that the player had just hidden with the game's own keys (V, Shift+V).
		if ns.cvarsWaiting then ns.UpdateCVars() end
		if ns.Style and ns.Style.ApplyWidth then ns.Style.ApplyWidth() end
	else
		-- Scoreboard, arena opponents, group roles, target and focus: redo only the plates
		-- these changed (their signature), not every plate on screen.
		if event == "UPDATE_BATTLEFIELD_SCORE" then ns.Data.scoreDirty = true end
		ns.RefreshAll(true)
	end
end)

-------------------------------------------------------------------------------
-- Slash commands

SLASH_LENSPLATES1 = "/lensplates"
local function Command(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "test" then
		ns.testMode = not ns.testMode
		-- Friendly NPC plates (a healing dummy) can't be switched on from here mid-game without
		-- breaking Blizzard's cast bars, so test mode says where the game's own switch is.
		local npcs = GetCVarValue("nameplateShowFriendlyNpcs") ~= "0"
		ns.Print(ns.testMode and (L["test mode on: every plate shows sample icons, and whatever you target is shown as an enemy."]
			.. ((not npcs and not ns.db.style.hideFriendlyNpcs) and L[" For a friendly training dummy, turn on Friendly NPCs in the game's own Nameplates options."] or "")) or L["test mode off."])
		ns.UpdateCVars()
		ns.RefreshAll()
	elseif msg == "debug" then
		ns.debug = not ns.debug
		ns.Print("debug " .. (ns.debug and "on" or "off"))
	elseif msg == "name" then
		if ns.Style and ns.Style.Diagnose then ns.Style.Diagnose() end
	elseif msg == "cast" then
		if ns.Cast and ns.Cast.Diagnose then ns.Cast.Diagnose() end
	elseif msg == "errors" then
		local list = ns.state.errors or {}
		if #list == 0 then ns.Print("no errors recorded.") end
		for i, e in ipairs(list) do ns.Print(i .. ". " .. e) end
	elseif msg == "cvars" then
		-- Every setting that decides whether plates show, then what Lens Plates changed and when.
		for _, name in ipairs({ "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriendlyPlayers",
			"nameplateShowFriendlyNpcs", "nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateMaxDistance",
			"nameplateMinAlpha", "nameplateMaxAlpha", "nameplateSelectedAlpha", "nameplateNotSelectedAlpha",
			"nameplateOccludedAlphaMult", "nameplateMinScale", "nameplateSelectedScale", "nameplateGlobalScale",
			"nameplateStyle" }) do
			local value = GetCVarValue(name)
			local saved = ns.state.savedCVars and ns.state.savedCVars[name]
			ns.Print(name .. " = " .. (value or "(not a setting)") .. (saved and ("  (yours: " .. saved .. ")") or ""))
		end
		if #ns.cvarLog == 0 then ns.Print("no game settings changed this session.") end
		for _, line in ipairs(ns.cvarLog) do ns.Print(line) end
		for key, value in pairs(ns.pendingCVars) do ns.Print("after /reload: " .. key .. " -> " .. tostring(value)) end
	elseif msg == "edit" then
		if not (ns.Options and ns.Options.ToggleLive and ns.Options.ToggleLive() ~= false) then ns.Print(L["the on-screen editor could not open; /lensplates errors says why."]) end
	elseif msg == "reset" then
		local name = ns.Profiles.Current()
		local function reset()
			ns.ResetSettings()
			ns.Print(L["profile %s reset to defaults."]:format(name))
		end
		if ns.Options and ns.Options.Confirm then
			ns.Options.Confirm(L["Reset every Lens Plates setting in profile %s to the defaults?\n\nThis can't be undone."]:format(name), L["Reset"], reset)
		else
			reset()
		end
	else
		if ns.Options and ns.Options.Open() then return end
		ns.Print("/lensplates edit, /lensplates test, /lensplates cvars, /lensplates name, /lensplates cast, /lensplates errors, /lensplates reset, /lensplates debug")
	end
end
SlashCmdList.LENSPLATES = function(msg) ns.Notice.Collect(Command, msg) end
