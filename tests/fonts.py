# Every font Lens Plates ships must draw Russian names and every accented letter in WoW names
# (Oliver, 2026-12-01): a missing letter draws as nothing, so the name looks blank or broken.
# Needs fontTools (pip install fonttools); skipped without it.
import glob, os, sys
try:
    from fontTools.ttLib import TTFont
except ImportError:
    print("skip: font letter check (pip install fonttools)")
    sys.exit(0)
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Russian alphabet with Ё/ё, Latin-1 letters and Latin Extended-A (minus ĸ, ŉ, ſ: obsolete, never in names).
need = [c for c in range(0x410, 0x450)] + [0x401, 0x451]
need += [c for c in range(0xC0, 0x100) if c not in (0xD7, 0xF7)]
need += [c for c in range(0x100, 0x180) if c not in (0x138, 0x149, 0x17F)]
bad = 0
for path in sorted(glob.glob(os.path.join(root, "LensPlates", "Media", "*.ttf"))):
    cmap = TTFont(path).getBestCmap()
    missing = [chr(c) for c in need if c not in cmap]
    name = os.path.basename(path)
    if missing:
        bad += 1
        print("FAIL: %s lacks %d letters: %s" % (name, len(missing), "".join(missing[:30])))
    else:
        print("ok:   %s has Russian and accented letters" % name)
sys.exit(1 if bad else 0)
