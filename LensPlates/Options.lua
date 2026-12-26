-- Lens Plates options: pages in Blizzard's Options > AddOns, one per tab, each with a live
-- preview and a reset.
-- Blizzard's AddOns page keeps a short launcher. Every control changes something visible;
-- nothing is listed that the game blocks.

local ADDON, ns = ...
local L, T = ns.L, ns.T

local Options = {}
ns.Options = Options

local KINDS = { { "class", "Class" }, { "spec", "Spec (falls back to class)" }, { "role", "Role (falls back to class)" } }
local CONTRAST = { { "blizzard", "Blizzard's" }, { "solid", "Solid dark" }, { "brighter", "Brighter" } }
local STACK_BY = { { "name", "Bar and name" }, { "bar", "Bar only" }, { "plate", "Plate box (Blizzard's)" } }
local ARROW_PLACE = { { "center", "One in the middle of the bar" }, { "sides", "One at each end" } }
local ICON_PLACE = { { "left", "Left of the bar" }, { "right", "Right of the bar" }, { "inside", "On the bar (Blizzard's)" } }
local TARGET_PLACE = { { "right", "Under the bar, right" }, { "left", "Under the bar, left" }, { "bar", "On the bar (Blizzard's)" } }
local ROLE_STYLES = { { "ring", "Blizzard gold ring" }, { "dark", "Dark disc" }, { "plain", "Symbol only" } }
local ROLE_SHOW = { { "all", "Everyone" }, { "healers", "Healers only" }, { "healtank", "Healers and tanks" }, { "none", "No one" } }
local SHAPES = { { "circle", "Circle" }, { "square", "Square" } }
local ARENA_MODES = { { "replace", "Replace the name" }, { "prefix", "Next to the name" } }
local OUTLINES = { { "NONE", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" } }
local NAME_COLORS = { { "blizzard", "Blizzard's (reaction)" }, { "class", "Class where known" }, { "white", "White" } }
local HEALTH_TEXT = { { "blizzard", "Blizzard's setting" }, { "none", "None" }, { "percent", "Percent" }, { "value", "Value" }, { "both", "Percent and value" } }
local HEALTH_POS = { { "inside", "On the bar (Blizzard's)" }, { "left", "Left of the bar" }, { "right", "Right of the bar" } }
local WHO_KICKED = { { "icon", "Kick icon and name" }, { "under", "Name under the bar" }, { "end", "Name at the bar's right end" }, { "bar", "Interrupted by Name" }, { "off", "Off (just Interrupted)" } }
local KICK_ICON = { { "always", "While they cast" }, { "cooldown", "Only while it's on cooldown" }, { "off", "Off" } }
local KICK_ICON_PLACE = { { "right", "Right of the bar" }, { "left", "Left of the bar" } }
local CAST_SPARK = { { "pip", "Full-height pip" }, { "glow", "Glow" }, { "blizzard", "Blizzard's small pip" } }
local CAST_ALIGN = { { "LEFT", "Left" }, { "CENTER", "Centred" } }
local RANGE_BY = { { "spell", "Your main ranged spell" }, { "kick", "Your kick" } }
local DR_PLACE = { { "under", "Under the plate" }, { "above", "Above the class icon" } }
local COUNT_STYLE = { { "pips", "Pips" }, { "number", "Number" } }
local COUNT_PLACE = { { "icon", "Beside the class icon" }, { "corner", "On the class icon's corner" }, { "name", "After the name" }, { "bar", "On the health bar" } }
local BY_STYLE = { { "squares", "Class-coloured squares" }, { "icons", "Class icons" } }
local BY_GROW = { { "RIGHT", "To the right" }, { "LEFT", "To the left" }, { "UP", "Upwards" }, { "DOWN", "Downwards" } }
local SIDES = { { "right", "From the right end" }, { "left", "From the left end" } }
local function PresetText(key)
	for _, p in ipairs(ns.PRESETS or {}) do if p.key == key then return p.text end end
end
-- Sync Lens styling decides the texture and font while it is on (and BG Lens is there).
-- What greys out on the Icons page: a setting that can't change anything right now.
local function IconsGet() return ns.db.icons, ns.db.healer end
local function IdentityOff() local s = IconsGet() return not (s.enabled and (s.friendly or s.enemy)) end
local function MessagesOff() return not ns.db.messages.enabled end
-- Rows with when = function are left off the page while it returns false.
local function HasMiniAuras() return ns.Auras.HasMiniAuras() end
local function NoMiniAuras() return not HasMiniAuras() end
local function HealerOff() local _, h = IconsGet() return not (h.enabled and (h.friendly or h.enemy)) end
local function RoleKindOff()
	local s = IconsGet()
	return IdentityOff() or not ((s.friendly and s.friendlyKind == "role") or (s.enemy and s.enemyKind == "role"))
end
local function NoRoleArt() return RoleKindOff() and HealerOff() end
local function NoIconArt() return IdentityOff() and HealerOff() end
local function NoBorder() return NoIconArt() or not ns.db.icons.border end
local function IconsDisabled() return not ns.db.icons.enabled end
local function AllyKindOff() local s = IconsGet() return not (s.enabled and s.friendly) end
local function EnemyKindOff() local s = IconsGet() return not (s.enabled and s.enemy) end
local function IconSizeOff() local _, h = IconsGet() return IdentityOff() and (HealerOff() or (h.size or 0) > 0) end
local function SlotOff() return NoIconArt() and not ns.db.carriers.enabled end
local function HealerDisabled() return not ns.db.healer.enabled end
local function HealerGlowOff() return not (ns.db.healer.enabled and ns.db.healer.glow) end

local function MatchingBGLens()
	return ns.db.style.matchBGLens and ns.Style.HasBGLens and ns.Style.HasBGLens() and true or false
end
-- BG Lens page.
local BGLENS_URL = "https://www.curseforge.com/wow/addons/lens-bg"
local SITE_URL = "https://pvplens.com/?utm_source=lensplates"
local DISCORD_URL = "https://discord.gg/QVZaZCM9st"
local SYNC = { { false, "Off" }, { true, "Follow BG Lens" } }
local function HasBGLens() return ns.Style.HasBGLens() end
local function NoBGLens() return not HasBGLens() end
-- Who leads the shared look right now, in words.
local function SyncStatus()
	local state = ns.Style.SyncState()
	if state.leader == "bglens" then
		return L["BG Lens leads. Your plates use its bar (%s) and font (%s). Your own picks on the Health bars and Names pages wait until you choose Off."]:format(state.textureName, state.fontName)
	elseif state.leader == "lensplates" then
		return L["Lens Plates leads. BG Lens uses your bar (%s) and font (%s)."]:format(state.textureName, state.fontName)
	end
	return L["Not synced. Each addon uses its own bar and font."]
end
local TOTEM_SHOW = { { "all", "All" }, { "important", "Important only" }, { "none", "None" } }
local TOTEM_GLOW = { { "off", "Off" }, { "important", "Important totems only" }, { "all", "All totems" } }
local ALIGNS = { { "LEFT", "Left" }, { "CENTER", "Centre" }, { "RIGHT", "Right" } }

-- One entry per texture file: SharedMedia lists the game's own bars again under other names
-- ("Blizzard", "Solid", "Blizzard Raid Bar"), which look exactly like ours.
local function Textures()
	local list, seen = {}, {}
	local function key(path) return type(path) == "string" and path:lower():gsub("/", "\\"):gsub("%.%a+$", "") or path end
	for _, entry in ipairs(ns.Style.TEXTURES) do
		list[#list + 1] = { entry[1], entry[2] }
		if entry[3] then seen[key(entry[3])] = true end
	end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM then
		for _, name in ipairs(LSM:List("statusbar")) do
			local path = LSM:Fetch("statusbar", name, true)
			local k = key(path)
			if path and not seen[k] then
				seen[k] = true
				list[#list + 1] = { name, name }
			end
		end
	end
	return list
end

local function Fonts()
	local list = {}
	-- Only fonts that load, and each font file once: SharedMedia lists the game's fonts and
	-- ours again under other names ("Friz Quadrata TT", "Lens Bold").
	local seen = {}
	local function key(path) return type(path) == "string" and path:lower():gsub("/", "\\"):match("([^\\]+)$") or path end
	for _, entry in ipairs(ns.Style.FONTS) do
		-- Korean and Chinese clients can't use our Latin-only fonts (Style.FontPath), so they aren't
		-- offered there, but one a profile already uses stays listed so the setting isn't blank.
		-- Plates draw Blizzard's font for it, and the saved choice is kept.
		local inUse = ns.db and (ns.db.style.font == entry[1] or ns.db.cast.font == entry[1])
		if not entry[3] or ns.Style.FontPath(entry[1]) or (inUse and ns.Style.usesNativeFont) then list[#list + 1] = { entry[1], entry[2] } end
		if entry[3] then seen[key(entry[3])] = true end
	end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM then
		for _, name in ipairs(LSM:List("font")) do
			local path = LSM:Fetch("font", name, true)
			local k = key(path)
			-- Game fonts without Russian letters (Friz, Morpheus, Skurri) would blank Russian names.
			if path and not seen[k] and not ns.Style.NO_CYRILLIC_FILES[k] and ns.Style.FontWorks(path) then
				seen[k] = true
				list[#list + 1] = { name, name }
			end
		end
	end
	return list
end

-- Cast bar fonts: the Names page's font by default, or any font of their own.
local function CastFonts()
	local list = { { "names", "Same as Names" } }
	for _, entry in ipairs(Fonts()) do list[#list + 1] = entry end
	return list
end

-- Each page: its rows, in groups that each start with a header. A row is a header, a note, or a
-- control: { "group.key", label, tooltip, choices = ... | min/max/step }. when = function leaves
-- a row off while it returns false. Reset puts back exactly the settings the page shows.
Options.TABS = {
	{
		key = "general", name = "General", noPreview = true,
		rows = {
			{ header = "Profile" },
			{ note = "Changes save to this profile as you make them. New copies the current profile." },
			{ profile = true },
			{ header = "Presets" },
			{ note = "Each preset has its own profile. Your changes are never overwritten without asking." },
			{ buttons = {
				{ "Minimal", PresetText("minimal"), function() Options.ApplyPreset("minimal") end },
				{ "Arena", PresetText("arena"), function() Options.ApplyPreset("arena") end },
				{ "Blitz", PresetText("blitz"), function() Options.ApplyPreset("blitz") end },
			} },
			{ header = "More from Lens" },
			{ note = "Addons can't open a browser, so each button gives you the address to copy." },
			{ link = "BG Lens", url = BGLENS_URL, text = "Both teams in a battleground as two rosters, healers on top." },
			{ link = "pvplens.com", url = SITE_URL, text = "Replays and reports of your battlegrounds and arenas." },
			{ link = "Lens Discord", url = DISCORD_URL, text = "News, help, bug reports and ideas." },
			{ header = "Commands" },
			{ note = "/lensplates opens these settings.\n/lensplates edit opens them in a small window you can drag aside.\n/lensplates test shows samples on the plates around you.\n/lensplates reset puts the profile back to its defaults." },
		},
	},
	{
		key = "show", name = "Which plates show",
		rows = {
			{ header = "Which plates show" },
			{ "style.alwaysShow", "Always show nameplates", "Plates on everyone in range, not only your target and units in combat. Off gives you your own game setting back." },
			{ "style.hideFriendlyNpcs", "Hide friendly NPC plates", "Guards, vendors and other friendly NPCs get no plate. Off gives you your own game setting back." },
			{ "style.hideGhosts", "Hide names and icons of dead players", "Dead and released players (ghosts) are invisible but keep their plate, so their name floats on empty ground." },
			{ "style.fullAlpha", "Same size and brightness for every plate", "Stops Blizzard fading plates with distance and behind walls, shrinking them with distance, and drawing elites and bosses bigger. Your target can still be bigger (Target and focus page)." },
			{ header = "Stacking" },
			{ note = "Stacked plates push each other apart when they meet; plates that don't stack can sit on top of each other." },
			{ "style.stackEnemies", "Stack enemy plates", "Enemy plates move apart instead of overlapping. Off lets them overlap where the units stand." },
			{ "style.stackFriends", "Stack friendly plates", "Friendly plates (allies, guards, dummies) move apart instead of overlapping." },
			{ "style.overlapV", "Vertical spacing (0 = Blizzard's)", "How far apart stacked plates sit, top to bottom, as a percentage of a plate's height. Lower packs them tighter; very low values can make plates jitter.", min = 0, max = 150, step = 5, floor = 50 },
			{ "style.stackBy", "Plates push apart by", "What counts when two plates meet. Bar and name keeps names off a neighbour's bar; Bar only stacks tightest; Plate box is Blizzard's.", choices = STACK_BY },
			{ header = "Enemies out of range" },
			{ note = "Enemies you can't reach fade, so the ones you can reach stand out. In test mode, your target fades in and out while this page is open." },
			{ note = "This character has no spell to measure range with, so nothing fades.", when = function() return ns.Range.Spell() == nil end },
			{ "range.enabled", "Fade enemies out of range" },
			{ "range.where", "Fade in", nil, choices = ns.WHERE },
			{ "range.by", "Measured with", "Your main ranged spell: Frostbolt, Judgment, Heroic Throw and the like, usually 30 to 40 yards. Your kick: fades everyone you couldn't interrupt from where you stand, which is melee range for most melee classes. With no kick, your ranged spell is used.", choices = RANGE_BY },
			{ "range.alpha", "Opacity out of range, %", "Lower fades more. Together with Other plates' opacity and Blizzard's own fading, a plate never goes below 30%.", min = 30, max = 90, step = 5 },
			{ "range.keepCasts", "Keep cast bars bright", "A cast from an enemy out of range still shows at full strength." },
			{ "range.keepTarget", "Never fade your target" },
			{ header = "On-screen messages" },
			{ note = "Lens Plates shows its messages on screen, never in chat. Answers to a command always show." },
			{ "messages.enabled", "Show messages", "News you didn't ask for, such as a setting that waits for /reload." },
			{ "messages.top", "Distance from the top", nil, min = 0, max = 800, step = 10, disabled = MessagesOff },
			{ "messages.x", "Horizontal offset", nil, min = -800, max = 800, step = 10, disabled = MessagesOff },
			{ "messages.size", "Text size", nil, min = 10, max = 30, step = 1, disabled = MessagesOff },
		},
	},
	{
		key = "bars", name = "Health bars",
		rows = {
			{ header = "Size" },
			{ "style.plateWidth", "Plate width (0 = Blizzard's)", "The game uses one width for every nameplate. Changes apply out of combat. 60 is the narrowest; 0 puts Blizzard's width back.", min = 0, max = 300, step = 5, floor = 60 },
			{ "style.enemyHeight", "Enemy bar height (0 = Blizzard's)", nil, min = 0, max = 40, step = 1 },
			{ "style.raise", "Raise plates above heads", "Moves every plate up by this many pixels, so bars sit clear of the character instead of over them.", min = 0, max = 60, step = 2 },
			{ header = "Look" },
			{ "style.texture", "Health bar texture", "Textures from SharedMedia addons are listed too. Greyed out while Sync Lens styling (BG Lens page) is on.", choices = Textures, disabled = MatchingBGLens },
			{ "style.contrast", "Bar contrast", "Blizzard's: see-through empty bar. Solid dark: the ground never shows through the empty part. Brighter: a lighter empty bar and slightly lifted colours, so dark class colours (warlock, death knight, priest) read at a glance on dark ground.", choices = CONTRAST },
			{ "style.enemyClassBars", "Class colour enemy player bars", "Off: plain red bars." },
			{ header = "Health text" },
			{ "style.healthText", "Health text", "Percent, amount, or both, as Blizzard draws them.", choices = HEALTH_TEXT },
			{ "style.healthTextPos", "Health text position", "Beside the bar keeps the number off the bar itself. Needs Health text set to something.", choices = HEALTH_POS },
			{ "style.healthTextSize", "Health text size (0 = Blizzard's)", nil, min = 0, max = 24, step = 1 },
			{ header = "Border" },
			{ "style.border", "Own border on every bar", "A border around every health bar. Your target and focus can have their own on the Target and focus page." },
			{ "style.borderSize", "Border width (screen pixels)", "Exact screen pixels at any UI scale or plate size, so a thin border stays visible in a fight.", min = 1, max = 8, step = 1 },
			{ "style.borderColor", "Border colour" },
			{ header = "Absorbs" },
			{ note = "Shows shields like Power Word: Shield on the health bar." },
			{ "absorb.enabled", "Absorb bar", "Drawn as a share of maximum health. Test mode shows a sample on every plate." },
			{ "absorb.side", "Absorb bar grows", nil, choices = SIDES },
			{ "absorb.color", "Absorb colour" },
			{ "absorb.alpha", "Absorb opacity", nil, min = 10, max = 100, step = 5 },
		},
	},
	{
		key = "names", name = "Names",
		rows = {
			{ header = "Font" },
			{ "style.font", "Font", "Lens Bold, tight has narrower letter spacing. SharedMedia fonts are listed too. Also used for arena numbers. Greyed out while Sync Lens styling (BG Lens page) is on.", choices = Fonts, disabled = MatchingBGLens },
			{ "style.outline", "Outline", nil, choices = OUTLINES },
			{ "style.shadow", "Shadow", "Drop shadow behind names and arena numbers." },
			{ header = "Enemy names" },
			{ "style.nameSize", "Enemy name size", "Enemy players, and allies that show a bar.", min = 8, max = 30, step = 1 },
			{ "style.enemyNameColor", "Enemy player name colour", "Class colour where the game gives the class: battleground scoreboard and players you can read. In arena, only while the game's own class colours for arena frames are on.", choices = NAME_COLORS },
			{ "style.hideEnemyRealm", "Hide realm on enemy names", "Shows \"Bust\" instead of \"Bust-Blackmoore\" on enemy players." },
			{ header = "NPC names" },
			{ "style.npcNameSize", "NPC name size", nil, min = 8, max = 30, step = 1 },
			{ "style.nameWidth", "NPC name max width (0 = no limit)", "Cuts long NPC names with ... so they don't run into neighbouring plates. Player names are never cut.", min = 0, max = 300, step = 5 },
			{ "style.hideNpcNames", "NPC names only on your target", "Hides NPC names except on your current target." },
			{ header = "Position on plates with a bar" },
			{ "style.nameAbove", "Name above the health bar", "Off: Blizzard's own place. Allies shown as names keep theirs." },
			{ "style.nameAlign", "Alignment", nil, choices = ALIGNS },
			{ "style.nameY", "Height above the bar", nil, min = -10, max = 20, step = 1 },
		},
	},
	{
		key = "allies", name = "Allies",
		rows = {
			{ header = "Names instead of plates" },
			{ "friends.enabled", "Show allies as names", "Friendly and other-faction players as class-coloured names without a health bar." },
			{ "friends.hideBars", "Hide health bars on allies", "Players on your side keep their name but lose the bar, and so do other-faction players you can't attack." },
			{ "friends.where", "Do this in", "Where the two settings above apply.", choices = ns.WHERE },
			{ header = "Names" },
			{ "friends.nameSize", "Ally name size", "Allies shown as names.", min = 8, max = 30, step = 1 },
			{ "style.friendlyClassNames", "Class colour ally names" },
			{ "style.hideAllyRealm", "Hide realm on ally names", "Shows \"Gronckowski\" instead of \"Gronckowski-Silvermoon\" on players on your side." },
			{ header = "Health bars" },
			{ note = "For friendly plates that show a bar." },
			{ "style.friendlyHeight", "Friendly bar height (0 = Blizzard's)", "Friendly plates that show a bar.", min = 0, max = 40, step = 1 },
			{ "style.friendlyClassBars", "Class colour friendly player bars", "Off: plain green bars." },
		},
	},
	{
		key = "target", name = "Target and focus",
		rows = {
			{ header = "Your target" },
			{ "target.enabled", "Mark your target", "Border, arrows, bar height and lift below. Off leaves your target as Blizzard draws it." },
			{ "target.lift", "Lift your target, pixels (0 = off)", "Your target's whole plate glides up this far when you target it, and back down when you stop.", min = 0, max = 40, step = 1, disabled = function() return not ns.db.target.enabled end },
			{ "style.targetScale", "Target plate size, % (0 = Blizzard's)", "Your target's whole plate is drawn at this percent of normal size. Never below 80%.", min = 0, max = 200, step = 5, floor = 80 },
			{ "target.height", "Target bar height (0 = same as others)", "A taller bar on your target, so it stands out in a crowd.", min = 0, max = 40, step = 1 },
			{ "style.nonTargetAlpha", "Other plates' opacity, % (0 = Blizzard's)", "Fades every plate that isn't your target, so it stands out. Never below 30%, so plates can't vanish.", min = 0, max = 100, step = 5, floor = 30 },
			{ header = "Target border" },
			{ "target.border", "Border on your target", "Replaces Blizzard's white target outline." },
			{ "target.borderColor", "Border colour" },
			{ header = "Target arrows" },
			{ "target.arrows", "Arrows", "Arrows pointing at your target's bar." },
			{ "target.arrowColor", "Arrow colour" },
			{ header = "Your focus" },
			{ "focus.enabled", "Mark your focus", "Border and arrows below. Off leaves your focus as Blizzard draws it." },
			{ "focus.border", "Border on your focus", "Replaces Blizzard's focus outline." },
			{ "focus.borderColor", "Border colour" },
			{ "focus.arrows", "Arrows" },
			{ "focus.arrowColor", "Arrow colour" },
			{ header = "Shared by target and focus" },
			{ "target.borderSize", "Border width (screen pixels)", "Exact screen pixels at any UI scale or plate size.", min = 1, max = 8, step = 1 },
			{ "target.outline", "Black outline on the border", "A thin black line inside and outside the border, so it still shows on light class colours (Warrior, Priest, Rogue, Paladin) and bright ground.", disabled = function() return not ns.db.target.border and not ns.db.focus.border end },
			{ "target.arrowPlace", "Arrow position", "Where the arrows sit on the bar.", choices = ARROW_PLACE },
			{ "target.arrowSize", "Arrow size", "The same size for target and focus.", min = 8, max = 40, step = 1 },
		},
	},
	{
		key = "icons", name = "Icons",
		rows = {
			{ header = "Class, spec and role icons" },
			{ note = "Used everywhere, arenas included." },
			{ "icons.enabled", "Show icons", "One icon above player plates. Flag and orb carriers, then healer crosses, take the slot first." },
			{ "icons.where", "Show in", nil, choices = ns.WHERE, disabled = IconsDisabled },
			{ "icons.friendly", "On allies", nil, disabled = IconsDisabled },
			{ "icons.friendlyKind", "Ally icon", nil, choices = KINDS, disabled = AllyKindOff },
			{ "icons.enemy", "On enemies", "In battlegrounds enemy classes come from the scoreboard.", disabled = IconsDisabled },
			{ "icons.enemyKind", "Enemy icon", "Arena specs are drawn by the game.", choices = KINDS, disabled = EnemyKindOff },
			{ "icons.roleShow", "Role icons on", "Who gets a role icon when Ally or Enemy icon is Role. Everyone: tanks, healers and damage, with the class icon where the game gives no role. The others show nothing on the roles left out. No one: no role icons at all.", choices = ROLE_SHOW, disabled = RoleKindOff },
			{ header = "Icon look" },
			{ "icons.roleStyle", "Role icon style", "How role icons and healer crosses are drawn. Blizzard gold ring: Blizzard's own role art. Dark disc: shaded symbols on a dark disc, in the shape below. Symbol only: coloured symbols with no background.", choices = ROLE_STYLES, disabled = NoRoleArt },
			{ "icons.shape", "Shape", "Class and spec icons, the healer disc and plain symbols. Blizzard's ringed icons stay round.", choices = SHAPES, disabled = NoIconArt },
			{ "icons.border", "Icon border", "A border on class, spec and role icons and healer crosses, in the shape above. Flag and orb icons stay as drawn. The border is drawn inside the icon size, so every icon is the same size.", disabled = NoIconArt },
			{ "icons.borderSize", "Border width", nil, min = 1, max = 6, step = 1, disabled = NoBorder },
			{ "icons.borderColor", "Border colour", nil, disabled = NoBorder },
			{ header = "Size and position" },
			{ "icons.size", "Size", nil, min = 12, max = 64, step = 1, disabled = IconSizeOff },
			{ "icons.x", "Horizontal offset", "Also moves healer crosses and carrier icons, which use the same slot.", min = -100, max = 100, step = 1, disabled = SlotOff },
			{ "icons.y", "Vertical offset", "Also moves healer crosses and carrier icons, which use the same slot.", min = -50, max = 100, step = 1, disabled = SlotOff },
			{ header = "Healer crosses" },
			{ "healer.enabled", "Healer cross on healers", "Replaces any class or spec icon on healers, whatever the icon setting above." },
			{ "healer.where", "Show in", nil, choices = ns.WHERE, disabled = HealerDisabled },
			{ "healer.friendly", "On allied healers", "Uses group roles, and the tooltip spec outside groups.", disabled = HealerDisabled },
			{ "healer.enemy", "On enemy healers", "Arena and battleground enemies. When the game hides who heals, the game itself draws the cross, on top of the class or spec icon.", disabled = HealerDisabled },
			{ "healer.size", "Size (0 = same as icons)", "The cross is drawn in the Role icon style, Shape and Icon border above.", min = 0, max = 64, step = 1, disabled = HealerOff },
			{ "healer.glow", "Glow behind healer crosses", "A soft light behind the cross, so healers stand out in a crowd.", disabled = HealerOff },
			{ "healer.glowColor", "Glow colour", nil, disabled = function() return HealerOff() or HealerGlowOff() end },
		},
	},
	{
		key = "cast", name = "Cast bars",
		rows = {
			{ header = "Cast bars" },
			{ note = "Off leaves Blizzard's cast bars exactly as the game draws them." },
			{ "cast.enabled", "Style cast bars", "Off: Blizzard's cast bars, exactly as the game draws them." },
			{ "cast.enemy", "Cast bars on enemies" },
			{ "cast.friendly", "Cast bars on allies", "Only plates that show a bar: name-only allies have no cast bar." },
			{ header = "Size and look" },
			{ "cast.height", "Height (0 = Blizzard's)", nil, min = 0, max = 30, step = 1 },
			{ "cast.width", "Width (0 = plate width)", "Centred under the health bar.", min = 0, max = 300, step = 5 },
			{ "cast.texture", "Texture", "Textures from SharedMedia addons are listed too.", choices = Textures },
			{ "cast.spark", "Edge marker", "Marks the moving end of the bar, so you can see at a glance how far along the cast is.", choices = CAST_SPARK },
			{ header = "Spell name and target" },
			{ "cast.showName", "Spell name" },
			{ "cast.textAlign", "Spell name position", nil, choices = CAST_ALIGN },
			{ "cast.showTarget", "Spell target", "Who the spell is being cast at, in their class colour." },
			{ "cast.targetPlace", "Spell target position", "Under the bar the whole name fits; on the bar it shares the space with the spell name and is cut short.", choices = TARGET_PLACE },
			{ header = "Spell icon" },
			{ "cast.showIcon", "Spell icon" },
			{ "cast.iconPlace", "Spell icon position", "Outside the bar the icon doesn't cover the start of the bar.", choices = ICON_PLACE },
			{ "cast.iconSize", "Icon size (0 = bar height)", nil, min = 0, max = 40, step = 1 },
			{ header = "Time left and interrupts" },
			{ "cast.timer", "Time left", "Seconds left on the cast, at the right end of the bar." },
			{ "cast.whoKicked", "Who interrupted", "On a kicked cast: the name of the player who stopped it, in their class colour. The icon is their class's usual kick: the game doesn't say which spell it was.", choices = WHO_KICKED },
			{ header = "Text" },
			{ "cast.font", "Font", "Spell name, target and time left. SharedMedia fonts are listed too.", choices = CastFonts },
			{ "cast.outline", "Outline", nil, choices = OUTLINES },
			{ "cast.textSize", "Text size (0 = Blizzard's)", nil, min = 0, max = 20, step = 1 },
			{ header = "Highlights" },
			{ note = "Blizzard's own markers for casts that matter." },
			{ "cast.highlightImportant", "Highlight important casts", "Blizzard's glow on spells the game marks as important." },
			{ "cast.highlightOnMe", "Highlight casts at you", "Blizzard's marker when you are the spell's target." },
			{ header = "Colours" },
			{ "cast.interruptible", "Can be interrupted", "Your colour for casts you can kick." },
			{ "cast.uninterruptible", "Can't be interrupted", "Grey by default." },
			{ "cast.channel", "Channel" },
			{ "cast.interrupted", "Interrupted or failed" },
		},
	},
	{
		key = "kick", name = "Your kick",
		rows = {
			{ header = "When your kick isn't ready" },
			{ note = "On enemy casts you can kick, with the interrupt you have." },
			{ "cast.kickCheck", "Show when your kick isn't ready", "Enemy casts you could kick use the colour below while your interrupt is on cooldown, or if you have none." },
			{ "cast.noKick", "Kick not ready", "Purple by default." },
			{ header = "When it will be back" },
			{ "cast.kickLine", "Line where your kick is back", "While your interrupt is on cooldown, a line on the cast bar marks the moment it's ready again. No line: it won't be back before the cast ends." },
			{ "cast.kickLineColor", "Line colour" },
			{ header = "Kick icon" },
			{ "cast.kickIcon", "Kick icon", "Your interrupt's icon beside the cast bar, with its cooldown and the seconds left.", choices = KICK_ICON },
			{ "cast.kickIconPlace", "Kick icon position", "Next to the spell icon when that is outside the bar on the same side.", choices = KICK_ICON_PLACE },
			{ "cast.kickIconSize", "Kick icon size (0 = bar height)", nil, min = 0, max = 40, step = 1 },
			{ header = "Precognition" },
			{ "cast.precogShield", "Precognition shield", "A shield before the spell name while an enemy player casts with Precognition, so no kick will land. Other casts you can't kick only get the \"Can't be interrupted\" colour." },
		},
	},
	{
		key = "control", name = "Crowd control",
		rows = {
			{ header = "Diminishing returns on enemies" },
			{ note = "Shows when your next crowd control on an enemy player will be cut short: half length, or immune. No icon means full length." },
			{ note = "In arena this counts crowd control from your whole team. In battlegrounds the game only lets addons see your own, and only spells cast at a target." },
			{ note = "The game's own diminishing returns option for arena is off, so only your own crowd control is counted there too. Turn it on in the game's Options.", when = function() return ns.DR.GameSwitchOff() end },
			{ "dr.enabled", "Show diminishing returns" },
			{ "dr.where", "Show in", nil, choices = ns.WHERE },
			{ "dr.mineOnly", "In arena, only kinds you can cause", "Leaves out kinds of crowd control your class doesn't have. Uses the game's own option, so its arena frames follow it too." },
			{ header = "Look" },
			{ "dr.mark", "Half and immune marks", "A \194\189 or X on the corner of each icon, as well as the border colour." },
			{ "dr.timer", "Time left", "Seconds until that kind is back to full length. In battlegrounds the longest crowd control is assumed, so it can run a few seconds long." },
			{ "dr.halfColor", "Next one is half length" },
			{ "dr.immuneColor", "Immune" },
			{ header = "Size and position" },
			{ "dr.place", "Position", "Under the plate, the icons move below the cast bar while the enemy casts.", choices = DR_PLACE },
			{ "dr.size", "Size", nil, min = 12, max = 40, step = 1 },
			{ "dr.x", "Horizontal offset", nil, min = -100, max = 100, step = 1 },
			{ "dr.y", "Vertical offset", nil, min = -50, max = 100, step = 1 },
			{ header = "MiniAuras" },
			{ note = "Lens Plates works with the MiniAuras addon for crowd control, defensives and big cooldowns on nameplates. Install MiniAuras to see its icons on these plates, and to set it up from this page.", when = NoMiniAuras },
			{ note = "MiniAuras can show CC, defensives and big cooldowns on these plates. Test mode draws MiniAuras' icons on a friendly target; its own Test draws them on real enemies.", when = HasMiniAuras },
			{ button = "Line up with health bars", tooltip = "Turns on Anchor to Health Bar in MiniAuras, so its icons follow the size of your Lens Plates bars.", click = function() ns.Auras.LineUpMiniAuras() end, when = HasMiniAuras },
			{ button = "Open MiniAuras", tooltip = "MiniAuras has its own settings for which icons show, and their size and place.", click = function() ns.Auras.OpenMiniAuras() end, when = HasMiniAuras },
		},
	},
	{
		key = "who", name = "Who targets who",
		rows = {
			{ header = "Your team on an enemy" },
			{ note = "Shows how many of your team are targeting an enemy player. Nothing shows when no one is." },
			{ "targets.enabled", "Show target count" },
			{ "targets.where", "Show in", nil, choices = ns.WHERE },
			{ "targets.you", "Count yourself", "Off counts only your teammates." },
			{ "targets.min", "Show from", "The fewest players on an enemy before the count shows.", min = 1, max = 5, step = 1 },
			{ header = "Target count look" },
			{ "targets.style", "Show as", "Pips: one square per player, up to five.", choices = COUNT_STYLE },
			{ "targets.classColors", "Class-coloured pips", "Each pip in the class colour of the player targeting, you first." },
			{ "targets.color", "Colour" },
			{ "targets.badge", "Dark background" },
			{ "targets.place", "Position", "After the name needs the name above the bar; otherwise the count goes beside the class icon.", choices = COUNT_PLACE },
			{ "targets.size", "Size", nil, min = 5, max = 20, step = 1 },
			{ "targets.x", "Horizontal offset", nil, min = -100, max = 100, step = 1 },
			{ "targets.y", "Vertical offset", nil, min = -50, max = 100, step = 1 },
			{ header = "Enemies on you" },
			{ note = "A row on your screen with one spot per enemy player, lit while that enemy targets you. In arena it covers every enemy; elsewhere, enemies with a nameplate and anyone your team targets." },
			{ "targetedBy.enabled", "Show who is targeting you" },
			{ "targetedBy.where", "Show in", nil, choices = ns.WHERE },
			{ header = "Row look" },
			{ "targetedBy.style", "Show as", "Class icons take the icon shape from the Icons page.", choices = BY_STYLE },
			{ "targetedBy.dim", "Opacity when not targeting you, %", "0 hides an enemy until they target you. Higher keeps them in the row, dimmed.", min = 0, max = 80, step = 5 },
			{ "targetedBy.strip", "Dark background", "A dark strip behind the row. Needs dimmed enemies to show, so it isn't an empty bar." },
			{ "targetedBy.size", "Size", nil, min = 6, max = 40, step = 1 },
			{ "targetedBy.gap", "Spacing", nil, min = 0, max = 20, step = 1 },
			{ "targetedBy.max", "Most enemies shown", "Enemies past this number are left out, even while they target you.", min = 1, max = 15, step = 1 },
			{ header = "Row position" },
			{ note = "While this page is open, or in test mode, the row shows samples and can be dragged. Edit on screen gets this panel out of the way." },
			{ "targetedBy.grow", "Row grows", nil, choices = BY_GROW },
			{ "targetedBy.x", "Horizontal offset", "From the middle of the screen.", min = -1000, max = 1000, step = 1 },
			{ "targetedBy.y", "Vertical offset", "From the middle of the screen.", min = -600, max = 600, step = 1 },
		},
	},
	{
		key = "totems", name = "Totems",
		rows = {
			{ header = "Enemy totems" },
			{ "totems.show", "Enemy totem plates", "Important only: Capacitor, Psyfiend and totems the game marks as important, such as Grounding (icon only). Healing Stream and other totems lose their plate, except the one you target. None: no enemy totem plates.", choices = TOTEM_SHOW },
			{ "totems.enabled", "Show totem icons", "Icon above enemy totems. Capacitor and Psyfiend are recognised while they cast." },
			{ "totems.where", "Show in", nil, choices = ns.WHERE },
			{ "totems.important", "Important totem buffs", "Grounding and other important totem buffs with their own icon." },
			{ "totems.otherBuffs", "Other totem buffs", "The buff icon of other totems, such as Healing Stream." },
			{ "totems.manageCVars", "In PvP, hide other enemy minions", "Also turns enemy totem plates on, unless None is chosen above. Arena and battlegrounds only. Your settings come back when you leave." },
			{ header = "Look" },
			{ "totems.colorBar", "Colour totem health bars" },
			{ "totems.glowWhich", "Totem glow", "A bright edge around totem icons. Psyfiend, Capacitor and totems with an important buff such as Grounding glow in their own colour.", choices = TOTEM_GLOW },
			{ "totems.glowColor", "Glow colour, other totems", nil, disabled = function() return ns.db.totems.glowWhich ~= "all" end },
			{ "totems.timer", "Time left on Psyfiend", "A clock sweep with seconds over the Psyfiend icon. Other totems' lengths can't be read in Midnight." },
			{ header = "Size and position" },
			{ "totems.size", "Size", nil, min = 12, max = 64, step = 1 },
			{ "totems.x", "Horizontal offset", nil, min = -100, max = 100, step = 1 },
			{ "totems.y", "Vertical offset", nil, min = -50, max = 100, step = 1 },
		},
	},
	{
		key = "matches", name = "Arena and battlegrounds",
		rows = {
			{ header = "Arena numbers" },
			{ banner = "Shown inside arenas and Solo Shuffle only. Never in battlegrounds, Blitz or the world." },
			{ "arena.enabled", "Show arena numbers", "1, 2 or 3 on arena opponents." },
			{ "arena.mode", "Position", nil, choices = ARENA_MODES },
			{ "arena.colorByClass", "Class colour", "Colour the number by class instead of gold. The game hides enemy classes in arena: their numbers are coloured only while its own class colours for arena frames are on." },
			{ "arena.size", "Text size", nil, min = 8, max = 40, step = 1 },
			{ "arena.x", "Horizontal offset", nil, min = -60, max = 60, step = 1 },
			{ "arena.y", "Vertical offset", nil, min = -30, max = 30, step = 1 },
			{ header = "Your team" },
			{ banner = "Party numbers on your teammates, inside arenas and Solo Shuffle only." },
			{ "arena.allies", "Numbers on your team", "Party numbers (1, 2) on your teammates' plates, placed on their own, since they are often names only with no health bar." },
			{ "arena.allyMode", "Position", nil, choices = ARENA_MODES },
			{ note = "Size, class colour and offsets are shared with enemy numbers. The font is on the Names page." },
			{ header = "Flag and orb carriers" },
			{ note = "Battlegrounds and Blitz only." },
			{ "carriers.enabled", "Show carriers", "Flag and orb icons on carriers of both teams, in battlegrounds and Blitz." },
			{ "carriers.flags", "Flags" },
			{ "carriers.orbs", "Orbs" },
			{ "carriers.size", "Size", nil, min = 12, max = 64, step = 1 },
			{ note = "Carrier icons use the offsets on the Icons page." },
		},
	},
	{
		key = "bglens", name = "BG Lens", noPreview = true,
		rows = {
			{ header = "BG Lens isn't installed", when = NoBGLens },
			{ note = "BG Lens shows both teams in a battleground as two rosters, with healers on top and flag carriers marked. With both installed, they can share one bar and font.", when = NoBGLens },
			{ link = "BG Lens", url = BGLENS_URL, text = "On CurseForge, free.", when = NoBGLens },
			{ header = "Shared look", when = HasBGLens },
			{ note = "Use one bar texture and font across both addons.", when = HasBGLens },
			{ "style.matchBGLens", "Sync Lens styling", "Follow BG Lens: health bars and names use the bar texture and font of the BG Lens profile you're on, and change with it.", choices = SYNC, when = HasBGLens },
			{ status = SyncStatus, when = HasBGLens },
			{ note = "Want BG Lens to follow your plates instead? Choose Off here, then tick Sync Lens styling in BG Lens. The cast bar texture stays separate: set it on the Cast bars page.", when = HasBGLens },
			{ header = "BG Lens settings", when = HasBGLens },
			{ button = "Open BG Lens", tooltip = "Opens BG Lens's own settings.", click = function() Options.OpenBGLens() end, when = HasBGLens },
		},
	},
}

-- Settings a page resets: the ones it shows.
for _, tab in ipairs(Options.TABS) do
	tab.owns = {}
	for _, row in ipairs(tab.rows) do
		if row[1] then tab.owns[#tab.owns + 1] = row[1] end
	end
end

-- Pages that were renamed or merged (0.5.7), for the page remembered from an older version.
local MOVED = { arena = "matches", bgs = "matches", dr = "control", auras = "control",
	targets = "who", targetedBy = "who", range = "show" }

-- Rows that can't change anything while another setting is off are greyed out (as the Icons
-- page's rows above are), so no setting looks like it does something when it can't.
do
	local function db() return ns.db end
	local T, F, S, C, A = function() return db().target end, function() return db().focus end,
		function() return db().style end, function() return db().cast end, function() return db().arena end
	local function TargetBorder() return T().enabled and T().border end
	local function FocusBorder() return F().enabled and F().border end
	local function TargetArrows() return T().enabled and T().arrows end
	local function FocusArrows() return F().enabled and F().arrows end
	local OFF = {
		-- Names: placement above the bar.
		["style.nameAlign"] = function() return not S().nameAbove end,
		["style.nameY"] = function() return not S().nameAbove end,
		["style.nameWidth"] = function() return not S().nameAbove end,
		-- Bars.
		["style.healthTextPos"] = function() return S().healthText == "none" end,
		["style.healthTextSize"] = function() return S().healthText == "none" end,
		["style.friendlyClassBars"] = function() return db().friends.hideBars and db().friends.where == "always" end,
		["style.borderSize"] = function() return not S().border end,
		["style.borderColor"] = function() return not S().border end,
		["absorb.side"] = function() return not db().absorb.enabled end,
		["absorb.color"] = function() return not db().absorb.enabled end,
		["absorb.alpha"] = function() return not db().absorb.enabled end,
		["friends.nameSize"] = function() return not (db().friends.enabled or db().friends.hideBars) end,
		["style.overlapV"] = function() return not (S().stackEnemies or S().stackFriends) end,
		["style.stackBy"] = function() return not (S().stackEnemies or S().stackFriends) end,
		["friends.where"] = function() return not (db().friends.enabled or db().friends.hideBars) end,
		-- Target and focus. Sizes, outline and arrow position are shared by the two.
		["target.lift"] = function() return not T().enabled end,
		["target.height"] = function() return not T().enabled end,
		["target.border"] = function() return not T().enabled end,
		["target.borderColor"] = function() return not TargetBorder() end,
		["target.borderSize"] = function() return not (TargetBorder() or FocusBorder()) end,
		["target.outline"] = function() return not (TargetBorder() or FocusBorder()) end,
		["target.arrows"] = function() return not T().enabled end,
		["target.arrowColor"] = function() return not TargetArrows() end,
		["target.arrowPlace"] = function() return not (TargetArrows() or FocusArrows()) end,
		["target.arrowSize"] = function() return not (TargetArrows() or FocusArrows()) end,
		["focus.border"] = function() return not F().enabled end,
		["focus.borderColor"] = function() return not FocusBorder() end,
		["focus.arrows"] = function() return not F().enabled end,
		["focus.arrowColor"] = function() return not FocusArrows() end,
		-- Cast bars: pieces that are switched off.
		["cast.textAlign"] = function() return not C().showName end,
		["cast.targetPlace"] = function() return not C().showTarget end,
		["cast.iconPlace"] = function() return not C().showIcon end,
		["cast.iconSize"] = function() return not C().showIcon end,
		-- Your kick and Precognition: enemy casts only.
		["cast.precogShield"] = function() return not C().enemy end,
		["cast.kickCheck"] = function() return not C().enemy end,
		["cast.kickLine"] = function() return not C().enemy end,
		["cast.kickIcon"] = function() return not C().enemy end,
		["cast.noKick"] = function() return not (C().enemy and C().kickCheck) end,
		["cast.kickLineColor"] = function() return not (C().enemy and C().kickLine) end,
		["cast.kickIconPlace"] = function() return not C().enemy or (C().kickIcon or "off") == "off" end,
		["cast.kickIconSize"] = function() return not C().enemy or (C().kickIcon or "off") == "off" end,
		-- Target count: a number has one colour.
		["targets.classColors"] = function() return db().targets.style == "number" end,
		["targets.color"] = function() return db().targets.style ~= "number" and db().targets.classColors end,
		-- Targeted by: a strip behind hidden spots would be an empty bar.
		["targetedBy.strip"] = function() return db().targetedBy.dim == 0 end,
		-- Totems: "Important only" always shows icons, and only the important ones.
		["totems.enabled"] = function() return db().totems.show ~= "all" end,
		["totems.important"] = function() return db().totems.show ~= "all" end,
		["totems.otherBuffs"] = function() return db().totems.show ~= "all" end,
		["totems.glowColor"] = function() return db().totems.show ~= "all" end,
		-- Arena: your team's numbers.
		["arena.allyMode"] = function() return not A().allies end,
		-- Battlegrounds.
		["carriers.size"] = function() return not (db().carriers.flags or db().carriers.orbs) end,
	}
	-- Features with one main switch: everything of theirs is off with it.
	local MASTER = { cast = true, arena = true, carriers = true, totems = true, dr = true, range = true, targets = true, targetedBy = true }
	-- Totems: which plates show has its own say. With "None" there is nothing left to style, and
	-- "Important only" shows its icons whatever the icon switch says.
	local function MasterOff(group, key)
		if group ~= "totems" then return not db()[group].enabled end
		local t = db().totems
		if key == "show" then return false end
		if t.show == "none" then return key ~= "where" and key ~= "manageCVars" end
		return t.show ~= "important" and not t.enabled
	end
	for _, tab in ipairs(Options.TABS) do
		for _, row in ipairs(tab.rows) do
			local path = row[1]
			if path then
				local own, more = row.disabled, OFF[path]
				local group, key = path:match("^(%w+)%.(%w+)")
				local under = MASTER[group] and key ~= "enabled"
				-- Cast bars: with neither enemies nor allies ticked there is no bar to style.
				local noSide = under and group == "cast" and key ~= "enemy" and key ~= "friendly"
				if more or under then
					row.disabled = function()
						if under and MasterOff(group, key) then return true end
						if noSide and not (C().enemy or C().friendly) then return true end
						if more and more() then return true end
						return own and own() or false
					end
				end
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Settings by path ("style.nameSize", "target.borderColor")

local function Split(path)
	local parts = {}
	for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
	return parts
end

local function Get(root, path)
	local t = root
	for _, part in ipairs(Split(path)) do
		if type(t) ~= "table" then return nil end
		t = t[part]
	end
	return t
end

local function Set(root, path, value)
	local parts = Split(path)
	local t = root
	for i = 1, #parts - 1 do
		t[parts[i]] = type(t[parts[i]]) == "table" and t[parts[i]] or {}
		t = t[parts[i]]
	end
	t[parts[#parts]] = value
end

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end

Options.Get = function(path) return Get(ns.db, path) end

local function Changed()
	ns.UpdateCVars()
	if ns.Style.ApplyWidth then ns.Style.ApplyWidth() end
	ns.RefreshAll()
	for _, control in ipairs(Options.dependents) do pcall(control.Refresh) end
	for _, control in ipairs(Options.statuses) do pcall(control.Refresh) end
	if Options.UpdatePreview then Options.UpdatePreview() end
end

-- Settings the game only picks up after a reload: changing one offers to reload now.
local NEEDS_RELOAD = {
	["friends.enabled"] = true, ["style.hideFriendlyNpcs"] = true, ["style.enemyClassBars"] = true,
	["style.friendlyClassBars"] = true, ["style.healthText"] = true,
}
local function OfferReload(path)
	if not NEEDS_RELOAD[path] or not ReloadUI then return end
	Options.Confirm(L["This change shows after a reload. Reload now?"], L["Reload now"], ReloadUI)
end

-- After a profile switch, a preset or a page reset: offered when the change added to the
-- settings that wait for a reload (before = ns.PendingKey() taken before the change).
function Options.OfferReloadIfWaiting(before)
	local now = ns.PendingKey()
	if now == "" or now == before or not ReloadUI then return end
	Options.Confirm(L["Some of these settings show after a reload (class-coloured bars, health text, ally names or friendly NPC plates). Reload now?"], L["Reload now"], ReloadUI)
end

function Options.SetValue(path, value)
	Set(ns.db, path, value)
	Changed()
	OfferReload(path)
	if path:sub(1, 9) == "messages." and ns.db.messages.enabled then ns.Notice.Sample() end
end

-- A pick from a dropdown menu: the change runs just after the menu has closed, so none of
-- our work (plates, other controls' menus) runs inside Blizzard's menu code.
function Options.AfterMenu(fn)
	if C_Timer and C_Timer.After then C_Timer.After(0, fn) else fn() end
end

function Options.SetValueAfterMenu(path, value)
	Set(ns.db, path, value)
	Options.AfterMenu(function() Changed() OfferReload(path) end)
end

function Options.ResetTab(tab)
	local waiting = ns.PendingKey()
	for _, path in ipairs(tab.owns) do Set(ns.db, path, Copy(Get(ns.defaults, path))) end
	Changed()
	if Options.RefreshControls then Options.RefreshControls() end
	Options.OfferReloadIfWaiting(waiting)
end

-- An imported profile: every slider value into its range, every choice onto its list. A
-- value that fits nowhere goes back to the default.
function Options.Sanitize(profile)
	for _, tab in ipairs(Options.TABS) do
		for _, row in ipairs(tab.rows) do
			local path = row[1]
			if path then
				local value, default = Get(profile, path), Get(ns.defaults, path)
				if row.min and row.max then
					if type(value) ~= "number" or value ~= value then
						Set(profile, path, default)
					else
						Set(profile, path, math.max(row.min, math.min(row.max, value)))
					end
				elseif row.choices then
					local list = type(row.choices) == "function" and row.choices() or row.choices
					local found = false
					for _, choice in ipairs(list) do if choice[1] == value then found = true end end
					if not found then Set(profile, path, default) end
				elseif type(default) == "table" and default.r then
					value = type(value) == "table" and value or {}
					for _, k in ipairs({ "r", "g", "b" }) do
						local v = value[k]
						if type(v) ~= "number" or v ~= v then v = default[k] end
						value[k] = math.max(0, math.min(1, v))
					end
					Set(profile, path, value)
				end
			end
		end
	end
	return profile
end

-------------------------------------------------------------------------------
-- Window

local C = { -- Lens colours, as BG Lens.
	bg = { 0.06, 0.06, 0.07, 0.96 }, panel = { 0.1, 0.1, 0.12, 1 }, line = { 0.22, 0.22, 0.26, 1 },
	accent = { 0.33, 0.73, 1 }, text = { 0.93, 0.95, 0.98 }, dim = { 0.6, 0.62, 0.66 },
}
local WIDTH, HEIGHT, TABS_W, PREVIEW_H, ROW_H = 780, 600, 150, 160, 34

Options.controls = {}
Options.statuses = {} -- lines that describe the current state; refreshed on every change
Options.dependents = {} -- controls greyed out by another setting; refreshed on every change

local function Fill(frame, color)
	local t = frame:CreateTexture(nil, "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(unpack(color))
	return t
end

local function Tooltip(region, title, text)
	if not text then return end
	region:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	region:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Label(parent, text, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", 12, y - 8)
	fs:SetWidth(250)
	fs:SetJustifyH("LEFT")
	fs:SetText(text)
	return fs
end

local CONTROL_X = 270

-- A row with disabled = function: greyed out and unclickable while it returns true, so no
-- setting looks like it does something when it can't. Re-checked after every change.
local function Dependent(control, row, label)
	if not row.disabled then return control end
	local refresh = control.Refresh
	function control.Refresh()
		if refresh then refresh() end
		local off = row.disabled() and true or false
		local w = control.widget
		if w.SetEnabled then w:SetEnabled(not off) elseif w.EnableMouse then w:EnableMouse(not off) end
		if w.SetAlpha then w:SetAlpha(off and 0.4 or 1) end
		if label and label.SetAlpha then label:SetAlpha(off and 0.4 or 1) end
		control.off = off
	end
	Options.dependents[#Options.dependents + 1] = control
	return control
end

local function Checkbox(parent, row, y)
	local path, label, tip = row[1], T(row[2]), T(row[3])
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", CONTROL_X - 4, y - 2)
	cb:SetSize(26, 26)
	local fs = Label(parent, label, y)
	Tooltip(cb, label, tip)
	cb:SetScript("OnClick", function(self) Options.SetValue(path, self:GetChecked() and true or false) end)
	return Dependent({ path = path, Refresh = function() cb:SetChecked(Get(ns.db, path) == true) end, widget = cb }, row, fs)
end

local function Slider(parent, row, y)
	local path, label, tip = row[1], T(row[2]), T(row[3])
	-- "(0 = Blizzard's)" moves out of the label: the slider itself reads "Blizzard's" at 0.
	local zero = label:match("%(0 = ([^%)]+)%)")
	if zero then
		label = label:gsub("%s*%(0 = [^%)]+%)", "")
		zero = zero:sub(1, 1):upper() .. zero:sub(2)
	end
	local slider = CreateFrame("Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
	slider:SetPoint("TOPLEFT", CONTROL_X, y - 4)
	slider:SetSize(250, 20)
	local fs = Label(parent, label, y)
	Tooltip(slider, label, tip)
	local steps = math.floor((row.max - row.min) / row.step + 0.5)
	local formatters = MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label
		and { [MinimalSliderWithSteppersMixin.Label.Right] = function(v)
			v = math.floor(v + 0.5)
			if zero and v == 0 then return zero end
			-- Between 0 and the floor the plates use the floor, so that is what it reads.
			if row.floor and v > 0 then v = math.max(v, row.floor) end
			return tostring(v)
		end }
	local ready = false
	local control = { path = path, widget = slider }
	function control.Refresh()
		ready = false
		local value = Get(ns.db, path) or row.min
		if slider.Init then slider:Init(value, row.min, row.max, steps, formatters) end
		ready = true
	end
	if slider.RegisterCallback and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Event then
		slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
			if not ready then return end
			value = math.floor(value / row.step + 0.5) * row.step
			if Get(ns.db, path) ~= value then Options.SetValue(path, value) end
		end, slider)
	end
	return Dependent(control, row, fs)
end

local function Dropdown(parent, row, y)
	local path, label, tip = row[1], T(row[2]), T(row[3])
	local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dd:SetPoint("TOPLEFT", CONTROL_X, y - 2)
	dd:SetWidth(250)
	local fs = Label(parent, label, y)
	Tooltip(dd, label, tip)
	local function List() return type(row.choices) == "function" and row.choices() or row.choices end
	if dd.SetupMenu then
		dd:SetupMenu(function(_, root)
			if root.SetScrollMode then root:SetScrollMode(400) end
			for _, choice in ipairs(List()) do
				root:CreateRadio(T(choice[2]), function() return Get(ns.db, path) == choice[1] end,
					function() Options.SetValueAfterMenu(path, choice[1]) end, choice[1])
			end
		end)
	end
	local control = { path = path, widget = dd }
	function control.Refresh()
		-- Never rebuild a menu that is open: Blizzard's menu would re-lay its list from our
		-- code, and closing it then errors on its own scroll sizes (ScrollBox Round, secret).
		if dd.IsMenuOpen and dd:IsMenuOpen() then return end
		if dd.GenerateMenu then dd:GenerateMenu() end
	end
	return Dependent(control, row, fs)
end

-- WoW gives addons no way to read colours off the screen, so there is no eyedropper.
-- Right-click on a colour instead: copy and paste between colour settings, or pick
-- white, black or a class colour in one click.
local colorClipboard
function Options.ColorMenu(owner, path, refresh)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	local function Set(c)
		Options.SetValue(path, { r = c.r, g = c.g, b = c.b })
		refresh()
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L["Colour"])
		root:CreateButton(L["Copy this colour"], function()
			local c = Get(ns.db, path) or Get(ns.defaults, path)
			colorClipboard = { r = c.r, g = c.g, b = c.b }
		end)
		local paste = root:CreateButton(L["Paste colour"], function() if colorClipboard then Set(colorClipboard) end end)
		if not colorClipboard and paste.SetEnabled then paste:SetEnabled(false) end
		root:CreateButton(L["Reset to default"], function() Set(Get(ns.defaults, path)) end)
		root:CreateDivider()
		root:CreateButton(L["White"], function() Set({ r = 1, g = 1, b = 1 }) end)
		root:CreateButton(L["Black"], function() Set({ r = 0, g = 0, b = 0 }) end)
		local classes = root:CreateButton(L["Class colour"])
		local list = {}
		for token, c in pairs(RAID_CLASS_COLORS or {}) do
			local name = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or token
			list[#list + 1] = { name = name, c = c }
		end
		table.sort(list, function(a, b) return a.name < b.name end)
		for _, entry in ipairs(list) do
			local c = entry.c
			local hex = string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
			classes:CreateButton("|c" .. hex .. entry.name .. "|r", function() Set(c) end)
		end
	end)
end

local function Color(parent, row, y)
	local path, label, tip = row[1], T(row[2]), T(row[3])
	tip = (tip and (tip .. "\n\n") or "") .. L["Click to pick a colour. Right-click to copy, paste, or choose white, black or a class colour."]
	local b = CreateFrame("Button", nil, parent)
	b:SetPoint("TOPLEFT", CONTROL_X, y - 4)
	b:SetSize(40, 20)
	local edge = b:CreateTexture(nil, "BACKGROUND")
	edge:SetAllPoints()
	edge:SetColorTexture(0.8, 0.8, 0.8, 1)
	b.swatch = b:CreateTexture(nil, "ARTWORK")
	b.swatch:SetPoint("TOPLEFT", 1, -1)
	b.swatch:SetPoint("BOTTOMRIGHT", -1, 1)
	local fs = Label(parent, label, y)
	Tooltip(b, label, tip)
	local function Refresh()
		local c = Get(ns.db, path) or Get(ns.defaults, path)
		b.swatch:SetColorTexture(c.r, c.g, c.b, 1)
	end
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then Options.ColorMenu(self, path, Refresh) return end
		if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
		local old = Copy(Get(ns.db, path))
		local function Picked()
			local r, g, bl = ColorPickerFrame:GetColorRGB()
			Options.SetValue(path, { r = r, g = g, b = bl })
			Refresh()
		end
		ColorPickerFrame:SetupColorPickerAndShow({
			r = old.r, g = old.g, b = old.b, hasOpacity = false,
			swatchFunc = Picked,
			cancelFunc = function() Options.SetValue(path, old) Refresh() end,
		})
	end)
	return Dependent({ path = path, widget = b, Refresh = Refresh }, row, fs)
end

local function BuildPage(tab, parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetPoint("TOPLEFT")
	page:SetWidth(WIDTH - TABS_W - 50)
	local y = -6
	local grouped = false
	for _, row in ipairs(tab.rows) do
		if row.when and not row.when() then
			-- Not for this player: another addon it needs isn't loaded.
		elseif row.header then
			-- A line between groups.
			if grouped then
				y = y - 10
				local line = page:CreateTexture(nil, "ARTWORK")
				line:SetPoint("TOPLEFT", 8, y)
				line:SetSize(WIDTH - TABS_W - 80, 1)
				line:SetColorTexture(unpack(C.line))
				y = y - 6
			end
			grouped = true
			y = y - 8
			local fs = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			fs:SetPoint("TOPLEFT", 8, y)
			fs:SetText(T(row.header))
			fs:SetTextColor(unpack(C.accent))
			y = y - 28
		elseif row.banner then
			-- An orange box under an arena-only section, so it's clear these settings are
			-- used in arenas only (Oliver's pick, 2026-12-01).
			local w = WIDTH - TABS_W - 80
			local box = CreateFrame("Frame", nil, page)
			box:SetPoint("TOPLEFT", 8, y - 2)
			box:SetWidth(w)
			local edge = box:CreateTexture(nil, "BACKGROUND", nil, 0)
			edge:SetAllPoints()
			edge:SetColorTexture(1, 0.55, 0.16, 1)
			local fill = box:CreateTexture(nil, "BACKGROUND", nil, 1)
			fill:SetPoint("TOPLEFT", 1, -1)
			fill:SetPoint("BOTTOMRIGHT", -1, 1)
			fill:SetColorTexture(0.27, 0.15, 0.04, 1)
			local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			title:SetPoint("TOPLEFT", 10, -7)
			title:SetText(L["ARENA ONLY"])
			title:SetTextColor(1, 0.55, 0.16)
			local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
			fs:SetWidth(w - 20)
			fs:SetJustifyH("LEFT")
			fs:SetText(T(row.banner))
			local h = tonumber((fs.GetStringHeight and fs:GetStringHeight()) or 0) or 0
			local boxH = math.max(42, h + 30)
			box:SetHeight(boxH)
			y = y - boxH - 10
		elseif row.note then
			local fs = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			fs:SetPoint("TOPLEFT", 12, y - 4)
			fs:SetWidth(WIDTH - TABS_W - 80)
			fs:SetJustifyH("LEFT")
			fs:SetText(T(row.note))
			-- Room for however many lines the note wraps to.
			local h = tonumber((fs.GetStringHeight and fs:GetStringHeight()) or 0) or 0
			y = y - math.max(26, h + 12)
		elseif row.profile then
			Options.controls[#Options.controls + 1] = Options.ProfileRow(page, y)
			y = y - ROW_H - 30
		elseif row.status then
			-- A line that says how things stand now, read again after every change.
			local fs = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetPoint("TOPLEFT", 12, y - 4)
			fs:SetWidth(WIDTH - TABS_W - 80)
			fs:SetJustifyH("LEFT")
			fs:SetTextColor(0.56, 0.88, 0.56)
			local control = { widget = fs, Refresh = function() fs:SetText(row.status()) end }
			control.Refresh()
			Options.statuses[#Options.statuses + 1] = control
			y = y - 44
		elseif row.link then
			Label(page, T(row.link), y):SetWidth(140)
			local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
			b:SetPoint("TOPLEFT", 160, y - 2)
			b:SetSize(110, 24)
			b:SetText(L["Get link"])
			b:SetScript("OnClick", function() Options.ShowLink(T(row.link), row.url) end)
			local fs = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			fs:SetPoint("LEFT", b, "RIGHT", 12, 0)
			fs:SetWidth(WIDTH - TABS_W - 80 - 282)
			fs:SetJustifyH("LEFT")
			fs:SetText(T(row.text))
			y = y - ROW_H
		elseif row.buttons then
			for i, entry in ipairs(row.buttons) do
				local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
				b:SetPoint("TOPLEFT", 12 + (i - 1) * 140, y - 2)
				b:SetSize(130, 24)
				b:SetText(T(entry[1]))
				b:SetScript("OnClick", function() entry[3]() Options.UpdatePreview() end)
				Tooltip(b, T(entry[1]), T(entry[2]))
			end
			y = y - ROW_H
		elseif row.button then
			local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
			b:SetPoint("TOPLEFT", CONTROL_X, y - 2)
			b:SetSize(160, 24)
			b:SetText(T(row.button))
			b:SetScript("OnClick", function() row.click() Options.UpdatePreview() end)
			Tooltip(b, T(row.button), T(row.tooltip))
			Label(page, T(row.button), y)
			y = y - ROW_H
		else
			local ok, control = pcall(function()
				local default = Get(ns.defaults, row[1])
				if type(default) == "boolean" and not row.choices then return Checkbox(page, row, y) end
				if type(default) == "table" and default.r then return Color(page, row, y) end
				if row.choices then return Dropdown(page, row, y) end
				return Slider(page, row, y)
			end)
			if ok and control then
				Options.controls[#Options.controls + 1] = control
			else
				ns.LogError("option " .. row[1], control)
			end
			y = y - ROW_H
		end
	end
	local reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	reset:SetPoint("TOPLEFT", CONTROL_X, y - 12)
	reset:SetSize(160, 24)
	reset:SetText(L["Reset this page"])
	reset:SetShown(#tab.owns > 0)
	reset:SetScript("OnClick", function()
		Options.Confirm(L["Put every setting on the %s page back to its default, in the profile %s?"]:format(T(tab.name), ns.Profiles.Current()),
			L["Reset"], function() Options.ResetTab(tab) end)
	end)
	page:SetHeight(-y + 50)
	return page
end

-------------------------------------------------------------------------------
-- Profiles row: pick, new, delete, export, import.

local textFrame
local function TextWindow(title, text, onAccept)
	if not textFrame then
		local f = CreateFrame("Frame", "LensPlatesProfileText", UIParent)
		f:SetSize(460, 300)
		f:SetPoint("CENTER")
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:EnableMouse(true)
		Fill(f, C.bg)
		f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		f.title:SetPoint("TOPLEFT", 14, -12)
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -2, -2)
		local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 14, -40)
		scroll:SetPoint("BOTTOMRIGHT", -34, 46)
		local box = CreateFrame("EditBox", nil, scroll)
		box:SetMultiLine(true)
		box:SetAutoFocus(false)
		box:SetFontObject("ChatFontNormal")
		box:SetWidth(400)
		-- A box with no height can't be clicked into, and EditBoxes cap their text unless told
		-- not to: a whole profile string is a couple of thousand letters.
		box:SetHeight(200)
		if box.SetMaxLetters then box:SetMaxLetters(0) end
		if box.SetMaxBytes then box:SetMaxBytes(0) end
		box:EnableMouse(true)
		box:SetScript("OnEscapePressed", function() f:Hide() end)
		scroll:SetScrollChild(box)
		-- Clicking anywhere in the text area puts the cursor in the box.
		scroll:EnableMouse(true)
		scroll:SetScript("OnMouseDown", function() box:SetFocus() end)
		f:SetScript("OnMouseDown", function() box:SetFocus() end)
		f.box = box
		f.accept = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		f.accept:SetSize(120, 24)
		f.accept:SetPoint("BOTTOMRIGHT", -14, 12)
		f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		f.status:SetPoint("BOTTOMLEFT", 14, 18)
		if UISpecialFrames then tinsert(UISpecialFrames, "LensPlatesProfileText") end
		textFrame = f
	end
	local f = textFrame
	f.title:SetText(title)
	f.status:SetText("")
	f.box:SetText(text or "")
	f.status:SetText(onAccept and L["Click in the box and press Ctrl+V, then Import."] or "")
	f.accept:SetShown(onAccept ~= nil)
	f.accept:SetText(onAccept and L["Import"] or "")
	f.accept:SetScript("OnClick", function()
		local ok, result = onAccept(f.box:GetText())
		if ok then f:Hide() else f.status:SetText(L["Not imported: %s"]:format(T(tostring(result)))) end
	end)
	f:Show()
	f.box:SetFocus()
	if text then f.box:HighlightText() end
end

local function AskName(title, onAccept, start)
	if not StaticPopupDialogs then return end
	StaticPopupDialogs.LENSPLATES_NAME = {
		text = title, button1 = ACCEPT or "OK", button2 = CANCEL or "Cancel", hasEditBox = true,
		timeout = 0, whileDead = true, hideOnEscape = true,
		OnShow = function(self)
			local box = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
			if box then box:SetText(start or "") box:HighlightText() box:SetFocus() end
		end,
		EditBoxOnEnterPressed = function(box)
			local parent = box:GetParent()
			local b1 = parent and (parent.button1 or (parent.GetButton1 and parent:GetButton1()))
			if b1 and b1.Click then b1:Click() elseif parent then parent:Hide() end
		end,
		OnAccept = function(self)
			local box = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
			local name = box and box:GetText() or ""
			name = name:gsub("^%s+", ""):gsub("%s+$", "")
			if name ~= "" then onAccept(name) end
		end,
	}
	StaticPopup_Show("LENSPLATES_NAME")
end

-- Yes/no question before anything that replaces or removes a profile.
local function Confirm(text, yes, onAccept)
	if not StaticPopupDialogs then onAccept() return end
	StaticPopupDialogs.LENSPLATES_CONFIRM = {
		text = text, button1 = yes, button2 = CANCEL or "Cancel",
		timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
		OnAccept = function() onAccept() end,
	}
	StaticPopup_Show("LENSPLATES_CONFIRM")
end
Options.Confirm = Confirm

-- A web address to copy, selected and ready for Ctrl+C: addons can't open a browser. The same
-- window BG Lens uses. Only ever shown from a button.
function Options.ShowLink(name, url)
	if not StaticPopupDialogs then return end
	local function Box(popup) return popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox()) end
	local function Fill(box) box:SetText(url) box:HighlightText() end
	StaticPopupDialogs.LENSPLATES_LINK = {
		text = L["%s\n\nThe address below is selected. Press Ctrl+C to copy it, then paste it in your browser."]:format(name),
		button1 = CLOSE or "Close", hasEditBox = true, editBoxWidth = 300,
		timeout = 0, whileDead = true, hideOnEscape = true,
		OnShow = function(popup)
			local box = Box(popup)
			if box then box:SetMaxLetters(0) Fill(box) box:SetFocus() end
		end,
		EditBoxOnEnterPressed = function(box) box:GetParent():Hide() end,
		EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
		-- Typing over the address by accident puts it back.
		EditBoxOnTextChanged = function(box) if box:GetText() ~= url then Fill(box) end end,
	}
	StaticPopup_Show("LENSPLATES_LINK")
end

function Options.OpenBGLens()
	local open = SlashCmdList and SlashCmdList.LENSBATTLEGROUNDS
	if open and not (InCombatLockdown and InCombatLockdown()) then pcall(open, "") end
end

-- Pressing a preset switches to its profile. Only a preset profile you have changed asks
-- whether to keep your changes or start it over from the preset.
function Options.ApplyPreset(key)
	local P = ns.Profiles
	local name = P.PresetProfile(key)
	if not name then return end
	if not ns.state.profiles[name] or P.MatchesPreset(key) then P.FromPreset(key) return end
	if not StaticPopupDialogs then P.FromPreset(key) return end
	StaticPopupDialogs.LENSPLATES_PRESET = {
		text = L["Your %s profile has changes of your own.\n\nSwitch to it as it is, or start it over from the preset? Starting over keeps your version as \"%s (old)\" (replacing any earlier copy of that name)."]:format(name, name),
		button1 = L["Switch to it"], button2 = CANCEL or "Cancel", button3 = L["Start over"],
		timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
		OnAccept = function() P.FromPreset(key) end,
		OnAlt = function() P.FromPreset(key, true) end,
	}
	StaticPopup_Show("LENSPLATES_PRESET")
end

function Options.ProfileRow(page, y)
	local P = ns.Profiles
	Label(page, L["Profile for this character"], y)
	local dd = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
	dd:SetPoint("TOPLEFT", CONTROL_X, y - 2)
	dd:SetWidth(250)
	if dd.SetupMenu then
		dd:SetupMenu(function(_, root)
			for _, name in ipairs(P.List()) do
				root:CreateRadio(name, function() return P.Current() == name end, function() Options.AfterMenu(function() P.Use(name) end) end, name)
			end
		end)
	end
	local buttons = {
		{ L["New"], function() AskName(L["Name for the new profile (a copy of the current one):"], function(name)
			if not P.New(name) then ns.Print(L["a profile called %s already exists."]:format(name)) end
		end) end },
		{ L["Rename"], function()
			local current = P.Current()
			AskName(L["New name for the profile %s:"]:format(current), function(name)
				local ok, result = P.Rename(current, name)
				if not ok then ns.Print(L["not renamed: %s."]:format(tostring(result))) end
			end, current)
		end },
		{ L["Delete"], function()
			local name = P.Current()
			if name == P.Fallback() then ns.Print(L["%s is the profile new characters start on, so it can't be deleted."]:format(name)) return end
			Confirm(L["Delete the profile %s? This can't be undone."]:format(name), DELETE or "Delete", function() P.Delete(name) end)
		end },
		{ L["Export"], function() TextWindow(L["Export: copy this text (Ctrl+C)"], P.Export()) end },
		{ L["Import"], function() TextWindow(L["Import: paste a profile string"], "", function(text)
			return P.Import(text, "Imported")
		end) end },
	}
	for i, b in ipairs(buttons) do
		local btn = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
		btn:SetSize(80, 22)
		btn:SetPoint("TOPLEFT", 12 + (i - 1) * 86, y - ROW_H - 2)
		btn:SetText(b[1])
		btn:SetScript("OnClick", b[2])
	end
	return { path = "profile", widget = dd, Refresh = function() if dd.GenerateMenu then dd:GenerateMenu() end end }
end

function Options.OnProfileChanged()
	Options.RefreshControls()
	Options.UpdatePreview()
end

function Options.RefreshControls()
	for _, control in ipairs(Options.controls) do pcall(control.Refresh) end
	for _, control in ipairs(Options.statuses) do pcall(control.Refresh) end
end

-------------------------------------------------------------------------------
-- Pages in Blizzard's own Options > AddOns: "Lens Plates" with one page per tab.
-- Each page has the live preview at the top and its settings below.

local pages = {}   -- tab key -> page frame
local active       -- the page being shown
local category     -- Blizzard Settings category for the main page


-- Which settings page is on screen (nil when none). Test mode uses it: the Battlegrounds
-- page brings back the sample flag and orb carriers that an arena setup leaves out.
local function SetPreviewTab(key)
	if ns.previewTab == key then return end
	ns.previewTab = key
	if ns.TargetedBy then ns.TargetedBy.Refresh() end
	if ns.testMode and ns.RefreshAll then pcall(ns.RefreshAll) end
end

-- The title and the version number share the top line with the buttons: every page uses the
-- same size, and a title still too long for the room (another language, say) gets smaller.
function Options.FitTitle(f, title, version)
	local width = tonumber(f.GetWidth and f:GetWidth() or 0) or 0
	if width <= 0 then width = 680 end
	local room = width - 312 - 10 - 8 -- the buttons, the left margin and a gap
		- 8 - (tonumber(version.GetStringWidth and version:GetStringWidth() or 0) or 0)
	local font, size, flags = title:GetFont()
	size = tonumber(size) or 16
	while size > 11 and (tonumber(title.GetStringWidth and title:GetStringWidth() or 0) or 0) > room do
		size = size - 1
		title:SetFont(font, size, flags)
	end
end

local function BuildCanvas(tab, isMain)
	local f = CreateFrame("Frame")
	f:Hide()
	f.tab = tab
	-- A page's controls and preview are made the first time it is shown, not at login: most
	-- sessions never open the settings, and nine pages of controls are a lot to build for nothing.
	function f.Ensure()
	if f.built then return end
	f.built = true
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	title:SetPoint("TOPLEFT", 10, -16)
	title:SetText(isMain and "Lens Plates" or ("Lens Plates: " .. T(tab.name)))
	local version = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("LEFT", title, "RIGHT", 8, -2)
	version:SetText(ns.version or "")
	Options.FitTitle(f, title, version)
	f.title, f.version = title, version

	-- Test mode on every page, next to the title.
	local test = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	test:SetSize(26, 26)
	test:SetPoint("TOPRIGHT", -150, -10)
	local testLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	testLabel:SetPoint("LEFT", test, "RIGHT", 2, 0)
	testLabel:SetText(L["Test mode"])
	Tooltip(test, L["Test mode"], L["Sample icons, numbers and carriers on every visible plate (flag and orb carriers only on the Arena and battlegrounds page, in a battleground, or with arena numbers off), and whatever you target (a player or a training dummy) is drawn as an enemy, so you can tune enemy settings anywhere (a city, say). Your target also stands for the page you are on: on Totems it becomes an enemy totem (Psyfiend, Capacitor, Grounding and a buffed totem in turn, a few seconds each), and on Arena and battlegrounds it carries a flag. For a friendly training dummy, turn on Friendly NPCs in the game's own Nameplates options."])
	test:SetScript("OnClick", function(self)
		if (ns.testMode and true or false) ~= (self:GetChecked() and true or false) then SlashCmdList.LENSPLATES("test") end
		self:SetChecked(ns.testMode and true or false)
	end)
	f.test = test

	-- The same settings in a small window that can be dragged aside, to watch the real plates.
	local onScreen = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	onScreen:SetSize(120, 22)
	onScreen:SetPoint("RIGHT", test, "LEFT", -16, 0)
	onScreen:SetText(L["Edit on screen"])
	Tooltip(onScreen, L["Edit on screen"], L["Closes this panel and opens these settings in a small window you can drag anywhere, so you can watch the real plates around you change as you edit. Also /lensplates edit."])
	onScreen:SetScript("OnClick", function() Options.OpenLive(tab.key) end)

	local preview
	if not tab.noPreview then
	preview = CreateFrame("Frame", nil, f)
	preview:SetPoint("TOPLEFT", 4, -44)
	preview:SetPoint("TOPRIGHT", -24, -44)
	preview:SetHeight(PREVIEW_H)
	-- Tall samples (big icons, raised names) stay inside the box instead of over the title.
	if preview.SetClipsChildren then preview:SetClipsChildren(true) end
	Fill(preview, C.panel)
	Options.BuildPreview(preview)
	end

	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	if preview then scroll:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -8) else scroll:SetPoint("TOPLEFT", 4, -44) end
	scroll:SetPoint("BOTTOMRIGHT", -28, 8)
	local page = BuildPage(tab, scroll)
	scroll:SetScrollChild(page)

	f.preview, f.scroll = preview, scroll
	end
	f:SetScript("OnShow", function(self)
		local ok, err = pcall(self.Ensure)
		if not ok then ns.LogError("options page " .. tab.key, err) return end
		active = self
		self.test:SetChecked(ns.testMode and true or false)
		pcall(function() ns.state.optionsTab = tab.key end)
		SetPreviewTab(tab.key)
		Options.RefreshControls()
		Options.UpdatePreview()
	end)
	f:SetScript("OnHide", function(self)
		if active == self then active = nil end
		if ns.previewTab == tab.key then SetPreviewTab(nil) end
	end)
	-- Blizzard's Settings panel calls these on its own buttons.
	f.OnCommit = function() end
	f.OnRefresh = function() Options.RefreshControls() Options.UpdatePreview() end
	f.OnDefault = function() Options.ResetTab(tab) end
	pages[tab.key] = f
	return f
end

-- Registers the pages. Called once at login.
function Options.Build()
	if category then return true end
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterCanvasLayoutSubcategory) then return false end
	local ok, err = pcall(function()
		for i, tab in ipairs(Options.TABS) do
			local frame = BuildCanvas(tab, i == 1)
			if i == 1 then
				category = Settings.RegisterCanvasLayoutCategory(frame, "Lens Plates")
				frame.category = category
			else
				frame.category = Settings.RegisterCanvasLayoutSubcategory(category, frame, T(tab.name))
			end
		end
		Settings.RegisterAddOnCategory(category)
	end)
	if not ok then ns.LogError("options", err) end
	return ok
end

local function CategoryID(cat)
	if not cat then return nil end
	if cat.GetID then return cat:GetID() end
	return cat.ID
end

-- Opens Options > AddOns > Lens Plates, on the given tab (or the last one used).
function Options.SelectTab(key)
	if not category and not Options.Build() then return false end
	local page = pages[MOVED[key] or key] or pages.general
	if not page then return false end
	if Settings and Settings.OpenToCategory then
		local ok = pcall(Settings.OpenToCategory, CategoryID(page.category) or CategoryID(category))
		if ok then return true end
	end
	return false
end

-- The game blocks addons from opening or closing its options window in combat, so a request
-- then waits and the window opens once combat ends.
local pendingOpen
function Options.Open(key)
	key = key or (ns.state and ns.state.optionsTab) or "general"
	if InCombatLockdown and InCombatLockdown() then
		if not pendingOpen and ns.Print then ns.Print(L["settings open when combat ends."]) end
		pendingOpen = key
		return true
	end
	return Options.SelectTab(key)
end

-- Called when combat ends.
function Options.OpenPending()
	local key = pendingOpen
	pendingOpen = nil
	if key then Options.SelectTab(key) end
end

function Options.Toggle()
	if SettingsPanel and SettingsPanel:IsShown() and active then
		if InCombatLockdown and InCombatLockdown() then return end
		if HideUIPanel then HideUIPanel(SettingsPanel) else SettingsPanel:Hide() end
	else
		Options.Open()
	end
end

-- For tests: the page for a tab.
function Options.Page(key)
	local page = pages[MOVED[key] or key]
	if page then page.Ensure() end
	return page
end

-------------------------------------------------------------------------------
-- Live preview: an ally and an enemy plate drawn with the current settings.

local DrawCast, DrawFrame
local SAMPLE = {
	ally = { name = "Healbot", class = "PRIEST", role = "HEALER", friendly = true },
	enemy = { name = "Bladefury", class = "WARRIOR", role = "DAMAGER" },
}
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function FakePlate(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetSize(200, 100)
	p.bar = CreateFrame("StatusBar", nil, p)
	p.bar:SetMinMaxValues(0, 100)
	p.bar:SetValue(72)
	p.bar.bg = p.bar:CreateTexture(nil, "BACKGROUND")
	p.bar.bg:SetAllPoints()
	p.bar.bg:SetColorTexture(0, 0, 0, 0.6)
	-- Texts on a layer above the bar (a child frame draws over its parent's own texts).
	p.textLayer = CreateFrame("Frame", nil, p)
	p.textLayer:SetAllPoints(p)
	p.textLayer:SetFrameLevel((p:GetFrameLevel() or 1) + 10)
	p.name = p.textLayer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.icon = p:CreateTexture(nil, "ARTWORK")
	-- Role icons and healer crosses get their own texture that never carries the circle mask.
	p.roleIcon = p:CreateTexture(nil, "ARTWORK", nil, 2)
	p.roleMask = p:CreateMaskTexture()
	p.roleMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	p.roleMask:SetAllPoints(p.roleIcon)
	p.mask = p:CreateMaskTexture()
	p.mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	p.mask:SetAllPoints(p.icon)
	p.number = p.textLayer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.caption = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	p.caption:SetPoint("BOTTOM", p, "BOTTOM", 0, 2)
	return p
end

function Options.BuildPreview(frame)
	frame.ally = FakePlate(frame)
	frame.ally:SetPoint("LEFT", 20, 0)
	frame.ally:SetPoint("TOP", 0, -10)
	frame.ally:SetPoint("BOTTOM", 0, 6)
	frame.enemy = FakePlate(frame)
	frame.enemy:SetPoint("RIGHT", -20, 0)
	frame.enemy:SetPoint("TOP", 0, -10)
	frame.enemy:SetPoint("BOTTOM", 0, 6)
end

local function DrawIcon(p, sample, tabKey)
	local db = ns.db
	local s, icon = ns.IconDB(), p.icon
	icon:Hide()
	p.roleIcon:Hide()
	p.iconTop = nil -- how far the icon reaches above the bar (or name), for FitPreview
	if not p.iconBorder then
		p.iconBorder = p:CreateTexture(nil, "BACKGROUND", nil, 1)
		p.iconBorderMask = p:CreateMaskTexture()
		p.iconBorderMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		p.iconBorderMask:SetAllPoints(p.iconBorder)
	end
	if not p.iconDisc then
		p.iconDisc = p:CreateTexture(nil, "BACKGROUND", nil, 2)
		p.iconDiscMask = p:CreateMaskTexture()
		p.iconDiscMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		p.iconDiscMask:SetAllPoints(p.iconDisc)
		p.iconDisc:AddMaskTexture(p.iconDiscMask)
	end
	p.iconBorder:Hide()
	p.iconDisc:Hide()
	local healGlow, framed, role, totemGlow
	icon:RemoveMaskTexture(p.mask)
	icon:SetTexCoord(0, 1, 0, 1)
	local size, x, y = s.size, s.x, s.y
	if tabKey == "bgs" and not sample.friendly and db.carriers.enabled then
		icon:SetTexture(132486)
		size = db.carriers.size
	elseif tabKey == "totems" and not sample.friendly then
		local only = db.totems.show == "important"
		if not (db.totems.enabled or only) then return end
		-- "Important only" shows a Capacitor: a Stoneclaw would have no plate.
		icon:SetTexture(only and "Interface\\Icons\\Spell_Nature_Brilliance" or "Interface\\Icons\\Spell_Nature_StoneClawTotem")
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		size, x, y = db.totems.size, db.totems.x, db.totems.y
		if only then totemGlow = db.totems.glowWhich ~= "off" and { 0.2, 0.6, 1 }
		else totemGlow = db.totems.glowWhich == "all" and ns.Totems.OtherColor() end
	elseif sample.role == "HEALER" and db.healer.enabled and (sample.friendly and db.healer.friendly or not sample.friendly and db.healer.enemy) then
		role = "HEALER"
		size = (db.healer.size or 0) > 0 and db.healer.size or s.size
		healGlow = db.healer.glow
	else
		if not s.enabled or not (sample.friendly and s.friendly or not sample.friendly and s.enemy) then return end
		local kind = sample.friendly and s.friendlyKind or s.enemyKind
		if kind == "role" and sample.role then
			if not ns.Icons.RoleShown(sample.role) then return end
			role = sample.role
			healGlow = role == "HEALER" and db.healer.glow
		else
			ns.Icons.SetClassIcon(icon, sample.class)
			if s.shape == "circle" then icon:AddMaskTexture(p.mask) end
			framed = true
		end
	end
	local edge
	if role then
		-- The same look the plates draw (Plates.lua, Icons.DrawRole).
		icon = p.roleIcon
		local parts = { tex = icon, mask = p.roleMask, border = p.iconBorder, borderMask = p.iconBorderMask, disc = p.iconDisc, discMask = p.iconDiscMask }
		if not ns.Icons.DrawRole(parts, role, size) then return end
		edge = s.border and (s.borderSize or 2) or 0
	else
		edge = (framed and s.border) and (s.borderSize or 2) or 0
		local bc = s.borderColor or { r = 0, g = 0, b = 0 }
		p.iconBorder:SetColorTexture(bc.r, bc.g, bc.b, 1)
		p.iconBorder:ClearAllPoints()
		p.iconBorder:SetPoint("CENTER", icon, "CENTER")
		p.iconBorder:SetSize(size, size)
		if s.shape == "circle" then p.iconBorder:AddMaskTexture(p.iconBorderMask) else p.iconBorder:RemoveMaskTexture(p.iconBorderMask) end
		p.iconBorder:SetShown(edge > 0)
		icon:SetSize(size - edge * 2, size - edge * 2)
	end
	icon:ClearAllPoints()
	local anchor = p.bar:IsShown() and p.bar or p.name
	icon:SetPoint("BOTTOM", anchor, "TOP", x, y + edge + (p.bar:IsShown() and p.name:IsShown() and 16 or 0))
	p.iconTop = y + edge + (p.bar:IsShown() and p.name:IsShown() and 16 or 0) + size
	icon:Show()
	-- The same soft green ring the plates draw behind healer crosses (Plates.lua).
	if not p.healGlow then p.healGlow = ns.Icons.MakeGlow(p) end
	ns.Icons.ShowGlow(p.healGlow, icon, size, healGlow and true or false)
	-- The sample Stoneclaw is an ordinary totem: it glows when "All totems" is chosen.
	if not p.totemGlow then p.totemGlow = ns.Totems.MakeGlow(p, icon) end
	p.totemGlow:ClearAllPoints()
	p.totemGlow:SetPoint("CENTER", icon, "CENTER")
	ns.Totems.ShowGlow(p.totemGlow, totemGlow and true or false, totemGlow or nil)
end

-- A sample cast under the plate, on the Cast bars page: the enemy's can be interrupted,
-- the ally's (when allies show a bar) can't.
local CAST_SAMPLE = {
	enemy = { spell = L["Chaos Bolt"], target = "Healbot", targetClass = "PRIEST", left = "1.4",
		icon = "Interface\\Icons\\Ability_Warlock_ChaosBolt", kind = "interruptible", atlas = "ui-castingbar-filling-standard" },
	ally = { spell = L["Divine Hymn"], target = "", left = "5.2",
		icon = "Interface\\Icons\\Spell_Holy_DivineHymn", kind = "uninterruptible", atlas = "ui-castingbar-uninterruptable" },
}

function DrawCast(p, sample, tabKey)
	local c = ns.db.cast
	if not p.cast then
		local bar = CreateFrame("StatusBar", nil, p)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0.6)
		bar.bg = bar:CreateTexture(nil, "BACKGROUND")
		bar.bg:SetAllPoints()
		bar.bg:SetColorTexture(0, 0, 0, 0.6)
		bar.icon = bar:CreateTexture(nil, "OVERLAY", nil, 2) -- above the fill, as Blizzard's icon is
		bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.target = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.timer = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		-- The sample cast runs, so the edge marker can be seen moving along the bar.
		bar.glow = bar:CreateTexture(nil, "OVERLAY")
		bar.glow:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
		bar.glow:SetBlendMode("ADD")
		bar.spark = bar:CreateTexture(nil, "OVERLAY", nil, 1)
		bar.spark:SetAtlas("ui-castingbar-pip")
		bar.glow:SetPoint("CENTER", bar.spark, "CENTER", 0, 0)
		bar:SetScript("OnUpdate", function(self, elapsed)
			local length = self.length or 2.5
			local t, kicked, precog = ns.Cast.SampleStep(self, elapsed, length)
			local cast = ns.db.cast
			precog = precog and self.kind == "interruptible" -- the enemy sample only
			local shield = precog ~= (self.lensPrecog or false)
			if shield then
				self.lensPrecog = precog
				ns.Cast.SampleShield(self, self.lensKTHeight, precog)
			end
			if ns.Cast.SampleKick(self, kicked, self.spell) or shield then
				local col = kicked and cast.interrupted or precog and cast.uninterruptible or cast[self.kind]
				self:SetStatusBarColor(col.r, col.g, col.b)
				self.spark:SetShown(not kicked)
				self.glow:SetShown(not kicked and cast.spark == "glow")
				self.timer:SetShown(not kicked and cast.timer and true or false)
			end
			local done = t / length
			self:SetValue(done)
			if self.kind == "interruptible" then ns.Cast.SampleTiming(self, t, length, kicked or precog, self.lensKTHeight) end
			self.spark:ClearAllPoints()
			self.spark:SetPoint("CENTER", self, "LEFT", (self:GetWidth() or 0) * done, 0)
			if self.timer:IsShown() then self.timer:SetText(string.format("%.1f", length - t)) end
		end)
		-- The names Cast.lua's own layout goes by.
		bar.Icon, bar.Text, bar.CastTargetNameText = bar.icon, bar.text, bar.target
		bar.icon.lensBar, bar.text.lensBar = bar, bar
		p.cast = bar
	end
	local bar = p.cast
	ns.Cast.EndKick(bar) -- drawn afresh as a running cast; the next tick puts a kick back
	-- Every page shows the enemy casting, so the whole plate is visible at once; the Cast
	-- bars page also shows the ally when friendly cast bars are on. Totems don't cast.
	local onSide = (sample.friendly and c.friendly and tabKey == "cast") or (not sample.friendly and c.enemy)
	local show = c.enabled and onSide and p.bar:IsShown() and tabKey ~= "totems"
		and tabKey ~= "dr" -- room for the DR icons
	bar:SetShown(show and true or false)
	if not show then return end
	local cs = sample.friendly and CAST_SAMPLE.ally or CAST_SAMPLE.enemy
	local h0, w0 = c.height, c.width
	local height = (h0 or 0) > 0 and h0 or 10
	bar:ClearAllPoints()
	if (w0 or 0) > 0 then
		bar:SetPoint("TOP", p.bar, "BOTTOM", 0, -3)
		bar:SetWidth(w0)
	else
		bar:SetPoint("TOPLEFT", p.bar, "BOTTOMLEFT", 0, -3)
		bar:SetPoint("TOPRIGHT", p.bar, "BOTTOMRIGHT", 0, -3)
	end
	bar:SetHeight(height)
	bar.lensKTHeight, bar.lensKTLast = height, nil
	if cs.kind ~= "interruptible" then ns.Cast.SampleTiming(bar, 0, 1, true) end
	local path = c.texture ~= "blizzard" and ns.Style.TexturePath(c.texture) or nil
	if not path then path = "Interface\\TargetingFrame\\UI-StatusBar" end
	bar:SetStatusBarTexture(path)
	local col = c[cs.kind]
	bar:SetStatusBarColor(col.r, col.g, col.b)
	local iconSize = (c.iconSize or 0) > 0 and c.iconSize or height
	bar.icon:SetTexture(cs.icon)
	bar.icon:SetSize(iconSize, iconSize)
	bar.icon:ClearAllPoints()
	if c.iconPlace == "right" then bar.icon:SetPoint("LEFT", bar, "RIGHT", 2, 0)
	elseif c.iconPlace == "inside" then bar.icon:SetPoint("LEFT", bar, "LEFT", 0, 0)
	else bar.icon:SetPoint("RIGHT", bar, "LEFT", -2, 0) end
	bar.icon:SetShown(c.showIcon)
	local font = ns.Cast.FontPath() or STANDARD_TEXT_FONT
	local flags = ns.Cast.Flags()
	local textSize = (c.textSize or 0) > 0 and c.textSize or 9
	bar.text:SetFont(font, textSize, flags)
	bar.lensIconPlace = (c.iconPlace == "left" or c.iconPlace == "right") and c.iconPlace or nil
	bar.lensTextAlign = c.textAlign == "CENTER" and "CENTER" or "LEFT"
	bar.lensTimerRoom = ns.Cast.TimerRoom()
	bar.icon.lensHidden = not c.showIcon or nil
	bar.spell, bar.kind = cs.spell, cs.kind
	bar.text:SetText(cs.spell)
	bar.lensPrecog = nil -- the next tick puts a Precognition cast back
	ns.Cast.SampleShield(bar, height, false)
	ns.Cast.ShowPiece(bar.text, c.showName)
	bar.timer:SetFont(font, ns.Cast.TimerSize(), flags)
	bar.timer:ClearAllPoints()
	bar.timer:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
	bar.length = tonumber(cs.left) or 2.5
	bar.timer:SetText(cs.left)
	local pipHeight = (c.spark == "pip" or c.spark == "glow") and height or height + 4
	bar.spark:SetSize(4, pipHeight)
	bar.spark:Show()
	bar.glow:SetSize(28, height * 2.2)
	bar.glow:SetShown(c.spark == "glow")
	bar.timer:SetShown(c.timer)
	bar.target:SetFont(font, textSize, flags)
	bar.target:ClearAllPoints()
	if c.targetPlace == "left" then
		bar.target:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
	elseif c.targetPlace == "right" then
		bar.target:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
	else
		bar.target:SetPoint("RIGHT", c.timer and bar.timer or bar, c.timer and "LEFT" or "RIGHT", c.timer and -4 or -3, 0)
	end
	bar.target:SetText(cs.target)
	local tc = cs.targetClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cs.targetClass]
	if tc then bar.target:SetTextColor(tc.r, tc.g, tc.b) end
	ns.Cast.ShowPiece(bar.target, c.showTarget and cs.target ~= "")
end

local ARROW = "Interface\\AddOns\\LensPlates\\Media\\Arrow"

-- Border and arrows around the sample bar, as Target.lua draws them in game.
function DrawFrame(p, asTarget, asFocus)
	local db = ns.db
	if not p.arrowL then
		ns.Target.Edges(p)
		p.arrowL = p:CreateTexture(nil, "OVERLAY")
		p.arrowL:SetTexture(ARROW)
		p.arrowR = p:CreateTexture(nil, "OVERLAY")
		p.arrowR:SetTexture(ARROW)
		p.arrowR:SetTexCoord(1, 0, 0, 1)
		p.arrowT = p:CreateTexture(nil, "OVERLAY")
		p.arrowT:SetTexture(ARROW)
		p.arrowT:SetRotation(-math.pi / 2)
	end
	local s, t, f = db.style, db.target, db.focus
	local size, color, outlined
	if s.border then size, color = s.borderSize, s.borderColor end
	if asTarget and t.border then size, color, outlined = t.borderSize, t.borderColor, t.outline
	elseif asFocus and f.border then size, color, outlined = t.borderSize, f.borderColor, t.outline end
	local bar = p.bar
	local shown = bar:IsShown() and size and color
	if shown then size = ns.Target.Border(p, size, color, outlined, bar) else ns.Target.Border(p) end
	local arrows, asize, acolor
	if asTarget and t.arrows then arrows, asize, acolor = true, t.arrowSize, t.arrowColor
	elseif asFocus and f.arrows then arrows, asize, acolor = true, t.arrowSize, f.arrowColor end
	arrows = arrows and bar:IsShown()
	local above = arrows and t.arrowPlace ~= "sides"
	if above then
		local h = math.floor(asize * 0.6 + 0.5)
		p.arrowT:ClearAllPoints()
		p.arrowT:SetPoint("CENTER", bar, "CENTER", 0, 0)
		p.arrowT:SetSize(h, asize)
		p.arrowT:SetVertexColor(acolor.r, acolor.g, acolor.b, 1)
		arrows = false
	end
	p.arrowT:SetShown(above and true or false)
	if arrows then
		local gap = (shown and size or 0) + 2
		p.arrowL:ClearAllPoints() p.arrowL:SetPoint("RIGHT", bar, "LEFT", -gap, 0)
		p.arrowR:ClearAllPoints() p.arrowR:SetPoint("LEFT", bar, "RIGHT", gap, 0)
		for _, a in ipairs({ p.arrowL, p.arrowR }) do
			a:SetSize(asize, asize)
			a:SetVertexColor(acolor.r, acolor.g, acolor.b, 1)
		end
	end
	p.arrowL:SetShown(arrows and true or false)
	p.arrowR:SetShown(arrows and true or false)
end

-- Sample DR icons on the enemy, on the Diminishing returns page.
local function DrawDR(p, sample, tabKey)
	local db = ns.db.dr
	if not (tabKey == "dr" and not sample.friendly and db.enabled) then
		if p.dr then p.dr:Hide() end
		return
	end
	if not p.dr then
		p.dr = CreateFrame("Frame", nil, p)
		p.dr:SetFrameLevel((p:GetFrameLevel() or 1) + 12)
		p.dr.slots = {}
	end
	ns.DR.Fill(p.dr, ns.DR.Samples())
	p.dr:ClearAllPoints()
	if db.place == "above" then
		p.dr:SetPoint("BOTTOM", p.icon:IsShown() and p.icon or p.roleIcon:IsShown() and p.roleIcon or p.name, "TOP", db.x, db.y + 4)
	else
		local side = ns.db.cast.enabled and ns.db.cast.showTarget and ns.db.cast.targetPlace == "left" and "RIGHT" or "LEFT"
		p.dr:SetPoint("TOP" .. side, p.cast:IsShown() and p.cast or p.bar, "BOTTOM" .. side, db.x, db.y - 2)
	end
end

-- Sample target count on the enemy, on the Target count page.
local function DrawTargets(p, sample, tabKey)
	if not (tabKey == "targets" and not sample.friendly and ns.db.targets.enabled) then
		if p.targets then p.targets:Hide() end
		return
	end
	if not p.targets then
		p.targets = ns.TargetCount.NewHolder(p)
		p.targets:SetFrameLevel((p:GetFrameLevel() or 1) + 12)
	end
	-- The border goes round the outside of the icon.
	local icon = (p.iconBorder:IsShown() and p.iconBorder) or (p.icon:IsShown() and p.icon) or (p.roleIcon:IsShown() and p.roleIcon) or nil
	ns.TargetCount.Fill(p.targets, ns.TargetCount.Samples())
	ns.TargetCount.Place(p.targets, icon, ns.db.style.nameAbove and p.name or nil, p.bar, p.name)
end

local function DrawPlate(p, sample, tabKey)
	local db, s, f = ns.db, ns.db.style, ns.db.friends
	local asName = sample.friendly and f.enabled
	local isTotem = tabKey == "totems" and not sample.friendly

	-- Bar
	local width = (s.plateWidth or 0) > 0 and s.plateWidth or 150
	local height = sample.friendly and s.friendlyHeight or s.enemyHeight
	height = (height or 0) > 0 and height or 10
	-- On the Target page the enemy sample is your target, the ally your focus.
	local asTarget = tabKey == "target" and not sample.friendly and db.target.enabled
	local asFocus = tabKey == "target" and sample.friendly and db.focus.enabled
	if asTarget and (db.target.height or 0) > 0 then height = db.target.height end
	p.bar:ClearAllPoints()
	p.bar:SetPoint("CENTER", p, "CENTER", 0, -14)
	p.barW, p.barH = math.min(width, p.maxBar or 260), height
	p.bar:SetSize(p.barW, p.barH)
	p.bar:SetStatusBarTexture(ns.Style.TexturePath(ns.Style.BarTextureKey()) or "Interface\\TargetingFrame\\UI-StatusBar")
	local r, g, b = 0.8, 0.12, 0.1
	if sample.friendly then r, g, b = 0.1, 0.75, 0.2 end
	local classed = sample.friendly and s.friendlyClassBars or not sample.friendly and not isTotem and s.enemyClassBars
	local cc = classed and RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class]
	if cc then r, g, b = cc.r, cc.g, cc.b end
	if isTotem and (db.totems.enabled or db.totems.show == "important") and db.totems.colorBar then
		if db.totems.show == "important" then r, g, b = 1, 0.35, 0.2 else r, g, b = 0.55, 0.75, 0.55 end
	end
	p.bar:SetStatusBarColor(r, g, b)
	p.bar:SetShown(not (asName and f.hideBars))
	if not p.htext then
		p.htext = p.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		p.htext:SetPoint("RIGHT", p.bar, "RIGHT", -3, 0)
	end
	local ht = ({ percent = "72%", value = "69k", both = "72%  69k" })[s.healthText]
	p.htext:SetText(ht or "")
	p.htext:SetShown(ht ~= nil)
	p.htext:ClearAllPoints()
	if s.healthTextPos == "left" then p.htext:SetPoint("RIGHT", p.bar, "LEFT", -4, 0)
	elseif s.healthTextPos == "right" then p.htext:SetPoint("LEFT", p.bar, "RIGHT", 4, 0)
	else p.htext:SetPoint("RIGHT", p.bar, "RIGHT", -3, 0) end
	local hfont = ns.Style.FontPath(ns.Style.FontKey()) or STANDARD_TEXT_FONT
	p.htext:SetFont(hfont, (s.healthTextSize or 0) > 0 and s.healthTextSize or 10, "OUTLINE")
	-- Shield bar sample: a fifth of maximum health.
	if not p.shield then
		p.shield = CreateFrame("StatusBar", nil, p.bar)
		p.shield:SetAllPoints(p.bar)
		p.shield:SetStatusBarTexture("Interface\\RaidFrame\\Shield-Fill")
		p.shield:SetMinMaxValues(0, 100)
		p.shield:SetValue(20)
	end
	local ab = db.absorb
	p.shield:SetShown(ab.enabled and tabKey == "bars" and p.bar:IsShown())
	p.shield:SetReverseFill(ab.side == "right")
	p.shield:SetStatusBarColor(ab.color.r, ab.color.g, ab.color.b, (ab.alpha or 60) / 100)

	-- Name
	-- Blizzard default: the font Blizzard gives nameplate names, so the preview matches the game.
	local plateFont = rawget(_G, "SystemFont_NamePlate") or GameFontNormal
	local font = ns.Style.FontPath(ns.Style.FontKey()) or (plateFont and ns.Readable(plateFont:GetFont(), "string")) or STANDARD_TEXT_FONT
	local size = asName and f.nameSize or ((s.nameSize or 0) > 0 and s.nameSize or 14)
	p.name:SetFont(font, size, s.outline ~= "NONE" and s.outline or "")
	p.nameSize = size
	ns.Style.SetShadow(p.name, s.shadow)
	p.name:SetText(isTotem and "Totem" or sample.name)
	local color = sample.friendly and s.friendlyClassNames and RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class]
	if not sample.friendly and not isTotem then
		if s.enemyNameColor == "class" then color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class]
		elseif s.enemyNameColor == "blizzard" then color = { r = 1, g = 0.25, b = 0.2 } end
	end
	if color then p.name:SetTextColor(color.r, color.g, color.b) else p.name:SetTextColor(1, 1, 1) end
	p.name:ClearAllPoints()
	p.name:SetWidth(0)
	if not p.bar:IsShown() then
		p.name:SetPoint("CENTER", p, "CENTER", 0, -14)
	elseif s.nameAbove then
		local a = ({ LEFT = { "BOTTOMLEFT", "TOPLEFT" }, RIGHT = { "BOTTOMRIGHT", "TOPRIGHT" } })[s.nameAlign] or { "BOTTOM", "TOP" }
		p.name:SetPoint(a[1], p.bar, a[2], 0, s.nameY or 2)
		p.name:SetJustifyH(s.nameAlign or "CENTER")
	else
		p.name:SetPoint("LEFT", p.bar, "LEFT", 4, 0)
		p.name:SetJustifyH("LEFT")
		p.name:SetWidth(math.min(width, p.maxBar or 260) - 8)
	end
	p.name:Show()

	-- Arena number on the enemy, party number on the ally (with its own position).
	local a = db.arena
	p.number:Hide()
	local wantNumber = sample.friendly and a.allies or (not sample.friendly and not isTotem)
	if wantNumber and a.enabled and tabKey == "arena" then
		local mode, nx, ny = a.mode, a.x, a.y
		if sample.friendly then mode = a.allyMode end
		p.number:SetFont(font, a.size, "OUTLINE")
		p.number:SetText("1")
		local cc = a.colorByClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class]
		if cc then p.number:SetTextColor(cc.r, cc.g, cc.b) else p.number:SetTextColor(1, 0.82, 0) end
		p.number:ClearAllPoints()
		if mode == "replace" then
			p.name:Hide()
			p.number:SetPoint("BOTTOM", p.bar, "TOP", nx, ny + 2)
		else
			p.number:SetPoint("RIGHT", p.name, "LEFT", nx - 2, ny)
		end
		p.number:Show()
	end

	DrawFrame(p, asTarget, asFocus)
	DrawIcon(p, sample, tabKey)
	DrawCast(p, sample, tabKey)
	DrawDR(p, sample, tabKey)
	DrawTargets(p, sample, tabKey)
	-- On the Out of range page the enemy is out of range.
	local far = tabKey == "range" and not sample.friendly and db.range.enabled
	-- With "None" chosen on the Totems page the sample goes; its caption says why.
	local noTotem = isTotem and db.totems.show == "none"
	p:SetAlpha(noTotem and 0 or far and db.range.alpha / 100 or 1)
	p.cast:SetIgnoreParentAlpha(far and db.range.keepCasts and true or false)
	p.caption:SetIgnoreParentAlpha(true)
	p.caption:SetText((far and L["Enemy, out of range"]) or (asTarget and L["Enemy, your target"]) or (asFocus and L["Ally, your focus"])
		or (sample.friendly and L["Ally"] or (noTotem and L["Enemy totem: no plate"]) or (isTotem and L["Enemy totem"] or L["Enemy"])))
end

local function DrawTargetedBy(preview)
	if not preview.row then
		preview.row = ns.TargetedBy.NewRow(preview)
		preview.row:SetPoint("CENTER", preview, "LEFT", 150, 0)
	end
	preview.row:SetShown(ns.db.targetedBy.enabled)
	ns.TargetedBy.Layout(preview.row)
	ns.TargetedBy.DrawSamples(preview.row)
end

-- A sample plate is placed so that all of it fits in the preview box, clear of its caption: a
-- tall cast bar with the target's name under it needs more room below the health bar, a big icon
-- more above. Only when it is still too tall is the whole sample drawn smaller.
local CAPTION_H, EDGE = 18, 4 -- room for the caption, and at the top and sides
local function FitPreview(p, draw, side, maxScale)
	local db = ns.db
	local c, t = db.cast, db.target
	local casting, bar = p.cast and p.cast:IsShown(), p.bar:IsShown()
	local above, below, left, right
	if bar then
		local half = (p.barH or 10) / 2
		above, below, left, right = half, half, (p.barW or 150) / 2, (p.barW or 150) / 2
		if p.name:IsShown() and db.style.nameAbove then above = half + (db.style.nameY or 0) + (p.nameSize or 14) + 2 end
		if p.number:IsShown() then above = math.max(above, half + db.arena.y + 2 + db.arena.size) end
		if draw == "target" then
			local arrows = side == "RIGHT" and t.enabled and t.arrows or side == "LEFT" and db.focus.enabled and db.focus.arrows
			if arrows and t.arrowPlace == "sides" then
				local reach = t.borderSize + 2 + t.arrowSize
				left, right = left + reach, right + reach
			elseif arrows then
				above, below = math.max(above, t.arrowSize / 2), math.max(below, t.arrowSize / 2)
			end
		end
	else
		above, below, left, right = (p.nameSize or 14) / 2, (p.nameSize or 14) / 2, 60, 60
	end
	if p.iconTop then above = math.max(above, (bar and (p.barH or 10) or (p.nameSize or 14)) / 2 + p.iconTop) end
	if casting then
		local height = (c.height or 0) > 0 and c.height or 10
		local text = (c.textSize or 0) > 0 and c.textSize or 9
		local under = c.showTarget and c.targetPlace ~= "bar" or c.whoKicked == "icon" or c.whoKicked == "under"
		below = below + 3 + height + (under and text + 5 or 0)
		local reach = (c.width or 0) > 0 and c.width / 2 or (p.barW or 150) / 2
		local l, r = reach, reach
		local icon = (c.iconSize or 0) > 0 and c.iconSize or height
		if c.showIcon and c.iconPlace == "left" then l = l + 2 + icon elseif c.showIcon and c.iconPlace == "right" then r = r + 2 + icon end
		if (c.kickIcon or "off") ~= "off" and side ~= "LEFT" then
			local kick = (c.kickIconSize or 0) > 0 and c.kickIconSize or height
			if c.kickIconPlace == "left" then l = l + 3 + kick else r = r + 3 + kick end
		end
		left, right = math.max(left, l), math.max(right, r)
	end
	if p.dr and p.dr:IsShown() then
		if db.dr.place == "above" then above = above + math.max(0, 4 + db.dr.y + db.dr.size)
		else below = below + math.max(0, 2 - db.dr.y + db.dr.size) end
	end
	-- The plate frame is 16 shorter than the box (10 off the top, 6 off the bottom).
	local need = above + below
	local scale = math.min(maxScale or 1, PREVIEW_H / (need + CAPTION_H + EDGE + 16))
	local room = PREVIEW_H / scale - 16
	local y = -room / 2 + CAPTION_H + (room - CAPTION_H - EDGE - need) / 2 + below
	-- Sideways: away from the edge of the box this sample stands at (20 away, 200 wide).
	-- With maxScale the caller places the samples side by side itself (SpreadPreview).
	local x = 0
	if maxScale then x = 0 elseif side == "RIGHT" then x = math.min(0, 120 - EDGE - right) elseif side == "LEFT" then x = math.max(0, left - (120 - EDGE)) end
	p:SetScale(scale)
	-- The bar moves even when hidden: an arena number that replaces the name sits on it.
	for _, part in ipairs({ p.bar, not bar and p.name or nil }) do
		part:ClearAllPoints()
		part:SetPoint("CENTER", p, "CENTER", x, y)
	end
	p.caption:ClearAllPoints()
	p.caption:SetPoint("BOTTOM", p, "BOTTOM", x, 2)
	p.fit = { top = y + above, bottom = y - below, room = room, scale = scale, left = x - left, right = x + right }
end

-- Three samples side by side: each gets the width it needs, with even gaps, and all are drawn
-- smaller together when they don't fit next to each other. Captions need about 60 each side.
local function SpreadPreview(preview, samples)
	local width = tonumber(preview.GetWidth and preview:GetWidth() or 0) or 0
	if width < 300 then width = 650 end
	local function Reach(p) return math.max(60, -p.fit.left), math.max(60, p.fit.right) end
	local need = 0
	for _, s in ipairs(samples) do
		FitPreview(s[1], s[2], s[3], 1)
		local l, r = Reach(s[1])
		need = need + l + r
	end
	local gaps = 8 * (#samples + 1)
	local scale = math.min(1, (width - gaps) / need)
	local used = 0
	for _, s in ipairs(samples) do
		FitPreview(s[1], s[2], s[3], scale)
		local l, r = Reach(s[1])
		used = used + (l + r) * s[1].fit.scale
	end
	local gap = (width - used) / (#samples + 1)
	local at = gap
	for _, s in ipairs(samples) do
		local p = s[1]
		local l, r = Reach(p)
		local k = p.fit.scale
		p:ClearAllPoints() -- offsets count in the sample's own scale
		p:SetPoint("TOP", preview, "TOPLEFT", at / k + l, -10)
		p:SetPoint("BOTTOM", preview, "BOTTOMLEFT", at / k + l, 6)
		p.fit.from, p.fit.to, p.fit.width = at, at + (l + r) * k, width
		at = at + (l + r) * k + gap
	end
end

-- What the sample plates show on pages that hold more than one feature.
local PREVIEW_DRAWS = { show = "range", control = "dr", who = "targets", matches = "arena", kick = "cast" }

function Options.UpdatePreview()
	if not (active and active.preview and active:IsShown()) then return end
	local tabKey = active.tab.key
	local ok, err = pcall(function()
		local preview = active.preview
		local draw = PREVIEW_DRAWS[tabKey] or tabKey
		-- Who targets who: the row of enemies on you stands where the ally plate is.
		local withRow = tabKey == "who"
		preview.ally:SetShown(not withRow)
		if withRow then DrawTargetedBy(preview) else DrawPlate(preview.ally, SAMPLE.ally, draw) end
		DrawPlate(preview.enemy, SAMPLE.enemy, draw)
		if tabKey == "matches" then
			-- An arena enemy with its number, and a battleground enemy with the flag.
			if not preview.carrier then
				preview.carrier = FakePlate(preview)
				for _, p in ipairs({ preview.ally, preview.enemy, preview.carrier }) do p.maxBar = 170 end
			end
			DrawPlate(preview.enemy, SAMPLE.enemy, draw)
			DrawPlate(preview.carrier, SAMPLE.enemy, "bgs")
			preview.carrier.caption:SetText(L["Battleground enemy"])
			preview.enemy.caption:SetText(L["Arena enemy"])
			preview.ally.caption:SetText(L["Arena teammate"])
			SpreadPreview(preview, { { preview.ally, draw, "LEFT" }, { preview.carrier, "bgs" }, { preview.enemy, draw, "RIGHT" } })
			return
		end
		if not withRow then FitPreview(preview.ally, draw, "LEFT") end
		FitPreview(preview.enemy, draw, "RIGHT")
	end)
	if not ok then ns.LogError("preview", err) end
end

-------------------------------------------------------------------------------
-- For other addons: sample plates drawn by the same code as the preview above, so they always
-- look like this page's samples. BG Lens shows them beside its test rosters while Sync Lens
-- styling is on. Plain frames on whatever parent the caller gives: nothing secure, no secrets.
--   LensPlates.API.Look()                                   -- the bar and font in use (below)
--   local plate = LensPlates.API.CreateSamplePlate(parent)  -- 200 x 100, the caller anchors it
--   LensPlates.API.DrawSamplePlate(plate, "enemy")          -- or "ally"; again after changes

ns.API = ns.API or {}
ns.API.version = 1

-- The bar and font this character's plates use, as Lens Plates itself resolves them, so BG Lens
-- never has to keep its own copy of Lens Plates' lists. texture nil = Blizzard's bar art;
-- font nil = Blizzard's nameplate font. syncing = Lens Plates is following BG Lens's look.
local function EntryName(list, key)
	for _, entry in ipairs(list) do
		if entry[1] == key then return entry[2] end
	end
	return key
end

function ns.API.Look()
	if not ns.db then return end
	local Style = ns.Style
	local textureKey, fontKey = Style.BarTextureKey(), Style.FontKey()
	return {
		texture = textureKey ~= "blizzard" and Style.TexturePath(textureKey) or nil,
		font = Style.FontPath(fontKey),
		textureName = EntryName(Style.TEXTURES, textureKey),
		fontName = EntryName(Style.FONTS, fontKey),
		syncing = (ns.db.style.matchBGLens and Style.HasBGLens()) and true or false,
	}
end

function ns.API.CreateSamplePlate(parent)
	return FakePlate(parent)
end

function ns.API.DrawSamplePlate(plate, kind)
	if type(plate) ~= "table" or not plate.bar or not ns.db then return false end
	local ok, err = pcall(DrawPlate, plate, kind == "ally" and SAMPLE.ally or SAMPLE.enemy, nil)
	if not ok then ns.LogError("sample plate", err) end
	return ok
end

-------------------------------------------------------------------------------
-- Edit on screen: the same settings in a small window you can drag aside, so the real
-- plates around you stay in view while you change them. Every change applies at once.

local live
local LIVE_W, LIVE_H = 640, 440

local function LiveShowTab(key)
	key = MOVED[key] or key
	local tab
	for _, t in ipairs(Options.TABS) do if t.key == key then tab = t end end
	tab = tab or Options.TABS[1]
	live.pages = live.pages or {}
	if not live.pages[tab.key] then
		local page = BuildPage(tab, live.scroll)
		page:Hide()
		live.pages[tab.key] = page
	end
	for k, page in pairs(live.pages) do page:SetShown(k == tab.key) end
	live.scroll:SetScrollChild(live.pages[tab.key])
	live.scroll:SetVerticalScroll(0)
	live.tab = tab
	if live.pick.GenerateMenu then live.pick:GenerateMenu() end
	pcall(function() ns.state.optionsTab = tab.key end)
	if live:IsShown() then SetPreviewTab(tab.key) end
	Options.RefreshControls()
end

local function SavePosition(f)
	local point, _, relPoint, x, y = f:GetPoint(1)
	if point then pcall(function() ns.state.liveEditPos = { point, relPoint, x, y } end) end
end

local function BuildLive()
	local ok, template = pcall(CreateFrame, "Frame", "LensPlatesLiveEdit", UIParent, "BasicFrameTemplateWithInset")
	local f = ok and template or CreateFrame("Frame", "LensPlatesLiveEdit", UIParent)
	if not ok then Fill(f, C.bg) end
	f:SetSize(LIVE_W, LIVE_H)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePosition(self) end)
	local pos = ns.state and ns.state.liveEditPos
	if type(pos) == "table" and pos[1] then
		f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else
		f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 0)
	end
	-- Escape closes it, like Blizzard's own windows.
	if UISpecialFrames then table.insert(UISpecialFrames, "LensPlatesLiveEdit") end

	local title = f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not f.TitleText then title:SetPoint("TOP", 0, -6) end
	title:SetText("Lens Plates")

	-- Which settings page: the same pages as Options > AddOns > Lens Plates.
	local pick = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
	pick:SetPoint("TOPLEFT", 14, -30)
	pick:SetWidth(200)
	if pick.SetupMenu then
		pick:SetupMenu(function(_, root)
			for _, tab in ipairs(Options.TABS) do
				root:CreateRadio(T(tab.name), function() return live and live.tab == tab end, function() Options.AfterMenu(function() LiveShowTab(tab.key) end) end, tab.key)
			end
		end)
	end
	f.pick = pick

	local test = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	test:SetSize(26, 26)
	test:SetPoint("LEFT", pick, "RIGHT", 16, 0)
	local testLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	testLabel:SetPoint("LEFT", test, "RIGHT", 2, 0)
	testLabel:SetText(L["Test mode"])
	Tooltip(test, L["Test mode"], L["Sample icons, numbers and carriers on the plates around you, and whatever you target is drawn as an enemy."])
	test:SetScript("OnClick", function(self)
		if (ns.testMode and true or false) ~= (self:GetChecked() and true or false) then SlashCmdList.LENSPLATES("test") end
		self:SetChecked(ns.testMode and true or false)
	end)
	f.test = test

	-- Back to the full options panel, on the same page.
	local full = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	full:SetSize(110, 22)
	full:SetPoint("TOPRIGHT", -14, -30)
	full:SetText(L["Full options"])
	Tooltip(full, L["Full options"], L["Close this window and open Options > AddOns > Lens Plates, with the preview."])
	full:SetScript("OnClick", function()
		local key = live.tab and live.tab.key
		f:Hide()
		Options.Open(key)
	end)

	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -64)
	scroll:SetPoint("BOTTOMRIGHT", -30, 10)
	f.scroll = scroll

	f:SetScript("OnShow", function(self)
		self.test:SetChecked(ns.testMode and true or false)
		SetPreviewTab(live and live.tab and live.tab.key)
		Options.RefreshControls()
	end)
	f:SetScript("OnHide", function() SetPreviewTab(nil) end)
	f:Hide()
	live = f
	return f
end

-- Opens the on-screen editor on the given page (or the last one used), closing the
-- big options panel so the plates behind it can be seen.
function Options.OpenLive(key)
	if not live then
		local ok, err = pcall(BuildLive)
		if not ok then ns.LogError("edit on screen", err) return false end
	end
	if SettingsPanel and SettingsPanel:IsShown() then
		if HideUIPanel then HideUIPanel(SettingsPanel) else SettingsPanel:Hide() end
	end
	LiveShowTab(key or (ns.state and ns.state.optionsTab) or "general")
	live:Show()
	return true
end

function Options.ToggleLive()
	if live and live:IsShown() then live:Hide() return end
	Options.OpenLive()
end

function Options.Live() return live end
