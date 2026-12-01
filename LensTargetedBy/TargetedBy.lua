-- Lens Targeted By (test addon): a class-coloured pip for each enemy player the game lets us
-- ask about, lit while that enemy targets you.
--
-- Midnight makes "is this enemy targeting me?" a secret for enemy players. A secret can't be
-- counted, but Blizzard widgets can draw it: C_CurveUtil.EvaluateColorValueFromBoolean turns
-- the secret yes/no into an alpha that SetAlpha accepts. So each pip lights itself, and this
-- addon never learns the answer.
--
-- Which enemies: arena1-5 in arena (every enemy, seen or not). Elsewhere, enemies with a
-- nameplate, your target/focus/mouseover, and whatever your teammates have targeted.
--
-- Same rule as Lens Plates: never compare, test or do maths on a value until readable()
-- says it isn't secret.

local ADDON = ...
local issecret = issecretvalue or function() return false end

local function readable(value, kind)
    if issecret(value) or value == nil then return nil end
    if kind and type(value) ~= kind then return nil end
    return value
end

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local results = { pcall(fn, ...) }
    if not results[1] then return end
    return unpack(results, 2, 9)
end

local DEFAULTS = {
    point = "CENTER", x = 0, y = -140,
    scale = 100, size = 14, gap = 4,
    unlit = 0, -- opacity of a pip whose enemy isn't targeting you, in %; 0 hides it
    max = 8, grow = "RIGHT",
}
local GROW = { RIGHT = { 1, 0 }, LEFT = { -1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
local TEST_CLASSES = { "MAGE", "ROGUE", "PRIEST", "WARRIOR", "DRUID", "HUNTER", "PALADIN", "WARLOCK",
    "SHAMAN", "MONK", "DEATHKNIGHT", "DEMONHUNTER", "EVOKER", "MAGE", "ROGUE" }

local db
local testing = false
local holder, pips = nil, {}
local slots = {} -- slots[i] = { key = ..., unit = ... }
local classOf = {} -- name key -> class token, learned while readable

-------------------------------------------------------------------------------
-- Who is who

local localRealm
local function nameKey(name, realm)
    name = readable(name, "string")
    if not name or name == "" or name == UNKNOWNOBJECT then return nil end
    local base, nameRealm = name:match("^([^%-]+)%-(.+)$")
    base = base or name
    realm = nameRealm or readable(realm, "string")
    if not realm or realm == "" then
        localRealm = localRealm or ((readable(call(GetNormalizedRealmName), "string") or "")
            :gsub("[%s%-]", ""):lower())
        realm = localRealm
    end
    return (base .. "-" .. realm:gsub("[%s%-]", "")):lower()
end

local function context()
    local _, kind = call(IsInInstance)
    return readable(kind, "string") or "none"
end

local function readScoreboard()
    local count = readable(call(GetNumBattlefieldScores), "number") or 0
    for index = 1, count do
        local score = C_PvP and C_PvP.GetScoreInfo and call(C_PvP.GetScoreInfo, index)
        if readable(score, "table") then
            local key = nameKey(score.name)
            local class = readable(score.classToken, "string")
            if key and class then classOf[key] = class end
        end
    end
end

local function learnClass(unit, key, arenaIndex)
    local _, class = call(UnitClass, unit)
    class = readable(class, "string")
    if not class and arenaIndex then
        local spec = readable(call(GetArenaOpponentSpec, arenaIndex), "number")
        if spec and spec > 0 then
            local _, _, _, _, _, classFile = call(GetSpecializationInfoByID, spec)
            class = readable(classFile, "string")
        end
    end
    if class and key then classOf[key] = class end
    return class or (key and classOf[key])
end

local function enemyPlayer(unit)
    return readable(call(UnitExists, unit), "boolean") and readable(call(UnitIsPlayer, unit), "boolean")
        and readable(call(UnitIsEnemy, "player", unit), "boolean")
end

-- The enemies we can ask about right now: { key = { unit, arenaIndex } }.
local function collect()
    local found, order = {}, {}
    local function add(unit, arenaIndex)
        if not enemyPlayer(unit) then return end
        -- Name when readable, so one enemy seen two ways gets one pip; else the unit itself.
        local key = nameKey(call(UnitName, unit)) or unit
        if found[key] then return end
        found[key] = { unit = unit, arena = arenaIndex }
        order[#order + 1] = key
    end
    if context() == "arena" then
        for index = 1, 5 do add("arena" .. index, index) end
        return found, order
    end
    for index = 1, 40 do add("nameplate" .. index) end
    add("target")
    add("focus")
    add("mouseover")
    if readable(call(IsInRaid), "boolean") then
        for index = 1, 40 do add("raid" .. index .. "target") end
    else
        for index = 1, 4 do add("party" .. index .. "target") end
    end
    return found, order
end

-------------------------------------------------------------------------------
-- Pips

local function classColor(class)
    local color = class and ((C_ClassColor and C_ClassColor.GetClassColor and call(C_ClassColor.GetClassColor, class))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    if color then return color.r, color.g, color.b end
    return 0.6, 0.6, 0.6
end

local function pip(index)
    local p = pips[index]
    if p then return p end
    p = CreateFrame("Frame", nil, holder)
    p.edge = p:CreateTexture(nil, "BACKGROUND")
    p.edge:SetAllPoints()
    p.edge:SetColorTexture(0, 0, 0, 1)
    p.fill = p:CreateTexture(nil, "ARTWORK")
    p.fill:SetPoint("TOPLEFT", 1, -1)
    p.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    p.fill:SetColorTexture(1, 1, 1, 1)
    pips[index] = p
    return p
end

local function layout()
    holder:SetScale(db.scale / 100)
    holder:ClearAllPoints()
    holder:SetPoint(db.point, UIParent, db.point, db.x, db.y)
    local dir = GROW[db.grow] or GROW.RIGHT
    local step = db.size + db.gap
    local length = db.max * db.size + (db.max - 1) * db.gap
    if dir[1] ~= 0 then holder:SetSize(length, db.size) else holder:SetSize(db.size, length) end
    for index = 1, 15 do
        local p = pip(index)
        p:SetSize(db.size, db.size)
        p:ClearAllPoints()
        local offset = (index - 1) * step
        if db.grow == "LEFT" then p:SetPoint("RIGHT", holder, "RIGHT", -offset, 0)
        elseif db.grow == "UP" then p:SetPoint("BOTTOM", holder, "BOTTOM", 0, offset)
        elseif db.grow == "DOWN" then p:SetPoint("TOP", holder, "TOP", 0, -offset)
        else p:SetPoint("LEFT", holder, "LEFT", offset, 0) end
        if index > db.max then p:Hide() end
    end
end

-- Lit while this enemy targets you. The answer may be secret: it goes straight to SetAlpha.
local function setLit(p, unit)
    local unlit = db.unlit / 100
    local isMe = call(UnitIsUnit, unit .. "target", "player")
    if isMe == nil then p:SetAlpha(unlit) return end
    if issecret(isMe) then
        local curve = C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
        if curve then
            p:SetAlpha(curve(isMe, 1, unlit))
        else
            p:SetAlpha(unlit)
        end
    else
        p:SetAlpha(isMe and 1 or unlit)
    end
end

local function update()
    if testing or not holder then return end
    local found, order = collect()
    -- Keep each enemy in the same slot while they're around, so pips don't jump.
    local placed = {}
    for index = 1, db.max do
        local slot = slots[index]
        if slot and found[slot.key] then
            slot.info = found[slot.key]
            placed[slot.key] = true
        else
            slots[index] = nil
        end
    end
    for _, key in ipairs(order) do
        if not placed[key] then
            for index = 1, db.max do
                if not slots[index] then
                    slots[index] = { key = key, info = found[key] }
                    placed[key] = true
                    break
                end
            end
        end
    end
    for index = 1, db.max do
        local p, slot = pip(index), slots[index]
        if slot then
            local key = slot.key ~= slot.info.unit and slot.key or nil
            p.fill:SetColorTexture(classColor(learnClass(slot.info.unit, key, slot.info.arena)))
            setLit(p, slot.info.unit)
            p:Show()
        else
            p:Hide()
        end
    end
end

-------------------------------------------------------------------------------
-- Test mode: sample pips, drag to move, mouse wheel to scale.

local testRun = 0
local function testPattern(run)
    if run and run ~= testRun then return end
    if not testing then return end
    for index = 1, db.max do
        local p = pip(index)
        p.fill:SetColorTexture(classColor(TEST_CLASSES[index]))
        -- Show unlit pips a little even at 0%, so every slot can be seen while setting up.
        local lit = math.random() < 0.4 or index == 1
        p:SetAlpha(lit and 1 or math.max(db.unlit / 100, 0.2))
        p:Show()
    end
    local this = testRun
    C_Timer.After(1.5, function() testPattern(this) end)
end

local function setTesting(on)
    testing = on
    holder.bg:SetShown(on)
    holder.label:SetShown(on)
    holder:EnableMouse(on)
    holder:EnableMouseWheel(on)
    testRun = testRun + 1
    if on then
        testPattern()
        print("|cff2fd5c5Lens Targeted By|r test mode: drag to move. Mouse wheel: scale. Shift + wheel: pip size. Ctrl + wheel: gap. /ltb test again to finish.")
    else
        wipe(slots)
        for _, p in ipairs(pips) do p:Hide() end
        update()
    end
end

local function savePosition()
    local point, _, _, x, y = holder:GetPoint()
    db.point, db.x, db.y = point, math.floor(x + 0.5), math.floor(y + 0.5)
end

local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

local function build()
    holder = CreateFrame("Frame", "LensTargetedByFrame", UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:SetClampedToScreen(true)
    holder:SetMovable(true)
    holder:RegisterForDrag("LeftButton")
    holder.bg = holder:CreateTexture(nil, "BACKGROUND", nil, -8)
    holder.bg:SetPoint("TOPLEFT", -4, 4)
    holder.bg:SetPoint("BOTTOMRIGHT", 4, -4)
    holder.bg:SetColorTexture(0.18, 0.84, 0.77, 0.25)
    holder.label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    holder.label:SetPoint("BOTTOM", holder, "TOP", 0, 6)
    holder.label:SetText("Targeted by")
    holder:SetScript("OnDragStart", function(self) self:StartMoving() end)
    holder:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
        layout()
    end)
    holder:SetScript("OnMouseWheel", function(_, delta)
        if IsShiftKeyDown() then
            db.size = clamp(db.size + delta, 6, 40)
        elseif IsControlKeyDown() then
            db.gap = clamp(db.gap + delta, 0, 20)
        else
            db.scale = clamp(db.scale + delta * 5, 50, 300)
        end
        layout()
        holder.label:SetText(("Targeted by  ·  scale %d%%  size %d  gap %d"):format(db.scale, db.size, db.gap))
    end)
    holder.bg:Hide()
    holder.label:Hide()
    layout()
end


-------------------------------------------------------------------------------
-- Stealth probe: can we see an enemy cast Stealth, Vanish, Prowl, Shadowmeld or Camouflage?
-- Prints each one seen, and how many enemy casts the game hid. /ltb stealth for a summary.

local STEALTH = {
    [1784] = "Stealth", [1856] = "Vanish", [5215] = "Prowl", [58984] = "Shadowmeld",
    [199483] = "Camouflage", [115191] = "Stealth", [11327] = "Vanish",
}
local probe = { seen = 0, hidden = 0, readable = 0 }
local casts = CreateFrame("Frame")
casts:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
casts:SetScript("OnEvent", function(_, _, unit, _, spellID)
    if type(unit) ~= "string" or not unit:find("^nameplate") or not enemyPlayer(unit) then return end
    if issecret(spellID) then
        probe.hidden = probe.hidden + 1
        return
    end
    probe.readable = probe.readable + 1
    local name = STEALTH[spellID]
    if name then
        probe.seen = probe.seen + 1
        local who = readable(call(UnitName, unit), "string") or unit
        local plate = readable(call(UnitExists, unit), "boolean")
        print(("|cff2fd5c5Lens Targeted By|r stealth probe: %s cast %s (%d); plate still there: %s"):format(
            who, name, spellID, tostring(plate)))
    end
end)

local function probeSummary()
    print(("|cff2fd5c5Lens Targeted By|r stealth probe: %d stealth casts seen; enemy casts readable %d, hidden %d."):format(
        probe.seen, probe.readable, probe.hidden))
end

-------------------------------------------------------------------------------
-- Commands

local HELP = {
    "/ltb test: show sample pips; drag to move, wheel to scale (Shift: size, Ctrl: gap)",
    "/ltb scale 50-300, /ltb size 6-40, /ltb gap 0-20",
    "/ltb unlit 0-100: how visible pips are when that enemy isn't targeting you (0 hides them)",
    "/ltb max 1-15: most pips; /ltb grow right|left|up|down; /ltb reset",
    "/ltb stealth: stealth probe summary (enemy Stealth/Vanish/Prowl/Shadowmeld/Camouflage casts seen)",
}

local NUMBERS = { scale = { 50, 300 }, size = { 6, 40 }, gap = { 0, 20 }, unlit = { 0, 100 }, max = { 1, 15 } }

SLASH_LENSTARGETEDBY1 = "/ltb"
SlashCmdList.LENSTARGETEDBY = function(text)
    local command, value = (text or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "stealth" then
        probeSummary()
        return
    elseif command == "test" or command == "move" then
        setTesting(not testing)
        return
    elseif NUMBERS[command] and tonumber(value) then
        local range = NUMBERS[command]
        db[command] = clamp(math.floor(tonumber(value)), range[1], range[2])
    elseif command == "grow" and GROW[value:upper()] then
        db.grow = value:upper()
    elseif command == "reset" then
        for key, default in pairs(DEFAULTS) do db[key] = default end
    else
        for _, line in ipairs(HELP) do print("|cff2fd5c5Lens Targeted By|r " .. line) end
        return
    end
    wipe(slots)
    for _, p in ipairs(pips) do p:Hide() end
    layout()
    if testing then testRun = testRun + 1; testPattern() else update() end
    print(("|cff2fd5c5Lens Targeted By|r scale %d%%, size %d, gap %d, unlit %d%%, max %d, grow %s"):format(
        db.scale, db.size, db.gap, db.unlit, db.max, db.grow:lower()))
end

-------------------------------------------------------------------------------
-- Events

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
events:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= ADDON then return end
        LensTargetedByDB = LensTargetedByDB or {}
        db = LensTargetedByDB
        for key, default in pairs(DEFAULTS) do
            if type(db[key]) ~= type(default) then db[key] = default end
        end
        build()
        -- Ten times a second: cheap (a few dozen unit lookups) and quick to show a new target.
        C_Timer.NewTicker(0.1, update)
    elseif event == "PLAYER_ENTERING_WORLD" then
        wipe(classOf)
        wipe(slots)
        readScoreboard()
    elseif event == "UPDATE_BATTLEFIELD_SCORE" then
        readScoreboard()
    end
end)
