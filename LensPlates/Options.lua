-- Lens Plates options: its own window (/lens), with tabs, a live preview and a reset per tab.
-- Blizzard's AddOns page keeps a short launcher. Every control changes something visible;
-- nothing is listed that the game blocks.

local ADDON, ns = ...

local Options = {}
ns.Options = Options

local KINDS = { { "class", "Class" }, { "spec", "Spec (falls back to class)" }, { "role", "Role (falls back to class)" } }
local SHAPES = { { "circle", "Circle" }, { "square", "Square" } }
local ARENA_MODES = { { "replace", "Replace the name" }, { "prefix", "Next to the name" } }
local OUTLINES = { { "NONE", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" } }
local ALIGNS = { { "LEFT", "Left" }, { "CENTER", "Centre" }, { "RIGHT", "Right" } }

local function Textures()
	local list = {}
	for _, entry in ipairs(ns.Style.TEXTURES) do list[#list + 1] = { entry[1], entry[2] } end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM then
		for _, name in ipairs(LSM:List("statusbar")) do list[#list + 1] = { name, name } end
	end
	return list
end

local function Fonts()
	local list = {}
	for _, entry in ipairs(ns.Style.FONTS) do list[#list + 1] = { entry[1], entry[2] } end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM then
		for _, name in ipairs(LSM:List("font")) do list[#list + 1] = { name, name } end
	end
	return list
end

-- Each tab: the settings it owns (for Reset) and its rows. A row is a header, a note, or a
-- control: { "group.key", label, tooltip, choices = ... | min/max/step }.
Options.TABS = {
	{
		key = "general", name = "General",
		owns = { "style.alwaysShow", "style.fullAlpha", "style.fullScale", "friends.enabled", "friends.where" },
		rows = {
			{ header = "Which plates show" },
			{ "style.alwaysShow", "Always show nameplates", "Plates on everyone in range, not only your target and units in combat. Your own setting comes back when it's off." },
			{ "friends.enabled", "Show allies as names", "Friendly and other-faction players as class-coloured names without a health bar. Size and colour are on the Names tab." },
			{ "friends.where", "Allies as names in", nil, choices = ns.WHERE },
			{ header = "Distance" },
			{ "style.fullAlpha", "Keep distant plates bright", "Stops Blizzard fading plates with distance and behind walls." },
			{ "style.fullScale", "Keep distant plates full size", "Stops Blizzard shrinking plates with distance." },
			{ header = "Test" },
			{ button = "Test mode", tooltip = "Sample icons, numbers and carriers on every visible plate, so you can tune them anywhere.",
				click = function() SlashCmdList.LENSPLATES("test") end },
			{ note = "/lens opens this window. /lens test, /lens cvars, /lens errors and /lens reset also work in chat." },
		},
	},
	{
		key = "bars", name = "Bars",
		owns = { "style.plateWidth", "style.enemyHeight", "style.friendlyHeight", "style.texture", "friends.hideBars" },
		rows = {
			{ header = "Size" },
			{ "style.plateWidth", "Plate width (0 = Blizzard's)", "The game uses one width for every nameplate. Changes apply out of combat; going back to 0 needs a /reload.", min = 0, max = 300, step = 5 },
			{ "style.enemyHeight", "Enemy bar height (0 = Blizzard's)", "Going back to 0 needs a /reload.", min = 0, max = 40, step = 1 },
			{ "style.friendlyHeight", "Friendly bar height (0 = Blizzard's)", "Friendly plates that show a bar. Going back to 0 needs a /reload.", min = 0, max = 40, step = 1 },
			{ header = "Look" },
			{ "style.texture", "Health bar texture", "Textures from SharedMedia addons are listed too.", choices = Textures },
			{ "friends.hideBars", "Hide health bars on allies", "With Show allies as names on, also hides bars on other-faction players you can't attack." },
		},
	},
	{
		key = "names", name = "Names",
		owns = { "style.font", "style.outline", "style.shadow", "style.nameAbove", "style.nameAlign", "style.nameY",
			"style.nameWidth", "style.nameSize", "friends.nameSize", "style.friendlyClassNames" },
		rows = {
			{ header = "Font" },
			{ "style.font", "Font", "Lens tight and tighter have narrower letter spacing. SharedMedia fonts are listed too. Also used for arena numbers.", choices = Fonts },
			{ "style.outline", "Outline", nil, choices = OUTLINES },
			{ "style.shadow", "Shadow", "Drop shadow behind names and arena numbers." },
			{ header = "Size and colour" },
			{ "style.nameSize", "Enemy and NPC name size (0 = Blizzard's)", nil, min = 0, max = 30, step = 1 },
			{ "friends.nameSize", "Ally name size", "Used while Show allies as names is on (General tab).", min = 8, max = 30, step = 1 },
			{ "style.friendlyClassNames", "Class colour ally names" },
			{ header = "Position on plates with a bar" },
			{ "style.nameAbove", "Name above the health bar", "Off: Blizzard's own place. Name-only plates always keep their place." },
			{ "style.nameAlign", "Alignment", nil, choices = ALIGNS },
			{ "style.nameY", "Height above the bar", nil, min = -10, max = 20, step = 1 },
			{ "style.nameWidth", "Max width (0 = no limit)", "Cuts long names with ... so they don't run into neighbouring plates.", min = 0, max = 300, step = 5 },
		},
	},
	{
		key = "icons", name = "Icons",
		owns = { "icons", "healer" },
		rows = {
			{ header = "Class, spec and role icons" },
			{ "icons.enabled", "Show icons", "One icon above player plates. Flag and orb carriers, then healer crosses, take the slot first." },
			{ "icons.where", "Show in", nil, choices = ns.WHERE },
			{ "icons.friendly", "On allies" },
			{ "icons.friendlyKind", "Ally icon", nil, choices = KINDS },
			{ "icons.enemy", "On enemies", "In battlegrounds enemy classes come from the scoreboard." },
			{ "icons.enemyKind", "Enemy icon", "Arena specs are drawn by the game.", choices = KINDS },
			{ "icons.roles.TANK", "Role icon: tanks", "With Role selected. Healers always show their cross; for healers only, untick tanks, damage and the class fallback." },
			{ "icons.roles.DAMAGER", "Role icon: damage", "With Role selected." },
			{ "icons.roleFallback", "Class icon when role unknown", "With Role selected: players whose role the game doesn't give show their class icon, or nothing." },
			{ "icons.shape", "Shape", nil, choices = SHAPES },
			{ "icons.border", "Border", "Thin dark border around class and spec icons." },
			{ "icons.size", "Size", nil, min = 12, max = 64, step = 1 },
			{ "icons.x", "Horizontal offset", "Also moves healer crosses and carrier icons, which use the same slot.", min = -100, max = 100, step = 1 },
			{ "icons.y", "Vertical offset", "Also moves healer crosses and carrier icons, which use the same slot.", min = -50, max = 100, step = 1 },
			{ header = "Healer crosses" },
			{ "healer.enabled", "Healer cross on healers", "Replaces any class or spec icon on healers, whatever the icon setting above." },
			{ "healer.where", "Show in", nil, choices = ns.WHERE },
			{ "healer.friendly", "On allied healers", "Uses group roles, and the tooltip spec outside groups." },
			{ "healer.enemy", "On enemy healers", "Uses the scoreboard in battlegrounds and readable specs in arena." },
			{ "healer.size", "Size (0 = same as icons)", nil, min = 0, max = 64, step = 1 },
		},
	},
	{
		key = "arena", name = "Arena",
		owns = { "arena" },
		rows = {
			{ header = "Arena numbers" },
			{ "arena.enabled", "Show arena numbers", "1, 2 or 3 on arena opponents." },
			{ "arena.mode", "Position", nil, choices = ARENA_MODES },
			{ "arena.colorByClass", "Class colour", "Colour the number by class instead of gold." },
			{ "arena.size", "Text size", nil, min = 8, max = 40, step = 1 },
			{ "arena.x", "Horizontal offset", nil, min = -60, max = 60, step = 1 },
			{ "arena.y", "Vertical offset", nil, min = -30, max = 30, step = 1 },
			{ note = "The font is set on the Names tab." },
		},
	},
	{
		key = "bgs", name = "Battlegrounds",
		owns = { "carriers" },
		rows = {
			{ header = "Flag and orb carriers" },
			{ "carriers.enabled", "Show carriers", "Flag and orb icons on carriers of both teams, in battlegrounds and Blitz." },
			{ "carriers.where", "Show in", nil, choices = ns.WHERE },
			{ "carriers.flags", "Flags" },
			{ "carriers.orbs", "Orbs" },
			{ "carriers.size", "Size", nil, min = 12, max = 64, step = 1 },
			{ note = "Carrier icons use the icon slot's offsets (Icons tab)." },
		},
	},
	{
		key = "totems", name = "Totems",
		owns = { "totems" },
		rows = {
			{ header = "Enemy totems" },
			{ "totems.enabled", "Show totem icons", "Icon above enemy totems. Capacitor and Psyfiend are recognised while they cast." },
			{ "totems.where", "Show in", nil, choices = ns.WHERE },
			{ "totems.important", "Important totem buffs", "Grounding and other important totem buffs with their own icon." },
			{ "totems.otherBuffs", "Other totem buffs", "The buff icon of other totems, such as Healing Stream." },
			{ "totems.colorBar", "Colour totem health bars" },
			{ "totems.manageCVars", "In PvP, show enemy totems and hide other minions", "Arena and battlegrounds only. Your settings come back when you leave." },
			{ "totems.size", "Size", nil, min = 12, max = 64, step = 1 },
			{ "totems.x", "Horizontal offset", nil, min = -100, max = 100, step = 1 },
			{ "totems.y", "Vertical offset", nil, min = -50, max = 100, step = 1 },
		},
	},
}

-------------------------------------------------------------------------------
-- Settings by path ("style.nameSize", "icons.roles.TANK")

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
	if Options.UpdatePreview then Options.UpdatePreview() end
end

function Options.SetValue(path, value)
	Set(ns.db, path, value)
	Changed()
end

function Options.ResetTab(tab)
	for _, path in ipairs(tab.owns) do Set(ns.db, path, Copy(Get(ns.defaults, path))) end
	Changed()
	if Options.RefreshControls then Options.RefreshControls() end
end

-------------------------------------------------------------------------------
-- Window

local C = { -- Lens colours, as BG Lens.
	bg = { 0.06, 0.06, 0.07, 0.96 }, panel = { 0.1, 0.1, 0.12, 1 }, line = { 0.22, 0.22, 0.26, 1 },
	accent = { 0.33, 0.73, 1 }, text = { 0.93, 0.95, 0.98 }, dim = { 0.6, 0.62, 0.66 },
}
local WIDTH, HEIGHT, TABS_W, PREVIEW_H, ROW_H = 780, 600, 150, 130, 34

local window
Options.controls = {}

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

local function Checkbox(parent, row, y)
	local path, label, tip = row[1], row[2], row[3]
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", CONTROL_X - 4, y - 2)
	cb:SetSize(26, 26)
	Label(parent, label, y)
	Tooltip(cb, label, tip)
	cb:SetScript("OnClick", function(self) Options.SetValue(path, self:GetChecked() and true or false) end)
	return { path = path, Refresh = function() cb:SetChecked(Get(ns.db, path) == true) end, widget = cb }
end

local function Slider(parent, row, y)
	local path, label, tip = row[1], row[2], row[3]
	local slider = CreateFrame("Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
	slider:SetPoint("TOPLEFT", CONTROL_X, y - 4)
	slider:SetSize(250, 20)
	Label(parent, label, y)
	Tooltip(slider, label, tip)
	local steps = math.floor((row.max - row.min) / row.step + 0.5)
	local formatters = MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label
		and { [MinimalSliderWithSteppersMixin.Label.Right] = function(v) return tostring(math.floor(v + 0.5)) end }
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
	return control
end

local function Dropdown(parent, row, y)
	local path, label, tip = row[1], row[2], row[3]
	local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dd:SetPoint("TOPLEFT", CONTROL_X, y - 2)
	dd:SetWidth(250)
	Label(parent, label, y)
	Tooltip(dd, label, tip)
	local function List() return type(row.choices) == "function" and row.choices() or row.choices end
	if dd.SetupMenu then
		dd:SetupMenu(function(_, root)
			if root.SetScrollMode then root:SetScrollMode(400) end
			for _, choice in ipairs(List()) do
				root:CreateRadio(choice[2], function() return Get(ns.db, path) == choice[1] end,
					function() Options.SetValue(path, choice[1]) end, choice[1])
			end
		end)
	end
	return { path = path, widget = dd, Refresh = function() if dd.GenerateMenu then dd:GenerateMenu() end end }
end

local function BuildPage(tab, parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetPoint("TOPLEFT")
	page:SetWidth(WIDTH - TABS_W - 50)
	local y = -6
	for _, row in ipairs(tab.rows) do
		if row.header then
			y = y - 8
			local fs = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			fs:SetPoint("TOPLEFT", 8, y)
			fs:SetText(row.header)
			fs:SetTextColor(unpack(C.accent))
			y = y - 28
		elseif row.note then
			local fs = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			fs:SetPoint("TOPLEFT", 12, y - 4)
			fs:SetWidth(WIDTH - TABS_W - 80)
			fs:SetJustifyH("LEFT")
			fs:SetText(row.note)
			y = y - 26
		elseif row.button then
			local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
			b:SetPoint("TOPLEFT", CONTROL_X, y - 2)
			b:SetSize(160, 24)
			b:SetText(row.button)
			b:SetScript("OnClick", function() row.click() Options.UpdatePreview() end)
			Tooltip(b, row.button, row.tooltip)
			Label(page, row.button, y)
			y = y - ROW_H
		else
			local ok, control = pcall(function()
				if type(Get(ns.defaults, row[1])) == "boolean" then return Checkbox(page, row, y) end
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
	reset:SetText("Reset this tab")
	reset:SetScript("OnClick", function() Options.ResetTab(tab) end)
	page:SetHeight(-y + 50)
	return page
end

function Options.RefreshControls()
	for _, control in ipairs(Options.controls) do pcall(control.Refresh) end
end

local function SelectTab(key)
	if not window then return end
	for _, entry in ipairs(window.tabs) do
		local on = entry.tab.key == key
		entry.page:SetShown(on)
		entry.button.bg:SetShown(on)
		entry.button.text:SetTextColor(unpack(on and C.text or C.dim))
		if on then
			window.scroll:SetScrollChild(entry.page)
			window.scroll:SetVerticalScroll(0)
		end
	end
	window.current = key
	pcall(function() ns.db.optionsTab = key end)
	Options.UpdatePreview()
end
Options.SelectTab = SelectTab

local function Build()
	window = CreateFrame("Frame", "LensPlatesOptions", UIParent, "BackdropTemplate")
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	Fill(window, C.bg)
	if UISpecialFrames then tinsert(UISpecialFrames, "LensPlatesOptions") end

	local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Lens Plates")
	title:SetTextColor(unpack(C.text))
	local version = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("LEFT", title, "RIGHT", 8, -1)
	version:SetText(ns.version or "")
	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	-- Tabs down the left.
	local side = CreateFrame("Frame", nil, window)
	side:SetPoint("TOPLEFT", 8, -44)
	side:SetPoint("BOTTOMLEFT", 8, 8)
	side:SetWidth(TABS_W)
	Fill(side, C.panel)

	-- Preview at the top, page below it.
	local preview = CreateFrame("Frame", nil, window)
	preview:SetPoint("TOPLEFT", side, "TOPRIGHT", 8, 0)
	preview:SetPoint("TOPRIGHT", -8, -44)
	preview:SetHeight(PREVIEW_H)
	Fill(preview, C.panel)
	window.preview = preview

	local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -8)
	scroll:SetPoint("BOTTOMRIGHT", -30, 10)
	window.scroll = scroll

	window.tabs = {}
	for i, tab in ipairs(Options.TABS) do
		local b = CreateFrame("Button", nil, side)
		b:SetPoint("TOPLEFT", 0, -8 - (i - 1) * 32)
		b:SetSize(TABS_W, 30)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.18)
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.text:SetPoint("LEFT", 14, 0)
		b.text:SetText(tab.name)
		b:SetScript("OnClick", function() SelectTab(tab.key) end)
		local page = BuildPage(tab, scroll)
		page:Hide()
		window.tabs[#window.tabs + 1] = { tab = tab, button = b, page = page }
	end

	Options.BuildPreview(preview)
	window:SetScript("OnShow", function()
		Options.RefreshControls()
		Options.UpdatePreview()
	end)
	window:Hide()
end

-------------------------------------------------------------------------------
-- Live preview: an ally and an enemy plate drawn with the current settings.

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
	p.name = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.icon = p:CreateTexture(nil, "ARTWORK")
	p.mask = p:CreateMaskTexture()
	p.mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	p.mask:SetAllPoints(p.icon)
	p.number = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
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
	local s, icon = db.icons, p.icon
	icon:Hide()
	icon:RemoveMaskTexture(p.mask)
	icon:SetTexCoord(0, 1, 0, 1)
	local size, x, y = s.size, s.x, s.y
	if tabKey == "bgs" and not sample.friendly and db.carriers.enabled then
		icon:SetTexture(132486)
		size = db.carriers.size
	elseif tabKey == "totems" and not sample.friendly then
		if not db.totems.enabled then return end
		icon:SetTexture("Interface\\Icons\\Spell_Nature_StoneClawTotem")
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		size, x, y = db.totems.size, db.totems.x, db.totems.y
	elseif sample.role == "HEALER" and db.healer.enabled and (sample.friendly and db.healer.friendly or not sample.friendly and db.healer.enemy) then
		ns.Icons.SetRoleIcon(icon, "HEALER")
		size = (db.healer.size or 0) > 0 and db.healer.size or s.size
	else
		if not s.enabled or not (sample.friendly and s.friendly or not sample.friendly and s.enemy) then return end
		local kind = sample.friendly and s.friendlyKind or s.enemyKind
		if kind == "role" then
			if sample.role ~= "HEALER" and not s.roles[sample.role] then return end
			ns.Icons.SetRoleIcon(icon, sample.role)
		else
			ns.Icons.SetClassIcon(icon, sample.class)
			if s.shape == "circle" then icon:AddMaskTexture(p.mask) end
		end
	end
	icon:ClearAllPoints()
	icon:SetSize(size, size)
	local anchor = p.bar:IsShown() and p.bar or p.name
	icon:SetPoint("BOTTOM", anchor, "TOP", x, y + (p.bar:IsShown() and p.name:IsShown() and 16 or 0))
	icon:Show()
end

local function DrawPlate(p, sample, tabKey)
	local db, s, f = ns.db, ns.db.style, ns.db.friends
	local asName = sample.friendly and f.enabled
	local isTotem = tabKey == "totems" and not sample.friendly

	-- Bar
	local width = (s.plateWidth or 0) > 0 and s.plateWidth or 150
	local height = sample.friendly and s.friendlyHeight or s.enemyHeight
	height = (height or 0) > 0 and height or 10
	p.bar:ClearAllPoints()
	p.bar:SetPoint("CENTER", p, "CENTER", 0, -14)
	p.bar:SetSize(math.min(width, 260), height)
	p.bar:SetStatusBarTexture(ns.Style.TexturePath(s.texture) or "Interface\\TargetingFrame\\UI-StatusBar")
	local r, g, b = 0.8, 0.12, 0.1
	if sample.friendly then r, g, b = 0.1, 0.75, 0.2 end
	if isTotem and db.totems.colorBar then r, g, b = 0.55, 0.75, 0.55 end
	p.bar:SetStatusBarColor(r, g, b)
	p.bar:SetShown(not (asName and f.hideBars))

	-- Name
	local font = ns.Style.FontPath(s.font) or (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
	local size = asName and f.nameSize or ((s.nameSize or 0) > 0 and s.nameSize or 12)
	p.name:SetFont(font, size, s.outline ~= "NONE" and s.outline or "")
	ns.Style.SetShadow(p.name, s.shadow)
	p.name:SetText(isTotem and "Totem" or sample.name)
	local color = sample.friendly and s.friendlyClassNames and RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class]
	if color then p.name:SetTextColor(color.r, color.g, color.b) else p.name:SetTextColor(1, 1, 1) end
	p.name:ClearAllPoints()
	p.name:SetWidth(0)
	if not p.bar:IsShown() then
		p.name:SetPoint("CENTER", p, "CENTER", 0, -14)
	elseif s.nameAbove then
		local a = ({ LEFT = { "BOTTOMLEFT", "TOPLEFT" }, RIGHT = { "BOTTOMRIGHT", "TOPRIGHT" } })[s.nameAlign] or { "BOTTOM", "TOP" }
		p.name:SetPoint(a[1], p.bar, a[2], 0, s.nameY or 2)
		p.name:SetJustifyH(s.nameAlign or "CENTER")
		if (s.nameWidth or 0) > 0 then p.name:SetWidth(s.nameWidth) end
	else
		p.name:SetPoint("LEFT", p.bar, "LEFT", 4, 0)
		p.name:SetJustifyH("LEFT")
		p.name:SetWidth(math.min(width, 260) - 8)
	end
	p.name:Show()

	-- Arena number on the enemy.
	local a = db.arena
	p.number:Hide()
	if not sample.friendly and not isTotem and a.enabled and (tabKey == "arena" or tabKey == "names") then
		p.number:SetFont(font, a.size, "OUTLINE")
		p.number:SetText("1")
		local cc = a.colorByClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class]
		if cc then p.number:SetTextColor(cc.r, cc.g, cc.b) else p.number:SetTextColor(1, 0.82, 0) end
		p.number:ClearAllPoints()
		if a.mode == "replace" then
			p.name:Hide()
			p.number:SetPoint("BOTTOM", p.bar, "TOP", a.x, a.y + 2)
		else
			p.number:SetPoint("RIGHT", p.name, "LEFT", a.x - 2, a.y)
		end
		p.number:Show()
	end

	DrawIcon(p, sample, tabKey)
	p.caption:SetText(sample.friendly and "Ally" or (isTotem and "Enemy totem" or "Enemy"))
end

function Options.UpdatePreview()
	if not (window and window.preview and window:IsShown()) then return end
	local tabKey = window.current or "general"
	local ok, err = pcall(function()
		DrawPlate(window.preview.ally, SAMPLE.ally, tabKey)
		DrawPlate(window.preview.enemy, SAMPLE.enemy, tabKey)
	end)
	if not ok then ns.LogError("preview", err) end
end

-------------------------------------------------------------------------------

function Options.Open()
	if not window then
		local ok, err = pcall(Build)
		if not ok then
			if window then window:Hide() end
			window = nil
			ns.LogError("options window", err)
			ns.Print("the options window failed to open: " .. tostring(err))
			return false
		end
	end
	window:Show()
	SelectTab(window.current or (ns.db and ns.db.optionsTab) or "general")
	return true
end

function Options.Toggle()
	if window and window:IsShown() then window:Hide() else Options.Open() end
end

-- Blizzard's AddOns page: a launcher for the window.
local category
function Options.Build()
	if category or not Settings or not Settings.RegisterVerticalLayoutCategory then return end
	local layout
	category, layout = Settings.RegisterVerticalLayoutCategory("Lens Plates")
	layout:AddInitializer(CreateSettingsButtonInitializer("Lens Plates options", "Open", function()
		if SettingsPanel and SettingsPanel.Close then pcall(SettingsPanel.Close, SettingsPanel, true) end
		Options.Open()
	end, "Opens the Lens Plates window. You can also type /lens.", true))
	Settings.RegisterAddOnCategory(category)
end
