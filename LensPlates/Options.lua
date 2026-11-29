-- Lens Plates options, in Blizzard's Settings panel (Esc > Options > AddOns > Lens Plates).
-- Every control here changes something visible; nothing is listed that the game blocks.

local ADDON, ns = ...

local Options = {}
ns.Options = Options

local category, layout

local KINDS = { { "class", "Class" }, { "spec", "Spec (falls back to class)" }, { "role", "Role (falls back to class)" } }
local SHAPES = { { "circle", "Circle" }, { "square", "Square" } }
local ARENA_MODES = { { "replace", "Replace the name" }, { "prefix", "Next to the name" } }
local ALIGNS = { { "LEFT", "Left" }, { "CENTER", "Centre" }, { "RIGHT", "Right" } }
local OUTLINES = { { "NONE", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" } }

-- group, key, label, tooltip, and either choices or slider range.
local CONTROLS = {
	{ section = "Class, spec and role icons" },
	{ "icons", "enabled", "Show icons", "Class, spec or role icon above player nameplates." },
	{ "icons", "where", "Show in", "Where these icons appear.", choices = ns.WHERE },
	{ "icons", "friendly", "On allies", "Show icons on your own team." },
	{ "icons", "friendlyKind", "Ally icon", "What the icon shows for allies.", choices = KINDS },
	{ "icons", "enemy", "On enemies", "Show icons on enemies. In battlegrounds enemy classes come from the scoreboard." },
	{ "icons", "enemyKind", "Enemy icon", "What the icon shows for enemies. Arena specs are drawn by the game.", choices = KINDS },
	{ "icons", "roles.TANK", "Role icon: tanks", "With Role selected, show the tank icon." },
	{ "icons", "roles.HEALER", "Role icon: healers", "With Role selected, show the healer icon." },
	{ "icons", "roles.DAMAGER", "Role icon: damage", "With Role selected, show the damage icon. Untick tanks and damage for healers only." },
	{ "icons", "roleFallback", "Class icon when role unknown", "With Role selected, show the class icon for players whose role the game doesn't give." },
	{ "icons", "shape", "Shape", nil, choices = SHAPES },
	{ "icons", "border", "Border", "Thin dark border around class and spec icons." },
	{ "icons", "size", "Size", nil, min = 12, max = 64, step = 1 },
	{ "icons", "x", "Horizontal offset", nil, min = -100, max = 100, step = 1 },
	{ "icons", "y", "Vertical offset", nil, min = -50, max = 100, step = 1 },

	{ section = "Healer icons" },
	{ "healer", "enabled", "Show healer icons", "A healer icon replaces the class icon on healers." },
	{ "healer", "where", "Show in", nil, choices = ns.WHERE },
	{ "healer", "friendly", "On allied healers", "Uses group roles, which the game always shows." },
	{ "healer", "enemy", "On enemy healers", "Uses the scoreboard in battlegrounds and readable specs in arena." },
	{ "healer", "size", "Size (0 = same as class icons)", nil, min = 0, max = 64, step = 1 },

	{ section = "Arena numbers" },
	{ "arena", "enabled", "Show arena numbers", "Shows 1, 2 or 3 on arena opponents." },
	{ "arena", "mode", "Position", nil, choices = ARENA_MODES },
	{ "arena", "colorByClass", "Class colour", "Colour the number by class instead of gold." },
	{ "arena", "size", "Text size", nil, min = 8, max = 40, step = 1 },
	{ "arena", "x", "Horizontal offset", nil, min = -60, max = 60, step = 1 },
	{ "arena", "y", "Vertical offset", nil, min = -30, max = 30, step = 1 },

	{ section = "Flag and orb carriers" },
	{ "carriers", "enabled", "Show carriers", "Flag and orb icons on carriers of both teams, in battlegrounds and Blitz." },
	{ "carriers", "where", "Show in", nil, choices = ns.WHERE },
	{ "carriers", "flags", "Flags", nil },
	{ "carriers", "orbs", "Orbs", nil },
	{ "carriers", "size", "Size", nil, min = 12, max = 64, step = 1 },

	{ section = "Totems" },
	{ "totems", "enabled", "Show totem icons", "Icon above enemy totems. Capacitor and Psyfiend are recognised while they cast." },
	{ "totems", "where", "Show in", nil, choices = ns.WHERE },
	{ "totems", "important", "Show important totem buffs", "Draws Grounding and other important totem buffs with their own icon." },
	{ "totems", "otherBuffs", "Show other totem buffs", "Draws the buff icon of other totems, such as Healing Stream." },
	{ "totems", "colorBar", "Colour totem health bars", nil },
	{ "totems", "manageCVars", "Only show totems in PvP", "In arena and battlegrounds, show enemy totems and hide other enemy minions and guardians. Your settings come back when you leave." },
	{ "totems", "size", "Size", nil, min = 12, max = 64, step = 1 },
	{ "totems", "x", "Horizontal offset", nil, min = -100, max = 100, step = 1 },
	{ "totems", "y", "Vertical offset", nil, min = -50, max = 100, step = 1 },

	{ section = "Friendly players" },
	{ "friends", "enabled", "Show allies as names", "Turns friendly and other-faction player nameplates on as big class-coloured names without a health bar. Your own nameplate settings come back when it's off." },
	{ "friends", "where", "Show in", nil, choices = ns.WHERE },
	{ "friends", "hideBars", "Hide their health bars", "Also hides health bars on other-faction players you can't attack, who otherwise keep them." },
	{ "friends", "nameSize", "Ally name size", "Size of ally names. Enemy and NPC names use the size under Plate style.", min = 8, max = 30, step = 1 },

	{ section = "Plate style" },
	{ "style", "enabled", "Style nameplates", "Texture and name font below. Nameplate size follows Blizzard's Nameplate Size setting." },
	{ "style", "alwaysShow", "Always show nameplates", "Plates on everyone in range, not only your target and units in combat (Blizzard's Always Show Nameplates). Your setting comes back when it's off." },
	{ "style", "fullAlpha", "Keep distant plates bright", "Stops Blizzard fading plates with distance and behind walls. Your setting comes back when it's off." },
	{ "style", "fullScale", "Keep distant plates full size", "Stops Blizzard shrinking plates with distance. Your setting comes back when it's off." },
	{ "style", "plateWidth", "Plate width (0 = Blizzard's)", "Width of every nameplate. The game uses one width for all plates. Changes apply out of combat; going back to 0 needs a /reload.", min = 0, max = 300, step = 5 },
	{ "style", "enemyHeight", "Enemy bar height (0 = Blizzard's)", "Health bar height on enemy plates. Going back to 0 needs a /reload.", min = 0, max = 40, step = 1 },
	{ "style", "friendlyHeight", "Friendly bar height (0 = Blizzard's)", "Health bar height on friendly plates that show a bar. Going back to 0 needs a /reload.", min = 0, max = 40, step = 1 },
	{ "style", "texture", "Health bar texture", nil, choices = function()
		local list = {}
		for _, entry in ipairs(ns.Style.TEXTURES) do list[#list + 1] = { entry[1], entry[2] } end
		local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
		if LSM then
			for _, name in ipairs(LSM:List("statusbar")) do list[#list + 1] = { name, name } end
		end
		return list
	end },
	{ "style", "font", "Font", "Font for names and arena numbers. Lens tight and tighter have narrower letter spacing. Fonts from SharedMedia addons are listed too.", choices = function()
		local list = {}
		for _, entry in ipairs(ns.Style.FONTS) do list[#list + 1] = { entry[1], entry[2] } end
		local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
		if LSM then
			for _, name in ipairs(LSM:List("font")) do list[#list + 1] = { name, name } end
		end
		return list
	end },
	{ "style", "nameSize", "Enemy and NPC name size (0 = Blizzard's)", "Ally names use Ally name size under Friendly players.", min = 0, max = 30, step = 1 },
	{ "style", "outline", "Name outline", nil, choices = OUTLINES },
	{ "style", "shadow", "Name shadow", "Drop shadow behind names and arena numbers." },
	{ "style", "nameAbove", "Name above the health bar", "Moves names off the bar to sit above it. Name-only plates keep their own place." },
	{ "style", "nameAlign", "Name alignment", "Left, centre or right over the health bar.", choices = ALIGNS },
	{ "style", "nameY", "Name height above the bar", nil, min = -10, max = 20, step = 1 },
	{ "style", "nameWidth", "Name max width (0 = no limit)", "Cuts long names with ... so they don't run into neighbouring plates.", min = 0, max = 300, step = 5 },
	{ "style", "friendlyClassNames", "Class colour ally names", nil },
}

local function AddControl(control)
	local group, key, label, tooltip = control[1], control[2], control[3], control[4]
	-- "roles.HEALER" is a key inside a sub-table.
	local sub, leaf = key:match("^(%w+)%.(%w+)$")
	local function Table(root) return sub and root[group][sub] or root[group] end
	leaf = leaf or key
	local default = Table(ns.defaults)[leaf]
	local variable = ADDON .. "_" .. group .. "_" .. key:gsub("%.", "_")
	local setting = Settings.RegisterProxySetting(category, variable, type(default), label, default,
		function() return Table(ns.db)[leaf] end,
		function(value)
			Table(ns.db)[leaf] = value
			if group == "totems" or group == "friends" or group == "style" then ns.UpdateCVars() end
				if group == "style" and ns.Style.ApplyWidth then ns.Style.ApplyWidth() end
			ns.RefreshAll()
		end)
	if type(default) == "boolean" then
		Settings.CreateCheckbox(category, setting, tooltip)
	elseif control.choices then
		Settings.CreateDropdown(category, setting, function()
			local container = Settings.CreateControlTextContainer()
			local list = type(control.choices) == "function" and control.choices() or control.choices
			for _, choice in ipairs(list) do container:Add(choice[1], choice[2]) end
			return container:GetData()
		end, tooltip)
	else
		local options = Settings.CreateSliderOptions(control.min, control.max, control.step)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
		Settings.CreateSlider(category, setting, options, tooltip)
	end
end

function Options.Build()
	if category or not Settings or not Settings.RegisterVerticalLayoutCategory then return end
	category, layout = Settings.RegisterVerticalLayoutCategory("Lens Plates")
	layout:AddInitializer(CreateSettingsButtonInitializer("Test mode", "Toggle", function()
		SlashCmdList.LENSPLATES("test")
	end, "Show sample icons, numbers and carriers on every visible nameplate, so you can tune them anywhere.", true))
	for _, control in ipairs(CONTROLS) do
		if control.section then
			layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(control.section))
		else
			local ok, err = pcall(AddControl, control)
			if not ok and ns.debug then ns.Print("option " .. control[2] .. ": " .. tostring(err)) end
		end
	end
	Settings.RegisterAddOnCategory(category)
end

function Options.Open()
	if not category then return false end
	Settings.OpenToCategory(category:GetID())
	return true
end
