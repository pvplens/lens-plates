"""Every English text Lens Plates shows that can be translated, in the order it appears.

Two sources: L["..."] in the addon files, and the settings pages (labels, tooltips, notes,
headers, choices, preset descriptions), which are translated where they are drawn.
Used by tests/translations.py (checks zhCN covers them all) and tools/locale_template.py.
"""
import os, re
import lupa.lua51 as lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "LensPlates")

# Left in English on purpose: font and texture names, which are product names.
KEEP_ENGLISH = {
    "Lens Soft", "Lens Edge", "Lens Gloss", "Lens Bevel", "Lens Flat", "Lens Bold", "Inter SemiBold",
    "Roboto Condensed Bold", "Tektur Bold", "IBM Plex Sans Condensed Bold", "IBM Plex Sans SemiBold",
    "Play Bold", "Fira Sans Condensed Bold", "Arial Narrow"}


def toc_files():
    toc = open(os.path.join(ADDON, "LensPlates.toc"), encoding="utf-8").read().splitlines()
    return [l.strip().replace("\\", "/") for l in toc if l.strip().endswith(".lua") and not l.startswith("#")]


def load(before=""):
    """The addon loaded on the fake game API; before runs first (e.g. to set GetLocale)."""
    L = lupa.LuaRuntime()
    L.execute(open(os.path.join(ROOT, "tests", "stub_wow.lua"), encoding="utf-8").read())
    if before: L.execute(before)
    ns = L.eval("{}")
    loader = L.eval("function(src, name) return assert(loadstring(src, name)) end")
    for f in toc_files():
        loader(open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("LensPlates", ns)
    return L, ns


LUA_STRING = r'"((?:[^"\\\n]|\\.)*)"'


def unescape(s):
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), s)


def source_strings():
    """(file, text) for each L["..."] / ns.L["..."] in the addon files outside Locales/."""
    out = []
    for f in toc_files():
        if f.startswith(("Locales/", "Libs/")): continue
        src = open(os.path.join(ADDON, f), encoding="utf-8").read()
        for m in re.finditer(r'(?<![\w.])(?:ns\.)?L\[' + LUA_STRING + r'\]', src):
            out.append((f, unescape(m.group(1))))
    return out


WALK = r"""
local ns = ...
local out = {}
local function add(where, s) if type(s) == "string" and s ~= "" then out[#out + 1] = { where, s } end end
local function choices(where, c)
  if type(c) == "function" then local ok, r = pcall(c) c = ok and r or {} end
  for _, item in ipairs(c or {}) do add(where, item[2]) end
end
for _, tab in ipairs(ns.Options.TABS) do
  local where = "Options.lua: " .. tab.key
  add(where, tab.name)
  for _, row in ipairs(tab.rows) do
    add(where, row.header) add(where, row.note) add(where, row.banner) add(where, row.button) add(where, row.tooltip)
    add(where, row.link) add(where, row.text)
    for _, b in ipairs(row.buttons or {}) do add(where, b[1]) add(where, b[2]) end
    if row[1] then add(where, row[2]) add(where, row[3]) end
    if row.choices then choices(where, row.choices) end
  end
end
return out
"""


def page_strings(L=None, ns=None):
    if L is None: L, ns = load()
    rows = L.execute(WALK, ns)
    return [(rows[i][1], rows[i][2]) for i in range(1, len(rows) + 1)]


def all_strings():
    """Unique (where, text), first place each text appears, KEEP_ENGLISH left out."""
    seen, out = set(), []
    for where, text in source_strings() + page_strings():
        if text in seen or text in KEEP_ENGLISH: continue
        seen.add(text)
        out.append((where, text))
    return out


def lua_quote(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def read_locale(path):
    """{english: translation} from a Locales/<tag>.lua file, by running it."""
    L = lupa.LuaRuntime()
    tag = re.search(r'NewLocale\("(\w+)"', open(path, encoding="utf-8").read()).group(1)
    L.execute('GetLocale = function() return %s end' % lua_quote(tag))
    ns = L.eval("{}")
    loader = L.eval("function(src, name) return assert(loadstring(src, name)) end")
    for f in ("Locales/Locale.lua", os.path.relpath(path, ADDON).replace("\\", "/")):
        loader(open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("LensPlates", ns)
    pairs = L.eval("function(t) local o = {} for k, v in pairs(t) do o[#o + 1] = { k, v } end return o end")(ns.L)
    return {pairs[i][1]: pairs[i][2] for i in range(1, len(pairs) + 1)}
