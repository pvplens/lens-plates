# Smoke test: loads LensPlates in TOC order on a fake WoW API (needs: pip install lupa).
import os, sys
import lupa.lua51 as lupa
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
L = lupa.LuaRuntime()
L.execute(open(os.path.join(root, "tests", "stub_wow.lua")).read())
toc = open(os.path.join(root, "LensPlates", "LensPlates.toc")).read().splitlines()
files = [l.strip().replace("\\", "/") for l in toc if l.strip().endswith(".lua") and not l.startswith("#")]
ns = L.eval("{}")
for f in files:
    chunk = L.eval("function(src, name) return assert(loadstring(src, name)) end")(open(os.path.join(root, "LensPlates", f)).read(), f)
    chunk("LensPlates", ns)
smoke = L.eval("function(src) return assert(loadstring(src, 'smoke')) end")(open(os.path.join(root, "tests", "smoke.lua")).read())
import subprocess
fonts_failed = subprocess.call([sys.executable, os.path.join(root, "tests", "fonts.py")]) != 0
locale_failed = subprocess.call([sys.executable, os.path.join(root, "tests", "translations.py")]) != 0
sys.exit(1 if (smoke(ns) or fonts_failed or locale_failed) else 0)
