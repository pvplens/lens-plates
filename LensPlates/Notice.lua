-- Lens Plates's own messages, drawn on screen instead of printed to chat (as BG Lens does).
--
-- Why not chat: on Midnight a line an addon adds to a chat window is kept in Blizzard's chat
-- history as the addon's (tainted) data. Blizzard's chat code later walks that history with
-- hidden values in hand, for example after you report a player, and errors on every such line.
-- So nothing here writes to chat. A short message shows for a few seconds near the top of the
-- screen; the answer to a command that has several lines opens in a window you can copy from.

local _, ns = ...

local Notice = {}
ns.Notice = Notice

local LINE_TIME, FADE_TIME, MAX_LINES, WIDTH = 8, 1, 5, 560
-- 290 is clear of BG Lens's messages (from 150), the game's errors (122 to 182) and its raid
-- warnings (182 to 282).
local DEFAULTS = { enabled = true, top = 290, x = 0, size = 14 }

local function Setting(key)
	local s = ns.db and ns.db.messages
	local value = s and s[key]
	if value == nil then return DEFAULTS[key] end
	return value
end

-- Optional extra output, used by the tests outside the game. Never set in the game.
Notice.Echo = nil

local toast
local function Update(self)
	local now, queue = GetTime(), self.queue
	while queue[1] and now - queue[1].at > LINE_TIME + FADE_TIME do table.remove(queue, 1) end
	local first, previous = math.max(1, #queue - MAX_LINES + 1), nil
	for i, text in ipairs(self.lines) do
		local item = queue[first + i - 1]
		if item then
			local age = now - item.at
			text:SetText(item.text)
			text:SetAlpha(age > LINE_TIME and math.max(0, 1 - (age - LINE_TIME) / FADE_TIME) or 1)
			text:ClearAllPoints()
			if previous then text:SetPoint("TOP", previous, "BOTTOM", 0, -2) else text:SetPoint("TOP", self, "TOP") end
			text:Show()
			previous = text
		else
			text:Hide()
		end
	end
	if not queue[1] then self:Hide() end
end

local function Toast()
	if not toast then
		toast = CreateFrame("Frame", nil, UIParent)
		toast:SetSize(WIDTH, 20)
		toast:SetFrameStrata("HIGH")
		toast:EnableMouse(false)
		toast.queue, toast.lines = {}, {}
		for i = 1, MAX_LINES do
			local text = toast:CreateFontString(nil, "OVERLAY")
			text:SetWidth(WIDTH)
			text:SetJustifyH("CENTER")
			text:SetWordWrap(true)
			toast.lines[i] = text
		end
		toast:SetScript("OnUpdate", Update)
		Notice.toast = toast
	end
	toast:ClearAllPoints()
	toast:SetPoint("TOP", UIParent, "TOP", Setting("x"), -Setting("top"))
	for _, text in ipairs(toast.lines) do text:SetFont(STANDARD_TEXT_FONT, Setting("size"), "OUTLINE") end
	return toast
end

local function Push(text)
	local queue = Toast().queue
	queue[#queue + 1] = { text = "|cff00c0ffLens Plates|r  " .. text, at = GetTime() }
	while #queue > 20 do table.remove(queue, 1) end
	toast:Show()
end

-- The answer to a command is gathered while the command runs (Notice.Collect).
local collecting

-- news: said without being asked, so it only shows while messages are switched on. Answers to
-- commands and button presses always show.
function Notice.Say(text, news)
	text = tostring(text)
	if collecting then collecting[#collecting + 1] = text return end
	if news and not Setting("enabled") then return end
	if Notice.Echo then Notice.Echo(text) end
	Push(text)
end

local window
local function Window()
	if window then return window end
	local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	f:SetSize(620, 300)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		f:SetBackdropColor(0.04, 0.05, 0.07, 0.94)
		f:SetBackdropBorderColor(0.25, 0.3, 0.38, 1)
	end
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 12, -10)
	f.title:SetText("Lens Plates")
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -34)
	scroll:SetPoint("BOTTOMRIGHT", -32, 12)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFont(STANDARD_TEXT_FONT, 12, "")
	edit:SetWidth(570)
	edit:SetScript("OnEscapePressed", function() f:Hide() end)
	-- Read-only: the text goes back if it is typed over.
	edit:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text or "") end end)
	scroll:SetScrollChild(edit)
	f.edit = edit
	window = f
	Notice.window = f
	return f
end

local function ShowLines(lines)
	if Notice.Echo then for _, line in ipairs(lines) do Notice.Echo(line) end end
	local f = Window()
	f.text = table.concat(lines, "\n")
	f.edit:SetText(f.text)
	f:Show()
	f.edit:SetFocus()
	f.edit:HighlightText()
end

-- Runs a command: one line of answer shows on screen, several open in the window.
function Notice.Collect(run, ...)
	local lines = {}
	collecting = lines
	local ok, err = pcall(run, ...)
	collecting = nil
	if #lines > 1 then ShowLines(lines) elseif lines[1] then Notice.Say(lines[1]) end
	if not ok then ns.LogError("Command", err) end
end

-- A sample line, to see the place and size while they are being changed in the settings.
function Notice.Sample()
	local queue = Toast().queue
	for i = #queue, 1, -1 do if queue[i].sample then table.remove(queue, i) end end
	Push(ns.L["messages show here."])
	queue[#queue].sample = true
end
