"""Draws LensPlates/Media/KickIcons.tga: each class's usual interrupt, in class ID order (1 = Warrior).
Cast.lua picks the cell with SetSpriteSheetCell, which takes the class ID even when it is secret.
Icons are Blizzard's, from github.com/Gethe/wow-ui-textures (branch live, folder ICONS).

    python3 tools/kick_icon_art.py <folder with the ICONS pngs>

A class with no picture gets an empty cell: the interrupted spell's own icon shows through.
"""
import pathlib, struct, sys
from PIL import Image

MEDIA = pathlib.Path(__file__).resolve().parents[1] / "LensPlates" / "Media"
ROWS, COLUMNS, CELL = 4, 4, 64
ICONS = [
    "INV_Gauntlets_04",               # Warrior: Pummel
    "Spell_Holy_Rebuke",              # Paladin: Rebuke
    "INV_Ammo_Arrow_03",              # Hunter: Counter Shot
    "Ability_Kick",                   # Rogue: Kick
    "Ability_Priest_Silence",         # Priest: Silence
    "Spell_DeathKnight_MindFreeze",   # Death Knight: Mind Freeze
    "Spell_Nature_Cyclone",           # Shaman: Wind Shear
    "Spell_Frost_IceShock",           # Mage: Counterspell
    "Spell_Shadow_MindRot",           # Warlock: Spell Lock
    "Ability_Monk_SpearHand",         # Monk: Spear Hand Strike
    "INV_Bone_Skull_04",              # Druid: Skull Bash
    "Ability_DemonHunter_ConsumeMagic",  # Demon Hunter: Disrupt
    "Ability_Evoker_Quell",           # Evoker: Quell
]

if __name__ == "__main__":
    folder = pathlib.Path(sys.argv[1])
    sheet = Image.new("RGBA", (COLUMNS * CELL, ROWS * CELL), (0, 0, 0, 0))
    for i, name in enumerate(ICONS):
        path = next((p for p in (folder / (name + e) for e in (".PNG", ".png", ".jpg")) if p.exists()), None)
        if not path:
            print("no picture:", name)
            continue
        icon = Image.open(path).convert("RGBA")
        edge = round(icon.width * 0.08)  # the icon's own border
        icon = icon.crop((edge, edge, icon.width - edge, icon.height - edge)).resize((CELL, CELL), Image.Resampling.LANCZOS)
        solid = Image.new("RGBA", icon.size, (0, 0, 0, 255))
        solid.alpha_composite(icon)
        sheet.paste(solid, (i % COLUMNS * CELL, i // COLUMNS * CELL))
    w, h = sheet.size
    pixels = sheet.transpose(Image.Transpose.FLIP_TOP_BOTTOM).tobytes("raw", "BGRA")
    (MEDIA / "KickIcons.tga").write_bytes(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + pixels)
