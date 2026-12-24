"""Sprite sheets the game picks a healer cross from by a hidden role (LensPlates/Media/Hidden*.tga).

    pip install pillow
    python3 tools/hidden_healer_art.py      (after tools/role_art.py)

In a battleground an addon may not read an enemy's role, but it can hand the hidden number to the
game as the cell of a sprite sheet (the way BG Lens does it). Cells count from 1, left to right, in
2 rows of 8, the same grid as in Plates.lua. Scoreboard roles: 2 tank, 4 healer, 8 damage, plus 1
for the leader, so cells 4 and 5 hold the picture and every other cell is empty.
"""
import pathlib, struct
from PIL import Image, ImageDraw

MEDIA = pathlib.Path(__file__).resolve().parents[1] / "LensPlates" / "Media"
ROWS, COLUMNS, HEALER_CELLS = 2, 8, (4, 5)


def save(image, name):
    w, h = image.size
    pixels = image.transpose(Image.Transpose.FLIP_TOP_BOTTOM).tobytes("raw", "BGRA")
    (MEDIA / name).write_bytes(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + pixels)


def ringed():
    """A green healer cross in a gold ring, for the "Blizzard gold ring" style. Our own drawing."""
    s = 512
    image = Image.new("RGBA", (s, s), (226, 184, 74, 0))
    draw = ImageDraw.Draw(image)
    draw.ellipse((6, 6, s - 6, s - 6), fill=(92, 62, 14, 255))
    draw.ellipse((16, 16, s - 16, s - 16), fill=(226, 184, 74, 255))
    draw.ellipse((46, 46, s - 46, s - 46), fill=(14, 74, 40, 255))
    for box in ((206, 108, 306, 404), (108, 206, 404, 306)):
        draw.rounded_rectangle(box, 16, fill=(160, 246, 160, 255))
    return image


def sheet(picture, cell):
    # The empty cells carry the picture's colour at no opacity, so soft edges don't darken.
    picture = picture.convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (cell * COLUMNS, cell * ROWS), (255, 255, 255, 0))
    for number in HEALER_CELLS:
        out.paste(picture, ((number - 1) % COLUMNS * cell, (number - 1) // COLUMNS * cell))
    return out


if __name__ == "__main__":
    save(sheet(ringed(), 128), "HiddenHealerRing.tga")
    save(sheet(Image.open(MEDIA / "RoleHealer.tga"), 128), "HiddenHealer.tga")
    save(sheet(Image.open(MEDIA / "RoleHealerFlat.tga"), 128), "HiddenHealerFlat.tga")
    save(sheet(Image.open(MEDIA / "Glow.tga"), 64), "HiddenHealerGlow.tga")
    save(sheet(Image.new("RGBA", (16, 16), (255, 255, 255, 255)), 16), "HiddenHealerFill.tga")
