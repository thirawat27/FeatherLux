"""Draws the logos: a feather that catches the last light of the day, in the colours of the palette.

  docs/assets/icon.svg     the feather on a dark tile, for browser tabs
  docs/assets/feather.svg  the feather alone, next to the name on the website
  docs/assets/logo.svg     feather and name, for the README
  docs/assets/shader.png   the logo of the shader: a finer feather on plain dark
  bedrock/pack_icon.png    the same picture, shown in the game's pack list

Run:  python tools/build_logo.py      (needs numpy and pillow)
"""
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "docs/assets"
P = {k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], float)
     for k, v in json.loads((ROOT / "palette/palette.json").read_text(encoding="utf-8")).items()}


def mix(a, b, t):
    return a + (b - a) * t


# From quill to tip: the side that faces the light, and the side in the shade.
LIGHT = [P["SKY_CORAL"], P["BLOCK_AMBER"], P["SUN_DAWN"], P["SUN_NOON"]]
SHADE = [P["SKY_VIOLET"], np.array([200, 112, 127.]), P["SUN_DUSK"], P["BLOCK_AMBER"]]


def feather(size, quill, length, width, bend, cuts, shaft):
    """RGBA blocks of a feather that points to the top right; `cuts` are the gaps in its vane."""
    y, x = np.mgrid[0:size, 0:size]
    along = (x - quill[0] + quill[1] - y) / np.sqrt(2) / length
    across = (x - quill[0] - quill[1] + y) / np.sqrt(2) - bend * np.sin(np.clip(along, 0, 1) * np.pi)
    t = np.clip((along - .22) / .78, 0, 1)
    half = width * np.sin(np.pi * t ** .72) ** .75
    vane = (abs(across) <= half) & (along > .22) & (along <= 1)
    for side, place in cuts:
        vane &= ~((np.sign(across) == side) & (abs(along * length - abs(across) * .9 - place) < .55) & (abs(across) > half * .45))
    art = np.zeros((size, size, 4))
    tone = np.clip(along * 4.2 - .6, 0, 3.99).astype(int)
    colours = np.where((across < 0)[..., None], np.array(LIGHT)[tone], np.array(SHADE)[tone])
    art[vane] = np.dstack([colours, np.full((size, size), 255)])[vane]
    stem = (abs(across) < shaft) & (along > 0) & (along < .9)
    art[stem] = [*P["SUN_NOON"], 255]
    art[stem & (along <= .22)] = [*P["MIST_DAWN"], 255]
    return art


SMALL = dict(size=16, quill=(1, 14.4), length=18.5, width=4.6, bend=-.6, cuts=[(1, 8), (-1, 11)], shaft=.6)
LARGE = dict(size=32, quill=(3, 29), length=37, width=8.6, bend=-2.2, cuts=[(1, 12.5), (1, 19), (-1, 16), (-1, 24)], shaft=.72)


def shapes(art, left=0, top=0):
    """One SVG path per colour; blocks in a row are joined."""
    rows = {}
    for y, row in enumerate(art):
        x = 0
        while x < len(row):
            start, colour = x, tuple(row[x].round().astype(int))
            while x < len(row) and tuple(row[x].round().astype(int)) == colour:
                x += 1
            if colour[3]:
                rows.setdefault("#%02X%02X%02X" % colour[:3], []).append(f"M{start + left} {y + top}h{x - start}v1h-{x - start}z")
    return "".join(f'<path fill="{colour}" d="{"".join(parts)}"/>' for colour, parts in rows.items())


def svg(name, width, height, body, title=""):
    label = f' role="img"><title>{title}</title>' if title else ">"
    (ASSETS / name).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" shape-rendering="crispEdges"{label}{body}</svg>\n',
                               encoding="utf-8", newline="\n")


def tile(width, height):
    colour = "#%02X%02X%02X" % tuple(P["NIGHT_ZENITH"].astype(int))
    return f'<path fill="{colour}" d="M2 0h{width - 4}v1h1v1h1v{height - 4}h-1v1h-1v1h-{width - 4}v-1h-1v-1h-1v-{height - 4}h1v-1h1z"/>'


def name_blocks():
    """The name in the same letters as the first screen of the website, which owns them."""
    glyphs = dict(re.findall(r'(\w): "([#. ]+)"', (ASSETS / "site.js").read_text(encoding="utf-8")))
    rows = [".".join(glyphs[c].split(" ")[row] + "." for c in "FeatherLux") for row in range(7)]
    # Like there, every block also fills the place to its right.
    rows = [re.sub(r"#(?=\.)", "##", row).replace("##.", "##") for row in rows]
    top, low = P["SUN_NOON"], P["SUN_DAWN"]
    art = np.zeros((7, len(rows[0]), 4))
    for y, row in enumerate(rows):
        for x, block in enumerate(row):
            if block == "#":
                art[y, x] = [*mix(top, low, y / 6), 255]
    return art


def on_dark(art, size):
    """The feather in the middle of a plain dark square."""
    picture = np.full((size, size, 3), P["NIGHT_ZENITH"])
    ys, xs = np.nonzero(art[..., 3])
    top, left = (size - np.ptp(ys) - 1) // 2 - ys.min(), (size - np.ptp(xs) - 1) // 2 - xs.min()
    picture[ys + top, xs + left] = art[ys, xs, :3]
    return Image.fromarray(picture.round().astype(np.uint8))


def main():
    small, large, word = feather(**SMALL), feather(**LARGE), name_blocks()
    svg("icon.svg", 18, 18, tile(18, 18) + shapes(small, 1, 1))
    svg("feather.svg", 16, 16, shapes(small))
    wide = word.shape[1] + 34
    svg("logo.svg", wide, 24, tile(wide, 24) + shapes(small, 5, 4) + shapes(word, 27, 8), "FeatherLux")
    picture = on_dark(large, 32)
    picture.resize((800, 800), Image.NEAREST).save(ASSETS / "shader.png", optimize=True)
    picture.resize((256, 256), Image.NEAREST).save(ROOT / "bedrock/pack_icon.png", optimize=True)


if __name__ == "__main__":
    main()
