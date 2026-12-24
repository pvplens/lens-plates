"""Translations and the Chinese/Korean font fallback, run on the real addon files outside the game.

    python3 tests/translations.py      (needs: pip install lupa)

1. Every text Lens Plates shows has a zhCN translation, with the same %s and "(0 = ...)".
2. Locales/enUS.lua lists exactly those texts (python3 tools/locale_template.py rewrites it).
3. The addon on an English client, one whose UI addon replaced the game's font, and a Chinese one.
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import locale_strings as ls

failed = total = 0
def check(ok, name, detail=None):
    global failed, total
    total += 1
    if not ok: failed += 1
    print(("ok:   " if ok else "FAIL: ") + name + ("" if ok or detail is None else "  (%s)" % detail))

want = [t for _, t in ls.all_strings()]
zh = ls.read_locale(os.path.join(ls.ADDON, "Locales", "zhCN.lua"))
en = ls.read_locale(os.path.join(ls.ADDON, "Locales", "enUS.lua"))
missing = [t for t in want if t not in zh]
check(not missing, "zhCN translates every text", missing[:3])
check(not [t for t in zh if t not in want], "zhCN has no texts the addon no longer shows", [t for t in zh if t not in want][:3])
check(set(en) == set(want) and all(k == v for k, v in en.items()), "enUS.lua is up to date (tools/locale_template.py)")
placeholders = lambda s: sorted(re.findall(r"%[-0-9.]*[sdfq]", s))
bad = [t for t in want if t in zh and placeholders(t) != placeholders(zh[t])]
check(not bad, "same %s placeholders", bad[:3])
zero = re.compile(r"\(0 = [^)]+\)")
bad = [t for t in want if t in zh and bool(zero.search(t)) != bool(zero.search(zh[t]))]
check(not bad, 'slider labels keep "(0 = ...)"', bad[:3])
code = [f for f in os.listdir(os.path.join(ls.ADDON, "Locales")) if f.endswith(".lua")]
bad = [f for f in code if re.search(r"(?<![\w.])print\s*\(|AddMessage|hooksecurefunc|_G\b|setglobal", open(os.path.join(ls.ADDON, "Locales", f), encoding="utf-8").read())]
check(not bad, "locale files print nothing, hook nothing and set no globals", bad)

# Texts the settings pages set, and anything printed while loading them.
BEFORE = r"""
SHOWN_TEXTS, LEFT_IN_CHAT = {}, {}
local realCreate = CreateFrame
local function track(r)
  local mt = getmetatable(r).__index
  rawset(r, "SetText", function(self, t) self.text = t if type(t) == "string" then SHOWN_TEXTS[#SHOWN_TEXTS + 1] = t end end)
  rawset(r, "CreateFontString", function(self, ...) return track(mt(self, "CreateFontString")(self, ...)) end)
  return r
end
CreateFrame = function(...) return track(realCreate(...)) end
print = function(...) LEFT_IN_CHAT[#LEFT_IN_CHAT + 1] = table.concat({ tostringall and tostringall(...) or tostring((...)) }, " ") end
"""
CASES = {
    "enUS": "",
    # UI addons such as ElvUI swap the game's text font; that must not switch Lens Plates to Chinese mode.
    "enUS with a replaced UI font": 'STANDARD_TEXT_FONT = "Interface\\\\AddOns\\\\ElvUI\\\\Media\\\\Fonts\\\\PTSansNarrow.ttf"\n',
    "zhCN": 'GetLocale = function() return "zhCN" end\nSTANDARD_TEXT_FONT = "Fonts\\\\ARHei.ttf"\n',
}
script = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "translations.lua"), encoding="utf-8").read()
for case, before in CASES.items():
    L, ns = ls.load(BEFORE + before + "LOCALE_CASE = %s\n" % ls.lua_quote(case))
    L.eval("function(src) return assert(loadstring(src, 'translations.lua')) end")(script)(ns)
    g = L.globals()
    for i in range(1, len(g.RESULTS) + 1): print(g.RESULTS[i])
    total += len(g.RESULTS)
    failed += int(g.FAILED)
print("%d passed, %d failed" % (total - failed, failed))
sys.exit(1 if failed else 0)
