-- Translations and the Chinese/Korean font fallback, on the real Lens Plates files.
-- tests/translations.py loads this once per client language (LOCALE_CASE) after the addon.
local ns = ...
local handler = FRAMES[1].scripts.OnEvent
local function fire(e, a) handler(FRAMES[1], e, a) end
RESULTS, FAILED = {}, 0
local function check(ok, name, detail)
  RESULTS[#RESULTS + 1] = (ok and "ok:   " or "FAIL: ") .. LOCALE_CASE .. ": " .. name .. (not ok and detail ~= nil and ("  (" .. tostring(detail) .. ")") or "")
  if not ok then FAILED = FAILED + 1 end
end

MinimalSliderWithSteppersMixin = { Label = { Right = 1 }, Event = { OnValueChanged = 1 } }
UISpecialFrames = {}
local pageNames = {}
Settings = {
  RegisterCanvasLayoutCategory = function(frame, name) pageNames[#pageNames + 1] = name return { ID = name } end,
  RegisterCanvasLayoutSubcategory = function(_, frame, name) pageNames[#pageNames + 1] = name return { ID = name } end,
  RegisterAddOnCategory = function() end, OpenToCategory = function() end,
}
LensPlatesDB = { profiles = { Default = { style = { font = "lens" }, cast = { font = "names" } } } }
fire("ADDON_LOADED", "LensPlates")
local L, Style = ns.L, ns.Style
local chinese = LOCALE_CASE == "zhCN"

check(ns.Options.Build() == true, "settings pages register", (ns.state.errors or {})[1])
-- Every settings page, built and shown, with every text it sets collected.
for _, tab in ipairs(ns.Options.TABS) do
  local page = ns.Options.Page(tab.key)
  page:Show(); page.scripts.OnShow(page)
end
check(#(ns.state.errors or {}) == 0, "settings pages build without errors", (ns.state.errors or {})[1])
local texts = {}
for _, t in ipairs(SHOWN_TEXTS) do texts[t] = true end
check(not next(LEFT_IN_CHAT or {}), "nothing printed to chat while loading and building pages", (LEFT_IN_CHAT or {})[1])
local zeroInLabel
for t in pairs(texts) do if t:find("(0 = ", 1, true) then zeroInLabel = t end end
check(zeroInLabel == nil, "slider labels lose their (0 = ...) part (the slider shows it)", zeroInLabel)

if not chinese then
  check(Style.usesNativeFont == false, "bundled fonts kept")
  check(L["General"] == "General" and L["Not imported: %s"] == "Not imported: %s", "English text unchanged")
  check(texts["Which plates show"] and texts["Always show nameplates"] and not texts["显示哪些姓名板"], "pages are in English")
  check(pageNames[1] == "Lens Plates" and pageNames[3] == "Health bars" and pageNames[12] == "Totems", "page names in English", pageNames[3])
  check(#Style.FONTS == 11, "font list unchanged", #Style.FONTS)
  check(Style.FontPath("lens") and Style.FontPath("lens"):find("Montserrat") and Style.FontPath("arialn") == "Fonts\\ARIALN.TTF", "bundled fonts draw")
  check(Style.FontPath("暴雪黑体") == nil and Style.FontWorks("Fonts\\ARHei.ttf") == false, "Chinese game fonts stay out of the list")
  check(ns.db.style.font == "lens", "saved font kept")
  local look = ns.API.Look()
  check(look.fontName == "Lens Bold" and look.font:find("Montserrat"), "BG Lens is told the same font as before", look.fontName)
else
  check(Style.usesNativeFont == true, "game fonts used")
  check(L["General"] == "常规", "Chinese text", L["General"])
  check(texts["显示哪些姓名板"] and texts["总是显示姓名板"] and texts["垂直间距"] and not texts["Which plates show"], "pages are in Chinese")
  check(pageNames[1] == "Lens Plates" and pageNames[3] == "血条" and pageNames[12] == "图腾", "page names in Chinese", pageNames[3])
  check(Style.FontPath("lens") == nil and Style.FontPath("arialn") == nil, "fonts without Chinese letters draw the game's font")
  check(ns.db.style.font == "lens", "saved font left alone", ns.db.style.font)
  check(Style.FontPath("arhei") == "Fonts\\ARHei.ttf" and Style.FontPath("暴雪黑体") == "Fonts\\ARHei.ttf", "Chinese game fonts offered, by key and by BG Lens's name")
  check(Style.FontWorks("Fonts\\ARKai_T.ttf") == true, "Chinese fonts from SharedMedia aren't refused")
  local look = ns.API.Look()
  check(look.font == nil and look.fontName == "Lens Bold", "BG Lens is told the game's font (nil), and the saved name", tostring(look.font))
  -- Sync Lens styling follows BG Lens's fonts here too.
  LensBattlegroundsDB = { active = "Default", profiles = { Default = { appearance = { font = "暴雪黑体", barTexture = "Lens Soft" } } } }
  ns.db.style.matchBGLens = true
  check(Style.FontPath(Style.FontKey()) == "Fonts\\ARHei.ttf", "synced to BG Lens's Chinese font", Style.FontKey())
  LensBattlegroundsDB.profiles.Default.appearance.font = "Lens Bold"
  check(Style.FontPath(Style.FontKey()) == nil, "synced to BG Lens's Lens Bold: the game's font draws it")
  ns.db.style.matchBGLens = false
  LensBattlegroundsDB = nil
  -- Messages keep their %s and read in Chinese.
  check(L["profile %s reset to defaults."]:format("Arena") == "配置 Arena 已恢复默认设置。", "formatted message")
  local ok, why = ns.Profiles.Rename("Default", "")
  check(not ok and why == "未输入名称", "profile errors in Chinese", why)
end
