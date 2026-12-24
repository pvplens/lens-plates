"""Writes LensPlates/Locales/enUS.lua, the list of every text to translate, and brings a
language file up to date with it (same order; texts with no translation yet are left as
commented-out lines to fill in). Needs lupa (pip install lupa).

    python3 tools/locale_template.py            # enUS.lua only
    python3 tools/locale_template.py zhCN       # and Locales/zhCN.lua
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "tests"))
import locale_strings as ls

HEAD = {
    "enUS": ("-- Every Lens Plates text that can be translated, in English (written by tools/locale_template.py).\n"
             "-- Not loaded by the game. To add a language, copy this file to Locales/<tag>.lua, change the tag\n"
             "-- below, translate the right-hand sides, and list the file in LensPlates.toc after Locale.lua.\n"
             "-- Keep every %s and the \"(0 = ...)\" part of slider labels (the slider shows it at 0).\n"),
}


def write(tag, translations=None):
    lines = [HEAD.get(tag, "-- Lens Plates in %s. Fill in commented lines; keep every %%s and \"(0 = ...)\".\n" % tag),
             "local _, ns = ...", 'local L = ns.NewLocale("%s")' % tag, "if not L then return end"]
    where = None
    for place, text in ls.all_strings():
        if place != where:
            where = place
            lines += ["", "-- " + place]
        key = ls.lua_quote(text)
        if translations is None:
            lines.append("L[%s] = %s" % (key, key))
        elif text in translations:
            lines.append("L[%s] = %s" % (key, ls.lua_quote(translations[text])))
        else:
            lines.append("-- L[%s] = %s" % (key, key))
    path = os.path.join(ls.ADDON, "Locales", tag + ".lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print(path)


if __name__ == "__main__":
    write("enUS")
    for tag in sys.argv[1:]:
        path = os.path.join(ls.ADDON, "Locales", tag + ".lua")
        write(tag, ls.read_locale(path) if os.path.exists(path) else {})
